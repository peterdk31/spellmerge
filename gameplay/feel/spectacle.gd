extends Node
## The spectacle: everything Feel draws that is drawn only (docs/milestones/spell-spectacle.md and
## spell-spectacle-2.md, S1): the motes (`mote.gd`), the floor marks (`marks.gd`), spell light
## (`spell_light.gd`) and the ramp table the motes and marks share (`ramp_table.gd`). A child of
## Feel, made once; it owns their settings ("Particles", "Particle amount", "Floor marks", "Dynamic
## lighting", "Shadows", "Dust in the air", "Fog" and "Moving plants and props", each through its
## event; docs/milestones/atmosphere.md, "Settings") and the room they are in (`room_entered`: the walls' colours and
## the mark layer's fit), and plays a cue's `motes`, `mark`, `light`, `stream` and `plume` parts (`cue_parts`,
## which Feel adds to its table of part players).
##
## Feel says when: its hit and wall handlers call `shed_hit` and `shed_on_wall` with what it
## already worked out (the caster's ramp, the preset's shares, the shot's tag), in the order it
## draws them, a shot's end plays its cue (`expire`, a `motes` part with a `share`; S6), and `step`
## runs once a frame. The
## spectacle says what: which kinds (a spell's, from its cards: `card_kinds.gd`; S2), in which
## colours, where they settle. Nothing here changes a fight.
##
## A new drawn-only system goes here the same way: made in `_ready`, its setting through its own
## event, its cue parts in `cue_parts`.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const GroundArtScript := preload("res://gameplay/feel/ground/ground_art.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const MoteRegionsScript := preload("res://gameplay/feel/mote_regions.gd")
const MarksScript := preload("res://gameplay/feel/marks.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
## A cue's `motes` part as typed fields (`motes_part.gd`).
const MotesPart := preload("res://gameplay/feel/motes_part.gd")
const CardKindsScript := preload("res://gameplay/feel/card_kinds.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const StreamsScript := preload("res://gameplay/feel/streams.gd")
const JetsScript := preload("res://gameplay/feel/jets.gd")
const HitSharesScript := preload("res://gameplay/feel/hit_shares.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const BarriersScript := preload("res://gameplay/feel/barriers.gd")
const StillMotesScript := preload("res://gameplay/feel/still_motes.gd")
const BigShotBurstsScript := preload("res://gameplay/feel/big_shot_bursts.gd")
const ShatterLooksScript := preload("res://gameplay/feel/shatter_looks.gd")
const GroundGlowScript := preload("res://gameplay/feel/ground_glow.gd")
const HoleLooksScript := preload("res://gameplay/feel/hole_looks.gd")
const WindSpiralsScript := preload("res://gameplay/feel/wind_spirals.gd")
const PlumesScript := preload("res://gameplay/feel/plumes.gd")
const SourceMotesScript := preload("res://gameplay/feel/source_motes.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const CarriedLightsScript := preload("res://gameplay/feel/carried_lights.gd")
const AirMotesScript := preload("res://gameplay/feel/air_motes.gd")
const KindAirScript := preload("res://gameplay/feel/kind_air.gd")
const LampHalosScript := preload("res://gameplay/feel/lamp_halos.gd")
const SlowLightsScript := preload("res://gameplay/feel/slow_lights.gd")
const RoomLightsScript := preload("res://gameplay/feel/room_lights.gd")
const BodyLiftScript := preload("res://gameplay/feel/body_lift.gd")
const VoidEdgesScript := preload("res://gameplay/feel/void_edges.gd")
## The void's air (`void_air`) and the most of the motes' ring it may hold at once (in a pool of its
## own, `void_pool`, of twice that many rows, the air filling at most VOID_POOL_SHARE of it).
const VOID_AIR: MoteSource = preload("res://gameplay/feel/presets/void_air.tres")
const VOID_SHARE: float = 1.0 / 32.0
const VOID_POOL_SHARE: float = 0.5
## The void's own pool's fewest rows (a Minimal ring's share is 128; this holds for a benchmark's
## small pool).
const VOID_POOL_LEAST: int = 64
const LightBlockersScript := preload("res://gameplay/feel/light_blockers.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const BodyShadowsScript := preload("res://gameplay/feel/body_shadows.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const SpotStirsScript := preload("res://gameplay/feel/spot_stirs.gd")
const FlameLeanScript := preload("res://gameplay/feel/flame_lean.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")
const MistPartingGpuScript := preload("res://gameplay/feel/mist_parting_gpu.gd")
const MistTargetsScript := preload("res://gameplay/feel/mist_targets.gd")
const MistMaskScript := preload("res://gameplay/feel/mist_mask.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const WorldGlowScript := preload("res://gameplay/feel/world_glow.gd")
const RectBuckets := preload("res://core/base/rect_buckets.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")

## Motes draw under the floor marks, the beams and every flash and telegraph (Feel's SHOWN_BEAM_Z 18
## less 2; docs/milestones/spell-spectacle.md, "Budget and degradation": never over a telegraph).
const MOTE_Z: int = 16
## The floor marks lie on the room's floor (RoomBase.FLOOR_Z) and under every body (0).
const MARK_Z: int = RoomBase.FLOOR_Z + 1
## Spell light is applied just under the motes: above the room and every body (a body layer is
## at most a few), under every spell, flash and telegraph (`spell_light.gd`; P3a).
const LIGHT_Z: int = MOTE_Z - 1
## How long an eased change of row (Auto's) takes to bring a layer of the mists' billows in or out.
const BILLOWS_EASE_SECONDS: float = 1.5
## The hub's dark (`set_dark`; hub awakening HA5, "The dark, in Feel"): the room's light nearly none,
## in a cool shade, so only what gives light shows.
const DARK_AMBIENT: float = 0.012
const DARK_SHADE := Color(0.62, 0.66, 1.0)
## How long a switched layer ("Shadows", "Fog") takes to ease from none to full or back (s: 15
## frames at 60, docs/STYLE.md "Smooth": at least 3). Dynamic lighting itself comes and goes at once.
const LAYER_FADE_SECONDS: float = 0.25
## The folders of the mote kinds, the mark kinds and the rooms in the registry, and a mark part's
## radius with no size to go by.
const MOTE_FOLDER: StringName = &"motes"
const PLUME_FOLDER: StringName = &"plumes"
## Smoke plumes are drawn among the world just under the spell light, so it darkens them as the
## floor (`plumes.gd`), over the bodies and under the motes and shots.
const PLUME_Z: int = LIGHT_Z - 1
const MARK_FOLDER: StringName = &"marks"
const ROOM_FOLDER: StringName = &"rooms"
const MARK_RADIUS: float = 8.0
## A `light` part's reach (px) when it names none and the cue has no size, how bright it is and
## how long it lasts when it does not say (S6, item 4).
const LIGHT_RADIUS: float = 40.0
const LIGHT_STRENGTH: float = 1.0
const LIGHT_SECONDS: float = 0.3
## The look bit of an exact colour (Feel's EXACT: kind 30 of the shot look).
const EXACT: int = ProjectileManagerScript.LOOK_ENEMY_RAMP << 1
## A status's motes (`status_motes`): how far they drift (pixels), their kind's speed up times
## this, and how flat the oval round the character they leave from is.
const STATUS_DRIFT: float = 6.0
const STATUS_UP: float = 0.3
## Dust shaken loose over a hall's floor (`drop_dust`): its kind, how fast it falls (px a second), how long it is seen
## (seconds), and its colour.
const FALLING_DUST: StringName = &"falling_dust"
const DUST_FALLS: Vector2 = Vector2(-62.0, -34.0)
const DUST_LIFE: Vector2 = Vector2(2.2, 3.4)
const DUST_COLOUR: Color = Color("a8896e")
const STATUS_FLAT: float = 0.8

## What a shot's spell sheds, from its cards (`card_kinds.gd`; spell-spectacle-2.md, S2).
var cards: CardKindsScript = CardKindsScript.new()
## The services: Feel hands down its own (and again whenever it is given new ones).
var events: EventsScript = null
var registry: RegistryScript = null:
	set(value):
		registry = value
		cards.registry = value
		cards.clear()
		if shadows != null:
			shadows.style_of = _spawn_style_of
		if pool != null:
			pool.set_infusions(InfusionTable.of_registry(value))
		if plumes != null:
			plumes.use_kinds(_plume_kinds())
			_watch_still_bodies()
## The spell runtime, which a shot's tag gives its spell from (`profile`; null for none: every
## shot's motes by its look). Feel hands it down with the projectile manager (`attach`).
var spells: Object = null:
	set(value):
		spells = value
		cards.spells = value
		if wind_spirals != null:
			wind_spirals.spells = value
		cards.clear()
## The projectile manager: the trails' births, the walls the marks keep off, the batches the light
## mirrors (null in some tests: then no light and no trail motes).
var projectiles: ProjectileManagerScript = null
## Feel's switch for the stress benchmark (`Feel.particles_enabled`): off, no motes are thrown.
var particles_enabled: bool = true
## The motes Feel's own drawings give off this frame (a swing's sparks, a beam's splash, their
## cards' particles; S6 item 10): births in the trails' format, given off after the trails' in
## `step`. Feel adds to it only while `motes_on`.
var births: BirthsScript = BirthsScript.new()
## The cues' mote streams under way (`stream` parts: a dash's streaks and cards along its way;
## `streams.gd`), given off into `births` each step. Feel ends one when its carrier ends
## (`end_streams`).
var streams: StreamsScript = StreamsScript.new()
## The cues' mote jets under way (`motes` parts with `for`: a stream poured out of a staff;
## `jets.gd`), each frame's share thrown by the motes player.
var jets: JetsScript = JetsScript.new(_play_motes_part)
## The motes still carriers' shots give off while they stand (`still_motes.gd`: a wall's stream, a
## pool's rising motes), from the rows the projectile manager draws them by.
var still_motes: StillMotesScript = StillMotesScript.new()
## The holes' lenses and the motes spiralling into them (`hole_looks.gd`: a black hole's).
var hole_looks: HoleLooksScript = null
## The players' biggest shots as they end (`big_shot_bursts.gd`).
var big_shot_bursts: BigShotBurstsScript = null
## The shots a cleared air broke (`shatter_looks.gd`).
var shatter_looks: ShatterLooksScript = null
## The motes spiralling into a staff tip while a cast winds up (`wind_spirals.gd`: a cue's `spiral`
## part, a Black Hole's wind-up look).
var wind_spirals: WindSpiralsScript = null
## The smoke plumes (`plumes.gd`, `PlumeKind`, content/plumes): a carrier's trail, a burning
## body's smoke, a cue's `plume` part, a mote source's (a fire pit). Made in `_ready`.
var plumes: PlumesScript = null
## The batches the manager's view had as the still cards' bodies were last watched (`_watch_still_bodies`).
var _batches_watched: int = 0

## The motes, and how many they hold (`MoteCap.default_cap()` until the setting changes it). They
## always exist (S3: every particle is a mote; the smallest "Particles" stop is a Minimal ring).
## Read only.
var pool: MotesScript = null
## The void's motes (`void_air`, `void_blank_air`), a pool of their own of the void's kind alone, made
## and freed with `pool` (`use_motes`), drawn at the motes' z: over an unvisited room as over the void
## round it, since nothing of that room is drawn (`unseen_rooms.gd`, the owner, 2026-11-21), while
## the room's own motes (in `pool`) are switched off there. Not lit only: it reads no light. Read
## only.
var void_pool: MotesScript = null
## The rectangles nothing is drawn in by place (`set_void_covers`: `UnseenDark.void_covers`; an empty
## one for a place that is drawn), where the void gives its motes off too. Read only.
var void_covers: Array[Rect2] = []
var mote_cap: int = MoteCap.default_cap()
## The "Particle amount" setting (`MoteDensity`): every burst's count is times this.
var mote_density: float = MoteDensity.DEFAULT
## While the screen is split, every burst's count is times this too (`set_split`; the split's
## fallback of fewer motes a view, connected biomes CB6; 1: as many).
var split_share: float = 1.0
## The views the light follows while the screen is split (`set_split`; empty: one picture), and
## how much smaller their buffers past the first are.
var _split_views: Array[Viewport] = []
var _split_downscale: int = SpellLightScript.DOWNSCALE
## The "Particles without tails" dev setting (`TaillessMotes`): the motes' rows a frame follow its pool.
var tailless_motes: int = TaillessMotes.DEFAULT
## The floor marks (null with the "Floor marks" setting off), and the setting. Read only.
var marks: MarksScript = null
## Whether the floor at a world point is under water (`Marks.water_at`; set by Feel).
var water_at: Callable = Callable():
	set(value):
		water_at = value
		if marks != null:
			marks.water_at = value
## `view_boxes`' boxes (kept: nothing is made a frame).
var _view_boxes: ViewBoxesScript = ViewBoxesScript.new()
var floor_marks: bool = FloorMarks.default_on()
## Spell light (null with the setting off, or with no projectile manager), and the setting.
var light: SpellLightScript = null
## The spells' light on the world (`world_glow.gd`), while there is a `light` (null: none).
var glow: WorldGlowScript = null
## What burning pools light the floor with (`ground_glow.gd`).
var ground_glow: GroundGlowScript = GroundGlowScript.new()
## The barriers' shells (`barriers.gd`: a Shield's bubble of motes round an actor), stepped with
## the motes and drawn with their material.
var barriers: BarriersScript = null
var spell_light: bool = SpellLightSetting.default_on()
## The atmosphere's settings (docs/milestones/atmosphere.md, "Settings"): the light blocked and the
## bodies' shadows (C), the room's air dust (B) and its mist (F), each only while spell light is on,
## and the world's stirs (E). Read only: set through `set_shadows`, `set_ambient_particles`,
## `set_fog` and `set_environment_interaction`.
var shadows_on: bool = ShadowsSetting.default_on()
var ambient_particles: bool = AmbientParticles.default_on()
var fog: bool = FogSetting.default_on()
var environment_interaction: bool = EnvironmentInteraction.default_on()
## How far the shadows and the mist have come in (0 to 1; `_fade_layers`). Read only.
var _shadows_share: float = 0.0
var _mist_share: float = 0.0
## How much the effects cost (`set_effects_quality`). Read only.
var quality: EffectsQualityScript = EffectsQualityScript.new()
## The mists' layers of billows drawn now: `quality.mist_billows`, or on the way to it after an eased
## change of row (`set_effects_quality`'s `eased`: Auto's), BILLOWS_EASE_SECONDS a layer. Read only.
var billows_shown: float = 3.0
## The first room's light where nothing lights it (`RoomBase.ambient`, from `room_entered`; P3b), kept
## for a light made later. Read only.
var ambient: float = 1.0
## Whether dark halls are drawn dim (the "Brighter dark halls" setting, `set_dark_halls_dim`): `ambient` is then
## the first room's own light still, and `ambient_now` what is drawn. Read only.
var dark_halls_dim: bool = DarkHallsSetting.DEFAULT_DIM
var _room: RoomBase = null
## The colour of the room's dark (`RoomBase.shade`; atmosphere A), kept with the ambient. Read only.
var shade: Color = Color.WHITE
## How light falls in the room (`RoomBase.light_fall`), kept with the ambient. Read only.
var soft_light: float = 0.0
## The hub's dark (`hub_dark.gd`, hub awakening HA5): while on, the light where nothing lights it is
## DARK_AMBIENT in DARK_SHADE, whatever the room's (`set_dark`). Read only.
var dark: bool = false
## How far a boss's night has fallen (`set_night`). Read only.
var night: float = 0.0
## The air's motes hushed (the hub's dark, and its reveal until it is done). Set by the dark.
var air_hushed: bool = false
## The lights the wizards carry at their staff tips (atmosphere A), written each frame while the
## light is on. Read only.
var carried_lights: CarriedLightsScript = CarriedLightsScript.new()
## The floor's looks that read the light (`read_floor`), handed to every light made.
var _floor_readers: Array[ShaderMaterial] = []
## What blocks the light (atmosphere C): the room's standing walls (from `room_built`) and the props
## that block light, handed to the spell light whenever they change while it is on. Read only.
var blockers: LightBlockersScript = LightBlockersScript.new()
## The bodies' shadows (atmosphere C; null with spell light off, or "Shadows" off once faded out),
## under every body. Read only.
var shadows: BodyShadowsScript = null
## The bodies whose picture is put away for a double (`BodyShadows.away`), handed to each shadows made; Feel's to set.
var drawn_away: Dictionary[int, bool] = {}:
	set(value):
		drawn_away = value
		if shadows != null:
			shadows.away = value
## The bodies near the views this frame (Feel's, gathered before `step`; null: every open body), which
## the blockers and the shadows walk instead of the whole table.
var near: NearBodiesScript = null
## The places near the views this frame (Feel's, `near_places.gd`; null: every place is near): the
## rooms' air walks only the near ones (`kind_air.gd`).
var near_places: NearPlacesScript = null

## The world's stirs (atmosphere E): the shots' wake and the blasts' push, worked out once a frame
## (`step_stirs`) for what takes notice of them: the room's lights (`spot_stirs`), the ground cover
## (Feel hands them to it) and the stirred motes (handed to the pool's material). Read only.
var stirs: StirsScript = StirsScript.new()
## The room's lights' duck and lean (atmosphere E), stepped while spell light is on. Read only.
var spot_stirs: SpotStirsScript = SpotStirsScript.new()
## The candles' flames, leaning from who passes and what flies by (Feel binds it to the events).
var flames: FlameLeanScript = FlameLeanScript.new()

## How far out of every view a room's mist is still stepped (world px): its lip and a frame's camera
## move, as UnseenRooms.REACH.
const MIST_STEP_REACH: float = 160.0
## The room's low floor mist (atmosphere F; null with spell light off, or "Fog" off once faded out),
## over the floor, the marks and the bodies' shadows and under every body. Read only.
var mist: MistScript = null
## The mists' half-resolution targets, a view each (made and freed with `mist`). Read only.
var mist_targets: MistTargetsScript = null
## The compute pipeline every mist's parting is worked out by on the GPU (`use_gpu`: made and freed
## with `mist` where `GpuCompute.available`; null: on the CPU), and whether it is wanted. Read only.
var parting_gpu: MistPartingGpuScript = null
var _gpu_wanted: bool = true

## The room's mist (`RoomBase.mist`, from `use_room`), the room laid's size, walls and holes (from
## `room_built`, read only when it names a mist), and the bodies' feet Feel hands over each frame
## (`hand_bodies`: the ground cover's), for a mist made later.
var _mist_data: RoomMist = null
var _room_size: Vector2 = Vector2.ZERO
var _room_walls: Array[Rect2] = []
var _room_holes: Array[Rect2] = []
var _room_at: Vector2 = Vector2.ZERO
## A biome's later rooms' mists (the owner, 2026-11-19: every room draws its own, at its place and
## mirroring): each one's node (made and freed with the first room's `mist`, by the same settings),
## and what it was laid with, by the same index. View only.
var room_mists: Array[MistScript] = []
## The later mists' rooms by square of the world (`RectBuckets`), so a frame asks only the mists a
## view's box may reach (the performance pass of 2026-12-13: a world of many biomes has a mist a room);
## worked out again when mists are made or freed (`_mists_made` counts them).
var _mist_buckets: RectBuckets = RectBuckets.new()
var _mist_buckets_for: int = -1
var _mists_made: int = 0
var _mist_found: PackedInt32Array = PackedInt32Array()
var _mist_near: PackedInt32Array = PackedInt32Array()
var _mist_listed: PackedByteArray = PackedByteArray()
## Where the per-frame effects' independent pieces run (the rooms' mists, the light's views): on the
## worker threads where the build has them, the web's among them (`feel_jobs.gd`; `Feel.set_effect_threads`).
var jobs: FeelJobsScript = FeelJobsScript.new()
## The fewest mists with cells open (`_mists_open`) in a frame that are parted on the threads (fewer on this one): a
## room's parting is about 0.05 ms, and handing a few to the workers cost more than it saved (measured
## 2026-11-22, `play_frames.gd`, 1p near: Feel 0.45 ms slower with two or three rooms' mists threaded; 2026-12-29, the web
## build: 0.15 ms of waiting a frame with four or more near and a body in one).
const MISTS_THREADED_FROM: int = 4
## The mists stepped this frame (`_step_mists`; the first `_mists_stepped`), and their piece, made once.
var _stepping: Array[MistScript] = []
var _mists_stepped: int = 0
var _part_mist: Callable = Callable()
var _later_data: Array[RoomMist] = []
var _later_size: PackedVector2Array = PackedVector2Array()
var _later_walls: Array[Array] = []
var _later_holes: Array[Array] = []
var _later_at: PackedVector2Array = PackedVector2Array()
## Each later room's mist node as made, by the same index (null: not made yet, or freed), and the
## laid rooms' count of worlds, so a mist waiting for its frame (`laid_looks`) of a world gone is not made.
var _later_made: Array[MistScript] = []
var _later_world: int = 0
## Each later room's mask worked out on a worker thread while its mist waits for its frame (null: none
## started, or taken): the mask is most of a mist's making (about 10 ms a room on the game's thread,
## a frame each over a start's first seconds: the crossing task of 2026-12-11).
var _later_masks: Array[MaskAhead] = []


## A later room's mist mask worked out beside the frames (`FeelJobs.start_beside`): it reads only its
## own copies and writes only `image` (`MistMask.build` makes an Image, no texture).
class MaskAhead:
	extends RefCounted
	var size: Vector2 = Vector2.ZERO
	var walls: Array[Rect2] = []
	var holes: Array[Rect2] = []
	var image: Image = null
	var task: int = -1

	func run() -> void:
		image = MistMaskScript.build(size, walls, holes, true)

	## True once its image is worked out, or taken (the task waited for: its id is the pool's no more).
	func is_ready() -> bool:
		return task < 0 or FeelJobsScript.is_done(task)

	## Its image, the task waited for (once).
	func take() -> Image:
		FeelJobsScript.wait(task)
		task = -1
		return image
## Where a later room's mist waits for its frame (Feel's `laid_looks.gd`; null: made as it is laid):
## a mist is a room's slow look (its mask), so a far room's is made over the frames after a start.
var laid_looks: LaidLooksScript = null
var _feet: PackedVector2Array = PackedVector2Array()
var _feet_count: int = 0
## The pool's material the stirs were last handed to, and their `version` then.
var _stirred_material: ShaderMaterial = null
var _stirred_version: int = -1
var _void_stirred_material: ShaderMaterial = null
var _void_stirred_version: int = -1
## No owners for a light's rows (the room's spots: nobody carries them).
var _no_owners: PackedInt32Array = PackedInt32Array()
## The ramp table the motes and the floor marks share: a surface's colours and a body's art, one
## row each, so a mote and the mark it leaves read the same colours.
var _ramp_table: RampTableScript = RampTableScript.new()
## What the world's things give off as their art (`source_motes.gd`, `MoteSource`: the hub's island
## edge, a prop's embers and glimmers; props W7), and the standing motes of its masks.
var source_motes: SourceMotesScript = SourceMotesScript.new(_ramp_table)
## What drifts in the room's air (`air_motes.gd`, `RoomBase.air`; atmosphere B), given off while
## motes are thrown, spell light is on (its dust is lit only: with no light it would be unseen) and
## "Dust in the air" is on.
var air: AirMotesScript = AirMotesScript.new(_ramp_table)
## What drifts in each room kind's air, over its own rooms alone (`kind_air.gd`, `RoomKind.air_motes`;
## connected biomes CB12b), given off as the room's air is, laid from the grid first each frame (Feel
## hands it its room hearing, `kind_air.pieces`).
var kind_air: KindAirScript = KindAirScript.new(_ramp_table)
## The light and the air of each place of a world whose rooms name different ones (`room_lights.gd`; Feel
## hands it its room hearing, `room_lights.pieces`): in place of `ambient`, `shade` and `air`, the first
## room's, where they differ.
var room_lights: RoomLightsScript = RoomLightsScript.new(_ramp_table)
## What moves slowly over the rooms' dark (atmosphere G, `RoomBase.slow_light`), in the light's pass.
var slow_lights: SlowLightsScript = SlowLightsScript.new()
var _no_slows: Array[SlowLight] = []
## The glow round the rooms' flames (atmosphere G), made and freed with the spell light. Null while off.
var lamp_halos: LampHalosScript = null
## The "Flashes" setting (Feel sets it, `Feel.flash_enabled`): off, the halos' light holds still.
var flashes: bool = true
## Bodies drawn brighter than a dark room leaves them (`body_lift.gd`).
var body_lift: BodyLiftScript = BodyLiftScript.new()
## What drifts in the void between a biome's slabs (the owner, 2026-11-19: the void is black "with
## some motes emitted"): `VOID_AIR`'s sparse motes (not lit only: the void has no light), given off
## over the view outside every place of the grid and over the dark of the unvisited rooms (an unseen
## room is the void, the owner, 2026-11-21: `void_covers`), into `void_pool`, within VOID_SHARE of
## the motes' ring, under the motes' and the "Dust in the air" switches (the light need not be on); nothing outside a biome.
var void_air: AirMotesScript = AirMotesScript.new(_ramp_table)
## Where a laid piece shows the void inside its own rectangle, off its slab (void_edges.gd; the
## owner, 2026-11-23): the void's motes are given off there too. Each piece is told as it is laid
## (`_on_room_built`).
var void_edges: VoidEdgesScript = VoidEdgesScript.new()
## The same void's motes over the world the equal split's blank quarter shows (the owner,
## 2026-11-20; `set_void_blank`, the split screen's void view, past the biome's corner), so the blank
## shows the void as it drifts between the slabs.
var void_blank_air: AirMotesScript = AirMotesScript.new(_ramp_table)
## The world rect the void view shows (empty: none), and the void view itself (its viewport; null: none).
var _void_blank: Rect2 = Rect2()
var _void_viewport: Viewport = null
var _standing: PlacedMotesScript = null
## The room's surface colours (`RoomBase.surface_colors`, from `room_entered`; empty for none),
## and their source in the ramp table (-1 for none).
var _surface_colors: PackedColorArray = PackedColorArray()
var _surface_source: int = -1
## The mote kinds the room's walls shed (`RoomBase.surface_kinds`, empty: every surface kind), and
## their indices in the pool (`_take_surface_kinds`).
var _surface_ids: Array[StringName] = []
var _surface_kinds: PackedInt32Array = PackedInt32Array()
## The colours of each body art read so far (texture -> colours), and the pixels of each frame of
## one ([texture, frame rect] -> PackedVector2Array; `break_body`).
var _art_colors: Dictionary = {}
var _art_pixels: Dictionary = {}
## The art and the place of the last body broken (`broken_from`, `broken_at`; for tests).
var _broken_from: Texture2D = null
var _broken_at: Vector2 = Vector2.INF
## The room the marks were last fitted to (`room_entered`), to fit a layer made later.
var _mark_room: StringName = &""
## The walls' image of that room's laying (`RoomGrid.wall_image`, read at `room_entered`; null: none),
## kept to fit a layer made later.
var _mark_walls: Image = null
## The walls of every piece of the world built so far (a biome's pieces, each at its place; a row
## run's one room): what the light is blocked by (`_on_room_built`).
var _world_walls: Array[Rect2] = []
## Feel's clock at the last step.
var _clock: float = 0.0
## Its dice's seed: the same every run, so what it draws is the same picture every time a run is
## played (a new generator starts at a random seed; screenshots compare runs byte for byte); each
## one made takes it with its count (`FeelDice.made`).
const DICE_SEED: int = 0x5EC7
var _rng: RandomNumberGenerator = FeelDice.made(DICE_SEED)
## A hit framed by Feel (`begin_hit` to `end_hit`; false: none), and whether it sprays: every
## write of the hits' class inside it follows that one roll, so a hit sprays whole or not at all.
var _hit_held: bool = false
var _hit_on: bool = false


func _init() -> void:
	_part_mist = _part_mist_of


func _ready() -> void:
	void_air.use(VOID_AIR)
	void_blank_air.use(VOID_AIR)
	ShaderWarmupScript.want(MotesScript.SHADER, ShaderWarmupScript.BATCH)
	ShaderWarmupScript.want(SpellLightScript.APPLY_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(SpellLightScript.LightTargetsScript.FACTOR_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(SpellLightScript.WarpLensScript.SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(BodyShadowsScript.SHADER, ShaderWarmupScript.BATCH)
	ShaderWarmupScript.want(MistScript.SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(MistScript.DENSITY_SHADER, ShaderWarmupScript.RECT)
	_make_motes(mote_cap)
	barriers = BarriersScript.new(MOTE_Z)
	barriers.name = "Barriers"
	add_child(barriers)
	_standing = PlacedMotesScript.new(MOTE_Z, "StandingMotes")
	add_child(_standing)
	hole_looks = HoleLooksScript.new()
	add_child(hole_looks)
	big_shot_bursts = BigShotBurstsScript.new()
	add_child(big_shot_bursts)
	shatter_looks = ShatterLooksScript.new()
	add_child(shatter_looks)
	wind_spirals = WindSpiralsScript.new()
	wind_spirals.spells = spells
	add_child(wind_spirals)
	plumes = PlumesScript.new(PLUME_Z)
	plumes.use_kinds(_plume_kinds())
	add_child(plumes)
	source_motes.plumes = plumes
	source_motes.watch(get_tree())
	ShaderWarmupScript.want(MarksScript.SHADER, ShaderWarmupScript.BATCH)
	set_floor_marks(floor_marks)
	if events == null:
		return
	ViewLater.hear(events.mote_cap_changed, set_mote_cap)
	ViewLater.hear(events.mote_density_changed, set_mote_density)
	ViewLater.hear(events.tailless_motes_changed, set_tailless_motes)
	ViewLater.hear(events.spell_light_changed, set_spell_light)
	ViewLater.hear(events.shadows_changed, set_shadows)
	ViewLater.hear(events.ambient_particles_changed, set_ambient_particles)
	ViewLater.hear(events.fog_changed, set_fog)
	ViewLater.hear(events.environment_interaction_changed, set_environment_interaction)
	ViewLater.hear(events.room_entered, _on_room_entered)
	ViewLater.hear(events.room_entered, _fit_marks)
	ViewLater.hear(events.run_restored, _on_run_restored)
	ViewLater.hear(events.room_built, _on_room_built)
	ViewLater.hear(events.floor_marks_changed, set_floor_marks)
	ViewLater.hear_sent(events.projectile_impact, _on_impact, _wall_moment)
	ViewLater.hear(events.walls_struck, _on_walls_struck)


## The projectile manager and the spell runtime are known (Feel finds them after its children are
## made): spell light can be made now.
func attach(manager: ProjectileManagerScript, runtime: Object = null) -> void:
	if projectiles != null and projectiles != manager and projectiles.still_shots_drawn.is_connected(_on_still_shots_drawn):
		projectiles.still_shots_drawn.disconnect(_on_still_shots_drawn)
	projectiles = manager
	spells = runtime
	_make_light(spell_light)
	_watch_still_bodies()
	if manager != null and not manager.still_shots_drawn.is_connected(_on_still_shots_drawn):
		manager.still_shots_drawn.connect(_on_still_shots_drawn)


## A shot or a beam struck a wall (no target): a card's still shots there part their streams for
## a moment (`still_motes.gd`, the wall's stream), from the simulation's time `time` as it struck.
## The projectile manager's own are heard together (`_on_walls_struck`).
func _on_impact(_caster: int, _target: Variant, position: Vector2, _direction: Vector2, time: float) -> void:
	still_motes.struck(position, time)


## Each wall struck in a tick (`walls_struck`): as `_on_impact`.
func _on_walls_struck(points: PackedVector2Array, times: PackedFloat32Array) -> void:
	for n in points.size():
		still_motes.struck(points[n], times[n])


## The moment of a `projectile_impact` (`ViewLater.hear_at`): the simulation's time as it is sent.
## One on a body is not the walls': left (null).
func _wall_moment(args: Array) -> Variant:
	if args[1] != null:
		return null
	return [projectiles.sim_time if projectiles != null else 0.0]


## A watched card body's still shots were drawn: they give off their motes (`still_motes.gd`).
func _on_still_shots_drawn(view: StillShotView) -> void:
	still_motes.give_off(view, pool if motes_on() else null)
	ground_glow.see(view)
	if plumes != null:
		plumes.see(view)
	if hole_looks != null:
		hole_looks.see(view)


## The still cards' bodies watched (`still_motes.gd`), by the bodies the manager's view knows now:
## as the manager is known, and again in the frame that finds the view's batches grown (`step`: a
## card body numbered since, in a step or outside; a body keeps its number). Asked of the view each
## frame, where it heard the manager's `batches_grown` as a body was numbered (perf plan T4-10f).
func _watch_still_bodies() -> void:
	var shots: ShotView = projectiles.shot_view if projectiles != null else null
	_batches_watched = shots.batch_count() if shots != null else 0
	still_motes.attach(shots, spells as SpellRuntime)
	ground_glow.attach(shots, spells as SpellRuntime)
	if hole_looks != null:
		hole_looks.attach(shots, spells as SpellRuntime)
	if plumes != null:
		plumes.attach(shots, spells as SpellRuntime)


## Once a frame, at Feel's clock `now`, before anything reads them: the world's stirs (atmosphere E)
## stepped with the shots' births the projectile manager drew last and the view `view` (the
## camera's picture; empty: the viewport's).
func step_stirs(now: float, view: Rect2 = Rect2()) -> void:
	# What the shots' drawing made is read off the manager's view (perf plan T4-10f).
	var births: PackedFloat32Array = projectiles.shot_view.spark_births if projectiles != null else PackedFloat32Array()
	var count: int = projectiles.shot_view.spark_birth_count() if projectiles != null else 0
	stirs.step(now, births, count, view if view.has_area() else view_rect())


## A blast at `at` of `radius` px at Feel's clock `now` (an explosion's part): the world's stirs push
## out from it (atmosphere E).
func blast(at: Vector2, radius: float, now: float) -> void:
	stirs.blast(at, radius, now)


## The room's lights within `reach` px of `at` burn low by `amount` (0 to 1) this frame (a boss waking).
func hush(at: Vector2, reach: float, amount: float) -> void:
	stirs.hush_at = at
	stirs.hush_reach = reach
	stirs.hush = amount


## Once a frame, at Feel's clock `now`: the trails' particles thrown, the streams', the world's mote sources' and Feel's own
## drawings' given off, the barriers' shells drawn where their actors are (`table`, the actor
## table), then the motes and the marks stepped.
func step(now: float, table: ActorsScript = null) -> void:
	var delta: float = clampf(now - _clock, 0.0, 0.25)
	_clock = now
	_fade_layers(delta)
	_ease_billows(delta)
	cards.new_frame()
	if projectiles != null and projectiles.shot_view.batch_count() != _batches_watched:
		_watch_still_bodies()
	_trail_motes()
	streams.step(now, projectiles.shot_view if projectiles != null else null, births, motes_on())
	# A jet throws through the motes player, so it pours only while motes are thrown.
	if motes_on():
		jets.step(now)
	else:
		jets.clear()
	_drawn_motes()
	# Each view's own part of the world (the performance pass, 2026-11-20): split, what gives off near
	# what is seen, and the shadows, work by each view's box, not by one box round them all.
	var seen: ViewBoxesScript = view_boxes()
	source_motes.give_off_in(now, pool if motes_on() else null, seen, _standing)
	var air_pool: MotesScript = pool if motes_on() and light != null and ambient_particles and not air_hushed else null
	var air_share: float = AirMotesScript.RING_SHARE * quality.air_share
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	_lay_rooms(grid)
	var air_bounds: Rect2 = projectiles.shot_view.bounds() if projectiles != null else Rect2()
	if room_lights.airs.is_empty():
		air.give_off_in(now, air_pool, seen, air_bounds, air_share)
	else:
		air.rest(now)
		room_lights.give_off_in(now, air_pool, seen, air_bounds, air_share)
	kind_air.lay(grid)
	kind_air.give_off_in(now, air_pool, seen, quality.air_share, near_places)
	_give_off_void(now, seen)
	if barriers != null:
		barriers.step(now, pool if motes_on() else null, table, projectiles)
	if big_shot_bursts != null:
		big_shot_bursts.step(now, projectiles)
	if shatter_looks != null:
		shatter_looks.step(now, projectiles)
	if hole_looks != null:
		hole_looks.step(now, light, quality.hole_warps, pool if motes_on() else null, quality.hole_motes, projectiles.shot_view.draws() if projectiles != null else -1)
	if wind_spirals != null:
		wind_spirals.step(now, pool if motes_on() else null, quality.hole_motes)
	if plumes != null:
		plumes.share = plume_share()
		plumes.seen = seen
		plumes.step(now)
	if pool != null:
		var drawn: ShaderMaterial = pool.draw_material()
		if drawn != _stirred_material or stirs.version != _stirred_version:
			_stirred_material = drawn
			_stirred_version = stirs.version
			stirs.hand_to(drawn)
		# In a biome each room's motes are drawn by chunks of its own (the performance pass).
		pool.use_places(projectiles.grid() if projectiles != null else null)
		pool.step(now)
	if void_pool != null:
		var void_drawn: ShaderMaterial = void_pool.draw_material()
		if void_drawn != _void_stirred_material or stirs.version != _void_stirred_version:
			_void_stirred_material = void_drawn
			_void_stirred_version = stirs.version
			stirs.hand_to(void_drawn)
		void_pool.use_places(projectiles.grid() if projectiles != null else null)
		void_pool.step(now)
	if marks != null:
		marks.step(now)
	flames.step(table.view if table != null else null, near, stirs, seen, now)
	if light != null:
		light.step_cues(now)
		carried_lights.step(table, now)
		glow.lights.flashes = flashes
		glow.dark_place = RoomLightsScript.glow_in(DARK_AMBIENT, 1.0) if dark else Vector2(-1.0, 0.0)
		glow.step(now, delta, projectiles, table.view if table != null else null, near, seen)
		light.light_carried(carried_lights.rows, glow.uncover(carried_lights))
		ground_glow.step(delta, projectiles.shot_view.draws() if projectiles != null else -1)
		light.light_ground(ground_glow.rows, ground_glow.count)
		# With "Shadows" off the light is handed no blockers (`set_shadows`) and none are read.
		if shadows != null and blockers.step(table, now, near):
			light.set_blockers(blockers.boxes, blockers.bodies, blockers.count)
		spot_stirs.step(light, stirs, now)
		lamp_halos.step(light, spot_stirs.stirred, flashes, now)
		slow_lights.step(light, now)
	if shadows != null:
		shadows.begin_lights()
		shadows.add_lights(light.spot_rows(), light.spot_count(), SpellLightScript.SPOT_ROW_STRENGTH, _no_owners)
		shadows.add_lights(carried_lights.rows, carried_lights.count, SpellLightScript.SPOT_ROW_STRENGTH, carried_lights.owners)
		shadows.step_in(table, now, seen, blockers, near)
	_step_mists(now, seen)
	_free_faded()


## The mists near a view (`_mist_seen`) stepped at Feel's clock `now`: each one's clock and stirs
## handed over here, then each room's parting worked out (on a thread of its own once enough have work:
## `jobs`; a mist's grid is its own), then the pictures handed to their textures here, in the order the mists were made
## (a far room's waits for its frame: `laid_looks`).
func _step_mists(now: float, seen: ViewBoxesScript) -> void:
	_mists_stepped = 0
	if mist != null and _mist_seen(mist, seen):
		_add_stepped(mist)
	if seen == null or seen.is_empty():
		for later: MistScript in room_mists:
			_add_stepped(later)
	else:
		var near: int = _mists_near(seen)
		for at in near:
			var later: MistScript = room_mists[_mist_near[at]]
			if _mist_seen(later, seen):
				_add_stepped(later)
	for k in _mists_stepped:
		_stepping[k].begin_step(now, stirs.version, stirs.hand_to)
	# On the GPU a mist's part is only picking the feet near its room: not worth a thread.
	if parting_gpu == null and _mists_open() >= MISTS_THREADED_FROM:
		jobs.run(_part_mist, _mists_stepped)
	else:
		for k in _mists_stepped:
			_part_mist_of(k)
	for k in _mists_stepped:
		_stepping[k].end_step()
		_stepping[k] = null
	if parting_gpu != null:
		parting_gpu.flush()


## How many of the mists stepped have work in them: cells parted or closing again. Of the others each
## is a look at the feet near its room, far less than handing it to a thread and waiting.
func _mists_open() -> int:
	var open: int = 0
	for k in _mists_stepped:
		open += int(_stepping[k].parting.live_cells() > 0)
	return open


## The later mists whose rooms the boxes of `seen` (grown by MIST_STEP_REACH) may meet, by their
## index in `room_mists`, into `_mist_near` lowest first (the order they were made); how many. Asks
## the squares the boxes touch, never every mist.
func _mists_near(seen: ViewBoxesScript) -> int:
	if _mist_buckets_for != _mists_made:
		_mist_buckets_for = _mists_made
		var rects: Array[Rect2] = []
		rects.resize(room_mists.size())
		for at in room_mists.size():
			rects[at] = Rect2(room_mists[at].room_origin, room_mists[at].room_size)
		_mist_buckets.build(rects)
		_mist_listed.resize(room_mists.size())
		_mist_listed.fill(0)
		_mist_near.resize(room_mists.size())
	var count: int = 0
	for k in seen.count:
		if not seen.boxes[k].has_area():
			continue
		var found: int = _mist_buckets.find(seen.boxes[k].grow(MIST_STEP_REACH), _mist_found)
		for n in found:
			var at: int = _mist_found[n]
			if _mist_listed[at] == 0:
				_mist_listed[at] = 1
				_mist_near[count] = at
				count += 1
	for n in count:
		_mist_listed[_mist_near[n]] = 0
	RectBuckets.sort_first(_mist_near, count)
	return count


func _add_stepped(drawn: MistScript) -> void:
	if _mists_stepped == _stepping.size():
		_stepping.resize(_mists_stepped * 2 + 4)
	_stepping[_mists_stepped] = drawn
	_mists_stepped += 1


## The mist `k` stepped this frame parted round the bodies' feet (`FeelJobs.run`'s piece).
func _part_mist_of(k: int) -> void:
	_stepping[k].part_step(_feet, _feet_count)


## Whether `drawn`'s room is near a view (within MIST_STEP_REACH of `seen`'s boxes; none known: yes): a
## mist out of every view is not stepped (#900's measure: a biome's mists stepped every frame cost
## about 0.4 ms native). Stepped again as it nears a view, its clock and the stirs are handed anew and
## its parting moves on by at most a step's worth (MistParting clamps the time), before it shows.
static func _mist_seen(drawn: MistScript, seen: ViewBoxesScript) -> bool:
	return seen == null or seen.is_empty() or seen.intersects(Rect2(drawn.room_origin, drawn.room_size), MIST_STEP_REACH)


## The bodies' feet that part the mist this frame (atmosphere F): the first `count` of `feet` (world
## px; Feel hands the ground cover's, `Cover.bodies`, the bodies nearest the camera's middle). Copied
## into the spectacle's own buffer (grown when more come, never shrunk), so whoever handed them may
## write theirs again before the next `step` reads them.
func hand_bodies(feet: PackedVector2Array, count: int) -> void:
	_feet_count = clampi(count, 0, feet.size())
	if _feet.size() < _feet_count:
		_feet.resize(_feet_count)
	for k in _feet_count:
		_feet[k] = feet[k]


## The barrier on `actor` changed (combat's `barrier_changed`; `ramp` the actor's): its shell, in
## the colours of the spell with `tag` (its tint and looks; a plain Shield's are its caster's).
func barrier_changed(actor: int, charges: int, seconds: float, tag: int, way: Vector2, radius: float, ramp: int) -> void:
	if barriers == null:
		return
	var core: Color = Color.WHITE
	var look: int = 0
	# The spell by its tag, asked of the runtime's view (core/spells/spells_view.gd).
	var seen: Object = SpellsView.seen_of(spells)
	if seen != null and tag != 0 and seen.has_method(&"profile"):
		var spell: Variant = seen.call(&"profile", tag)
		if spell is CompiledSpell:
			core = (spell as CompiledSpell).tint
			look = (spell as CompiledSpell).look
	barriers.change(actor, charges, seconds, way, radius, MotesScript.spell_source(ramp, look), core, pool if motes_on() else null)


## A shot's shield blocked another (`shot_blocked` naming the shielded `shot`) at `at`: its shell
## loses that charge's share.
## `seq` and `left` are the shielded shot's `seq` and the shield charges it had left as the event
## was sent (its slot may be another shot's by the time a kept call shows it).
func shot_blocked(shot: int, at: Vector2, seq: int, left: int) -> void:
	if barriers != null:
		barriers.shot_blocked(shot, at, seq, left, pool if motes_on() else null)


## The cue parts the spectacle plays (`CueBase.PART_TYPES`), for Feel's table: part type -> a
## Callable taking the part and the cue's `CueContext`.
func cue_parts() -> Dictionary:
	return {&"motes": [play_motes_part, prepare_motes_part, motes_need_spray], &"mark": [play_mark_part], &"light": [play_light_part], &"stream": [play_stream_part, prepare_stream_part], &"plume": [play_plume_part]}


## Whether the motes part `part` shows only for a hit whose motes spray (an `often` part, a hit's
## sparks: `play_motes_part`), for Feel's `add_cue_part`. Not a jet (`for`), which `play_motes_part`
## starts whatever the hit (no cue has an `often` jet today).
static func motes_need_spray(part: MotesPart) -> bool:
	return part.often and not part.pours()


## Whether the hit framed now (`begin_hit`, `hold_hit`) is one whose motes do not spray: its `often`
## parts show nothing. False with no hit framed (a part then rolls a hit of its own).
func hit_unsprayed() -> bool:
	return _hit_held and not _hit_on


# --- Where motes come from (Feel calls these, in the order it draws) ------------------------

## Whether motes are thrown now: there is a pool and particles are on.
func motes_on() -> bool:
	return pool != null and particles_enabled


## The group a hit of the actor `caster` with the tag `tag` is shared in (`hit_shares.gd`): the
## spell's caster's staff (the projectile manager's `group_of`), the caster's first staff for a hit
## of no spell, OTHER for a hit of no one's.
static func hit_group(caster: int, tag: int) -> int:
	if tag >= SpellTag.FLAG and tag < SpellTag.LIMIT:
		# `group_of(SpellTag.caster_of(tag), tag)` written out: hundreds of hits a frame ask it.
		return ((tag >> SpellTag.CASTER_SHIFT) & SpellTag.CASTER_MASK) * ProjectileManagerScript.GROUP_STAFFS + ((tag >> SpellTag.STAFF_SHIFT) & 3)
	if caster >= 0 and caster < ActorsScript.ACTORS:
		return ProjectileManagerScript.group_of(caster, tag)
	return HitSharesScript.OTHER


## A hit of `caster`'s shot tagged `tag` begins (Feel frames a shot's impact with this and
## `end_hit`): it rolls its staff's share once (`Motes.open_hit`), and every hit write until
## `end_hit` follows it. Returns whether it sprays (Feel keeps it for the hit's damage, `hold_hit`).
func begin_hit(caster: int, tag: int) -> bool:
	return begin_hit_of(hit_group(caster, tag))


## `begin_hit` for a hit whose staff's group is known (`hit_group`: Feel works it out once a hit,
## for its body's looks too).
func begin_hit_of(group: int) -> bool:
	if _hit_held:
		end_hit()
	_hit_held = true
	_hit_on = pool != null and particles_enabled and pool.open_hit(group)
	return _hit_on


## More of a hit already rolled (`begin_hit` returned `shown`): its body's spray, played by the
## damage that follows its impact, until `end_hit`. Its rows are the hit's.
func hold_hit(caster: int, tag: int, shown: bool) -> void:
	if _hit_held:
		end_hit()
	_hit_held = true
	_hit_on = shown and pool != null and particles_enabled
	if _hit_on:
		pool.hold_hit(hit_group(caster, tag))


## The hit framed by `begin_hit` or `hold_hit` is done.
func end_hit() -> void:
	if not _hit_held:
		return
	_hit_held = false
	if _hit_on:
		_hit_on = false
		pool.close_hit()


## A write of the hits' class (a shed, an `often` part, a status's motes) writes by the framing
## hit's roll (`_hit_on` while `_hit_held`), else by a roll of its own, of `caster`'s spell tagged
## `tag`, closed by `pool.close_hit` after its writes (written out at each: hundreds a frame).
func _open_hit(caster: int, tag: int) -> bool:
	return pool.open_hit(hit_group(caster, tag))


## A shot (of the tag `tag`) hit a body at `at`: its cards' motes (`look`, its `core` colour, in
## `ramp`) back along `away`, `share` of their count, if its hit sprays (`begin_hit`).
func shed_hit(at: Vector2, away: Vector2, core: Color, ramp: int, look: int, share: float, tag: int = 0) -> void:
	if pool == null or not particles_enabled or not (_hit_on if _hit_held else _open_hit(ActorsScript.NONE, tag)):
		return
	pool.shed_kinds(cards.motes_of(tag, look), at, away, core, ramp, look, share)
	if not _hit_held:
		pool.close_hit()


## A shot of an actor of `ramp` ended on a wall at `at`: its cards' motes in its own ramp (its
## `look`, `core` and `tag`: the projectile manager's `impact_look`, `impact_core` and `impact_tag`
## as the impact was sent) and the wall's surface motes (the room's, `surface_kinds`) in the room's
## colours, thrown along `away` (back off the wall).
func shed_on_wall(ramp: int, at: Vector2, away: Vector2, look: int, core: Color, tag: int) -> void:
	if pool == null or not particles_enabled:
		return
	if not (_hit_on if _hit_held else _open_hit(ActorsScript.NONE, tag)):
		return
	pool.shed_kinds(cards.motes_of(tag, look), at, away, core, ramp, look)
	if _surface_source >= 0:
		for k in _surface_kinds:
			pool.throw(k, at, away, _surface_source, Color.WHITE)
	if not _hit_held:
		pool.close_hit()


## The mote kinds the room's walls shed: its `surface_kinds`, or every surface kind (read it,
## never change it).
func surface_kinds() -> PackedInt32Array:
	return _surface_kinds


## A body breaking into motes (S3: a death, in place of the white-hot copy that fell apart pixel by
## pixel): about `share` of the pixels of the art `sprite` shows (times the area of `to_world`'s
## scale, at most `most`), each a mote of the surface kind `kind` (a body is a surface that broke)
## in its art's colours, from where that pixel was (`to_world`: the sprite's world transform, at its
## rest scale), falling to the body's feet, flung out from its middle at `speed` (px/s, slowest and
## fastest) and `up`.
func break_body(sprite: Sprite2D, to_world: Transform2D, kind: StringName, share: float, most: int, speed: Vector2, up: Vector2) -> void:
	if not note_break(sprite, to_world, share):
		return
	break_art(sprite.texture, ArtPixels.frame_of(sprite), sprite.offset, sprite.centered, sprite.flip_h, body_source(sprite), to_world, kind, share, most, speed, up)


## `sprite` breaks at `to_world` (`break_body`'s first half, read while the body is there): told
## for the tests (`broken_from`, `broken_at`); true when it gives off motes (`break_art`, which may
## come later, from what was read now: perf plan H3d2).
func note_break(sprite: Sprite2D, to_world: Transform2D, share: float) -> bool:
	if sprite == null or sprite.texture == null:
		return false
	_broken_from = sprite.texture
	_broken_at = to_world.origin
	return pool != null and particles_enabled and share > 0.0


## `break_body`'s motes from what was read of the body's sprite (`note_break`): the frame `rect` of
## `texture`, drawn at `offset` (`centered`, `flip_h`) by `to_world`, in the colours of `source`.
func break_art(texture: Texture2D, rect: Rect2i, offset: Vector2, centered: bool, flip_h: bool, source: int, to_world: Transform2D, kind: StringName, share: float, most: int, speed: Vector2, up: Vector2) -> void:
	if pool == null:
		return
	var k: int = pool.kind_index(kind)
	if source < 0 or k < 0:
		return
	var key: Array = [texture, rect]
	var pixels: Variant = _art_pixels.get(key)
	if pixels == null:
		pixels = ArtPixels.pixels_of(texture, rect)
		_art_pixels[key] = pixels
	var art: PackedVector2Array = pixels as PackedVector2Array
	if art.is_empty():
		return
	var scale: Vector2 = to_world.get_scale().abs()
	var want: int = clampi(roundi(float(art.size()) * share * scale.x * scale.y), 1, most)
	var step: float = float(art.size()) / float(want)
	var size: Vector2 = Vector2(rect.size)
	var corner: Vector2 = offset - (size * 0.5 if centered else Vector2.ZERO)
	var points := PackedVector2Array()
	points.resize(want)
	var feet: float = -INF
	for i in want:
		var p: Vector2 = art[mini(floori((float(i) + 0.5) * step), art.size() - 1)]
		if flip_h:
			p.x = size.x - 1.0 - p.x
		var world: Vector2 = to_world * (corner + p + Vector2(0.5, 0.5))
		points[i] = world
		feet = maxf(feet, world.y)
	pool.crumble(k, points, feet, to_world * (corner + size * 0.5), speed, 360.0, up, source, Color.WHITE)


## The art the last body broken was drawn with, and where its sprite was (for tests).
func broken_from() -> Texture2D:
	return _broken_from


func broken_at() -> Vector2:
	return _broken_at


## The ramp table's source for the colours of a body's art (the `sprite` it shows, read once per
## texture; `ArtPixels.colours_of`), -1 when it has none (the room's walls' then), or with
## neither motes nor floor marks to show it.
func body_source(sprite: Sprite2D) -> int:
	if pool == null and marks == null:
		return -1
	if sprite == null or sprite.texture == null:
		return -1
	var colours: Variant = _art_colors.get(sprite.texture)
	if colours == null:
		colours = ArtPixels.colours_of(sprite.texture, ArtPixels.frame_of(sprite))
		_art_colors[sprite.texture] = colours
	return _ramp_table.source(colours as PackedColorArray)


## The shots' trail particles as motes (spell spectacle P1d): the projectile manager hands them out
## while there are motes (`ShotView.spark_motes`: this machine's switch, on the manager's view, which
## the drawing reads and no step does), and they are thrown before the motes step. With
## `particles_enabled` off (the stress benchmark's "no particles") the trails stay without their
## particle slots and none are thrown: no trail particles at all, not the shader's instead.
func _trail_motes() -> void:
	if projectiles == null:
		return
	var on: bool = pool != null
	var shots: ShotView = projectiles.shot_view
	if shots.spark_motes != on:
		shots.spark_motes = on
	if not on:
		return
	# The tails laid as motes (S5 step 4) take rows of their own: the most the manager lays a frame,
	# kept from the frame's hits and moments (`tail_rows`) and handed to the births here, so a lone
	# Fireball's tail is never cut by a Storm's hits.
	var tails: int = shots.tail_rows()
	var rows: int = TaillessMotes.frame_rows_of(tailless_motes) + tails
	if pool.frame_rows != rows:
		pool.frame_rows = rows
	pool.tail_rows = tails
	pool.open_tail_rows()
	var births: int = shots.spark_birth_count()
	if particles_enabled and births > 0:
		pool.give_off(shots.spark_births, births)


## What Feel's own drawings gave off this frame (`births`), thrown like the trails' and forgotten.
func _drawn_motes() -> void:
	if births.count > 0 and motes_on():
		pool.give_off(births.rows, births.count)
	births.clear()


## A status's motes (spell spectacle 2, S6 item 11): `count` motes of the kinds status `status` names (`MoteKind.statuses`; ART2), else the element card `card`'s
## kinds (those that name it, else those of its look layer `layer`), each from a random point of
## an oval `reach` pixels round `at` (a character), drifting out STATUS_DRIFT pixels and a little
## up (STATUS_UP of its kind's own), cooling from the exact colour `core`. One of many a frame: a
## hit of the statuses' own group (`hit_shares.gd`), so it leaves the moments' rows alone and
## never takes a staff's share.
func status_motes(card: StringName, layer: int, at: Vector2, reach: float, core: Color, count: int, status: StringName = &"") -> void:
	if count <= 0 or not motes_on() or not at.is_finite():
		return
	# The status's own kinds (a burn's smoke, specks and cinders), else its card's, else its layer's.
	var found: PackedInt32Array = pool.kinds_of_status(status) if status != &"" else PackedInt32Array()
	if found.is_empty():
		found = pool.kinds_of_card(card)
	if found.is_empty():
		found = pool.kinds_of_layer(layer)
	if found.is_empty() or not (_hit_on if _hit_held else pool.open_hit(HitSharesScript.STATUSES)):
		return
	var source: int = MotesScript.spell_source(0, MotesScript.LOOK_EXACT)
	for n in count:
		var k: int = found[0] if found.size() == 1 else found[_rng.randi_range(0, found.size() - 1)]
		var angle: float = _rng.randf() * TAU
		var out: Vector2 = Vector2(cos(angle), sin(angle))
		var from: Vector2 = at + Vector2(out.x, out.y * STATUS_FLAT) * reach * (0.5 + 0.5 * _rng.randf())
		pool.throw_part(k, from, out, source, core, 1, STATUS_DRIFT, -1.0, STATUS_UP, false, true)
	if not _hit_held:
		pool.close_hit()


## A mote of dust falls to the floor at `at` from `high` px over it.
func drop_dust(at: Vector2, high: float) -> void:
	var kind: int = pool.kind_index(FALLING_DUST) if motes_on() else -1
	if kind >= 0:
		pool.burst(kind, at - Vector2(0.0, high), Vector2.ZERO, 1, Vector2(1.0, 7.0), 360.0, DUST_FALLS, DUST_LIFE, MotesScript.spell_source(0, MotesScript.LOOK_EXACT), DUST_COLOUR, high)


# --- Cue parts -------------------------------------------------------------------------------

## A cue's `motes` part (`CueBase`) played with `cue`: the kinds it names thrown as it says, the
## cue's size times its `reach` out (or its `radius`), in its exact `color` or the cue's own, else in
## the cue's ramp with its tint and the cards of its look (in the caster's ramp alone when `bare`);
## its count and reach times the cue's power. One of many a frame (`often`, a hit's sparks, S6 2; and
## any with a `share`, a shot's end) is a hit (`hit_shares.gd`: its cue's caster's staff's share, or
## the hit Feel framed with `begin_hit`), skipped before its kinds are looked up when it does not
## spray; one with a `share` throws each kind its own count times the share (and the power), split
## between the kinds, as they shed.
func play_motes_part(part: MotesPart, cue: CueContextScript) -> void:
	if pool == null or not particles_enabled:
		return
	if part.pours():
		# A jet (`for`, or `lasts_size`: the cue's size in seconds): its count poured over its
		# seconds (`jets.gd`).
		jets.start(part, cue, _clock)
		return
	if not part.often:
		_play_motes_part(part, cue)
		return
	if not (_hit_on if _hit_held else _open_hit(cue.caster, cue.tag)):
		return
	_play_motes_part(part, cue)
	if not _hit_held:
		pool.close_hit()


func _play_motes_part(part: MotesPart, cue: CueContextScript) -> void:
	var way: Vector2 = cue.aim
	var turn: StringName = part.way
	if turn != &"aim":
		if turn == &"back":
			way = -way
		elif turn == &"right":
			way = Vector2.RIGHT
		elif turn == &"up":
			way = Vector2.UP
	var reach: float = part.radius
	if part.reach >= 0.0 and cue.size > 0.0:
		reach = cue.size * part.reach
	reach *= cue.power
	# In an exact colour (the part's, else the cue's own), or in the cue's ramp, tint and cards.
	# A bare part keeps to the caster's ramp even in a cue with a colour of its own, as a bare flash.
	var colour: Color = part.color if part.color.a > 0.0 else (Color(0.0, 0.0, 0.0, 0.0) if part.bare else cue.color)
	var exact: bool = colour.a > 0.0
	var spell: int = MotesScript.spell_source(cue.ramp, MotesScript.LOOK_EXACT if exact else cue.look)
	var core: Color = colour if exact else cue.tint
	# The cards whose infusions colour the part's spell-coloured motes (none in an exact colour, a
	# body's own or the bare ramp).
	var cards_look: int = 0 if exact or part.body or part.bare else cue.look
	if part.body and not exact:
		# The body's own colour (a death puff's sparks), in no one's ramp and without the cards.
		spell = MotesScript.spell_source(0, 0)
		core = cue.body if cue.body.a > 0.0 else Color.WHITE
	elif part.bare and not exact:
		# The caster's ramp without the cards (a cast's sparks, in the seat's colours).
		spell = MotesScript.spell_source(cue.ramp, 0)
		core = Color.WHITE
	var surface: int = cue.surface if cue.surface >= 0 else _surface_source
	var at: Vector2 = cue.at
	if part.place >= 0.0:
		# Where on the cue's line (`along`, S6 item 9).
		at += cue.aim * cue.size * part.place
	if part.below != 0.0:
		at.y += part.below
	# Thrown from all along the cue's line (`line`: a staff coming apart), else from its point.
	var line: Vector2 = cue.aim * cue.size if part.line else Vector2.ZERO
	var life: float = part.life
	var named: StringName = part.named
	if named != &"spell" and named != &"surface":
		# One kind by its id: looked up once a pool (the pool is made again when its cap changes),
		# with whether it is a surface kind and its own count.
		if part.pool_seen != pool:
			part.pool_seen = pool
			part.kind_at = pool.kind_index(named)
			if part.kind_at >= 0:
				part.kind_surface = pool.kinds()[part.kind_at].surface
				part.kind_count = pool.kinds()[part.kind_at].count
		if part.kind_at < 0:
			return
		var alone: bool = part.colours == &"surface" or (part.kind_surface and part.colours != &"spell" and not exact)
		var each: int
		if part.share >= 0.0:
			each = maxi(roundi(float(part.kind_count) * part.share * cue.count_times()), 1)
			pool.throw_part(part.kind_at, at, way, surface if alone else spell, Color.WHITE if alone else core, each, 0.0, part.spread, part.up, false, true, line, life, 0 if alone else cards_look, cue.height)
			return
		each = -1 if part.count < 0 and cue.count_times() == 1.0 else maxi(roundi(float(part.kind_count if part.count < 0 else part.count) * cue.count_times()), 1)
		if part.gather > 0.0 and cue.size > 0.0:
			_gather(part, cue, at, surface if alone else spell, Color.WHITE if alone else core, part.kind_count if each < 0 else each, life, 0 if alone else cards_look)
			return
		pool.throw_part(part.kind_at, at, way, surface if alone else spell, Color.WHITE if alone else core, each, reach, part.spread, part.up, part.ring, part.often, line, life, 0 if alone else cards_look, cue.height)
		return
	var kinds: PackedInt32Array = cards.motes_of(cue.tag, cue.look) if named == &"spell" else _surface_kinds
	var count: int = part.count
	var shed: bool = part.share >= 0.0
	var share: float = part.share * cue.count_times() / float(maxi(kinds.size(), 1))
	# What a surface sheds (the walls', or a room's own kinds) cools through the surface's colours,
	# as does a part whose `colours` say so; one whose `colours` are the spell's, through its ramp.
	var of_surface: bool = named == &"surface" or part.colours == &"surface"
	# A jet's frame share (`for`, jets.gd) is split exactly, the remainder turning round the kinds
	# from frame to frame, so a jet pours its count in all and no kind gets one it is not due.
	var jet: bool = part.pours() and count >= 0
	var n_kinds: int = maxi(kinds.size(), 1)
	var at_kind: int = 0
	for k in kinds:
		# A card's own surface kind (grit) cools through the walls' colours, unless in an exact one.
		var walls: bool = of_surface or (pool.kinds()[k].surface and part.colours != &"spell" and not exact)
		var source: int = surface if walls else spell
		if shed:
			pool.throw_part(k, at, way, source, Color.WHITE if walls else core, maxi(roundi(float(pool.kinds()[k].count) * share), 1), 0.0, part.spread, part.up, false, true, line, life, 0 if walls else cards_look, cue.height)
			continue
		# How many of this kind: its share of the part's count (else its own count), times the power.
		var each_share: float = float(pool.kinds()[k].count) if count < 0 else float(count) / float(kinds.size())
		var each: int = -1 if count < 0 and cue.count_times() == 1.0 else maxi(roundi(each_share * cue.count_times()), 1)
		if jet:
			each = jet_share(count, n_kinds, part.turn, at_kind)
			at_kind += 1
			if each == 0:
				continue
		pool.throw_part(k, at, way, source, Color.WHITE if walls else core, each, reach, part.spread, part.up, part.ring, part.often, line, life, 0 if walls else cards_look, cue.height)
	if jet:
		part.turn = posmod(part.turn + count, n_kinds)


## A `gather` part's `count` motes (`CueBase`): each from a point of the cloud `part.gather` wide
## round `at`, aimed at the end of the cue's line and thrown exactly as far (times its `reach`),
## so they come to a point there.
func _gather(part: MotesPart, cue: CueContextScript, at: Vector2, source: int, core: Color, count: int, life: float, look: int) -> void:
	var end: Vector2 = cue.at + cue.aim * cue.size
	var times: float = part.reach if part.reach >= 0.0 else 1.0
	for n in count:
		var from: Vector2 = at + Vector2.from_angle(_rng.randf() * TAU) * part.gather * sqrt(_rng.randf())
		var to_end: Vector2 = end - from
		if to_end.length_squared() < 1.0:
			continue
		pool.throw_part(part.kind_at, from, to_end, source, core, 1, to_end.length() * times * cue.power, 0.0, part.up, false, false, Vector2.ZERO, life, look)


## A jet's frame share of `count` for the kind `at` of `kinds` (jets.gd): an even split, the
## remainder going to the kinds from `turn` on, so turning `turn` on by the count each frame gives
## every kind its share in all and the shares add up to `count`.
static func jet_share(count: int, kinds: int, turn: int, at: int) -> int:
	return count / kinds + (1 if posmod(at - turn, kinds) < count % kinds else 0)


## A cue's `motes` part read into its typed fields once (`Feel.add_cue_part`'s `prepare`, S6 2: a
## hit's sparks are played hundreds of times a second).
func prepare_motes_part(part: Dictionary) -> MotesPart:
	var made := MotesPart.new()
	made.named = StringName(part.get("kind", "spell"))
	made.colours = StringName(part.get("colours", ""))
	made.count = int(part.get("count", -1))
	made.reach = float(part["reach"]) if part.has("reach") else -1.0
	made.radius = float(part.get("radius", 0.0))
	made.spread = float(part.get("spread", -1.0))
	made.up = float(part.get("up", 1.0))
	made.ring = bool(part.get("ring", false))
	made.share = float(part.get("share", -1.0))
	made.often = bool(part.get("often", false)) or made.share >= 0.0
	made.body = bool(part.get("body", false))
	made.bare = bool(part.get("bare", false))
	made.way = StringName(part.get("way", "aim"))
	made.below = float(part.get("below", 0.0))
	made.color = part["color"] as Color if part.has("color") else Color(0.0, 0.0, 0.0, 0.0)
	made.place = clampf(float(part["along"]), 0.0, 1.0) if part.has("along") else -1.0
	made.line = bool(part.get("line", false))
	made.life = float(part.get("life", 1.0))
	made.lasts = float(part.get("for", 0.0))
	made.lasts_size = bool(part.get("lasts_size", false))
	made.gather = float(part.get("gather", 0.0))
	return made


## A cue's `stream` part (`CueBase`) played with `cue`: a stream of motes from its caster starts
## (`streams.gd`), going the cue's way until it moves, in the cue's ramp with its tint and cards, of
## its spell (its tag). Nothing with no projectile manager (no anchors to follow).
func play_stream_part(part: StreamsScript.Part, cue: CueContextScript) -> void:
	if projectiles == null or cue.caster < 0:
		return
	# From where its caster was as its event was sent (`CueContext.anchor`: a cue of an event's
	# moment asks no view, perf plan T4-11f); a cue the frame plays of itself, where it is now.
	var from: Vector2 = cue.anchor if cue.sent else projectiles.shot_view.get_anchor(cue.caster)
	streams.start(part, cue.caster, cue.tag, cue.ramp, cue.look, cue.tint, from, cue.aim, _clock)


## A cue's `stream` part read into its typed fields once (`Feel.add_cue_part`'s `prepare`).
func prepare_stream_part(part: Dictionary) -> StreamsScript.Part:
	return StreamsScript.prepare(part)


## The carrier of the spell tagged `tag` that `caster` showed has ended (`carrier_ended`): its
## streams end.
func end_streams(caster: int, tag: int) -> void:
	streams.end(caster, tag)


## Stamp a cue's mark part (`CueBase`, "part": "mark") played with `cue`: its mark, or with
## `cards` the marks of the cue's look's cards when they have any; the cue's size x its
## `reach` pixels round (or its `radius`; in whole `step`s when it gives one), turned at random, along
## the cue's way or not at all (`rot`), in the colours
## of a spell of its ramp with its tint and of what broke (a dying body's art, else the walls).
func play_mark_part(part: Dictionary, cue: CueContextScript) -> void:
	if marks == null:
		return
	var radius: float = float(part.get("radius", MARK_RADIUS))
	if part.has("reach") and cue.size > 0.0:
		radius = cue.size * float(part["reach"])
	radius *= cue.power
	if part.has("step"):
		# In whole steps, as a flash's zoom is (a crack under its quake: one crack).
		var step: float = float(part["step"])
		radius = float(roundi(radius / step)) * step
		if radius <= 0.0:
			return
	var source: int = MotesScript.spell_source(cue.ramp, cue.look)
	var rot: StringName = StringName(part.get("rot", "random"))
	var turn: float = cue.aim.angle() if rot == &"aim" else (0.0 if rot == &"right" else marks.random_turn())
	var found: PackedInt32Array = cards.marks_of(cue.tag, cue.look) if bool(part.get("cards", false)) else PackedInt32Array()
	if found.is_empty():
		var named: StringName = StringName(part.get("mark", ""))
		if named == &"":
			# Only its cards' marks, and they have none.
			return
		found = PackedInt32Array([marks.kind_index(named)])
	var surface: int = cue.surface if cue.surface >= 0 else _surface_source
	for k in found:
		marks.stamp(k, cue.at, radius, turn, source, cue.tint, surface)


## A cue's `plume` part (CueBase), played with `cue`: a plume of its `kind` left standing at the
## cue's point for its `seconds`, born out to the cue's size times its `reach` (or its `radius`)
## round it, thinning as its seconds run; as thick as the cue's power, its puffs pushed off its
## `way` (`CueContext.way_of`: `back` behind a cast) or, with none, each its own way out.
func play_plume_part(part: Dictionary, cue: CueContextScript) -> void:
	if plumes == null:
		return
	var reach: float = float(part.get("radius", 0.0))
	if part.has("reach") and cue.size > 0.0:
		reach = cue.size * float(part["reach"])
	var way: Vector2 = cue.way_of(part) if part.has("way") else Vector2.ZERO
	plumes.stand(plumes.kind_index(StringName(part.get("kind", ""))), cue.point_of(part), reach * cue.power, float(part.get("seconds", CueBase.PLUME_SECONDS)), cue.power, way)


## A cue's `light` part (CueBase; S6, item 4), played with `cue`: the room lit round the cue's point
## while Spell light is on, out to its `radius` pixels (or the cue's size times its `reach`; either
## times the cue's power), `strength` bright, fading over its `seconds`, in its exact `color`,
## plain, in the caster's ramp alone (`bare`), in the cue's own colour, or in the cue's ramp, tint
## and cards: as a flash would be.
func play_light_part(part: Dictionary, cue: CueContextScript) -> void:
	if light == null:
		return
	var reach: float = float(part.get("radius", LIGHT_RADIUS))
	if part.has("reach") and cue.size > 0.0:
		reach = cue.size * float(part["reach"])
	reach *= cue.power
	var strength: float = float(part.get("strength", LIGHT_STRENGTH))
	var seconds: float = float(part.get("seconds", LIGHT_SECONDS))
	var at: Vector2 = cue.point_of(part)
	var core: Color = cue.tint
	var ramp: int = cue.ramp
	var look: int = cue.look
	if part.has("color"):
		core = part["color"] as Color
		ramp = 0
		look = EXACT
	elif bool(part.get("plain", false)):
		core = Color.WHITE
		ramp = 0
		look = 0
	elif bool(part.get("bare", false)):
		core = Color.WHITE
		look = 0
	elif cue.color.a > 0.0:
		core = cue.color
		ramp = 0
		look = EXACT
	light.flash(at, reach, strength, seconds, core, ramp, look, _clock)
	glow.flash(at, reach, strength, seconds, core, ramp, look)


# --- Settings ----------------------------------------------------------------------------------

## The "Particles" setting: how many motes the ring holds (from `MoteCap`'s Minimal stop to its
## top one; a 0, Off before S3, is Minimal). A new size remakes the ring, ending the motes in the
## air. Returns the number taken.
func set_mote_cap(cap: int) -> int:
	var taken: int = clampi(cap, MoteCap.STOPS[0], MoteCap.STOPS[-1])
	if taken != mote_cap or pool == null:
		_make_motes(taken)
	return mote_cap


## Use `motes` as the pool from now on, in place of the one made for the setting (its cap is the
## setting's now). For the benchmarks, which hand one that times its own calls
## (tests/benchmark/timed_motes.gd); null (the stress benchmark's "no particles") leaves none.
func use_motes(motes: MotesScript) -> void:
	if pool != null:
		pool.queue_free()
		remove_child(pool)
		pool = null
	pool = motes
	mote_cap = motes.cap() if motes != null else 0
	_make_void_pool(mote_cap)
	if motes != null:
		pool.name = "Motes"
		pool.density = mote_density * split_share
		pool.frame_rows = TaillessMotes.frame_rows_of(tailless_motes)
		add_child(pool)
		pool.step(_clock)
		pool.settle_into(marks)
		# A spell's motes in each of its infusions' colours (`Motes.set_infusions`).
		pool.set_infusions(InfusionTable.of_registry(registry))
		# Its lit-only kinds read the spell light's buffer (atmosphere B).
		pool.set_light(light.buffer() if light != null else null, SpellLightScript.lit_steps())
		if light != null:
			light.read_by(&"motes", pool.draw_material())
	cards.use_motes(pool)
	if pool != null:
		pool.use_cards(cards if pool.has_card_kinds() else null)
	_take_surface_kinds()
	_surface_source = _ramp_table.source(_surface_colors)


## The void's own pool for a ring of `cap` rows (none for 0): VOID_SHARE of it, twice over, of the
## void's mote kind alone.
func _make_void_pool(cap: int) -> void:
	if void_pool != null:
		void_pool.queue_free()
		remove_child(void_pool)
		void_pool = null
	if cap <= 0:
		return
	var kinds: Array[MoteKind] = []
	for kind: MoteKind in _mote_kinds():
		if kind.id == VOID_AIR.kind:
			kinds.append(kind)
	void_pool = MotesScript.new(void_cap_of(cap), MOTE_Z, kinds, _ramp_table)
	void_pool.name = "VoidMotes"
	void_pool.density = mote_density * split_share
	add_child(void_pool)
	void_pool.step(_clock)


## The void pool's rows for a ring of `cap` rows.
static func void_cap_of(cap: int) -> int:
	return maxi(ceili(float(cap) * VOID_SHARE / VOID_POOL_SHARE), VOID_POOL_LEAST)


## The rectangles of the unvisited rooms and the hidden secret ways, where nothing is drawn
## (`UnseenDark.void_covers`; the same array each frame: nothing is made), so the void's motes are
## given off there too.
func set_void_covers(covers: Array[Rect2]) -> void:
	void_covers = covers


## The colour table the motes and the floor marks share (a pool handed to `use_motes` is made
## with it, so its table sources are the marks').
func ramp_table() -> RampTableScript:
	return _ramp_table


func _make_motes(cap: int) -> void:
	use_motes(MotesScript.new(cap, MOTE_Z, _mote_kinds(), _ramp_table))


## The plume kinds of the registry (content/plumes), in id order.
func _plume_kinds() -> Array[PlumeKind]:
	var kinds: Array[PlumeKind] = []
	if registry != null:
		for found: Resource in registry.get_all(PLUME_FOLDER):
			if found is PlumeKind:
				kinds.append(found as PlumeKind)
	return kinds


## The share of every plume's rate given off now: none with particles off, else the "Effects" row's
## (`EffectsQuality.plume_share`: Low thins them) times the "Particle amount" and the split's share.
func plume_share() -> float:
	return plume_share_of(quality, particles_enabled and motes_on(), mote_density, split_share)


## The plumes' share at the "Effects" row `row`, particles `on`, the "Particle amount" `density` and
## the split's share `split` (one rule, `plume_share`).
static func plume_share_of(row: EffectsQualityScript, on: bool, density: float, split: float) -> float:
	return row.plume_share * density * split if on else 0.0


## A body with status `status` at `at` gives off its plumes for `seconds` (Feel's statuses).
func status_plumes(status: StringName, at: Vector2, seconds: float) -> void:
	if plumes != null:
		plumes.status(status, at, seconds)


## The mote kinds of the registry (content/motes), in id order.
func _mote_kinds() -> Array[MoteKind]:
	var kinds: Array[MoteKind] = []
	if registry != null:
		for found: Resource in registry.get_all(MOTE_FOLDER):
			if found is MoteKind:
				kinds.append(found as MoteKind)
	return kinds


## The "Particle amount" setting: the share of its count every burst of motes throws (snapped by
## `MoteDensity.snap`). Returns the share taken.
func set_mote_density(density: float) -> float:
	mote_density = MoteDensity.snap(density)
	if pool != null:
		pool.density = mote_density * split_share
	if void_pool != null:
		void_pool.density = mote_density * split_share
	return mote_density


## The screen split into `views` (their viewports, in the split screen's order; empty: one
## picture): the light follows each (a grid a view; `extra_downscale` past SpellLight.DOWNSCALE, the
## split's cheaper light: every view's grid in SpellLight.SPLIT_CHEAP_CELL cells), and the motes throw `share` of their count (the split's
## fallback; 1: none). Called every drawn frame; nothing changes while it is the same.
func set_split(views: Array[Viewport], share: float = 1.0, extra_downscale: int = SpellLightScript.DOWNSCALE) -> void:
	var next_share: float = clampf(share, 0.0, 1.0) if views.size() > 1 else 1.0
	if next_share != split_share:
		split_share = next_share
		if pool != null:
			pool.density = mote_density * split_share
		if void_pool != null:
			void_pool.density = mote_density * split_share
	_split_views = views
	_split_downscale = extra_downscale
	if light != null:
		light.use_views(views, extra_downscale, _void_viewport if _void_blank.has_area() else null)
	if mist_targets != null:
		mist_targets.use_views(views)


## The "Particles without tails" dev setting: the motes may write `TaillessMotes.frame_rows_of(births)`
## rows a frame, so the bigger births' pool the projectile manager takes with the tails off is
## drawn. Returns the rows a frame.
func set_tailless_motes(births: int) -> int:
	tailless_motes = TaillessMotes.snap(births)
	var rows: int = TaillessMotes.frame_rows_of(tailless_motes)
	if pool != null:
		pool.frame_rows = rows
	return rows


## The "Floor marks" setting: on makes the mark layer (fitted to the room it was last told of),
## off frees it and every mark with it.
func set_floor_marks(on: bool) -> void:
	floor_marks = on
	if on and marks == null:
		var kinds: Array[MarkKind] = []
		if registry != null:
			for found: Resource in registry.get_all(MARK_FOLDER):
				if found is MarkKind:
					kinds.append(found as MarkKind)
		marks = MarksScript.new(MARK_Z, kinds)
		marks.name = "Marks"
		marks.water_at = water_at
		marks.set_ramp_table(_ramp_table.texture())
		add_child(marks)
		_keep_mist_last()
		if _mark_room != &"":
			_fit_marks_to(_mark_room)
	elif not on and marks != null:
		marks.queue_free()
		remove_child(marks)
		marks = null
	cards.use_marks(marks)
	if pool != null:
		pool.settle_into(marks)


## The effects drawn at `level` (EffectsQuality.Level) from now on: the light's cell and smoothing, the
## mists' billows and the air's share (the rooms', the kinds' and the void's), one row of numbers
## (effects_quality.gd). Whether each is drawn at all stays its own setting. Returns the level.
## A row chosen in the menu is taken in one frame (the owner's exception to "Smooth", 2026-11-22);
## Auto's (`eased`, the owner's of 2026-12-14: a change of level animates) eases the mists' billows from
## where they are, a layer in BILLOWS_EASE_SECONDS (`_ease_billows`), and the motes' shares change
## only what is given off from then on, so the air thins or fills as its motes live out their lives.
func set_effects_quality(level: EffectsQualityScript.Level, eased: bool = false) -> EffectsQualityScript.Level:
	quality = EffectsQualityScript.new(level)
	if light != null:
		_quality_on_light()
	if not eased:
		billows_shown = float(quality.mist_billows)
	_show_billows()
	return quality.level


## The mists' billows eased toward the row's by `delta` seconds (`set_effects_quality`'s `eased`).
func _ease_billows(delta: float) -> void:
	var wanted: float = float(quality.mist_billows)
	if billows_shown == wanted:
		return
	billows_shown = move_toward(billows_shown, wanted, delta / BILLOWS_EASE_SECONDS)
	_show_billows()


func _show_billows() -> void:
	for each: MistScript in ([mist] if mist != null else []) + room_mists:
		each.set_billows(billows_shown)


func _quality_on_light() -> void:
	light.set_grid_cell(quality.light_cell)
	light.set_grid_smooth(quality.light_smooth)
	glow.light_floors(quality.glow_floor)


## The floor's looks (`cover_flat.gd`'s materials) read the light from now on, in place of the last
## ones (ice catches it; docs/milestones/floor-look.md). Only the ones that came or went are handed
## over or taken back, each under a key of its own (a light watching a material scans the tree: a
## biome's later rooms laid one a frame, open-world OW10c, would hand every one again each frame).
## `under`: the branch the flat looks are in (their materials are made for them: only it is walked).
func read_floor(materials: Array[ShaderMaterial], under: Node = null) -> void:
	if light != null:
		var now: Dictionary = {}
		for material in materials:
			now[material] = true
		for material in _floor_readers:
			if not now.has(material):
				light.read_by(_floor_key(material), null)
		var was: Dictionary = {}
		for material in _floor_readers:
			was[material] = true
		var keys: Array[StringName] = []
		var fresh: Array[ShaderMaterial] = []
		for material in materials:
			if not was.has(material):
				keys.append(_floor_key(material))
				fresh.append(material)
		# Together: the light walks the tree once for them all (`SpellLight.read_by_all`).
		light.read_by_all(keys, fresh, under)
	_floor_readers = materials.duplicate()


func _bind_floor() -> void:
	if light != null:
		for material in _floor_readers:
			light.read_by(_floor_key(material), material)


## The key a floor's material reads the light under (`SpellLight.read_by`): its own.
static func _floor_key(material: ShaderMaterial) -> StringName:
	return StringName("floor_%d" % material.get_instance_id())


## What the spells' light reads of the spells this frame (`seen`; null: none).
func hand_spells(seen: SpellsView) -> void:
	if glow != null:
		glow.spells = seen


## The floor's lights this frame (`cover_lights.gd`'s rows), for the light's next draw.
func light_floor(rows: PackedFloat32Array, count: int) -> void:
	if light != null:
		light.light_floor(rows, count)


## The "Dynamic lighting" setting (once "Spell light"): on makes the light buffer and its rect, off frees them (no nodes).
## Returns the setting.
func set_spell_light(on: bool) -> bool:
	if on != spell_light or (light == null) == on:
		_make_light(on)
	return spell_light


func _make_light(on: bool) -> void:
	spell_light = on
	if glow != null:
		RenderingServer.frame_pre_draw.disconnect(glow.hand_over)
		glow.let_go()
		glow = null
	if light != null:
		remove_child(light)
		light.queue_free()
		light = null
		remove_child(lamp_halos)
		lamp_halos.queue_free()
		lamp_halos = null
	# A light made anew starts with its spots at rest.
	spot_stirs = SpotStirsScript.new()
	if on and projectiles != null:
		light = SpellLightScript.new(LIGHT_Z)
		light.name = "SpellLight"
		light.jobs = jobs
		_light_rooms()
		add_child(light)
		glow = WorldGlowScript.new(light.grid)
		glow.rooms = room_lights
		glow.light = light
		glow.jobs = jobs
		RenderingServer.frame_pre_draw.connect(glow.hand_over)
		# At the light's own z, drawn after its rect (tree order): over its dark, under the hub's black veil.
		lamp_halos = LampHalosScript.new(LIGHT_Z)
		add_child(lamp_halos)
		_quality_on_light()
		light.use_views(_split_views, _split_downscale, _void_viewport if _void_blank.has_area() else null)
		_bind_floor()
		# What blocks it is handed over at the next step while "Shadows" is on (atmosphere C).
		blockers.refresh()
	# The shadows and the mist come and go with it, at once (atmosphere C, F), each by its own
	# setting too.
	_fit_shadows(true)
	_fit_mist(true)
	# The motes' lit-only kinds read the light buffer, or with none are not drawn (atmosphere B).
	if pool != null:
		pool.set_light(light.buffer() if light != null else null, SpellLightScript.lit_steps())
		if light != null:
			light.read_by(&"motes", pool.draw_material())


## The "Shadows" setting (atmosphere C): on, while spell light is on, the light is blocked by the
## room's standing walls and pillars and the bodies cast shadows. A flip eases the layer in or out
## over LAYER_FADE_SECONDS (`_fade_layers`: the boxes' strength and the bodies' casts and shapes by
## whole pixels); faded out, the shadows' batch is freed (a body's own drawn shadow shows again) and
## the light is handed no blockers. With spell light off it only keeps the choice. Returns the
## setting.
func set_shadows(on: bool) -> bool:
	shadows_on = on
	_fit_shadows(false)
	return shadows_on


## The bodies' shadows made while spell light and "Shadows" are on (eased in from none, or at full
## with a light made at once, `at_once`); with the light gone, freed with it. One switched off fades
## out in `_fade_layers` (at once with `at_once`). The light is handed the blockers anew at the next
## step (`refresh`: what crumbled meanwhile is rubble already).
func _fit_shadows(at_once: bool) -> void:
	if shadows != null and (light == null or (at_once and not shadows_on)):
		_free_shadows()
	elif shadows == null and light != null and shadows_on:
		_shadows_share = 1.0 if at_once else 0.0
		blockers.refresh()
		blockers.set_share(_shadows_share)
		shadows = BodyShadowsScript.new(MARK_Z)
		shadows.share = _shadows_share
		shadows.style_of = _spawn_style_of
		shadows.away = drawn_away
		add_child(shadows)
		_keep_mist_last()
	elif shadows != null and not shadows_on:
		# Fading out: the bodies with a drawn shadow keep their shape to hand over to it.
		shadows.find_drawn_owners()


func _free_shadows() -> void:
	remove_child(shadows)
	shadows.queue_free()
	shadows = null
	_shadows_share = 0.0
	if light != null:
		light.set_blockers(blockers.boxes, blockers.bodies, 0)


## The "Fog" setting (atmosphere F): on, while spell light is on, the room's mist is drawn. A flip
## eases it in or out over LAYER_FADE_SECONDS (its thickness); faded out, it is freed. Returns the
## setting.
func set_fog(on: bool) -> bool:
	fog = on
	_fit_mist(false)
	return fog


## The mist made while spell light and "Fog" are on (it glows by the light, and lies over the
## shadows; eased in from none, or at full with a light made at once), freed with the light; one
## switched off fades out in `_fade_layers` (at once with `at_once`).
func _fit_mist(at_once: bool) -> void:
	if mist != null and (light == null or (at_once and not fog)):
		_free_mist()
	elif mist == null and light != null and fog:
		_mist_share = 1.0 if at_once else 0.0
		mist_targets = MistTargetsScript.new()
		mist_targets.use_views(_split_views)
		add_child(mist_targets)
		mist = MistScript.new(MARK_Z)
		mist.set_share(_mist_share)
		mist.set_billows(billows_shown)
		add_child(mist)
		mist.draw_into(mist_targets.canvas())
		mist_targets.add_reader(mist)
		mist.lay(_room_size, _room_walls, _room_holes, _room_at)
		mist.use(_mist_data)
		for at in _later_data.size():
			_make_later_mist(at)
		_keep_mist_last()
		_fit_parting_gpu()
	if mist != null:
		# The light's buffer, again when the light was made anew under it.
		light.read_by(&"mist", mist.material as ShaderMaterial)
		light.takes_grid(&"mist", mist.density)
		for at in _later_made.size():
			if _later_made[at] != null:
				light.read_by(_later_key(at), _later_made[at].material as ShaderMaterial)
				light.takes_grid(_later_key(at), _later_made[at].density)


## Later room `at`'s mist made (while the first room's is), as laid.
func _make_later_mist(at: int) -> void:
	var made := MistScript.new(MARK_Z)
	made.name = "Mist%d" % (at + 1)
	made.set_share(_mist_share)
	made.set_billows(billows_shown)
	add_child(made)
	made.draw_into(mist_targets.canvas())
	mist_targets.add_reader(made)
	var walls: Array[Rect2] = []
	walls.assign(_later_walls[at])
	var holes: Array[Rect2] = []
	holes.assign(_later_holes[at])
	var ahead: MaskAhead = null
	if at < _later_masks.size():
		ahead = _later_masks[at]
		_later_masks[at] = null
	made.lay(_later_size[at], walls, holes, _later_at[at], ahead.take() if ahead != null else null)
	made.use(_later_data[at])
	made.use_parting_gpu(parting_gpu)
	room_mists.append(made)
	_mists_made += 1
	_later_made[at] = made
	if light != null:
		# Its material is its own, made with it: only it is walked for its items.
		light.read_by(_later_key(at), made.material as ShaderMaterial, made)
		light.takes_grid(_later_key(at), made.density)


## Let go: the masks worked out ahead are waited for first (each worker task is waited for once).
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for ahead: MaskAhead in _later_masks:
			if ahead != null:
				ahead.take()
		# The bodies wear its paints and a worker may be making its picture.
		if glow != null:
			glow.let_go()
		# What the GPU's parting made is the renderer's until let go.
		_let_parting_gpu_go(false)


## Later room `at`'s mask started on a worker thread (`MaskAhead`), its walls and holes as the mist
## builds them (moved to its corner); null where nothing runs beside the frames (`FeelJobs`).
func _mask_ahead(at: int) -> MaskAhead:
	if not FeelJobsScript.default_threaded():
		return null
	var ahead := MaskAhead.new()
	ahead.size = _later_size[at]
	var walls: Array[Rect2] = []
	walls.assign(_later_walls[at])
	var holes: Array[Rect2] = []
	holes.assign(_later_holes[at])
	ahead.walls = MistScript._moved(walls, -_later_at[at])
	ahead.holes = MistScript._moved(holes, -_later_at[at])
	ahead.task = FeelJobsScript.start_beside(ahead.run)
	if ahead.task < 0:
		return null
	_later_masks[at] = ahead
	return ahead


## Later room `at`'s mist made now, when its world (`world`) is still laid, the first room's mist is
## shown and it is not made already (a mist switched on meanwhile made every room's).
func _make_later_mist_now(at: int, world: int) -> void:
	if world != _later_world or mist == null or at >= _later_made.size() or _later_made[at] != null:
		return
	_make_later_mist(at)
	_keep_mist_last()


func _later_key(at: int) -> StringName:
	return StringName("mist_%d" % (at + 1))


## Every later room's mist node freed (the laid rooms kept unless `forget`).
func _free_later_mists(forget: bool) -> void:
	for at in _later_made.size():
		var made: MistScript = _later_made[at]
		if made == null:
			continue
		if light != null:
			light.read_by(_later_key(at), null)
			light.takes_grid(_later_key(at), null)
		remove_child(made)
		made.queue_free()
		_later_made[at] = null
	room_mists.clear()
	_mists_made += 1
	if forget:
		for ahead: MaskAhead in _later_masks:
			if ahead != null:
				ahead.take()
		_later_masks.clear()
		_later_world += 1
		_later_made.clear()
		_later_data.clear()
		_later_size.resize(0)
		_later_walls.clear()
		_later_holes.clear()
		_later_at.resize(0)


## Whether the mists' parting is worked out by a compute shader on the GPU (`GpuCompute.available`:
## the desktop's Mobile renderer; `mist_parting_gpu.gd`), else on the CPU (the reference and the
## fallback). This machine's, never a run's. True when it is on the GPU now (false with no mist).
func use_gpu(on: bool) -> bool:
	_gpu_wanted = on
	_fit_parting_gpu()
	return parting_gpu != null


## The parting's pipeline made or let go as wanted while there is a mist, and handed to every mist.
func _fit_parting_gpu() -> void:
	var want: bool = _gpu_wanted and mist != null and GpuCompute.available()
	if not want:
		_let_parting_gpu_go()
		return
	if parting_gpu == null:
		var made := MistPartingGpuScript.new()
		if not made.ready:
			# It does not compile here (its error pushed): the mists stay on the CPU.
			_gpu_wanted = false
			return
		parting_gpu = made
	_hand_parting(parting_gpu)


## The pipeline let go of, every mist put back on the CPU first (so each grid is freed before it), its
## cells carried over (`carry`: a switch) or not (the mists about to be freed: nothing waits).
func _let_parting_gpu_go(carry: bool = true) -> void:
	if parting_gpu == null:
		return
	_hand_parting(null, carry)
	parting_gpu.release()
	parting_gpu = null


## Every mist's parting worked out by `gpu` (null: on the CPU), the cells carried over unless not `carry`.
func _hand_parting(gpu: MistPartingGpuScript, carry: bool = true) -> void:
	if is_instance_valid(mist):
		mist.use_parting_gpu(gpu, carry)
	for at in _later_made.size():
		var made: Variant = _later_made[at]
		if is_instance_valid(made):
			(made as MistScript).use_parting_gpu(gpu, carry)


func _free_mist() -> void:
	_let_parting_gpu_go(false)
	_free_later_mists(false)
	if light != null:
		light.read_by(&"mist", null)
		light.takes_grid(&"mist", null)
	remove_child(mist)
	mist.queue_free()
	mist = null
	remove_child(mist_targets)
	mist_targets.queue_free()
	mist_targets = null
	_mist_share = 0.0


## The "Brighter dark halls" setting: the halls ease there with the other layers (`_fade_layers`).
func set_dark_halls_dim(on: bool) -> void:
	dark_halls_dim = on


## The shadows, the mist and the dark halls' dark eased toward their settings, `delta` seconds on (a whole layer from none
## to full over LAYER_FADE_SECONDS); before the blockers are stepped, so a changed share is handed to
## the light this frame.
func _fade_layers(delta: float) -> void:
	var most: float = delta / LAYER_FADE_SECONDS
	if room_lights.set_dim(move_toward(room_lights.dim, 1.0 if dark_halls_dim else 0.0, most)):
		_light_rooms()
	if shadows != null:
		_shadows_share = move_toward(_shadows_share, 1.0 if shadows_on else 0.0, most)
		shadows.share = _shadows_share
		blockers.set_share(_shadows_share)
	if mist != null:
		var was: float = _mist_share
		_mist_share = move_toward(_mist_share, 1.0 if fog else 0.0, most)
		mist.set_share(_mist_share)
		# Every later mist was handed the share as it changed (and as it was made): only a change is
		# handed on, never every mist a frame.
		if _mist_share != was:
			for later: MistScript in room_mists:
				later.set_share(_mist_share)


## The layers faded out all the way are freed (after the frame's step: the light was handed no
## blockers by it).
func _free_faded() -> void:
	if shadows != null and not shadows_on and _shadows_share <= 0.0:
		_free_shadows()
	if mist != null and not fog and _mist_share <= 0.0:
		_free_mist()


## The void's motes owed since the last frame (`void_air`, into `void_pool`), over `view` outside the
## grid's places, off a piece's slab inside its rectangle (`void_edges`) or over the dark of an
## unvisited room (`void_covers`); none outside a biome (a grid
## with no places).
func _give_off_void(now: float, seen: ViewBoxesScript) -> void:
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	var in_biome: bool = grid != null and grid.places() > 0
	var into: MotesScript = void_pool if motes_on() and ambient_particles and in_biome else null
	void_air.give_off_in(now, into, seen, Rect2(), VOID_POOL_SHARE * quality.air_share, grid if in_biome else null, void_covers, void_edges)
	void_blank_air.give_off(now, into if _void_blank.has_area() else null, _void_blank, Rect2(), VOID_POOL_SHARE * quality.air_share, grid if in_biome else null, void_covers, void_edges)


## The world rect the equal split's blank quarter shows the void of (`SplitScreen.void_rect`; empty:
## none), where `void_blank_air` gives its motes off, and the viewport that shows it (`view`; the light's
## factor is worked out for it too, `SpellLight.use_views`).
func set_void_blank(rect: Rect2, view: Viewport = null) -> void:
	_void_blank = rect
	_void_viewport = view


## The "Dust in the air" setting (atmosphere B): whether the room's air gives off its dust (while
## spell light is on; the dust in the air lives out its short life). Returns the setting.
func set_ambient_particles(on: bool) -> bool:
	ambient_particles = on
	return ambient_particles


## The "Moving plants and props" setting (atmosphere E): off, the world's stirs read no shot and
## start no blast, so the lights, the cover, the dust and the mist ease back to rest and are then
## handed a still field. Returns the setting.
func set_environment_interaction(on: bool) -> bool:
	environment_interaction = on
	stirs.enabled = on
	return environment_interaction


## Feel's flash rows, just uploaded (the flares', the explosions' and the arcs'; `slots` rows
## each), lit by the spell light while it is on (P3b; `SpellLight.light_flashes`).
func light_flashes(flare_rows: PackedFloat32Array, flares: int, blast_rows: PackedFloat32Array, blasts: int, arc_rows: PackedFloat32Array, arcs: int, slots: int) -> void:
	if light != null:
		light.light_flashes(flare_rows, flares, blast_rows, blasts, arc_rows, arcs, slots)


## The parts of the world on screen now, a box a view (none outside a tree): what the mote sources,
## the air and the shadows work near. Kept: read it this frame, never change it.
func view_boxes() -> ViewBoxesScript:
	var view: Viewport = get_viewport() if is_inside_tree() else null
	if view == null:
		_view_boxes.set_one(Rect2())
		return _view_boxes
	var split: ScreenViews = ScreenViews.on(view)
	if split != null and split.is_split():
		_view_boxes.set_views(split)
	else:
		_view_boxes.set_one(view.get_canvas_transform().affine_inverse() * view.get_visible_rect())
	return _view_boxes


## The part of the world on screen now (empty outside a tree): the box round every view's.
func view_rect() -> Rect2:
	var view: Viewport = get_viewport() if is_inside_tree() else null
	if view == null:
		return Rect2()
	# While the screen is split (CB6): the box round what every view shows.
	var split: ScreenViews = ScreenViews.on(view)
	if split != null and split.is_split():
		return split.world_box()
	return view.get_canvas_transform().affine_inverse() * view.get_visible_rect()


# --- The room ------------------------------------------------------------------------------------

## A room was laid out (`room_built`; atmosphere C): its standing walls block the light from now on.
func _on_room_built(room_id: StringName, number: int, layout_root: Node) -> void:
	# A biome's pieces stand at their places (connected biomes CB3), mirrored as they are placed (the
	# grid's walls, decision 6): their walls there, as the world has them.
	var walls: Array[Rect2] = PieceShape.laid_walls(layout_root)
	void_edges.lay_piece(number, layout_root, number == EventsScript.FIRST_ROOM)
	if number != EventsScript.FIRST_ROOM:
		# A biome's later piece: its walls join the world's; the room's look is the first room's, and
		# a room naming a mist draws its own where it stands (the owner, 2026-11-19).
		_world_walls.append_array(walls)
		blockers.use_walls(_world_walls)
		var later: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
		if later != null and later.mist != null and not later.walkway:
			var piece := layout_root as Node2D
			_later_data.append(later.mist)
			_later_size.append(PieceShape.extent_of(layout_root))
			_later_walls.append(walls.duplicate())
			_later_holes.append(PieceShape.laid_holes(layout_root))
			_later_at.append(piece.position if piece != null else Vector2.ZERO)
			_later_made.append(null)
			_later_masks.append(null)
			if mist != null:
				var at: int = _later_data.size() - 1
				if laid_looks == null:
					_make_later_mist_now(at, _later_world)
				else:
					var ahead: MaskAhead = _mask_ahead(at)
					laid_looks.want(Rect2(_later_at[at], _later_size[at]), _make_later_mist_now.bind(at, _later_world), Callable() if ahead == null else ahead.is_ready)
		return
	_free_later_mists(true)
	_world_walls = walls.duplicate()
	blockers.use_walls(walls)
	# The mist's room (atmosphere F), read only when the room names a mist.
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	if room != null and room.mist != null:
		# Its walls and holes in the world's pixels, as the grid has them, mirrored as the room is
		# placed, and the mist laid over the room where it stands (its node's place: a biome's start
		# room may stand away from the world's origin). Over its own extent, never the screen a small
		# room's camera shows (`RoomPlaces.size`): that would lie over the room beside it, cut straight.
		var piece := layout_root as Node2D
		lay_mist(PieceShape.extent_of(layout_root), walls, PieceShape.laid_holes(layout_root), piece.position if piece != null else Vector2.ZERO)
	else:
		lay_mist(Vector2.ZERO, [] as Array[Rect2], [] as Array[Rect2])


## The room the mist lies in (atmosphere F): its size (px), walls and holes (world px) and its place
## (world px); a zero size: none (`room_built` calls this; tests too).
func lay_mist(size: Vector2, walls: Array[Rect2], holes: Array[Rect2], at: Vector2 = Vector2.ZERO) -> void:
	_room_size = size
	_room_walls = walls
	_room_holes = holes
	_room_at = at
	if mist != null:
		mist.lay(size, walls, holes, at)


## The mist is the last of the children at the marks' z, so it lies over the marks and the shadows.
func _keep_mist_last() -> void:
	if mist != null and mist.get_parent() == self:
		move_child(mist, -1)
	for later: MistScript in room_mists:
		if later.get_parent() == self:
			move_child(later, -1)


## A new room: its colours for its walls' motes (`RoomBase.surface_colors`), its ambient light
## (`RoomBase.ambient`, P3b; and its dark's colour, `RoomBase.shade`) and its air (`RoomBase.air`).
func _on_room_entered(room_id: StringName, number: int) -> void:
	if number != EventsScript.FIRST_ROOM:
		return
	use_room(registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null)
	# The room's world is in the tree by now: its mote sources are read again (each from now).
	source_motes.take(get_tree() if is_inside_tree() else null)


## A run restored over what this machine showed: its first room's light, and the marks fitted to its world.
func _on_run_restored(_run_id: StringName, room_id: StringName) -> void:
	_on_room_entered(room_id, EventsScript.FIRST_ROOM)
	_fit_marks(room_id, EventsScript.FIRST_ROOM)


## The hub's dark on or off (`hub_dark.gd`): the light where nothing lights it DARK_AMBIENT in
## DARK_SHADE while on, the room's again once off.
func set_dark(on: bool) -> void:
	if on == dark:
		return
	dark = on
	_light_rooms()


## A boss's night over the rooms (`boss_night.gd`; 0: none).
func set_night(to: float) -> void:
	if to != night:
		night = to
		carried_lights.night = to
		body_lift.night = to
		if light != null:
			light.set_night(night)


## Every body of `table` as bright as the light of its room asks (`body_lift.gd`), `delta` real seconds on:
## called before the looks that draw a body's colour or fade it (`fall_look.gd`, `fade_look.gd`), which keep it.
func lift_bodies(table: ActorsScript, delta: float) -> void:
	_lay_rooms(projectiles.grid() if projectiles != null else null)
	body_lift.step(table, room_lights if light != null and not dark else null, delta)


## The rooms' lights read again for a new world, and onto the spell light.
func _lay_rooms(grid: RoomGrid) -> void:
	if room_lights.lay(grid):
		_light_rooms()
		ground_glow.clear()
		if glow != null:
			glow.new_world()


## The light where nothing lights it, onto the spell light (while there is one): the hub's dark, or the
## rooms', a place at a time where they differ.
func _light_rooms() -> void:
	if light == null:
		return
	light.set_ambient(ambient_now(), shade_now(), 0.0 if dark else soft_light)
	light.set_dark_map(null if dark else room_lights.map, room_lights.map_rect)
	light.set_night(night)
	# The hub's dark has no evening, and its lanterns are out.
	light.set_spots_asleep(dark)
	slow_lights.hand_to(light, _no_slows if dark else room_lights.slow_lights(), room_lights.slow_map, room_lights.map_rect)


## The light where nothing lights it now, and the colour of its dark: the first room's, or the hub's dark.
func ambient_now() -> float:
	if dark:
		return DARK_AMBIENT
	return DarkHallsSetting.ambient_of(_room, room_lights.dim) if _room != null else ambient


func shade_now() -> Color:
	return DARK_SHADE if dark else shade


## The room `room` (null for none) is the one played in now: its walls' colours and motes, its
## ambient light and its air (`room_entered` calls this; tests too).
func use_room(room: RoomBase) -> void:
	# A jet poured in the room before ends with it.
	jets.clear()
	# The walls' art its scene names by path put on first (ground/ground_art.gd), as shown.
	_surface_colors = room.surface_colors(GroundArtScript.wear_walls_now.bind(registry)) if room != null else PackedColorArray()
	_surface_ids = room.surface_kinds if room != null else ([] as Array[StringName])
	_take_surface_kinds()
	_room = room
	ambient = room.ambient if room != null else 1.0
	shade = room.shade if room != null else Color.WHITE
	soft_light = room.light_fall() if room != null else 0.0
	room_lights.one_room = room
	room_lights.one_lift = room.body_lift if room != null else 1.0
	room_lights.one_slow = room.slow_light if room != null else null
	air.use(room.air if room != null else null)
	_mist_data = room.mist if room != null else null
	if mist != null:
		mist.use(_mist_data)
	# The last room's wake and blasts are not this one's, nor what broke in it.
	stirs.clear()
	if big_shot_bursts != null:
		big_shot_bursts.clear()
	if shatter_looks != null:
		shatter_looks.clear()
	_light_rooms()
	_surface_source = _ramp_table.source(_surface_colors)


## The pool's indices of the room's surface kinds (`RoomBase.surface_kinds`; a kind the pool does not
## have is left out), or every surface kind of the pool when the room names none.
func _take_surface_kinds() -> void:
	_surface_kinds = PackedInt32Array()
	if pool == null:
		return
	if _surface_ids.is_empty():
		_surface_kinds = pool.surface_kinds()
		return
	for id in _surface_ids:
		var k: int = pool.kind_index(id)
		if k >= 0 and not _surface_kinds.has(k):
			_surface_kinds.append(k)


## A new room: the mark layer wiped and fitted to its bounds and walls (the projectile manager's,
## set before `room_entered`) in its floor's colours. The walls' image is read here, at the laying's
## event (perf plan T4-11i; core/sim/README.md, "Laying"), and kept for the setting turned on later
## (`set_floor_marks`): a frame never reads the wall grid, whose mouths a step's door may shut.
func _fit_marks(room_id: StringName, number: int = EventsScript.FIRST_ROOM) -> void:
	if number != EventsScript.FIRST_ROOM:
		return
	_mark_room = room_id
	TreeLater.add_slice(_read_mark_walls)


## The walls' image, a million cells of a run's world: a slice of its own in a run's start.
func _read_mark_walls() -> void:
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	# Its holes are masked as its walls are (hub rework HR-H2): no mark is laid over a hole.
	_mark_walls = grid.wall_image(true) if grid != null else null
	_fit_marks_to(_mark_room)


## The mark layer (if on) fitted to room `room_id` and the walls' image kept from its laying.
func _fit_marks_to(room_id: StringName) -> void:
	if marks == null:
		return
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, room_id) as RoomBase if registry != null else null
	var bounds: Rect2 = projectiles.shot_view.bounds() if projectiles != null else Rect2()
	# A biome's places each have a layer of their own (the performance pass, 2026-11-20).
	var grid: RoomGrid = projectiles.grid() if projectiles != null else null
	marks.enter_places(bounds, _mark_walls, ProjectileManagerScript.WALL_CELL, grid)
	marks.set_floor_colors(room.floor_colors() if room != null else PackedColorArray())


## The spawn style of id `id` from the registry (null: none), for the bodies' shadows (`BodyShadows.style_of`).
func _spawn_style_of(id: StringName) -> SpawnStyle:
	return registry.get_resource(SpawnStyle.FOLDER, id) as SpawnStyle if registry != null else null
