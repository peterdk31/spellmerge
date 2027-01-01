extends "res://tests/screenshots/shot_wellspring.gd"
## The eight staffs bosses leave (docs/milestones/kept-staffs.md, "Unique staffs"), each in a wizard's hand in the hub, four
## players' colours in turn: two rows of four, in the order KINDS lists them (boss_staffs); and the whole picture at play
## size of the first four and of the last (boss_staffs_play0, boss_staffs_play1).

const KINDS: Array[String] = ["broomstick", "last_word", "beach_parasol", "garden_shears", "weathercock", "crown", "old_hat", "good_leg"]
const WAYS: Array[float] = [-0.5, -1.1, -2.0, -2.6]
const HALF: Vector2i = Vector2i(34, 36)


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Registry", "Rewards"]):
		return
	_input = root.get_node("PlayerInput")
	_hud = root.get_node("Hud")
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	_row = SHORT_ROW.duplicate()
	for seat in 4:
		_input.call("add_virtual_device", seat)
	_flow.set(&"mode", &"hub")
	if not bool(_flow.call("start_run", 0, EquipmentSave.party())):
		fail("the hub did not start")
		return
	var sheet: Image = null
	for turn in 2:
		for seat in 4:
			_kind = KINDS[turn * 4 + seat]
			if not await _come(seat):
				return
		if turn == 0:
			_start = _body(0).global_position
		for seat in 4:
			Actor.set_place_of(_body(seat), _start + Vector2((seat - 1.5) * 70.0, 0.0))
			_input.call("send_virtual_aim", seat, Vector2.from_angle(WAYS[seat]))
		await settle(70)
		var picture: Image = await grab()
		save(picture, "boss_staffs_play%d" % turn)
		for seat in 4:
			var one: Image = crop_round(picture, on_screen(_body(seat).global_position + Vector2(0.0, -14.0)), HALF)
			if sheet == null:
				sheet = Image.create_empty(one.get_width() * 4, one.get_height() * 2, false, one.get_format())
			sheet.blit_rect(one, Rect2i(Vector2i.ZERO, one.get_size()), Vector2i(one.get_width() * seat, one.get_height() * turn))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	save(sheet, "boss_staffs")
	_flow.call("stop_run")
	await create_timer(0.3).timeout
