class_name SmithLooks
extends Node
## What the Staffsmith does, from what the bus tells (docs/milestones/staffsmith.md, "Who he is"); how he looks doing it
## is `SmithFigure`'s. He stands at the hub's prop of his place (`PropBase.place`), among the bodies of the world.
##
## - The staff a player at his place looks at in the menu (`rack_looked`) lies on his anvil, the last one looked at where
##   several do.
## - An act done there (`place_act_done`): a hard blow for a new place, a knock for another card. The card that went in is
##   read off the staff that changed (`rack_told`), whichever of the two is told first.
## - He says a line as a wizard steps up, and after every other hard blow.
##
## A child of Feel. View only, on the view's clock.

const ActorsScript := preload("res://core/actors/actors.gd")
const EventsScript := preload("res://core/events/events.gd")
const LINES: SmithLines = preload("res://content/story/staffsmith.tres")

const VIEW_ONLY: bool = true
const PLACE: StringName = Staffsmith.PLACE
const SEATS: int = 4
const NONE: int = -1
## A wizard who steps up is greeted again only after this long (seconds).
const GREETS_AGAIN: float = 20.0
## A line after this many hard blows, the first among them.
const SAYS_EVERY: int = 2
const ICON: float = 12.0

## The staff content of an id, and a card's. Feel's.
var staff_of: Callable = Callable()
var card_of: Callable = Callable()
var play_cue: Callable = Callable()
var _figure: SmithFigure = null
var _in_hub: bool = false
## How many bodies there were when he was last looked for.
var _searched: int = NONE
var _kept: Array[KeptStaff] = []
## By seat: whether its wizard stands there, and the peg it looks at; and the seat that looked last.
var _near: PackedByteArray = PackedByteArray([0, 0, 0, 0])
var _pegs: PackedInt32Array = PackedInt32Array([NONE, NONE, NONE, NONE])
var _last: int = NONE
var _since_greeted: float = GREETS_AGAIN
var _blows: int = 0
## How many of each list were said.
var _said: Dictionary[Array, int] = {}


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.hub_changed, _on_hub_changed)
		ViewLater.hear(events.place_near_changed, _on_place_near_changed)
		ViewLater.hear(events.rack_looked, _on_rack_looked)
		ViewLater.hear(events.rack_told, _on_rack_told)
		ViewLater.hear(events.place_act_done, _on_place_act_done)


## Him, as he stands in the hub (null: he does not; tests and screenshots).
func figure() -> SmithFigure:
	return _figure if is_instance_valid(_figure) else null


func step(table: ActorsScript, delta: float) -> void:
	_since_greeted += delta
	if figure() == null:
		_figure = null
		# Looked for again only once somebody came or went.
		if not _in_hub or table == null or table.view.open_count() == _searched:
			return
		_searched = table.view.open_count()
		for node: int in table.view.nodes():
			var prop := instance_from_id(node) as Actor if node != 0 else null
			if prop != null and prop.prop != null and prop.prop.place == PLACE and prop.is_inside_tree():
				stand(prop.get_parent(), Actor.local_place_of(prop))
				break
		if _figure == null:
			return
	_figure.step(delta)


## He stands in `world` with his foot `at`.
func stand(world: Node, at: Vector2) -> void:
	_figure = SmithFigure.new()
	_figure.name = "Staffsmith"
	_figure.play_cue = play_cue
	# A hair before his forge, whose foot is where his is.
	_figure.position = at + Vector2(0.0, 0.01)
	world.add_child(_figure)
	_show_staff()


func _on_hub_changed(in_hub: bool) -> void:
	_in_hub = in_hub
	_searched = NONE
	if not in_hub and figure() != null:
		_figure.queue_free()
		_figure = null


func _on_place_near_changed(player: int, place: StringName, _at: Vector2) -> void:
	if player < 0 or player >= SEATS:
		return
	var here: bool = place == PLACE
	if here and _near.count(1) == 0 and _since_greeted >= GREETS_AGAIN and figure() != null:
		_since_greeted = 0.0
		_say(LINES.greets)
	_near[player] = 1 if here else 0
	_show_staff()


func _on_rack_looked(player: int, peg: int) -> void:
	if player < 0 or player >= SEATS:
		return
	_pegs[player] = peg
	if peg != NONE:
		_last = player
	_show_staff()


func _on_rack_told(_stands: bool, _at: Vector2, staffs: Array[KeptStaff], _takes: PackedInt32Array) -> void:
	if figure() != null:
		for peg in mini(staffs.size(), _kept.size()):
			var put: StringName = _put_in(_kept[peg], staffs[peg])
			if put != &"" and card_of.is_valid():
				var card: SpellComponent = card_of.call(put) as SpellComponent
				_figure.show_card(IconDetail.fitting(card.icon, card.icon_small, ICON) if card != null else null)
	_kept = staffs.duplicate()
	_show_staff()


func _on_place_act_done(player: int, place: StringName, row: StringName, why: String) -> void:
	if place != PLACE or why != "" or figure() == null:
		return
	# The staff that was paid for, whoever looked last.
	_last = player
	_show_staff()
	var hard: bool = row == OpenPlaceRow.ID
	_figure.strike(hard)
	if hard:
		if _blows % SAYS_EVERY == 0:
			_say(LINES.struck, SmithFigure.BLOW_SECONDS)
		_blows += 1


## The card in `now` that was not there in `was` (`&""`: it is another staff, or nothing went in).
static func _put_in(was: KeptStaff, now: KeptStaff) -> StringName:
	if was == null or now == null or not now.is_from(was):
		return &""
	var cards: Array[StringName] = now.numbers.built_in
	for at in cards.size():
		if at >= was.numbers.built_in.size() or was.numbers.built_in[at] != cards[at]:
			return cards[at]
	return &""


func _show_staff() -> void:
	if figure() == null:
		return
	var seat: int = _last if _looks(_last) else NONE
	for other in SEATS:
		if seat == NONE and _looks(other):
			seat = other
	var kept: KeptStaff = _kept[_pegs[seat]] if seat != NONE and _pegs[seat] < _kept.size() else null
	var base: StaffBase = staff_of.call(kept.id) as StaffBase if kept != null and staff_of.is_valid() else null
	_figure.hold(base.still_head() if base != null else null)


func _looks(seat: int) -> bool:
	return seat >= 0 and seat < SEATS and _near[seat] == 1 and _pegs[seat] != NONE


## The next of `lines`, `after` seconds from now.
func _say(lines: Array[String], after: float = 0.0) -> void:
	if lines.is_empty():
		return
	var at: int = _said.get(lines, 0)
	_said[lines] = at + 1
	_figure.say(lines[at % lines.size()], after)
