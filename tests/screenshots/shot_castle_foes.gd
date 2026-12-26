extends "res://tests/support/screenshot.gd"
## The castle's five foes at work in its dark hall (docs/milestones/wizards-castle.md, CS3): a strip of moments each,
## from left to right its wind-up, its blow and its weak moment; the upper row with only the first candle lit, the
## lower with all.
##
## - `castle_foes_candelabra`: its three flames thrown, dark, lit again one by one;
## - `castle_foes_latchkey`: its run into a pillar, stuck and out again;
## - `castle_foes_feather_duster`: a candle put out; `castle_foes_door_knocker`: its three knocks and its waiting;
## - `castle_foes_snow_globe`: shaken, its snow and the flakes settling;
## - `castle_foes_line`: all five side by side, plain and elite; `castle_foes_crowd`: forty of them.
##
## `SHOTS_PART=latchkey,line`: those alone.

const TRIAL: StringName = &"castle_trial"
const IDS: Array[String] = ["candelabra", "latchkey", "feather_duster", "door_knocker", "snow_globe"]
const GAP: int = 4
const SOLID: float = 1.0e6
## What a strip shows round the foe (half, layout px), and how far over its feet its middle is.
const HALF: Vector2i = Vector2i(72, 60)
const OVER: Vector2 = Vector2(0.0, -30.0)
## Open floor in the hall.
const CLEAR: Vector2 = Vector2(640.0, 400.0)
const MOST: int = 9

var _flow: Node = null
var _wizard: Actor = null


func _init() -> void:
	pin_room = false


func _wants(part: String) -> bool:
	var asked: String = OS.get_environment("SHOTS_PART")
	return asked == "" or asked.split(",").has(part)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var registry: Node = root.get_node("Registry")
	_flow.set("run_id_to_play", PinnedRun.pin(registry, registry.call("get_resource", &"rooms", TRIAL) as RoomBase, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0):
		fail("no run in the hall")
		return
	await settle(120)
	_wizard = _flow.call("get_wizard", 0) as Actor
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	_wizard.health.max_health = SOLID
	_wizard.health.health = SOLID
	for id in IDS:
		if _wants(id):
			save(_sheet([await _attack(id, false), await _attack(id, true)]), "castle_foes_%s" % id)
	if _wants("line"):
		await _line()
	if _wants("crowd"):
		await _crowd()


## Where a foe stands and where its wizard does: the Latchkey with a pillar past the wizard, the Duster by a candle.
func _places(id: String) -> PackedVector2Array:
	match id:
		"latchkey":
			var wall: Actor = _nearest(CLEAR)
			return [wall.place() + Vector2(132.0, 0.0), wall.place() + Vector2(44.0, 0.0)]
		"feather_duster":
			var candle: Actor = _candles()[0]
			return [candle.place() + Vector2(74.0, 20.0), candle.place() + Vector2(190.0, 40.0)]
		"door_knocker":
			return [CLEAR, CLEAR + Vector2(46.0, 6.0)]
	return [CLEAR, CLEAR + Vector2(104.0, 10.0)]


## One attack of `id` in moments: its wind-up in three, its blow in two, and its weak moment to its end.
func _attack(id: String, lit: bool) -> Array[Image]:
	_light(99 if lit else 1)
	var places: PackedVector2Array = _places(id)
	_wizard.set_place(places[1])
	await settle(70)
	var foe: Actor = _foe(id, places[0])
	var strip: Array[Image] = []
	if not await wait_for(func() -> bool: return foe.seen.is_telegraphing() and foe.seen.telegraph_progress() < 0.1, 900):
		print("SHOT: %s wound nothing up" % id)
		return strip
	foe.set_place(places[0])
	for share: float in [0.45, 0.92]:
		await wait_for(func() -> bool: return not foe.seen.is_telegraphing() or foe.seen.telegraph_progress() >= share, 120)
		if id == "latchkey" and share > 0.5:
			# It steps aside once the lane stands still, as a player should.
			_wizard.set_place(places[1] + Vector2(0.0, -60.0))
		strip.append(await _view(foe))
	if id == "door_knocker":
		for knock in 2:
			await wait_for(func() -> bool: return not foe.seen.is_telegraphing(), 120)
			await settle(7)
			strip.append(await _view(foe))
			await wait_for(func() -> bool: return foe.seen.is_telegraphing() and foe.seen.telegraph_progress() >= 0.9, 120)
	await wait_for(func() -> bool: return not foe.seen.is_telegraphing(), 120)
	for frames: int in [3, 7]:
		await settle(frames)
		strip.append(await _view(foe))
	await wait_for(func() -> bool: return foe.seen.opens_by() != &"", 40)
	while strip.size() < MOST:
		await settle(170 / (MOST - 4))
		strip.append(await _view(foe))
	foe.queue_free()
	await settle(60)
	return strip


func _line() -> void:
	_light(99)
	_wizard.set_place(CLEAR + Vector2(0.0, 250.0))
	await settle(60)
	var rows: Array = []
	for elite: bool in [false, true]:
		for at in IDS.size():
			var foe: Actor = _foe(IDS[at], CLEAR + Vector2((at - 2) * 66.0, 104.0), elite)
			foe.add_to_group(&"shot_line")
		# (An elite's ring is whole a quarter of a second after it is in.)
		for frame in 40:
			for at in IDS.size():
				(get_nodes_in_group(&"shot_line")[at] as Actor).set_place(CLEAR + Vector2((at - 2) * 66.0, 104.0))
			await settle(1)
		rows.append([crop_round(await grab(), on_screen(CLEAR + Vector2(0.0, 70.0)), Vector2i(176, 56))])
		for foe: Node in get_nodes_in_group(&"shot_line"):
			foe.queue_free()
		await settle(40)
	save(_sheet(rows), "castle_foes_line")


func _crowd() -> void:
	_light(6)
	_wizard.set_place(CLEAR)
	await settle(70)
	for i in 40:
		var way: Vector2 = Vector2.from_angle(TAU * float(i) / 40.0 + 0.1)
		_foe(IDS[i % 5], CLEAR + way * Vector2(80.0 + 40.0 * float(i % 5), 50.0 + 24.0 * float(i % 5)), i % 8 == 3)
	await settle(100)
	await shot("castle_foes_crowd")


func _foe(id: String, at: Vector2, elite: bool = false) -> Actor:
	var data := root.get_node("Registry").call("get_resource", &"enemies", StringName(id)) as EnemyBase
	var body := RoomContents.make_body(data, elite) as Actor
	if elite:
		# What makes it one, as Flow gives it (its rolled staffs are not shown).
		body.elite_card = &"bigger"
	root.add_child(body)
	body.set_place(at)
	body.health.max_health = SOLID
	body.health.health = SOLID
	return body


func _bodies() -> Array[Actor]:
	var found: Array[Actor] = []
	for body: Variant in _flow.get("contents").bodies:
		if is_instance_valid(body) and body is Actor and (body as Actor).prop != null:
			found.append(body as Actor)
	return found


func _candles() -> Array[Actor]:
	return _bodies().filter(func(body: Actor) -> bool: return body.prop.id == &"hall_candle")


## The solid prop that is no candle nearest `at`.
func _nearest(at: Vector2) -> Actor:
	var solid: Array[Actor] = _bodies().filter(func(body: Actor) -> bool: return body.prop.id != &"hall_candle" and body.prop.has_footprint())
	solid.sort_custom(func(a: Actor, b: Actor) -> bool: return a.place().distance_to(at) < b.place().distance_to(at))
	return solid[0]


func _light(count: int) -> void:
	var at: int = 0
	for candle in _candles():
		candle.state_triggers.enter(&"lit" if at < count else &"unlit")
		at += 1


func _view(foe: Actor) -> Image:
	if foe.data.id == &"snow_globe":
		# As wide as its throw, with where it lands.
		return crop_round(await grab(), on_screen(foe.global_position + OVER + Vector2(52.0, 10.0)), HALF + Vector2i(44, 0))
	return crop_round(await grab(), on_screen(foe.global_position + OVER), HALF)


## The strips under each other.
func _sheet(rows: Array) -> Image:
	var cell: Vector2i = (rows[0][0] as Image).get_size()
	var most: int = rows.map(func(row: Array) -> int: return row.size()).max()
	var sheet := Image.create_empty((cell.x + GAP) * most, (cell.y + GAP) * rows.size(), false, (rows[0][0] as Image).get_format())
	sheet.fill(Color(0.05, 0.05, 0.07))
	for r in rows.size():
		for i in (rows[r] as Array).size():
			sheet.blit_rect(rows[r][i], Rect2i(Vector2i.ZERO, cell), Vector2i((cell.x + GAP) * i, (cell.y + GAP) * r))
	return sheet
