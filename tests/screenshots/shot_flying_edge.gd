extends "res://tests/screenshots/shot_katana_storm.gd"
## The sigil Flying Edge in a player's hands (content/sigils/flying_edge/): one cast of each weapon, its edge leaving as the
## blow is over, strips of the crop ahead of the wizard, left to right (`edge_<weapon>`); then with cards on it
## (`edge_homing`, `edge_bounce`, `edge_fire`, `edge_plus_two`). `-- --only=katana` takes one.
const SIGIL: SigilBase = preload("res://content/sigils/flying_edge/flying_edge.tres")
const WEAPONS: Array[StringName] = [&"katana", &"scythe", &"claws", &"hammer", &"javelin", &"whip", &"flail"]
const WITH: Dictionary[String, Array] = {
	"homing": [&"homing", &"javelin"], "bounce": [&"bounce", &"bounce", &"katana"], "fire": [&"fire", &"claws"],
	"frost": [&"frost", &"katana"], "plus_two": [&"plus_two", &"lightning", &"katana"],
}
const AHEAD: Vector2i = Vector2i(140, 64)
const MIDDLE: Vector2 = Vector2(104.0, -4.0)
const SHOWN: int = 6
const EVERY: int = 4
const HELD: int = 4
## Where the crowd stands, far enough to be past every strike.
const CROWD: Array[Vector2] = [Vector2(30.0, 12.0), Vector2(190.0, -44.0), Vector2(214.0, 0.0), Vector2(196.0, 46.0), Vector2(170.0, -70.0)]


func take() -> void:
	if not await stage():
		return
	_wizard.caster.set_sigils(HAND, [SIGIL] as Array[SigilBase])
	for weapon: StringName in WEAPONS:
		await _cast_of([weapon] as Array[StringName], "edge_%s" % weapon)
	for name: String in WITH:
		await _cast_of(Array(WITH[name], TYPE_STRING_NAME, &"", null), "edge_%s" % name)


func _cast_of(cards: Array[StringName], shot_name: String) -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--only=") and shot_name != "edge_" + arg.trim_prefix("--only="):
			return
	var at: Vector2 = _wizard.global_position
	for n in _husks.size():
		_husks[n].set_place(at + CROWD[n])
	_wizard.caster.set_staff(HAND, cards)
	_wizard.caster.set_sigils(HAND, [SIGIL] as Array[SigilBase])
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	_send_away()
	await settle(40)
	_send_away()
	var size: Vector2i = AHEAD * 2 * sheet_scale()
	var sheet := Image.create(size.x * 2, size.y * (SHOWN / 2), false, Image.FORMAT_RGBA8)
	_input.call("send_virtual", 0, &"staff_1", 1.0)
	var edges: StrikeEdges = (root.get_node("Spells") as SpellRuntime)._edges
	# The first picture is the strike's, a moment before its edge leaves; the others the edge's way.
	var shown: int = 0
	var before: Image = null
	for frame in 400:
		if frame == HELD:
			_input.call("send_virtual", 0, &"staff_1", 0.0)
		if shown == 0:
			if edges.waiting() > 0:
				before = await _crop(at)
				continue
			if before == null:
				await physics_frame
				continue
			_lay(sheet, before, shown)
			shown = 1
		_lay(sheet, await _crop(at), shown)
		shown += 1
		if shown >= SHOWN:
			break
		for n in EVERY - 1:
			await physics_frame
	_all_shown(shown, shot_name)
	save(sheet, shot_name)
	_wizard.set_place(at)
	await settle(60)


## The room's own foes do nothing and stand out of the picture.
func _send_away() -> void:
	for node: Node in root.find_children("*", "CharacterBody2D", true, false) + root.find_children("*", "Node2D", true, false):
		var body := node as Actor
		if body == null or body == _wizard or _husks.has(body):
			continue
		var mind: Node = body.get_node_or_null(^"AIController")
		if mind != null:
			mind.queue_free()
		body.set_place(_wizard.global_position + Vector2(-60.0, -160.0))


func _all_shown(shown: int, shot_name: String) -> void:
	if shown < SHOWN:
		fail("%s: no edge left" % shot_name)


func _crop(at: Vector2) -> Image:
	var crop: Image = crop_round(await grab(), on_screen(at + MIDDLE), AHEAD)
	crop.convert(Image.FORMAT_RGBA8)
	return crop


func _lay(sheet: Image, crop: Image, shown: int) -> void:
	@warning_ignore("integer_division")
	sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, crop.get_size()), Vector2i(crop.get_width() * (shown % 2), crop.get_height() * (shown / 2)))
