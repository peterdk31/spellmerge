extends "res://tests/screenshots/shot_flyers.gd"
## Every melee blow of the bosses, filmed round the moment it lands (content/bosses/README.md, "A blow"):
##
## - `blow_<boss>_<n>_<attack>`: a wizard stands in its way to the right; the wind-up, then the frames round the cast.
##
## Printed with it, a line a frame: how far its body is tipped and thrown, and when the wizard is hurt, so a body
## that moves after its own hit shows as numbers. `SHOTS_BOSS=rake` films that one alone, `SHOTS_WAY=up` (`down`,
## `left`) films it that way, `SHOTS_BLOW=mow` films only the blows with that in their names, and `SHOTS_CLIP=1` saves every
## frame of them too (`clip_<blow>_<n>`, for a film at the game's own pace).

const Told := preload("res://tests/support/told_controller.gd")
const BOSSES: Array[EnemyBase] = [
	preload("res://content/bosses/rake/rake.tres"),
	preload("res://content/bosses/shears/shears.tres"),
	preload("res://content/bosses/crutch/crutch.tres"),
	preload("res://content/bosses/crutch/cane/cane.tres"),
	preload("res://content/bosses/spade/spade.tres"),
	preload("res://content/bosses/favourite/favourite.tres"),
	preload("res://content/bosses/castaway/castaway.tres"),
	preload("res://content/bosses/fishing_rod/fishing_rod.tres"),
	preload("res://content/bosses/bound_three/bound_three.tres"),
	preload("res://content/bosses/bound_three/cairn_staff/cairn_staff.tres"),
	preload("res://content/bosses/shears/right_half/shears_right.tres"),
	preload("res://content/bosses/old_broom/old_broom.tres"),
]
const MELEE: Array[StringName] = [&"katana", &"claws", &"scythe", &"hammer", &"flail", &"whip", &"javelin"]
const WAYS: Dictionary[String, Vector2] = {"": Vector2.RIGHT, "left": Vector2.LEFT, "up": Vector2.UP, "down": Vector2.DOWN}
const OPEN: Vector2 = Vector2(450.0, 290.0)
const AWAY: float = 78.0
const BLOW_HALF: Vector2i = Vector2i(170, 120)
const OVER: Vector2 = Vector2(30.0, -36.0)
## The frames filmed, counted from the cast.
const WOUND: PackedFloat32Array = [0.3, 0.7]
const FRAMES: PackedInt32Array = [-8, -4, -2, 0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 19, 24, 32, 45]


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(preload("res://content/rooms/gardens/rake_lawn/rake_lawn.tres")):
		return
	var asked: String = OS.get_environment("SHOTS_BOSS")
	for data in BOSSES:
		if asked == "" or asked == String(data.id):
			await _film(data)


func _film(data: EnemyBase) -> void:
	var entries: Array[StaffCards] = data.staffs.duplicate()
	for phase in data.phases:
		entries.append_array(phase.staffs)
	var body: Actor = _foe(data, OPEN)
	var told := Told.new()
	root.add_child(told)
	await settle(200)
	body.drive(told)
	body.health.invincible = true
	var way: String = OS.get_environment("SHOTS_WAY")
	var wanted: String = OS.get_environment("SHOTS_BLOW")
	for at in entries.size():
		if not entries[at].cards.any(func(card: StringName) -> bool: return card in MELEE):
			continue
		var staff: StaffBase = entries[at].staff
		if wanted != "" and not staff.display_name.to_snake_case().contains(wanted):
			continue
		body.set_place(OPEN)
		body.inventory.take_up(entries[at], 0)
		await settle(60)
		_wizard.set_place(OPEN + WAYS[way] * AWAY)
		await settle(20)
		body.set_place(OPEN)
		told.press(body, 0, WAYS[way])
		var called: String = "blow_%s_%d_%s%s" % [data.id, at, staff.display_name.to_snake_case().replace(",", "").replace(" ", "_"), "_" + way if way != "" else ""]
		print("BLOW ", called, " cards ", entries[at].cards)
		await settle(2)
		save(_sheet_of(await _blow(body, ceili(body.caster.wind_left(0) * 60.0), called)), called)
		await settle(100)
	body.queue_free()
	told.queue_free()
	await settle(100)


func _blow(body: Actor, wind: int, called: String) -> Array[Image]:
	var look: CreatureLook = body.find_children("*", "CreatureLook", true, false)[0] as CreatureLook
	var shots: PackedInt32Array = []
	for share in WOUND:
		shots.append(roundi(float(wind) * share) - wind)
	shots.append_array(FRAMES)
	var clip: bool = OS.get_environment("SHOTS_CLIP") != ""
	var found: Array[Image] = []
	var had: float = _wizard.health.health
	for frame in range(-wind, FRAMES[-1] + 1):
		var pose: BodyPose = look.body()
		var limbs: PackedStringArray = []
		for part in look.parts():
			if part is LeanPart:
				limbs.append("%s %.0f" % [part.name, (part as LeanPart).turned])
		if frame >= -12 and frame <= 40:
			print("%4d tip %6.1f thrown %5.1f,%5.1f press %5.2f land %.2f bent %5.1f pose %d %s%s" % [frame, pose.tipped, pose.thrown.x, pose.thrown.y, pose.pressed, pose.landed, pose.bent, pose.pose, " ".join(limbs), "  HURT %.0f" % (had - _wizard.health.health) if _wizard.health.health < had else ""])
		had = _wizard.health.health
		if frame in shots or clip:
			var picture: Image = crop_round(await grab(), on_screen(OPEN + OVER), BLOW_HALF)
			if frame in shots:
				found.append(picture)
			if clip:
				save(picture, "clip_%s_%03d" % [called, frame + wind])
		await settle(1)
	return found


## The pictures at the game's own size, four in a row.
func _sheet_of(cells: Array[Image]) -> Image:
	var cell: Vector2i = cells[0].get_size() + Vector2i(2, 2)
	var sheet := Image.create_empty(cell.x * 4, cell.y * ceili(cells.size() / 4.0), false, Image.FORMAT_RGB8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, cells[n].get_size()), Vector2i(n % 4, n / 4) * cell)
	sheet.resize(sheet.get_width() / 2, sheet.get_height() / 2, Image.INTERPOLATE_LANCZOS)
	return sheet
