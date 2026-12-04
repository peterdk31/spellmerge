extends "res://tests/support/sigil_rig.gd"
## Staff Souls (content/sigils/staff_souls/): a sigil that summons (`SigilBase.summons`). Its holder
## cannot cast the staff it is on (a press, a held button, an AI's question: all refused); the staff
## asks for a soul every 2.5 s (`entity_spawn_requested` of kind `SigilBase.SOUL`, its tag the hand),
## and sends its souls away (`entity_end_requested`) when it loses the sigil or is built again. The
## souls themselves are tests/gameplay/ai/test_souls.gd's.
const ID: StringName = &"staff_souls"

## Every soul asked for, as [caster, hand], and every soul sending-away, as [caster, tag].
var _asked: Array[Array] = []
var _sent_away: Array[Array] = []


func before_each() -> void:
	super.before_each()
	_asked.clear()
	_sent_away.clear()
	_world.bus.entity_spawn_requested.connect(func(caster: int, kind: StringName, _at: Vector2, _seconds: float, tag: int, _anchor: int) -> void:
		if kind == SigilBase.SOUL:
			_asked.append([caster, tag]))
	_world.bus.entity_end_requested.connect(func(caster: int, tag: int) -> void: _sent_away.append([caster, tag]))


func test_it_is_valid_content() -> void:
	var sigil: SigilBase = _check_sigil(ID, SigilBase.SUMMONS)
	check(sigil != null and sigil.summons(), "it summons")
	check(sigil != null and is_equal_approx(sigil.amount, 2.5), "a soul every 2.5 seconds")
	check(sigil != null and sigil.tier == 2, "rare")


func test_its_holder_cannot_cast_the_staff() -> void:
	var body: Actor = _wizard(ID)
	check(not body.caster.may_cast(0), "the staff with it is not its holder's to cast")
	check(not body.caster.cast(0), "a press is refused")
	check(not body.caster.cast_ready(0.0, 0), "an AI is told it is never ready")
	check(body.caster.next_cast_sense(0) == null, "and is told of no cast")
	_world.hold(0, &"staff_1")
	check_equal(_casts_in(2.0), 0, "held down for 2 s: nothing cast")
	_world.release(0, &"staff_1")


func test_it_asks_for_a_soul_every_beat_from_when_it_was_put_on() -> void:
	var body: Actor = _wizard(ID)
	_run(2.375)
	check_equal(_asked.size(), 0, "under 2.5 s: none yet")
	_run(0.25)
	check_equal(_asked.size(), 1, "at 2.5 s: one")
	check(_asked.size() == 1 and _asked[0] == [body.id, 0], "for its holder, the hand its staff is on as the tag")
	_run(7.5)
	check_equal(_asked.size(), 4, "one every 2.5 s")


func test_taken_off_or_built_again_its_souls_are_sent_away() -> void:
	var body: Actor = _wizard(ID)
	check_equal(_sent_away.size(), 0, "nothing sent away as it is put on")
	body.caster.set_staff(0, [&"bolt", &"bolt"] as Array[StringName])
	check(_sent_away.has([body.id, 0]), "built again: its souls go (they cast the cards they were made with)")
	_sent_away.clear()
	body.inventory.take_sigil(0, ID)
	check(_sent_away.has([body.id, 0]), "taken off: its souls go")
	check(body.caster.may_cast(0), "and its holder casts the staff again")
	check(body.caster.cast(0), "a press casts")


func test_its_clock_is_state() -> void:
	var body: Actor = _wizard(ID)
	_run(1.5)
	var areas: Dictionary = {"caster": body.caster, "spells": _world.spells}
	var snapshot: Snapshot = Snapshot.take(areas)
	_run(4.0)
	var first: int = _asked.size()
	var first_hash: int = SimHash.of(body.caster)
	var problems: PackedStringArray = snapshot.restore(areas)
	check(problems.is_empty(), "restored: %s" % [problems])
	_asked.clear()
	_run(4.0)
	check_equal(_asked.size(), first, "the same souls asked for after the snapshot")
	check_equal(SimHash.of(body.caster), first_hash, "the same caster after the snapshot")
