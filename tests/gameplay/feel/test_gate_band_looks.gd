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


func test_a_block_settles_once_it_stops_and_a_dark_band_has_its_dark_told_each_lamp_s_light() -> void:
	bus.gate_band_shown.emit(0, GateRule.GATE_BLOCK, Rect2(0, 0, 80, 16), Vector2.RIGHT, 0, 1)
	ViewLater.run()
	var block: int = looks.index_of(GateRule.GATE_BLOCK, 0)
	check_equal(looks.settle_of(block), 0.0, "laid at rest: no settling")
	bus.gate_band_shown.emit(0, GateRule.GATE_BLOCK, Rect2(0, 0, 80, 16), Vector2.RIGHT, 1, 1)
	ViewLater.run()
	looks.advance(LooksScript.SLIDE_SECONDS * 0.5)
	check_equal(looks.settle_of(block), 0.0, "still sliding")
	var mid: Rect2 = looks.block_drawn_at(block)
	var start: Rect2 = BuildGates.block_rect_at(Rect2(0, 0, 80, 16), Vector2.RIGHT, 0)
	check(mid.position.x > start.position.x and mid.position.x < start.position.x + LooksScript.CELL, "drawn between cells: %s" % mid)
	looks.advance(LooksScript.SLIDE_SECONDS)
	check_equal(looks.settle_of(block), 1.0, "arrived: settling")
	check(looks.is_moving(), "settling is moving")
	looks.advance(LooksScript.SETTLE_SECONDS * 0.5)
	check(looks.settle_of(block) > 0.0 and looks.settle_of(block) < 1.0, "settling over its seconds")
	looks.advance(LooksScript.SETTLE_SECONDS)
	check_equal(looks.settle_of(block), 0.0, "settled")
	check(not looks.is_moving(), "at rest")
	_tell(GateRule.GATE_DARK, 0)
	var dark: int = looks.index_of(GateRule.GATE_DARK, 0)
	var layer: Node2D = looks.dark_of(dark)
	check(layer != null and layer.material is ShaderMaterial, "a dark band has its dark's layer, drawn by its shader")
	check(looks.dark_of(block) == null, "a block has none")
	var shading := layer.material as ShaderMaterial
	check_equal(float(shading.get_shader_parameter(&"lit_a")), 0.0, "both lamps cold")
	_tell(GateRule.GATE_DARK, 1)
	looks.advance(LooksScript.LIGHT_SECONDS * 0.5)
	var half: float = float(shading.get_shader_parameter(&"lit_a"))
	check(half > 0.0 and half < 1.0, "the first lamp's light told as it lights: %s" % half)
	check_equal(float(shading.get_shader_parameter(&"lit_b")), 0.0, "the second still cold")
	bus.gate_band_shown.emit(-1, GateRule.GATE_DARK, Rect2(), Vector2.ZERO, 0, -1)
	ViewLater.run()
	check(not is_instance_valid(layer) or layer.is_queued_for_deletion(), "a forgotten dark band's layer goes with it")


func test_the_vines_last_ash_fades_out_with_the_burn_and_removing_a_band_keeps_the_others_rows() -> void:
	var vines := load("res://gameplay/feel/gate_vines_look.gd")
	check(float(vines.call(&"flakes_shown", 0.88)) > 0.0, "flakes still falling near the end")
	check(float(vines.call(&"flakes_shown", 0.95)) > 0.0 and float(vines.call(&"flakes_shown", 0.95)) < 1.0, "fading over the burn's last tenth")
	check_equal(float(vines.call(&"flakes_shown", 1.0)), 0.0, "gone by its end, never cut off while showing")
	bus.gate_band_shown.emit(0, GateRule.GATE_DARK, Rect2(0, 0, 80, 24), Vector2.RIGHT, 1, 1)
	bus.gate_band_shown.emit(0, GateRule.GATE_HOLE, Rect2(100, 0, 80, 24), Vector2.RIGHT, 0, 2)
	bus.gate_band_shown.emit(1, GateRule.GATE_DARK, Rect2(200, 0, 80, 24), Vector2.RIGHT, 2, 3)
	ViewLater.run()
	check_equal(LooksScript.LAMPS, BuildGates.LAMPS, "the lamps a band has are Flow's")
	bus.gate_band_shown.emit(-1, GateRule.GATE_DARK, Rect2(), Vector2.ZERO, 0, -1)
	ViewLater.run()
	check_equal(looks.count(), 1, "both dark bands forgotten")
	var hole: int = looks.index_of(GateRule.GATE_HOLE, 0)
	check(hole == 0 and looks.dark_of(hole) == null, "the hole's row moved up with no dark of its own")
	check_equal(looks.light_of(hole, 0), 0.0, "and no lamp light")


func test_only_the_bands_near_a_view_are_drawn_and_a_far_one_steps_on_unseen() -> void:
	# The web's frame of 2026-12-13: every band of the world was drawn at IDLE_FPS wherever the party
	# stood (~14 ms a redraw in the browser). A band far from every view is not drawn and asks no redraw;
	# its state still steps, so it comes near where it has come to.
	var boxes := LooksScript.ViewBoxesScript.new()
	boxes.set_one(Rect2(5000, 5000, 640, 360))
	looks.view_boxes = boxes
	_tell(GateRule.GATE_VINES, 0)
	var at: int = looks.index_of(GateRule.GATE_VINES, 0)
	looks.advance(0.0)
	check(not looks.is_near(at), "the band at the world's corner is far from the view")
	var asked: int = looks.redraws_asked
	for frame in 60:
		looks.advance(1.0 / 60.0)
	check_equal(looks.redraws_asked, asked, "a second of idle frames with every band far asks no redraw")
	_tell(GateRule.GATE_VINES, 1)
	looks.advance(LooksScript.BURN_SECONDS * 0.5)
	var burnt: float = looks.burn_of(at)
	check(burnt > 0.0 and burnt < 1.0, "a far band's burn steps on unseen: %s" % burnt)
	check_equal(looks.redraws_asked, asked, "and asks no redraw while far")
	boxes.set_one(Rect2(-100, -100, 640, 360))
	looks.advance(1.0 / 60.0)
	check(looks.is_near(at), "the view came to it: near")
	check(looks.burn_of(at) > burnt and looks.burn_of(at) < 1.0, "drawn from where it had come to, never a jump")
	check(looks.redraws_asked > asked, "coming near asks a redraw")
	asked = looks.redraws_asked
	for frame in 60:
		looks.advance(1.0 / 60.0)
	check(looks.redraws_asked > asked, "a near band at rest is drawn again at IDLE_FPS")


func test_with_no_view_boxes_every_band_is_near() -> void:
	_tell(GateRule.GATE_HOLE, 0)
	looks.advance(0.1)
	check(looks.is_near(looks.index_of(GateRule.GATE_HOLE, 0)), "no views told: drawn")


func test_the_vines_rows_lie_where_along_at_puts_each_piece_at_every_stage_of_the_burn() -> void:
	# The vines work each strand's curve out once a draw from what they laid (`_fill_rows`), not four
	# times a piece (the web's frame of 2026-12-13); each piece must lie to the bit where `along_at` puts
	# it, and be kept where `_kept` keeps it, or the look would change.
	var VinesScript: GDScript = load("res://gameplay/feel/gate_vines_look.gd") as GDScript
	for way: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
		var vines: RefCounted = VinesScript.new()
		vines.call(&"lay", Rect2(3.3, 7.7, 80, 24) if way == Vector2.RIGHT else Rect2(3.3, 7.7, 24, 80), way, 4321)
		var width: float = float(vines.get(&"_width"))
		var wrong: int = 0
		var pieces: int = 0
		for burn: float in [0.0, 0.1, 0.39, 0.4, 0.55, 0.84, 0.9, 1.0]:
			for time: float in [0.0, 0.375, 2.125, 9.0]:
				for s in VinesScript.BACK + VinesScript.FRONT:
					var rows: Array = vines.call(&"rows_of", s, burn, time)
					var v: PackedFloat64Array = rows[0]
					var kept: PackedByteArray = rows[1]
					var u: float = -VinesScript.ROOT * 0.5
					var i: int = 0
					while u < width + VinesScript.ROOT * 0.5:
						var keep: bool = vines.call(&"_kept", s, u, burn)
						if (kept[i] != 0) != keep or (keep and v[i] != float(vines.call(&"along_at", s, u, time, burn))):
							wrong += 1
						# Each piece's corner as the passes drew it before (`_row_at`, worked out once a draw).
						var floor_rect: Rect2 = vines.get(&"_floor")
						var thick: float = (vines.get(&"_thick") as PackedFloat32Array)[s]
						var corner: Vector2 = floor_rect.position + (vines.get(&"_across") as Vector2) * u + (vines.get(&"_along") as Vector2) * (v[i] - thick * 0.5)
						if keep and (vines.get(&"_row_at") as PackedVector2Array)[s * v.size() + i] != corner:
							wrong += 1
						pieces += 1
						u += VinesScript.STEP
						i += 1
					check_equal(i, v.size(), "a row a piece")
		check(pieces > 1000, "pieces checked: %d" % pieces)
		check_equal(wrong, 0, "every piece where along_at and _kept put it (way %s)" % way)


func test_near_vines_at_rest_are_drawn_again_only_on_their_sway_s_steps() -> void:
	# At rest the vines change only when their sway steps (SWAY_FPS), so a redraw between steps would
	# draw the same picture again.
	_tell(GateRule.GATE_VINES, 0)
	looks.advance(0.0)
	var asked: int = looks.redraws_asked
	for frame in 120:
		looks.advance(1.0 / 60.0)
	var sway_fps: float = load("res://gameplay/feel/gate_vines_look.gd").SWAY_FPS
	var redraws: int = looks.redraws_asked - asked
	check(redraws >= int(sway_fps * 2.0) - 1 and redraws <= int(sway_fps * 2.0), "two seconds at rest: a redraw a sway step, not IDLE_FPS's (%d)" % redraws)
	_tell(GateRule.GATE_VINES, 1)
	looks.advance(LooksScript.BURN_SECONDS * 2.0)
	for frame in 60:
		looks.advance(1.0 / 60.0)
	check(not looks.is_moving(), "burnt and settled")
	asked = looks.redraws_asked
	for frame in 120:
		looks.advance(1.0 / 60.0)
	check_equal(looks.redraws_asked, asked, "burnt away, the vines no longer sway: no redraw at rest")
	_tell(GateRule.GATE_HOLE, 0)
	looks.advance(0.0)
	asked = looks.redraws_asked
	for frame in 120:
		looks.advance(1.0 / 60.0)
	check(looks.redraws_asked - asked >= int(LooksScript.IDLE_FPS * 2.0), "a hole near too: its motes at IDLE_FPS")


func test_the_vines_are_drawn_on_a_layer_of_their_own_and_never_for_another_gate_s_redraw() -> void:
	# The web's frame of 2026-12-13: drawn on this node, the vines were drawn again for every redraw of
	# a hole's motes or a lamp's flicker (IDLE_FPS) besides their own sway's. On a layer of their own
	# they are drawn again only on the sway's steps, and the other gates' redraws draw them not.
	_tell(GateRule.GATE_VINES, 0)
	bus.gate_band_shown.emit(0, GateRule.GATE_HOLE, Rect2(100, 0, 80, 16), Vector2.RIGHT, 0, 2)
	ViewLater.run()
	var at: int = looks.index_of(GateRule.GATE_VINES, 0)
	var layer: Node2D = looks.vines_of(at)
	check(layer != null and layer.get_parent() == looks, "the vines band has its layer, a child of the looks")
	check(looks.vines_of(looks.index_of(GateRule.GATE_HOLE, 0)) == null, "a hole has none")
	check(layer.get_index() < looks.get_child_count() - 1, "under the lamps' layer")
	bus.gate_band_shown.emit(0, GateRule.GATE_DARK, Rect2(200, 0, 80, 16), Vector2.RIGHT, 0, 3)
	ViewLater.run()
	var dark: Node2D = looks.dark_of(looks.index_of(GateRule.GATE_DARK, 0))
	check(dark != null and layer.get_index() < dark.get_index(), "under a dark band's dark, as the vines drawn on the looks' node were")
	looks.advance(0.0)
	var shown: int = int(layer.get(&"shown"))
	var asked: int = looks.redraws_asked
	for frame in 120:
		looks.advance(1.0 / 60.0)
	var sway_fps: float = load("res://gameplay/feel/gate_vines_look.gd").SWAY_FPS
	var vines_shown: int = int(layer.get(&"shown")) - shown
	check(vines_shown >= int(sway_fps * 2.0) - 1 and vines_shown <= int(sway_fps * 2.0), "two seconds: the vines drawn on the sway's steps alone, not the hole's too (%d)" % vines_shown)
	check(looks.redraws_asked - asked - vines_shown >= int(LooksScript.IDLE_FPS * 2.0) - 1, "the hole drawn at IDLE_FPS on the looks' own node")
	var boxes := LooksScript.ViewBoxesScript.new()
	boxes.set_one(Rect2(5000, 5000, 640, 360))
	looks.view_boxes = boxes
	looks.advance(1.0 / 60.0)
	check(not layer.visible, "far from every view: the vines' layer hidden")
	shown = int(layer.get(&"shown"))
	for frame in 60:
		looks.advance(1.0 / 60.0)
	check_equal(int(layer.get(&"shown")), shown, "and never drawn while far")
	boxes.set_one(Rect2(-100, -100, 640, 360))
	looks.advance(1.0 / 60.0)
	check(layer.visible and int(layer.get(&"shown")) > shown, "near again: shown and drawn where it has come to")
	bus.gate_band_shown.emit(-1, GateRule.GATE_VINES, Rect2(), Vector2.ZERO, 0, -1)
	ViewLater.run()
	check(not is_instance_valid(layer) or layer.is_queued_for_deletion(), "a forgotten vines band's layer goes with it")
