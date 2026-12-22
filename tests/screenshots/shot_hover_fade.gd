extends "res://tests/support/screenshot.gd"
## A body that hovers and one that fades away to elsewhere (graveyard GY13), on a Bone Husk's body
## given the two by this script's own data, in the crypt's first arena, its enemies gone, lit by a spot
## of the script's own.
##
## - `hover_over_props`: it floats across a row of cracked pillars (a tombstone's footprint), moments side by side: its shadow on the
##   floor, drawn over each one it passes; the second rows are the same body on its feet, held up by the
##   first.
## - `fade_away`: a full fade in moments, first to last: whole, fading, gone, the glow opening and
##   filling where it will be, fading in, whole. The stones stand where it may not appear.

const HUSK := preload("res://content/enemies/bone_husk/bone_husk.tres")
const STONE := preload("res://content/props/cracked_pillar/cracked_pillar.tres")
const STONES: Array[float] = [-40.0, 0.0, 40.0]
const MOMENTS: int = 6
const HALF: Vector2i = Vector2i(80, 40)
const FADE_HALF: Vector2i = Vector2i(120, 60)
## The moments of the fade shown: the stage and how far through it.
const FADE_AT: Array = [[FadeAway.Stage.OUT, 0.0], [FadeAway.Stage.OUT, 0.4], [FadeAway.Stage.OUT, 0.75], [FadeAway.Stage.GONE, 0.15], [FadeAway.Stage.GONE, 0.6], [FadeAway.Stage.GONE, 0.95], [FadeAway.Stage.IN, 0.35], [FadeAway.Stage.IN, 0.75], [FadeAway.Stage.NONE, 0.0]]


var _world: Node2D = null
## The middle of what is shown: clear floor above where the wizard stands.
var _middle: Vector2 = Vector2.ZERO


## Walks the body one way.
class Walker:
	extends ActorController
	var move: Vector2 = Vector2.ZERO

	func think(actor: Actor, _delta: float) -> void:
		actor.intent.move = move
		actor.intent.aim = Vector2.RIGHT


func take() -> void:
	if not need(["PlayerInput", "Flow", "Projectiles"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	flow.call("start_run", 0)
	if not await wait_for(func() -> bool: return flow.call("get_wizard", 0) != null, 300):
		fail("the run did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	_world = wizard.get_parent() as Node2D
	await settle(30)
	for child: Node in _world.get_children():
		if child is Actor and child != wizard:
			child.queue_free()
	await settle(4)
	_middle = wizard.place() + Vector2(0.0, -56.0)
	var grid: RoomGrid = wizard.projectiles.grid()
	if grid.circle_blocked(_middle, 90.0, true):
		fail("there is no clear floor round %s" % _middle)
		return
	var lamp := Node2D.new()
	LightSpot.mark(lamp, 260.0, 0.9)
	_stand(lamp, _middle)
	await _hover()
	await _fade()


## `body` in the run's world, its feet at `at`. Placed before it is added: a prop lays its ground where
## it comes into play.
func _stand(body: Node2D, at: Vector2) -> Node2D:
	if body is Actor:
		(body as Actor).set_local_place(at.round())
	else:
		body.position = at.round()
	_world.add_child(body)
	return body


func _body(hovers: bool, at: Vector2) -> Actor:
	var data := HUSK.duplicate() as EnemyBase
	data.relics = Array([&"trailing_hem"] if hovers else [], TYPE_STRING_NAME, &"", null)
	data.contact_damage = 0
	data.move_speed = 90.0
	data.profile = HUSK.profile_or_fallback().duplicate() as AIProfile
	data.profile.fade = FadeMove.new()
	data.profile.fade.clearance = 0.0
	var body := data.scene.instantiate() as Actor
	body.data = data
	_stand(body, at)
	return body


func _stones(at: Vector2) -> Array[Node]:
	var made: Array[Node] = []
	for x in STONES:
		made.append(_stand(PropBody.make(STONE), at + Vector2(x, 0.0)))
	return made


func _hover() -> void:
	var rows: Array[Image] = []
	for hovers: bool in [true, false]:
		var made: Array[Node] = _stones(_middle)
		# Straight at the middle of the first stone's ground.
		var body: Actor = _body(hovers, Vector2(_middle.x - 72.0, (made[0] as Actor).footprint.rect_at((made[0] as Actor).place()).get_center().y))
		var walker := Walker.new()
		body.drive(walker)
		await settle(50)
		var from: float = body.place().y
		walker.move = Vector2.RIGHT
		var moments: Array[Image] = []
		for n in MOMENTS:
			moments.append(crop_round(await grab(), on_screen(_middle + Vector2(0.0, -10.0)), HALF))
			await settle(14)
		rows.append(_strip(moments, 3))
		# Hovering it went straight over them; on its feet the first held it up.
		var straight: bool = absf(body.place().y - from) < 0.5 and body.place().x > _middle.x + STONES[2]
		if straight != hovers:
			fail("hovering %s, it is at %s" % [hovers, body.place()])
			return
		body.queue_free()
		for node in made:
			node.queue_free()
		await settle(10)
	save(_strip(rows, 1), "hover_over_props")


func _fade() -> void:
	_stones(_middle)
	var body: Actor = _body(true, _middle + Vector2(-70.0, 0.0))
	body.drive(Walker.new())
	await settle(60)
	var fade: FadeAway = body.fade
	fade.rested = 100.0
	# The first roll whose place is in the picture: the one its going makes, after its start's.
	fade.rolls = 1
	for n in 200:
		if Rect2(_middle + Vector2(10.0, -30.0), Vector2(90.0, 60.0)).has_point(fade._find_place(body.data.profile.fade)):
			break
	fade.rolls -= 2
	if not fade.start(body.data.profile.fade):
		fail("it did not fade")
		return
	var moments: Array[Image] = []
	for moment: Array in FADE_AT:
		var stage: FadeAway.Stage = moment[0] as FadeAway.Stage
		var share: float = float(moment[1])
		if not await wait_for(func() -> bool: return fade.stage == stage and (stage == FadeAway.Stage.NONE or _through(fade) >= share), 200):
			fail("it did not come to %s" % [moment])
			return
		moments.append(crop_round(await grab(), on_screen(_middle + Vector2(0.0, -10.0)), FADE_HALF))
	save(_strip(moments, 3), "fade_away")


func _through(fade: FadeAway) -> float:
	var whole: float = [1.0, fade.move.out_seconds, fade.move.glow_seconds, fade.move.in_seconds][fade.stage]
	return 1.0 - fade.left / whole


## `images` side by side, `columns` a row.
func _strip(images: Array[Image], columns: int) -> Image:
	var size: Vector2i = images[0].get_size()
	var gap: int = 4
	var sheet := Image.create((size.x + gap) * columns - gap, (size.y + gap) * ceili(float(images.size()) / columns) - gap, false, images[0].get_format())
	sheet.fill(Color("4a4663"))
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(Vector2i.ZERO, size), Vector2i((i % columns) * (size.x + gap), (i / columns) * (size.y + gap)))
	return sheet
