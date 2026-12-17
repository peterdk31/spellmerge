extends "res://tests/support/screenshot.gd"
## The whole staff morphing into each form (the owner, 2026-12-17: "it should morph the whole staff.
## This is how every morph animation should work"; `StaffMorph`): for each form a strip of its morph in
## and out (AMOUNTS: staff, reshaping, handing over, the weapon, and back), a wizard's staff (its
## `StaffForms` drawing its sprite reshaping, the form's node over it) above an echo of it (Feel's
## ghost batch, `stand_in_ghosts.gd`: its copy reshaping in its own colours, see-through), above a
## soul's (pale and see-through, its weapon too: the owner, 2026-12-17, "Ghostly like the soul"). One picture a
## form, `staff_morph_<form>`, at 6 times the world's size (3 times the screen's).

const SHEET: Texture2D = preload("res://content/wizard/staffs/curl/head@2x.png")
const GhostsScript := preload("res://gameplay/feel/stand_in_ghosts.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## How far formed each picture of a strip is: in, then out.
const AMOUNTS: Array[float] = [0.0, 0.12, 0.25, 0.38, 0.5, 0.6, 0.7, 0.8, 1.0, 0.75, 0.5, 0.25, 0.0]
## World units between two pictures of a strip and between the strips; the staff's tip; its column
## (up the screen, a little right) and the echo's opacity.
const SPACING: float = 44.0
const ROW: float = 64.0
const REACH: float = 14.0
const COLUMN: int = 13
const ECHO_ALPHA: float = 0.55


func take() -> void:
	var stage := Node2D.new()
	change_scene_to_node(stage)
	await settle(2)
	var camera := Camera2D.new()
	camera.zoom = Vector2(2.0, 2.0)
	camera.position = Vector2(SPACING * (AMOUNTS.size() - 1) * 0.5, ROW)
	stage.add_child(camera)
	camera.make_current()
	var colour: Color = ProjectilesScript.ramp_light(0)
	var tip: Vector2 = StaffLook.tip_of(COLUMN, REACH)
	for form: StringName in CarrierCard.STAFF_FORMS:
		var made: Array[Node] = []
		var ghosts: GhostsScript = GhostsScript.new()
		stage.add_child(ghosts)
		made.append(ghosts)
		var copy: Sprite2D = _staff(null)
		var whips: Array[StaffWhip] = []
		ghosts.begin()
		for i in AMOUNTS.size():
			var amount: float = AMOUNTS[i]
			var grip := Vector2(SPACING * i, 12.0)
			# The wizard's staff: its sprite and its forms' node over it.
			var sprite: Sprite2D = _staff(stage)
			sprite.position = grip
			made.append(sprite)
			var forms := StaffForms.new()
			stage.add_child(forms)
			made.append(forms)
			# A lash ends a short way out, so the strip's pictures stay apart.
			forms.reach_to(grip + tip * 2.0 if form == &"whip" else Vector2.INF)
			forms.show_form(form, sprite, tip, amount, 1.0, 0.0, colour, 0.3, PackedColorArray())
			# A soul's, two rows lower: pale and see-through, its weapon too (`SoulLook`).
			var soul: Sprite2D = _staff(stage)
			soul.position = grip + Vector2(0.0, ROW * 2.0)
			soul.modulate = Color(SoulLook.PALE, SoulLook.ALPHA)
			made.append(soul)
			var soul_forms := StaffForms.new()
			stage.add_child(soul_forms)
			made.append(soul_forms)
			soul_forms.reach_to(soul.position + tip * 2.0 if form == &"whip" else Vector2.INF)
			soul_forms.show_form(form, soul, tip, amount, 1.0, 0.0, colour, 0.3, PackedColorArray())
			# Its echo, a row lower: a copy in its own colours, reshaping in the ghost batch.
			var at := Vector2(grip.x, grip.y + ROW)
			copy.position = at
			if amount <= 0.0:
				ghosts.add_copy(copy, Transform2D(0.0, Vector2.ZERO) * copy.transform, Color.WHITE, ECHO_ALPHA, 0.0, 0.0, true)
				continue
			var head: Vector2 = StaffFlail.head_at(tip, Vector2(amount, 1.0), Vector2.INF)
			ghosts.write_row(i, form, amount, 1.0, 0.3, 0.0, tip, colour, ECHO_ALPHA, StaffHammer.down(tip.normalized()), head, PackedColorArray())
			ghosts.copy_row(i, copy, Color.WHITE, ECHO_ALPHA, 0.0, 0.0, true)
			ghosts.add_form(copy, form, i, at, StaffForms.square(form, Vector2(amount, 1.0), head))
			if form == &"whip":
				var whip := StaffForms.make(&"whip") as StaffWhip
				whips.append(whip)
				whip.reach = at + tip * 2.0
				whip.show_on(copy, tip, amount, 1.0, 0.0, colour, 0.3, PackedColorArray())
				for ease in 30:
					whip.ease_end(1.0 / 60.0)
				ghosts.add_lash(copy, i, whip, at, ECHO_ALPHA)
		ghosts.finish()
		await settle(3)
		await snap(Vector2(SPACING * (AMOUNTS.size() - 1) * 0.5, ROW - 4.0), "staff_morph_%s" % form, Vector2i(int(SPACING * AMOUNTS.size() * 0.5), int(ROW * 1.5) - 4), 3)
		for node in made:
			node.queue_free()
		for whip in whips:
			whip.free()
		copy.free()
		await settle(2)


## A staff's sprite as a wizard's look sets it up (`StaffLook`): its head sheet, the frame of COLUMN,
## its grip on its place; in `parent` (null: out of the tree, a copy).
func _staff(parent: Node) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = SHEET
	sprite.hframes = StaffLook.DIRECTIONS
	sprite.vframes = StaffLook.RAMPS
	sprite.frame_coords = Vector2i(COLUMN, 0)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = true
	sprite.offset = (Vector2(StaffLook.FRAME_SIZE, StaffLook.FRAME_SIZE) * 0.5 - StaffLook.GRIP) * float(ArtDetail.of(SHEET))
	ArtDetail.fit(sprite)
	if parent != null:
		parent.add_child(sprite)
	return sprite
