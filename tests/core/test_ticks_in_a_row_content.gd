extends "res://tests/support/row_games.gd"
## The game's content played in rows of ticks (`TickRow`): a sample of the rooms and the cards, for what a row
## shows that a tick alone does not, a step that counts on the close coming after it. A run in a room of each
## of some biomes, its player handed another card every few steps, in rows of two ticks and of three; each is
## then its recording played a tick at a time (tests/support/row_games.gd). The game's own paths (a pause, a
## fall, a possession) are test_ticks_in_a_row.gd's.

const RegistryScript := preload("res://core/registry/registry.gd")
const ContentFight := preload("res://tests/core/content_fight.gd")

## The biomes a run is played in, and its physics steps, each a row.
const RUNS: int = 3
const STEPS: int = 400
## A card is held for so many steps, a foe comes every so many, and the state is compared as every so manyeth row
## closes.
const CARD_STEPS: int = 20
const FOE_STEPS: int = 60
const EVERY: int = 5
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
	var held: Array[StringName] = [&""]
	var given: Dictionary[StringName, bool] = {}
	var cast: Dictionary[StringName, bool] = {}
	var on_cast: Callable = func(player: int, staff: int, _origin: Vector2, _way: Vector2) -> void:
		if player == 0 and staff == 1:
			cast[held[0]] = true
	var turns: int = RUNS * STEPS / CARD_STEPS
	for run in rooms.size():
		replays.room = rooms[run]
		# In rows of two ticks and of three in turn.
		await _play_in_rows(1, STEPS, EVERY, func(step: int) -> bool:
			if step == 0:
				ViewLater.hear(EventBus.of(root).staff_cast, on_cast)
			if step % FOE_STEPS == 0:
				EventBus.of(root).emit_signal("dev_spawn_requested", 0, &"ember_imp")
			if step % CARD_STEPS == 0:
				# The deck spread over the runs: each takes every so manyeth card, from its own on.
				var card: SpellComponent = cards[(step / CARD_STEPS * RUNS + run) * cards.size() / turns]
				held[0] = card.id
				given[card.id] = true
				_rebuild(ContentFight.staff_for(card))
			return false, 1 + run % 2)
		ViewLater.unhear(EventBus.of(root).staff_cast, on_cast)
		await _check_played_singly()
	var uncast: Array = given.keys().filter(func(id: StringName) -> bool: return not cast.has(id))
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
