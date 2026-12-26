extends "res://tests/screenshots/shot_shore_rooms.gd"
## A fountain's room in play with its pool, whatever its basin (`RoomBase.basin`): `fountain_full_<id>`, `_sinking_`, `_half_` and
## `_dry_`, its pool close up; and `fountain_party_<id>`, four wizards round it. With `--whole`:
## `fountain_whole_<id>`, the whole room with its pool full, alone. `-- --rooms=shore_fountain,crypt_fountain` takes those alone (else every room of kind `fountain`);
## `--mirror=1` (across), `2` (down) or `3` (both) lays it so and adds `_m<n>`; `--still` takes the full pool alone.

const PARTY_AT: PackedVector2Array = [Vector2(-22, 6), Vector2(14, -6), Vector2(-60, 40), Vector2(56, 4)]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Rewards", "Hud"]):
		return
	for argument: String in OS.get_cmdline_user_args():
		_args[argument.get_slice("=", 0).trim_prefix("--")] = argument.get_slice("=", 1)
	_flow = root.get_node("Flow")
	for seat in 4:
		root.get_node("PlayerInput").call("add_virtual_device", seat)
	root.get_node("Feel").call("set_spell_light", true)
	var only: PackedStringArray = _args.get("rooms", "").split(",", false)
	for item: Resource in (root.get_node("Registry") as RegistryScript).get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.scene == null or not room.hosts(&"fountain") or (not only.is_empty() and not only.has(String(room.id))):
			continue
		if not await _enter(room):
			return
		await _pool(room)


func _laid(room: RoomBase) -> BiomeMap:
	var map := BiomeMap.new()
	map.add_room(room.id, Vector2.ZERO, int(_args.get("mirror", "0")), &"fountain")
	map.work_out_depths()
	return map


func _pool(room: RoomBase) -> void:
	var named: String = "%s%s" % [room.id, "_m%s" % _args["mirror"] if _args.has("mirror") else ""]
	var places: RoomPlaces = room.places().placed_in(Vector2.ZERO, int(_args.get("mirror", "0")), PieceShape.of_room(room).size)
	var middle: Vector2 = places.zone_rects[places.zone_names.find(&"fountain")].get_center()
	var beside: Vector2 = middle + Vector2(0.0, 74.0)
	_stand_all(PackedVector2Array([beside]))
	await _pass(150)
	var rewards: Node = root.get_node("Rewards")
	var most: float = float(rewards.call(&"pool_left", 0))
	if most <= 0.0:
		fail("%s has no pool" % room.id)
		return
	if _args.has("whole"):
		await _whole(PieceShape.of_room(room).size, "fountain_whole_%s" % named)
		return
	_hud(false)
	await _close(middle, "fountain_full_%s" % named)
	if _args.has("still"):
		return
	_hud(true)
	var spread := PackedVector2Array()
	for by in PARTY_AT:
		spread.append(middle + by)
	_stand_all(spread)
	await _pass(60)
	save(await grab(), "fountain_party_%s" % named)
	for told: Array in [["sinking", most * 0.86], ["half", most * 0.5], ["dry", 0.0]]:
		_stand_all(PackedVector2Array([middle]))
		# Not drawn while they drink: it needs `--fixed-fps`; take it out if the game gets GPU particles.
		RenderingServer.render_loop_enabled = false
		for i in 1200:
			if float(rewards.call(&"pool_left", 0)) <= float(told[1]):
				break
			_wizard.health.health = 1.0
			await settle(1)
		RenderingServer.render_loop_enabled = true
		_wizard.health.health = _wizard.health.max_health
		_stand_all(PackedVector2Array([beside]))
		await _pass(150)
		_hud(false)
		await _close(middle, "fountain_%s_%s" % [told[0], named])


func _go(at: Vector2) -> void:
	_stand_all(PackedVector2Array([at]))


## Each seat's wizard at its place of `at`, the last place for all the rest.
func _stand_all(at: PackedVector2Array) -> void:
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.set_place(at[mini(seat, at.size() - 1)])


func _close(middle: Vector2, named: String) -> void:
	save_crop(await grab(), on_screen(middle), named, Vector2i(176, 144), 3)
