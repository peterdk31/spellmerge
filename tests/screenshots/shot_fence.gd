extends "res://tests/support/screenshot.gd"
## The builds of the Electric Fence card (content/spells/modifiers/fence/), each cast by a wizard in the
## hub at a crate or two and pictured as a strip of moments, left to right: `fence_<name>`. The last is
## an enemy's cast of the ring, in the enemies' colour and with its gaps (core/spells/fence_gaps.gd). Names after `--` take only those.

const ActorSeats := preload("res://tests/support/actor_seats.gd")
const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const CRATE := preload("res://content/props/crate/idle@2x.svg")
## The hub's open floor (shot_orbit_carriers.gd).
const PLACE: Vector2 = Vector2(560.0, 720.0)
const HALF: Vector2i = Vector2i(100, 100)
const ENEMY: int = -1
## Each: its name, its cards, the ticks after the cast it is pictured at, the middle of the picture and
## the crates from the wizard, who casts it (0, or ENEMY), and how far the wizard walks a tick, casting on.
const STRIPS: Array = [
	["net", [&"fence", &"linger", &"plus_two", &"plus_two", &"bolt"], [30, 50, 70, 130], Vector2(210, 0), [Vector2(199, 14)], 0, 0.0],
	["ring", [&"fence", &"nova", &"rune"], [6, 14, 40, 90], Vector2.ZERO, [Vector2(28, 10)], 0, 0.0],
	["orbit", [&"fence", &"hold", &"nova", &"orbit", &"rune"], [8, 30, 60, 90], Vector2.ZERO, [Vector2(56, 30)], 0, 0.0],
	["lob", [&"on_expire", &"lob", &"fence", &"nova", &"rune"], [20, 50, 70, 100], Vector2(70, 0), [Vector2(100, 0)], 0, 0.0],
	["laid", [&"fence", &"rune"], [30, 70, 110, 150], Vector2(60, 0), [], 0, 1.0],
	["pools", [&"fence", &"plus_two", &"pool"], [10, 30, 60, 110], Vector2(60, 0), [Vector2(60, 0)], 0, 0.0],
	["stream", [&"fence", &"bolt"], [30, 60, 90, 120], Vector2(70, 0), [Vector2(80, 0)], 0, 0.0],
	["front", [&"fence", &"broadside", &"broadside", &"pierce", &"plus_two", &"plus_two", &"bolt"], [8, 16, 24, 34], Vector2(110, 0), [Vector2(140, 14)], 0, 0.0],
	["many", [&"fence", &"nova", &"rune"], [10, 20, 40, 60], Vector2.ZERO, [], 0, 0.0],
	["enemy_ring", [&"fence", &"nova", &"rune"], [6, 14, 40, 90], Vector2.ZERO, [], ENEMY, 0.0],
]

var _input: Node = null
var _spells: Node = null
var _shots: Node = null
var _wizard: Actor = null
var _enemy: int = -1


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle()
	if not need(["PlayerInput", "Flow", "Spells", "Feel", "Projectiles", "Actors"]):
		return
	_input = root.get_node("PlayerInput")
	var flow: Node = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_shots = root.get_node("Projectiles")
	root.get_node("Feel").set("drive_engine", false)
	_input.call("add_virtual_device", 0)
	flow.set(&"mode", &"hub")
	flow.call("start_run", 0)
	await settle(30)
	_wizard = flow.call("get_wizard", 0) as Actor
	if _wizard == null:
		fail("there is no wizard")
		return
	_wizard.health.invincible = true
	var actors: ActorSeats.ActorsScript = ActorSeats.autoload()
	_enemy = ActorSeats.enemy(actors)
	_spells.call("open_caster", _enemy)
	var only: PackedStringArray = OS.get_cmdline_user_args()
	for strip: Array in STRIPS:
		if not only.is_empty() and not only.has(strip[0]):
			continue
		await _take(strip)


func _take(strip: Array) -> void:
	_shots.call("clear")
	var by: int = _enemy if strip[5] == ENEMY else _wizard.id
	var cards: Array[StringName] = []
	cards.assign(strip[1])
	_spells.call("install_staff", by, 3, _spells.call("compile_staff", cards, STAFF))
	_wizard.set_place(PLACE)
	_input.call("send_virtual_aim", 0, Vector2.RIGHT)
	var ready: PackedFloat32Array = _spells.get(&"_cooldown")
	ready.fill(0.0)
	_spells.set(&"_cooldown", ready)
	var crates: Array[Node2D] = []
	for off: Vector2 in strip[4]:
		var crate: Sprite2D = Sprite2D.new()
		crate.texture = CRATE
		crate.scale = Vector2.ONE * 0.5
		_wizard.get_parent().add_child(crate)
		Actor.set_place_of(crate, PLACE + off)
		_shots.call("add_target", crate, 10.0, 1)
		crates.append(crate)
	await settle(20)
	_wizard.set_place(PLACE)
	var times: Array = strip[2]
	var pictures: Array[Image] = []
	for tick in int(times[-1]) + 1:
		var place: Vector2 = PLACE + Vector2(float(strip[6]) * tick, 0.0)
		if strip[6] > 0.0:
			_wizard.set_place(place)
		if tick == 0 or (strip[0] == "stream" and tick % 8 == 0) or (strip[6] > 0.0 and tick % 50 == 0):
			_spells.call("cast_staff", by, 3, place, Vector2.RIGHT, 100.0)
		if tick == 0 and strip[0] == "many":
			# Three more rings, as three more wizards lay them.
			for off: Vector2 in [Vector2(-50.0, -10.0), Vector2(50.0, -10.0), Vector2(0.0, -50.0)]:
				ready.fill(0.0)
				_spells.set(&"_cooldown", ready)
				_spells.call("cast_staff", by, 3, place + off, Vector2.RIGHT, 100.0)
		await physics_frame
		if times.has(tick):
			pictures.append(crop_round(await grab(), on_screen(PLACE + (strip[3] as Vector2)), HALF))
	var size: Vector2i = pictures[0].get_size()
	var sheet: Image = Image.create_empty(size.x * pictures.size() + 4 * (pictures.size() - 1), size.y, false, pictures[0].get_format())
	for n in pictures.size():
		sheet.blit_rect(pictures[n], Rect2i(Vector2i.ZERO, size), Vector2i((size.x + 4) * n, 0))
	save(sheet, "fence_%s" % strip[0])
	for crate in crates:
		_shots.call("remove_target", crate)
		crate.queue_free()
