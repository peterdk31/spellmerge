extends "res://tests/screenshots/shot_flyers.gd"
## The Lost Shore's rooms in play (docs/milestones/third-place.md, "White noon, green cave"), for looking at each
## whole: its floor, its sea, its light and its props, with nobody in the way.
##
## - `shore_whole_<id>`: the whole room, put together from as many screens as it takes, the HUD off;
## - with `--calm`: `shore_calm_<id>`, one screen as a player sees it;
## - with `--fight`: `shore_fight_<id>_a` and `_b`, its own foes and the wizard's fire, frost and storm; where there
##   is a sea its foam's line (`_foam`), its wave (`_wave`) and what it leaves (`_after`) too.
##
## `-- --rooms=shore_long,jungle_ring` takes those alone; `--mirror=1` (across), `2` (down) or `3` (both) shows
## `shore_whole_<id>_m<n>`, the floor and the sea of the room laid so (its props are not stood).

const RoomScan := preload("res://tests/content/rooms/room_scan.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const BIOME: StringName = &"shore"
const SCREEN_WORLD := Vector2(640.0, 360.0)
const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const ELEMENTS: Array[StringName] = [&"fire", &"frost", &"storm"]
const FOES_BEACH: PackedStringArray = ["paddle", "parasol", "palm_crook", "paddle", "splinter"]
const FOES_JUNGLE: PackedStringArray = ["blowpipe", "torch", "rain_stick", "blowpipe", "palm_crook"]
## Frames drawn before a picture (`_pass`).
const DRAWN: int = 24
## Where a mirrored copy of a room is laid, out of the way of the one in play.
const ASIDE := Vector2(4000.0, 0.0)

var _args: Dictionary[String, String] = {}


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat", "Spells", "Hud"]):
		return
	for argument: String in OS.get_cmdline_user_args():
		_args[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	root.get_node("Feel").call("set_spell_light", true)
	var only: PackedStringArray = _args.get("rooms", "").split(",", false)
	for item: Resource in (root.get_node("Registry") as RegistryScript).get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != BIOME or room.scene == null or (not only.is_empty() and not only.has(String(room.id))):
			continue
		if not await _enter(room):
			return
		if _args.has("mirror"):
			await _mirrored(room, int(_args["mirror"]))
		else:
			await _whole(room.places().size, Vector2.ZERO, "shore_whole_%s" % room.id)
		if _args.has("calm"):
			_hud(true)
			_wizard.set_place(_stand(room))
			await _pass(150)
			await shot("shore_calm_%s" % room.id)
		if _args.has("fight"):
			_hud(true)
			await _fight(room)


## `frames` steps of the game, drawn only at the end: `DRAWN` of them, for a floor is baked a tile a drawn frame. It needs
## `--fixed-fps` (as every shot is run), so a step is a step drawn or not; take it out if the game gets GPU particles.
func _pass(frames: int) -> void:
	RenderingServer.render_loop_enabled = false
	await settle(maxi(frames - DRAWN, 1))
	RenderingServer.render_loop_enabled = true
	await settle(mini(frames, DRAWN))


## The middle of its players' spawns.
func _stand(room: RoomBase) -> Vector2:
	var sum := Vector2.ZERO
	for at: Vector2 in room.places().player_spawns:
		sum += at
	return sum / float(room.places().player_spawns.size())


func _enter(room: RoomBase) -> bool:
	_flow.set("run_id_to_play", PinnedRun.pin(root.get_node("Registry"), room, &"", RoomKind.FILL_NONE))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", 0) != null, 600):
		fail("%s did not start" % room.id)
		return false
	_wizard = _flow.call("get_wizard", 0) as Actor
	_wizard.health.max_health = 1.0e6
	_wizard.health.health = 1.0e6
	await _pass(120)
	for body: Variant in (_flow.get("_enemies") as Array) + (_flow.call("dummies") as Array):
		if is_instance_valid(body):
			(body as Node).queue_free()
	var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
	if run != null:
		run.wait = 1.0e9
	await _pass(60)
	return true


func _hud(on: bool) -> void:
	root.get_node("Hud").set("visible", on)


## The world from `corner` on, `size` big, from screens side by side.
func _whole(size: Vector2, corner: Vector2, named: String) -> void:
	_hud(false)
	var whole := Image.create_empty(int(size.x) * 2, int(size.y) * 2, false, Image.FORMAT_RGB8)
	for y in ceili(size.y / SCREEN_WORLD.y):
		for x in ceili(size.x / SCREEN_WORLD.x):
			var middle: Vector2 = ((Vector2(x, y) + Vector2(0.5, 0.5)) * SCREEN_WORLD).min(size - SCREEN_WORLD * 0.5).max(SCREEN_WORLD * 0.5)
			_wizard.set_place(corner + middle)
			await _pass(70)
			var screen: Image = await grab()
			screen.convert(Image.FORMAT_RGB8)
			var from: Vector2 = root.get_canvas_transform().affine_inverse() * Vector2.ZERO - corner
			whole.blit_rect(screen, Rect2i(Vector2i.ZERO, screen.get_size()), Vector2i((from * 2.0).round()))
	save(whole, named)


func _mirrored(room: RoomBase, mirror: int) -> void:
	var layout := room.build() as Node2D
	layout.position = ASIDE
	layout.set_meta(PieceShape.GROUND_MIRROR_META, Vector2i(mirror & 1, mirror >> 1))
	_wizard.get_parent().add_child(layout)
	EventBus.of(root).piece_laid.emit(room.id, 90, layout)
	RoomPlaces.strip(layout)
	await _pass(120)
	await _whole(room.places().size, ASIDE, "shore_whole_%s_m%d" % [room.id, mirror])
	layout.queue_free()


func _fight(room: RoomBase) -> void:
	EventBus.of(root).enemy_telegraphs_changed.emit(true)
	var spells: Node = root.get_node("Spells")
	var stood: Vector2 = _stand(room)
	var kinds: PackedStringArray = FOES_BEACH if room.tide != null else FOES_JUNGLE
	var spawns: PackedVector2Array = room.places().enemy_spawns
	for n in mini(kinds.size(), spawns.size()):
		_foe(ResourceLoader.load("res://content/enemies/%s/%s.tres" % [kinds[n], kinds[n]]) as EnemyBase, spawns[n].lerp(stood, 0.35))
	for n in ELEMENTS.size():
		spells.call("install_staff", _wizard.id, n + 1, spells.call("compile_staff", [ELEMENTS[n], &"bolt"] as Array[StringName], STAFF))
	_wizard.set_place(stood)
	var run: TideRun = root.get_node("Tide").call("run_of", 0) as TideRun
	await settle(60)
	for beat in 13:
		_wizard.set_place(stood)
		spells.call("cast_staff", _wizard.id, 1 + beat % 3, stood, Vector2.from_angle(-0.5 * PI + 0.9 * float(beat % 7 - 3)), 100.0)
		await settle(8)
		if beat == 6:
			await shot("shore_fight_%s_a" % room.id)
	await shot("shore_fight_%s_b" % room.id)
	if run == null or room.tide == null:
		return
	run.wait = run.clock + 0.1
	await wait_for(func() -> bool: return run.phase == TideRun.Phase.COMING, 120)
	for told: Array in [["foam", room.tide.warn * 0.8], ["wave", room.tide.warn + 0.55], ["after", room.tide.warn + 2.6]]:
		await wait_for(func() -> bool: return run.clock >= float(told[1]) or run.phase != TideRun.Phase.COMING, 400)
		_wizard.set_place(stood)
		save(await grab(), "shore_fight_%s_%s" % [room.id, told[0]])
	run.wait = 1.0e9
