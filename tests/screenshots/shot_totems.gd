extends "res://tests/support/screenshot.gd"
## Totem and Taunt (core/spells/totem.gd; docs/CARRIERS.md, "Totem and Taunt"; the owner,
## 2026-12-17), in the hub, player 1's wizard casting to the right at training dummies, then stepping
## back out of the way. Each scene casts its staff once and shoots the moment named:
## - `totem_bolt`: `totem · bolt`: the post planted ahead, its bolts flying at the dummy;
## - `totem_beam`: `totem · beam`: the totem's beam on the dummy;
## - `totem_scythe`: `totem · scythe`: a dummy by the totem, the totem's staff sweeping its scythe;
## - `totem_dash`: `totem · dash`: the totem dashed off toward its foe, the wizard left behind;
## - `taunt_totem`: `taunt · totem · bolt`: bone husks coming from the left, past the wizard, turned
##   on the taunting totem beyond it (a line drawn from each to what it chases).

const STAFF := preload("res://content/wizard/staffs/curl/curl.tres")
const DUMMY := preload("res://content/enemies/training_dummy/training_dummy.tres")
const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
## Where the wizard steps back to after its cast, out of the totem's way.
const BACK: Vector2 = Vector2(-40.0, 0.0)
## Where the foes stand from the wizard in the four totem scenes.
const FOE_AT: Vector2 = Vector2(150.0, -20.0)
const NEAR_FOE_AT: Vector2 = Vector2(50.0, 0.0)

var _flow: Node = null
var _spells: Node = null
var _entities: Node = null
var _wizard: Actor = null
var _foes: Array[Actor] = []


func take() -> void:
	if not need(["PlayerInput", "Flow", "Spells", "Entities", "Feel"]):
		return
	_flow = root.get_node("Flow")
	_spells = root.get_node("Spells")
	_entities = root.get_node("Entities")
	root.get_node("Feel").set("drive_engine", false)
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	_wizard = _flow.call("get_wizard", 0) as Actor
	root.get_node("PlayerInput").call("send_virtual_aim", 0, Vector2.RIGHT)
	await settle(20)
	await _scene([&"totem", &"bolt"], [FOE_AT], 50, "totem_bolt", Vector2(70.0, -10.0))
	await _scene([&"totem", &"beam"], [FOE_AT], 40, "totem_beam", Vector2(70.0, -10.0))
	await _scene([&"totem", &"scythe"], [Vector2(46.0, 0.0)], 36, "totem_scythe", Vector2(24.0, -10.0), Vector2i(80, 50), 3)
	await _scene([&"totem", &"dash"], [Vector2(200.0, 0.0)], 40, "totem_dash", Vector2(90.0, -10.0))
	await _taunt()


## Casts `cards` once to the right with foes standing (still) at `foes` from the wizard, waits
## `frames` and saves the crop round `look` from the wizard. The foes are `foe`'s (held still).
func _scene(cards: Array[StringName], foes: Array[Vector2], frames: int, shot_name: String, look: Vector2, half: Vector2i = Vector2i(130, 70), zoom: int = 2, foe: EnemyBase = DUMMY) -> void:
	_clear_foes()
	var at: Vector2 = _wizard.place()
	for foe_at: Vector2 in foes:
		_foe(foe, at + foe_at, true)
	_spells.call("install_staff", _wizard.id, 3, _spells.call("compile_staff", cards, STAFF))
	await settle(10)
	_spells.call("cast_staff", _wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in frames:
		await physics_frame
		# It steps back once its cast has left (a scythe's after its wind-up).
		_keep(at + BACK if frame > 20 else at)
	var image: Image = await grab()
	for body in _foes:
		if is_instance_valid(body):
			var post: Actor = _entities.call("body_of_kind", &"totem", _wizard.id) as Actor
			print("%s: foe at %s, wizard at %s, totem at %s" % [shot_name, body.place() - at, _wizard.place() - at, post.place() - at if post != null else Vector2.INF])
	save_crop(image, on_screen(at + look), shot_name, half, zoom)
	# Let it run out before the next scene.
	for frame in 300:
		await physics_frame
		_keep(at)


## `taunt · totem · bolt` with three mites nearer the wizard than the totem: they turn on it.
func _taunt() -> void:
	_clear_foes()
	var at: Vector2 = _wizard.place()
	for foe_at: Vector2 in [Vector2(-130.0, -50.0), Vector2(-150.0, 20.0), Vector2(-120.0, 70.0)]:
		_foe(HUSK, at + foe_at, false)
	var cards: Array[StringName] = [&"taunt", &"totem", &"bolt"]
	_spells.call("install_staff", _wizard.id, 3, _spells.call("compile_staff", cards, STAFF))
	await settle(10)
	_spells.call("cast_staff", _wizard.id, 3, at, Vector2.RIGHT, 100.0)
	for frame in 100:
		await physics_frame
		# The wizard steps aside, down out of the line, so what each husk chases shows.
		_keep(at + Vector2(0.0, 70.0) if frame > 6 else at)
	var totem: Actor = _entities.call("body_of_kind", &"totem", _wizard.id) as Actor
	if totem == null:
		fail("no totem stands")
		return
	var turned: int = 0
	for foe: Actor in _foes:
		if not is_instance_valid(foe):
			continue
		var mind: AIController = foe.controller as AIController
		var chased: Node2D = mind.brain.target if mind != null and mind.brain != null else null
		if chased == totem:
			turned += 1
		if chased != null:
			# A line from it to what it chases, drawn over the room for the shot.
			var line := Line2D.new()
			line.width = 1.0
			line.default_color = Color(1.0, 0.85, 0.3, 0.8)
			line.z_index = 100
			line.points = PackedVector2Array([foe.place() + Vector2(0.0, -10.0), Actor.place_of(chased) + Vector2(0.0, -8.0)])
			root.add_child(line)
	print("taunt: %d of %d husks target the totem" % [turned, _foes.size()])
	if turned == 0:
		fail("no husk turned on the taunting totem")
		return
	await settle(2)
	var image: Image = await grab()
	save_crop(image, on_screen(at + Vector2(-50.0, 0.0)), "taunt_totem", Vector2i(200, 110), 2)


## An enemy of `data` at `at`, held still by hand when `still` (a target), else free to chase.
func _foe(data: EnemyBase, at: Vector2, still: bool) -> void:
	var body := data.scene.instantiate() as Actor
	body.data = data
	root.add_child(body)
	Actor.set_place_of(body, at)
	if still:
		body.set_meta(&"shot_still", at)
	_foes.append(body)


func _clear_foes() -> void:
	for foe in _foes:
		if is_instance_valid(foe):
			foe.queue_free()
	_foes.clear()


## The wizard kept where it stood and whole; the still foes kept on their spots and whole.
func _keep(at: Vector2) -> void:
	Actor.set_place_of(_wizard, at)
	if _wizard.health != null:
		_wizard.health.health = _wizard.health.max_health
	for foe in _foes:
		if not is_instance_valid(foe):
			continue
		if foe.has_meta(&"shot_still"):
			Actor.set_place_of(foe, foe.get_meta(&"shot_still"))
		# Kept whole by hand, so each stays in the shot.
		if foe.health != null:
			foe.health.health = foe.health.max_health
