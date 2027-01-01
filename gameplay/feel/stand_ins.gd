extends Node2D
## The stand-ins of melee carriers no staff holds (the owner, 2026-11-30: "emit from a fake
## totem, so we still get an animation for them, when it is not cast directly by the player"),
## drawn by Feel. A swing or a slam cast by a point or a shot (a Penta copy on its ring, a payload:
## `on hit · bolt · penta · slam`) has no body to play its staff animation, so it winds up on its
## own and a copy of its caster's body stands where it is held and plays it: the staff leaning back
## and sweeping, the hammer rising and coming down on the impact. Only drawn: it is no body, nothing
## hits or targets it, and the game plays the same without it.
##
## Feel calls `step` every frame with what the spell runtime's view says is live now
## (`SpellsView.stand_ins`, a `StandInView`): a new one takes a free stand-in and copies its caster's body (a `CopyLook`, the
## totem's own copy: part fallen apart in the caster's colour, so it never reads as a second
## wizard), a live one is placed by its animation's numbers as the wizard's own look places a staff
## (`ActorLook.shift_of`, `stretch_of`, `StaffLook.tip_of`, `StaffForms`), and one whose swing or
## slam is over stays as it was and goes. It comes and goes pixel by pixel (`CopyLook.dissolve`),
## never in one jump (docs/STYLE.md, "Smooth"). One a body holds that is not its caster's own (a
## totem's: `StandInView.holder`) stands in for that body: the body's own copy falls apart as the
## stand-in comes and comes back as it goes, so one copy of it is seen, playing the animation.
##
## A loose ring (`StandInView.add_ring`: a chakram's ring in flight that no staff draws any more, a
## newer cast having taken its staff) is drawn on its own by `stand_in_rings.gd`, one batch for all.
##
## An echo (`StandInView.echo`: a strike its cards made beside the one a staff plays, a Triple's
## others; the owner, 2026-12-17, "Draw each extra weapon") takes a stand-in too, drawn as a ghost
## of the staff in its strike's own carrier's form (`StandInView.form`): its own art and colours with no hat (as `CopyLook.as_echo` would draw it), placed the same way,
## ECHO_ALPHA see-through, coming and going by a fade rather than falling apart, so it reads as
## "extra copies" of the weapon and never as a second wizard.
##
## A staff left behind (`leave`, `Events.staff_left_behind`: the sigil Left Behind) takes a stand-in too,
## drawn as an echo: a ghost of that staff standing at rest where its holder's move began, for as long as
## it casts there. (A swing or slam cast there has its own stand-in.)
##
## Drawn as batches (the owner, 2026-12-17: "Batch those next (one shared ghost shader)";
## `stand_in_ghosts.gd`, core/projectiles/staff_ghost.gdshader): no stand-in is a node. Each keeps
## its copy (a `CopyLook` out of the tree: what its caster's body looked like, placed by its
## animation) and its form's numbers, and the frame hands them to the ghosts: its copy an instance
## of its sheet's batch, its form one of the same batch over it (its numbers its row), a whip's
## lash (a `StaffWhip` out of the tree, eased as on a staff) one over it too, its points its row. The look is the nodes' look:
## the same shaders' drawing (their includes), the same numbers.
##
## Pooled: STAND_INS_START made at once, more when more stand at once (no limit). Nothing is
## allocated while playing, past a new stand-in when every one is busy.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const GhostsScript := preload("res://gameplay/feel/stand_in_ghosts.gd")
const RingsScript := preload("res://gameplay/feel/stand_in_rings.gd")
## Stand-ins made at once.
const STAND_INS_START: int = 8
## Seconds a stand-in takes to come (from gone to a totem's look) and to go (back to gone): three
## frames or more at 30 a second too.
const COME_SECONDS: float = 0.1
const GO_SECONDS: float = 0.2
## How much brighter than a totem's its glow is at its animation's full glow.
const POSE_GLOW: float = 1.0
## How opaque an echo is once it has come (its form with it).
const ECHO_ALPHA: float = 0.55
## The least seconds a staff left behind stands, and the first of their ids (past any carrier's row's,
## `StandInView.KIND_STEP`).
const LEFT_LEAST: float = 0.3
const LEFT_IDS: int = 1 << 60

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The stand-ins' drawing (every one's copy and form, as batches).
var _ghosts: GhostsScript = null
## The loose rings' drawing (`StandInView.add_ring`: chakram rings no staff draws any more).
var _rings: RingsScript = null
## The stand-ins: where each one's feet are (its copy's place), whether it is drawn (its caster's
## body was found), its copy (out of the tree), the form on its staff (`&""` for none; a whip's lash
## is its `StaffWhip`, made the first time, out of the tree), how far that form is formed now, and
## the form's grip and square (from its feet; `StaffForms.square`); and for each: the swing
## or slam it stands in for (`StandInView.id`; -1 for none), whether that was live this frame, the
## seconds it has stood and (once its carrier is over, else -1) been going, and its caster's hand
## from its feet and its staff's reach.
var _places: PackedVector2Array = PackedVector2Array()
var _drawn: PackedByteArray = PackedByteArray()
var _copies: Array[CopyLook] = []
var _form_names: Array[StringName] = []
var _whips: Array[StaffWhip] = []
var _form_amounts: PackedFloat32Array = PackedFloat32Array()
var _grips: PackedVector2Array = PackedVector2Array()
var _squares: PackedFloat32Array = PackedFloat32Array()
var _ids: PackedInt64Array = PackedInt64Array()
var _live: PackedByteArray = PackedByteArray()
var _stood: PackedFloat32Array = PackedFloat32Array()
var _going: PackedFloat32Array = PackedFloat32Array()
## The seconds each staff left behind stands yet (`leave`; 0 for a stand-in the view tells), and how
## many were ever left.
var _left: PackedFloat32Array = PackedFloat32Array()
var _ever_left: int = 0
var _hands: PackedVector2Array = PackedVector2Array()
var _reaches: PackedFloat32Array = PackedFloat32Array()
## Where each body stands at rest from its feet, how far its staff was in its form when last placed
## (it shrinks back as it goes) and its ramp.
var _rests: PackedVector2Array = PackedVector2Array()
var _formed: PackedFloat32Array = PackedFloat32Array()
var _ramps: PackedInt32Array = PackedInt32Array()
## The look of the body each stand-in stands in for (a totem's copy; null for none), which gives way
## to it while it shows.
var _held_looks: Array[CopyLook] = []
## How far each stand-in has come this frame (0 gone, 1 here), as `_show` last worked it out, and
## how far apart the body it stands in for was last set (NaN: not yet; set only when it changes).
var _heres: PackedFloat32Array = PackedFloat32Array()
var _held_aparts: PackedFloat32Array = PackedFloat32Array()
## Each copy's colour (its caster's, as a totem's), how bright its glow is and how far fallen apart
## it is.
var _tints: PackedColorArray = PackedColorArray()
var _glows: PackedFloat32Array = PackedFloat32Array()
var _aparts: PackedFloat32Array = PackedFloat32Array()
## 1 for a stand-in drawn as an echo of a staff (`StandInView.echo`), and how opaque it is.
var _echoes: PackedByteArray = PackedByteArray()
var _alphas: PackedFloat32Array = PackedFloat32Array()
## The view this frame's stand-ins were read from (`step`'s; the empty one for none).
var _none: StandInView = StandInView.new()
var _view: StandInView = _none
var _clock: float = 0.0
## The seconds this frame's step is on from the last.
var _delta: float = 0.0


func _init(z: int) -> void:
	top_level = true
	z_index = z
	_ghosts = GhostsScript.new()
	add_child(_ghosts)
	_rings = RingsScript.new()
	_rings.echo_alpha = ECHO_ALPHA
	add_child(_rings)
	for i in STAND_INS_START:
		_add()


## Draws the stand-ins `view` holds now (`SpellsView.stand_ins`; none when null), `delta` seconds of
## the view's clock on: `table` gives each caster's body and ramp.
func step(view: StandInView, table: ActorsScript, delta: float) -> void:
	_clock += delta
	_delta = delta
	_view = view if view != null else _none
	_live.fill(0)
	for n in _view.count:
		var at: int = _ids.find(_view.id[n])
		if at < 0:
			at = _take(_view.id[n], _view.actor[n], _view.holder[n], table, _view.echo[n] != 0)
		_live[at] = 1
		_going[at] = -1.0
		_stood[at] += delta
		_place(at, n)
	for at in _ids.size():
		if _ids[at] < 0 or _live[at] != 0:
			continue
		if _left[at] > 0.0:
			_left[at] -= delta
			_stood[at] += delta
			_show(at)
			continue
		_going[at] = maxf(_going[at], 0.0) + delta
		_show(at)
		if _going[at] >= GO_SECONDS:
			_ids[at] = -1
			_drawn[at] = 0
	_give_way()
	_draw_ghosts()
	_rings.step(_view, table, delta)


## Staff `staff` of `actor`'s body stays at `hand` (where its hand was) aimed along `aim`, for `seconds`:
## a ghost of it at rest (`table` gives the body). Nothing for a body that holds no staff to see.
func leave(actor: int, staff: StaffBase, hand: Vector2, aim: Vector2, seconds: float, table: ActorsScript) -> void:
	var at: int = _take(LEFT_IDS + _ever_left, actor, -1, table, true)
	_ever_left += 1
	var sprite: Sprite2D = _copies[at].sprite
	if _drawn[at] == 0 or not _is_staff(sprite):
		_ids[at] = -1
		_drawn[at] = 0
		return
	if staff != null and staff.head != null:
		# The staff that casts, whichever its holder shows.
		sprite.texture = staff.head
		StaffLook.grip_head(sprite)
	sprite.frame_coords = Vector2i(StaffLook.direction_of(aim), sprite.frame_coords.y)
	sprite.position = _rests[at]
	sprite.scale = ArtDetail.draw_scale(sprite.texture)
	_places[at] = (hand - _hands[at]).round()
	_left[at] = maxf(seconds, LEFT_LEAST)


## Hands the ghosts every stand-in drawn now: its copy (and its hat, a totem's look's), then its form.
func _draw_ghosts() -> void:
	_ghosts.begin()
	for at in _ids.size():
		if _ids[at] < 0 or _drawn[at] == 0:
			continue
		var copy: CopyLook = _copies[at]
		var place: Transform2D = Transform2D(0.0, _places[at]) * copy.sprite.transform
		var echo: bool = _echoes[at] != 0
		var form: StringName = _form_names[at]
		# A copy whose staff is in a form is drawn by its form, reshaping into it (`StaffMorph`).
		var morphing: bool = form != &"" and _form_amounts[at] > 0.0
		if morphing:
			_ghosts.copy_row(at, copy.sprite, _tints[at], _alphas[at], _aparts[at], _glows[at], echo)
		else:
			_ghosts.add_copy(copy.sprite, place, _tints[at], _alphas[at], _aparts[at], _glows[at], echo)
		if not echo:
			_ghosts.add_copy(copy.hat, place * copy.hat.transform, _tints[at], _alphas[at], _aparts[at], _glows[at], false)
		if morphing:
			_ghosts.fade_row(at, _form_amounts[at], _alphas[at])
			_ghosts.add_form(copy.sprite, form, at, _places[at] + _grips[at], _squares[at])
		if form == &"whip" and _whips[at].amount() > 0.0:
			_ghosts.add_lash(copy.sprite, at, _whips[at], _places[at] + _whips[at].position, _alphas[at])
	_ghosts.finish()


## The bodies stand-ins stand in for (a totem's look) give way to them: each falls apart as far as
## the most come of its stand-ins has come, back to a totem's look as the last goes. A stand-in gone
## lets its body go.
func _give_way() -> void:
	for at in _held_looks.size():
		var held: CopyLook = _held_looks[at]
		if held == null:
			continue
		if not is_instance_valid(held):
			_held_looks[at] = null
			continue
		var most: float = 0.0
		var first: bool = true
		for other in _held_looks.size():
			if _held_looks[other] != held:
				continue
			if other < at:
				first = false
				break
			most = maxf(most, _heres[other] if _ids[other] >= 0 else 0.0)
		var apart: float = lerpf(CopyLook.DISSOLVE, 1.0, most)
		if first and apart != _held_aparts[at]:
			_held_aparts[at] = apart
			held.dissolve(apart)
	for at in _held_looks.size():
		if _ids[at] < 0:
			_held_looks[at] = null
			_held_aparts[at] = NAN


## How many stand-ins show now (coming, standing or going): for tests.
func shown() -> int:
	var count: int = 0
	for at in _ids.size():
		count += 1 if _ids[at] >= 0 else 0
	return count


## For tests, of the one for `id`: whether it is drawn now, where its feet are, its copy (out of the
## tree: its sprite, placed, and its hat), the form shown on its staff (`&""` for none) and how far
## formed, how opaque it is and how far its copy has fallen apart.
func is_drawn(id: int) -> bool:
	var at: int = _ids.find(id)
	return at >= 0 and _drawn[at] != 0


func place_of(id: int) -> Vector2:
	var at: int = _ids.find(id)
	return _places[at] if at >= 0 else Vector2.INF


func copy_of(id: int) -> CopyLook:
	var at: int = _ids.find(id)
	return _copies[at] if at >= 0 else null


func form_of(id: int) -> StringName:
	var at: int = _ids.find(id)
	return _form_names[at] if at >= 0 and _form_amounts[at] > 0.0 else &""


func alpha_of(id: int) -> float:
	var at: int = _ids.find(id)
	return _alphas[at] if at >= 0 else 0.0


func dissolve_of(id: int) -> float:
	var at: int = _ids.find(id)
	return _aparts[at] if at >= 0 else 1.0


## The loose rings' drawing (for tests).
func rings() -> RingsScript:
	return _rings


## The stand-ins' drawing (for tests and the benchmark).
func ghosts() -> GhostsScript:
	return _ghosts


## True when the one for `id` is drawn as an echo of a staff (for tests).
func is_echo(id: int) -> bool:
	var at: int = _ids.find(id)
	return at >= 0 and _echoes[at] != 0


## The ids the last frame's view held (for tests).
func view() -> StandInView:
	return _view


func _add() -> int:
	var copy := CopyLook.new()
	copy.name = "Copy"
	_copies.append(copy)
	_places.append(Vector2.ZERO)
	_drawn.append(0)
	_form_names.append(&"")
	_whips.append(null)
	_form_amounts.append(0.0)
	_grips.append(Vector2.ZERO)
	_squares.append(0.0)
	_ids.append(-1)
	_live.append(0)
	_stood.append(0.0)
	_going.append(-1.0)
	_left.append(0.0)
	_hands.append(Vector2.ZERO)
	_reaches.append(0.0)
	_rests.append(Vector2.ZERO)
	_formed.append(0.0)
	_ramps.append(ActorsScript.NONE)
	_tints.append(Color.WHITE)
	_glows.append(CopyLook.GLOW)
	_aparts.append(1.0)
	_echoes.append(0)
	_alphas.append(0.0)
	_held_looks.append(null)
	_heres.append(0.0)
	_held_aparts.append(NAN)
	return _copies.size() - 1


## The copies and whips are out of the tree: freed with the stand-ins.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for copy in _copies:
			copy.free()
		for whip in _whips:
			if whip != null:
				whip.free()


## A free stand-in (a new one when every one is busy) made the stand-in `id` of `actor`'s body: its
## copy, in its colour, gone until it comes; standing in for the body `holder` (-1: none); with
## `echo`, its staff alone as a ghost of it.
func _take(id: int, actor: int, holder: int, actor_table: ActorsScript, echo: bool) -> int:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	# A totem's staff is a staff with no body: its stand-in is the staff alone, as an echo's.
	echo = echo or (table != null and holder >= 0 and CopyLook.of(table.node_of(holder)) is TotemLook)
	var at: int = _ids.find(-1)
	if at < 0:
		at = _add()
	var body: Node2D = table.node_of(actor) as Node2D if table != null else null
	var ramp: int = table.ramp_of(actor) if table != null else ActorsScript.NONE
	var copy: CopyLook = _copies[at]
	copy.copy_look(body)
	# An echo is its own art and colours, whole, with no glow (its faded pixels would draw as light);
	# a stand-in a totem's look in its caster's colour (`CopyLook`), falling apart as it comes.
	_tints[at] = ProjectilesScript.ramp_color(ramp).lerp(Color.WHITE, 0.4)
	_glows[at] = 0.0 if echo else CopyLook.GLOW
	_aparts[at] = 0.0 if echo else 1.0
	_alphas[at] = 0.0 if echo else 1.0
	_echoes[at] = 1 if echo else 0
	_ids[at] = id
	_stood[at] = 0.0
	_going[at] = -1.0
	_left[at] = 0.0
	_ramps[at] = ramp
	_formed[at] = 0.0
	_hide_form(at)
	# A body's hand and its staff's reach; its sprite at rest is on its hand (a staff's grip) or
	# where it was copied (a creature's).
	_hands[at] = (body as Actor).hand_offset if body is Actor else Vector2.ZERO
	_reaches[at] = (body as Actor).seen.reach() if body is Actor else 0.0
	_rests[at] = _hands[at] if _is_staff(copy.sprite) else copy.sprite.position
	_drawn[at] = 1 if body != null else 0
	_held_looks[at] = CopyLook.of(table.node_of(holder)) if table != null and holder >= 0 and body != null else null
	return at


## True when `sprite` shows a staff's head sheet: it turns through its columns and has a tip.
static func _is_staff(sprite: Sprite2D) -> bool:
	return sprite.texture != null and sprite.hframes == StaffLook.DIRECTIONS


## Stand-in `at` placed by the numbers of the view's stand-in `n`: its feet so its hand is where the
## carrier is held, its body moved, turned and stretched by its animation, its tip on the point it
## strikes, its form (a hammer, a spear) on its tip.
func _place(at: int, n: int) -> void:
	var look: PackedFloat32Array = _view.look
	var from: int = n * StandInView.SIZE
	var dir: Vector2 = Vector2(look[from + StaffPoses.Look.DIR_X], look[from + StaffPoses.Look.DIR_Y])
	var stretch: float = look[from + StaffPoses.Look.STRETCH]
	var sprite: Sprite2D = _copies[at].sprite
	var stretched: Vector2 = ActorLook.stretch_of(dir, stretch)
	var place: Vector2 = _rests[at] + ActorLook.shift_of(dir, look[from + StaffPoses.Look.LIFT], look[from + StaffPoses.Look.PUSH], look[from + StaffPoses.Look.SHAKE], _clock)
	_places[at] = (_view.hand[n] - _hands[at]).round()
	var amount: float = 0.0
	if _is_staff(sprite):
		var column: int = StaffLook.direction_of(dir.rotated(look[from + StaffPoses.Look.TURN]))
		var tip: Vector2 = StaffLook.tip_of(column, _reaches[at]) * stretched
		amount = look[from + StandInView.FORM]
		var size: float = maxf(look[from + StandInView.GROWN], 1.0)
		var land: float = look[from + StandInView.LAND] if _view.land[n].is_finite() else 0.0
		if land > 0.0:
			# Its drawn point that strikes on the point its carrier strikes (`StaffLook._landed`), a
			# grown weapon by its longer haft, its body where a plain one's lands.
			var made := Vector2(amount, size)
			var weapon: Vector2 = StaffForms.weapon_tip(_view.land[n], _view.plain[n], _view.form[n], tip, made, _view.grip[n])
			place = StaffForms.landed_at(place, _hands[at], land, _view.land[n], _view.form[n], tip, weapon, made, _view.grip[n])
			tip = StaffForms.drawn_tip(tip, weapon, land)
		if sprite.frame_coords.x != column:
			sprite.frame_coords = Vector2i(column, sprite.frame_coords.y)
		# Never turned: the ghosts draw its form and lash upright (`StandInGhosts.add_form`).
		sprite.position = place
		sprite.scale = stretched * ArtDetail.draw_scale(sprite.texture)
		var tint: Color = Color(look[from + StaffPoses.Look.TINT_R], look[from + StaffPoses.Look.TINT_G], look[from + StaffPoses.Look.TINT_B], look[from + StaffPoses.Look.TINT_A])
		var colour: Color = ProjectilesScript.ramp_light(_ramps[at]) if tint.is_equal_approx(Color.WHITE) else Color(tint.r, tint.g, tint.b, 1.0)
		# A flail's head whirls out to the point its carrier strikes (`StaffForm.reach`).
		_show_form(at, _view.form[n], sprite, tip, amount, size, maxf(-stretch, 0.0) * land, colour, look[from + StaffPoses.Look.GLOW], _view.infusions[n], _hands[at] + _view.land[n])
	else:
		sprite.position = place
		sprite.scale = stretched * ArtDetail.draw_scale(sprite.texture)
	_formed[at] = amount
	if _echoes[at] == 0:
		_glows[at] = CopyLook.GLOW + look[from + StaffPoses.Look.GLOW] * POSE_GLOW
	_show(at)


## Shows the form `form` on stand-in `at`'s staff drawn by `sprite` (`StaffForm.show_on`'s numbers),
## its head out at `reach` (from its feet; INF for none), as `StaffForms.show_form` shows it on a
## staff's node: the forms' batch draws it from its row (written here), a whip's lash from its
## `StaffWhip`; none for `&""`, a name with none or an `amount` of 0.
func _show_form(at: int, form: StringName, sprite: Sprite2D, tip: Vector2, amount: float, size: float, squash: float, colour: Color, glow: float, infusions: PackedColorArray, reach: Vector2) -> void:
	var showing: StringName = form if amount > 0.0 and GhostsScript.GHOST_KINDS.has(form) else &""
	if showing != _form_names[at]:
		_hide_form(at)
	_form_names[at] = showing
	_form_amounts[at] = amount if showing != &"" else 0.0
	if showing == &"":
		return
	if showing == &"whip":
		var whip: StaffWhip = _whip_of(at)
		whip.reach = reach
		whip.show_on(sprite, tip, amount, size, squash, colour, glow, infusions)
		_ease_whip(whip)
	var made := Vector2(amount, size)
	var head: Vector2 = Vector2.INF
	if showing == &"flail":
		head = StaffFlail.head_at(tip, made, reach - sprite.position if reach.is_finite() else Vector2.INF)
	elif showing == &"wrecker":
		head = StaffFlail.OFF if reach.is_finite() else StaffFlail.head_at(tip, made, Vector2.INF)
	elif showing == &"chakram":
		head = StaffChakram.ring_at(tip, made, reach - sprite.position if reach.is_finite() else Vector2.INF)
	_grips[at] = sprite.position
	_squares[at] = StaffForms.square(showing, made, head, tip.length())
	_ghosts.write_row(at, showing, amount, size, glow, squash, tip, colour, _alphas[at], StaffHammer.kept_on(sprite) if showing == &"hammer" else Vector2.ZERO, head, infusions)


## Stand-in `at`'s form hidden (a whip's lash forgets where its end was, as a hidden node's does).
func _hide_form(at: int) -> void:
	if _form_names[at] == &"whip" and _whips[at] != null:
		_whips[at].fade(0.0)
	_form_names[at] = &""
	_form_amounts[at] = 0.0


## Out of the tree, a whip's end eases here, as its own `_process` would: while it is easing.
func _ease_whip(whip: StaffWhip) -> void:
	if whip.is_processing() and not whip.ease_end(_delta):
		whip.set_process(false)


## Stand-in `at`'s whip, made the first time (out of the tree: drawn by the forms' batch).
func _whip_of(at: int) -> StaffWhip:
	if _whips[at] == null:
		_whips[at] = StaffForms.make(&"whip") as StaffWhip
	return _whips[at]


## (A live stand-in's whip eases in `_show_form`, a going one's here: never both in a frame.)
## How far stand-in `at` has come or gone: from gone to a totem's look over COME_SECONDS, and back
## over GO_SECONDS once its carrier is over, its form shrinking back into the staff as it goes.
func _show(at: int) -> void:
	var here: float = clampf(_stood[at] / COME_SECONDS, 0.0, 1.0)
	if _going[at] >= 0.0:
		var gone: float = clampf(_going[at] / GO_SECONDS, 0.0, 1.0)
		here = minf(here, 1.0 - gone)
		if _form_names[at] != &"" and _form_amounts[at] > 0.0:
			_form_amounts[at] = _formed[at] * (1.0 - gone)
			if _form_names[at] == &"whip":
				_whips[at].fade(_form_amounts[at])
				_ease_whip(_whips[at])
	# An echo fades in and out as a whole (its form with it); a stand-in falls apart pixel by pixel.
	_alphas[at] = ECHO_ALPHA * here if _echoes[at] != 0 else 1.0
	_heres[at] = here
	if _echoes[at] == 0:
		_aparts[at] = lerpf(1.0, CopyLook.DISSOLVE, here)
