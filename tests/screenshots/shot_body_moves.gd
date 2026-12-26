extends "res://tests/screenshots/shot_flyers.gd"
## How a boss moves besides its casts, filmed frame by frame at the game's own pace (`SHOTS_BOSS`, the Rake by default):
##
## - `moves_<boss>`: it stands, walks right, turns and walks left, up and down, and stops; every fourth frame.
## - `fights_<boss>`: its own fight against a wizard who treads where it lies; every sixth frame.
##
## Printed a frame: where its foot stands in the world and how far each piece turned since the last, so a foot that
## slides and a piece that jumps show as numbers. `SHOTS_CLIP=1` saves every second frame too (`moves_<n>`, `fights_<n>`,
## 30 a second); `SHOTS_PART=moves` or `fights`: that alone.

const Told := preload("res://tests/support/told_controller.gd")
const OPEN: Vector2 = Vector2(450.0, 290.0)
const AROUND: Vector2i = Vector2i(190, 150)
const OVER: Vector2 = Vector2(0.0, -70.0)
## What it is told: the way it goes, and for how many frames.
const WALK: Array[Array] = [[Vector2.ZERO, 50], [Vector2.RIGHT, 100], [Vector2.LEFT, 110], [Vector2.ZERO, 40], [Vector2.DOWN, 60], [Vector2.UP, 60], [Vector2.ZERO, 50]]
const FOUGHT: int = 900

var _shown: PackedFloat32Array = PackedFloat32Array()


func take() -> void:
	if not need(["PlayerInput", "Flow", "Registry", "Feel", "Combat"]):
		return
	_flow = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not await _start(preload("res://content/rooms/gardens/rake_lawn/rake_lawn.tres")):
		return
	var asked: String = OS.get_environment("SHOTS_BOSS")
	var id: StringName = StringName(asked) if asked != "" else &"rake"
	var body: Actor = _foe(root.get_node("Registry").call("get_resource", &"bosses", id) as EnemyBase, OPEN)
	_wizard.health.invincible = true
	_wizard.set_place(OPEN + Vector2(170.0, -50.0))
	await settle(260)
	var part: String = OS.get_environment("SHOTS_PART")
	if part != "fights":
		await _moves(body, id)
	if part != "moves":
		await _fights(body, id)


func _moves(body: Actor, id: StringName) -> void:
	var told := Told.new()
	root.add_child(told)
	var home: ActorController = body.controller
	body.drive(told)
	body.set_place(OPEN)
	await settle(60)
	var found: Array[Image] = []
	var n: int = 0
	for leg: Array in WALK:
		for i: int in leg[1]:
			body.intent.move = leg[0]
			if not (leg[0] as Vector2).is_zero_approx():
				body.intent.aim = leg[0]
			await _frame(body, "moves", n, 8, found)
			n += 1
	save(_sheet_of(found, 8), "moves_%s" % id)
	body.drive(home)
	told.queue_free()


## The wizard keeps in front of it, treads on it once it lies, and steps aside every other time.
func _fights(body: Actor, id: StringName) -> void:
	var found: Array[Image] = []
	var lain: int = 0
	var was: int = 0
	body.set_place(OPEN)
	for n in FOUGHT:
		var stage: int = body.ambush.stage if body.ambush != null else 0
		if stage != was and stage == Ambush.Stage.LIES:
			lain += 1
		was = stage
		var way: Vector2 = Vector2.RIGHT
		if stage == Ambush.Stage.LIES or stage == Ambush.Stage.SPRUNG:
			_wizard.set_place(body.global_position + way * (92.0 if stage == Ambush.Stage.LIES or lain % 2 == 1 else 190.0))
		elif stage == Ambush.Stage.NONE and n % 240 < 120:
			_wizard.set_place(OPEN + Vector2(170.0, 20.0))
		elif stage == Ambush.Stage.NONE:
			_wizard.set_place(body.global_position + Vector2(70.0, 10.0))
		await _frame(body, "fights", n, 12, found)
	save(_sheet_of(found, 9), "fights_%s" % id)


func _frame(body: Actor, called: String, n: int, every: int, found: Array[Image]) -> void:
	await settle(1)
	_tell(body, n)
	var clip: bool = OS.get_environment("SHOTS_CLIP") != ""
	if n % every != 0 and not (clip and n % 2 == 0):
		return
	var picture: Image = crop_round(await grab(), on_screen(OPEN + OVER), AROUND)
	if n % every == 0:
		found.append(picture)
	if clip:
		save(picture, "%s_%04d" % [called, n / 2])


func _tell(body: Actor, n: int) -> void:
	var look: CreatureLook = body.find_children("*", "CreatureLook", true, false)[0] as CreatureLook
	var turns := PackedFloat32Array()
	var said: String = ""
	for part in look.parts():
		var turn: float = rad_to_deg(part.global_rotation)
		var at: int = turns.size()
		turns.append(turn)
		if at < _shown.size() and absf(angle_difference(deg_to_rad(_shown[at]), deg_to_rad(turn))) > deg_to_rad(12.0):
			said += " %s %.0f" % [part.name, rad_to_deg(angle_difference(deg_to_rad(_shown[at]), deg_to_rad(turn)))]
	_shown = turns
	var foot: BodyPart = look.parts()[0]
	print("%4d at %6.1f,%6.1f foot %6.1f,%6.1f turn %6.1f tall %.3f wind %d stage %d%s" % [n, body.global_position.x, body.global_position.y, foot.global_position.x, foot.global_position.y, rad_to_deg(foot.global_rotation), foot.global_scale.y * 2.0, int(body.caster.is_winding(0)), body.ambush.stage if body.ambush != null else 0, "  JUMPS" + said if said != "" else ""])


func _sheet_of(cells: Array[Image], across: int) -> Image:
	var cell: Vector2i = cells[0].get_size()
	var sheet := Image.create_empty(cell.x * across, cell.y * ceili(cells.size() / float(across)), false, Image.FORMAT_RGB8)
	for n in cells.size():
		cells[n].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(cells[n], Rect2i(Vector2i.ZERO, cell), Vector2i(n % across, n / across) * cell)
	sheet.resize(sheet.get_width() / 3, sheet.get_height() / 3, Image.INTERPOLATE_LANCZOS)
	return sheet
