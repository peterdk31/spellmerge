extends "res://tests/screenshots/shot_rake.gd"
## The Snuffer, the castle's mini boss (content/bosses/snuffer), in its round, from the game itself:
##
## - `snuffer_snuffs`: its hood off, over the flame and back; `snuffer_room`, `_out`: the room before and after;
## - `snuffer_turns`: it turns round to a wizard who walked past it;
## - `snuffer_puffs`, `snuffer_smokes`, `snuffer_cap_left`, `_right`, `_down`, `_up`: its attacks;
## - `snuffer_wakes`: half its health is gone; `snuffer_bell`: a bell over the wizard, rung;
## - `snuffer_round_out`: at half its health it puts all twelve out; `snuffer_first_hunt`: and hunts in the dark;
## - `snuffer_rows`, `snuffer_strikes`: the lights come back from both sides, and the hours strike;
## - `snuffer_dark`: every candle out; `snuffer_hunts`: it hunts; `snuffer_relit`: one candle, and it goes back to work;
## - `snuffer_dies`, `snuffer_hours`: it goes out, and the hours light again.
##
## `SHOTS_PART=snuff`, `turn`, `puff`, `smoke`, `cap` (or `left`, `right`, `down`, `up`), `half`, `first`, `late`, `dark` or `dies`: those alone;
## `caught`, struck down with its hood over a candle.

const SNUFFER: EnemyBase = preload("res://content/bosses/snuffer/snuffer.tres")
## Its staffs' places in its lists (snuffer.tres).
const PUFF: int = 0
const SMOKE: int = 1
const CAP: int = 3
const BELL: int = 7
const ROWS: int = 8
const CLOCK: int = 10
const DIAL: Vector2 = Vector2(416.0, 410.0)
## A strip's picture and its middle from the body's feet.
const BIG: Vector2i = Vector2i(140, 112)
const ABOVE: Vector2 = Vector2(0.0, -58.0)

## Of a slam: wider, and part of the way to where it lands.
const SLAM: Vector2i = Vector2i(170, 124)

var _boss: Actor = null
var _crop: Vector2i = BIG
var _crop_off: Vector2 = ABOVE


## Frames nobody looks at are not drawn, but for the last (it needs `--fixed-fps`, and no GPU particles: the game has none).
func settle(frames: int = -1) -> void:
	var many: int = settle_frames if frames < 0 else frames
	RenderingServer.render_loop_enabled = false
	await super.settle(maxi(many - 1, 0))
	RenderingServer.render_loop_enabled = true
	await super.settle(mini(many, 1))


func wait_for(condition: Callable, frames: int = 120) -> bool:
	RenderingServer.render_loop_enabled = false
	var met: bool = await super.wait_for(condition, frames)
	RenderingServer.render_loop_enabled = true
	return met


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(preload("res://content/rooms/castle/castle_round/castle_round.tres")):
		return
	_wizard.health.invincible = true
	for layer: Node in root.find_children("*", "CanvasLayer", true, false):
		if String(layer.name).to_lower().contains("hud"):
			(layer as CanvasLayer).visible = false
	_boss = _foe(SNUFFER, DIAL)
	var part: String = OS.get_environment("SHOTS_PART")
	await _light(&"lit")
	await settle(40)
	if part in ["", "snuff"]:
		await _snuffs()
	if part in ["", "turn"]:
		await _turns()
	if part in ["", "puff"]:
		await _casts("snuffer_puffs", PUFF, Vector2(-110.0, 20.0), 5, 10)
	if part in ["", "smoke"]:
		await _casts("snuffer_smokes", SMOKE, Vector2(140.0, 20.0), 5, 11)
	for one: Array in [["left", Vector2(-96.0, 6.0)], ["right", Vector2(96.0, 6.0)], ["down", Vector2(16.0, 96.0)], ["up", Vector2(-14.0, -96.0)]]:
		if part in ["", "cap", one[0]]:
			await _casts("snuffer_cap_%s" % one[0], CAP, one[1], 5, 12)
	if part in ["", "half"]:
		await _wakes()
	if part in ["", "first"]:
		await _first_dark()
	if part in ["", "late"]:
		await _late()
	if part in ["", "dark"]:
		await _dark()
	if part in ["", "dies", "falls"]:
		await _dies()
	if part == "caught":
		await _caught()


## Every candle of the room to `state`.
func _light(state: StringName) -> void:
	for body: Actor in _candles():
		_boss.events.prop_state_requested.emit(body.id, state)
	await settle(2)


func _candles() -> Array[Actor]:
	var found: Array[Actor] = []
	var ids := PackedInt32Array()
	for n in _boss.actors.all_ids(ids):
		var body := _boss.actors.node_of(ids[n]) as Actor
		if body != null and body.prop != null and body.state_triggers != null:
			found.append(body)
	return found


## The hand it holds staff number `staff` of its list in (ActorsScript.NONE's like: none, which winds nothing up).
func _hand(staff: int) -> int:
	return AIAttackPlans.hand_of((_boss.home_controller as AIController).brain, staff)


## The body at the middle, the wizard `off` from it, until it winds up its attack `staff`.
func _wait_cast(staff: int, off: Vector2) -> void:
	var brain: AIBrain = (_boss.home_controller as AIController).brain
	# (One it is at now is half over.)
	await wait_for(func() -> bool: return not _boss.caster.is_winding(_hand(staff)), 600)
	await wait_for(func() -> bool:
		if _boss.snuffing.stage == Snuffing.Stage.NONE:
			_boss.set_place(DIAL)
		_wizard.set_place(_boss.place() + off)
		if brain.state != AIBrain.State.ATTACK:
			for at in brain.profile.attack_plans.size():
				var plan: AttackPlan = brain.profile.attack_plans[at]
				var asked: bool = plan.staffs.has(staff)
				brain.attack_from[at] = 0.0 if asked else brain.clock + 2.0
				if asked:
					brain.attack_next = at
		return _boss.caster.is_winding(_hand(staff)), 6000)


func _snuffs() -> void:
	await shot("snuffer_room")
	_wizard.set_place(DIAL + Vector2(0.0, 60.0))
	await wait_for(func() -> bool: return _boss.snuffing.stage == Snuffing.Stage.LOWERS, 3000)
	var found: Array[Image] = await _bigs(7, 8)
	await wait_for(func() -> bool: return _boss.snuffing.stage == Snuffing.Stage.COVERS, 120)
	found.append_array(await _bigs(5, 5))
	await shot("snuffer_covers")
	await wait_for(func() -> bool: return _boss.snuffing.stage == Snuffing.Stage.RAISES, 200)
	found.append_array(await _bigs(4, 12))
	save(_grid(found), "snuffer_snuffs")
	for n in 5:
		await wait_for(func() -> bool: return _boss.snuffing.stage == Snuffing.Stage.LOWERS, 3000)
		await wait_for(func() -> bool: return _boss.snuffing.stage != Snuffing.Stage.LOWERS, 300)
	await settle(150)
	await shot("snuffer_room_out")


## To the other side of it and back, an eye blink of a walk.
func _turns() -> void:
	var brain: AIBrain = (_boss.home_controller as AIController).brain
	_boss.set_place(DIAL)
	_wizard.set_place(DIAL + Vector2(-120.0, 10.0))
	await wait_for(func() -> bool: return (_boss.home_controller as AIController).brain.state != AIBrain.State.ATTACK and _boss.snuffing.stage == Snuffing.Stage.NONE, 600)
	await _light(&"lit")
	for n in 110:
		brain.attack_due = brain.clock + 5.0
		await settle(1)
	_wizard.set_place(_boss.place() + Vector2(120.0, 10.0))
	save(_grid(await _bigs(16, 4)), "snuffer_turns")


## The cast of its staff `staff` at a wizard `off` from it: `before` pictures of the wind-up, the rest from the blow on.
func _casts(name: String, staff: int, off: Vector2, before: int, every: int) -> void:
	_crop = SLAM if staff == CAP else BIG
	_crop_off = Vector2(0.0, -46.0) + off * 0.35 if staff == CAP else ABOVE
	var dark: bool = RoomLights.count(_boss, 1) == 0
	await _wait_cast(staff, off)
	if not dark:
		# (What it cast before this one has put some out.)
		await _light(&"lit")
	var found: Array[Image] = await _bigs(before, every)
	await wait_for(func() -> bool: return not _boss.caster.is_winding(_hand(staff)), 120)
	found.append_array(await _bigs(5, 3))
	await shot(name + "_seen")
	found.append_array(await _bigs(6, 7))
	save(_grid(found), name)
	_crop = BIG
	_crop_off = ABOVE
	await settle(30)


func _bigs(count: int, every: int) -> Array[Image]:
	var found: Array[Image] = []
	for n in count:
		found.append(crop_round(await grab(), on_screen(_boss.global_position + _crop_off), _crop))
		await settle(every - 1)
	return found


## The pictures four in a row, at the game's own size.
func _grid(cells: Array[Image]) -> Image:
	var cell: Vector2i = cells[0].get_size() + Vector2i(2, 2)
	var sheet := Image.create_empty(cell.x * 4, cell.y * ceili(cells.size() / 4.0), false, Image.FORMAT_RGB8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, cells[n].get_size()), Vector2i(n % 4, n / 4) * cell)
	return sheet


## Half its health is gone, and the bell it then has.
func _wakes() -> void:
	_boss.health.health = _boss.health.max_health * 0.45
	await wait_for(func() -> bool: return _boss.seen.is_transitioning(), 900)
	save(_grid(await _bigs(12, 7)), "snuffer_wakes")
	await _wait_cast(BELL, Vector2(110.0, 30.0))
	var found: Array[Image] = await _bigs(4, 14)
	await wait_for(func() -> bool: return not _boss.caster.is_winding(_hand(BELL)), 120)
	found.append_array(await _bigs(4, 5))
	await settle(40)
	await shot("snuffer_bell_seen")
	found.append_array(await _bigs(4, 24))
	save(_grid(found), "snuffer_bell")


## The whole picture so often, each `gap` frames after the last, half as big.
func _wides(many: int, gap: int) -> Array[Image]:
	var found: Array[Image] = []
	for n in many:
		var image: Image = await grab()
		image.resize(image.get_width() / 2, image.get_height() / 2, Image.INTERPOLATE_NEAREST)
		found.append(image)
		await settle(gap)
	return found


## Half its health is gone: it draws a breath, and puts every candle out; then it hunts.
func _first_dark() -> void:
	_boss.set_place(DIAL + Vector2(40.0, 30.0))
	_wizard.set_place(DIAL + Vector2(-60.0, 10.0))
	_boss.health.health = _boss.health.max_health * 0.45
	await wait_for(func() -> bool: return _boss.seen.is_transitioning(), 900)
	# (It is no enemy of Flow's here, so its room is told of what it asks by hand.)
	(_flow.get(&"prop_calls") as PropCalls).add(_boss, SNUFFER.phases[0].props[0], 0, int(_flow.call(&"_room_at", _boss.place())))
	save(_grid(await _wides(16, 12)), "snuffer_round_out")
	await _wait_cast(CAP, Vector2(-100.0, 10.0))
	save(_grid(await _wides(12, 9)), "snuffer_first_hunt")
	await wait_for(func() -> bool: return _candles().all(func(one: Actor) -> bool: return one.state_triggers.state_id() != &"stifled"), 500)
	save(_grid(await _wides(4, 30)), "snuffer_glints")


## Every candle out: it hunts, and one candle calls it back.
func _dark() -> void:
	await _light(&"unlit")
	_boss.set_place(DIAL)
	_wizard.set_place(DIAL + Vector2(-150.0, 30.0))
	await settle(70)
	await shot("snuffer_dark")
	await _casts("snuffer_hunts", 2, Vector2(100.0, 10.0), 5, 12)
	for body: Actor in _candles().slice(0, 2):
		_boss.events.prop_state_requested.emit(body.id, &"lit")
	await settle(50)
	await shot("snuffer_relit")


## It goes out in the dark, and the hours come back one by one (`SHOTS_PART=falls`: with the candles lit).
func _caught() -> void:
	_wizard.set_place(DIAL + Vector2(0.0, 60.0))
	await wait_for(func() -> bool: return _boss.snuffing.stage == Snuffing.Stage.COVERS, 3000)
	await settle(20)
	var fell: Vector2 = _boss.global_position + ABOVE
	_boss.combat.hit(_wizard.id, _boss, 100000.0)
	var found: Array[Image] = []
	for n in 16:
		found.append(crop_round(await grab(), on_screen(fell), BIG))
		await settle(8 if n < 12 else 30)
	save(_grid(found), "snuffer_caught")


func _dies() -> void:
	if OS.get_environment("SHOTS_PART") != "falls":
		await _light(&"unlit")
	_boss.set_place(DIAL)
	_wizard.set_place(DIAL + Vector2(120.0, 40.0))
	await settle(70)
	var fell: Vector2 = _boss.global_position + ABOVE
	_boss.combat.hit(_wizard.id, _boss, 100000.0)
	var found: Array[Image] = []
	for n in 16:
		found.append(crop_round(await grab(), on_screen(fell), BIG))
		if n in [4, 7, 10, 13]:
			await shot("snuffer_hours_%d" % n)
		await settle(11 if n < 12 else 30)
	save(_grid(found), "snuffer_dies")


## What its second half adds: rows of flames and smoke from both sides, and the hours struck from the dial's middle.
func _late() -> void:
	_boss.health.health = minf(_boss.health.health, _boss.health.max_health * 0.45)
	await wait_for(func() -> bool: return _boss.phases.current == 0 and not _boss.seen.is_transitioning(), 900)
	await _wait_cast(ROWS, Vector2(0.0, 90.0))
	save(_grid(await _wides(8, 24)), "snuffer_rows")
	await _wait_cast(CLOCK, Vector2(0.0, 90.0))
	save(_grid(await _wides(8, 24)), "snuffer_strikes")
