class_name FeelCues
extends Object
## Feel's cues (gameplay/feel/feel.gd, "A cue"): `play_cue` and its part players' table
## (`add_cue_part`), the cues and plans read once, a cue's `every`, and the events that only play a
## cue (a cue shown, a carrier's end, a staff swap, a possession, a boss's entrance, a heal).
## Methods working on Feel (`feel`), whose members hold all of it.

const FeelScript := preload("res://gameplay/feel/feel.gd")
const CueSizeScript := preload("res://gameplay/feel/cue_size.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const CuePlanScript := preload("res://gameplay/feel/cue_plan.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EndCueQueueScript := preload("res://gameplay/feel/end_cue_queue.gd")

## Not Feel's own: Feel, the other jobs this one calls and Feel's containers it works on, each
## Feel's own (shared, never a copy), linked by `link`.
const LINKED: Array[StringName] = [&"feel", &"_job_flashes", &"_job_view", &"_cue_parts", &"_cue_plans", &"_cue_contexts", &"_unknown_part_warned", &"_carrier_card_cues", &"_impact_looks", &"_cue_cache", &"_cue_every_at", &"_cue_next_at", &"_end_cues"]

var feel: FeelScript = null
var _job_flashes: FeelFlashes = null
var _job_view: FeelView = null
var _cue_parts: Dictionary
var _cue_plans: Dictionary
var _cue_contexts: Array[CueContextScript]
var _unknown_part_warned: Dictionary
var _carrier_card_cues: Dictionary
var _impact_looks: Dictionary
var _cue_cache: Dictionary
var _cue_every_at: Dictionary
var _cue_next_at: PackedFloat32Array
var _end_cues: RefCounted

## The most carriers' end cues played in a frame, and the frames one past them waits before it is
## dropped (the owner, 2026-12-20, of a storm of thunderbolts: "Can we spread them out over multiple
## frames instead? ... Otherwise 16 pr frame is fine."): a storm of strikes ends dozens of carriers
## a frame, each cue a few flashes, a spray of motes, a mark, a light and a sound. Past this many a
## frame, the rest wait (`EndCueQueue`, Feel's `_end_cues`) and play in the next frames, oldest
## first, where they were sent; one that would trail its bolt by more than END_CUE_WAIT frames is
## dropped (its bolt still draws its own flash and ring). A Nova's eight strikes play at once. Only
## carriers with no shot end this way (a landing, a slam, a strike): a shot's impact is its impact
## cue, not counted here. Drawing only: what its carrier ended is the game's, and goes on.
const END_CUE_WAIT: int = 4
const END_CUES_A_FRAME: int = 16


## Takes Feel and its containers and jobs, by the names in LINKED (`Feel._link_jobs`).
func link(owner: FeelScript) -> void:
	feel = owner
	for name: StringName in LINKED:
		if name != &"feel":
			set(name, owner.get(name))


## A heal: the cue `heal` (a soft ring in green on the wizard, with no stop and no shake). Its
## ring is in its own colour, whoever healed.
## (`_target` is a Variant: a kept call may come after its body was freed.)
func _on_heal_dealt(_player: int, _target: Variant, _amount: float, position: Vector2) -> void:
	play_cue(&"heal", ActorsScript.NONE, position)


## An enemy starts to come out of its mark (`SpawnLook`): its style's cue `cue` at its feet, as no
## actor's; unweighted (its dust only, no sound) when another spawn sounded just before.
func _play_spawn_cue(cue: StringName, at: Vector2, weighted: bool) -> void:
	play_cue(cue, ActorsScript.NONE, at, Vector2.ZERO, 0.0, Color.WHITE, 0, ActorsScript.NONE, -1, -1, 0, weighted)


## A stage of the entrance of the body `actor` begins (`entrance_look.gd`): its cue `cue` at `at`.
func _play_stage_cue(cue: StringName, actor: int, at: Vector2) -> void:
	play_cue(cue, actor, at)


## The spawn style of id `id` (content/spawn_styles), null for none: `SpawnLook`'s lookup.
func _spawn_style(id: StringName) -> SpawnStyle:
	return feel.registry.get_resource(SpawnStyle.FOLDER, id) as SpawnStyle if feel.registry != null else null


## Play the cue `id` (a `CueBase`, `content/cues/<id>.tres`; `cue_shown` calls this) at `at`, set
## off by `caster` (NONE for none: the enemy ramp; its body is where `away` punches from) along
## `dir`, `size` pixels big (what a part's `reach` is times; the seconds a `lasts_size` part
## lasts), in its ramp with `tint` (as `show_flash`'s `core`) and the cards of the packed `look`,
## on `target` (an actor, for `hold_target`), sent by `shot`, for what broke in the colours of the
## ramp-table source `surface` (a dying body's art; -1: the room's walls), of the spell of `tag` (its
## cards' motes and marks; 0: none. Whoever plays a shot's cue hands its tag, read as its event was
## sent: a hit's row, a moment), in `ramp` (a hat ramp, or the enemy ramp:
## for a moment of a seat or of a hit body rather than of the caster's spell, a seat's cast; CASTER_RAMP:
## the caster's, `Actors.ramp_of`). Plays its parts, each by
## the player of its type (`add_cue_part`), then its weight: holds, the game-wide stop, shake and
## punch (both off with the screen shake setting) and its sound; with `weight` false, its parts
## only (a reaction repeated within `CueBase.REACTION_REPEAT`). `body_color` is the own colour of the body
## the cue is of (a dying enemy's `EnemyBase.hit_color`), for its `body` flashes (alpha 0: none).
## With `follow` (a body), its flashes move with that body while they last, where they were played
## from it, and end when it is gone (S6, item 9: a staff's swap, a possession's ring).
## Its `power` is applied here and in the parts' players, by one rule (`CueBase`): times its sizes
## and counts, its holds, shake and punch. A cue with an `every` played again for the same actor
## sooner than that plays nothing (`_cue_due`). An unknown cue plays nothing. A cue is read once for
## playing (`_plan_of`, `CuePlan`). With `follow` (a body), its flashes move with that body while
## they last, where they were played from it, and end when it is gone (S6, item 9: a staff's swap,
## a possession's ring).
func play_cue(id: StringName, caster: int, at: Vector2, dir: Vector2 = Vector2.ZERO, size: float = 0.0, tint: Color = Color.WHITE, look: int = 0, target: int = ActorsScript.NONE, shot: int = -1, surface: int = -1, tag: int = 0, weight: bool = true, body_color: Color = Color(0.0, 0.0, 0.0, 0.0), ramp: int = FeelScript.CASTER_RAMP, follow: Node2D = null) -> void:
	var instead: StringName = feel._sound_instead
	feel._sound_instead = &""
	if not at.is_finite() or caster < ActorsScript.NONE or caster >= ActorsScript.ACTORS:
		return
	var plan: CuePlanScript = _cue_plans.get(id) as CuePlanScript
	if plan == null:
		plan = _plan_of(id)
		if plan == null:
			return
	if plan.every > 0.0 and not _cue_due(plan.cue, caster):
		return
	if feel._hit_flash and not (weight and plan.weighted) and _hides_hit(plan):
		# A hit's look that would show nothing is not played (hundreds of hits a frame in a crowd).
		feel._cue_flash = -1
		return
	var aim: Vector2 = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	if feel._cue_depth == _cue_contexts.size():
		_cue_contexts.append(CueContextScript.new())
	var context: CueContextScript = _cue_contexts[feel._cue_depth]
	context.caster = caster
	context.ramp = feel._ramp_of(caster) if ramp == FeelScript.CASTER_RAMP else ramp
	context.at = at
	context.aim = aim
	context.size = size
	context.tint = tint
	context.look = look
	context.target = target
	context.shot = shot
	context.surface = surface
	context.body = body_color
	context.height = feel._cue_height
	context.follow = follow if follow != null and is_instance_valid(follow) else null
	# Of an event's moment for this caster: its anchor is the moment's, as the event was sent.
	context.sent = caster != ActorsScript.NONE and caster == feel._moment_caster
	context.anchor = feel._moment_anchor if context.sent else Vector2.INF
	# The tag is handed, never read of the shot here: its slot may be another shot's by now, and a
	# detached view does not hold a shot born since its last hand-over (perf plan T4-11f).
	context.tag = tag
	context.color = plan.color
	context.power = plan.power
	var grow: float = CueSizeScript.factor(plan.cue.size_ref, size)
	context.grow = grow
	feel._cue_depth += 1
	# A cue with a `light` part lights by it alone: the flashes it shows light nothing (S6, item 4).
	var unlit_before: bool = feel._cue_unlit
	feel._cue_unlit = plan.lights
	var prepared: Array = plan.prepared
	var n: int = 0
	# A hit's flashes past the frame's share are skipped here, not called only to stop at once.
	var no_flashes: bool = feel._hit_flash and _job_flashes._hit_flashes_full()
	for player: Callable in plan.players:
		if no_flashes and prepared[n] is CuePlanScript.Flash:
			feel._cue_flash = -1
		else:
			player.call(prepared[n], context)
		n += 1
	if not plan.unknown.is_empty():
		for type: StringName in plan.unknown:
			_unknown_cue_part(id, type)
	feel._cue_unlit = unlit_before
	feel._cue_depth -= 1
	if not weight or not plan.weighted:
		if weight and instead != &"":
			feel._play(instead, at)
		return
	var cue: CueBase = plan.cue
	var power: float = plan.power
	# A cue played bigger than it is made shakes, kicks and sounds bigger (`CueBase.size_ref`: `grow`).
	# Its holds and game-wide stop are the game's (`HitStop`, online-ready N4), not drawn here.
	var table: ActorsView = feel._actor_view() if cue.kick_way == &"away" else null
	if feel.shake_enabled and (cue.shake > 0.0 or cue.kick > 0.0) and _job_view._in_picture(at):
		_job_view._refresh_camera()
		_job_view._shake(cue.shake * power * CueSizeScript.shake(grow))
		var way: Vector2 = Vector2.DOWN
		var kick_way: StringName = cue.kick_way
		# Back or along its way only when it has one (a cast with no aim kicks nowhere).
		if kick_way == &"back":
			way = -aim if dir != Vector2.ZERO else Vector2.ZERO
		elif kick_way == &"aim":
			way = aim if dir != Vector2.ZERO else Vector2.ZERO
		elif kick_way == &"away":
			var body: Node2D = table.node_of(caster) as Node2D if table != null and table.is_open(caster) else null
			var from: Vector2 = feel._place_now(body) if body != null else Vector2.INF
			if body != null and from.distance_to(at) > 1.0:
				way = from.direction_to(at)
		feel._kick = (feel._kick + way * cue.kick * power * CueSizeScript.shake(grow)).limit_length(FeelScript.MAX_KICK_PIXELS)
	var sound: StringName = instead if instead != &"" else cue.sound
	var pitch: float = CueSizeScript.pitch(grow)
	if feel._play(sound, at, CueSizeScript.volume(grow), pitch) >= 0 and cue.duck < 0.0:
		# The music gives way for as long as the sound plays (Audio's duck: the deepest wins), a
		# deeper one longer.
		feel.audio.duck(cue.duck, feel.audio.length_of(sound) / pitch)


## The payoff of a shot, on a body or a wall: the `impact_cue` of the card the shot is (`card`, the
## projectile manager's `impact_carrier_card` while the impact was sent; `impact`, a flare, for
## none), in the shot's colour and cards (`core`, `bits` and `tag`) and its caster's `ramp`: an
## enemy's lands the same way, in the enemy ramp (staffs F7: one look for every spell). As big as
## the card's radius: a rune goes off in `rune_burst`, a wall's adds a ring (`impact_ring`).
## `unsprayed`: the hit framed now is one whose motes do not spray (`Spectacle.hit_unsprayed`).
##
## It is `play_cue` of that cue. Of an unsprayed hit a cue of flashes and spray parts alone
## (`CuePlan.HitLook.flashes`) shows its flashes and nothing more, so those are played here as
## `play_cue` plays them, without the rest of its work (perf plan T4-11, 2026-12-02: a storm's
## impacts are most of what Feel's read of the hit rows costs): none past the frame's share of hit
## flashes, each by the flashes' own player, with the cue's context as `play_cue` fills it (the
## card's half kept, the hit's set here). Such a cue has no weight, no `every` and no light, so
## nothing follows its parts. Every other cue, and every hit that sprays, is `play_cue`'s. (A
## death's own sound, `Feel._sound_instead`, is never waiting here: `FeelHits._death` sets it and
## plays its cue at once.)
func play_impact(card: StringName, caster: int, ramp: int, at: Vector2, dir: Vector2, core: Color, bits: int, tag: int, unsprayed: bool) -> void:
	if FeelScript.ProjectileManagerScript.is_clod(bits) and not (feel._hit_flash and _job_flashes._hit_flashes_full()) and _carrier_card_cues_of(card)[FeelScript.CUE_END] == &"":
		# (One whose card has an end cue breaks there, once.)
		_break_clod(caster, at, dir, bits, tag)
	var kept: Variant = _impact_looks.get(card)
	var of: CuePlanScript.HitLook = kept if kept != null else _impact_look_of(card)
	if of.plan != _cue_plans.get(of.cue):
		# The cue was read again (a part player changed, `forget_cues`), or never yet.
		of = _impact_look_of(card)
	if not unsprayed or of.flashes.is_empty() or feel._cue_unlit or ramp == FeelScript.CASTER_RAMP or not at.is_finite() or caster < ActorsScript.NONE or caster >= ActorsScript.ACTORS:
		play_cue(of.cue, caster, at, dir, of.radius, core, bits, ActorsScript.NONE, -1, -1, tag, true, FeelScript.NO_BODY, ramp)
		return
	if feel._hit_flash and _job_flashes._hit_flashes_full():
		# Past the frame's share: it shows nothing (`_hides_hit`).
		feel._cue_flash = -1
		return
	var context: CueContextScript = of.context
	context.caster = caster
	context.ramp = ramp
	context.at = at
	context.aim = dir.normalized() if dir != Vector2.ZERO else Vector2.RIGHT
	context.tint = core
	context.look = bits
	context.tag = tag
	for flash: CuePlanScript.Flash in of.flashes:
		_job_flashes._play_flash(flash, context)


## The impact cue of the carrier card `card` read for `play_impact` (`CuePlan.HitLook`), kept by
## card once there is a registry to read the card from.
func _impact_look_of(card: StringName) -> CuePlanScript.HitLook:
	var cues: Array = _carrier_card_cues_of(card)
	var of := CuePlanScript.HitLook.new()
	of.cue = cues[FeelScript.CUE_IMPACT] as StringName
	of.radius = cues[FeelScript.CUE_RADIUS] as float
	var plan: CuePlanScript = _cue_plans.get(of.cue) as CuePlanScript
	if plan == null:
		plan = _plan_of(of.cue)
	of.plan = plan
	if plan != null and _flashes_alone(plan):
		for part: Variant in plan.prepared:
			if part is CuePlanScript.Flash:
				of.flashes.append(part as CuePlanScript.Flash)
		# What `play_cue` fills that is the same for every hit of the card (the rest of a context
		# is as it is made: no target, shot, surface, body colour or body followed, no anchor).
		var context := CueContextScript.new()
		context.size = of.radius
		context.color = plan.color
		context.power = plan.power
		context.grow = CueSizeScript.factor(plan.cue.size_ref, of.radius)
		of.context = context
	if feel.registry != null:
		_impact_looks[card] = of
	return of


## Whether `plan` shows only its flashes for a hit whose motes do not spray, and does nothing after
## them: it has no weight, no `every` and no `light` part, each of its parts is a flash played by
## the flashes' own player or a part that needs a spray (`add_cue_part`'s `needs_spray`), and none
## is unknown.
func _flashes_alone(plan: CuePlanScript) -> bool:
	if plan.weighted or plan.every > 0.0 or plan.lights or plan.shows_always or not plan.unknown.is_empty():
		return false
	var flash_player: Callable = _job_flashes._play_flash
	for n in plan.prepared.size():
		if plan.prepared[n] is CuePlanScript.Flash and plan.players[n] != flash_player:
			return false
	return plan.has_flashes


## Whether `plan`, played as the look of the hit being shown, would show nothing: each of its parts
## is a flash past the frame's share of hit flashes or a part that needs a spray of a hit whose motes
## do not spray (`CuePlan.shows_always` and the two gates).
func _hides_hit(plan: CuePlanScript) -> bool:
	if plan.shows_always:
		return false
	if plan.has_flashes and not _job_flashes._hit_flashes_full():
		return false
	return not plan.has_spray_parts or (feel._spectacle != null and feel._spectacle.hit_unsprayed())


## Whether the cue `cue` (which has an `every`) may play for `caster` now, and if so, not again for
## its `every` seconds. Allocates only the first time a cue with an `every` plays.
func _cue_due(cue: CueBase, caster: int) -> bool:
	var first: Variant = _cue_every_at.get(cue.id)
	if first == null:
		first = _cue_next_at.size()
		_cue_every_at[cue.id] = first
		_cue_next_at.resize(int(first) + ActorsScript.ACTORS + 1)
		for i in ActorsScript.ACTORS + 1:
			_cue_next_at[int(first) + i] = -INF
	var at: int = int(first) + caster + 1
	if feel._clock < _cue_next_at[at]:
		return false
	_cue_next_at[at] = feel._clock + cue.every
	return true


## Play a cue's parts of the type `type` (`CueBase.PART_TYPES`) with `player`, a Callable taking
## the part (a Dictionary) and the cue's `CueContext`; a player already there is replaced. With
## `prepare` (a Callable taking the part), each part is prepared once when its cue is first played
## and `player` takes what it made instead, so a part played often reads no key while it plays
## (a flash's keys as typed fields: `CuePlan.Flash`). With `needs_spray` (a Callable taking what
## `player` takes), the parts it says true for show nothing for a hit whose motes do not spray
## (`Spectacle.hit_unsprayed`: the spectacle's `often` motes), so a hit's cue of only such parts and
## flashes is not played at all for a hit that would show none of them (`_hides_hit`). Leave it out
## for a type whose parts play whatever the hit. Feel's own flashes are `flash`, the spectacle's
## `motes` and `mark` (`Spectacle.cue_parts`).
func add_cue_part(type: StringName, player: Callable, prepare: Callable = Callable(), needs_spray: Callable = Callable()) -> void:
	_cue_parts[type] = [player, prepare, needs_spray]
	_cue_plans.clear()


## Whether a cue part of the type `type` has a player.
func has_cue_part(type: StringName) -> bool:
	return _cue_parts.has(type)


## A part of the cue `id` of a type nothing plays: skipped and counted, and warned of once per type
## (`CueBase.problems` names it in content; this is for a part a player was taken away from).
func _unknown_cue_part(id: StringName, type: StringName) -> void:
	feel.unknown_cue_parts += 1
	if not _unknown_part_warned.has(type):
		_unknown_part_warned[type] = true
		push_warning("Feel: cue '%s' has a part of the type '%s', which nothing plays" % [id, type])


## The cue `id` read for playing (`CuePlan`: its parts' players and prepared parts), made the first
## time it is played (`play_cue` keeps it by id) and again after a part player changed
## (`add_cue_part`) or `forget_cues`; null for no cue.
func _plan_of(id: StringName) -> CuePlanScript:
	var cue: CueBase = cue_of(id)
	if cue == null:
		return null
	var plan: CuePlanScript = _cue_plans.get(id) as CuePlanScript
	if plan == null or plan.cue != cue:
		plan = CuePlanScript.make(cue, _cue_parts) as CuePlanScript
		_cue_plans[id] = plan
	return plan


## Forget the cues read so far (`cue_of`, and their plans), so the next play reads them again (a
## cue file changed, or a test's own cue).
func forget_cues() -> void:
	_cue_cache.clear()
	_cue_plans.clear()


## The cue `id` (`content/cues/<id>.tres`), or null when there is none or no registry yet. Read
## once per id, then kept: a cue allocates nothing.
func cue_of(id: StringName) -> CueBase:
	var cached: Variant = _cue_cache.get(id)
	if cached != null:
		return cached as CueBase
	if feel.registry == null or id == &"":
		return null
	var cue: CueBase = feel.registry.get_resource(&"cues", id) as CueBase
	if cue != null:
		_cue_cache[id] = cue
	return cue


## A cue shown (`cue_shown`): played as its event was sent, with its spell's tag and its caster's
## body then (`_cue_moment`).
func _on_cue_shown(caster: int, cue: StringName, at: Vector2, direction: Vector2, size: float, tint: Color, look: int, tag: int, body: int, place: Vector2, anchor: Vector2) -> void:
	begin_moment(caster, body, place, anchor)
	feel._cue_height = PropTops.height_at(instance_from_id(body), at) if body != 0 else -1.0
	play_cue(cue, caster, at, direction, size, tint, look, ActorsScript.NONE, -1, -1, tag)
	feel._cue_height = -1.0
	end_moment()


## The spell runtime's tag of the spell whose cue, carrier card or carrier's end is being sent (its cards'
## motes and marks; `SpellRuntime.cue_tag`), 0 for none. True only as the event is sent: read in
## a moment (`_cue_moment`).
func _cue_tag() -> int:
	var tag: Variant = feel.spells.get(&"cue_tag") if feel.spells != null else null
	return tag if tag is int else 0


## The moment of a `cue_shown` or `carrier_ended` (`ViewLater.hear_at`, read as it is sent): the
## tag of the spell it is of (`_cue_tag`), then its caster's `body_moment` (where a cue kicked
## `away` kicks from, where a `stream` part starts).
func _cue_moment(args: Array) -> Array:
	var caster: int = args[0] as int
	var body: Node2D = _body_of(caster)
	return [_cue_tag(), _id_of(body), _place_of(body), anchor_of(caster)]


## The anchor of the actor `actor` (`ProjectileManager.get_anchor`), INF for none: a moment's read.
func anchor_of(actor: int) -> Vector2:
	return feel.projectiles.get_anchor(actor) if feel.projectiles != null else Vector2.INF


## What a cue reads of the body of the actor `actor` and of its caster `caster` as its event is
## sent (a moment, `ViewLater.hear_at`, made in the tick's steps: the simulation's rows only): [the
## body's instance id (0 for none: a body may be freed before the kept call is made), where it
## stands (`Actor.place_of`; INF for none), the caster's anchor (`anchor_of`)].
func body_moment(actor: int, caster: int) -> Array:
	var body: Node2D = _body_of(actor)
	return [_id_of(body), _place_of(body), anchor_of(caster)]


## `body_moment` of the actor an event names first, its own caster (a boss shown, a boss's intro
## let go).
func _first_body_moment(args: Array) -> Array:
	return body_moment(args[0] as int, args[0] as int)


## `body_moment` of the actor an event names second, set off by the first (a possession's).
func _second_body_moment(args: Array) -> Array:
	return body_moment(args[1] as int, args[0] as int)


## The body of the actor `actor` (null for none): a moment's read, made in the tick's steps, so of
## the table itself and never its view (perf plan T4-10c).
func _body_of(actor: int) -> Node2D:
	var table: ActorsScript = feel._moment_table()
	return table.node_of(actor) as Node2D if table != null and actor != ActorsScript.NONE else null


## The instance id of `body`, 0 for none: what a moment hands over of a body.
static func _id_of(body: Node2D) -> int:
	return body.get_instance_id() if body != null and is_instance_valid(body) else 0


## Where `body` stands (`Actor.place_of`, its row of the table itself), INF for none: a moment's read.
static func _place_of(body: Node2D) -> Vector2:
	return Actor.place_of(body) if body != null and is_instance_valid(body) else Vector2.INF


## The body of instance id `id` as a moment handed it over (`_id_of`), null if it is gone.
static func body_from(id: int) -> Node2D:
	return instance_from_id(id) as Node2D if id != 0 else null


## The cues played until `end_moment` are of an event kept until the tick's steps ended, shown as
## it was sent: the body of instance id `body` (0 for none) stood at `place`, and the actor
## `caster`'s anchor was `anchor` (Feel's `_moment_*`).
func begin_moment(caster: int, body: int, place: Vector2, anchor: Vector2) -> void:
	feel._moment_caster = caster
	feel._moment_body = body_from(body)
	feel._moment_place = place
	feel._moment_anchor = anchor


## The moment `begin_moment` set is over: what follows is read as it is now.
func end_moment() -> void:
	feel._moment_caster = ActorsScript.NONE
	feel._moment_body = null
	feel._moment_place = Vector2.INF
	feel._moment_anchor = Vector2.INF
	feel._moment_landing = Vector3.INF
	feel._moment_pass = -1.0


## A carrier with no shot ended (a teleport or dash landing, a slam striking, a
## totem going): the streams its cues started end (a dash's streaks), and its card's
## `end_cue` plays, `size` big.
## Its spell's tag and its caster's body are as the event was sent (`_cue_moment`).
func _on_carrier_ended(caster: int, carrier_card: StringName, at: Vector2, direction: Vector2, size: float, tint: Color, look: int, tag: int, body: int, place: Vector2, anchor: Vector2) -> void:
	if feel._spectacle != null:
		feel._spectacle.end_streams(caster, tag)
	if feel._held != null:
		feel._held.end_carrier(caster, tag)
	var cue: StringName = _carrier_card_cues_of(carrier_card)[FeelScript.CUE_END] as StringName
	if cue == &"":
		return
	var queue: EndCueQueueScript = _queue()
	# Those waiting go first; this one waits behind them when they fill the frame.
	play_waiting_end_cues()
	if queue.count == 0 and queue.take(feel._steps):
		_play_end_cue(cue, caster, at, direction, size, tint, look, tag, body, place, anchor)
	else:
		queue.push(cue, caster, at, direction, size, tint, look, tag, body, place, anchor, feel._steps)


## The end cues waiting (END_CUES_A_FRAME): those that waited too long are dropped, then the oldest
## play while the frame has room. Feel calls it as each frame begins.
func play_waiting_end_cues() -> void:
	var queue: EndCueQueueScript = _queue()
	queue.expire(feel._steps)
	while queue.count > 0 and queue.take(feel._steps):
		var n: int = queue.first
		var cue: StringName = queue.cue[n]
		var caster: int = queue.caster[n]
		var at: Vector2 = queue.at[n]
		var way: Vector2 = queue.way[n]
		var size: float = queue.size[n]
		var tint: Color = queue.tint[n]
		var look: int = queue.look[n]
		var tag: int = queue.tag[n]
		var body: int = queue.body[n]
		var place: Vector2 = queue.place[n]
		var anchor: Vector2 = queue.anchor[n]
		# Off the queue before it plays: what it sets off may end another carrier.
		queue.pop()
		_play_end_cue(cue, caster, at, way, size, tint, look, tag, body, place, anchor)


## Feel's end cue queue, with this job's numbers.
func _queue() -> EndCueQueueScript:
	var queue: EndCueQueueScript = _end_cues as EndCueQueueScript
	queue.a_frame = END_CUES_A_FRAME
	queue.wait = END_CUE_WAIT
	return queue


## The end cue `cue` played as its carrier's end was sent.
func _play_end_cue(cue: StringName, caster: int, at: Vector2, direction: Vector2, size: float, tint: Color, look: int, tag: int, body: int, place: Vector2, anchor: Vector2) -> void:
	begin_moment(caster, body, place, anchor)
	play_cue(cue, caster, at, direction, size, tint, look, ActorsScript.NONE, -1, -1, tag)
	_break_clod(caster, at, direction, look, tag)
	end_moment()


## A shot that was a clod of earth (`ProjectileManager.LOOK_CLOD`), with void in it a ball of smoke, with fire in it a
## flame, breaks apart at `at`, over its card's own cue.
func _break_clod(caster: int, at: Vector2, direction: Vector2, look: int, tag: int) -> void:
	if FeelScript.ProjectileManagerScript.is_clod(look) and at.is_finite():
		play_cue(_clod_cue(look), caster, at, direction, 0.0, Color.WHITE, 0, ActorsScript.NONE, -1, -1, tag)


static func _clod_cue(look: int) -> StringName:
	if FeelScript.SmokeRingsScript.is_smoke(look):
		return &"smoke_breaks"
	return &"flame_breaks" if FeelScript.ProjectileManagerScript.is_flame(look) else &"clod_breaks"


## The cues the carrier card `carrier_card` names and its radius (`CarrierCard.look_cues`: [cast_cue,
## shown_cue, impact_cue, end_cue, radius, wind_cue, wind_look, expire_cue], CUE_CAST to CUE_EXPIRE), the defaults (`cast` and `impact`, radius
## 0) for an id that is no carrier card; a modifier that shows itself (`carrier_shown` `zap`, `siphon`) brings its
## own `cue` as its shown cue. Read once per card id, then kept: a cast or a hit allocates nothing.
## With no registry yet, or no carrier card id, the defaults are answered but not kept.
func _carrier_card_cues_of(carrier_card: StringName) -> Array:
	var cached: Variant = _carrier_card_cues.get(carrier_card)
	if cached != null:
		return cached as Array
	if feel.registry == null or carrier_card == &"":
		return FeelScript.NO_CARRIER_CARD_CUES
	var card: Resource = feel.registry.get_resource(&"spells", carrier_card)
	var cues: Array = FeelScript.NO_CARRIER_CARD_CUES
	if card is CarrierCard:
		cues = (card as CarrierCard).look_cues()
	elif card is ModifierBase and (card as ModifierBase).cue != &"":
		# A modifier that shows itself (a zap: `carrier_shown` names its card) plays its own cue there.
		cues = [FeelScript.NO_CARRIER_CARD_CUES[FeelScript.CUE_CAST], (card as ModifierBase).cue, FeelScript.NO_CARRIER_CARD_CUES[FeelScript.CUE_IMPACT], &"", 0.0, FeelScript.NO_CARRIER_CARD_CUES[FeelScript.CUE_WIND], &"", &""]
	_carrier_card_cues[carrier_card] = cues
	return cues


## Whether the cue `id` has a sound of its own (an unknown cue, or none, has not).
func _cue_sounds(id: StringName) -> bool:
	if id == &"":
		return false
	var plan: CuePlanScript = _cue_plans.get(id) as CuePlanScript
	if plan == null:
		plan = _plan_of(id)
	return plan != null and plan.cue.sound != &""


## A body's phase cue (`BodySounds`): played from it, following it.
func _play_body_cue(cue: StringName, actor: int, at: Vector2, body: Node2D) -> void:
	play_cue(cue, actor, at, Vector2.ZERO, 0.0, Color.WHITE, 0, ActorsScript.NONE, -1, -1, 0, true, FeelScript.NO_BODY, FeelScript.CASTER_RAMP, body)


## Another staff went on show (the personality swap, living staffs H4): the cue `staff_swap` along
## the whole new staff (the cue's line: played at the staff's lower end behind the hand,
## `Actor.butt_position`, along the aim, its size the staff's length from there to its tip,
## `Actor.muzzle_position`, so its parts can cover the whole staff), following
## the body, in the actor's ramp with the colour and cards of the new staff's first spell (S6, item
## 9). StaffLook swaps the body and face at 35% of its POOF_TIME: the cue's look is timed to that.
## Its spell, its staff's line and its body's place are as the swap was sent (`_staff_shown_moment`).
## (`actor` is a Variant: a kept call may come after its body was freed.)
func _on_staff_shown(caster: int, actor: Variant, _staff: int, tag: int, tint: Color, look: int, butt: Vector2, aim: Vector2, tip: Vector2, place: Vector2, anchor: Vector2) -> void:
	if not is_instance_valid(actor) or not butt.is_finite():
		return
	var body: Actor = actor as Actor
	if body == null or not body.is_inside_tree():
		return
	begin_moment(caster, body.get_instance_id(), place, anchor)
	play_cue(FeelScript.STAFF_SWAP, caster, butt, aim, butt.distance_to(tip), tint, look, body.id, -1, -1, tag, true, FeelScript.NO_BODY, FeelScript.CASTER_RAMP, body)
	end_moment()


## The moment of a `staff_shown` (`ViewLater.hear_at`, read as it is sent: the new staff's spell
## and the staff's line move on with the steps): the tag of the new staff's first spell, its tint
## and look, the staff's lower end, the aim, its tip, where the body stands and its anchor.
func _staff_shown_moment(args: Array) -> Array:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var spells: Node = feel.spells
	var body: Actor = args[1] as Actor
	if body == null or not is_instance_valid(body) or not body.is_inside_tree():
		return [0, Color.WHITE, 0, Vector2.INF, Vector2.ZERO, Vector2.INF, Vector2.INF, Vector2.INF]
	var tag: int = 0
	var tint: Color = Color.WHITE
	var look: int = 0
	if spells != null and spells.has_method(&"current_tag"):
		tag = int(spells.call(&"current_tag", body.id, args[2] as int))
		var spell: Object = spells.call(&"profile", tag) as Object if tag != 0 else null
		if spell != null:
			tint = spell.get(&"tint") as Color
			look = int(spell.get(&"look"))
	return [tag, tint, look, body.butt_position(), body.aim, body.muzzle_position(), Actor.place_of(body), anchor_of(args[0] as int)]


## A possession started: the cue `possess_start` on the possessed actor's body (a ring closing in
## the driver's ramp, the sound `possess`).
func _on_possess_started(caster: int, actor: int, body: int, place: Vector2, anchor: Vector2) -> void:
	_cue_on_body(FeelScript.POSSESS_START, caster, actor, body, place, anchor)


## A possession ended: the cue `possess_end` on the body let go, if it is still there (a ring going
## out in the driver's ramp).
func _on_possess_ended(caster: int, actor: int, body: int, place: Vector2, anchor: Vector2) -> void:
	_cue_on_body(FeelScript.POSSESS_END, caster, actor, body, place, anchor)


## A boss entered play (boss plan OB16): its entrance cue on its body, under the HUD's banner; one
## with an intro waits (`_intro_wait`).
func _on_boss_shown(actor: int, _boss_name: String, _lore: String, _marks: PackedFloat32Array, has_intro: bool, body: int, place: Vector2, anchor: Vector2) -> void:
	if not has_intro:
		_cue_on_body(FeelScript.BOSS_INTRO, actor, actor, body, place, anchor)


## A boss with an intro waits no more: its entrance cue plays only when no intro `played`.
func _on_boss_released(actor: int, played: bool, body: int, place: Vector2, anchor: Vector2) -> void:
	if not played:
		_cue_on_body(FeelScript.BOSS_INTRO, actor, actor, body, place, anchor)


## Play the cue `id` of `caster` at the drawn body of `actor` (its `body_offset`), following the
## body; nothing when the body is gone.
## `body`, `place` and `anchor` are as its event was sent (`body_moment`: the body's instance id,
## its place, the caster's anchor).
func _cue_on_body(id: StringName, caster: int, actor: int, body_id: int, place: Vector2, anchor: Vector2) -> void:
	var body: Node2D = body_from(body_id)
	if body == null or not body.is_inside_tree():
		return
	begin_moment(caster, body_id, place, anchor)
	play_cue(id, caster, place + ((body as Actor).body_offset if body is Actor else Vector2.ZERO), Vector2.ZERO, 0.0, Color.WHITE, 0, actor, -1, -1, 0, true, FeelScript.NO_BODY, FeelScript.CASTER_RAMP, body)
	end_moment()