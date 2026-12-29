class_name LineLook
extends ActorLook
## The line and the hooks of a body that throws them (`Hooks`; docs/milestones/mini-bosses.md, the Fishing Rod), and
## what they do to it: its `LoadedPart`s bend, its reel spins, its eyes go wide.
##
## - **At rest** a hook hangs from the end of its `tip` on a short line, swinging late after it.
## - **Winding up a lash** the tip is drawn back and the hook behind it; as the lash leaves, the hook flies out to
##   where it struck, the reel paying out.
## - **Towing**: the line is taut and trembles (it sings), light runs in along it, the body bends to it the more the
##   nearer the hook is, and heaves back, the reel winds in and sparks; whoever comes in ploughs a furrow.
## - **Stuck**: the tip is bent double; it hauls harder and harder, jerks, and starts again, and what holds it hops with
##   each jerk. Loose, the tip whips back and rings.
## - **Run wild** (`second_from`'s phase): the reel spins free, loops of line spill out of it and hang there, and it never
##   quite rests again.
## - **Running away** (`runs_by`): its reel spins free and sparks as it winds up that attack, and for a while after.
## - **Whirling** (a flail's cast): the hook goes round on its line where the strike is.
## - **Coming back**: it is wound in, in a low arc, dripping if it fell in the water.
## - **Coming in** (`comes`, a stage of its body's `BossEntrance`): it lies in the sand up to its eyes, dozing; the
##   stage shoves it up a little, and then it pops out, a hop off the ground.
##
## What its line does to the ground and the air is `LineMarks`'s. Its line is drawn behind its body, so it never crosses
## its face; the hooks that are out, over everybody.
##
## Its casts wind up at the end of its tip (`cast_rise`). It stands after its body's `CreatureLook` in the scene, so
## its line is tied to the tip as it is drawn; the parts bend by it at the next step. Drawn only: it reads the body's view
## row and its staff animation, and nothing in the game reads it.

## The part its line comes from (its art's end, `tip_end` in that part's art pixels) and the hook's picture, hung
## `hangs` px under it.
@export var tip: BodyPart = null
@export var tip_end: Vector2 = Vector2.ZERO
@export var hook: Texture2D = null
## Where in the hook's picture the line is tied, from its middle (art pixels).
@export var tied: Vector2 = Vector2.ZERO
@export var hangs: float = 22.0
## The reel the line runs from, and how far its rim is from its middle (px).
@export var reel: BodyPart = null
@export var reel_radius: float = 6.0
## The part whose top is its head's: what floats over its head goes by it, not by its tip (null: by the tip).
@export var crown: BodyPart = null
## The stage of its entrance it comes in (empty: none), and how far under the ground it lies till then (px).
@export var comes: StringName = &""
@export var buried: float = 0.0
## From this phase on its second hook hangs there too (-1: from the start).
@export var second_from: int = 0
@export var line_color: Color = Color("f4f1ea")
## What the line is edged with, so that it shows on bright sand as on dark.
@export var line_shade: Color = Color("4a3520")
## The form its staff takes as it whirls its hook round (`StaffPoses.staff_form_id`; empty: it never does).
@export var whirls_as: StringName = &""
## Its reel runs away with it in the attacks this cue warns of (`winds_by`; empty: in none), and for so many seconds
## after the warning.
@export var runs_by: StringName = &""
@export var runs_for: float = 2.0
@export var spark: Color = Color("fff3a6")

## Over the bodies and the beams, as what it pulls is.
const Z: int = BodyPart.OVER_BEAMS_Z
## Seconds a hook flies out, and turns about in.
const FLIES: float = 0.06
const TURNS: float = 0.24
## Whirling, its hook draws its arc once it is this near its round (px).
const WHIRLS: float = 16.0
## The aim is this far to a side before it turns to it.
const SIDE: float = 0.2
## The load of a hook FAR out (px) and of one reeled all the way in (NEAR: a little before a tow lets go, `CombatReels.LETS_GO`), stuck and drawn back, and its spring.
const FAR: float = 200.0
const NEAR: float = 60.0
const HOOKED: float = 0.3
const TOWING: float = 1.0
const STUCK: float = 0.75
const DRAWN: float = -0.55
## In this last share of a wind-up it whips over, faster and faster, so its tip is over (this load) as its line is out,
## what `lashes` thrown over with it: there at this share of that (it is drawn a tick later), and coming back this fast (shares a second).
const LASHES: float = 0.2
const LASHED: float = 0.9
const LASH_BACK: float = 13.0
const LASH_GROWS: float = 2.0
const LASH_THERE: float = 0.72
const STIFF: float = 260.0
const DAMP: float = 11.0
## How it hauls while it is stuck: a jerk every so long (s), its load grown by this much till then, what holds it
## hopping so high (px) and turning so far (radians), over this long (s).
const JERK_EVERY: float = 0.5
const JERK: float = 0.3
const QUIVERS: float = 0.035
const STRAINS: float = 30.0
const HOPS: float = 6.0
const HOP_TURN: float = 0.09
const HOP_SECONDS: float = 0.26
## As it comes loose: how fast its tip whips back (loads a second), and how long it rings, its spring damped so little.
const WHIPS: float = -26.0
const RINGS: float = 0.9
const RING_DAMP: float = 3.5
## Its entrance: the share of its stage it is only shoved up over, how much of the way, and how far it hops off the
## ground (px).
const SHOVED: float = 0.45
const SHOVED_BY: float = 0.2
const HOPS_OUT: float = 20.0
## How far and how often it bobs in the sand till then (px, times a second).
const BOBS: float = 1.5
const BOB_RATE: float = 0.5
## How high over the floor its hook is tied as it lies there (px).
const LIES: float = 9.0
## How fast the reel turns as the line runs out, comes in, and comes in empty (degrees a second), and winding up.
const RUNS_OUT: float = 2600.0
const WINDS_IN: float = 900.0
const COMES_BACK: float = 540.0
const CLICKS: float = 60.0
## How fast it is startled, and out of its doze (shares a second), and how fast its eyes turn (their whole way a second).
const STARTLES: float = 7.0
const WAKES: float = 16.0
const LOOKS: float = 9.0
## How far its lids sink as it dozes in the sand (a share of how far they rise startled).
const DOZES: float = 1.5
## The hollow round what of it is over the sand: each part's middle from its foot, half as wide, half as high (px).
const HOLLOWS: PackedVector3Array = [Vector3(20.0, 30.0, 7.0), Vector3(-13.0, 12.0, 4.0)]
const HOLLOW: Color = Color(0.16, 0.1, 0.06, 0.42)
const HOLLOW_RIM: Color = Color(1.0, 0.93, 0.75, 0.3)
## The hook's own spring at rest, and how far behind it is drawn as a lash winds up (px).
const HOOK_STIFF: float = 60.0
const HOOK_DAMP: float = 3.2
const BEHIND: Vector2 = Vector2(40.0, 14.0)
## How fast light runs in along a taut line (its lengths a second), and how long each glint is (a share of it).
const GLINTS: float = 2.6
const GLINT: float = 0.1
## The taut line's tremble (px), and how often a second.
const SINGS: float = 1.1
const SING_RATE: float = 34.0
const POINTS: int = 13
## The longest step its springs take at once.
const LONGEST: float = 1.0 / 28.0

var _loaded: Array[LoadedPart] = []
var _hooks: Array[Sprite2D] = []
var _hook_at: PackedVector2Array = PackedVector2Array()
var _hook_speed: PackedVector2Array = PackedVector2Array()
## How much each hook is there (the second comes in with its phase).
var _there: PackedFloat32Array = PackedFloat32Array()
## Where each was as it left or came loose.
var _from: PackedVector2Array = PackedVector2Array()
var _was: PackedByteArray = PackedByteArray()
## How taut each line is (0 slack, 1 taut).
var _taut: PackedFloat32Array = PackedFloat32Array()
var _load: float = 0.0
var _load_speed: float = 0.0
## How far it is thrown over by its cast (0 to 1).
var _lashed: float = 0.0
## How it was loaded as its lash began (NAN: none does).
var _lash_from: float = NAN
var _startled: float = 0.0
## Which way its eyes are turned now.
var _looks: Vector2 = Vector2.ZERO
var _faces: float = 1.0
var _wants_side: float = 1.0
var _clock: float = 0.0
var _reel: LineReel = LineReel.new()
var _points: PackedVector2Array = PackedVector2Array()
var _marks: LineMarks = null
## What is drawn over everybody (the reel's sparks).
var _over: Node2D = null
var _heaved: float = 0.0
## Seconds its reel still runs away.
var _runs_left: float = 0.0
var _rings: float = 0.0
## What holds a hook and hops with it (null: nothing), and which hooks were dipped in water.
var _held: PropLook = null
## Whose look `_look_of` found last.
var _held_id: int = -1
var _held_look: PropLook = null
## Its line went with its body as that died (`leave_to`).
var _left: bool = false
var _wet: PackedByteArray = PackedByteArray()
var _drips: float = 0.0
## How much of it has come out of the ground, and the parts held back at the floor meanwhile (empty: it is out).
var _came: float = 1.0
var _in_ground: Array[BodyPart] = []


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_points.resize(POINTS)
	for column: Variant in [_hook_at, _hook_speed, _there, _from, _was, _taut, _wet]:
		column.resize(Hooks.MOST)
	_there[0] = 1.0
	if _hooks.is_empty():
		for part: Node in actor.find_children("*", "Sprite2D", true, false):
			if part is LoadedPart:
				_loaded.append(part as LoadedPart)
		for row in Hooks.MOST:
			var shown := Sprite2D.new()
			shown.name = "Hook%d" % (row + 1)
			shown.texture = hook
			shown.offset = -tied
			shown.visible = row == 0
			ArtDetail.fit(shown)
			add_child(shown)
			_hooks.append(shown)
		_marks = LineMarks.new(Z)
		add_child(_marks)
		_over = Node2D.new()
		_over.name = "Sparks"
		_over.z_index = Z
		_over.draw.connect(_draw_sparks)
		add_child(_over)
	for part in _loaded:
		part.line_from = StringName(tip.name) if tip != null else &""
		part.line_end = tip_end
		part.line_look = self
	if actor.events != null and not ViewLater.hears(actor.events.tide_told, _on_tide_told):
		ViewLater.hear(actor.events.tide_told, _on_tide_told)
		ViewLater.hear(actor.events.tide_moved, _on_tide_moved)
	# (Its other look has told how tall it is.)
	actor.take_drawn(_crown_over(seen.drawn_tall), self)
	_place_all()


## A wave comes: the sea is the way it comes from.
func _on_tide_told(_room: int, tide: RoomTide, corner: Vector2, inland: Vector2, along: Vector2, reaches: PackedFloat32Array, seconds: float) -> void:
	_marks.take_tide(tide, corner, inland, along, reaches, seconds)
	for part in _loaded:
		part.sea = -signf(inland.x) if not is_zero_approx(inland.x) else part.sea


func _on_tide_moved(_room: int, seconds: float) -> void:
	_marks.tide_moved(seconds)


## How high its head's top is over its feet as the scene stands it (px); `tall`: how tall it all is.
func _crown_over(tall: float) -> float:
	if crown == null or crown.texture == null:
		return tall
	var top := Vector2(0.0, crown.offset.y - crown.texture.get_height() * 0.5)
	var shown: Transform2D = Transform2D.IDENTITY
	var node: Node = crown
	while node != actor and node is Node2D:
		shown = (node as Node2D).transform * shown
		node = node.get_parent()
	return -(shown * top).y


## From its hand to the end of its tip.
func cast_rise() -> Vector2:
	return _end() - BodyView.drawn_of(actor) - actor.hand_offset


## Its hooks, but those thrown out.
func drawn_box() -> Rect2:
	var box := Rect2()
	for row in _hooks.size():
		if _hooks[row].visible and _was[row] == Hooks.State.NONE:
			var one: Rect2 = _hooks[row].global_transform * _hooks[row].get_rect()
			box = box.merge(one) if box.has_area() else one
	return box


## Its hooks hang still from its tip.
func sync() -> void:
	_load = 0.0
	_load_speed = 0.0
	_lashed = 0.0
	_lash_from = NAN
	_rings = 0.0
	_runs_left = 0.0
	_reel.settle(_runs_wild())
	_looks = _gaze()
	_hop(null, 0.0)
	_place_all()


func _place_all() -> void:
	for row in Hooks.MOST:
		_hook_at[row] = _end() + Vector2(0.0, hangs)
		_hook_speed[row] = Vector2.ZERO
		_was[row] = Hooks.State.NONE
		_there[row] = 1.0 if row == 0 or seen.phase >= second_from else 0.0


## The end of its tip, in the world.
func _end() -> Vector2:
	return tip.global_transform * tip_end if tip != null else global_position


## The bend its parts are under now, for tests.
func bent() -> float:
	return _load


func hook_place(row: int) -> Vector2:
	return _hook_at[row]


func marks() -> LineMarks:
	return _marks


## How much of it has come out of the ground (1: it stands).
func risen() -> float:
	return _came


func _exit_tree() -> void:
	_hop(null, 0.0)


func step(delta: float) -> void:
	if _left:
		return
	_clock += delta
	var wanted: float = 0.0
	var turning: float = 0.0
	var startled: float = 0.0
	var heaved: float = 0.0
	var strains: float = 0.0
	var holds: PropLook = null
	var hop: float = 0.0
	var winds_in: float = 0.0
	var winds: float = seen.telegraph_progress() if seen.is_telegraphing() else -1.0
	var whirled: Vector2 = _whirled()
	if winds >= 0.0:
		wanted = DRAWN * smoothstep(0.0, 0.8, winds)
		turning = -CLICKS * winds
	for row in Hooks.MOST:
		var state: int = seen.hook_state(row)
		if state != _was[row]:
			_from[row] = _hook_at[row]
			_turned(row, _was[row], state)
			_was[row] = state
		match state:
			Hooks.State.TOWS:
				var flown: bool = seen.hook_age(row) > FLIES
				var way: float = seen.hook_at(row).distance_to(BodyView.drawn_of(actor))
				var share: float = clampf(inverse_lerp(FAR, NEAR, way), 0.0, 1.0)
				wanted = maxf(wanted, lerpf(HOOKED, TOWING, share) if flown else 0.0)
				turning = WINDS_IN if flown else -RUNS_OUT
				winds_in = 1.0 if flown else 0.0
				heaved = maxf(heaved, lerpf(0.4, 0.9, share) if flown else 0.0)
				if flown:
					var at: Vector2 = seen.hook_at(row)
					_marks.drag(row, at + Vector2(0.0, seen.hook_high(row)), (BodyView.drawn_of(actor) - at).normalized())
			Hooks.State.STUCK:
				var age: float = seen.hook_age(row)
				var haul: float = fmod(age, JERK_EVERY) / JERK_EVERY
				wanted = STUCK + JERK * haul * haul + QUIVERS * sin(_clock * 75.0)
				heaved = lerpf(0.5, 1.25, haul * haul)
				strains = STRAINS * haul * haul
				winds_in = maxf(winds_in, haul)
				holds = _look_of(seen.hook_who(row))
				if age > JERK_EVERY:
					hop = maxf(1.0 - fmod(age, JERK_EVERY) / HOP_SECONDS, 0.0)
					if fmod(age, JERK_EVERY) < delta:
						_marks.land(seen.hook_at(row) + Vector2(0.0, seen.hook_high(row)), 0.5)
				startled = 1.0
			Hooks.State.BACK:
				turning = COMES_BACK
	_runs_left = runs_for if runs_by != &"" and winds >= 0.0 and seen.winds_by() == runs_by else maxf(_runs_left - delta, 0.0)
	if _runs_left > 0.0:
		var runs: float = smoothstep(0.0, 0.5, _runs_left) * (smoothstep(0.0, 1.0, winds) if winds >= 0.0 and seen.winds_by() == runs_by else 1.0)
		turning = -RUNS_OUT * runs
		winds_in = maxf(winds_in, runs)
		heaved = maxf(heaved, 0.35 * runs)
	if whirled != Vector2.INF:
		wanted = 0.45
		turning = -CLICKS
	if seen.is_dying():
		wanted = STUCK
		startled = 1.0
	if _came < SHOVED:
		startled = -DOZES
	_hop(holds, hop)
	if reel != null:
		_reel.step(delta, turning, strains, winds_in, _runs_wild(), _reel_at())
		if _reel.shock() > 0.0:
			startled = maxf(startled, _reel.shock())
	_heaved = lerpf(_heaved, heaved, minf(delta * 14.0, 1.0))
	_rings = maxf(_rings - delta, 0.0)
	_rise()
	_spring(delta, wanted)
	_lashed = lerpf(_lashed, 0.0, minf(delta * LASH_BACK, 1.0))
	if winds >= 1.0 - LASHES and delta > 0.0:
		var into: float = minf((winds - 1.0 + LASHES) / (LASHES * LASH_THERE), 1.0)
		if is_nan(_lash_from):
			# (A hook still out has it bent the other way.)
			_lash_from = _load
		_load = lerpf(_lash_from, LASHED, pow(into, LASH_GROWS))
		_lashed = pow(into, LASH_GROWS)
		_load_speed = 0.0
	elif winds < 1.0 - LASHES:
		_lash_from = NAN
	_looks = _looks.move_toward(_gaze(), delta * LOOKS)
	if _came > SHOVED and _came < 1.0:
		startled = 1.0
	_startled = move_toward(_startled, startled, delta * (WAKES if _startled < 0.0 or _came < 1.0 else STARTLES))
	_turn(delta)
	for part in _loaded:
		part.pulled = _load
		part.reeled = _reel.turned
		part.startled = _startled
		part.gaze = _looks
		part.hauled = _heaved
		part.lashed = _lashed
		part.faces = _faces
		part.take_shape()
	for row in Hooks.MOST:
		_move(row, delta, winds, whirled)
	if whirled != Vector2.INF and _hook_at[0].distance_squared_to(whirled) < WHIRLS * WHIRLS:
		_marks.whirl(_hook_at[0], BodyView.drawn_of(actor) + actor.hand_offset, -actor.hand_offset.y)
	_drip(delta)
	_marks.step(delta)
	queue_redraw()
	_over.queue_redraw()


## The hook `row` does something else now.
func _turned(row: int, was: int, state: int) -> void:
	_marks.let_go(row)
	if was == Hooks.State.STUCK:
		_load_speed = WHIPS
		_rings = RINGS
		_marks.ring(_end(), 22.0)
	if state == Hooks.State.BACK and was != Hooks.State.TOWS or state == Hooks.State.STUCK:
		var at: Vector2 = seen.hook_at(row) + Vector2(0.0, seen.hook_high(row))
		_marks.land(at)
		_wet[row] = 1 if _marks.is_wet(at) else 0
	elif state == Hooks.State.TOWS:
		_wet[row] = 0


func _drip(delta: float) -> void:
	_drips += delta
	if _drips < 0.07:
		return
	_drips = 0.0
	for row in Hooks.MOST:
		if _wet[row] != 0 and _was[row] == Hooks.State.BACK:
			_marks.drip(_hook_at[row], BodyView.drawn_of(actor).y - _hook_at[row].y)


## The look of the prop `id` (null: it is none).
func _look_of(id: int) -> PropLook:
	var body := actor.actors.view.node_of(id) as Actor if actor.actors != null else null
	if body == null:
		return null
	if id != _held_id or not is_instance_valid(_held_look) or _held_look.actor != body:
		_held_id = id
		_held_look = null
		for child in body.get_children():
			if child is PropLook:
				_held_look = child as PropLook
	return _held_look


## Its body dies: its hooks and what they left on the ground go on with `going`, from where they are.
func leave_to(going: PulledAway) -> void:
	if _left:
		return
	_left = true
	_hop(null, 0.0)
	remove_child(_marks)
	for row in Hooks.MOST:
		remove_child(_hooks[row])
	going.take_line(_marks, _hooks, _hook_at, hangs, line_color.lerp(spark, 0.5), line_shade)
	_hooks.clear()
	queue_redraw()


## `look` holds its hook, `share` of a hop still to go (1: it was jerked just now); whatever held it before stands
## still again.
func _hop(look: PropLook, share: float) -> void:
	if _held != null and _held != look and is_instance_valid(_held):
		_held.jerk(0.0, 0.0)
	_held = look
	if look != null:
		look.jerk(HOPS * sin(share * PI), HOP_TURN * sin(share * TAU) * _faces)


## It comes up out of the ground in its entrance's stage `comes`.
func _rise() -> void:
	var entrance: BossEntrance = actor.data.entrance if comes != &"" and actor.data != null and seen.is_spawning() and seen.spawn_style == BossEntrance.STYLE else null
	var before: float = _came
	_came = entrance.came(comes, seen.spawn_share() * entrance.seconds) if entrance != null else 1.0
	if _came >= 1.0 and _in_ground.is_empty():
		return
	if _came < 1.0 and _in_ground.is_empty():
		for part: Node in actor.find_children("*", "Sprite2D", true, false):
			if part is BodyPart:
				_in_ground.append(part as BodyPart)
	for part in _in_ground:
		part.hold_at_floor(_came < 1.0, BodyView.drawn_of(actor).y)
	if _came >= 1.0:
		_in_ground.clear()
	if before < SHOVED and _came >= SHOVED:
		_load_speed = -WHIPS
		_rings = RINGS
		_marks.land(BodyView.drawn_of(actor), 1.6)
	for part in _loaded:
		if part.turns_about:
			part.sunk = _sunk(_came)


## How far under the ground it is with `came` of its stage over (px; below 0: over it).
func _sunk(came: float) -> float:
	if came >= 1.0:
		return 0.0
	if came <= 0.0:
		return buried + BOBS * sin(_clock * BOB_RATE * TAU)
	if came < SHOVED:
		var through: float = came / SHOVED
		return buried * (1.0 - SHOVED_BY * smoothstep(0.0, 1.0, through)) + sin(_clock * 90.0) * 1.5 * through
	var out: float = (came - SHOVED) / (1.0 - SHOVED)
	# Out faster than it can stop, and down on its foot.
	var up: float = minf(out / 0.35, 1.0)
	return buried * (1.0 - SHOVED_BY) * (1.0 - up) * (1.0 - up) - HOPS_OUT * sin(maxf(out - 0.15, 0.0) / 0.85 * PI)


func _spring(delta: float, wanted: float) -> void:
	var left: float = delta
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		_load_speed += ((wanted - _load) * STIFF - _load_speed * (RING_DAMP if _rings > 0.0 else DAMP)) * by
		_load += _load_speed * by
		left -= by


## Where its reel is, in the world.
func _reel_at() -> Vector2:
	return reel.global_position


func _runs_wild() -> bool:
	return second_from >= 0 and seen.phase >= second_from


## Which way it looks (at most 1 long): after its hook, or where it aims.
func _gaze() -> Vector2:
	if reel != null:
		for row in Hooks.MOST:
			if _was[row] == Hooks.State.TOWS or _was[row] == Hooks.State.STUCK:
				return ((_hook_at[row] - _reel_at()) / 60.0).limit_length(1.0)
	return seen.aim.limit_length(1.0)


## It turns to the side it aims at, but never while something hangs on its line.
func _turn(delta: float) -> void:
	if absf(seen.aim.x) > SIDE and seen.hook_state(0) != Hooks.State.STUCK and seen.hook_state(1) != Hooks.State.STUCK:
		_wants_side = signf(seen.aim.x)
	_faces = move_toward(_faces, _wants_side, delta * 2.0 / TURNS)


## Where its hook whirls (a flail's cast) in the world; INF: it does not.
func _whirled() -> Vector2:
	if whirls_as == &"" or pose_dir().is_zero_approx() or shown_poses().staff_form_id(actor.id) != whirls_as:
		return Vector2.INF
	var point: Vector2 = shown_poses().staff_land_point(actor.id)
	return BodyView.drawn_of(actor) + actor.hand_offset + point if point.is_finite() else Vector2.INF


func _move(row: int, delta: float, winds: float, whirled: Vector2) -> void:
	var shown: Sprite2D = _hooks[row]
	_there[row] = move_toward(_there[row], 1.0 if row == 0 or seen.phase >= second_from or _was[row] != Hooks.State.NONE else 0.0, delta * 4.0)
	shown.visible = _there[row] > 0.0
	if not shown.visible:
		return
	var end: Vector2 = _end()
	var rest: Vector2 = end + Vector2(9.0 * _faces * row, hangs + 7.0 * row)
	var taut: float = 0.0
	var age: float = seen.hook_age(row)
	match _was[row]:
		Hooks.State.TOWS, Hooks.State.STUCK:
			_hook_at[row] = _from[row].lerp(seen.hook_at(row), minf(age / FLIES, 1.0))
			_hook_speed[row] = Vector2.ZERO
			taut = 1.0
		Hooks.State.BACK:
			var out: float = minf(age / FLIES, 1.0) if _from[row].distance_squared_to(seen.hook_at(row)) > 1.0 else 1.0
			var home: float = smoothstep(FLIES * 1.5, Hooks.BACK_SECONDS, age)
			_hook_at[row] = _from[row].lerp(seen.hook_at(row), out).lerp(rest, home) - Vector2(0.0, 14.0 * sin(home * PI))
			taut = 1.0 - home
		_:
			if whirled != Vector2.INF and row == 0:
				_hook_at[row] = _hook_at[row].lerp(whirled, minf(delta * 40.0, 1.0))
				_hook_speed[row] = Vector2.ZERO
				taut = 1.0
			else:
				if winds >= 0.0:
					# Swung up before it and over, back behind it: never across its face.
					var back: float = smoothstep(0.05, 0.6, winds)
					var side: float = 1.0 if _wants_side >= 0.0 else -1.0
					var over := Vector2.from_angle(lerpf(PI * 0.5, -PI + BEHIND.angle(), back))
					rest = end + over * Vector2(side, 1.0) * lerpf(hangs, BEHIND.length(), back)
					_hook_at[row] = _hook_at[row].lerp(rest, minf(delta * 30.0, 1.0) * smoothstep(0.0, 0.1, winds))
				_hang(row, delta, rest)
	if _came < 1.0:
		# It lies on the sand its body is in.
		_hook_at[row].y = minf(_hook_at[row].y, BodyView.drawn_of(actor).y - LIES)
	_taut[row] = move_toward(_taut[row], taut, delta * 14.0)
	shown.global_position = _hook_at[row]
	# It hangs plumb from its line, and points the way it flies.
	var way: Vector2 = _hook_at[row] - end
	var turn: float = way.angle() - PI * 0.5 if way.length_squared() > 4.0 else 0.0
	shown.rotation = lerp_angle(shown.rotation, turn, minf(delta * 25.0, 1.0))
	shown.scale = Vector2(absf(shown.scale.x) * (1.0 if _faces >= 0.0 else -1.0), shown.scale.y)
	shown.modulate.a = _there[row]
	shown.z_index = Z if _was[row] != Hooks.State.NONE or whirled != Vector2.INF else 0


func _hang(row: int, delta: float, rest: Vector2) -> void:
	var left: float = delta
	while left > 0.0:
		var by: float = minf(left, LONGEST)
		_hook_speed[row] += ((rest - _hook_at[row]) * HOOK_STIFF - _hook_speed[row] * HOOK_DAMP) * by
		_hook_at[row] += _hook_speed[row] * by
		left -= by
	# (Its line is only so long.)
	var from: Vector2 = _end()
	var most: float = hangs * 2.0
	if _hook_at[row].distance_squared_to(from) > most * most:
		_hook_at[row] = from + (_hook_at[row] - from).limit_length(most)


func _draw() -> void:
	if _left:
		return
	var end: Vector2 = to_local(_end())
	_draw_hollow()
	if reel != null:
		_reel.draw_line(self, _reel_place(), end, clampf(_load, -1.0, 1.0), line_color, line_shade)
	for row in Hooks.MOST:
		if _there[row] > 0.0:
			_draw_line(row, end, to_local(_hook_at[row]))


## A line: slack it hangs in a bow, taut it trembles, bright along its middle.
func _draw_line(row: int, from: Vector2, to: Vector2) -> void:
	var way: Vector2 = to - from
	var across: Vector2 = way.orthogonal().normalized()
	var slack: float = (1.0 - _taut[row]) * minf(way.length() * 0.16, 13.0)
	# (Its middle comes after its end.)
	var late: Vector2 = (_hook_speed[row] * -0.05).limit_length(8.0) * (1.0 - _taut[row])
	var sings: float = _taut[row] * SINGS * clampf(absf(_load) + 0.2, 0.0, 1.5)
	for n in POINTS:
		var along: float = float(n) / (POINTS - 1)
		var belly: float = sin(along * PI)
		_points[n] = from + way * along + (Vector2(0.0, slack) + late) * belly + across * sings * belly * sin(_clock * SING_RATE)
	var alpha: float = _there[row]
	LineReel.stroke(self, _points, line_color.lerp(spark, 0.5 * _taut[row]), line_shade, alpha)
	if _taut[row] <= 0.5 or way.length_squared() < 400.0:
		return
	for n in 2:
		var glint: float = 1.0 - fposmod(_clock * GLINTS + n * 0.5, 1.0)
		var head: Vector2 = from + way * glint
		draw_line(head, from + way * minf(glint + GLINT, 1.0), Color(spark, alpha), 2.0)
		draw_line(head, from + way * minf(glint + GLINT * 0.4, 1.0), Color(Color.WHITE, alpha), 3.0)


## What of it is over the sand lies in a hollow there, gone as it pops out.
func _draw_hollow() -> void:
	var there: float = 1.0 - smoothstep(SHOVED, SHOVED + 0.08, _came)
	if there <= 0.0:
		return
	var foot: Vector2 = to_local(BodyView.drawn_of(actor))
	for one in HOLLOWS:
		draw_set_transform(foot + Vector2(one.x * _faces, 1.0), 0.0, Vector2(1.0, one.z / one.y))
		draw_circle(Vector2.ZERO, one.y, Color(HOLLOW, HOLLOW.a * there))
		draw_arc(Vector2.ZERO, one.y + 2.0, 0.1, PI - 0.1, 20, Color(HOLLOW_RIM, HOLLOW_RIM.a * there), 3.0)
	draw_set_transform(Vector2.ZERO)


## Its reel, as big as it is and facing as it does, for `LineReel` to draw at.
func _reel_place() -> Transform2D:
	return Transform2D(Vector2(reel_radius * _faces, 0.0), Vector2(0.0, reel_radius), to_local(_reel_at()))


func _draw_sparks() -> void:
	if reel != null:
		_reel.draw_sparks(_over, _reel_place(), spark)
