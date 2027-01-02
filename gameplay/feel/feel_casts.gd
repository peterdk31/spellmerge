class_name FeelCasts
extends Object
## Feel's casts: a seat's cast cue, a wind-up's look and telegraph on the staff tip, a cast's sounds as it
## leaves, a cue's `lane` and `held` parts, a move's wall cue and a barrier's shell. Methods working
## on Feel (`feel`), whose members hold all of it.

const FeelScript := preload("res://gameplay/feel/feel.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const WindSpiralsScript := preload("res://gameplay/feel/wind_spirals.gd")
const WindGathersScript := preload("res://gameplay/feel/wind_gathers.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")

## Not Feel's own: Feel, the other jobs this one calls and Feel's containers it works on, each
## Feel's own (shared, never a copy), linked by `link`.
const LINKED: Array[StringName] = [&"feel", &"_job_cues"]

var feel: FeelScript = null
var _job_cues: FeelCues = null


## Takes Feel and its containers and jobs, by the names in LINKED (`Feel._link_jobs`).
func link(owner: FeelScript) -> void:
	feel = owner
	for name: StringName in LINKED:
		if name != &"feel":
			set(name, owner.get(name))


## A seat's cast left its staff (`spell_cast`, a seat's own staffs only, sent as the cast leaves:
## the end of its wind-up, or the press for a cast with none): its carrier card's `cast_cue` at the
## staff tip, in the seat's hat ramp, along its aim (the cast flash, a ring for a ring carrier, the
## camera kicked back), from the actor the seat drives, with its cast's tint and cards (a part that
## is not `bare` takes its infusions). The actor, the cast's colours and its body are as they were
## as it was sent (`_spell_cast_moment`).
func _on_spell_cast(player: int, spell_id: StringName, origin: Vector2, direction: Vector2, actor: int, tint: Color, look: int, body: int, place: Vector2, anchor: Vector2) -> void:
	if player < 0 or player >= ActorsScript.SEATS:
		return
	_job_cues.begin_moment(actor, body, place, anchor)
	_job_cues.play_cue(_job_cues._carrier_card_cues_of(spell_id)[FeelScript.CUE_CAST] as StringName, actor, origin, direction, 0.0, tint, look, ActorsScript.NONE, -1, -1, 0, true, FeelScript.NO_BODY, player)
	_job_cues.end_moment()


## The moment of a `spell_cast` (`ViewLater.hear_at`, read as it is sent): the actor the seat
## drives then, the colours of the cast leaving (`Spells.leaving_colours`: the player sends its
## `spell_cast` while `cast_left` is sent for it; its first carrier's tint and look, white and no
## cards for none) and its `FeelCues.body_moment`.
func _spell_cast_moment(args: Array) -> Array:
	var player: int = args[0] as int
	var table: ActorsScript = feel._moment_table()
	var known: bool = table != null and player >= 0 and player < ActorsScript.SEATS
	var actor: int = table.actor_of_seat(player) if known else ActorsScript.NONE
	var spells: Node = feel.spells
	var colours: Array = spells.call(&"leaving_colours") as Array if spells != null and spells.has_method(&"leaving_colours") else [Color.WHITE, 0]
	var moment: Array = [actor, colours[0], colours[1]]
	moment.append_array(_job_cues.body_moment(actor, actor))
	return moment


## A cast started winding up (`cast_winding`; docs/milestones/cast-timing.md, T6b): for any caster,
## wizards too, its carriers' wind-up looks on the staff tip, each for its share in turn
## (`look_cards`, `look_seconds`; `wind_looks.gd`, the owner, 2026-12-04: "each card's in turn"; its
## first played now, `_play_wind_window`), and its tip's gathering, glow and flash (`wind_gathers.gd`,
## the owner, 2026-12-07; not a prop's); then the staff's own wind-up cue when it names one
## (`staff_cue`, `StaffBase.wind_cue`: a barrel's fuse, props W6), else its carrier card's `wind_cue`
## (an enemy's telegraph: a lane along the aim, a ring for a cast that is not aimed), from the staff
## tip, its size the wind-up's seconds, on the staff tip as it turns. That only for a caster not on
## the players' team: a telegraph warns the players (owner, 2026-11-01). Its caster's body, its
## lane's landing ring and its body's pass are as it was sent (`_winding_moment`).
func _on_cast_winding(caster: int, staff: int, carrier_card: StringName, origin: Vector2, direction: Vector2, seconds: float, tint: Color, look: int, tag: int, staff_cue: StringName, look_cards: Array[StringName], look_seconds: PackedFloat32Array, body: int, place: Vector2, anchor: Vector2, landing: Vector3, wide: float) -> void:
	if caster < 0 or caster >= ActorsScript.ACTORS or not origin.is_finite():
		return
	var table: ActorsView = feel._actor_view()
	if table == null:
		return
	if feel._wind_looks != null:
		# The looks that start at once play in its moment, from where it was sent.
		_job_cues.begin_moment(caster, body, place, anchor)
		feel._wind_at = origin
		feel._wind_way = direction
		feel._wind_looks.spells = feel.spells
		feel._wind_looks.begin(caster, staff, seconds, look_cards, look_seconds, feel._wind_look_of, tint, look, tag)
		feel._wind_at = Vector2.INF
		feel._wind_way = Vector2.INF
		_job_cues.end_moment()
	# Every caster's tip gathers, glows and flashes as it nears its release (`wind_gathers.gd`), but
	# the world's (a barrel's fuse is its own look).
	if feel._wind_gathers != null and table.team_of(caster) != ActorsScript.TEAM_WORLD:
		var ramp: int = feel._ramp_of(caster)
		feel._wind_gathers.spells = feel.spells
		feel._wind_gathers.begin(caster, staff, seconds, origin, MotesScript.spell_source(ramp, look), tint, WindGathersScript.glow_colour(tint, ramp, look))
	if table.team_of(caster) == ActorsScript.TEAM_WIZARDS:
		return
	var cue: StringName = staff_cue if staff_cue != &"" else _job_cues._carrier_card_cues_of(carrier_card)[FeelScript.CUE_WIND] as StringName
	if cue == &"":
		return
	# Its flashes sit on the staff tip as it turns (the aim follows the caster through the wind-up).
	feel._cue_tip = caster
	feel._cue_wind = staff
	_job_cues.begin_moment(caster, body, place, anchor)
	feel._moment_landing = landing
	feel._moment_pass = wide
	_job_cues.play_cue(cue, caster, origin, direction, seconds, tint, look, ActorsScript.NONE, -1, -1, tag, true, FeelScript.NO_BODY, feel._ramp_of(caster), table.node_of(caster) as Node2D)
	_job_cues.end_moment()
	feel._cue_tip = ActorsScript.NONE
	feel._cue_wind = -1


## Where `caster`'s wind-up is drawn, its staff tip being at `tip`: there, or at the head of a tall living
## staff (`BodyView.cast_rise`), whose cast starts at its hand, halfway down its shaft. Its lane, its
## shots and its hits stay at the tip: a shot is drawn where it hits. So does all of a `staff` that stands apart
## from it (`Spells.stand_staff`).
func drawn_tip(caster: int, tip: Vector2, staff: int = -1) -> Vector2:
	var seen: Object = SpellsView.seen_of(feel.spells) if staff >= 0 else null
	if seen != null and seen.has_method(&"is_standing") and bool(seen.call(&"is_standing", caster, staff)):
		return tip
	var table: ActorsView = feel._actor_view()
	var body: Actor = table.node_of(caster) as Actor if table != null and tip.is_finite() else null
	return tip + body.seen.cast_rise() if body != null else tip


## Where `caster`'s staff is drawn to end as it turns with its animation (`StaffLook.tip_position`), or its staff tip where
## it has no such look; `tip` with no body.
func staff_tip(caster: int, tip: Vector2) -> Vector2:
	var table: ActorsView = feel._actor_view()
	var body: Actor = table.node_of(caster) as Actor if table != null else null
	if body == null:
		return tip
	var look: StaffLook = body.get_node_or_null(^"StaffLook") as StaffLook
	return look.tip_position() if look != null else body.seen.muzzle_position()


## The cue of carrier card `card`'s wind-up look (`CarrierCard.wind_look`; `&""` for none), for
## `wind_looks.gd` (Feel's `_wind_look_of`).
func _wind_look_of(card: StringName) -> StringName:
	return _job_cues._carrier_card_cues_of(card)[FeelScript.CUE_WIND_LOOK] as StringName


## A wind-up look's window comes (`wind_looks.gd`'s `play`): its cue on `caster`'s staff tip while
## its staff `staff` winds up, its `size` its window's seconds and its parts handed the window
## (`Feel._cue_span`: `Vector3(start, end, total)` seconds of the wind-up). From where the wind-up
## was sent for one that starts with it (`Feel._wind_at`), else from the tip and aim now. One that
## `follows` the wind-up's first takes over the look before it (`Feel._cue_follows`). A later window
## is played by the frame, in no event's moment: a part that reads the moment (a body, a landing)
## reads the views as they are now.
func _play_wind_window(caster: int, staff: int, cue: StringName, span: Vector3, tint: Color, look: int, tag: int, follows: bool) -> void:
	var table: ActorsView = feel._actor_view()
	if table == null or cue == &"":
		return
	var at: Vector2 = feel._wind_at
	var way: Vector2 = feel._wind_way
	if not at.is_finite():
		var seen: Object = SpellsView.seen_of(feel.spells)
		if seen == null:
			return
		at = SpellsView.cast_from(seen, caster, staff)
		way = SpellsView.cast_along(seen, caster, staff)
		if not at.is_finite():
			return
	at = drawn_tip(caster, at, staff)
	feel._cue_tip = caster
	feel._cue_wind = staff
	feel._cue_span = span
	feel._cue_follows = follows
	_job_cues.play_cue(cue, caster, at, way if way.is_finite() else Vector2.ZERO, span.y - span.x, tint, look, ActorsScript.NONE, -1, -1, tag, true, FeelScript.NO_BODY, feel._ramp_of(caster), table.node_of(caster) as Node2D)
	feel._cue_tip = ActorsScript.NONE
	feel._cue_wind = -1
	feel._cue_span = FeelScript.NO_SPAN
	feel._cue_follows = false


## The moment of a `cast_winding` (`ViewLater.hear_at`, read as it is sent): its caster's
## `body_moment`, then the ring its lane shows where the cast sets the caster down
## (`Spells.carrier_landing`, from the caster's place and aim then; INF without a spell runtime,
## and for a caster of the players' team, whose wind-up shows no telegraph), then how wide its body's
## pass strikes (`Spells.carrier_pass`; -1 likewise). Both are read here because a wind-up that
## ends in the tick it began (a cancel) is no staff's winding cast at the tick's end, so a
## detached view has no row for it (`SpellsView`, "The lanes' body"; perf plan T4-11f).
func _winding_moment(args: Array) -> Array:
	var caster: int = args[0] as int
	var moment: Array = _job_cues.body_moment(caster, caster)
	var spells: Node = feel.spells
	var table: ActorsScript = feel._moment_table()
	var shown: bool = table != null and caster >= 0 and caster < ActorsScript.ACTORS and table.team_of(caster) != ActorsScript.TEAM_WIZARDS
	moment.append(spells.call(&"carrier_landing", args[8] as int, caster) as Vector3 if shown and spells != null and spells.has_method(&"carrier_landing") else Vector3.INF)
	moment.append(float(spells.call(&"carrier_pass", args[8] as int, caster)) if shown and spells != null and spells.has_method(&"carrier_pass") else -1.0)
	return moment


## A cast's wind-up was broken (`cast_interrupted`: a stagger past its caster's mark, or a daze;
## gameplay/combat/README.md, "Stagger"): its lane breaks apart (`Lanes.break_apart`) and the
## `wind_broken` cue plays on the staff tip where it was then, for any caster (a wizard's wind-up
## too: they see their own cast fizzle). Its tip, aim and body are as it was sent
## (`_interrupted_moment`).
func _on_cast_interrupted(caster: int, staff: int, tag: int, origin: Vector2, way: Vector2, body: int, place: Vector2, anchor: Vector2) -> void:
	if feel._lanes != null:
		feel._lanes.break_apart(caster, staff)
	var table: ActorsView = feel._actor_view()
	var at: Vector2 = drawn_tip(caster, origin) if origin.is_finite() else place
	if table == null or not at.is_finite():
		return
	_job_cues.begin_moment(caster, body, place, anchor)
	_job_cues.play_cue(FeelScript.WIND_BROKEN_CUE, caster, at, way if way.is_finite() else Vector2.ZERO, 0.0, Color.WHITE, 0, ActorsScript.NONE, -1, -1, tag, true, FeelScript.NO_BODY, feel._ramp_of(caster), table.node_of(caster) as Node2D)
	_job_cues.end_moment()


## The moment of a `cast_interrupted` (`ViewLater.hear_at`, read as it is sent): where its caster
## held its staff and aimed then, then its `body_moment`.
func _interrupted_moment(args: Array) -> Array:
	var spells: Node = feel.spells
	var caster: int = args[0] as int
	var origin: Vector2 = spells.call(&"aim_origin_of", caster) if spells != null and spells.has_method(&"aim_origin_of") else Vector2.INF
	var way: Vector2 = spells.call(&"aim_of", caster) if spells != null and spells.has_method(&"aim_of") else Vector2.INF
	var moment: Array = [origin, way]
	moment.append_array(_job_cues.body_moment(caster, caster))
	return moment


## An enemy's AI locked its aim on the cast it winds up (`aim_locked`, boss plan OB14): its lane
## flashes, a beat that says "it no longer follows you".
func _on_aim_locked(caster: int, staff: int) -> void:
	if feel._lanes != null:
		feel._lanes.beat(caster, staff)


## A cue's `lane` part (`CueBase`; T6b): a telegraph lane for the cast of the cue's tag, as long as
## the cue's size in seconds (`lanes.gd`).
func _play_lane(part: Variant, cue: CueContextScript) -> void:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var lanes: LanesScript = feel._lanes
	if lanes == null:
		return
	var reach: float = float((part as Dictionary).get("reach", 1.0)) if part is Dictionary else 1.0
	var tint: Color = (part as Dictionary).get("color", cue.tint) if part is Dictionary else cue.tint
	lanes.spells = feel.spells
	# Whose lane it is is told by what its body is (its view row's `stagger_kind`, its data), never by an id.
	var body: Actor = (feel._actor_view().node_of(cue.caster) if feel._actor_view() != null else null) as Actor
	var kind: TelegraphLanes.Kind = TelegraphLanes.kind_of(body.seen.stagger_kind(), body.data, body.prop) if body != null else TelegraphLanes.Kind.ENEMY
	lanes.play(cue.caster, cue.tag, cue.size, tint, reach, feel._moment_landing, feel._moment_pass, kind)


## A cue's `spiral` part (`CueBase`; the owner, 2026-12-04): motes spiralling into its caster's staff
## tip while the staff of the wind-up playing it winds up, for its look's window (`Feel._cue_span`;
## `wind_spirals.gd`), from its reach out, as quick as its pace by its end, in its caster's colours and its tint. Nothing outside a wind-up's cue.
func _play_spiral(part: Variant, cue: CueContextScript) -> void:
	var spirals: WindSpiralsScript = feel._spectacle.wind_spirals if feel._spectacle != null else null
	if spirals == null or feel._cue_wind < 0 or feel._cue_tip == ActorsScript.NONE:
		return
	var row: Dictionary = part as Dictionary if part is Dictionary else {}
	# Feel's runtime, as the lanes and held sounds are handed it (the spectacle's is set only on `attach`).
	spirals.spells = feel.spells
	spirals.drawn_tip = drawn_tip
	# Its window of the wind-up (a look's share, `wind_looks.gd`), else the whole of it.
	var span: Vector3 = feel._cue_span if feel._cue_span.x >= 0.0 else Vector3(0.0, cue.size, cue.size)
	spirals.play(feel._cue_tip, feel._cue_wind, cue.at, float(row.get("reach", CueBase.SPIRAL_REACH)), float(row.get("pace", CueBase.SPIRAL_PACE)), MotesScript.spell_source(cue.ramp, cue.look), cue.tint, span, feel._cue_follows)


## A cue's `wool` part (`CueBase`): wool gathering at its caster's staff tip while the wind-up playing it winds
## (`wool_winds.gd`). Nothing outside a wind-up's cue.
func _play_wool(part: Variant, cue: CueContextScript) -> void:
	if feel._wool_winds == null or feel._cue_wind < 0 or feel._cue_tip == ActorsScript.NONE:
		return
	var row: Dictionary = part as Dictionary if part is Dictionary else {}
	feel._wool_winds.spells = feel.spells
	feel._wool_winds.play(feel._cue_tip, feel._cue_wind, cue.at, cue.size, float(row.get("reach", CueBase.WOOL_REACH)))


## A cue's `held` part (`CueBase`, boss plan OB15): its sound held while its moment lasts, from its
## caster's body: a wind-up cue's until the cast leaves (`HeldSounds.Until.WIND`), a move's (a staff's
## `move_cue`) until that move ends (`CARRIER`), any other cue's for its seconds where it was played.
func _play_held(part: Variant, cue: CueContextScript) -> void:
	if feel._held == null or not part is Dictionary:
		return
	var held: Dictionary = part as Dictionary
	var until: int = HeldSoundsScript.Until.SECONDS
	var key: int = 0
	if feel._cue_wind >= 0:
		until = HeldSoundsScript.Until.WIND
		key = feel._cue_wind
	elif feel._cue_move != 0:
		until = HeldSoundsScript.Until.CARRIER
		key = feel._cue_move
	if bool(held.get("with_carrier", false)) and cue.tag != 0:
		until = HeldSoundsScript.Until.SPELL
		key = cue.tag
	var follow: Node2D = cue.follow
	if follow == null and until != HeldSoundsScript.Until.SECONDS and not bool(held.get("with_carrier", false)):
		var table: ActorsView = feel._actor_view()
		follow = table.node_of(cue.caster) as Node2D if table != null and table.is_open(cue.caster) else null
	feel._held.spells = feel.spells
	feel._held.hold(StringName(held.get("sound", "")), until, cue.caster, key, follow, cue.at, float(held.get("seconds", 4.0)), float(held.get("volume", 0.0)))


## Whether the carrier of the spell tagged `tag` runs its caster along (a dash: `CarrierTraits.TRAVEL`), so it
## ends with `carrier_ended`.
func _moves_along(tag: int) -> bool:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var spells: Node = feel.spells
	if spells == null or not spells.has_method(&"profile"):
		return false
	var spell: CompiledSpell = spells.call(&"profile", tag) as CompiledSpell
	return spell != null and spell.traits & CarrierTraits.TRAVEL != 0


## The staff (`StaffBase`) the spell tagged `tag` was cast from, as its caster holds it now (null:
## none, or no spell runtime).
func _staff_of_tag(tag: int) -> StaffBase:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var spells: Node = feel.spells
	if tag == 0 or spells == null or not spells.has_method(&"staff_of"):
		return null
	return spells.call(&"staff_of", SpellTag.caster_of(tag), SpellTag.staff_of(tag)) as StaffBase


## A cast left its staff (`cast_left`): the staff's own `cast_cue` when it names one (boss plan OB15:
## a swat), else the cast's own sounds (`_sound_cast`), from where its caster holds it, along its aim.
## The cast, the staff, the aim and the body are as it was sent (`_cast_left_moment`).
func _on_cast_left(caster: int, staff: int, cast: CompiledCast, own: StaffBase, origin: Vector2, way: Vector2, body: int, place: Vector2, anchor: Vector2) -> void:
	# Its lane's own cast has left, whatever its staff winds up next (`Lanes.left`).
	if feel._lanes != null:
		feel._lanes.left(caster, staff)
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var spells: Node = feel.spells
	if spells == null or not spells.has_method(&"staff_of"):
		return
	if own == null or not _job_cues._cue_sounds(own.cast_cue):
		# A staff's cue with no sound of its own (a spitter's acid jet) is a look on the cast's sound.
		_sound_cast(caster, staff, cast, origin if origin.is_finite() else place)
	if own == null or own.cast_cue == &"":
		return
	if not origin.is_finite():
		if not place.is_finite():
			return
		origin = place
	_job_cues.begin_moment(caster, body, place, anchor)
	var along: Vector2 = way if way.is_finite() else Vector2.ZERO
	_job_cues.play_cue(own.cast_cue, caster, origin + along * own.cast_cue_ahead, along)
	_job_cues.end_moment()


## The moment of a `cast_left` (`ViewLater.hear_at`, read as it is sent): the cast leaving
## (`Spells.leaving_cast`, null at any other time), the staff it left as its caster holds it, the
## point it leaves from and the way (`leaving_origin`, `leaving_aim`: a spot its body has left for some,
## `cast_from_spot`; INF for none) and its
## `FeelCues.body_moment`.
func _cast_left_moment(args: Array) -> Array:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var spells: Node = feel.spells
	var caster: int = args[0] as int
	if spells == null or not spells.has_method(&"staff_of"):
		return [null, null, Vector2.INF, Vector2.INF, 0, Vector2.INF, Vector2.INF]
	var cast: CompiledCast = spells.call(&"leaving_cast") as CompiledCast if spells.has_method(&"leaving_cast") else null
	var own: StaffBase = spells.call(&"staff_of", caster, args[1] as int) as StaffBase
	var origin: Vector2 = spells.call(&"leaving_origin") if spells.has_method(&"leaving_origin") else Vector2.INF
	var way: Vector2 = spells.call(&"leaving_aim") if spells.has_method(&"leaving_aim") else Vector2.INF
	var moment: Array = [cast, own, origin, way]
	moment.append_array(_job_cues.body_moment(caster, caster))
	return moment


## A staff casts from a spot its body has left (`staff_left_behind`): a ghost of it stands there
## (`stand_ins.gd`). The staff is as it was sent.
func _on_staff_left_behind(caster: int, _staff: int, at: Vector2, aim: Vector2, seconds: float, own: StaffBase) -> void:
	if feel._stand_ins != null:
		feel._stand_ins.leave(caster, own, at, aim, seconds, feel._actor_table())


## The moment of a `staff_left_behind` (`ViewLater.hear_at`, read as it is sent): the staff its caster holds then.
func _left_behind_moment(args: Array) -> Array:
	var spells: Node = feel.spells
	return [spells.call(&"staff_of", args[0] as int, args[1] as int) as StaffBase if spells != null and spells.has_method(&"staff_of") else null]


## The sounds of the cast `cast` (`Spells.leaving_cast` as it left) of `caster` leaving, from
## `origin` (its staff tip, else its body; INF for neither): its carriers' own and its infusions'
## hints (`cast_sounds.gd`), an enemy's ENEMY_CAST_VOLUME quieter; nothing for a prop's (the
## world's: its moments are its states' cues).
func _sound_cast(caster: int, staff: int, cast: CompiledCast, origin: Vector2) -> void:
	if feel._cast_sounds == null or cast == null:
		return
	var table: ActorsView = feel._actor_view()
	var team: int = table.team_of(caster) if table != null else ActorsScript.TEAM_WIZARDS
	if team == ActorsScript.TEAM_WORLD:
		return
	feel._cast_sounds.play(cast, origin, FeelScript.ENEMY_CAST_VOLUME if team == ActorsScript.TEAM_ENEMIES else 0.0, caster * SpellLimits.STAFFS + staff, feel._clock, team == ActorsScript.TEAM_ENEMIES)


## A move ended (`caster_move_finished`): one a wall stopped (`walled`, boss plan OB12) plays its
## staff's `wall_cue` where it stopped (OB15: the broom's crunch).
## Its staff is the one the caster held as it ended, its body as it was then (`_move_moment`).
func _on_caster_move_finished(_caster: int, _mode: StringName, position: Vector2, tag: int, walled: bool, own: StaffBase, body: int, place: Vector2, anchor: Vector2) -> void:
	if not walled or not position.is_finite() or not SpellTag.is_spell_tag(tag):
		return
	if own != null and own.wall_cue != &"":
		_job_cues.begin_moment(SpellTag.caster_of(tag), body, place, anchor)
		_job_cues.play_cue(own.wall_cue, SpellTag.caster_of(tag), position, Vector2.ZERO, 0.0, Color.WHITE, 0, ActorsScript.NONE, -1, -1, tag)
		_job_cues.end_moment()


## The moment of a `caster_move_finished` (`ViewLater.hear_at`, read as it is sent): the staff
## its move was cast from, as its caster holds it then (`_staff_of_tag`), and its caster's
## `FeelCues.body_moment`.
func _move_moment(args: Array) -> Array:
	var tag: int = args[3] as int
	var caster: int = SpellTag.caster_of(tag)
	var moment: Array = [_staff_of_tag(tag)]
	moment.append_array(_job_cues.body_moment(caster, caster))
	return moment


## A barrier on an actor changed (combat's `barrier_changed`): the spectacle draws its shell, a
## bubble of motes round the actor in its spell's colours (`barriers.gd`).
func _on_barrier_changed(actor: int, charges: int, seconds: float, tag: int, way: Vector2, radius: float) -> void:
	feel._spectacle.barrier_changed(actor, charges, seconds, tag, way, radius, feel._ramp_of(actor))
