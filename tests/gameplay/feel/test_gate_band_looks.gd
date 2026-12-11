extends "res://tests/support/suite.gd"
## The band gates' looks (gameplay/feel/gate_band_looks.gd, open-world OW5b): each band told
## (`gate_band_shown`) is drawn as it stands; then the vines burn away, the block slides and the lamps
## light over their seconds, eased, never in one jump; a band's -1 forgets its gate's bands. On a bus of
## its own.

const LooksScript := preload("res://gameplay/feel/gate_band_looks.gd")

var bus: EventBus
var looks: LooksScript


func before_each() -> void:
	super.before_each()
	bus = own(EventBus.new()) as EventBus
	looks = own(LooksScript.new()) as LooksScript
	looks.bind(bus)


func _tell(gate: StringName, state: int) -> void:
	bus.gate_band_shown.emit(0, gate, Rect2(0, 0, 80, 16), Vector2.RIGHT, state, 1)
	ViewLater.run()


func test_vines_burn_away_over_their_seconds() -> void:
	_tell(GateRule.GATE_VINES, 0)
	var at: int = looks.index_of(GateRule.GATE_VINES, 0)
	check_equal(looks.burn_of(at), 0.0, "standing")
	_tell(GateRule.GATE_VINES, 1)
	looks.advance(LooksScript.BURN_SECONDS * 0.5)
	check(looks.burn_of(at) > 0.0 and looks.burn_of(at) < 1.0, "half burnt, never in one jump: %s" % looks.burn_of(at))
	looks.advance(LooksScript.BURN_SECONDS)
	check_equal(looks.burn_of(at), 1.0, "gone")
	check(not looks.is_moving(), "at rest")


func test_a_block_slides_and_lamps_light_smoothly_and_a_restore_draws_them_as_they_stand() -> void:
	bus.gate_band_shown.emit(0, GateRule.GATE_BLOCK, Rect2(0, 0, 80, 16), Vector2.RIGHT, 2, 1)
	ViewLater.run()
	var block: int = looks.index_of(GateRule.GATE_BLOCK, 0)
	check_equal(looks.slid_of(block), 2.0, "first told: drawn where it stands")
	bus.gate_band_shown.emit(0, GateRule.GATE_BLOCK, Rect2(0, 0, 80, 16), Vector2.RIGHT, 3, 1)
	ViewLater.run()
	looks.advance(LooksScript.SLIDE_SECONDS * 0.5)
	check(looks.slid_of(block) > 2.0 and looks.slid_of(block) < 3.0, "sliding: %s" % looks.slid_of(block))
	looks.advance(LooksScript.SLIDE_SECONDS)
	check_equal(looks.slid_of(block), 3.0, "a cell on")
	_tell(GateRule.GATE_DARK, 0)
	var dark: int = looks.index_of(GateRule.GATE_DARK, 0)
	_tell(GateRule.GATE_DARK, 2)
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	check(looks.light_of(dark, 1) > 0.0 and looks.light_of(dark, 1) < 1.0, "the second lamp lighting")
	check_equal(looks.light_of(dark, 0), 0.0, "the first still dark")
	bus.gate_band_shown.emit(-1, GateRule.GATE_DARK, Rect2(), Vector2.ZERO, 0, -1)
	ViewLater.run()
	check_equal(looks.count(), 1, "the dark's band forgotten, the block's kept")
	_tell(GateRule.GATE_HOLE, 0)
	check_equal(looks.count(), 2, "a hole drawn")
	bus.gate_band_shown.emit(0, GateRule.GATE_KEY, Rect2(), Vector2.ZERO, 0, 1)
	ViewLater.run()
	check_equal(looks.count(), 2, "a gate that is no band gate draws nothing")
