class_name ShedFeather
extends Node2D
## The feather a weathercock (`VaneBody`) leaves standing where it planted a staff that casts on (`AttackPlan.stays`,
## `Spells.stand_staff`; the Lightning Rod: docs/milestones/boss-lightning-rod.md, "The feather in the roof"). Put
## under the actor. As its body winds the pattern up, the highest feather its charge has raised leaves the tail, flies
## over and lands on its quill where the shots will come from; there it turns with the pattern as a vane does, the
## cross on the floor under it pointing the ways they leave. It bends in the wind and shivers at each cast. Its
## place in the tail grows a new one meanwhile, and as the pattern ends it falls over and goes out.
##
## **Put out by a prop that takes its lightning** (`SkyCall.run_off`), it shows who did it: a thick bolt out of it into that
## prop, it goes dark, stands a moment as a burnt feather and falls that way.
##
## Drawn only, and nothing of it jumps: the next one waits till the last is gone, and what still stands as its body dies
## goes out by itself. A body that rests while it stands (`Actor.rest`) finds it standing there as it wakes. Nothing here
## allocates once it flies.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Seconds from the start of the wind-up till it leaves the tail, those it flies, how high and how far out over the
## bird's head (px), and its whole turns there.
const LEAVES: float = 0.45
const FLIES: float = 0.6
const HIGH: float = 84.0
const OUT: float = 44.0
const SPINS: float = 1.0
## How it stands: how far its art is turned (radians), how deep the quill goes in (px), and how it quivers as it lands
## (radians, how often a second, how fast that dies away).
const UPRIGHT: float = -1.05
const DEEP: float = 3.0
const QUIVER := Vector3(0.24, 9.0, 4.5)
## How much larger than in the tail it stands, the narrowest it is drawn as it turns, how far it leans with the wind
## (radians at its fastest).
const LARGE: float = 1.35
const EDGE: float = 0.55
const LEANS: float = 0.16
## It stands before the shots that leave it.
const STANDS_Z: int = Manager.DRAW_Z + 1
## How far it bends with the wind, and how far and how fast it sways (shares of its art's height at the tip; radians a second).
const BENDS: float = 0.22
const SWAYS := Vector2(0.09, 2.6)
## How it shivers at each cast: how hard it is struck (shares a second), how fast it shakes (radians a second), how fast that
## dies away; the longest step it is worked out in, and the longest frame (seconds).
const SHIVERS := Vector3(3.0, 48.0, 14.0)
const SHIVER_STEP := Vector2(1.0 / 60.0, 0.1)
## Its shadow on the floor: how long (a share of its height) and slanted (a share of that), and how dark.
const SHADE_LONG: float = 0.55
const SHADE_SLANT: float = 0.9
const SHADE_DARK: float = 0.5
## Seconds what still stands takes to go out once its body is gone.
const LEFT_BEHIND: float = 0.6
## Seconds one that stood as its body rested takes to be seen again as it wakes.
const WAKES: float = 0.4
## When, while it stands, the tail grows another in its place (seconds, from and to): the tail shows the body's charges.
const REGROWS := Vector2(0.8, 1.8)
## The share a second its cross grows at, and the seconds it takes to go: it falls over, and the tail grows it again.
const COMES: float = 1.7
const GOES: float = 0.8
const FALLS: float = 1.35
## Put out: the seconds it takes to go, the share of them it stands on before it falls, the seconds its bolt is seen and
## those it takes to get there, how thick that is (px), where it leaves the feather (from its foot) and how far up it ends
## on the prop (px).
const DRAINED: float = 1.7
const HOLDS: float = 0.5
const BOLT: float = 0.6
const BOLT_GETS: float = 0.1
const BOLT_WIDE: float = 40.0
const BOLT_FROM := Vector2(-24.0, -36.0)
const BOLT_UP: float = 8.0
## How often a second a band of light runs down it.
const RUNS: float = 1.1
## How fast what it takes for the wind follows it (a second), and what is its fastest (radians a second).
const FOLLOWS: float = 6.0
const FASTEST: float = 0.8
const BLANK: int = 2

enum Does { NOTHING, WAITS, FLIES, STANDS, GOES }

## The body's foot, whose `VanePart`s with a `charge` are its feathers.
@export var vane: VaneBody = null
## The look of its charge, on the floor and up the feather (`size`, `shown`, `turned`, `wind`, `t`, `on_floor`), and the
## feather's own (`charge`, `run`, `bend`, `burnt`).
@export var shader: Shader = null
@export var feather_shader: Shader = null
@export var size: Vector2 = Vector2(128.0, 128.0)
@export var climbs: Vector2 = Vector2(48.0, 64.0)
## The moment as it lands (content/cues).
@export var lands_cue: StringName = &""

var _actor: Actor = null
var _does: Does = Does.NOTHING
var _age: float = 0.0
var _foot: Vector2 = Vector2.ZERO
## Where it is drawn now (its foot, or beneath it as it flies).
var _stands_at: Vector2 = Vector2.ZERO
var _way: float = 0.0
var _wind: float = 0.0
var _shown: float = 0.0
var _climbs: float = 0.0
var _clock: float = 0.0
## Which way it stood first; how far it is burnt, where its lightning went (INF: nowhere) and how long ago.
var _first: float = 0.0
var _burnt: float = 0.0
## How far it is charged and bends (0 to 1), and how it leaned as it began to go.
var _charge: float = 0.0
var _bends: float = 0.0
var _leaned: float = 0.0
## How far it is shaken by its casts and how fast that goes, and the longest wait its staffs had at the last look.
var _shaken: float = 0.0
var _shakes: float = 0.0
var _waits: float = 0.0
## The tail feather that flew or stood as its body left the tree (null: none did), and whether this one stood before it.
var _stood: VanePart = null
var _woken: bool = false
var _went: Vector2 = Vector2.INF
## The tail feather it is, and how that one is drawn as it leaves.
var _part: VanePart = null
var _from: Transform2D = Transform2D.IDENTITY
var _lit := Color.WHITE
var _feathers: Array[VanePart] = []
## What stands among the bodies, at its foot: it turns, and the feather in it is turned upright. Its cross goes with it,
## on the floor.
var _stand: Node2D = null
var _turns: Node2D = null
var _feather: Sprite2D = null
var _climbing: Sprite2D = null
var _cross: Sprite2D = null
var _shade: Sprite2D = null
var _bolt: Sprite2D = null
var _feather_look: ShaderMaterial = null
var _climb_look: ShaderMaterial = null
var _cross_look: ShaderMaterial = null
var _bolt_look: ShaderMaterial = null


func _enter_tree() -> void:
	# (Heard anew each time: a body that rested comes back without a `_ready`.)
	_actor = get_parent() as Actor
	if _actor != null and _actor.events != null:
		ViewLater.hear(_actor.events.discharge_arc, _on_arc)


func _ready() -> void:
	if vane != null:
		for part: Node in vane.find_children("*", "Sprite2D", true, false):
			if part is VanePart and (part as VanePart).charge > 0:
				_feathers.append(part as VanePart)
	_make_stand()


func _make_stand() -> void:
	var blank: Image = Image.create_empty(BLANK, BLANK, false, Image.FORMAT_RGBA8)
	blank.fill(Color.WHITE)
	var quad: ImageTexture = ImageTexture.create_from_image(blank)
	_cross_look = _look_of(size, 1.0)
	_cross = _quad_of(quad, size, _cross_look, "Cross")
	_cross.offset = Vector2.ONE * -0.5 * BLANK
	_cross.top_level = true
	_cross.z_as_relative = false
	_cross.z_index = RoomBase.FLOOR_Z + 1
	_stand = Node2D.new()
	_stand.name = "ShedFeather"
	_stand.add_child(_cross)
	_shade = Sprite2D.new()
	_shade.name = "Shade"
	_shade.top_level = true
	_shade.z_as_relative = false
	_shade.z_index = RoomBase.FLOOR_Z + 1
	_shade.visible = false
	_stand.add_child(_shade)
	_turns = Node2D.new()
	_turns.name = "Turns"
	_turns.visible = false
	_stand.add_child(_turns)
	_feather_look = ShaderMaterial.new()
	_feather_look.shader = feather_shader
	_feather = Sprite2D.new()
	_feather.name = "Feather"
	_feather.material = _feather_look
	_feather.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_turns.add_child(_feather)
	_climb_look = _look_of(climbs, 0.0)
	_climbing = _quad_of(quad, climbs, _climb_look, "Climbing")
	_climbing.offset = Vector2(-0.5, -1.0) * BLANK
	_stand.add_child(_climbing)
	_bolt_look = _look_of(Vector2(BOLT_WIDE, BOLT_WIDE), 2.0)
	_bolt = _quad_of(quad, Vector2(BOLT_WIDE, BOLT_WIDE), _bolt_look, "Bolt")
	_bolt.offset = Vector2(0.0, -0.5) * BLANK
	_bolt.top_level = true
	_bolt.z_as_relative = false
	_bolt.z_index = STANDS_Z
	_stand.add_child(_bolt)


func _exit_tree() -> void:
	if _actor != null and _actor.events != null and ViewLater.hears(_actor.events.discharge_arc, _on_arc):
		ViewLater.unhear(_actor.events.discharge_arc, _on_arc)
	# It stands among the bodies, not under this one: it goes out by itself, and the next is another.
	if _stand != null and _stand.is_inside_tree():
		if _does == Does.NOTHING:
			_stand.queue_free()
		else:
			var out: Tween = _stand.create_tween().set_parallel()
			out.tween_property(_cross_look, ^"shader_parameter/shown", 0.0, LEFT_BEHIND)
			out.tween_property(_climb_look, ^"shader_parameter/shown", 0.0, LEFT_BEHIND)
			out.tween_property(_bolt_look, ^"shader_parameter/shown", 0.0, LEFT_BEHIND)
			out.tween_property(_turns, ^"modulate:a", 0.0, LEFT_BEHIND)
			out.tween_property(_shade, ^"modulate:a", 0.0, LEFT_BEHIND)
			out.chain().tween_callback(_stand.queue_free)
		_stand = null
	_stood = _part if _does == Does.FLIES or _does == Does.STANDS else null
	if _part != null:
		_part.shed = 0.0
	_part = null
	_does = Does.NOTHING


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _stand != null and is_instance_valid(_stand) and _stand.get_parent() == null:
		_stand.free()


func _look_of(large: Vector2, floors: float) -> ShaderMaterial:
	var look := ShaderMaterial.new()
	look.shader = shader
	look.set_shader_parameter(&"size", large)
	look.set_shader_parameter(&"on_floor", floors)
	look.set_shader_parameter(&"shown", 0.0)
	return look


func _quad_of(texture: Texture2D, large: Vector2, look: ShaderMaterial, called: String) -> Sprite2D:
	var quad := Sprite2D.new()
	quad.name = called
	quad.texture = texture
	quad.centered = false
	quad.scale = large / BLANK
	quad.material = look
	quad.visible = false
	return quad


func _process(delta: float) -> void:
	if _actor == null or _actor.spells == null or vane == null:
		return
	var seen: SpellsView = SpellsView.seen_of(_actor.spells) as SpellsView
	if seen == null:
		return
	step(_hand(seen), seen, delta)


## The first hand whose staff stands apart from its body, a feather for it (-1: none).
func _hand(seen: SpellsView) -> int:
	for hand in SpellLimits.STAFFS:
		if _stands_for(seen, hand):
			return hand
	return -1


## Whether the staff of `hand` stands apart as lightning: what only rains (`StaffBase.rains`) has no feather.
func _stands_for(seen: SpellsView, hand: int) -> bool:
	if not seen.is_standing(_actor.id, hand):
		return false
	var staff: StaffBase = seen.staff_of(_actor.id, hand)
	return staff == null or not staff.rains


## Lightning jumps from `from` to `to`: out of what stands here, it is put out.
func _on_arc(by: int, from: Vector2, to: Vector2) -> void:
	if _actor == null or by != _actor.id or _does == Does.NOTHING or _went.is_finite() or from.distance_to(_foot) >= 1.0:
		return
	_went = to
	if _does == Does.GOES:
		# (It was seen to end first.)
		_age = 0.0


func step(hand: int, seen: SpellsView, delta: float) -> void:
	_clock = fmod(_clock + delta, 3600.0)
	if hand >= 0 and _does == Does.NOTHING:
		_begin(seen.cast_origin_of(_actor.id, hand), seen.cast_way_of(_actor.id, hand).angle())
		if _stood != null:
			_wake()
	_stood = null
	if _does == Does.NOTHING:
		return
	_age += delta
	# (In flight it lands first.)
	if hand < 0 and (_does == Does.WAITS or _does == Does.STANDS):
		if _does == Does.WAITS:
			# Its feather never left: only the cross goes.
			_part = null
		_does = Does.GOES
		_age = 0.0
		_leaned = _turns.rotation
	if hand >= 0 and _does != Does.GOES:
		_turn_with(seen.cast_way_of(_actor.id, hand).angle(), delta)
	_shiver(seen, delta)
	match _does:
		Does.WAITS:
			if _age >= LEAVES:
				_leave_tail()
		Does.FLIES:
			_fly()
			if _does == Does.STANDS and hand >= 0:
				LookCues.ask(lands_cue, _actor.id, _foot, Vector2.UP)
		Does.STANDS:
			_stand_there()
		Does.GOES:
			_go(delta)
	_show()


func _begin(foot: Vector2, way: float) -> void:
	_does = Does.WAITS
	_age = 0.0
	_foot = foot
	_way = way
	_wind = 0.0
	_shown = 0.0
	_climbs = 0.0
	_first = way
	_burnt = 0.0
	_charge = 0.0
	_bends = 0.0
	_shaken = 0.0
	_shakes = 0.0
	_waits = 0.0
	_woken = false
	_went = Vector2.INF
	if _stand == null:
		_make_stand()
	if _stand.get_parent() == null:
		_actor.get_parent().add_child(_stand)
	_cross.global_position = foot
	_cross.visible = true
	_part = null
	for part: VanePart in _feathers:
		if _part == null or vane.charged(part.charge) + 0.01 * part.charge > vane.charged(_part.charge) + 0.01 * _part.charge:
			_part = part


## It stood here as its body rested: it does so again, seen little by little, and the tail keeps its own.
func _wake() -> void:
	_part = _stood
	_take_looks()
	_part = null
	var art: float = 1.0 / float(ArtDetail.of(_feather.texture)) if _feather.texture != null else 1.0
	_feather.scale = Vector2.ONE * art * LARGE
	_woken = true
	_turns.modulate.a = 0.0
	_land()


## Struck by each cast of the staffs that stand here (the wait after it begins), it shakes and comes to rest.
func _shiver(seen: SpellsView, delta: float) -> void:
	var waits: float = 0.0
	for hand in SpellLimits.STAFFS:
		if _stands_for(seen, hand):
			waits = maxf(waits, seen.cooldown_left(_actor.id, hand))
	if _does == Does.STANDS and waits > _waits + 0.001:
		_shakes += SHIVERS.x
	_waits = waits
	var whole: float = minf(delta, SHIVER_STEP.y)
	var steps: int = ceili(whole / SHIVER_STEP.x - 0.001)
	for n in steps:
		_shakes += (-SHIVERS.y * SHIVERS.y * _shaken - 2.0 * SHIVERS.z * _shakes) * whole / steps
		_shaken += _shakes * whole / steps


func _turn_with(way: float, delta: float) -> void:
	var by: float = angle_difference(_way, way)
	_way = way
	if delta > 0.0:
		_wind = lerpf(_wind, clampf(by / delta / FASTEST, -1.0, 1.0), 1.0 - exp(-FOLLOWS * delta))
	# Two shares: where it will stand is seen before it is there.
	_shown = move_toward(_shown, 0.45 if _does == Does.WAITS or _does == Does.FLIES else 1.0, COMES * delta)


func _leave_tail() -> void:
	_does = Does.FLIES
	_age -= LEAVES
	if _part == null:
		return
	_take_looks()
	_from = _part.global_transform
	_lit = _part.self_modulate
	_part.shed = 1.0
	_fly()


## It is drawn as the tail feather it is.
func _take_looks() -> void:
	# (Its own picture, not its place on a page of many: it is drawn on a larger sheet than its art.)
	_feather.texture = TexturePage.source_of(_part.texture)
	_feather.offset = _part.offset
	_shade.texture = _feather.texture
	_shade.offset = _part.offset
	_shade.visible = true
	_turns.visible = true


func _fly() -> void:
	var way: float = clampf(_age / FLIES, 0.0, 1.0)
	var eased: float = way * way * (3.0 - 2.0 * way)
	# In the tail it lay behind the bird: so it passes behind its body, and is before it only once it has landed.
	var behind: float = BodyView.drawn_of(_actor).y - 1.0
	var arc: float = 4.0 * way * (1.0 - way)
	var side: float = signf(_from.determinant())
	_stands_at = Vector2(lerpf(_from.origin.x, _foot.x, eased) - side * OUT * arc, behind)
	_stand.global_position = _stands_at
	var up: float = lerpf(_from.origin.y, _foot.y, eased) - behind - HIGH * arc
	_turns.position = Vector2(0.0, up + DEEP * way)
	_turns.scale = Vector2(lerpf(side, _facing(), way), 1.0)
	_turns.rotation = 0.0
	var art: float = 1.0 / float(ArtDetail.of(_feather.texture)) if _feather.texture != null else 1.0
	_feather.scale = _from.get_scale().abs().lerp(Vector2.ONE * art * LARGE, eased)
	_feather.self_modulate = _lit.lerp(Color.WHITE, way)
	var was: float = side * (_from.x * side).angle()
	_feather.rotation = lerpf(was, UPRIGHT - TAU * SPINS, eased)
	if way >= 1.0:
		_age -= FLIES
		_land()
		_stand_there()


func _land() -> void:
	_does = Does.STANDS
	_feather.rotation = UPRIGHT
	_climbing.z_as_relative = false
	_climbing.z_index = STANDS_Z
	_turns.z_as_relative = false
	_turns.z_index = STANDS_Z


## How wide it is drawn as it goes round with the pattern: broad as it lands, never so narrow that it is lost.
func _facing() -> float:
	return maxf(cos(angle_difference(_first, _way)), EDGE)


func _stand_there() -> void:
	_stands_at = _foot
	_stand.global_position = _stands_at
	_turns.position = Vector2(0.0, DEEP)
	_turns.scale = Vector2(_facing(), 1.0)
	_turns.rotation = LEANS * _wind + QUIVER.x * sin(_age * QUIVER.y * TAU) * exp(-QUIVER.z * _age)
	if _woken:
		_turns.modulate.a = minf(_age / WAKES, 1.0)
	if _part != null:
		_part.shed = 1.0 - smoothstep(REGROWS.x, REGROWS.y, _age)


func _go(delta: float) -> void:
	var drained: bool = _went.is_finite()
	var way: float = clampf(_age / (DRAINED if drained else GOES), 0.0, 1.0)
	_wind = move_toward(_wind, 0.0, delta * 3.0)
	_shown = minf(_shown, 1.0 - (minf(way * 3.0, 1.0) if drained else way))
	var over: float = -1.0 if drained and _went.x < _foot.x else 1.0
	var falls: float = maxf((way - HOLDS) / (1.0 - HOLDS), 0.0) if drained else way
	_turns.rotation = lerpf(_leaned, over * FALLS, falls * falls)
	if drained:
		_burnt = smoothstep(BOLT * 0.4, BOLT, _age)
		_strike(clampf(_age / BOLT, 0.0, 1.0))
	_turns.modulate.a = minf(_turns.modulate.a, 1.0 - smoothstep(0.55, 1.0, falls))
	if _part != null:
		_part.shed = minf(_part.shed, 1.0 - smoothstep(0.3, 1.0, way))
	if way >= 1.0:
		_does = Does.NOTHING
		_turns.visible = false
		_turns.modulate.a = 1.0
		_cross.visible = false
		_climbing.visible = false
		_shade.visible = false
		_bolt.visible = false
		_turns.z_as_relative = true
		_turns.z_index = 0


## The bolt out of it into what put it out, `way` (0 to 1) through its time.
func _strike(way: float) -> void:
	var from: Vector2 = _foot + BOLT_FROM * _turns.scale
	var along: Vector2 = _went + Vector2(0.0, -BOLT_UP) - from
	var large := Vector2(along.length() + BOLT_WIDE * 0.5, BOLT_WIDE)
	_bolt.visible = way < 1.0
	_bolt.global_position = from
	_bolt.rotation = along.angle()
	_bolt.scale = large / BLANK
	_bolt_look.set_shader_parameter(&"size", large)
	_bolt_look.set_shader_parameter(&"shown", 1.0 - way)
	_bolt_look.set_shader_parameter(&"turned", minf(_age / BOLT_GETS, 1.0))
	_bolt_look.set_shader_parameter(&"t", _clock)


## Its shadow lies on the floor from its foot, as it stands, flies or falls.
func _cast_shade() -> void:
	if not _shade.visible:
		return
	var own: Transform2D = Transform2D(_turns.rotation, _turns.scale, 0.0, Vector2.ZERO) * Transform2D(_feather.rotation, _feather.scale, 0.0, Vector2.ZERO)
	var flat := Transform2D(Vector2(1.0, 0.0), Vector2(-SHADE_SLANT, -1.0) * SHADE_LONG, Vector2.ZERO)
	var up: float = maxf(-_turns.position.y, 0.0) if _does == Does.FLIES else 0.0
	_shade.global_transform = Transform2D(0.0, Vector2(_stands_at.x + up * SHADE_SLANT * SHADE_LONG, _foot.y)) * flat * own
	var come: float = smoothstep(0.3, 1.0, _age / FLIES) if _does == Does.FLIES else 1.0
	_shade.modulate = Color(0.0, 0.0, 0.0, SHADE_DARK * come * _turns.modulate.a)


func _show() -> void:
	_cast_shade()
	_cross_look.set_shader_parameter(&"shown", _shown)
	_cross_look.set_shader_parameter(&"turned", _way)
	_cross_look.set_shader_parameter(&"wind", _wind)
	_cross_look.set_shader_parameter(&"t", _clock)
	if _does == Does.GOES:
		_charge = minf(_charge, 1.0 - _burnt if _went.is_finite() else clampf(1.0 - 2.0 * _age / GOES, 0.0, 1.0))
		_bends = minf(_bends, 1.0 - _burnt)
	else:
		_charge = clampf(_age / FLIES, 0.0, 1.0) if _does == Does.FLIES else 1.0
		_bends = _charge
	_feather_look.set_shader_parameter(&"charge", _charge)
	_feather_look.set_shader_parameter(&"burnt", _burnt)
	_feather_look.set_shader_parameter(&"bend", _bends * (BENDS * _wind + SWAYS.x * sin(_clock * SWAYS.y)) + _shaken)
	_feather_look.set_shader_parameter(&"run", fposmod(_clock * RUNS, 1.0))
	if _does == Does.STANDS:
		_climbs = clampf(_shown * 2.0 - 0.9, 0.0, 1.0)
	elif _does == Does.GOES:
		_climbs = minf(_climbs, _charge)
	_climbing.visible = _climbs > 0.0
	if _climbing.visible:
		_climb_look.set_shader_parameter(&"shown", _climbs)
		_climb_look.set_shader_parameter(&"t", _clock)
