extends "res://tests/support/suite.gd"
## The card trick's menu at the Magician's hat (docs/milestones/magician.md, "A card in the hat"; hud/menus/card_hat,
## hud/panels): A at the hat opens the seat's own list of its bag's cards with the board of the one focused; a
## card goes only by a second A, and moving on or B takes the first back.

const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const HatMenuScript := preload("res://hud/menus/card_hat/card_hat_menu.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const HAT: Vector2 = Vector2(40, 30)

var _bus: EventsScript
var _input: InputManagerScript
var _focus: UIFocusScript
var _hud: HudScript
## Every `card_give_requested` sent, as [seat, card, level].
var _asked: Array = []


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_input = own(InputManagerScript.new()) as InputManagerScript
	_input.events = _bus
	_focus = own(UIFocusScript.new()) as UIFocusScript
	_focus.input = _input
	_focus.events = _bus
	_focus._ready()
	_asked = []
	_bus.card_give_requested.connect(func(seat: int, card: StringName, level: int) -> void: _asked.append([seat, card, level]))
	for seat in 4:
		_input.add_virtual_device(seat)
	_hud = (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	_hud.events = _bus
	_hud.ui_focus = _focus
	_hud.input = _input
	_hud.settings = SettingsFile.new("user://test_card_hat_menu_save.cfg")
	root.add_child(_hud)
	own(_hud)
	for seat in 4:
		_bus.player_joined.emit(seat)
	_bus.room_entered.emit(&"test_room", 0)


func _tap(seat: int, action: StringName) -> void:
	_input.send_virtual(seat, action, 1.0)
	_input.send_virtual(seat, action, 0.0)


func _frame() -> void:
	_hud.poll()
	_focus.poll()


## A card's view as the Rewards area says it.
func _view(id: StringName, as_name: String, level: int, count: int = 1, tier: int = 0) -> Dictionary:
	return {"kind": ItemKinds.CARD, "id": id, "level": level, "count": count, "name": as_name + (", level %d" % level if level > 1 else "") + (" x%d" % count if count > 1 else ""), "icon": null, "tier": tier}


## Two cards of the bag: a bolt with a full board, and a leap at the top level that has no other of its rarity.
func _cards() -> Array[Dictionary]:
	var bolt: Dictionary = _view(&"bolt", "Bolt", 1, 3)
	bolt["board"] = [{}, _view(&"orb", "Orb", 1), _view(&"ray", "Ray", 1), _view(&"nova", "Nova", 1, 1, 1), _view(&"bolt", "Bolt", 1, 2), _view(&"bolt", "Bolt", 2)]
	var leap: Dictionary = _view(&"leap", "Leap", 3)
	var twice: Dictionary = _view(&"leap", "Leap", 3, 2)
	leap["board"] = [{}, _view(&"leap", "Leap", 3), _view(&"leap", "Leap", 3), _view(&"leap", "Leap", 3), twice, twice]
	return [bolt, leap]


func _at_hat(seat: int, cards: Array[Dictionary] = _cards()) -> void:
	_bus.card_hat_near_changed.emit(seat, true, HAT, cards)


func _open(seat: int = 0) -> HatMenuScript:
	_at_hat(seat)
	_tap(seat, &"take")
	_frame()
	return _hud.get_card_hat(seat)


func test_a_at_the_hat_opens_the_seats_own_menu() -> void:
	_at_hat(0, [] as Array[Dictionary])
	check_equal(_hud.get_item_hints().hint_of(0).title(), "No card in your bag", "nothing to give")
	_tap(0, &"take")
	_frame()
	check(not _hud.get_card_hat(0).is_open(), "and A opens nothing")
	_at_hat(0)
	check_equal(_hud.get_item_hints().hint_of(0).title(), "Give a card", "a card to give")
	var menu: HatMenuScript = _open()
	check(menu.is_open(), "A opens it")
	check(not _hud.get_card_hat(1).is_open(), "nobody else's")
	check_equal(menu.rows()[0].call(&"words"), "Bolt", "a row a card")
	check_equal(menu.rows()[1].call(&"words"), "Leap, level 3", "with its level")


func test_the_board_is_the_focused_cards() -> void:
	var menu: HatMenuScript = _open()
	var said: Array = range(6).map(func(way: int) -> String: return " / ".join(menu.board_words(way)))
	check_equal(said, ["A rabbit / the card is gone", "Orb / instead", "Ray / instead", "Nova / rarer", "Bolt / and a copy", "Bolt / a level up"], "a full board")
	_tap(0, &"move_down")
	_frame()
	said = range(6).map(func(way: int) -> String: return " / ".join(menu.board_words(way)))
	check_equal(said, ["A rabbit / the card is gone", "Leap / comes back", "Leap / comes back", "Leap / comes back", "Leap / and a copy", "Leap / two of them"], "what is true for the leap")


## A card of the highest rarity gives another of its own; a level says nothing about that.
func test_the_rarest_card_is_never_said_to_get_rarer() -> void:
	var cards: Array[Dictionary] = _cards()
	cards[0]["rarest"] = true
	_at_hat(0, cards)
	_tap(0, &"take")
	_frame()
	check_equal(_hud.get_card_hat(0).board_words(TrickLook.Way.RARER), PackedStringArray(["Nova", "instead"]), "another of its own")


func test_a_card_goes_only_by_a_second_press() -> void:
	var menu: HatMenuScript = _open()
	_tap(0, &"accept")
	_frame()
	check(menu.is_asking(), "it asks")
	check_equal(menu.title_text(), "Give Bolt? It may be gone", "and says so")
	check_equal(_asked, [], "nothing sent yet")
	_tap(0, &"move_down")
	_frame()
	check(not menu.is_asking(), "moving on takes it back")
	_tap(0, &"accept")
	_frame()
	_tap(0, &"back")
	_frame()
	check(menu.is_open() and not menu.is_asking(), "B takes it back too")
	_tap(0, &"accept")
	_frame()
	_tap(0, &"accept")
	_frame()
	_tap(0, &"accept")
	_frame()
	check_equal(_asked, [[0, &"leap", 3]], "given once")
	_bus.card_given.emit(0, 2, &"leap", 3, 0, &"", 0, 0, HAT)
	ViewLater.run()
	check(not menu.is_open(), "and it closes")


func test_b_or_leaving_closes_it_and_a_refusal_says_why() -> void:
	var menu: HatMenuScript = _open()
	_tap(0, &"accept")
	_frame()
	_tap(0, &"accept")
	_frame()
	_bus.card_give_refused.emit(0, &"no_card")
	ViewLater.run()
	check_equal(menu.title_text(), "You no longer have that card", "refused")
	check(not menu.is_asking(), "and asks no more")
	_tap(0, &"back")
	_frame()
	check(not menu.is_open(), "B closes it")
	_frame()
	menu = _open()
	check(menu.is_open(), "open again")
	_bus.card_hat_near_changed.emit(0, false, HAT, [] as Array[Dictionary])
	ViewLater.run()
	check(not menu.is_open(), "leaving closes it")


## A card changed while it asks: what it asked about is no longer sure.
func test_a_card_gone_while_it_asks_is_not_given() -> void:
	var menu: HatMenuScript = _open()
	_tap(0, &"accept")
	_frame()
	var left: Array[Dictionary] = [_cards()[1]]
	_at_hat(0, left)
	ViewLater.run()
	check(menu.is_open() and not menu.is_asking(), "the bolt is gone: it asks no more")
	_tap(0, &"accept")
	_frame()
	check_equal(_asked, [], "and one press gives nothing")


## Everything fits its seat's room at the largest text, too.
func test_it_fits_its_room() -> void:
	for seat in 4:
		var menu: HatMenuScript = _open(seat)
		for _i in 30:
			menu.step()
		check(_hud.reward_room(seat).encloses(Rect2(menu.position, menu.size)), "seat %d: %s in %s" % [seat, Rect2(menu.position, menu.size), _hud.reward_room(seat)])
