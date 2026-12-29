extends "res://tests/support/row_games.gd"
## The game's content played in rows of ticks (`TickRow`): a sample of the rooms and the cards, for what a row
## shows that a tick alone does not, a step that counts on the close coming after it. A run in a room of each
## of some biomes, its player handed another card every few steps, in rows of two ticks and of three; each is
## then its recording played a tick at a time, and nothing the engine refuses on the tick's thread was asked
## there (tests/support/row_games.gd). The game's own paths (a pause, a
## fall, a possession) are test_ticks_in_a_row.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")

## The biomes a run is played in, and its physics steps, each a row.
const RUNS: int = 3
const STEPS: int = 400
## A card is held for so many steps, a foe comes every so many, and the state is compared as every so manyeth row
## closes.
const CARD_STEPS: int = 20
const FOE_STEPS: int = 100
const EVERY: int = 5
## Cards every run is handed last, foes being there by then: each once did in a step what only the main thread may
## (a component added to a body in play, a node asked where it stands).
const ALWAYS: Array[StringName] = [&"polymorph", &"black_hole", &"polymorph"]
## The least share of the cards that must have been cast.
const CAST: float = 0.6


## A player that walks a square, looks about and never lets go of its second staff.
class Busy:
	extends FrameSource
	const LEG: int = 12
	var step: int = 0

	func fill_frame(frame: InputFrame, _delta: float) -> void:
		frame.set_move([Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][(step / LEG) % 4] * 0.75)
		frame.aim = (step * 700) % InputFrame.AIM_STEPS
		if step % 10 == 0:
			frame.press(1)
		frame.hold(1, step % 10 != 9)
		step += 1


func _player() -> FrameSource:
	return Busy.new()


func test_a_sample_of_rooms_and_cards_in_rows_are_their_recordings() -> void:
	if not has_threads():
		return
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var rooms: Array[RoomBase] = _rooms(registry)
	check_equal(rooms.size(), RUNS, "a room of each of so many biomes")
	var cards: Array[SpellComponent] = []
	for card: Resource in registry.get_all(&"spells"):
		if card is SpellComponent:
			cards.append(card as SpellComponent)
	# The card under way, and the staff of it the player should hold.
	var held: Array[StringName] = [&""]
	var staff: Array[StringName] = []
	var refused: Dictionary[StringName, bool] = {}
	var given: Dictionary[StringName, bool] = {}
	var cast: Dictionary[StringName, bool] = {}
	# What the cards of ALWAYS are there for, seen in some run: a body turned, a hole open beside what it may swallow.
	var turned: Array[bool] = [false]
	var engulfed: Array[bool] = [false]
	var on_engulfed: Callable = func(_caster: int, _at: Vector2, _reach: float, _tag: int, _shot: int) -> void:
		engulfed[0] = engulfed[0] or root.find_children("*", "PropStateTriggers", true, false).any(func(part: PropStateTriggers) -> bool: return part.swallowable)
	var on_cast: Callable = func(player: int, number: int, _origin: Vector2, _way: Vector2) -> void:
		if player == 0 and number == 1:
			cast[held[0]] = true
	var turns: int = RUNS * STEPS / CARD_STEPS
	for run in rooms.size():
		replays.room = rooms[run]
		# In rows of two ticks and of three in turn.
		await _play_in_rows(1, STEPS, EVERY, func(step: int) -> bool:
			if step == 0:
				ViewLater.hear(EventBus.of(root).staff_cast, on_cast)
				ViewLater.hear(EventBus.of(root).well_engulfed, on_engulfed)
			if step % FOE_STEPS == 0:
				EventBus.of(root).emit_signal("dev_spawn_requested", 0, &"ember_imp")
			if step % CARD_STEPS == CARD_STEPS / 2 and _staff_cards() != staff:
				refused[held[0]] = true
			if step % CARD_STEPS == 0:
				# The deck spread over the runs: each takes every so manyeth card, from its own on.
				var turn: int = step / CARD_STEPS
				var card: SpellComponent = cards[(turn * RUNS + run) * cards.size() / turns]
				var left: int = turns / RUNS - turn
				if left <= ALWAYS.size():
					card = registry.get_resource(&"spells", ALWAYS[ALWAYS.size() - left]) as SpellComponent
				held[0] = card.id
				given[card.id] = true
				staff.assign(ContentFight.staff_for(card))
				_rebuild(staff)
			turned[0] = turned[0] or (given.has(ALWAYS[0]) and not root.find_children("Polymorph", "", true, false).is_empty())
			# (A fall starts the run over, and with it the recording: this one ends there.)
			var wizard: Actor = root.get_node("Flow").call("get_wizard", 0) as Actor
			return wizard == null or wizard.is_down(), 1 + run % 2)
		ViewLater.unhear(EventBus.of(root).staff_cast, on_cast)
		ViewLater.unhear(EventBus.of(root).well_engulfed, on_engulfed)
		await _check_played_singly()
	var uncast: Array = given.keys().filter(func(id: StringName) -> bool: return not cast.has(id))
	check(refused.is_empty(), "each staff was made of its cards (not: %s)" % [refused.keys()])
	check(turned[0], "a body was turned")
	check(engulfed[0], "a hole was open beside a prop it may swallow")
	print("IN ROWS: %d cards in %s; not cast: %s" % [given.size(), rooms.map(func(room: RoomBase) -> StringName: return room.id), uncast])
	check(float(uncast.size()) <= (1.0 - CAST) * float(given.size()), "most cards were cast (%d of %d not)" % [uncast.size(), given.size()])


## A fight room of each of RUNS biomes, spread over all there are.
func _rooms(registry: RegistryScript) -> Array[RoomBase]:
	var first: Dictionary[StringName, RoomBase] = {}
	for room: RoomBase in registry.run_content().rooms:
		if room.biome != &"" and room.kinds.has(&"fight") and not first.has(room.biome):
			first[room.biome] = room
	var all: Array[RoomBase] = first.values()
	var out: Array[RoomBase] = []
	for run in mini(RUNS, all.size()):
		out.append(all[run * all.size() / RUNS])
	return out
