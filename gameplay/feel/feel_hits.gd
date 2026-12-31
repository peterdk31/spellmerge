class_name FeelHits
extends Object
## Feel's hits (gameplay/feel/feel.gd, the header): a hit's flash, squash, shake and sound
## (`_on_damage_dealt`, `_juice`), a shot's impact on a body or a wall, its end, a deflect or block,
## the hit sprites' squash (`_react`, `_step_reactions`), and a death's break into motes and its
## remnant. Methods working on Feel (`feel`), whose members hold all of it.

## The least seconds between two shakes of one body no hit flashes (`_shake`), and the meta with its last one.
const SHAKE_EVERY: float = 0.1
const SHAKEN: StringName = &"shaken_at"
## Drawn this tall (px), a body still takes a hit's whole squash.
const SQUASH_TALL: float = 64.0
const DRAWN_TALL: StringName = &"drawn_tall"
const FeelScript := preload("res://gameplay/feel/feel.gd")
const BodyLooksScript := preload("res://gameplay/feel/body_looks.gd")
const HitRepeatsScript := preload("res://gameplay/feel/hit_repeats.gd")
const ElementSoundsScript := preload("res://gameplay/feel/element_sounds.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const CardSoundsScript := preload("res://gameplay/feel/card_sounds.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## A bolt's cue where its life runs out, when its carrier card names no `expire_cue`.
const EXPIRE_CUE: StringName = &"expire"

## Not Feel's own: Feel, the other jobs this one calls and Feel's containers it works on, each
## Feel's own (shared, never a copy), linked by `link`.
const LINKED: Array[StringName] = [&"feel", &"_job_cues", &"_job_view", &"_juiced_frame", &"_juiced_step", &"_juiced_body", &"_juiced_by", &"_juiced_kind", &"_card_sounds", &"_react_actor", &"_react_of_actor", &"_react_sprites", &"_react_scale", &"_react_written", &"_react_left", &"_react_total", &"_react_amount", &"_flash_seconds", &"_body_looks", &"_hit_repeats", &"_element_sounds"]

var feel: FeelScript = null
var _job_cues: FeelCues = null
var _job_view: FeelView = null
var _juiced_frame: PackedInt64Array
var _juiced_step: PackedInt64Array
var _juiced_body: PackedInt64Array
var _juiced_by: PackedInt32Array
var _juiced_kind: Array[StringName]
var _card_sounds: CardSoundsScript
var _react_actor: PackedInt32Array
var _react_of_actor: PackedInt32Array
var _react_sprites: PackedInt64Array
var _react_scale: PackedVector2Array
var _react_written: PackedVector2Array
var _react_left: PackedFloat32Array
var _react_total: PackedFloat32Array
var _react_amount: PackedFloat32Array
var _flash_seconds: PackedFloat32Array
var _body_looks: BodyLooksScript
var _hit_repeats: HitRepeatsScript
var _element_sounds: ElementSoundsScript


## Takes Feel and its containers and jobs, by the names in LINKED (`Feel._link_jobs`).
func link(owner: FeelScript) -> void:
	feel = owner
	for name: StringName in LINKED:
		if name != &"feel":
			set(name, owner.get(name))


## Flash and squash the hit sprites for `real_delta` seconds, and put back those done.
func _step_reactions(real_delta: float) -> void:
	var at: int = feel._react_count - 1
	while at >= 0:
		_react_left[at] -= real_delta
		var sprite := instance_from_id(_react_sprites[at]) as Sprite2D
		var alive: bool = sprite != null
		if alive and sprite.scale != _react_written[at]:
			# The sprite's owner changed the scale (a dash look): that is the new base.
			_react_scale[at] = sprite.scale
		if _react_left[at] <= 0.0 or not alive:
			if alive:
				sprite.material = null
				LitArt.again(sprite)
				sprite.scale = _react_scale[at]
			_drop_reaction(at)
		else:
			var squash: float = _react_amount[at] * _react_left[at] / maxf(_react_total[at], 0.001)
			_react_written[at] = _react_scale[at] * Vector2(1.0 + squash, 1.0 - squash)
			sprite.scale = _react_written[at]
		at -= 1


## The world transform a dead body's art is broken from (S3, `Spectacle.break_body`): its sprite's,
## at its rest scale (a body killed mid-squash would otherwise break squashed).
func _rest_transform(sprite: Sprite2D, dead: Node) -> Transform2D:
	var rest: Vector2 = sprite.global_scale
	var at: int = _find_reaction(sprite.get_instance_id(), FeelScript._actor_of(dead))
	if at >= 0 and sprite.scale.x != 0.0 and sprite.scale.y != 0.0:
		rest = rest / sprite.scale * _react_scale[at]
	# From as high as it was drawn: a body that hovered (`LeapLook`) breaks where it was seen.
	var lift: float = feel._leap_look.height_of(dead as Actor) if dead is Actor else 0.0
	return Transform2D(sprite.global_rotation, rest, sprite.global_skew, sprite.global_position - Vector2(0.0, lift))


## The Sprite2D a body shows as: its `Sprite` child; null for none.
func _body_sprite(body: Node) -> Sprite2D:
	if body == null or not is_instance_valid(body):
		return null
	return body.get_node_or_null("Sprite") as Sprite2D


## What a body that does not flash shows where a hit lands (`PropLook.HIT_CUE`), at most once in SHAKE_EVERY.
func _shake(sprite: Sprite2D, where: Vector2) -> void:
	var cue: StringName = sprite.get_meta(PropLook.HIT_CUE, &"")
	if cue == &"" or feel._clock - float(sprite.get_meta(SHAKEN, -SHAKE_EVERY)) < SHAKE_EVERY:
		return
	sprite.set_meta(SHAKEN, feel._clock)
	_job_cues.play_cue(cue, ActorsScript.NONE, where)


## Start the white flash and the squash (wide and low) of the hit node's `Sprite` child, if it
## has one, for `hit_flash_seconds`; a hit on a sprite still reacting starts it again.
func _react(target: Node, where: Vector2) -> void:
	var seconds: float = feel.preset.hit_flash_seconds
	var amount: float = feel.preset.hit_squash
	if seconds <= 0.0 or target == null or not is_instance_valid(target):
		return
	var sprite := target.get_node_or_null("Sprite") as Sprite2D
	if sprite == null:
		return
	# A prop whose look answers hits with a flare of its own (`PropStateLook.flare`).
	if sprite.get_meta(PropLook.OWN_HIT, false):
		_shake(sprite, where)
		return
	var id: int = sprite.get_instance_id()
	var actor: int = FeelScript._actor_of(target)
	var at: int = _find_reaction(id, actor)
	if at < 0:
		if feel._react_count == _react_sprites.size():
			_grow_reactions(maxi(feel._react_count * 2, FeelScript.REACT_START))
		at = feel._react_count
		feel._react_count += 1
		_react_sprites[at] = id
		_react_actor[at] = actor
		if actor >= 0 and actor < _react_of_actor.size():
			_react_of_actor[actor] = at
		_react_scale[at] = sprite.scale
		_react_written[at] = sprite.scale
	_react_left[at] = seconds
	_react_total[at] = seconds
	_react_amount[at] = amount * _squash_share(sprite)
	# One material shared by every flashing sprite (its flash is the shader's): nothing per flash.
	sprite.material = feel._hit_flash_material


## How much of the squash a body takes: all of it up to SQUASH_TALL, less the taller it is drawn, so that a tall
## one's head goes down no farther than theirs (and stays under its eyes). Measured at its first hit.
static func _squash_share(sprite: Sprite2D) -> float:
	if not sprite.has_meta(DRAWN_TALL):
		sprite.set_meta(DRAWN_TALL, maxf(-BodyPart.reach_of(sprite, sprite.get_transform(), -1.0), 1.0))
	var share: float = minf(SQUASH_TALL / float(sprite.get_meta(DRAWN_TALL)), 1.0)
	return share * share


## The reaction of the sprite with instance id `sprite` (of the actor `actor`, -1 for none), or -1.
func _find_reaction(sprite: int, actor: int) -> int:
	if actor >= 0 and actor < _react_of_actor.size():
		var at: int = _react_of_actor[actor]
		return at if at >= 0 and at < feel._react_count and _react_sprites[at] == sprite else -1
	var found: int = _react_sprites.find(sprite)
	return found if found < feel._react_count else -1


## Reaction `at` ends: the last one takes its place.
func _drop_reaction(at: int) -> void:
	var last: int = feel._react_count - 1
	var actor: int = _react_actor[at]
	if actor >= 0 and actor < _react_of_actor.size() and _react_of_actor[actor] == at:
		_react_of_actor[actor] = -1
	if at != last:
		_react_sprites[at] = _react_sprites[last]
		_react_actor[at] = _react_actor[last]
		_react_scale[at] = _react_scale[last]
		_react_written[at] = _react_written[last]
		_react_left[at] = _react_left[last]
		_react_total[at] = _react_total[last]
		_react_amount[at] = _react_amount[last]
		var moved: int = _react_actor[at]
		if moved >= 0 and moved < _react_of_actor.size() and _react_of_actor[moved] == last:
			_react_of_actor[moved] = at
	_react_sprites[last] = 0
	feel._react_count = last


## Room for `size` reactions (they only grow), and the index by actor id once.
func _grow_reactions(size: int) -> void:
	if _react_of_actor.is_empty():
		_react_of_actor.resize(ActorsScript.ACTORS)
		_react_of_actor.fill(-1)
	_react_sprites.resize(size)
	_react_actor.resize(size)
	_react_scale.resize(size)
	_react_written.resize(size)
	_react_left.resize(size)
	_react_total.resize(size)
	_react_amount.resize(size)


## The tick's rows are told apart from the frames of hand-sent events by this: a row's frame is
## ROW_FRAMES plus its tick (`HitTable.tick`), a hand-sent event's the physics frame it came in.
const ROW_FRAMES: int = 1 << 40
## `_breaks_kept`'s `upto` for every kept death.
const ALL_ROWS: int = 1 << 62


## Every hit, impact, damage, death, reaction and arc of the ticks since the last drawn frame (the
## projectile manager's view's hit table `table`, `hit_view`: perf plan H2, H3d, H3d2, T4-10b),
## shown in the order they were sent
## (the reactions, arcs and deaths' breaks first, as when they were shown in the tick), as their events were before,
## then forgotten (`HitTable.read_done`). Feel's step calls it first, so they count toward
## the same frame's caps (`_body_looks`, the hit shares, the flashes and sounds) as when they were
## heard in the tick.
func read_rows(table: HitTable) -> void:
	# The columns once (a read through `table` is a lookup by name; the packed arrays are shared,
	# never copied, as nothing writes them while they are read: the table is the view's, and the
	# ticks write their own).
	var first: int = table.first
	var kinds: PackedByteArray = table.kind
	var ticks: PackedInt32Array = table.tick
	var casters: PackedInt32Array = table.caster
	var bodies: PackedInt64Array = table.target_id
	var points: PackedVector2Array = table.at
	var headings: PackedVector2Array = table.heading
	var look_tags: PackedInt64Array = table.look_tag
	var cards: Array[StringName] = table.card
	var cores: PackedColorArray = table.core
	var looks: PackedInt32Array = table.look
	var count: int = table.rows
	# What was shown as it was heard in the tick first, in the order it was sent (perf plan H3d,
	# H3d2): the reactions, the arcs and the deaths' breaks, so before every row of the frame (their
	# flashes under the hits', drawn oldest first; their motes first). They are few: the rows before
	# the first of them are not walked for it (`_first_shown_early`).
	var kept: int = 0
	for row in range(_first_shown_early(kinds, count), count):
		var what: int = kinds[row]
		if what == HitTable.ROW_REACTION:
			feel._job_statuses.reaction(casters[row], table.reaction[row], points[row], table.tag[row], looks[row], table.shot[row])
		elif what == HitTable.ROW_ARC:
			feel._job_statuses.arc(casters[row], points[row], headings[row])
		elif what == HitTable.ROW_DEATH:
			kept = _breaks_kept(kept, first + row)
	# (Any break whose row a full table forgot, `HitTable.MOST_HELD`.)
	_breaks_kept(kept)
	# The rows, as `_impact` and `_damage` show a hand-sent event (the same looks, by the same
	# functions), less what a row need not do again (perf plan T4-11, 2026-12-02: hundreds of rows a
	# frame in a storm, most of them past their body's looks): a row's staff group is worked out
	# once, a caster's ramp once a run of its rows, and what a shot's impact leaves for its damage
	# (`_impact_target` and its kin: Feel's, a lookup by name each) is written when a row reads it
	# (`_damage`) or the rows end, not at every impact; the last impact's is all that is ever read.
	var body_looks: BodyLooksScript = _body_looks
	var view: ActorsView = feel._actor_view()
	var ramp_of: int = ActorsScript.NONE - 1
	var ramp: int = ActorsScript.NONE
	var left: bool = false
	var left_body: int = 0
	var left_caster: int = 0
	var left_frame: int = 0
	var left_looked: bool = false
	for row in count:
		var what: int = kinds[row]
		if what == HitTable.ROW_HIT or what == HitTable.ROW_WALL:
			var caster: int = casters[row]
			var tag: int = look_tags[row]
			var body: int = bodies[row] if what == HitTable.ROW_HIT else 0
			# (A spell's tag names its staff itself, `Spectacle.hit_group` written out: most rows.)
			var group: int = ((tag >> SpellTag.CASTER_SHIFT) & SpellTag.CASTER_MASK) * ProjectileManagerScript.GROUP_STAFFS + ((tag >> SpellTag.STAFF_SHIFT) & 3) if tag >= SpellTag.FLAG and tag < SpellTag.LIMIT else SpectacleScript.hit_group(caster, tag)
			var looked: bool = body_looks.take(body if body != 0 else _wall_spot(points[row]), group)
			if body != 0:
				left = true
				left_body = body
				left_caster = caster
				left_frame = ROW_FRAMES + ticks[row]
				left_looked = looked
			if not looked:
				continue
			if caster != ramp_of:
				ramp_of = caster
				ramp = view.ramp_of(caster) if view != null else ActorsScript.NONE
			if body != 0:
				_show_body_impact(caster, group, ramp, points[row], headings[row], tag, cards[row], cores[row], looks[row], true)
			else:
				_show_wall_impact(caster, group, ramp, tag, points[row], headings[row], cards[row], cores[row], looks[row])
		elif what == HitTable.ROW_DAMAGE:
			if left:
				left = false
				_leave_impact(left_body, left_caster, left_frame, left_looked)
			var body: int = bodies[row]
			_damage(casters[row], body, instance_from_id(body) as Node, table.actor[row], table.colour[row], table.amount[row], points[row], table.hit_kind[row], cards[row], ROW_FRAMES + ticks[row], table.elements[row])
		elif what == HitTable.ROW_DEATH:
			_death_row(table, row)
	if left:
		_leave_impact(left_body, left_caster, left_frame, left_looked)
	table.read_done()
	feel._dead_count = 0


## The first of the `count` rows of the kinds `kinds` that is shown before the frame's other rows (a
## reaction, an arc, a death: `read_rows`), `count` for none. (The bytes past `count` are older
## rows': one found there is none.)
static func _first_shown_early(kinds: PackedByteArray, count: int) -> int:
	var first: int = count
	var at: int = kinds.find(HitTable.ROW_DEATH)
	if at >= 0 and at < first:
		first = at
	at = kinds.find(HitTable.ROW_REACTION)
	if at >= 0 and at < first:
		first = at
	at = kinds.find(HitTable.ROW_ARC)
	if at >= 0 and at < first:
		first = at
	return first


## What a shot's impact on the body `body` by `caster` in `frame` leaves for the damage that follows
## it (`_damage`, `_damage_look_shown`): whose it was, and whether it `looked` (it took one of its
## body's looks this frame for its staff; one that did not sprays nothing either).
func _leave_impact(body: int, caster: int, frame: int, looked: bool) -> void:
	feel._impact_target = body
	feel._impact_caster = caster
	feel._impact_frame = frame
	feel._impact_looked = looked
	if not looked:
		feel._impact_shown = false


## Whether the event being sent is a row's (`HitTable.told`): it is shown when the rows are read,
## so its moment leaves it (`ViewLater.hear_at`: read as the event is sent, the only time the table
## names its row). A hand-sent event (a test's) is shown as it is heard.
func _told() -> bool:
	var projectiles: ProjectileManagerScript = feel.projectiles
	return projectiles != null and projectiles.hit_table.told >= 0 and projectiles.events == feel.events


## The moment of an event the hit table tells as a row too, whose look reads nothing more of the
## simulation (a discharge's arc): a row's is left, a hand-sent one heard as it is.
func _untold_moment(_args: Array) -> Variant:
	return null if _told() else ViewLater.NOTHING


## The node `value` is while it is there (an event's body, which may be freed), else null.
static func _node_of(value: Variant) -> Node:
	return value as Node if is_instance_valid(value) and value is Node else null


## The moment of a `damage_dealt` (a row's is left): its body's instance id (0 for none), actor id
## and own colour, read while it is there.
func _damage_moment(args: Array) -> Variant:
	if _told():
		return null
	var target: Node = _node_of(args[1])
	if target == null:
		return [0, ActorsScript.NONE, Color.WHITE]
	return [target.get_instance_id(), FeelScript._actor_of(target), _hit_color_of(target)]


## A hand-sent hit's damage (`_damage`), on the body of instance id `body` (the actor `hit_id`, own
## colour `own`: `_damage_moment`). (`target` is a Variant: a kept call may come after its body was
## freed.)
func _on_damage_dealt(caster: int, target: Variant, amount: float, position: Vector2, body: int, hit_id: int, own: Color) -> void:
	var frame: int = Engine.get_physics_frames()
	# The kind of the hit came just before (`hit_landed`).
	var kind: StringName = feel._kind if body != 0 and body == feel._kind_target and frame == feel._kind_frame else &""
	var card: StringName = feel._kind_card if kind != &"" else &""
	feel._kind_target = 0
	_damage(caster, body, _node_of(target), hit_id, own, amount, position, kind, card, frame)


## A hit's damage look: its flash and squash, its spray (along its shot's impact, when that came just
## before), its shake and its sound. `caster` dealt `amount` at `position` to the body of instance id
## `body` (0 for none; `node`, while it is still there; actor `hit_id`, own colour `own`), a hit of
## kind `kind` (`&""`: none told) by the carrier card `card`, in `frame` (a physics frame, or a row's
## tick, ROW_FRAMES), in the `elements` (their ids, in order; none for a hand-sent one).
func _damage(caster: int, body: int, node: Node, hit_id: int, own: Color, amount: float, position: Vector2, kind: StringName, card: StringName, frame: int, elements: Array = HitTable.NO_ELEMENTS) -> void:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var preset: FeelPresetScript = feel.preset
	var spectacle: SpectacleScript = feel._spectacle
	if not _damage_look_shown(body, caster, frame):
		# Past its body's looks this frame for its staff: no spray, squash, shake or sound.
		feel._impact_target = 0
		return
	var repeat: bool = _repeat_hit(hit_id, body, caster, kind, frame)
	if not repeat:
		_react(node, position)
	var aim: Vector2 = Vector2.ZERO
	var at: Vector2 = position
	var tint: Color = Color.WHITE
	var size: float = 1.0
	var colours: int = 0
	# The spray's motes are a hit's: the shot's impact's roll when it did this hit, else one of its own.
	var held: bool = false
	if body != 0:
		# An actor of a hat ramp is hit in its own colours: white, its ramp; the rest in their own
		# colour (`EnemyBase.hit_color`).
		var ramp: int = feel._hat_ramp_of_id(hit_id)
		if ramp >= 0:
			colours = ramp
		else:
			tint = own
		# The shot that did this hit told us where it struck and which way it flew.
		if body == feel._impact_target and caster == feel._impact_caster and frame == feel._impact_frame:
			aim = feel._impact_aim
			at = feel._impact_at
			held = true
			spectacle.hold_hit(caster, feel._impact_tag, feel._impact_shown)
			size = clampf(1.0 + float(amount - FeelScript.SPRAY_REF_DAMAGE) * preset.hit_spray_per_damage, FeelScript.SPRAY_MIN_SIZE, FeelScript.SPRAY_MAX_SIZE)
	feel._impact_target = 0
	# The kind's shake and sound (its stop is the game's, `HitStop`).
	# A hit of part of a point (an atom's speck) shakes as much as its share, so a stream of them
	# is not a quake.
	var shake: float = preset.hit_shake * minf(amount, 1.0)
	var sound: StringName = preset.hit_sound
	var own_hit: bool = false
	if kind != &"":
		# Its kind's look, else a shot's, else none (one read of the table each).
		var looks: Dictionary = preset.kind_looks
		var found: Variant = looks.get(kind)
		if found == null:
			found = looks.get(&"shot", FeelScript.NO_LOOK)
		var look: Dictionary = found as Dictionary
		shake *= look.get("shake", 1.0) as float
		sound = look.get("sound", preset.hit_sound) as StringName
		# A carrier's own hit (a shot, a ray, a sweep, a slam's wave) sounds as its card says; a
		# reaction, a status and a heal keep their kind's.
		if card != &"" and FeelScript.CARD_SOUND_KINDS.has(kind):
			var card_sound: StringName = _card_sounds.sound_of(card, CardSoundsScript.Use.HIT, _is_foe(caster))
			if card_sound != &"":
				sound = card_sound
		# An actor that hit itself.
		own_hit = kind != &"heal" and kind != &"status" and caster != ActorsScript.NONE and hit_id == caster
	var voice: int = feel._hit_voice
	if not held:
		spectacle.begin_hit(caster, 0)
	_juice(position, shake, &"" if repeat else sound, aim, tint, size, at, colours)
	spectacle.end_hit()
	# Its elements' voices over it, within the frame's hit sounds.
	if not repeat and not elements.is_empty() and FeelScript.CARD_SOUND_KINDS.has(kind) and feel._hit_sounds < FeelScript.HIT_SOUNDS_PER_FRAME:
		feel._hit_sounds += _element_sounds.hit(elements, position, feel._clock, FeelScript.HIT_SOUNDS_PER_FRAME - feel._hit_sounds)
	if repeat:
		# The sound of the hit it repeats is still this hit's (a kill stops it, `_on_enemy_died`).
		feel._hit_voice = voice
	if own_hit:
		# Their own spell: the cue `self_hit` (a ring in its own colour) on this frame, so it is
		# never taken for an enemy's hit.
		_job_cues.play_cue(&"self_hit", caster, position)


## True when the hit on the body `body` (the actor `id`) by `caster` of kind `kind` repeats the last
## one in `frame` and this Feel step that was flashed, held and heard (same body, attacker and kind:
## `_juiced_*`); else it becomes that hit. Only an actor's hits are told apart.
func _repeat_hit(id: int, body: int, caster: int, kind: StringName, frame: int) -> bool:
	if id < 0 or id >= _juiced_frame.size() or body == 0:
		return false
	if _juiced_frame[id] == frame and _juiced_step[id] == feel._steps and _juiced_body[id] == body and _juiced_by[id] == caster and _juiced_kind[id] == kind:
		return true
	_juiced_frame[id] = frame
	_juiced_step[id] = feel._steps
	_juiced_body[id] = body
	_juiced_by[id] = caster
	_juiced_kind[id] = kind
	return false


## The moment of a `hit_landed` (a row's, and one on no body, is left): its body's instance id.
func _hit_landed_moment(args: Array) -> Variant:
	if _told():
		return null
	var target: Node = _node_of(args[1])
	return [target.get_instance_id()] if target != null else null


## The kind of the hit that `damage_dealt` announces next (a hand-sent one's; a row carries its
## own), on the body of instance id `body`.
func _on_hit_landed(_caster: int, _target: Variant, _amount: float, _position: Vector2, kind: StringName, shot: int, card: StringName, body: int) -> void:
	feel._kind_target = body
	feel._kind = kind
	feel._kind_shot = shot
	feel._kind_card = card
	feel._kind_frame = Engine.get_physics_frames()


## Whether the hit on the body `body` (0 for none) by `caster` in `frame` shows its look: as its
## shot's impact decided (`_impact_looked`), else counted now (`_body_looks`, by the caster's first
## staff). A hit of no body always shows.
func _damage_look_shown(body: int, caster: int, frame: int) -> bool:
	if body == 0:
		return true
	if body == feel._impact_target and caster == feel._impact_caster and frame == feel._impact_frame:
		return feel._impact_looked
	return _body_looks.take(body, SpectacleScript.hit_group(caster, 0))


## The moment of a `projectile_impact` (a row's is left): its body's instance id (0: a wall), and
## the look the projectile manager tells while it is sent (`impact_tag`, `impact_carrier_card`,
## `impact_core`, `impact_look`), then whether there is a manager to tell it.
func _impact_moment(args: Array) -> Variant:
	if _told():
		return null
	var projectiles: ProjectileManagerScript = feel.projectiles
	var target: Node = _node_of(args[1])
	var body: int = target.get_instance_id() if target != null else 0
	if projectiles == null:
		return [body, 0, &"", Color.WHITE, 0, false]
	return [body, projectiles.impact_tag, projectiles.impact_carrier_card, projectiles.impact_core, projectiles.impact_look, true]


## A shot struck (a hand-sent impact; a row's is read with the rows): see `_impact`, with what its
## moment read (`_impact_moment`).
func _on_projectile_impact(caster: int, _target: Variant, position: Vector2, direction: Vector2, body: int, tag: int, card: StringName, core: Color, look: int, sheds: bool) -> void:
	_impact(caster, body, position, direction, tag, card, core, look, sheds, Engine.get_physics_frames())


## A shot of `caster`'s struck at `position` flying `direction`, drawn with the tag `tag`, as the
## carrier card `card` in `core` and `look` (its cards' motes shed only when `sheds`), in `frame`. On
## a character (`body`, its instance id), remember how, for the damage that follows at once; a hit
## past its body's looks this frame for its staff (`_body_looks`) shows nothing, nor does its damage.
## On a wall or pillar (`body` 0), show the impact.
func _impact(caster: int, body: int, position: Vector2, direction: Vector2, tag: int, card: StringName, core: Color, look: int, sheds: bool, frame: int) -> void:
	if body == 0:
		_wall_impact(caster, tag, position, direction, card, core, look)
		return
	var group: int = SpectacleScript.hit_group(caster, tag)
	var looked: bool = _body_looks.take(body, group)
	_leave_impact(body, caster, frame, looked)
	if looked:
		_show_body_impact(caster, group, feel._ramp_of(caster), position, direction, tag, card, core, look, sheds)


## The look of a shot's impact on a body that took one of its body's looks (`_impact`; `group` its
## staff's, `Spectacle.hit_group`, and `ramp` its caster's): its roll for its staff's share of the
## frame's hit motes, kept with where and how it struck for its damage's spray (`_damage`), its
## cards' motes if it sprays and they shed (`sheds`), and its card's impact cue (`FeelCues.play_impact`).
func _show_body_impact(caster: int, group: int, ramp: int, position: Vector2, direction: Vector2, tag: int, card: StringName, core: Color, look: int, sheds: bool) -> void:
	# Feel's services this reads, once (a read through `feel` is a lookup by name).
	var spectacle: SpectacleScript = feel._spectacle
	# One hit: its motes all spray or none do, by its staff's share of the frame's (`hit_shares.gd`).
	var sprays: bool = spectacle.begin_hit_of(group)
	feel._impact_shown = sprays
	feel._impact_at = position
	feel._impact_aim = direction
	feel._impact_tag = tag
	# Its cards' motes back along the way it came, in its own ramp (none of a hit that does not spray).
	if sheds and sprays:
		spectacle.shed_hit(position, -direction, core, ramp, look, feel.preset.hit_mote_share, tag)
	feel._hit_flash = true
	_job_cues.play_impact(card, caster, ramp, position, direction, core, look, tag, not sprays)
	feel._hit_flash = false
	spectacle.end_hit()


## A shot of `caster`'s (tagged `tag`, as `card` in `core` and `look`) ended on a wall or pillar at
## `position`, flying `direction`:
## knocked back off the surface, the shot's own motes and the wall's, and its impact. As on a body,
## only a staff's first shot to end on a spot of the wall (WALL_SPOT pixels a side) shows its look
## in a frame (`_body_looks`, by the spot): a volley into one wall reads as one burst a spot, not
## dozens stacked (performance, 2026-11-17: wall impacts were Feel's costliest, uncapped).
func _wall_impact(caster: int, tag: int, position: Vector2, direction: Vector2, card: StringName, core: Color, look: int) -> void:
	var group: int = SpectacleScript.hit_group(caster, tag)
	if _body_looks.take(_wall_spot(position), group):
		_show_wall_impact(caster, group, feel._ramp_of(caster), tag, position, direction, card, core, look)


## The look of a shot's end on a wall that took its spot's look (`_wall_impact`; `group` its
## staff's and `ramp` its caster's): its roll for its staff's share of the frame's hit motes, the
## shot's own motes and the wall's if it sprays, and its card's impact cue (`FeelCues.play_impact`).
func _show_wall_impact(caster: int, group: int, ramp: int, tag: int, position: Vector2, direction: Vector2, card: StringName, core: Color, look: int) -> void:
	var spectacle: SpectacleScript = feel._spectacle
	var sprays: bool = spectacle.begin_hit_of(group)
	if sprays:
		spectacle.shed_on_wall(ramp, position, -direction, look, core, tag)
	_job_cues.play_impact(card, caster, ramp, position, direction, core, look, tag, not sprays)
	spectacle.end_hit()


## The key of the wall spot `at` is on for `_body_looks`: below zero, so it is never a body's
## instance id (those are positive).
static func _wall_spot(at: Vector2) -> int:
	var x: int = floori(at.x / FeelScript.WALL_SPOT) & 0xFFFF
	var y: int = floori(at.y / FeelScript.WALL_SPOT) & 0xFFFF
	return -1 - (y * 65536 + x)


## A shot whose life ran out goes off: its carrier card's `expire_cue` where it has one (a wall
## crumbling into dust, `wall_crumble`), else a bolt's the cue `expire` (a small pop of its own
## colours where it was and a puff of its cards' motes on along the way it flew, a share of their
## count; S6; at its own size), an `expire_cue` as big as its card's radius, with the shot's own look while the event is sent
## (`_expired_moment`: the way it flew, its colour, its look bits, its spell's tag, its carrier card
## and whether it is a bolt). One that ended on a wall already showed its impact (its moment leaves
## it), and a still one with no `expire_cue` (a rune) goes off its own way (nothing played here).
func _on_projectile_expired(caster: int, position: Vector2, _tag: int, shot: int, heading: Vector2, core: Color, look: int, tag: int, carrier_card: StringName, bolt: bool) -> void:
	# The card's cue is looked up here, in the frame: a moment writes nothing of its view, and the
	# cues' lookup fills a cache.
	var cue: StringName = _expire_cue(carrier_card, bolt)
	if cue == &"":
		return
	# The cue takes the tag read then, never the slot's now (a shot of no tag: none).
	_job_cues.play_cue(cue, caster, position, heading, _expire_size(carrier_card), core, look, ActorsScript.NONE, shot if tag != 0 else -1, -1, tag)


## Whether the actor `caster` is a foe, so its cards sound as a foe's (`CarrierCard.in_hands`).
func _is_foe(caster: int) -> bool:
	var table: ActorsView = feel._actor_view()
	return table != null and caster != ActorsScript.NONE and table.team_of(caster) == ActorsScript.TEAM_ENEMIES


## The cue a shot of `carrier_card` goes off with as its life runs out: its card's `expire_cue`, else
## a bolt's (`bolt`) `expire`; none (&"") for any other.
func _expire_cue(carrier_card: StringName, bolt: bool) -> StringName:
	var cue: StringName = _job_cues._carrier_card_cues_of(carrier_card)[FeelScript.CUE_EXPIRE] as StringName
	return cue if cue != &"" or not bolt else EXPIRE_CUE


## The size its `_expire_cue` plays at: an `expire_cue` as big as its card's radius, a bolt's own pop
## at its own size (0), as ever.
func _expire_size(carrier_card: StringName) -> float:
	var cues: Array = _job_cues._carrier_card_cues_of(carrier_card)
	return float(cues[FeelScript.CUE_RADIUS]) if (cues[FeelScript.CUE_EXPIRE] as StringName) != &"" else 0.0


## The moment of a `projectile_expired`: what the projectile manager tells of the shot while it is
## sent (`impact_heading`, `impact_core`, `impact_look`), its spell's tag (the event's, else its
## slot's then), its carrier card and whether it is a bolt (`_on_projectile_expired` looks its cue
## up). Null (left) for one that ended on a wall.
func _expired_moment(args: Array) -> Variant:
	var projectiles: ProjectileManagerScript = feel.projectiles
	if projectiles == null or projectiles.expired_on_wall:
		return null
	var tag: int = args[2] as int
	return [projectiles.impact_heading, projectiles.impact_core, projectiles.impact_look, tag if tag != 0 else projectiles.get_tag_of(args[3] as int), projectiles.impact_carrier_card, projectiles.impact_body == ProjectileManagerScript.KIND_BOLT]


## A shot was deflected (melee I5; docs/milestones/M2-staffs.md, "The look"): the cue `deflect`,
## a big white-hot cross in its new caster's (`caster`'s) colours, bigger than a hit's, aimed the
## way it leaves (`heading`, the deflected shot's velocity as the event was sent,
## `_deflected_moment`). Its longer tail needs
## nothing here: it flies 1.7x faster, and its tail is a pixel per pixel of travel.
func _on_shot_deflected(caster: int, position: Vector2, _tag: int, _shot: int, heading: Vector2) -> void:
	if not position.is_finite() or caster < ActorsScript.NONE or caster >= ActorsScript.ACTORS:
		return
	_job_cues.play_cue(&"deflect", caster, position, heading)


## The moment of a `shot_deflected`: the way the deflected shot leaves (its velocity then; right for
## no shot).
func _deflected_moment(args: Array) -> Variant:
	var shot: int = args[3] as int
	return [feel.projectiles.get_velocity_of(shot) if feel.projectiles != null and shot >= 0 else Vector2.RIGHT]


## A shot was blocked. A shot's own shield (`shot`, the shielded shot) blocks as a barrier does: its
## shell loses that charge's motes (`barriers.gd`) and the cue `shield_block` plays where the
## blocked shot was, turned back toward the shield. A swing's block is a parry (`shield · swing`; the
## projectile manager's `impact_carrier` says which carrier blocked): the cue `parry`, a big
## four-point star in Spark gold and a local stop on the parrying actor alone. Other carriers'
## blocks show nothing of their own. What it reads of the shielded shot and the blocking carrier is
## its moment's (`_blocked_moment`): where the shielded shot was (`from`), its `seq` and the shield
## charges it has `left`; the `carrier` that blocked with no shot.
func _on_shot_blocked(caster: int, position: Vector2, _tag: int, shot: int, from: Vector2, carrier: StringName, seq: int, left: int) -> void:
	if not position.is_finite():
		return
	if shot >= 0:
		_job_cues.play_cue(FeelScript.SHIELD_BLOCK_CUE, caster, position, (position - from).normalized() if from.is_finite() and from != position else Vector2.ZERO)
		feel._spectacle.shot_blocked(shot, position, seq, left)
		return
	if not Carriers.of(carrier).parries():
		return
	_job_cues.play_cue(CueBase.PARRY_CUE, caster, position)


## The moment of a `shot_blocked`: of the shielded shot (the event's `shot`), where it is, its
## `seq` and the shield charges it has left; of a block by no shot, the carrier that blocked (the
## projectile manager's `impact_carrier` while the event is sent). Null (left) with no manager.
func _blocked_moment(args: Array) -> Variant:
	var projectiles: ProjectileManagerScript = feel.projectiles
	if projectiles == null:
		return null
	var shot: int = args[3] as int
	if shot >= 0:
		return [projectiles.get_position_of(shot), &"", projectiles.get_seq_of(shot), projectiles.get_shield_of(shot)]
	return [Vector2.INF, projectiles.impact_carrier, -1, 0]


## A death: its body breaks into motes of its own art (S3; the white-hot copy that fell apart
## pixel by pixel before), then the cue `enemy_death` (a white-hot ring, its motes and mark, and a
## puff in the body's own colour; the killer and the shot hold for the kill, the dead body is freed
## at once) or, for a boss, `boss_death`, which also stops the whole game. The killing blow's sound
## gives way to the death's. A layered body (its `BodyPart`s, boss plan OB8) breaks each part into
## motes (a share of each, `REMNANT_MOTE_SHARE`) and leaves its parts as a remnant flying apart
## (`remnants.gd`).
## What it reads of the simulation as the event is sent is its moment's (`_death_moment`): the
## death's `row` of the hit table (-1: sent by hand), its `body`'s instance id and `place`, and for
## a hand-sent one the killing shot's `look`, `core` and spell `tag`.
func _on_enemy_died(killer: int, _enemy: Variant, position: Vector2, shot: int, row: int, body: int, place: Vector2, look: int, core: Color, tag: int, bursting: bool = false, burst_sound: StringName = &"") -> void:
	# (Its looks' own kept calls for the hit that killed it came first, in the order sent: a
	# creature breaks from its hurt art, as when every view heard the hit in the tick.)
	# The body is read after the tick's steps, while it is there (the tick frees it after the views'
	# kept calls, `TreeLater.run`). A row's death is shown when the rows are read: its break's motes
	# from what is read of its sprite now (perf plan H3d2), its cue with the rows after the hit that
	# killed it (`_death_row`); any other breaks at once.
	var enemy: Node = instance_from_id(body) as Node if body != 0 else null
	_show_dead(enemy, place)
	var kept: bool = row >= 0
	if kept and enemy == null:
		# Gone before it was read: its row shows its cue with no break (`_death_row`).
		return
	var at: int = _room_for_dead() if kept else -1
	var source: int = _break_dead(enemy, at)
	# A body bursting into pieces crumbles as a plain death, with its phase's burst sound: its boss
	# death and own death sound wait for the last of its pieces (`_on_burst_paid`).
	var boss: bool = _is_boss(enemy) and not bursting
	# A body whose data names its own death sound sounds it in place of the cue's (boss plan OB15).
	var sound: StringName = burst_sound if bursting else ((enemy as Actor).data.death_sound if enemy is Actor and (enemy as Actor).data != null else &"")
	if kept:
		_keep_dead(at, row, body, source, boss, sound)
		return
	# Its motes: the killing shot's cards' kinds, and the cue the tag read then, never the slot's now.
	_death(killer, position, shot if tag != 0 else -1, core, look, source, boss, sound, _hit_color_of(enemy), tag)


## The moment of an `enemy_died`: the number of the death's row of the hit table while it is told
## (`HitTable.number_of`, the same in the tick's table and the view's; -1 for one sent by hand),
## its body's instance id (0 for none) and where it stands, and, for one sent by hand, the killing shot's look bits, colour and spell tag (a row carries its own);
## then whether the body was bursting into pieces (`Actor.bursting`) and its burst's sound, read as it died.
func _death_moment(args: Array) -> Variant:
	var projectiles: ProjectileManagerScript = feel.projectiles
	var enemy: Node = _node_of(args[1])
	var id: int = enemy.get_instance_id() if enemy != null else 0
	var place: Vector2 = Actor.place_of(enemy as Node2D) if enemy is Node2D else Vector2.INF
	var row: int = projectiles.hit_table.told if projectiles != null else -1
	var actor := enemy as Actor
	var bursting: bool = actor != null and actor.seen.bursting()
	var burst_sound: StringName = actor.seen.burst_sound() if bursting else &""
	if row >= 0 and projectiles.hit_table.kind[row] == HitTable.ROW_DEATH and projectiles.events == feel.events:
		# Its number among every row written: the row's in the view's table too (`HitTable.first`).
		return [projectiles.hit_table.number_of(row), id, place, 0, Color.WHITE, 0, bursting, burst_sound]
	var shot: int = args[3] as int
	if projectiles == null or shot < 0:
		return [-1, id, place, 0, Color.WHITE, 0, bursting, burst_sound]
	return [-1, id, place, projectiles.get_look_of(shot), projectiles.get_core_of(shot), projectiles.get_tag_of(shot), bursting, burst_sound]


## The dead body's node where it died (`place`, where it stood as its death was sent), so its
## sprites and parts are read there: a node is where the steps began until their places are shown
## (perf plan C6f), and its row may have moved on since it died (a dying body still takes its step).
## An actor's through its table (`Actor.show_place`); a body whose id closed in the steps (it left
## play), and one that is no actor, by its node.
func _show_dead(enemy: Node, place: Vector2) -> void:
	var actor := enemy as Actor
	if actor != null and actor.id != ActorsScript.NONE:
		Actor.show_place(enemy, place)
	elif enemy is Node2D and enemy.is_inside_tree() and place.is_finite() and (enemy as Node2D).global_position != place:
		(enemy as Node2D).global_position = place


## The body `enemy` breaks into motes of its own art (S3), from where it stood at its rest scale, or
## leaves its parts as a remnant (a layered body). Returns the source of its art's colours for its
## death's motes (`Spectacle.body_source`; -1 for none). With a kept death's place `keep` (not -1),
## a body of one sprite is read now and its motes given off when the rows are read (`_keep_break`).
func _break_dead(enemy: Node, keep: int = -1) -> int:
	# Feel's numbers this reads, once (a read through `feel` is a lookup by name).
	var preset: FeelPresetScript = feel.preset
	var body: Sprite2D = _body_sprite(enemy)
	var art: Sprite2D = _body_art(body)
	if enemy is Actor and (enemy as Actor).seen.is_gone():
		# Faded out (`FadeAway`: an add whose boss died): there is nothing to see to break.
		return feel._spectacle.body_source(art)
	var source: int = feel._spectacle.body_source(art)
	if _is_buried(enemy) and feel._burials.bury(enemy as Actor, _rest_transform(body, enemy), feel._leap_look.height_of(enemy as Actor)):
		return source
	if body != null and art != body:
		_leave_remnant(body, enemy)
	elif body != null and keep >= 0:
		_leave_pieces(body, enemy)
		var to_world: Transform2D = _rest_transform(body, enemy)
		if feel._spectacle.note_break(body, to_world, preset.death_mote_share):
			_keep_break(keep, body, to_world)
	elif body != null:
		_leave_pieces(body, enemy)
		feel._spectacle.break_body(body, _rest_transform(body, enemy), preset.death_mote_kind, preset.death_mote_share, preset.death_mote_most, preset.death_mote_speed, preset.death_mote_up)
	return feel._spectacle.body_source(art)


## Whether the dead body `enemy` goes into the ground whole (`EnemyBase.burial`): not one that bursts
## into pieces, nor one killed as it was coming apart (a vanish), whose pieces go on doing so.
func _is_buried(enemy: Node) -> bool:
	var actor := enemy as Actor
	return actor != null and actor.data != null and actor.data.burial != null and feel._burials != null and not actor.seen.bursting() and (feel._fade_look == null or feel._fade_look.coming_apart(actor) == null)


## The kept death `at`'s break: what `break_body` reads of its sprite `body` (at its rest `to_world`),
## for its motes when the rows are read (`_breaks_kept`).
func _keep_break(at: int, body: Sprite2D, to_world: Transform2D) -> void:
	feel._dead_breaks[at] = 1
	feel._dead_texture[at] = body.texture
	feel._dead_frame[at] = ArtPixels.frame_of(body)
	feel._dead_offset[at] = body.offset
	feel._dead_flags[at] = (FeelScript.DEAD_CENTRED if body.centered else 0) | (FeelScript.DEAD_FLIPPED if body.flip_h else 0)
	feel._dead_to_world[at] = to_world


## The kept deaths' breaks from the kept death `from` on, given off in the order they died, up to
## the death of the row numbered `upto` (`HitTable.number_of`; perf plan H3d2): when the rows are read, as they were given off in the
## tick, before the frame's rows' looks. Returns the first kept death not given off.
func _breaks_kept(from: int = 0, upto: int = ALL_ROWS) -> int:
	var preset: FeelPresetScript = feel.preset
	for at in range(from, feel._dead_count):
		if feel._dead_row[at] > upto:
			return at
		if feel._dead_breaks[at] == 0:
			continue
		feel._dead_breaks[at] = 0
		var flags: int = feel._dead_flags[at]
		feel._spectacle.break_art(feel._dead_texture[at], feel._dead_frame[at], feel._dead_offset[at], flags & FeelScript.DEAD_CENTRED != 0, flags & FeelScript.DEAD_FLIPPED != 0, feel._dead_source[at], feel._dead_to_world[at], preset.death_mote_kind, preset.death_mote_share, preset.death_mote_most, preset.death_mote_speed, preset.death_mote_up)
		feel._dead_texture[at] = null
	return feel._dead_count


## The place of the next kept death (`_keep_dead`), the lists grown for it; no break waits there yet.
func _room_for_dead() -> int:
	var at: int = feel._dead_count
	if at == feel._dead_row.size():
		var size: int = maxi(at * 2, 8)
		feel._dead_row.resize(size)
		feel._dead_body.resize(size)
		feel._dead_source.resize(size)
		feel._dead_boss.resize(size)
		feel._dead_sound.resize(size)
		feel._dead_breaks.resize(size)
		feel._dead_texture.resize(size)
		feel._dead_frame.resize(size)
		feel._dead_offset.resize(size)
		feel._dead_flags.resize(size)
		feel._dead_to_world.resize(size)
	feel._dead_breaks[at] = 0
	return at


## What the death row numbered `row` (`HitTable.number_of`; of the body of instance id `body`) takes from its body while it was
## there (`_break_dead`), until the rows are read, at the place `at` (`_room_for_dead`): its art's
## colour source, whether it was a boss, and its own death sound.
func _keep_dead(at: int, row: int, body: int, source: int, boss: bool, sound: StringName) -> void:
	feel._dead_row[at] = row
	feel._dead_body[at] = body
	feel._dead_source[at] = source
	feel._dead_boss[at] = 1 if boss else 0
	feel._dead_sound[at] = sound
	feel._dead_count = at + 1


## The death row `row` of `table` (the view's): its look (`_death`), with what its body gave while
## it was there (`_keep_dead`, found by the row's number; none if its body was never heard of). The
## killing shot's spell tag is the row's, read as the death was sent: no slot is read here.
func _death_row(table: HitTable, row: int) -> void:
	var source: int = -1
	var boss: bool = false
	var sound: StringName = &""
	var number: int = table.first + row
	var tag: int = table.tag[row]
	for at in feel._dead_count:
		if feel._dead_row[at] == number and feel._dead_body[at] == table.target_id[row]:
			source = feel._dead_source[at]
			boss = feel._dead_boss[at] != 0
			sound = feel._dead_sound[at]
			break
	_death(table.caster[row], table.at[row], table.shot[row] if tag != 0 else -1, table.core[row], table.look[row], source, boss, sound, table.colour[row], tag)


## A death's look at `position` (its body already broken, `_break_dead`, or its break given off
## first when the rows are read, `_breaks_kept`): the cue `enemy_death` (a
## white-hot ring, its motes and mark, and a puff in the body's own colour `own`; the killer and the
## shot `shot` hold for the kill) or, for a `boss`, `boss_death`. Its motes are the killing shot's
## cards' kinds (`core`, `look`) and the surface kinds in the colours of the body's art (`source`).
## The killing blow's sound gives way to the death's (`sound`: the body's own, `&""` for the cue's).
## `tag` is the killing shot's spell tag when it was read as the death was sent (0: its slot's now).
func _death(killer: int, position: Vector2, shot: int, core: Color, look: int, source: int, boss: bool, sound: StringName, own: Color, tag: int = 0) -> void:
	# The hit that killed it (its flash still showing here) is silenced for the death's sound.
	if feel._hit_voice >= 0 and feel._hit_slot >= 0 and feel._hit_position == position and _flash_seconds[feel._hit_slot] > 0.0:
		if feel.audio != null:
			feel.audio.stop(feel._hit_voice)
	feel._sound_instead = sound
	_job_cues.play_cue(CueBase.BOSS_DEATH_CUE if boss else CueBase.ENEMY_DEATH_CUE, killer, position, Vector2.ZERO, 0.0, core, look, ActorsScript.NONE, shot, source, tag, true, own)


## A dead layered body: each part breaks into a share of its motes, and the parts fly apart as a
## remnant from the body's middle to the floor at its feet.
## Both from the body at its rest scale: a body killed mid-squash (the killing hit's) breaks and
## flies as it stood, as a body of one sprite does (`_rest_transform`). The motes of all its parts
## together are at most the preset's most.
func _leave_remnant(body: Sprite2D, enemy: Node) -> void:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var preset: FeelPresetScript = feel.preset
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body, parts)
	var unsquash: Transform2D = _rest_transform(body, enemy) * body.global_transform.affine_inverse()
	var most: int = maxi(preset.death_mote_most / maxi(parts.size(), 1), 1)
	for part in parts:
		if part.texture != null and part.is_visible_in_tree():
			feel._spectacle.break_body(part, unsquash * part.global_transform, preset.death_mote_kind, preset.death_mote_share * FeelScript.REMNANT_MOTE_SHARE, most, preset.death_mote_speed, preset.death_mote_up)
	var feet: Vector2 = _feet_of(enemy)
	var middle: Vector2 = feet + ((enemy as Actor).body_offset if enemy is Actor else Vector2.ZERO)
	feel._remnants.leave(body, middle, feet.y, unsquash, feel._fade_look.coming_apart(enemy) if feel._fade_look != null else null, enemy is Actor and (enemy as Actor).seen.bursting())
	var actor := enemy as Actor
	if actor != null and actor.data != null and actor.data.death_cue != &"" and not actor.seen.bursting():
		_job_cues.play_cue(actor.data.death_cue, ActorsScript.NONE, feet)


## The feet of the dead body `enemy`, where it stands.
static func _feet_of(enemy: Node) -> Vector2:
	return (enemy as Node2D).global_position


## A dead body of one sprite that breaks (its look says into how many pieces: `CreatureLook.BREAKS`):
## they fly apart besides its motes.
func _leave_pieces(body: Sprite2D, enemy: Node) -> void:
	var pieces: int = body.get_meta(CreatureLook.BREAKS, 0)
	if pieces <= 0 or feel._remnants == null or not (enemy is Actor):
		return
	var feet: Vector2 = _feet_of(enemy)
	var unsquash: Transform2D = _rest_transform(body, enemy) * body.global_transform.affine_inverse()
	feel._remnants.leave_pieces(body, pieces, feet + (enemy as Actor).body_offset, feet.y, unsquash, feel._fade_look.coming_apart(enemy) if feel._fade_look != null else null)


## The sprite a body's art is: its `Sprite`, or, for a layered body (it has `BodyPart`s, whatever
## its `Sprite` shows; boss plan OB8), its first part with art (null for none); a staff's, the one its face
## is on, if one is (a Fallen Staff's head, not the roots behind it).
func _body_art(body: Sprite2D) -> Sprite2D:
	if body == null:
		return null
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body, parts)
	if parts.is_empty():
		return body
	for part in parts:
		if part is StaffPart and part.carries_face and part.texture != null:
			return part
	for part in parts:
		# (Not one that is only there as it winds up.)
		if part.texture != null and part.stands() and not (part is StaffPart and (part as StaffPart).grows):
			return part
	return null


## A hit's shake, looks and sound (its stop is the game's, `HitStop`).
## A hit with an `aim` (the way the shot flew) sprays along it, `size` times as big, from `at`,
## in the ramp of `tint` (white: `player`'s colours); without one it is a puff at `position`.
func _juice(position: Vector2, shake: float, sound: StringName, aim: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE, size: float = 1.0, at: Vector2 = Vector2.INF, player: int = 0) -> void:
	if feel.shake_enabled and _job_view._in_picture(position):
		_job_view._refresh_camera()
		_job_view._shake(shake)
	if position != Vector2.INF:
		# The cue `hit` (a spray and its sparks along the way the shot flew) or, with no way,
		# `hit_puff`, `size` steps of HIT_STEP pixels big, in the hit body's colours.
		var from: Vector2 = position if at == Vector2.INF else at
		var zoom: int = clampi(roundi(size), 1, 3)
		feel._cue_flash = -1
		feel._hit_flash = true
		_job_cues.play_cue(&"hit" if aim != Vector2.ZERO else &"hit_puff", ActorsScript.NONE, from, aim, zoom * FeelScript.HIT_STEP, tint, 0, ActorsScript.NONE, -1, -1, 0, true, FeelScript.NO_BODY, player)
		feel._hit_flash = false
		feel._hit_slot = feel._cue_flash
		feel._hit_position = position
	if sound != &"" and feel._hit_sounds >= FeelScript.HIT_SOUNDS_PER_FRAME:
		feel._hit_voice = -1
		return
	feel._hit_voice = feel._play(sound, position, _hit_repeats.volume(sound, feel._clock) if sound != &"" else 0.0)
	if feel._hit_voice >= 0:
		feel._hit_sounds += 1


## The last piece of a burst fell (`burst_paid`): the death its body's crumble held back, where the
## last piece fell: a boss's `boss_death` (which stops the whole game) or the plain one, with its own
## death sound.
func _on_burst_paid(_caller: int, data: EnemyBase, killer: int, position: Vector2) -> void:
	if data == null:
		return
	_death(killer, position, -1, Color.WHITE, 0, -1, data.boss, data.death_sound, data.hit_color)


## The own colour of a body that is no wizard: its enemy data's `hit_color`, or the default for a
## body with none (a stand-in).
static func _hit_color_of(body: Node) -> Color:
	if body is Actor and (body as Actor).data != null:
		return (body as Actor).data.hit_color
	return EnemyBase.DEFAULT_HIT_COLOR


## True for the death of a boss: an enemy whose data says `boss`.
static func _is_boss(enemy: Node) -> bool:
	return enemy is Actor and (enemy as Actor).data != null and (enemy as Actor).data.boss
