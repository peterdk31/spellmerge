extends Node
## Feel: juice on every hit. One autoload ("Feel") that only reacts to events:
## `damage_dealt`, `enemy_died` and `player_downed`. It never changes damage,
## health or who wins, and it sends no events.
##
##     Feel.shake_enabled = false     # the setting: no screen shake (the pause menu's "Screen shake" switch, saved by core/save)
##     Feel.preset = load("res://gameplay/feel/presets/punchy.tres")
##
## On a hit it does four things, all the same for every player:
## - hit-stop is not Feel's: which bodies a hit, a kill or a cue holds still, and the game-wide stop
##   of a downed player or a boss kill, are the game's rule (Combat's `HitStop`, online-ready N4),
##   counted in ticks, the same with or without Feel. Feel draws what they do.
## - screen shake: trauma on the current Camera2D, off when `shake_enabled` is false.
## - a flash (see "Flashes" below): a spray along the hit (a white-hot cross, and its sparks
##   as motes), or a puff all round for a hit with no way. A kill turns its killing blow's
##   spray into a bigger puff, so it costs one slot, not two.
## - a white hit flash and a squash on the hit enemy's or wizard's `Sprite` node, on every hit
##   sprite however many (one shared flash material; no limit, owner 2026-10-31; a sprite that is
##   gone is skipped).
## - a white-hot ring where an enemy dies, and its body breaks into motes of its own art's
##   colours that fall and settle (S3, `Spectacle.break_body`; the enemy itself is freed at once).
## - a sound from `core/registry` by id, played on Audio (core/audio: Feel decides what plays and
##   when, Audio how); nothing plays on `null`. Every actor's cast (`cast_left`) sounds its carriers'
##   own sounds with its infusions' faint hints over them (`cast_sounds.gd`), an enemy's quieter.
##
## Every actor's damage numbers (props W5) are drawn by one child, `damage_number_drawer.gd`: each
## actor's `DamageNumbers` look tells its hits on the bus (`damage_number_shown`), and the
## "Damage numbers" setting (`damage_numbers_changed`) hides them.
##
## `projectile_impact` (from `core/projectiles`) says where a shot struck and which way it
## flew. On a character the hit becomes a spray along that way, in ember for an enemy and
## in the wizard's own colours for a wizard, a little bigger with more damage. On a wall or
## pillar it knocks stone chips back. Where a shot lands it shows a flash in the shot's own
## ramp and cards (see "Flashes" below).
##
## On `spell_cast` (a seat's cast leaving its staff: the end of its wind-up) it plays the carrier
## card's `cast_cue` at the staff tip in the player's colours
## (`cast` unless the card names another: a flash, a ring for a ring carrier, and a little kick of
## the camera against the aim); where a shot strikes, its card's `impact_cue` (S6 2).
##
## A deflected shot (`shot_deflected`) flashes big and white where it turned, in its new caster's
## colours; a swing's block (`shot_blocked` while the projectile manager's `impact_carrier` is
## `swing`) is a parry: a big four-point star in Spark gold and a local stop on the parrying actor
## (melee I5).
##
## Every hit body is read by its actor (`Actor.id`): its ramp (`Actors.ramp_of`) colours the hit
## (a hat ramp in its light shade, `ProjectileManager.ramp_light`; the enemy ramp in ember), and a
## hit whose caster is the hit actor itself is a self-hit.
##
## Flashes (the glow look, 2026-10-27; the owner: "I only want the new style going forward"):
## every flare, spray, puff, ring, arc and status is drawn by the shots' own shaders (the sparks of
## a spray and a puff, and every chip, are motes since S3)
## (core/projectiles: `shot_flash.gdshader` for the flash kinds it draws from their curves (and
## the cracks on the floor), `shot_blast.gdshader` for an explosion's parts, `shot_arc.gdshader` for
## lightning, `shot_status.gdshader` for KIND_STATUS), one MultiMesh each,
## sharing `effect_slots` (a setting: Settings, "Max effects", through `effect_slots_changed`),
## each with the core colour and look of the shot it comes from (`impact_core`, `impact_look` of
## the projectile manager), so a frost bolt lands in frost flecks and a lightning one in sparks,
## all glowing. A new flash takes the oldest slot when they are all busy. **Each flash is a kind
## of data** (docs/milestones/flash-kinds.md): a `FlashKind` file in content/flashes, read from the
## registry (`_read_flash_kinds`) into the flash shader's table (`flash_table.gd`), so a new look
## is a new file; a cue's `flash` part names it by id. How a caster's body
## moves when it casts is its carrier card's `staff_pose`, drawn by its look (ActorLook), not here.
## None of this touches the cast itself.
##
## Motes, floor marks and spell light (docs/milestones/spell-spectacle.md) are the spectacle's
## (`spectacle.gd`, a child of Feel; docs/milestones/spell-spectacle-2.md, S1): Feel's handlers
## tell it when (a hit sheds motes, a wall throws chips, a reaction a ring) and it says what, and
## it owns their settings and the room they are in. `motes()`, `marks()`, `light()` and the
## `set_*` of their settings are forwards to it.
##
## A cue (`play_cue`, `CueBase`) is played part by part through a table of part players by part
## type (`add_cue_part`): Feel's own flashes (`flash`) and the spectacle's `motes` and `mark`
## parts, each handed the part and the cue's `CueContext` (one kept per depth, so a cue allocates
## nothing). A new kind of part is a player added to the table and a row in `CueBase.PART_TYPES`.
##
## Its code is split by effect family (gameplay/feel/README.md, "Feel's jobs"): this script holds
## every member and constant, what Feel makes (`_ready`), a frame's order (`step`) and the API; the
## flashes, cues, hits, statuses, beams, casts and the view are each a job's (`feel_<name>.gd`,
## `_job_<name>`), and a function moved there keeps a one-line wrapper here when others call it.
##
## Nothing is allocated while playing: the flash batch is made once, and the sounds' players are
## Audio's.
## They live under this autoload (top level, so in world space), never under the scene:
## Flow frees the world on every Play and restart.

const EventsScript := preload("res://core/events/events.gd")
const EndCueQueueScript := preload("res://gameplay/feel/end_cue_queue.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
## The look of a hit kind with no entry at all: nothing changes. Shared, never written.
const NO_LOOK: Dictionary = {}
const FeelPresetScript :=preload("res://gameplay/feel/presets/feel_preset.gd")
const HIT_FLASH_SHADER: Shader = preload("res://gameplay/feel/hit_flash.gdshader")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const BatchesScript := preload("res://core/projectiles/batches.gd")
## The shot shaders Feel draws with (core/README.md, "The shot shaders"): beams; the flashes'
## batches (flares, arcs, statuses, explosions).
const BEAM_SHADER: Shader = preload("res://core/projectiles/shot_beam.gdshader")
const FLASH_SHADER: Shader = preload("res://core/projectiles/shot_flash.gdshader")
const ARC_SHADER: Shader = preload("res://core/projectiles/shot_arc.gdshader")
const STATUS_SHADER: Shader = preload("res://core/projectiles/shot_status.gdshader")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const PropTopsScript := preload("res://gameplay/feel/prop_tops.gd")
const NearPlacesScript := preload("res://gameplay/feel/near_places.gd")
const BLAST_SHADER: Shader = preload("res://core/projectiles/shot_blast.gdshader")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SwingTrailsScript := preload("res://gameplay/feel/swing_trails.gd")
const StandInsScript := preload("res://gameplay/feel/stand_ins.gd")
const PulseRingsScript := preload("res://gameplay/feel/pulse_rings.gd")
const SmokeRingsScript := preload("res://gameplay/feel/smoke_rings.gd")
const LobLooksScript := preload("res://gameplay/feel/lob_looks.gd")
const FenceLooksScript := preload("res://gameplay/feel/fence_looks.gd")
const FenceSoundsScript := preload("res://gameplay/feel/fence_sounds.gd")
const LampHalosScript := preload("res://gameplay/feel/lamp_halos.gd")
const ThunderboltLooksScript := preload("res://gameplay/feel/thunderbolt_looks.gd")
const BellLooksScript := preload("res://gameplay/feel/bell_looks.gd")
const SawLooksScript := preload("res://gameplay/feel/saw_looks.gd")
const RopeLooksScript := preload("res://gameplay/feel/rope_looks.gd")
const SlamSlabsScript := preload("res://gameplay/feel/slam_slabs.gd")
const SmashLooksScript := preload("res://gameplay/feel/smash_looks.gd")
const WispLooksScript := preload("res://gameplay/feel/wisp_looks.gd")
const PortalLookScript := preload("res://gameplay/feel/portal_look.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const MarksScript := preload("res://gameplay/feel/marks.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const FeelDevPartsScript := preload("res://gameplay/feel/feel_dev_parts.gd")
const FeelJobsScript := preload("res://gameplay/feel/feel_jobs.gd")
const LanesScript := preload("res://gameplay/feel/lanes.gd")
const WindLooksScript := preload("res://gameplay/feel/wind_looks.gd")
const WindGathersScript := preload("res://gameplay/feel/wind_gathers.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const SwallowedPropsScript := preload("res://gameplay/feel/swallowed_props.gd")
const LoppedTopsScript := preload("res://gameplay/feel/lopped_tops.gd")
const WokenPropsScript := preload("res://gameplay/feel/woken_props.gd")
const ThreadsScript := preload("res://gameplay/feel/threads.gd")
const SweepLookScript := preload("res://gameplay/feel/sweep_look.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const HeldSoundsScript := preload("res://gameplay/feel/held_sounds.gd")
const CastSoundsScript := preload("res://gameplay/feel/cast_sounds.gd")
const HitRepeatsScript := preload("res://gameplay/feel/hit_repeats.gd")
const BeamSoundsScript := preload("res://gameplay/feel/beam_sounds.gd")
const ElementSoundsScript := preload("res://gameplay/feel/element_sounds.gd")
const CardSoundsScript := preload("res://gameplay/feel/card_sounds.gd")
const CueSizeScript := preload("res://gameplay/feel/cue_size.gd")
const RoomAmbienceScript := preload("res://gameplay/feel/room_ambience.gd")
const BodySoundsScript := preload("res://gameplay/feel/body_sounds.gd")
const BossIntroSoundScript := preload("res://gameplay/feel/boss_intro_sound.gd")
const PickupSoundsScript := preload("res://gameplay/feel/pickup_sounds.gd")
const CueContextScript := preload("res://gameplay/feel/cue_context.gd")
const CuePlanScript := preload("res://gameplay/feel/cue_plan.gd")
const BodyLooksScript := preload("res://gameplay/feel/body_looks.gd")
const FlashTableScript := preload("res://gameplay/feel/flash_table.gd")
const PartyCameraScript := preload("res://gameplay/feel/party_camera.gd")
const EndingShowScript := preload("res://gameplay/feel/ending/ending_show.gd")
const LastFoeShowScript := preload("res://gameplay/feel/ending/last_foe_show.gd")
const FoeMarkersScript := preload("res://gameplay/feel/foe_markers.gd")
const DrawnBossesScript := preload("res://gameplay/feel/drawn_bosses.gd")
const LootMarkersScript := preload("res://gameplay/feel/loot_markers.gd")
const LootLandingsScript := preload("res://gameplay/feel/loot_landings.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const DamageNumberDrawerScript := preload("res://gameplay/feel/damage_number_drawer.gd")
const RisingWordsScript := preload("res://gameplay/feel/rising_words.gd")
const TeammateMarkersScript := preload("res://gameplay/feel/teammate_markers.gd")
const SplitScreenScript := preload("res://gameplay/feel/split_screen.gd")
const EffectsAutoScript := preload("res://gameplay/feel/effects_auto.gd")
const SplitBudgetScript := preload("res://gameplay/feel/split_budget.gd")
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const SeatSpotsScript := preload("res://core/display/seat_spots.gd")
const GatherDoorLooksScript := preload("res://gameplay/feel/gather_door_looks.gd")
const ChamberDoorLooksScript := preload("res://gameplay/feel/chamber_door_looks.gd")
const ChamberDoorSignsScript := preload("res://gameplay/feel/chamber_door_signs.gd")
const PocketPortalLooksScript := preload("res://gameplay/feel/pocket_portal_looks.gd")
const RoomHearingScript := preload("res://gameplay/feel/room_hearing.gd")
const MouthLooksScript := preload("res://gameplay/feel/mouth_looks.gd")
const LockLooksScript := preload("res://gameplay/feel/lock_looks.gd")
const IsleLooksScript := preload("res://gameplay/feel/isle_looks.gd")
const GateBandLooksScript := preload("res://gameplay/feel/gate_band_looks.gd")
const PuzzleLooksScript := preload("res://gameplay/feel/puzzle_looks.gd")
const TrickLooksScript := preload("res://gameplay/feel/trick_looks.gd")
const RuneLooksScript := preload("res://gameplay/feel/rune_looks.gd")
const UnseenDarkScript := preload("res://gameplay/feel/unseen_dark.gd")
const HubDarkScript := preload("res://gameplay/feel/hub_dark.gd")
const DarkHallsScript := preload("res://gameplay/feel/dark_halls.gd")
const IsletRiseScript := preload("res://gameplay/feel/islet_rise.gd")
const HubFolkScript := preload("res://gameplay/feel/hub_folk.gd")
const FolkMarkersScript := preload("res://gameplay/feel/folk_markers.gd")
const FolkBeamsScript := preload("res://gameplay/feel/folk_beams.gd")
const UnseenRoomsScript := preload("res://gameplay/feel/unseen_rooms.gd")
const RimRuinsScript := preload("res://gameplay/feel/rim_ruins.gd")
const SurfScript := preload("res://gameplay/feel/surf.gd")
const WindowWatchersScript := preload("res://gameplay/feel/window_watchers.gd")
const PassersScript := preload("res://gameplay/feel/passers.gd")
const WatchingEyesScript := preload("res://gameplay/feel/watching_eyes.gd")
const OwnPlacesScript := preload("res://gameplay/feel/own_places.gd")
const RoomCreaturesScript := preload("res://gameplay/feel/room_creatures.gd")
const LodgerLooksScript := preload("res://gameplay/feel/lodger_looks.gd")
const RoomNoisesScript := preload("res://gameplay/feel/room_noises.gd")
const HallCandlesScript := preload("res://gameplay/feel/hall_candles.gd")
const LastDoorScript := preload("res://gameplay/feel/last_door.gd")
const DecalPagesScript := preload("res://gameplay/feel/decal_pages.gd")
const UnseenStandingScript := preload("res://gameplay/feel/unseen_standing.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const RoomsViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const TeleportLooksScript := preload("res://gameplay/feel/teleport_looks.gd")
const ViewFadesScript := preload("res://gameplay/feel/view_fades.gd")
const VoidTilesScript := preload("res://gameplay/feel/void_tiles.gd")
const VoidBackdropScript := preload("res://gameplay/feel/void_backdrop.gd")
const RoomTintsScript := preload("res://gameplay/feel/room_tints.gd")
const MouthSymbolsScript := preload("res://gameplay/feel/mouth_symbols.gd")
const PartyMapViewScript := preload("res://gameplay/feel/party_map_view.gd")
const GateMarksScript := preload("res://gameplay/feel/gate_marks.gd")
const HomeMarkScript := preload("res://gameplay/feel/home_mark.gd")
const GateWorldMarksScript := preload("res://gameplay/feel/gate_world_marks.gd")
const KindIconScript := preload("res://gameplay/feel/kind_icon.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const GroundItemsScript := preload("res://gameplay/feel/ground_items.gd")
const CoinsScript := preload("res://gameplay/feel/coins.gd")
const DustPilesScript := preload("res://gameplay/feel/dust_piles.gd")
const BlueprintsScript := preload("res://gameplay/feel/blueprints.gd")
const PlaceLooksScript := preload("res://gameplay/feel/place_looks.gd")
const RuneShrinesScript := preload("res://gameplay/feel/rune_shrines.gd")
const SpecialRoomLooksScript := preload("res://gameplay/feel/special_room_looks.gd")
const ArmoryLooksScript := preload("res://gameplay/feel/armory_looks.gd")
const RewardItemsScript := preload("res://gameplay/feel/reward_items.gd")
const AwayBarsScript := preload("res://gameplay/feel/away_bars.gd")
const StaggerBarsScript := preload("res://gameplay/feel/stagger_bars.gd")
const StatusLooksScript := preload("res://gameplay/feel/status_looks.gd")
const ReelLinesScript := preload("res://gameplay/feel/reel_lines.gd")
const FadeLookScript := preload("res://gameplay/feel/fade_look.gd")
const SheepLooksScript := preload("res://gameplay/feel/sheep_looks.gd")
const WoolWindsScript := preload("res://gameplay/feel/wool_winds.gd")
const GhostLookScript := preload("res://gameplay/feel/ghost_look.gd")
const HoverEndLookScript := preload("res://gameplay/feel/hover_end_look.gd")
const StoppedTimeLookScript := preload("res://gameplay/feel/stopped_time_look.gd")
const GlassLookScript := preload("res://gameplay/feel/glass_look.gd")
const CoverScript := preload("res://gameplay/feel/cover.gd")
const LitShadesScript := preload("res://gameplay/feel/lit_shades.gd")
const ShadeFieldScript := preload("res://gameplay/feel/shade_field.gd")
const CoverRoomsScript := preload("res://gameplay/feel/cover_rooms.gd")
const BedAimScript := preload("res://gameplay/feel/bed_aim.gd")
const TidesScript := preload("res://gameplay/feel/tides.gd")
const GroundLayoutScript := preload("res://gameplay/feel/ground/ground_layout.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const WorldSettleScript := preload("res://gameplay/feel/world_settle.gd")
## Beams on screen per player: one cast makes at most 24 shots (the spell limit),
## so a split fan is drawn whole; past that the player's oldest slot is taken over.
const SHOWN_BEAMS_PER_PLAYER: int = 24
## Four players' beam sprites and the enemies' (one share for every enemy caster, staffs F7).
const SHOWN_BEAM_SLOTS: int = SHOWN_BEAMS_PER_PLAYER * 5
## The share of the beam sprites every enemy's beam takes turns in.
const ENEMY_SHOWN_BEAMS: int = 4
## Beams and rings draw above the room, under the shots (50) and the flashes (20).
const SHOWN_BEAM_Z: int = 18
## The share of a layered body's death motes each of its parts breaks into (boss plan OB8): its parts
## also fly apart whole as a remnant, so fewer motes read as splinters round them.
const REMNANT_MOTE_SHARE: float = 0.5
## Where the spectacle draws (`spectacle.gd`): the motes under the beams and every flash and
## telegraph, the floor marks on the floor under every body, spell light just under the motes.
const MOTE_Z: int = SpectacleScript.MOTE_Z
const MARK_Z: int = SpectacleScript.MARK_Z
const LIGHT_Z: int = SpectacleScript.LIGHT_Z
## How hard the screen jolts as the way home bursts open.
const HOLE_JOLT: float = 0.35
## Flashes on the floor (a quake's cracks, a slam's burst and star: `FlashKind.on_floor`, a cue
## part's `floor`) draw with the floor marks: over the room's floor (`RoomBase.FLOOR_Z`), under
## every body (the wizards and enemies at 0 and up; it was SHOWN_BEAM_Z - 1 and drew over them).
const FLOOR_Z: int = MARK_Z
## Live beams' paths made at once (more are made when core/spells has more: no beam limit, owner
## 2026-10-29), and the most points of each one's drawn path (and its light's, BEAM_POINTS in `spell_light.gd`):
## a homing beam bends from target to target and a bouncing one turns at walls, so it is drawn
## along its path's points; a path with more keeps its ends and its sharpest turns and drops the
## points of its gentlest curves for its look (`BeamLooks._thin`; its hits and turns are the runtime's,
## whole).
const LIVE_BEAM_POINTS: int = 80
const LIVE_BEAMS: int = 64
## How wide a beam that is shown whole (a short beam) is drawn: its core, rim, flares and glow.
const BEAM_TEXTURE_HEIGHT: float = 32.0
## A beam's motes (spell spectacle 2, S6 item 10; the beam shader drew them until then), given off
## as births (`Spectacle.births`, `_beam_motes`): where it lands, BEAM_SPLASH_RATE sparks a second
## (the shader's 6, each about a sixth of a second) thrown back off its end while it is more than
## BEAM_SPLASH_FADE whole; along it, each of its card particles (4, and 2 a card kind, at most
## BEAM_PARTICLES_MOST, as the shader had them) BEAM_PARTICLE_RATE times a second (the shader's 2.5
## to 4), from a random point of it, out to either side.
const BEAM_SPLASH_RATE: float = 36.0
const BEAM_SPLASH_FADE: float = 0.3
const BEAM_PARTICLE_RATE: float = 3.25
const BEAM_PARTICLES_MOST: int = 12

## The registry folder of the rooms (a room's music).
const ROOM_FOLDER: StringName = &"rooms"
## One-shot sounds that can play at once (Audio's world voices, core/audio).
const SOUND_VOICES: int = AudioScript.VOICES
## How often the bodies' phases and the music are looked at (s; `body_sounds.gd`).
const MUSIC_POLL: float = BodySoundsScript.POLL
## The share of the effect slots a frame's hit flashes leave to the rest (casts, kills,
## statuses): `effect_slots` / this (`_flashes_shown`).
const HIT_FLASH_RESERVE: int = 4
## How big a spot of wall one staff's impact look shows on in a frame (`_wall_impact`), in pixels.
const WALL_SPOT: float = 16.0
## The voices a frame's hit sounds may start (`_hit_sounds`): past them each would only cut short
## one of the same frame before it was heard, and the rest stay free for kills, casts and cues.
## Four, a third of the voices (half of the eight there were before the casts' sounds and hints).
const HIT_SOUNDS_PER_FRAME: int = 4
## The hit kinds a carrier's own hit sound plays for (`CarrierCard.hit_sound`: a shot, a ray, a sweep,
## a slam's wave and a pulse's ring); the rest keep their kind's.
const CARD_SOUND_KINDS: Array[StringName] = [&"shot", &"ray", &"swing", &"cut", &"burst"]
## The quietest a dissolving beam's hum plays (decibels), before it ends.
const BEAM_FADE_FLOOR: float = -24.0
## Room for sprites reacting to a hit made at first; every hit sprite flashes (owner,
## 2026-10-31: no limit on interactions), and the room doubles when a crowd needs more, up to the
## largest crowd seen, and is kept.
const REACT_START: int = 64
## Characters that show a status at once (a flash that follows each), and how often the
## statuses are read in seconds.
const STATUS_SLOTS: int = 16
const STATUS_POLL: float = 0.1
## How long a reaction's name rises, in seconds. It is not shown again while the first still rises near
## (`RisingWords.NEAR`); its sound and shake come at most every `CueBase.REACTION_REPEAT` seconds (the
## game's hit-stop counts the same).
const REACTION_NAME_SECONDS: float = 0.75
## The damage a hit spray is sized for (the fire bolt's); more is a bigger spray, less a smaller one.
const SPRAY_REF_DAMAGE: int = 5
const SPRAY_MIN_SIZE: float = 0.7
const SPRAY_MAX_SIZE: float = 1.6
## The flash kinds' folder in the registry (content/flashes; `FlashKind`).
const FLASH_FOLDER: StringName = &"flashes"
## Feel's codes for its flashes (`_flash_kind` of a slot): a kind the flash shader draws from the
## table is FLASH_TABLE + its row; the rest are drawn by shaders of their own, each its code there
## (K_* in core/projectiles/shot_palette.gdshaderinc; an explosion's part less KIND_SHELL in
## `shot_blast.gdshader`). A status's glow (`shot_status.gdshader`) is no kind of content.
const KIND_ARC: int = 14
const KIND_STATUS: int = 15
const KIND_SHELL: int = 16
const KIND_FIREBALL: int = 17
const FLASH_TABLE: int = 256
## The code a table flash's row carries beside its age (any of 0-15 does: the shader reads its kind
## from the row's transform; 15 keeps the age finest where the custom data is kept as half floats).
const FLASH_TABLE_CODE: int = 15
## The codes of the kinds drawn by shaders of their own, by their `draw`.
const DRAW_KINDS: Dictionary = {&"shell": KIND_SHELL, &"fireball": KIND_FIREBALL, &"arc": KIND_ARC}
## The look bit that makes a flash take its colour exactly (a reaction's own colour) instead
## of the palette material it is nearest (kind 30 in the shader, the bit past the enemy ramp's).
const EXACT: int = ProjectileManagerScript.LOOK_ENEMY_RAMP << 1
## Another staff on show plays the cue `staff_swap` (S6, item 9) along the new staff, following the
## body.
const STAFF_SWAP: StringName = &"staff_swap"
## An explosion's parts (the flash kinds `shell` and `fireball`), drawn by `shot_blast.gdshader` in
## a batch of their own; their fragments and rubble are motes and their scorch a floor mark (S3, the
## cues' `motes` and `mark` parts). The square each is drawn in: BLAST_SPAN radii each way (the
## shader's; its seconds are the kinds' own, keep them equal).
const BLAST_SPAN: float = 2.2
## What `_carrier_card_cues_of` answers: the places of a carrier card's cues and radius, and the defaults.
const CUE_CAST: int = 0
const CUE_SHOWN: int = 1
const CUE_IMPACT: int = 2
const CUE_END: int = 3
const CUE_RADIUS: int = 4
const CUE_WIND: int = 5
const CUE_WIND_LOOK: int = 6
const CUE_EXPIRE: int = 7
## No window of a wind-up (`_cue_span`).
const NO_SPAN: Vector3 = Vector3(-1.0, -1.0, -1.0)
const NO_CARRIER_CARD_CUES: Array = [&"cast", &"", &"impact", &"", 0.0, &"wind", &"", &""]
## The cue of a shield's block (combat plays it for a barrier's, Feel for a shot's own shield).
const SHIELD_BLOCK_CUE: StringName = &"shield_block"
## The pixels a step of a hit's spray or puff is (its cue's size is its steps times this: the
## `spray` and `puff` kinds' own step).
const HIT_STEP: float = 12.0
## `play_cue`'s body colour when there is none (alpha 0), and its ramp when not given: the caster's.
const NO_BODY := Color(0.0, 0.0, 0.0, 0.0)
const CASTER_RAMP: int = -100
## A status effect lasts until its status ends (Feel ends it).
const FOREVER: float = 1.0e9
## A discharge arc is drawn along its length (in steps of 4 px, as long as it is: `shot_arc.gdshader`
## reads it from its quad), ARC_MARGIN past each end, ARC_ACROSS across (the shader's).
const ARC_MARGIN: float = 12.0
const ARC_ACROSS: float = 56.0
## The cue of a discharge's arc (`discharge_arc`; content/cues).
const DISCHARGE_ARC: StringName = &"discharge_arc"
## A kept death's sprite flags (`_dead_flags`, perf plan H3d2): centred, flipped.
const DEAD_CENTRED: int = 1
const DEAD_FLIPPED: int = 2
## A status effect's zoom (round a character of about 16 px) and how far above its feet it sits.
const STATUS_ZOOM: int = 2
## The registry folder the element cards a status is shown as are in (`_status_card`).
const STATUS_CARD_FOLDER: StringName = &"spells"
const STATUS_RISE: float = 8.0
## A beam is drawn this wide (its core, rim, flares and glow; `shot_beam.gdshader`'s mode 1).
const BEAM_WIDTH: float = 16.0
## How far a beam's quad reaches past each end, so its flares are whole (the shader's beam_lead).
const BEAM_LEAD: float = 8.0
## The most infusions a live beam hands its look (the shader's `beam_infusions[8]`); more are left
## out of its drawing only.
const BEAM_INFUSIONS_MOST: int = 8
const FLASH_Z: int = 50
## The flash quad is the shot shader's grid times the zoom (LOOK_GRID in core/projectiles).
const FLASH_GRID: float = 24.0
const FLASH_STRIDE: int = 16
## The age code beside a flash's kind: TRACE_FROM + TRACE_SPAN x how far through it is. A row's
## transform carries two more numbers in its unused floats (full precision, where the custom data
## may be kept as half floats): its table row (a table kind's, else 0) and how much it lights the
## room at its start (0 for a flash that does not: `_flash_light`; spell light reads it).
const FLASH_FROM: float = 0.02
const FLASH_SPAN: float = 0.42
## The quad kinds of a flash's mesh (`flash_mesh`; Q_* in `shot_flash.gdshader`): its light, a
## poof's clouds and its flash. A flash's sparks and card particles are motes, thrown by its
## cue's motes parts (S6, item 3), not quads of its mesh.
const FLASH_Q_LIGHT: int = 0
const FLASH_Q_CLOUD: int = 3
const FLASH_Q_SHAPE: int = 4
## The mesh's quads in drawing order, as (kind, slots, 1 when the slots run backwards): the light
## first, then the clouds (the first on top), the flash last: 4 clouds.
## The blast mesh's quads (`blast_mesh`; Q_* in `shot_blast.gdshader`): its light, then
## BLAST_PIECES pieces (chunks, lobes, puffs, embers), each part using what it needs.
const BLAST_Q_LIGHT: int = 0
const BLAST_Q_PIECE: int = 1
const BLAST_PIECES: int = 22
const BLAST_QUADS: Array[Vector3i] = [
	Vector3i(BLAST_Q_LIGHT, 1, 0),
	Vector3i(BLAST_Q_PIECE, BLAST_PIECES, 0),
]
const FLASH_QUADS: Array[Vector3i] = [
	Vector3i(FLASH_Q_LIGHT, 1, 0),
	Vector3i(FLASH_Q_CLOUD, 4, 1),
	Vector3i(FLASH_Q_SHAPE, 1, 0),
]
## How long a muzzle flash is compared with its width.
## The biggest camera kick in pixels, however fast the casting.
const MAX_KICK_PIXELS: float = 4.0
## The cues of a possession starting and ending, on the possessed body (`possess_started`,
## `possess_ended`; content/cues).
const POSSESS_START: StringName = &"possess_start"
const POSSESS_END: StringName = &"possess_end"
## The cue of a boss's entrance, on its body as its banner shows (`boss_shown`, boss plan OB16). A
## boss with an intro has its overlay's sounds instead (`boss_intro_sound.gd`,
## docs/milestones/boss-intro.md, rule 8), and this cue only when no intro played for it (the run's
## rule off, a boss a phase called: `BossIntroWait`).
const BOSS_INTRO: StringName = &"boss_intro"
## How much quieter an enemy's cast sounds than a wizard's (decibels; the owner, 2026-11-18: an
## audio telegraph, under the players' own).
const ENEMY_CAST_VOLUME: float = -6.0
## The cue a broken wind-up plays on its staff tip (`cast_interrupted`, gameplay/combat/README.md,
## "Stagger"), and the one a daze plays over its body (`actor_dazed`).
const WIND_BROKEN_CUE: StringName = &"wind_broken"
const DAZED_CUE: StringName = &"dazed"
## The sound of a cast whose carrier card names none of its own (`cast_sounds.gd`).
const CAST_SOUND: StringName = CastSoundsScript.FALLBACK

## Feel's code by effect family (gameplay/feel/README.md, "Feel's jobs"): each an Object of its own
## that works on Feel's members, its containers through aliases of its own (`_link_jobs`), made
## first so a setter that runs early finds them, and freed with Feel.
var _job_flashes: FeelFlashes = FeelFlashes.new()
var _job_cues: FeelCues = FeelCues.new()
var _job_hits: FeelHits = FeelHits.new()
var _job_statuses: FeelStatuses = FeelStatuses.new()
var _job_beams: FeelBeams = FeelBeams.new()
var _job_casts: FeelCasts = FeelCasts.new()
var _job_view: FeelView = FeelView.new()
## The services. Only tests set these, before adding the node; otherwise the
## autoloads are used.
var events: EventsScript = null
## The Audio service every sound plays on (core/audio; docs/milestones/sound.md, section 5): Feel
## decides what plays and when, Audio how. Only tests set it, before adding the node; otherwise the
## `Audio` autoload is used.
var audio: AudioScript = null
## The registry and the projectile manager are handed on to the spectacle whenever they change.
var registry: RegistryScript = null:
	set(value):
		registry = value
		_status_cards.clear()
		if _status_looks != null:
			_status_looks.take_looks(value)
		if _flash_node != null:
			_job_flashes._read_flash_kinds()
		if _spectacle != null:
			_spectacle.registry = value
		if _islet_rise != null:
			_islet_rise.setup(_hub_dark.field(), value)
		if _ending != null:
			_ending.art.registry = value
		if _hub_folk != null:
			_hub_folk.setup(value)
		if _place_looks != null:
			_place_looks.setup(value)
		if _folk_beams != null:
			_folk_beams.setup(value, _play, _wizard_places)
		if _numbers != null:
			_numbers.registry = value
		if _intro_sound != null:
			_intro_sound.registry = value
		if _armory != null:
			_armory.registry = value
		_card_sounds.registry = value
		if _ambience != null:
			_ambience.registry = value
		_hearing.registry = value
		if _locks != null:
			_locks.registry = value
		if _chamber_doors != null:
			_chamber_doors.registry = value
		if _tricks != null:
			_tricks.registry = value
		if _lodgers != null:
			_lodgers.registry = value
		if _spawn_look != null:
			_spawn_look.forget_styles()
## The projectile manager (typed, so its `impact_*` facts are read as members: every hit and every
## shot's end reads them; performance, 2026-11-02).
var projectiles: ProjectileManagerScript = null:
	set(value):
		projectiles = value
		if _spectacle != null:
			_spectacle.projectiles = value
## The combat autoload, asked only `status_left(enemy, id)` to know when a status ends.
var combat: Node = null
## The spell runtime, asked only for its live beams (`beam_*`) to draw them every frame.
var spells: Node = null
## The actor table, which says the ramp, seat and budget of a caster (actors G3b). Only tests set
## it; otherwise the "Actors" autoload.
var actors: ActorsScript = null
## The frames service (core/sim/frames.gd), asked only which seats are played on this machine
## (the party camera); null looks for the "Frames" autoload.
var frames: FramesScript = null
## The input manager, asked only whether a seat of this machine holds the map (`party_map_view.gd`);
## null looks for the "PlayerInput" autoload.
var input: InputManagerScript = null
## The "Actors" autoload once found (`_actor_table`), while it is still there.
var _auto_actors: ActorsScript = null
## The "Actors" autoload as `_ready` found it, never set again: the moments' (`_moment_table`).
var _moment_actors: ActorsScript = null
## Tests turn this off: Feel steps only when the test calls `step` (no real clock in `_process`).
var drive_engine: bool = true
## A benchmark's fixed clock (tests/benchmark/fixed_steps.gd): while above 0, every drawn frame is
## this many seconds of the view (the camera's easing, the motes, the reveals), as the Tick runs one
## tick a frame, so what is drawn is the same every run; 0: the real clock. Never set by the game.
var fixed_view_delta: float = 0.0
## The stress benchmark turns this off to time a scene without hit particles (the bursts are
## skipped as when the pool is empty; flashes, numbers and sound stay).
var particles_enabled: bool = true:
	set(value):
		particles_enabled = value
		if _spectacle != null:
			_spectacle.particles_enabled = value

var preset: FeelPresetScript = null
## The setting: no loot flashes (the pause menu's "Flashes" switch beside screen shake, saved by
## core/save; for photosensitivity). View only.
var flash_enabled: bool = true
var shake_enabled: bool = true:
	set(value):
		shake_enabled = value
		if not value:
			_trauma = 0.0
			_kick = Vector2.ZERO
			_job_view._reset_camera()
## The last hit `FeelHits._damage` gave its flash, hold and sound, by the hit actor's id: the
## frame (a physics frame, or a row's tick) and Feel's step (`_steps`), the body (instance id), the attacker and the kind.
## Another hit with all of them the same (no time has passed for Feel or the game) would only do
## them again: the flash is restarted to the same time, the hold is refused for
## both bodies (each rests from the first), and the same sound would start on the next voice in the
## same frame. So it skips them (a crowd of shots on one body: docs/DECISIONS.md, 2026-11-02).
var _juiced_frame: PackedInt64Array = PackedInt64Array()
var _juiced_step: PackedInt64Array = PackedInt64Array()
## Feel's steps so far (`step`).
var _steps: int = 0
## A benchmark's look at where a step goes (`profile_parts`): microseconds summed a part of
## `PROFILE_PARTS`, by the clock it hands (`profile_clock`), as the Tick's `step_profile`; empty
## (the default) times nothing.
var step_profile: PackedInt64Array = PackedInt64Array()
var profile_clock: Callable = Callable()
var _profile_since: int = 0
var _juiced_body: PackedInt64Array = PackedInt64Array()
var _juiced_by: PackedInt32Array = PackedInt32Array()
var _juiced_kind: Array[StringName] = []
## Current offset applied to the camera.
var shake_offset: Vector2 = Vector2.ZERO

## Shake strength, 0 to 1.
var _trauma: float = 0.0
var _camera: Camera2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The effect slot, spot and sound voice of the latest plain hit since the last step, so a
## kill at the same spot upgrades them instead of using a second slot and sound.
var _hit_slot: int = -1
var _hit_position: Vector2 = Vector2.INF
var _hit_voice: int = -1
## What each held sound is for and when it ends (`held_sounds.gd`, boss plan OB15); Audio plays them.
var _cast_sounds: CastSoundsScript = null
var _held: HeldSoundsScript = null
## The sounds the spell cards name, read once, shared by the cast sounds, the hits and the beams.
var _card_sounds: CardSoundsScript = CardSoundsScript.new()
## A live beam's hum and its infusions' loops (`beam_sounds.gd`).
var _beam_sounds: BeamSoundsScript = null
## The elements' voices in hits and the loops of the statuses on bodies (`element_sounds.gd`).
var _element_sounds: ElementSoundsScript = ElementSoundsScript.new()
## The room in play's sound under the music (atmosphere D, `room_ambience.gd`): which, and its accents.
var _ambience: RoomAmbienceScript = null
## What the bodies sound of their own: their phases' held sounds and cues, and the music they and the
## room ask for (`body_sounds.gd`).
var _body_sounds: BodySoundsScript = null
## The boss intro's two cues, played while the tree is paused for it, and what holds a boss with an
## intro's entrance cue back until it is known whether its intro played.
var _intro_sound: BossIntroSoundScript = null
## Each kind of pickup's sound (`pickup_sounds.gd`).
var _pickup_sounds: PickupSoundsScript = PickupSoundsScript.new()
var _intro_wait: BossIntroWait = BossIntroWait.new()
## The sound the death cue being played sounds in place of its own (an enemy's `death_sound`), read
## once by the next `play_cue` (so a cue its parts play does not take it).
var _sound_instead: StringName = &""
## The tag of the move whose staff's `move_cue` plays now (0: none): its held parts last the move.
var _cue_move: int = 0
## Hit reactions: the sprite, the scale it had, and seconds left (parallel arrays, the first
## `_react_count` in use; they grow to the largest crowd seen and never shrink, so a busy frame
## allocates only the first time). Instance ids, not references: a sprite may be freed while it
## waits, and an array cannot hold a freed object. `_react_actor` is the actor id of each (-1 for a
## body that is no actor), and `_react_of_actor` the reaction of each actor id (checked against its
## sprite), so a hit finds its reaction without searching a thousand.
var _react_count: int = 0
var _react_actor: PackedInt32Array = PackedInt32Array()
var _react_of_actor: PackedInt32Array = PackedInt32Array()
var _react_sprites: PackedInt64Array = PackedInt64Array()
var _react_scale: PackedVector2Array = PackedVector2Array()
var _react_written: PackedVector2Array = PackedVector2Array()
var _react_left: PackedFloat32Array = PackedFloat32Array()
## Per reaction: its length in seconds and its squash (a hit squashes wide and low, a
## cast thin and tall, which is negative).
var _react_total: PackedFloat32Array = PackedFloat32Array()
var _react_amount: PackedFloat32Array = PackedFloat32Array()
var _hit_flash_material: ShaderMaterial = null
## Every beam on screen, live and shown whole, drawn as one merged shape a look shader (the owner,
## 2026-11-27; `beam_union.gd`): {Shader: BeamUnion}, one made the first time a shader draws a beam
## and kept (nearly always one: the beam card's look).
var _beam_unions: Dictionary = {}
## Each carrier card's own look as an area of Feel draws it, asked of Spells once and kept
## (`_carrier_card_look_of`; docs/milestones/card-looks.md): {Carrier.LOOK_BEAM or LOOK_SWING: {card id:
## CardLook}}. Beams' and swing trails' materials take its shader. Feel reads no card field.
var _carrier_card_looks: Dictionary = {}
## The swings' trails (`swing_trails.gd`, melee I4), drawn from `Spells`' live swings every frame.
var _swing_trails: SwingTrailsScript = null
## The stand-ins of swings and slams no staff holds (`stand_ins.gd`), drawn from what `Spells` says
## is live every frame.
var _stand_ins: StandInsScript = null
## The Pulses' rings (`pulse_rings.gd`, props W9a): motes along each live ring's edge, every frame,
## from one typed read of them (`SpellsView.pulses`, a `PulseView`).
var _pulse_rings: PulseRingsScript = PulseRingsScript.new()
## The balls of smoke on those that are of smoke (`smoke_rings.gd`), motes or none.
var _smoke_rings: SmokeRingsScript = null
## No rings: what the rings' look is stepped with while Feel has no spell runtime.
var _no_rings: PulseView = PulseView.new()
## The lobs in the air (`lob_looks.gd`, the Lob card): each ball up its arc, its shadow and where it
## lands, every frame, from one typed read of them (`SpellsView.lobs`, a `LobView`).
var _lob_looks: LobLooksScript = null
## The strikes a body calls down (`sky_strikes.gd`), in place of their card's bolt.
var _sky_strikes: SkyStrikes = null
## The storms over the rooms that have one (`storm_weather.gd`), lit by those strikes.
var _storms: StormWeather.Laying = StormWeather.Laying.new()
## The rings a boss crows out over such a room (`storm_rings.gd`), and ball lightning (`orb_looks.gd`).
var _storm_rings: StormRings = StormRings.new()
var _orb_looks: OrbLooks = null
## The thunderbolts (`thunderbolt_looks.gd`, the Thunderbolt card): each bolt from the sky, its
## ground and its infusions' flourishes, every frame, from one typed read of them
## (`SpellsView.bolts`, a `ThunderboltView`).
var _thunderbolt_looks: ThunderboltLooksScript = null
## The bells (`bell_looks.gd`, the Bell card), read each frame through the spell runtime's view
## (`SpellsView.bells`, a `BellView`).
var _bell_looks: BellLooksScript = null
## The arcs between fenced shots (`fence_looks.gd`, the Fence card), and their hums (`fence_sounds.gd`).
var _fence_looks: FenceLooksScript = null
var _fence_sounds: FenceSoundsScript = FenceSoundsScript.new()
## The saw discs rolling (`saw_looks.gd`, the Saw Disc card): each disc turning, its sparks where it
## grinds a wall, every frame, from one typed read of them (`SpellsView.saws`, a `SawView`).
var _saw_looks: SawLooksScript = null
## The ropes a weaving whip has out (`rope_looks.gd`, Spiral on a Whip).
var _rope_looks: RopeLooksScript = null
## The balls smashes have out on their chains (`smash_looks.gd`, a wizard's Flail).
var _smash_looks: SmashLooksScript = null
## The floor broken and the smear left by heavy landings (`slam_slabs.gd`).
var _slam_slabs: SlamSlabsScript = null
## The wisps (`wisp_looks.gd`, the Wisp Swarm card): each a soft flickering mote that fades in and
## out, every frame, from one typed read of them (`SpellsView.wisps`, a `WispView`).
var _wisp_looks: WispLooksScript = null
## The open portals' gates (`PortalLookScript`), drawn every frame from one typed read of them
## (`SpellsView.portals`, a `PortalView`).
var _portal_look: PortalLookScript = null
## The spectacle (`spectacle.gd`): motes, floor marks, spell light and their settings.
var _spectacle: SpectacleScript = null
## The ground cover (ground cover GC3): one view a room (`cover_rooms.gd`, each a `cover.gd`;
## connected biomes CB3b), at the floor marks' z, before the spectacle in the tree, so the marks lie
## over it.
var _cover_rooms: CoverRoomsScript = null
## The long shades of what stands in the rooms that name a low light (`lit_shades.gd`).
var _lit_shades: LitShadesScript = null
## What those rooms' lights do not reach, as the floor and the bodies ask it (shade_field.gd).
var shade_field: ShadeFieldScript = ShadeFieldScript.new()
## What each seat's aim says about the flower beds on its line (`bed_aim.gd`).
var _bed_aim: BedAimScript = null
## The waves running in over a shore (BJ1; `tides.gd`), over the cover, under the marks.
var _tides: TidesScript = null
## The flat looks' version last handed to the light as readers (`CoverRooms.flats_version`).
var _floor_readers_version: int = -1
## The room's ground, drawn again from its shape as it is laid out (`ground/ground_layout.gd`,
## connected biomes CB4).
var _ground_layout: GroundLayoutScript = null
## The laid pieces' slow looks (their ground drawn again, their mists), drawn nearest the picture
## first (`laid_looks.gd`, open world OW10 "No hitch"): the ground's and the spectacle's.
var _laid_looks: LaidLooksScript = null
## A new world's looks near the picture finished behind the loading screen (`world_settle.gd`).
var _world_settle: WorldSettleScript = WorldSettleScript.new()
## The wizards' places a frame for the laid looks' look-ahead (`_wizard_places`; scratch, one a seat).
var _ahead_points: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
## The look of a fall into a hole (hub rework HR-H2), drawn from the bodies' state, and its motes'
## thrower (made once).
var _fall_look: FallLook = FallLook.new()
## The departure's beams (the owner, 2026-12-04): each wizard turned into a beam of light shooting up
## off the view as the party departs for a run (a child, over the bodies), and its motes' thrower.
var _departure_rise: DepartureRise = null
## The staffs sent home (kept staffs KS3): `SendoffFlights`.
var _sendoff_flights: SendoffFlights = null
## The staffs on the hub's rack and who took one along (kept staffs KS4, `rack_looks.gd`).
var _rack_looks: RackLooks = null
## The Staffsmith at his anvil in the hub (`smith_looks.gd`).
var _smith_looks: SmithLooks = null
var _heartwood_rise: HeartwoodRise = null
var _rise_motes: Callable = Callable()
## The hub's dark, the awakening's rings and the reveal (hub awakening HA5, `hub_dark.gd`), made in
## `_ready` and stepped first each frame (its shake joins Feel's).
var _hub_dark: HubDarkScript = null
## What shows over the dark of a hall that starts black (`dark_halls.gd`).
var _dark_halls: DarkHallsScript = null
## The hub's islets, their rise and their bridges of runes (meta progression MP7, `islet_rise.gd`).
var _islet_rise: IsletRiseScript = null
## The hub's folk at the coast, walking and at their places, and a folk freed rising in its beam (meta
## progression MP8: `hub_folk.gd`, `folk_beams.gd`).
var _hub_folk: HubFolkScript = null
## Who of them calls from out of the picture, at its edge (`folk_markers.gd`).
var _folk_markers: FolkMarkersScript = null
var _folk_beams: FolkBeamsScript = null
## Feel's parts and measure named to the developer's view (`feel_dev_parts.gd`; the performance
## overlay's switches), made in `_ready`.
var _dev_parts: FeelDevPartsScript = null
## The look of a jump (`LeapLook`): a body in the air drawn up its arc, stepped once a frame.
var _leap_look: LeapLook = LeapLook.new()
## The bodies near the views, gathered once a frame (`near_bodies.gd`): what the per-body looks walk
## (the jump, the shadows, the light's blockers, the dark's hiding) instead of every body of the world.
var _near_bodies: NearBodiesScript = NearBodiesScript.new()
## What the tall props near hide of all that flies (`prop_tops.gd`).
var _prop_tops: PropTopsScript = PropTopsScript.new()
## The places near the views, gathered once a frame (`near_places.gd`): the mouths, their signs and
## the rooms out of view read a far place only on its turn.
var _near_places: NearPlacesScript = NearPlacesScript.new()
var _fall_motes: Callable = Callable()
## The look of an enemy spawning (enemy spawning EA2: a mark on the floor, then the body rising out of
## it), drawn from the bodies' state; a node at the floor marks' z, under the bodies (made in `_ready`).
var _spawn_look: SpawnLook = null
## The ground a boss with an entrance comes out of (`EntranceLook`, `BossEntrance`).
var _entrance_look: EntranceLook = null
## Dead bosses on their way into the ground (`Burials`, `BossBurial`).
var _burials: Burials = null
## The night a boss brings (`PhaseLook.night`).
var _boss_night: BossNight = BossNight.new()
## The players' rings under a boss that can cover them.
var _party_rings: PartyRings = null
## Bodies that fade out and in again elsewhere (`fade_look.gd`).
var _fade_look: FadeLookScript = null
## Bodies that are sheep for a while (`sheep_looks.gd`).
var _sheep_looks: SheepLooksScript = null
## The wool gathering at the staff tip of who is about to turn somebody into one (a cue's `wool` part).
var _wool_winds: WoolWindsScript = null
## Bodies that got up again as ghosts (`ghost_look.gd`).
var _ghost_look: GhostLookScript = null
## The sign that a hover for a while is about to end (`hover_end_look.gd`).
var _hover_end_look: HoverEndLookScript = null
## Time standing still: the watch's face, the drained enemies, the dust (`stopped_time_look.gd`).
var _stopped_time_look: StoppedTimeLookScript = null
## The Singing Glass over its user's head as it is used (`glass_look.gd`).
var _glass_look: GlassLookScript = null
## The clock the status looks are drawn by: Feel's, but still while time stands still.
var _status_clock: float = 0.0
## The party's camera: it holds this machine's wizards (`Frames.seats_here`), eased as it is drawn.
var party_camera: PartyCameraScript = PartyCameraScript.new()
## The telegraph lanes of casts winding up (`lane` cue parts; docs/milestones/cast-timing.md, T6b).
var _lanes: LanesScript = null
## What dead layered bodies leave: their parts flying apart (boss plan OB8, `remnants.gd`).
var _remnants: RemnantsScript = null
## The run's ending, drawn (`ending/ending_show.gd`).
var _ending: EndingShowScript = null
## How the one after the run's last boss comes (`ending/last_foe_show.gd`).
var _last_foe: LastFoeShowScript = null
## Props a black hole swallowed, falling into it (H8, `swallowed_props.gd`).
var _swallowed: SwallowedPropsScript = null
## Props an add woke from, fading out as it rises (`woken_props.gd`).
var _woken: WokenPropsScript = null
## The tops cut off props, flying (`lopped_tops.gd`).
var _lopped: LoppedTopsScript = null
## The threads between a body and those that lend it an element or hold it (`threads.gd`).
var _threads: ThreadsScript = null
## The brushstrokes and the dust of bodies that sweep (`sweep_look.gd`).
var _sweeps: SweepLookScript = null
## Every actor's damage numbers (`damage_number_drawer.gd`, props W5).
var _numbers: DamageNumberDrawerScript = null
## The markers at the screen's edge for teammates in none of this machine's views
## (`teammate_markers.gd`).
var _markers: TeammateMarkersScript = null
## The markers at a view's edge for the foes of a fight out of it (`foe_markers.gd`; the owner,
## 2026-11-23).
var _foe_markers: FoeMarkersScript = null
## Loot's name labels, edge markers and flashes (`loot_markers.gd`; docs/milestones/run-loop.md, RL1),
## and the sounds of loot landing and chests bursting open (`loot_landings.gd`).
var _loot_markers: LootMarkersScript = null
var _loot_landings: LootLandingsScript = LootLandingsScript.new()
## The Voronoi split screen (connected biomes CB6, `split_screen.gd`): this machine's wizards in a
## view each group once they no longer fit in one picture. Stepped after the party camera.
var split_screen: SplitScreenScript = null
## How it splits (`SplitScreenSetting`; `set_split_mode`): the Voronoi split by default.
var split_mode: int = SplitScreenSetting.DEFAULT
## The "Effects" setting (`EffectsSetting`; `set_effects_mode`). HIGH, a fixed row, until told (the
## pause menu always tells, its default Auto), so tests and benchmarks, whose frames are not the
## machine's, draw the look the owner chose. Read only.
var effects_mode: int = EffectsSetting.HIGH
## The "Effects: Auto" watcher (`effects_auto.gd`): stepped every drawn frame; its row is drawn while
## `effects_mode` is AUTO. The one place the effects' row is chosen; the split screen's budget
## (`split_budget.gd`) only adds its own fallbacks on top while split, and holds it from rising.
var effects_auto: EffectsAutoScript = EffectsAutoScript.new()
## Seconds until the display's shortest frame is read again, and the split budget's rung last frame.
var _floor_wait: float = 0.0
var _rung_seen: int = 0
## The split camera's HUD corners last sent to the HUD (`hud_corners_changed`), by its count.
var _corners_sent: int = 0
## The one picture as views (`ScreenViews.set_single`), for the markers while the screen is not split.
var _one_view: ScreenViewsScript = ScreenViewsScript.new()
## This machine's views in layout pixels, for the markers' layer (`_marker_layer`, drawn at the
## picture's scale: core/display/picture_grid.gd).
var _layout_views: ScreenViewsScript = ScreenViewsScript.new()
## Where each seat's wizard is drawn, for the HUD's prompts over the wizard (`SeatSpots`, published on
## the root viewport while Feel is in the tree, written every frame by `FeelView._write_seat_spots`).
var _seat_spots: SeatSpotsScript = SeatSpotsScript.new()
var _marker_layer: CanvasLayer = null
## A biome's gather doors, its gate and the portal home (connected biomes CB7, `gather_door_looks.gd`).
var _gather_doors: GatherDoorLooksScript = null
## A chamber run's doors, and the sign of each on every view (CH3, `chamber_door_looks.gd`,
## `chamber_door_signs.gd`).
var _chamber_doors: ChamberDoorLooksScript = null
var _chamber_signs: ChamberDoorSignsScript = null
## The pocket worlds' portals (open-world OW13, `pocket_portal_looks.gd`).
var _pocket_portals: PocketPortalLooksScript = null
## A biome's pieces as this machine hears them (connected biomes CB12, `room_hearing.gd`): which
## places Audio plays from, and the room the music and the bed follow.
var _hearing: RoomHearingScript = RoomHearingScript.new()
## A biome's bridge mouths (shimmer, flare, seal: `mouth_looks.gd`), its key doors and secret rocks
## (`lock_looks.gd`) and the dark over its unvisited rooms (`unseen_dark.gd`; CB12).
var _mouths: MouthLooksScript = null
var _locks: LockLooksScript = null
## The band gates: thorn vines, heavy blocks, dark ways and holes (`gate_band_looks.gd`, open-world OW5b).
var _gate_bands: GateBandLooksScript = null
## The islands across a gap: wards, plates, bridges, keepers (`isle_looks.gd`, docs/milestones/across-the-void.md).
var _isles: IsleLooksScript = null
var _floor_break_look: FloorBreakLook = null
## The puzzle rooms' boards (`puzzle_looks.gd`, open-world OW6).
var _puzzles: PuzzleLooksScript = null
## The Magician's rooms (`trick_looks.gd`, docs/milestones/magician.md).
var _tricks: TrickLooksScript = null
## A biome's secret runes (`rune_looks.gd`; the owner, 2026-11-20).
var _runes: RuneLooksScript = null
var _unseen: UnseenDarkScript = null
## What the rooms nobody has entered hold, not drawn under their dark (`unseen_rooms.gd`; the owner,
## 2026-11-21).
var _unseen_rooms: UnseenRoomsScript = UnseenRoomsScript.new()
## Each laid room's decals (the candles, a torch) drawn from one page each (`decal_pages.gd`).
var _rim_ruins: RimRuinsScript = RimRuinsScript.new()
## The sea at rest along the rooms' shores (`surf.gd`).
var _surf: SurfScript = SurfScript.new()
## The wizard's shadow in the castle gardens' windows (`window_watchers.gd`).
var _window_watchers: WindowWatchersScript = WindowWatchersScript.new()
## The wizard going by behind his castle's arches (`passers.gd`), the eyes in its rooms' art (`watching_eyes.gd`), and
## what lives in it (`room_creatures.gd`).
var _passers: PassersScript = PassersScript.new()
var _watching_eyes: WatchingEyesScript = WatchingEyesScript.new()
## The places in a room's art shaped like the players' staffs (`own_places.gd`).
var _own_places: OwnPlacesScript = OwnPlacesScript.new()
var _room_creatures: RoomCreaturesScript = RoomCreaturesScript.new()
## Who lives in the castle's big teacup (`lodger_looks.gd`).
var _lodgers: LodgerLooksScript = null
## The small sounds they and a room's art make (`room_noises.gd`), and how much of a dark hall is lit (`hall_candles.gd`).
var _room_noises: RoomNoisesScript = RoomNoisesScript.new()
var _hall_candles: HallCandlesScript = HallCandlesScript.new()
## The developer menu's Sounds (`sound_desk.gd`): made, and its script loaded, the first time it is opened.
var _sound_desk: Node = null
## The door of the world's last place, where a room draws one (`last_door.gd`).
var _last_door: LastDoorScript = LastDoorScript.new()
var _decal_pages: DecalPagesScript = DecalPagesScript.new()
## What stands there, hidden one by one (the owner, 2026-11-21, on #899): the bodies and the rooms'
## mists (`unseen_standing.gd`), and the looks that draw what lies on the floor, each told the dark's
## mask (`UnseenDark.mask`) and, but for those drawing an item a thing (`PlaceItems`: drawn again every
## frame near a view), drawn again whenever it changes (`_masked_looks`, the mask's changes they were
## drawn for).
var _unseen_standing: UnseenStandingScript = UnseenStandingScript.new()
var _masked_looks: Array[CanvasItem] = []
var _masked_for: int = -1
## The one picture's box as the party camera stands this frame, for `_unseen_rooms` (`_rooms_seen`).
var _rooms_seen_box: RoomsViewBoxesScript = RoomsViewBoxesScript.new()
## Where a wizard teleported from the Y map left: a column of its light narrowing away (`teleport_looks.gd`).
var _teleports: TeleportLooksScript = null
## Each view darkened by its own seats' short fade round a far move (`view_fades.gd`, Flow's `MoveFade`).
var _view_fades: ViewFadesScript = null
## The tiles of motes under a Void Step's wearer on the void (`void_tiles.gd`), and the callable that
## throws their glow's motes (`_throw_void_motes`).
var _void_tiles: VoidTilesScript = null
var _void_motes: Callable = Callable()
## The black void under a biome's slabs (`void_backdrop.gd`; the owner, 2026-11-19).
var _void: VoidBackdropScript = null
## Each room's own light tinted by its kind (`room_tints.gd`; CB12b), onto the spell light.
var _tints: RoomTintsScript = null
## What each mouth tells of the room behind it, and the held Y map (connected biomes CB9).
var _mouth_symbols: MouthSymbolsScript = null
var _party_map: PartyMapViewScript = null
## The gates' need marks the Y map draws (open-world OW4, `gate_marks.gd`).
var _gate_marks: GateMarksScript = null
## The open portal home the Y map marks (`home_mark.gd`).
var _home_mark: HomeMarkScript = null
## The same marks over the key doors and rocks in the world (`gate_world_marks.gd`).
var _gate_world_marks: GateWorldMarksScript = null
## The items on the ground (`ground_items.gd`, items I6).
var _ground_items: GroundItemsScript = null
## The coins on the floor (`coins.gd`, connected biomes CB10).
var _coins: CoinsScript = null
## The piles of Runedust on the floor (`dust_piles.gd`, meta progression MP5b).
var _dust_piles: DustPilesScript = null
## The blueprints on the floor (`blueprints.gd`, meta progression MP9).
var _blueprints: BlueprintsScript = null
## The islets' places' looks (`place_looks.gd`, meta progression MP9: the blueprint table).
var _place_looks: PlaceLooksScript = null
## The Rune Hollows' shrines (`rune_shrines.gd`, meta progression MP5c).
var _rune_shrines: RuneShrinesScript = null
## The shops' shelves, the fountains' pools and the keys on the floor (`special_room_looks.gd`,
## connected biomes CB11).
var _special_rooms: SpecialRoomLooksScript = null
## The hub's Armory: each stand's build's staffs, its play word and the seats' picks (`armory_looks.gd`,
## run loop RL8).
var _armory: ArmoryLooksScript = null
## The players' reward items on the floor (`reward_items.gd`; the owner's ask of 2026-11-19).
var _reward_items: RewardItemsScript = null
## The health bars over wizards whose seat drives another body (`away_bars.gd`, items I8).
var _away_bars: AwayBarsScript = null
## The stagger meters' bars under bodies and the dazes over their heads (`stagger_bars.gd`).
var _stagger_bars: StaggerBarsScript = null
## The statuses drawn on their bodies (`status_looks.gd`).
var _status_looks: StatusLooksScript = null
## The lines of the bodies the Reel card draws in (`reel_lines.gd`).
var _reel_lines: ReelLinesScript = null
## Where the bodies with a bar are drawn on the screen, for the HUD (`boss_drawn`).
var _drawn_bosses: DrawnBossesScript = DrawnBossesScript.new()
## Its settings, read through Feel (read only; their `set_*` below).
var mote_cap: int:
	get:
		return _spectacle.mote_cap if _spectacle != null else MoteCap.default_cap()
var mote_density: float:
	get:
		return _spectacle.mote_density if _spectacle != null else MoteDensity.DEFAULT
var floor_marks: bool:
	get:
		return _spectacle.floor_marks if _spectacle != null else FloorMarks.default_on()
var spell_light: bool:
	get:
		return _spectacle.spell_light if _spectacle != null else SpellLightSetting.default_on()
## The players of a cue's parts by part type, each [player, prepare] (`add_cue_part`; a part with no
## `part` is a `flash`), the cues read for playing by id (`CuePlan`, `_plan_of`), the cue contexts
## kept for them (one per depth of a cue played inside a cue's part), and the parts of a type no
## player plays, skipped (`unknown_cue_parts`, warned once per type).
var _cue_parts: Dictionary = {}
var _cue_plans: Dictionary = {}
var _cue_contexts: Array[CueContextScript] = []
var _cue_depth: int = 0
var unknown_cue_parts: int = 0
## The slot of the last flash a cue's part showed (-1 for none): a hit's spray, whose sound a kill
## at its spot silences (`_hit_slot`).
var _cue_flash: int = -1
var _unknown_part_warned: Dictionary = {}
## The live beams' look: each drawn along its path into its union, with its motes (`BeamLooks`).
var _beam_looks: BeamLooks = BeamLooks.new()
## The beams that ended early, dying out, and those that change their infusions (`BeamFades`).
var _beam_fades: BeamFades = BeamFades.new()
## Beams shown whole (in slots made once) and their paths of two points: the look shader each is
## drawn by, seconds left and in all, the owner's body tint and the beam's length in pixels.
var _shown_beam_shader: Array[Shader] = []
var _shown_beam_paths: Array[PackedVector3Array] = []
var _shown_beam_left: PackedFloat32Array = PackedFloat32Array()
var _shown_beam_total: PackedFloat32Array = PackedFloat32Array()
var _shown_beam_body: PackedColorArray = PackedColorArray()
var _shown_beam_length: PackedFloat32Array = PackedFloat32Array()
## Each one's motes: its caster's shader ramp (`_beam_ramp`), its look, its tint and its spell's tag.
var _shown_beam_ramp: PackedInt32Array = PackedInt32Array()
var _shown_beam_look: PackedInt32Array = PackedInt32Array()
var _shown_beam_tint: PackedColorArray = PackedColorArray()
var _shown_beam_tag: PackedInt64Array = PackedInt64Array()
var _next_shown_beam: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## The reactions' names and the notes over the downed, rising (rising_words.gd).
var _words: RisingWordsScript = null
## Statuses shown, per character (parallel arrays): its instance id, the effect slot that
## shows it (-1 for none), real seconds shown, the status it shows and when to read the
## statuses next.
var _status_enemies: PackedInt64Array = PackedInt64Array()
var _status_effect: PackedInt32Array = PackedInt32Array()
var _status_age: PackedFloat32Array = PackedFloat32Array()
var _status_shown: Array[StringName] = []
var _status_next_poll: PackedFloat32Array = PackedFloat32Array()
## How each status is shown (`_status_card`: its element card's `status_look()`), found once; an
## empty Array for none.
var _status_cards: Dictionary = {}
## The cue of each reaction id (`CueBase.reaction_cue`), found the first time it is
## seen (so it allocates once).
var _reaction_cues: Dictionary = {}
## Display names by reaction id, built the same way.
var _reaction_names: Dictionary = {}
## Real seconds since feel started, and when each reaction id last gave a sound and a shake.
var _clock: float = 0.0
## The flashes' batches, one per shader (see "Flashes" above): the flares, the arcs, the
## statuses, and the marks on the floor (the flares' shader, lower); each has room for every slot.
var _flash_node: MultiMeshInstance2D = null
var _flash_buffer: PackedFloat32Array = PackedFloat32Array()
var _arc_node: MultiMeshInstance2D = null
var _arc_buffer: PackedFloat32Array = PackedFloat32Array()
var _status_node: MultiMeshInstance2D = null
var _status_buffer: PackedFloat32Array = PackedFloat32Array()
var _floor_node: MultiMeshInstance2D = null
var _floor_buffer: PackedFloat32Array = PackedFloat32Array()
## An explosion's parts, and its scorch under the bodies (`shot_blast.gdshader`).
var _blast_node: MultiMeshInstance2D = null
var _blast_buffer: PackedFloat32Array = PackedFloat32Array()
var _flash_kind: PackedInt32Array = PackedInt32Array()
var _flash_at: PackedVector2Array = PackedVector2Array()
var _flash_dir: PackedVector2Array = PackedVector2Array()
var _flash_core: PackedColorArray = PackedColorArray()
## Each flash's ramp (`Actors.ramp_of` of its caster; 0-3 a hat ramp, anything else the enemy ramp).
var _flash_ramp: PackedInt32Array = PackedInt32Array()
var _flash_zoom: PackedInt32Array = PackedInt32Array()
var _flash_look: PackedInt32Array = PackedInt32Array()
var _flash_age: PackedFloat32Array = PackedFloat32Array()
var _flash_seconds: PackedFloat32Array = PackedFloat32Array()
var _flash_length: PackedFloat32Array = PackedFloat32Array()
## The character a flash follows (a status), or null, and how far above it the flash sits.
var _flash_follow: Array[Node2D] = []
## How much each flash lights the room at its start: its kind's `room_light`, 0 for one shown by a
## cue with a `light` part (S6, item 4: that lights instead) or a status.
var _flash_light: PackedFloat32Array = PackedFloat32Array()
## Whether the cue whose parts are playing now lights by its own `light` part (`play_cue`), so the
## flashes it shows are unlit.
var _cue_unlit: bool = false
## How high over its ground the cue being shown is (`CueContextScript.height`; below 0: not said).
var _cue_height: float = -1.0
## Where a followed flash sits from its node (a status rises above it, a poof sits on the staff).
var _flash_offset: PackedVector2Array = PackedVector2Array()
## The actor whose staff tip each flash sits on, turning with its live aim (a wind-up's ring:
## `Spells.aim_origin_of`), or NONE; its `_flash_offset` is then from the tip, along the aim.
var _flash_tip: PackedInt32Array = PackedInt32Array()
## 1 for a flash drawn on the floor under the bodies by its cue part (`floor`; a slam's), as its
## kind's `on_floor` draws the cracks.
var _flash_floor: PackedByteArray = PackedByteArray()
## The staff whose wind-up each flash shows (a wind-up cue's, `_on_cast_winding`), or -1: it ends
## the frame that wind-up is over, left or cancelled (a lit barrel shot apart blows at once, and its
## fuse's look ends with its fuse; props W9c), as a lane does (`lanes.gd`).
var _flash_wind: PackedInt32Array = PackedInt32Array()
## 1 for a wind-up's flash that lasts its wind-up (a `lasts_size` part, as the closing ring): its
## seconds follow what the wind-up has left (`Spells.cooldown_left`), so a chill that stretches the
## wind-up, or a freeze that holds it, stretches or holds the ring too, as it does the lane.
var _flash_lasts_wind: PackedByteArray = PackedByteArray()
## How each flash on a staff tip turns as the tip turns (`FeelFlashes._place_on_tip`), by its part's
## way (`CueBase.WAYS`): TIP_ALONG along the live aim (`aim`), TIP_AGAINST against it (`back`), or
## TIP_FIXED not at all (`right`, `up`: a Thunderbolt's arc up to the sky stays pointing up).
var _flash_tip_way: PackedByteArray = PackedByteArray()
## Each flash's look as its instance colour (`ProjectileManager.look_color` of its ramp, zoom and
## look, worked out once when it is shown, not every frame), whether it moves or ends by what the
## game says (it follows a body, sits on a staff tip or lasts a wind-up: FeelFlashes'
## `_step_special` asks the game), and whether that step aged it this frame.
var _flash_look_color: PackedColorArray = PackedColorArray()
var _flash_special: PackedByteArray = PackedByteArray()
var _flash_aged: PackedByteArray = PackedByteArray()
## This frame's special slots (FeelFlashes' `_find_special`), and the rows `_write_rows` wrote into
## each batch (FeelFlashes' ROWS_*: flares, arcs, statuses, the floor's, explosions).
var _flash_special_slots: PackedInt32Array = PackedInt32Array()
var _flash_row_counts: PackedInt32Array = PackedInt32Array([0, 0, 0, 0, 0])
## Whether the flashes' special slots are found and their rows written by the native kernel
## (`MoteKernel`, native/feel_loops.cpp: the same to the bit), where the module is loaded;
## `set_flash_native` switches it. The kernel, or null to write them in GDScript (the reference and
## the fallback).
var flash_native: bool = true
var _flash_kernel: Object = null
## The actor whose staff tip the flashes of the cue playing now sit on (`_on_cast_winding`), or NONE,
## and the staff winding up.
var _cue_tip: int = ActorsScript.NONE
var _cue_wind: int = -1
## The window of the wind-up the cue playing now is a look of (`wind_looks.gd`: `Vector3(start, end,
## total)` seconds), or NO_SPAN: what a `spiral` part lasts.
var _cue_span: Vector3 = NO_SPAN
## Whether that window follows the wind-up's first (its look takes over the one before it).
var _cue_follows: bool = false
## Where the wind-up being sent was, and its aim: what its looks that start with it play from
## (`FeelCasts._on_cast_winding`); INF outside it.
var _wind_at: Vector2 = Vector2.INF
var _wind_way: Vector2 = Vector2.INF
## A wind-up's looks in turn, each carrier's for its share (`wind_looks.gd`), stepped once a frame,
## and the card-to-cue answer it is handed (`FeelCasts._wind_look_of`, made once).
var _wind_looks: WindLooksScript = null
var _wind_look_of: Callable = Callable()
## Every wind-up's gathering on the staff tip, for any caster: motes drawn in, a glow and a flash just
## before the release (`wind_gathers.gd`; the owner, 2026-12-07), stepped once a frame after the looks.
var _wind_gathers: WindGathersScript = null
## Where things stood as the event being shown was sent, for a call kept until the tick's steps
## ended (`ViewLater.hear_at`'s moment; `FeelCues.body_moment`): the body `_moment_body` at
## `_moment_place` (what a flash following it sits from, `_place_now`), the anchor of the actor
## `_moment_caster` (where a cue's `stream` starts), a wind-up lane's landing ring
## (`Spells.carrier_landing`) and how wide its body's pass strikes (`Spells.carrier_pass`). Unset
## (null, NONE, INF, -1) outside such a call: then they are read as they are now, from the views.
var _moment_body: Node2D = null
var _moment_place: Vector2 = Vector2.INF
var _moment_caster: int = ActorsScript.NONE
var _moment_anchor: Vector2 = Vector2.INF
var _moment_landing: Vector3 = Vector3.INF
var _moment_pass: float = -1.0
var _next_flash: int = 0
## The flashes shown since the last step drew them (`_show_flash`), and whether the flash being
## shown is a hit's own (its spray or impact, `_hit_flash`). A frame's hit flashes stop at
## `effect_slots` less HIT_FLASH_RESERVE (shot scale H3): past it, each would take the slot of a
## flash of the same frame before it was ever drawn, and the rest stay free for what is not a hit.
var _flashes_shown: int = 0
var _hit_flash: bool = false
## Hit sounds started since the last step (HIT_SOUNDS_PER_FRAME).
var _hit_sounds: int = 0
## The step the camera was last looked for (`_refresh_camera`: once a step, not once a hit).
var _camera_step: int = -1
## The flash kinds (content/flashes, `_read_flash_kinds`), in id order: a table kind's row is its
## place here. Each id's code (`_flash_kind` of a slot), its row for a cue's flash part
## (`CuePlan.flash_of`: code, step, seconds, drawn along a length), and each code's room light; the
## table kinds drawn on the floor (by row).
var _flash_kinds: Array[FlashKind] = []
var _flash_codes: Dictionary = {}
var _flash_rows: Dictionary = {}
var _code_light: Dictionary = {}
var _table_floor: PackedByteArray = PackedByteArray()
## How many flashes can show at once (`EffectSlots.DEFAULT` until the setting changes it; see
## `set_effect_slots`). Read only.
var effect_slots: int = EffectSlots.DEFAULT
var _reaction_heard: Dictionary = {}
## Where, along which way and in whom the latest shot on a character struck, from
## `projectile_impact` (sent just before the damage), so the damage can aim its spray.
var _impact_target: int = 0
## The actor whose shot it was: a contact hit (another caster value) never takes it.
var _impact_caster: int = 0
## The frame it was sent in (a physics frame; a row's tick, `FeelHits.ROW_FRAMES`): the damage
## follows at once, or the record is stale.
var _impact_frame: int = -1
## The shot's tag, and whether its hit sprays its motes (its staff's share, rolled once at the
## impact, `Spectacle.begin_hit`): the damage's spray follows the same roll.
var _impact_tag: int = 0
var _impact_shown: bool = false
## Whether that hit shows its look (`_body_looks`: a few hits of a staff on a body a frame); its damage
## follows the same answer.
var _impact_looked: bool = true
## The hit looks each body showed this frame, per staff (`body_looks.gd`).
var _body_looks: BodyLooksScript = BodyLooksScript.new()
## What each death of the tick's rows took from its body while it was there, for its look when the
## rows are read (`FeelHits._keep_dead`): its row and body's instance id, its art's colour source,
## whether it was a boss and its own death sound; `_dead_count` of them. Sized once, grown only.
var _dead_row: PackedInt64Array = PackedInt64Array()
var _dead_body: PackedInt64Array = PackedInt64Array()
var _dead_source: PackedInt32Array = PackedInt32Array()
var _dead_boss: PackedByteArray = PackedByteArray()
var _dead_sound: Array[StringName] = []
## And its break into motes, read from its body's sprite then and given off when the rows are read
## (perf plan H3d2, `FeelHits._keep_break`): whether one waits, the sprite's texture, frame, offset,
## whether it is centred and flipped (DEAD_CENTRED, DEAD_FLIPPED) and its world transform at rest.
var _dead_breaks: PackedByteArray = PackedByteArray()
var _dead_texture: Array[Texture2D] = []
var _dead_frame: Array[Rect2i] = []
var _dead_offset: PackedVector2Array = PackedVector2Array()
var _dead_flags: PackedByteArray = PackedByteArray()
var _dead_to_world: Array[Transform2D] = []
var _dead_count: int = 0
## The latest hit kind (a hand-sent `hit_landed`): the target it was for, the kind and the frame.
## `damage_dealt` follows at once, or the record is stale.
var _kind_target: int = 0
var _kind: StringName = &"shot"
var _kind_frame: int = -1
## The shot whose hit `hit_landed` announced (its `shot`, -1 for none): the one a hit's stop holds.
var _kind_shot: int = -1
## The carrier card whose hit `hit_landed` announced (its `card`, `&""` for none): its own hit sound
## plays in place of its kind's (`CastSounds.hit_sound`).
var _kind_card: StringName = &""
## How much quieter a hit sound plays when it comes again soon (`hit_repeats.gd`).
var _hit_repeats: HitRepeatsScript = HitRepeatsScript.new()
var _impact_at: Vector2 = Vector2.ZERO
var _impact_aim: Vector2 = Vector2.ZERO
## How far past the picture's edge (world pixels) a hit or a cue still shakes and kicks the camera
## (`_in_picture`): a blast just off the screen is still felt.
const SHAKE_REACH: float = 64.0
## Camera kick of casts (pixels), added to the shake.
var _kick: Vector2 = Vector2.ZERO
var _last_usec: int = 0
## The cues and radius read from the carrier cards, by card id (see `_carrier_card_cues_of`).
var _carrier_card_cues: Dictionary = {}
## A carrier card's impact cue as a hit plays it, by card id (`FeelCues.play_impact`, `CuePlan.HitLook`).
var _impact_looks: Dictionary = {}
## The cues read from `content/cues`, by id (see `cue_of`).
var _cue_cache: Dictionary = {}
## The cues that play at most `every` seconds apart (`CueBase.every`): each one's first index in
## `_cue_next_at` by id, and there, by actor (its id + 1: none first), the clock time (`_clock`)
## from which it may play again. Grown once per such cue, then written in place.
var _cue_every_at: Dictionary = {}
var _cue_next_at: PackedFloat32Array = PackedFloat32Array()
## The carriers' end cues this frame and those waiting for a later one (`FeelCues._on_carrier_ended`).
var _end_cues: EndCueQueueScript = EndCueQueueScript.new()


func _init() -> void:
	_link_jobs()


## Links every job to Feel's members (`link`). Feel only ever changes its containers in place
## (resize, fill, clear), never puts another in a member's place, so once is enough.
func _link_jobs() -> void:
	_job_flashes.link(self)
	_job_cues.link(self)
	_job_hits.link(self)
	_job_statuses.link(self)
	_job_beams.link(self)
	_job_casts.link(self)
	_job_view.link(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# The jobs are plain objects (a call into one costs less than into a counted one): freed with it.
		# This comes after `_exit_tree`, which must call no job.
		_job_flashes.free()
		_job_cues.free()
		_job_hits.free()
		_job_statuses.free()
		_job_beams.free()
		_job_casts.free()
		_job_view.free()


## Leaving the tree (a test's Feel freed, the game quitting): what it started on Audio stops, so
## nothing it held outlives it on a shared Audio.
func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(shade_field.finish):
		RenderingServer.frame_pre_draw.disconnect(shade_field.finish)
	shade_field.let_go()
	# Nobody reads the view's hit table any more: no row is handed to it.
	if projectiles != null and is_instance_valid(projectiles):
		projectiles.hit_view.hold(false)
	if audio != null and is_instance_valid(audio):
		audio.silence()
		if audio.ears.heard == Callable(_hearing, &"hears"):
			audio.ears.heard = Callable()
	if _held != null:
		_held.clear()
	SeatSpotsScript.withdraw(get_tree().root, _seat_spots)


func _ready() -> void:
	_rng.seed = 1
	SeatSpotsScript.publish(get_tree().root, _seat_spots)
	# The damage numbers' glyphs rasterized now, never in play (core/base/glyph_warmup.gd: safe with
	# a separate render thread).
	GlyphWarmup.warm_game()
	_juiced_frame.resize(ActorsScript.ACTORS)
	_juiced_frame.fill(-1)
	_juiced_step.resize(ActorsScript.ACTORS)
	_juiced_body.resize(ActorsScript.ACTORS)
	_juiced_by.resize(ActorsScript.ACTORS)
	_juiced_kind.resize(ActorsScript.ACTORS)
	if events == null:
		events = EventBus.of(self)
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if preset == null:
		preset = load("res://gameplay/feel/presets/punchy.tres") as FeelPresetScript
	_last_usec = Time.get_ticks_usec()
	_hit_flash_material = ShaderMaterial.new()
	_hit_flash_material.shader = HIT_FLASH_SHADER
	# A staff in a form draws its sprite itself: it flashes its weapon too (`StaffForms.HIT_FLASH`).
	_hit_flash_material.set_meta(StaffForms.HIT_FLASH, true)
	ShaderWarmupScript.want(HIT_FLASH_SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(BodyPart.GROUND_CUT, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(CanopyBody.SHADER, ShaderWarmupScript.RECT)
	ShaderWarmupScript.want(StormStrike.BOLT, ShaderWarmupScript.MESH)
	ShaderWarmupScript.want(StormStrike.LIGHT, ShaderWarmupScript.MESH)
	ShaderWarmupScript.want(StormStrike.HALO, ShaderWarmupScript.MESH)
	ShaderWarmupScript.want(StormStrike.SLATES, ShaderWarmupScript.MESH)
	ShaderWarmupScript.want(StormWeather.ROOF, ShaderWarmupScript.MESH)
	ShaderWarmupScript.want(StormWeather.RAIN, ShaderWarmupScript.BATCH)
	ShaderWarmupScript.want(OrbLooks.SHADER, ShaderWarmupScript.BATCH)
	ShaderWarmupScript.want(LampHalosScript.SHADER, ShaderWarmupScript.BATCH)
	for i in SHOWN_BEAM_SLOTS:
		_shown_beam_paths.append(_job_beams._make_beam_path())
	_shown_beam_shader.resize(SHOWN_BEAM_SLOTS)
	_job_flashes._make_flashes()
	_swing_trails = SwingTrailsScript.new(FeelBeams.swing_mesh())
	add_child(_swing_trails)
	_stand_ins = StandInsScript.new(SHOWN_BEAM_Z)
	add_child(_stand_ins)
	_portal_look = PortalLookScript.new()
	add_child(_portal_look)
	_smoke_rings = SmokeRingsScript.new()
	add_child(_smoke_rings)
	_lob_looks = LobLooksScript.new()
	add_child(_lob_looks)
	_sky_strikes = SkyStrikes.new()
	add_child(_sky_strikes)
	_sky_strikes.play_cue = _play_look_cue
	_storm_rings.play_cue = _play_look_cue
	_orb_looks = OrbLooks.new()
	add_child(_orb_looks)
	_thunderbolt_looks = ThunderboltLooksScript.new()
	add_child(_thunderbolt_looks)
	_bell_looks = BellLooksScript.new()
	add_child(_bell_looks)
	_fence_looks = FenceLooksScript.new()
	add_child(_fence_looks)
	_saw_looks = SawLooksScript.new()
	add_child(_saw_looks)
	_rope_looks = RopeLooksScript.new()
	add_child(_rope_looks)
	_smash_looks = SmashLooksScript.new()
	add_child(_smash_looks)
	_slam_slabs = SlamSlabsScript.new()
	add_child(_slam_slabs)
	_wisp_looks = WispLooksScript.new()
	add_child(_wisp_looks)
	# First of the parts that hear `room_built`: a new world drops the last one's waiting looks first.
	_laid_looks = LaidLooksScript.new()
	_laid_looks.name = "LaidLooks"
	_laid_looks.events = events
	add_child(_laid_looks)
	_world_settle.events = events
	_world_settle.hear()
	_ground_layout = GroundLayoutScript.new()
	_ground_layout.name = "Ground"
	_ground_layout.events = events
	_ground_layout.registry = registry
	_ground_layout.later = _laid_looks
	add_child(_ground_layout)
	RenderingServer.frame_pre_draw.connect(shade_field.finish)
	_lit_shades = LitShadesScript.new()
	_lit_shades.name = "LitShades"
	_lit_shades.bind(events, registry)
	add_child(_lit_shades)
	# Before the spectacle: at the marks' z the later node draws on top, so the marks lie over the cover.
	_tides = TidesScript.new(MARK_Z)
	_tides.name = "Tides"
	_tides.events = events
	_tides.registry = registry
	_tides.play_cue = _play_look_cue
	_tides.wash = _wash_marks
	# The sand a wave wets lies under the cover's water, the wave over it.
	add_child(_tides.wet_layer)
	_cover_rooms = CoverRoomsScript.new(MARK_Z)
	_cover_rooms.name = "CoverRooms"
	_cover_rooms.events = events
	_cover_rooms.registry = registry
	_cover_rooms.near = _near_bodies
	_cover_rooms.later = _laid_looks
	add_child(_cover_rooms)
	_bed_aim = BedAimScript.new()
	_bed_aim.name = "BedAim"
	_bed_aim.icon_of = _card_icon
	add_child(_bed_aim)
	add_child(_tides)
	_spectacle = SpectacleScript.new()
	_spectacle.name = "Spectacle"
	_spectacle.near = _near_bodies
	_spectacle.near_places = _near_places
	_spectacle.events = events
	_spectacle.registry = registry
	_spectacle.laid_looks = _laid_looks
	_spectacle.particles_enabled = particles_enabled
	add_child(_spectacle)
	# Burning cover's embers and smoke cool through the spectacle's ramps (GC8).
	_cover_rooms.set_ramp_table(_spectacle.ramp_table())
	# Burning cover's smoke, and a lob's fuse, are the spectacle's smoke plumes (`plumes.gd`).
	_cover_rooms.set_plumes(_spectacle.plumes)
	_spectacle.water_at = _cover_rooms.water_at
	_lob_looks.plumes = _spectacle.plumes
	_spectacle.shatter_looks.play = _play
	_spectacle.big_shot_bursts.play = _play
	# The floor flashes (a slam's burst and star) share the floor marks' z; at one z the later node
	# draws on top, so they come after the spectacle, whose mark layer (made whenever the setting
	# turns on) is inside it: a new strike shows over the marks earlier ones left.
	move_child(_floor_node, _spectacle.get_index())
	# A spawn's mark lies on the floor, over the marks and the cover, under every body.
	_spawn_look = SpawnLook.new()
	_spawn_look.name = "SpawnLook"
	_spawn_look.z_index = MARK_Z
	_spawn_look.play_cue = _job_cues._play_spawn_cue
	_spawn_look.style_of = _job_cues._spawn_style
	add_child(_spawn_look)
	_entrance_look = EntranceLook.new()
	_entrance_look.name = "EntranceLook"
	_entrance_look.z_index = MARK_Z
	_entrance_look.set_air_z(MOTE_Z)
	_entrance_look.play_cue = _job_cues._play_stage_cue
	_entrance_look.shake = _job_view._rumble
	_entrance_look.hush = _spectacle.hush
	add_child(_entrance_look)
	_burials = Burials.new()
	# A vanishing body's glimmers drift over the dark, so where it is steered is seen (graveyard GY13).
	_fade_look = FadeLookScript.new()
	_fade_look.name = "FadeLook"
	_fade_look.z_index = MOTE_Z
	_fade_look.burrows.ground.z_index = MARK_Z
	_fade_look.sinks.lift_of = _leap_look.height_of
	add_child(_fade_look)
	_sheep_looks = SheepLooksScript.new()
	_sheep_looks.name = "SheepLooks"
	_sheep_looks.z_index = MOTE_Z
	_sheep_looks.lift_of = _leap_look.height_of
	_sheep_looks.play_cue = _play_look_cue
	add_child(_sheep_looks)
	_wool_winds = WoolWindsScript.new()
	_wool_winds.z_index = MOTE_Z
	_wool_winds.drawn_tip = _job_casts.drawn_tip
	_rope_looks.staff_tip = _job_casts.staff_tip
	_smash_looks.staff_tip = _job_casts.staff_tip
	add_child(_wool_winds)
	_ghost_look = GhostLookScript.new()
	_ghost_look.name = "GhostLook"
	add_child(_ghost_look)
	_hover_end_look = HoverEndLookScript.new()
	_hover_end_look.name = "HoverEndLook"
	_hover_end_look.z_index = MARK_Z
	add_child(_hover_end_look)
	_stopped_time_look = StoppedTimeLookScript.new()
	_stopped_time_look.name = "StoppedTimeLook"
	_stopped_time_look.z_index = MARK_Z
	_stopped_time_look.air_z = MOTE_Z
	_stopped_time_look.play_cue = _play_look_cue
	add_child(_stopped_time_look)
	_glass_look = GlassLookScript.new()
	_glass_look.name = "GlassLook"
	_glass_look.z_index = MOTE_Z
	_glass_look.play_cue = _play_look_cue
	add_child(_glass_look)
	_party_rings = PartyRings.new()
	add_child(_party_rings)
	# Before the lanes, so a move's lane on the same floor lies over what an earlier one swept.
	_sweeps = SweepLookScript.new(MARK_Z)
	_sweeps.play_cue = _play_look_cue
	add_child(_sweeps)
	_lanes = LanesScript.new()
	_lanes.name = "Lanes"
	# Over the shots and every flash, so a shot's telegraph is never hidden.
	# But a move's (a dash's pass): painted on the floor, under every body (`Lanes.floor_z`).
	_lanes.z_index = SHOWN_BEAM_Z + 2
	_lanes.floor_z = MARK_Z
	add_child(_lanes)
	_dark_halls = DarkHallsScript.new()
	add_child(_dark_halls)
	_lanes.dark_halls = _dark_halls
	_lob_looks.dark_halls = _dark_halls
	_hover_end_look.dark_halls = _dark_halls
	_wind_looks = WindLooksScript.new()
	_wind_looks.play = _job_casts._play_wind_window
	_wind_look_of = _job_casts._wind_look_of
	_wind_gathers = WindGathersScript.new()
	_wind_gathers.quiet = _wind_looks.shows_at
	_wind_gathers.drawn_tip = _job_casts.drawn_tip
	add_child(_wind_gathers)
	_remnants = RemnantsScript.new()
	_remnants.name = "Remnants"
	add_child(_remnants)
	_ending = EndingShowScript.new()
	_ending.name = "Ending"
	_ending.remnants = _remnants
	_spectacle.drawn_away = _ending.away
	_ending.sounds.audio = audio
	_ending.art.registry = registry
	add_child(_ending)
	_last_foe = LastFoeShowScript.new()
	_last_foe.name = "LastFoe"
	_last_foe.remnants = _remnants
	add_child(_last_foe)
	_swallowed = SwallowedPropsScript.new()
	_swallowed.name = "SwallowedProps"
	add_child(_swallowed)
	_woken = WokenPropsScript.new()
	_woken.name = "WokenProps"
	add_child(_woken)
	_lopped = LoppedTopsScript.new()
	_lopped.name = "LoppedTops"
	_lopped.play = _play_lopped
	add_child(_lopped)
	_threads = ThreadsScript.new()
	_threads.name = "Threads"
	add_child(_threads)
	if audio == null:
		audio = get_node_or_null("/root/Audio") as AudioScript
	_held = HeldSoundsScript.new()
	_held.audio = audio
	_cast_sounds = CastSoundsScript.new()
	_cast_sounds.audio = audio
	_card_sounds.registry = registry
	_cast_sounds.cards = _card_sounds
	_beam_sounds = BeamSoundsScript.new()
	_beam_sounds.held = _held
	_beam_sounds.cards = _card_sounds
	_element_sounds.audio = audio
	_element_sounds.held = _held
	_element_sounds.cards = _card_sounds
	_fence_sounds.held = _held
	_ambience = RoomAmbienceScript.new()
	_ambience.name = "RoomAmbience"
	_ambience.events = events
	_ambience.registry = registry
	_ambience.audio = audio
	add_child(_ambience)
	_body_sounds = BodySoundsScript.new()
	_body_sounds.held = _held
	_body_sounds.heard = _hearing.hears
	_body_sounds.audio = audio
	_body_sounds.play_cue = _job_cues._play_body_cue
	_intro_sound = BossIntroSoundScript.new()
	_intro_sound.name = "BossIntroSound"
	_intro_sound.registry = registry
	_intro_sound.audio = audio
	add_child(_intro_sound)
	_pickup_sounds.audio = audio
	_loot_landings.audio = audio
	_job_cues.add_cue_part(&"held", _job_casts._play_held)
	_job_cues.add_cue_part(&"sky_strike", _sky_strikes.play_part)
	_job_cues.add_cue_part(&"storm_ring", _storm_rings.play_part)
	_numbers = DamageNumberDrawerScript.new()
	_numbers.name = "DamageNumbers"
	_numbers.events = events
	_numbers.registry = registry
	add_child(_numbers)
	# On a layer of its own over the HUD's, in screen pixels.
	# Laid out in layout pixels and drawn at the picture's scale, as the HUD (PictureGrid).
	var marker_layer := CanvasLayer.new()
	marker_layer.name = "MarkerLayer"
	marker_layer.layer = TeammateMarkersScript.LAYER
	add_child(marker_layer)
	PictureGrid.keep_fitted(marker_layer)
	_marker_layer = marker_layer
	split_screen = SplitScreenScript.new()
	add_child(split_screen)
	_job_view.set_split_mode(split_mode)
	# Loot's first, then the foes': a teammate's marker is drawn over a foe's.
	_loot_markers = LootMarkersScript.new()
	_loot_markers.name = "LootMarkers"
	marker_layer.add_child(_loot_markers)
	_folk_markers = FolkMarkersScript.new()
	_folk_markers.name = "FolkMarkers"
	marker_layer.add_child(_folk_markers)
	_foe_markers = FoeMarkersScript.new()
	_foe_markers.name = "FoeMarkers"
	marker_layer.add_child(_foe_markers)
	_markers = TeammateMarkersScript.new()
	_markers.name = "TeammateMarkers"
	marker_layer.add_child(_markers)
	_gather_doors = GatherDoorLooksScript.new()
	_gather_doors.name = "GatherDoors"
	add_child(_gather_doors)
	_gather_doors.bind(events)
	_gather_doors.hole().jolt = _on_hole_burst
	_gather_doors.hole().audio = audio
	_chamber_doors = ChamberDoorLooksScript.new()
	_chamber_doors.name = "ChamberDoors"
	_chamber_doors.registry = registry
	_chamber_doors.sound = _play
	add_child(_chamber_doors)
	_chamber_doors.bind(events)
	_chamber_signs = ChamberDoorSignsScript.new()
	_chamber_signs.name = "ChamberSigns"
	_chamber_signs.looks = _chamber_doors
	add_child(_chamber_signs)
	_pocket_portals = PocketPortalLooksScript.new()
	_pocket_portals.name = "PocketPortals"
	add_child(_pocket_portals)
	_pocket_portals.bind(events)
	_hearing.registry = registry
	_hearing.bind(events)
	if audio != null:
		audio.ears.heard = _hearing.hears
	_mouths = MouthLooksScript.new()
	_mouths.name = "MouthLooks"
	_mouths.pieces = _hearing
	_mouths.near_places = _near_places
	add_child(_mouths)
	_mouths.bind(events)
	_locks = LockLooksScript.new()
	_locks.name = "LockLooks"
	_locks.registry = registry
	_locks.way_hidden = _way_hidden
	add_child(_locks)
	_locks.bind(events)
	_gate_bands = GateBandLooksScript.new()
	_gate_bands.name = "GateBandLooks"
	# The views' boxes, which `step` refreshes each frame before the bands step: only the near bands drawn.
	_gate_bands.view_boxes = _spectacle.view_boxes()
	add_child(_gate_bands)
	_gate_bands.bind(events)
	_isles = IsleLooksScript.new()
	_isles.name = "IsleLooks"
	_isles.registry = registry
	_isles.view_boxes = _spectacle.view_boxes()
	add_child(_isles)
	_isles.bind(events)
	_floor_break_look = FloorBreakLook.new()
	_floor_break_look.play_cue = _play_look_cue
	add_child(_floor_break_look)
	# Under the marks of the fight that lie on it.
	move_child(_floor_break_look, 0)
	_floor_break_look.bind(events)
	_puzzles = PuzzleLooksScript.new()
	_puzzles.name = "PuzzleLooks"
	_puzzles.view_boxes = _spectacle.view_boxes()
	add_child(_puzzles)
	_puzzles.bind(events)
	_tricks = TrickLooksScript.new()
	_tricks.name = "TrickLooks"
	_tricks.view_boxes = _spectacle.view_boxes()
	_tricks.registry = registry
	_tricks.ramps = _spectacle.ramp_table()
	_tricks.sound = _play
	_tricks.icon_of = _card_icon
	_tricks.particles_on = _spectacle.motes_on
	_tricks.density = func() -> float: return _spectacle.mote_density
	add_child(_tricks)
	_tricks.bind(events)
	_glass_look.bind(events)
	_lodgers = LodgerLooksScript.new()
	_lodgers.name = "LodgerLooks"
	_lodgers.registry = registry
	_lodgers.sound = _play
	add_child(_lodgers)
	_lodgers.bind(events)
	_runes = RuneLooksScript.new()
	_runes.name = "RuneLooks"
	_runes.registry = registry
	add_child(_runes)
	_runes.bind(events)
	_void = VoidBackdropScript.new()
	_void.name = "VoidBackdrop"
	add_child(_void)
	_unseen = UnseenDarkScript.new()
	_unseen.name = "UnseenDark"
	_unseen.pieces = _hearing
	_unseen.near_places = _near_places
	add_child(_unseen)
	# The doors' and mouths' looks lie at one z with what is hidden of a bridge's landing: over it.
	move_child(_unseen, _gather_doors.get_index())
	_unseen.bind(events)
	_unseen_rooms.bind(events)
	_unseen_rooms.near_places = _near_places
	_surf.bind(events, registry)
	_rim_ruins.bind(events, registry)
	_window_watchers.bind(events)
	_passers.dust = _drop_dust
	_passers.say = _room_noises.say
	_room_creatures.say = _room_noises.say
	_last_door.say = _room_noises.say
	_last_door.sound = _play
	_room_noises.bind(events)
	_passers.bind(events)
	_watching_eyes.bind(events)
	_own_places.bind(events)
	_room_creatures.bind(events)
	_last_door.bind(events)
	_gather_doors.lamps_by = _last_door.lamps_of
	_storms.bind(events, registry)
	_decal_pages.bind(events)
	_spectacle.flames.bind(events)
	_teleports = TeleportLooksScript.new()
	_teleports.name = "TeleportLooks"
	add_child(_teleports)
	_teleports.bind(events)
	_view_fades = ViewFadesScript.new()
	_view_fades.name = "ViewFades"
	add_child(_view_fades)
	_view_fades.bind(events)
	_void_tiles = VoidTilesScript.new()
	add_child(_void_tiles)
	_departure_rise = DepartureRise.new()
	_departure_rise.name = "DepartureRise"
	add_child(_departure_rise)
	_sendoff_flights = SendoffFlights.new()
	_sendoff_flights.name = "SendoffFlights"
	_sendoff_flights.colour_of = ProjectileManagerScript.ramp_light
	_sendoff_flights.staff_of = func(id: StringName) -> StaffBase: return Inventory.staff_content(registry, id)
	_sendoff_flights.play_cue = _play_look_cue
	_sendoff_flights.throw = _throw_sendoff_motes
	add_child(_sendoff_flights)
	_rack_looks = RackLooks.new()
	_rack_looks.name = "RackLooks"
	_rack_looks.staff_of = _sendoff_flights.staff_of
	add_child(_rack_looks)
	_rack_looks.bind(events)
	_smith_looks = SmithLooks.new()
	_smith_looks.name = "SmithLooks"
	_smith_looks.staff_of = _sendoff_flights.staff_of
	_smith_looks.card_of = func(id: StringName) -> SpellComponent: return registry.get_resource(&"spells", id) as SpellComponent if registry != null else null
	_smith_looks.play_cue = func(cue: StringName, at: Vector2) -> void: _play_look_cue(cue, ActorsScript.NONE, at, Vector2.UP, 8.0)
	add_child(_smith_looks)
	_smith_looks.bind(events)
	_heartwood_rise = HeartwoodRise.new()
	_heartwood_rise.name = "HeartwoodRise"
	_heartwood_rise.throw = _throw_sendoff_motes
	add_child(_heartwood_rise)
	_tints = RoomTintsScript.new()
	_tints.pieces = _hearing
	_tints.bind(events)
	if _spectacle != null:
		_spectacle.kind_air.pieces = _hearing
		_spectacle.room_lights.pieces = _hearing
		_dark_halls.pieces = _hearing
		_sky_strikes.pieces = _hearing
	_mouth_symbols = MouthSymbolsScript.new()
	_mouth_symbols.name = "MouthSymbols"
	_mouth_symbols.pieces = _hearing
	_mouth_symbols.mouths = _mouths
	_mouth_symbols.near_places = _near_places
	add_child(_mouth_symbols)
	_party_map = PartyMapViewScript.new()
	_party_map.name = "PartyMap"
	_party_map.pieces = _hearing
	_party_map.chamber_doors = _chamber_doors
	add_child(_party_map)
	_party_map.bind(events)
	_gate_marks = GateMarksScript.new()
	_gate_marks.registry = registry
	_gate_marks.bind(events)
	_party_map.marks = _gate_marks
	_home_mark = HomeMarkScript.new()
	_home_mark.bind(events)
	_party_map.home = _home_mark
	_gate_world_marks = GateWorldMarksScript.new()
	_gate_world_marks.name = "GateWorldMarks"
	_gate_world_marks.marks = _gate_marks
	_gate_world_marks.secret_hidden = _secret_unfound
	add_child(_gate_world_marks)
	_gate_world_marks.bind(events)
	_ground_items = GroundItemsScript.new()
	_ground_items.name = "GroundItems"
	add_child(_ground_items)
	_ground_items.view_boxes = _spectacle.view_boxes()
	_ground_items.bind(events)
	_coins = CoinsScript.new()
	_coins.name = "Coins"
	add_child(_coins)
	_coins.bind(events)
	_dust_piles = DustPilesScript.new()
	_dust_piles.name = "DustPiles"
	add_child(_dust_piles)
	_dust_piles.bind(events)
	_blueprints = BlueprintsScript.new()
	_blueprints.name = "Blueprints"
	add_child(_blueprints)
	_blueprints.bind(events)
	_rune_shrines = RuneShrinesScript.new()
	_rune_shrines.name = "RuneShrines"
	add_child(_rune_shrines)
	_rune_shrines.view_boxes = _spectacle.view_boxes()
	_rune_shrines.bind(events)
	_special_rooms = SpecialRoomLooksScript.new()
	_special_rooms.name = "SpecialRoomLooks"
	add_child(_special_rooms)
	_special_rooms.icon_of = _card_icon
	_special_rooms.view_boxes = _spectacle.view_boxes()
	_special_rooms.bind(events, registry)
	_armory = ArmoryLooksScript.new()
	_armory.name = "ArmoryLooks"
	_armory.registry = registry
	add_child(_armory)
	_armory.bind(events)
	_reward_items = RewardItemsScript.new()
	_reward_items.name = "RewardItems"
	add_child(_reward_items)
	_reward_items.view_boxes = _spectacle.view_boxes()
	_reward_items.bind(events)
	_ground_items.landed.connect(_on_loot_shown)
	_reward_items.burst.connect(_on_loot_shown)
	_loot_markers.sight = _party_map
	_party_map.loot = _loot_markers
	_job_view._mask_looks()
	_away_bars = AwayBarsScript.new()
	_away_bars.name = "AwayBars"
	add_child(_away_bars)
	if events != null:
		_drawn_bosses.bind(events)
	_stagger_bars = StaggerBarsScript.new()
	_stagger_bars.name = "StaggerBars"
	add_child(_stagger_bars)
	_status_looks = StatusLooksScript.new()
	_status_looks.events = events
	add_child(_status_looks)
	_status_looks.take_looks(registry)
	_reel_lines = ReelLinesScript.new()
	_reel_lines.name = "ReelLines"
	_reel_lines.ramp_of = _ramp_of
	add_child(_reel_lines)
	if events != null:
		_reel_lines.bind(events)
	_hub_dark = HubDarkScript.new()
	_hub_dark.name = "HubDark"
	add_child(_hub_dark)
	_hub_dark.setup(_spectacle, party_camera)
	_hub_dark.sound().setup(_play, _ambience, _body_sounds)
	_hub_dark.bind(events)
	_islet_rise = IsletRiseScript.new()
	_islet_rise.name = "IsletRise"
	add_child(_islet_rise)
	_islet_rise.setup(_hub_dark.field(), registry)
	_islet_rise.set_sound(_play)
	_islet_rise.bind(events)
	_hub_folk = HubFolkScript.new()
	_hub_folk.name = "HubFolk"
	add_child(_hub_folk)
	_hub_folk.setup(registry)
	_hub_folk.bind(events)
	_place_looks = PlaceLooksScript.new()
	_place_looks.name = "PlaceLooks"
	add_child(_place_looks)
	_place_looks.setup(registry)
	_place_looks.bind(events)
	_folk_beams = FolkBeamsScript.new()
	_folk_beams.name = "FolkBeams"
	add_child(_folk_beams)
	_folk_beams.setup(registry, _play, _wizard_places)
	_folk_beams.bind(events)
	_job_cues.add_cue_part(&"flash", _job_flashes._play_flash, _job_flashes._prepare_flash)
	_job_cues.add_cue_part(&"lane", _job_casts._play_lane)
	_job_cues.add_cue_part(&"slabs", _slam_slabs.play_slabs)
	_job_cues.add_cue_part(&"smear", _slam_slabs.play_smear)
	_job_cues.add_cue_part(&"spiral", _job_casts._play_spiral)
	_job_cues.add_cue_part(&"wool", _job_casts._play_wool)
	var parts: Dictionary = _spectacle.cue_parts()
	for type: StringName in parts:
		var row: Array = parts[type] as Array
		_job_cues.add_cue_part(type, row[0] as Callable, row[1] as Callable if row.size() > 1 else Callable(), row[2] as Callable if row.size() > 2 else Callable())
	_shown_beam_left.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_total.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_body.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_length.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_ramp.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_look.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_tint.resize(SHOWN_BEAM_SLOTS)
	_shown_beam_tag.resize(SHOWN_BEAM_SLOTS)
	_words = RisingWordsScript.new()
	_words.name = "RisingWords"
	add_child(_words)
	if events == null:
		push_warning("Feel: the Events autoload is missing, so there is no juice.")
		return
	ViewLater.hear_at(events.damage_dealt, _job_hits._on_damage_dealt, _job_hits._damage_moment)
	ViewLater.hear_at(events.hit_landed, _job_hits._on_hit_landed, _job_hits._hit_landed_moment)
	ViewLater.hear(events.heal_dealt, _job_cues._on_heal_dealt)
	ViewLater.hear(events.party_rising, _departure_rise.on_rising)
	ViewLater.hear(events.run_departure_changed, _departure_rise.on_departure)
	ViewLater.hear(events.staff_sent_home, _on_staff_sent_home)
	ViewLater.hear(events.boss_beaten, _on_boss_beaten)
	ViewLater.hear_at(events.enemy_died, _job_hits._on_enemy_died, _job_hits._death_moment)
	ViewLater.hear(events.burst_paid, _job_hits._on_burst_paid)
	ViewLater.hear(events.prop_swallowed, _swallowed.on_swallowed)
	ViewLater.hear(events.prop_woken, _woken.on_woken)
	ViewLater.hear(events.prop_cut, _lopped.on_cut)
	ViewLater.hear(events.prop_lopped, _lopped.on_lopped)
	ViewLater.hear(events.boss_buried, _burials.dig)
	ViewLater.hear(events.element_lent, _on_element_lent)
	ViewLater.hear_at(events.player_downed, _job_statuses._on_player_downed, _job_statuses._downed_moment)
	ViewLater.hear_at(events.spell_cast, _job_casts._on_spell_cast, _job_casts._spell_cast_moment)
	ViewLater.hear(events.barrier_changed, _job_casts._on_barrier_changed)
	ViewLater.hear_at(events.staff_shown, _job_cues._on_staff_shown, _job_cues._staff_shown_moment)
	ViewLater.hear_at(events.possess_started, _job_cues._on_possess_started, _job_cues._second_body_moment)
	ViewLater.hear_at(events.possess_ended, _job_cues._on_possess_ended, _job_cues._second_body_moment)
	ViewLater.hear_at(events.boss_shown, _job_cues._on_boss_shown, _job_cues._first_body_moment)
	_intro_sound.bind(events)
	_ending.bind(events)
	_pickup_sounds.bind(events)
	_intro_wait.bind(events)
	ViewLater.hear_at(_intro_wait.released, _job_cues._on_boss_released, _job_cues._first_body_moment)
	ViewLater.hear_sent(events.projectile_impact, _job_hits._on_projectile_impact, _job_hits._impact_moment)
	ViewLater.hear_at(events.carrier_shown, _job_beams._on_carrier_shown, _job_beams._carrier_shown_moment)
	ViewLater.hear_at(events.cast_winding, _job_casts._on_cast_winding, _job_casts._winding_moment)
	ViewLater.hear(events.aim_locked, _job_casts._on_aim_locked)
	ViewLater.hear_at(events.cast_interrupted, _job_casts._on_cast_interrupted, _job_casts._interrupted_moment)
	ViewLater.hear_at(events.actor_dazed, _job_statuses._on_actor_dazed, _job_cues._first_body_moment)
	ViewLater.hear(events.carrier_spell_ended, _on_carrier_spell_ended)
	ViewLater.hear_at(events.carrier_ended, _job_cues._on_carrier_ended, _job_cues._cue_moment)
	ViewLater.hear_at(events.cast_left, _job_casts._on_cast_left, _job_casts._cast_left_moment)
	ViewLater.hear_at(events.staff_left_behind, _job_casts._on_staff_left_behind, _job_casts._left_behind_moment)
	ViewLater.hear_at(events.caster_move_finished, _job_casts._on_caster_move_finished, _job_casts._move_moment)
	ViewLater.hear_at(events.cue_shown, _job_cues._on_cue_shown, _job_cues._cue_moment)
	ViewLater.hear_at(events.reaction_triggered, _job_statuses._on_reaction_triggered, _job_statuses._reaction_moment)
	ViewLater.hear_at(events.discharge_arc, _job_statuses._on_discharge_arc, _job_hits._untold_moment)
	ViewLater.hear_at(events.status_applied, _job_statuses._on_status_applied, _job_statuses._status_moment)
	ViewLater.hear(events.effect_slots_changed, _on_effect_slots_changed)
	ViewLater.hear(events.screen_shake_changed, _on_screen_shake_changed)
	ViewLater.hear(events.screen_flash_changed, _on_screen_flash_changed)
	ViewLater.hear(events.split_screen_changed, _job_view.set_split_mode)
	ViewLater.hear(events.effects_changed, _job_view.set_effects_mode)
	ViewLater.hear(events.enemy_telegraphs_changed, set_enemy_telegraphs)
	ViewLater.hear(events.boss_telegraphs_changed, set_boss_telegraphs)
	ViewLater.hear(events.sounds_requested, _on_sounds_requested)
	ViewLater.hear(events.dark_halls_dim_changed, _spectacle.set_dark_halls_dim)
	ViewLater.hear_sent(events.projectile_expired, _job_hits._on_projectile_expired, _job_hits._expired_moment)
	ViewLater.hear_at(events.shot_deflected, _job_hits._on_shot_deflected, _job_hits._deflected_moment)
	ViewLater.hear_at(events.shot_blocked, _job_hits._on_shot_blocked, _job_hits._blocked_moment)
	ViewLater.hear(events.room_entered, _job_view._on_room_entered)
	ViewLater.hear(events.run_restored, _job_view._on_run_restored)
	ViewLater.hear(events.rooms_seen, _job_view._on_rooms_seen)
	ViewLater.hear(events.main_menu_requested, _job_view._on_main_menu_requested)
	if combat == null:
		combat = get_node_or_null("/root/Combat")
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectileManagerScript
	if spells == null:
		spells = get_node_or_null("/root/Spells")
	# The moments' table (`_moment_table`): found now, once.
	_moment_actors = get_node_or_null("/root/Actors") as ActorsScript
	_job_beams._warm_card_looks()
	_warm_bodies()
	if _portal_look != null and spells is SpellRuntime:
		_portal_look.use_shaders((spells as SpellRuntime).look_shaders(Carrier.LOOK_PORTAL))
	# The shots' art is this machine's look, on the manager's view (perf plan T4-10f).
	if projectiles != null and projectiles.shot_view.texture == null:
		projectiles.shot_view.texture = preset.bolt_texture
	_spectacle.attach(projectiles, spells)
	# Feel reads the view's hit table once a drawn frame (perf plan H2, T4-10b): the ticks' rows are
	# handed to it from now on.
	if projectiles != null and projectiles.events == events:
		projectiles.hit_view.hold(true)
	# The developer's view (the performance overlay, F3): Feel's parts and its step's measure.
	if get_node_or_null(^"/root/Feel") == self:
		_dev_parts = FeelDevPartsScript.new(self)
		_dev_parts.name_to(DevView.main())


func _process(delta: float) -> void:
	var real_delta: float = delta
	if fixed_view_delta > 0.0:
		real_delta = fixed_view_delta
		_last_usec = Time.get_ticks_usec()
	elif drive_engine:
		# Real time from the clock, so a test's or benchmark's tick rate cannot skew it.
		var now: int = Time.get_ticks_usec()
		real_delta = minf(float(now - _last_usec) / 1000000.0, 0.25)
		_last_usec = now
	step(real_delta)


## The parts of a step `step_profile` sums, in order (the ticks' hits, PROFILE_HITS, timed first).
const PROFILE_PARTS: PackedStringArray = ["camera and split", "markers, flashes and beams", "carriers, statuses, falls, spawns", "cover", "spectacle", "rooms and sound", "labels and numbers", "hits, damage and deaths", "wisps", "thunderbolts"]
## The parts named by more than their place (`_profile_mark`).
const PROFILE_HITS: int = 7
const PROFILE_WISPS: int = 8
const PROFILE_BOLTS: int = 9


## The projectile manager's view's hit table read (`FeelHits.read_rows`; `hit_view`, perf plan
## T4-10b), held for Feel from one read to the next (`HitTable.hold`), if Feel has a manager on its
## own bus. The ticks' rows are in it already, handed over at each tick's end
## (`ProjectileManager.hand_views`), and Feel hands none itself (perf plan T4-10f: the frame asks
## nothing of the tick's own table): rows written outside a tick show once whoever wrote them hands
## them over as a tick's end would (a test's), or at the next tick's start.
func _read_hit_rows() -> void:
	if projectiles == null or not is_instance_valid(projectiles) or projectiles.events != events:
		return
	var table: HitTable = projectiles.hit_view
	table.hold(true)
	_job_hits.read_rows(table)


## Time each part of every step from now, by `clock` (microseconds); `step_profile` sums them from 0.
func profile_parts(clock: Callable) -> void:
	profile_clock = clock
	step_profile = PackedInt64Array()
	step_profile.resize(PROFILE_PARTS.size())


## The part `part` of this step ends now (a profile's; nothing without one).
func _profile_mark(part: int) -> void:
	if step_profile.is_empty():
		return
	var now: int = int(profile_clock.call())
	if part >= 0:
		step_profile[part] += now - _profile_since
	_profile_since = now


## Advance by `real_delta` seconds of real time (not slowed by hit-stop).
func step(real_delta: float) -> void:
	_profile_mark(-1)
	# The ticks' hits, impacts, damage and deaths since the last step (perf plan H2), first: they
	# count toward this frame's caps as when they were heard in the tick.
	_read_hit_rows()
	_profile_mark(PROFILE_HITS)
	# The world's camera now, for the party camera: looked for afresh every drawn frame (a new
	# world's is there at once), before the step is counted, so the first hit after it still looks
	# again (`_refresh_camera` looks once a step).
	_camera_step = -1
	_job_view._refresh_camera()
	_steps += 1
	_body_looks.new_frame()
	# The carriers' end cues a storm left waiting (FeelCues.END_CUES_A_FRAME), first in the frame.
	_job_cues.play_waiting_end_cues()
	_hit_slot = -1
	_hit_voice = -1
	_clock += real_delta
	# What the bodies' looks asked for this frame, before the shake, the flashes and the motes move on.
	LookCues.play(_play_look_cue)
	_step_hub_dark(real_delta)
	if _trauma > 0.0 or _kick != Vector2.ZERO or _hub_dark.shake != Vector2.ZERO or _hub_dark.shook:
		_trauma = maxf(_trauma - preset.shake_decay * real_delta, 0.0)
		var strength: float = _trauma * _trauma * preset.max_shake_pixels
		shake_offset = Vector2(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)) * strength
		if _trauma == 0.0:
			shake_offset = Vector2.ZERO
		_kick = _kick.move_toward(Vector2.ZERO, preset.cast_kick_decay * real_delta)
		shake_offset += _kick + _hub_dark.shake
		_job_view._apply_camera()
	party_camera.follow(_job_view._live_camera())
	var seats_here: int = _job_view._seats_here()
	party_camera.scene = _tricks.scene_at(party_camera.party_middle()) if _tricks != null else Rect2()
	# The views in the dark, before they lighten below: a far move's cameras jump, unseen.
	var dark_seats: int = _view_fades.dark_seats() if _view_fades != null else 0
	party_camera.hidden_seats = dark_seats
	party_camera.staged = _ending.view() if _ending != null else Rect2()
	# Which body each seat's picture follows, the pictures still last frame's; with no fades a cut is made at once.
	party_camera.followed.step(_actor_table(), dark_seats if _view_fades != null else -1, seats_here, split_screen.camera.views if split_screen != null else null, party_camera.visible_rect())
	party_camera.look(_actor_table(), seats_here)
	var bodies: ActorsView = _actor_view()
	party_camera.step(real_delta)
	var grid_now: RoomGrid = projectiles.grid() if projectiles != null and is_instance_valid(projectiles) else null
	if _view_fades != null:
		_view_fades.asked = party_camera.followed.cut_seats
		_view_fades.advance(real_delta)
	if split_screen != null:
		var world_camera: Camera2D = party_camera.camera if is_instance_valid(party_camera.camera) else null
		split_screen.void_bounds = projectiles.shot_view.bounds() if grid_now != null and grid_now.places() > 0 else Rect2()
		if _view_fades != null:
			# Copied a seat at a time into the split screen's own (no array made a frame).
			for seat in split_screen.seat_darkness.size():
				split_screen.seat_darkness[seat] = _view_fades.darkness[seat]
		split_screen.camera.hidden_seats = dark_seats
		split_screen.camera.one = party_camera.staged.has_area()
		split_screen.camera.followed = party_camera.followed
		split_screen.step(real_delta, _actor_table(), seats_here, world_camera)
		if _world_settle.may_rehearse() and split_screen.rehearse():
			_world_settle.rehearsed()
		_spectacle.set_void_blank(split_screen.void_rect(), split_screen.void_view())
		_job_view._tell_hud_corners()
		_spectacle.set_split(split_screen.views(), split_screen.mote_share(), split_screen.light_downscale())
	if _view_fades != null:
		_view_fades.step(seats_here, split_screen != null and split_screen.camera.views.count > 0)
	_job_view._step_effects(real_delta)
	# The laid pieces' slow looks the picture reaches, before anything of them draws (the camera is
	# placed by now), then the nearest others within the frame's budget.
	if _laid_looks != null:
		var picture: Rect2 = _job_view._picture()
		_laid_looks.look_ahead(_ahead_points, _wizard_places(_ahead_points))
		# The floors' bakes kept near the picture, the far ones let go (their jobs handed over first).
		if _ground_layout != null:
			_ground_layout.keep_near(picture)
		# A dark picture (a far move's fade) waits for its looks' workers, and stays dark until done.
		_laid_looks.hidden = _view_fades != null and _view_fades.hides(seats_here, split_screen != null and split_screen.camera.views.count > 0)
		# A new world behind the loading screen, from its first frame.
		_laid_looks.paced = _world_settle.hides
		if not _world_settle.gives_way():
			_laid_looks.step(picture)
		_world_settle.step(_laid_looks, picture, real_delta)
		if _view_fades != null:
			_view_fades.looks_waiting = _laid_looks.hidden and _laid_looks.waiting_shown(picture)
	var table_now: ActorsScript = _actor_table()
	_near_bodies.gather(table_now.view if table_now != null else null, _spectacle.view_boxes())
	_near_places.gather(grid_now, _spectacle.view_boxes())
	_prop_tops.step(table_now.view if table_now != null else null, _near_bodies)
	_profile_mark(0)
	if _markers != null:
		var views_now: ScreenViewsScript = _job_view._views_shown().scaled_into(_layout_views, 1.0 / _marker_layer.transform.get_scale().x)
		_markers.step(_actor_table(), seats_here, views_now, _clock)
		_folk_markers.step(real_delta, _hub_folk, views_now)
		_foe_markers.step(real_delta, _actor_table(), grid_now, seats_here, views_now)
		_loot_markers.step(real_delta, _actor_table(), seats_here, views_now, _ground_items, _reward_items)
		_chamber_signs.step(real_delta, views_now, SeatPanels.on(get_tree().root), _view_fades.darkness)
	_job_view._write_seat_spots()
	if _drawn_bosses.count() > 0:
		_drawn_bosses.step(_actor_view(), _views_shown())
	if _away_bars != null:
		_away_bars.step(_actor_table())
	if _stagger_bars != null:
		_stagger_bars.combat = combat
		_stagger_bars.step(real_delta)
	if _status_looks != null:
		_status_looks.combat = combat
		var table: ActorsView = _actor_view()
		# What lies on the bodies stands still with them (its picture; the clock is one for all of them).
		_status_clock += real_delta * (1.0 - (_stopped_time_look.drain() if _stopped_time_look != null else 0.0))
		_status_looks.step(real_delta, _status_clock, _spectacle.view_boxes(), table.drawn if table != null else null)
	if _reel_lines != null:
		_reel_lines.combat = combat
		_reel_lines.step(real_delta)
	_intro_wait.settle()
	_job_hits._step_reactions(real_delta)
	_job_beams._step_shown_beams(real_delta)
	_job_flashes._step_flashes(real_delta)
	_flashes_shown = 0
	_hit_sounds = 0
	_job_beams._draw_live_beams(real_delta)
	_profile_mark(1)
	# What Feel draws of the spell runtime's live state, asked of its view (core/spells/spells_view.gd).
	var seen: SpellsView = SpellsView.of(spells)
	if _swing_trails != null:
		_swing_trails.step(seen.swings() if seen != null else null, _clock, _job_beams._swing_ramp, preset.beam_alpha, _spectacle.births if _spectacle.motes_on() else null, _job_beams._swing_shader_of, seen.rakes() if seen != null else null, seen.cuts() if seen != null else null)
	if _stand_ins != null:
		_stand_ins.step(seen.stand_ins() if seen != null else null, _actor_table(), real_delta)
	if _spectacle.motes_on():
		_pulse_rings.step(seen.pulses() if seen != null else _no_rings, real_delta, _job_beams._swing_ramp, _spectacle.births)
	if _smoke_rings != null:
		_smoke_rings.step(seen.pulses() if seen != null else null, real_delta)
	if _lob_looks != null:
		_lob_looks.step(seen.lobs() if seen != null else null, _job_beams._swing_ramp, _spectacle.births if _spectacle.motes_on() else null, real_delta)
	if _thunderbolt_looks != null:
		_profile_mark(2)
		var bolts: ThunderboltView = seen.bolts() if seen != null else null
		_sky_strikes.flashes = flash_enabled
		_sky_strikes.take(bolts, _actor_view(), projectiles.grid() if projectiles != null and is_instance_valid(projectiles) else null, real_delta)
		_storm_rings.step(_actor_view(), real_delta)
		_storms.step(real_delta, _sky_strikes.light(), _sky_strikes.lit_at(), flash_enabled, _sky_strikes.torn(), _storm_rings)
		_thunderbolt_looks.step(bolts, _job_beams._swing_ramp)
		_profile_mark(PROFILE_BOLTS)
	if _bell_looks != null:
		_bell_looks.step(seen.bells() if seen != null else null, _job_beams._swing_ramp)
	if _fence_looks != null:
		_fence_looks.step(seen.fences() if seen != null else null, _job_beams._swing_ramp, _clock, real_delta, Engine.get_physics_interpolation_fraction())
	if _orb_looks != null:
		_orb_looks.flashes = flash_enabled
		_orb_looks.step(projectiles.shot_view if projectiles != null and is_instance_valid(projectiles) else null, real_delta, Engine.get_physics_interpolation_fraction())
	if _saw_looks != null:
		_saw_looks.step(seen.saws() if seen != null else null, _job_beams._swing_ramp, _spectacle.births if _spectacle.motes_on() else null, real_delta)
	if _rope_looks != null:
		_rope_looks.step(seen.ropes() if seen != null else null, _job_beams._swing_ramp, _spectacle.births if _spectacle.motes_on() else null, real_delta)
	if _slam_slabs != null:
		_slam_slabs.grid = grid_now
		_slam_slabs.step(real_delta)
	if _smash_looks != null:
		_smash_looks.step(seen.smashes() if seen != null else null, _job_beams._swing_ramp, _spectacle.births if _spectacle.motes_on() else null, real_delta)
	if _wisp_looks != null:
		_profile_mark(2)
		_wisp_looks.step(seen.wisps() if seen != null else null, _job_beams._swing_ramp, _spectacle.births if _spectacle.motes_on() else null)
		_profile_mark(PROFILE_WISPS)
	if _portal_look != null:
		_job_view._step_portals()
	_job_statuses._status_plumes(real_delta)
	if not _fall_motes.is_valid():
		_fall_motes = _job_statuses._throw_fall_motes
	_spectacle.lift_bodies(_actor_table(), real_delta)
	_armory.actor_table = _actor_table()
	_fall_look.step(_actor_table(), real_delta, _fall_motes if _spectacle.motes_on() else Callable())
	if _sheep_looks != null:
		_sheep_looks.step(_actor_table(), _near_bodies, real_delta)
	if _wool_winds != null:
		_wool_winds.step(real_delta)
	_leap_look.step(_actor_table(), _near_bodies, real_delta)
	if _fade_look != null:
		_fade_look.step(_actor_table(), _near_bodies, real_delta)
	if _ghost_look != null:
		_ghost_look.step(_actor_table(), _near_bodies, real_delta)
	if _hover_end_look != null:
		_hover_end_look.step(_actor_table(), _near_bodies, real_delta)
	if _stopped_time_look != null:
		_stopped_time_look.step(_actor_table(), _near_bodies, real_delta)
	if _glass_look != null:
		_glass_look.step(_actor_table(), real_delta)
	if not _rise_motes.is_valid():
		_rise_motes = _throw_rise_motes
	if _departure_rise != null:
		_departure_rise.step(_actor_table(), real_delta, _rise_motes if _spectacle.motes_on() else Callable())
	if _sendoff_flights != null:
		_sendoff_flights.step(real_delta)
		_rack_looks.step(real_delta)
		_smith_looks.step(_actor_table(), real_delta)
	if _heartwood_rise != null:
		_heartwood_rise.step(real_delta)
	if _spawn_look != null:
		_spawn_look.step(_actor_table(), real_delta)
	if _entrance_look != null:
		_burials.step(real_delta)
		_last_foe.step(_actor_table())
		_boss_night.step(_actor_view(), _burials, real_delta)
		_spectacle.set_night(_boss_night.night)
		_floor_break_look.step(real_delta, _boss_night.night)
		_party_rings.step(_actor_view(), _boss_night.night, real_delta, _prop_tops)
		_entrance_look.step(_actor_table(), real_delta, _burials)
		if _boss_night.night > 0.0:
			# After it: a burial lets the lamps burn low nearer by, and the night is still out there.
			_spectacle.hush(_boss_night.at, _boss_night.reach(), BossNight.LAMPS)
	_profile_mark(2)
	var picture: Rect2 = _job_view._picture()
	var focus: Vector2 = _job_view._focus(picture)
	# The world's stirs first (atmosphere E): the cover, the lights and the motes read them.
	_spectacle.step_stirs(_clock, picture)
	shade_field.finish()
	_lit_shades.step(real_delta)
	_window_watchers.step(real_delta, picture, _actor_view())
	_passers.step(real_delta, picture)
	_watching_eyes.step(real_delta, picture, _actor_view())
	_own_places.step(real_delta, _actor_view())
	_room_creatures.step(real_delta, picture, _spectacle.stirs, _clock)
	_lodgers.step(real_delta, picture, _actor_view(), _spectacle.stirs, _clock)
	_last_door.step(real_delta, _actor_view())
	_room_noises.step(real_delta, picture)
	_cover_rooms.step(_clock, _actor_table(), focus, _spectacle.pool if _spectacle.motes_on() else null, picture, _spectacle.stirs.version, _spectacle.stirs.hand_to)
	_bed_aim.step(real_delta, _actor_view(), _cover_rooms.beds, projectiles.grid() if projectiles != null and is_instance_valid(projectiles) else null, _near_bodies)
	_cover_rooms.hand_aim(_bed_aim)
	_surf.step(real_delta)
	_tides.step(real_delta, _actor_view(), _near_bodies)
	if _spectacle != null and _spectacle.marks != null:
		_spectacle.marks.step_washed(real_delta)
	# The floor's look reads the light and lights it (docs/milestones/floor-look.md).
	if _cover_rooms.flats_version() != _floor_readers_version:
		_floor_readers_version = _cover_rooms.flats_version()
		var readers: Array[ShaderMaterial] = []
		_cover_rooms.flat_materials(readers)
		_spectacle.read_floor(readers, _cover_rooms)
	_spectacle.light_floor(_cover_rooms.lights.rows, _cover_rooms.lights.count)
	# The bodies the cover found part the mist (atmosphere F): one gathering, read by both.
	_spectacle.hand_bodies(cover().bodies(), cover().body_count())
	_profile_mark(3)
	# What stands where nobody has seen yet is hidden before the shadows and the lights are cast from
	# the bodies drawn (the owner, 2026-11-21, on #899): the bodies and the rooms' mists, by the mask
	# as the dark laid it last frame.
	if _unseen != null:
		_unseen_standing.step(_unseen.mask, _actor_table(), _spectacle.mist, _spectacle.room_mists, _near_bodies)
	# A wind-up's next look starts before the spectacle steps, so its spiral takes over the last's.
	if _wind_looks != null:
		_wind_looks.spells = spells
		_wind_looks.step()
	if _wind_gathers != null:
		_wind_gathers.spells = spells
		_wind_gathers.flash_on = flash_enabled
		_wind_gathers.step(_clock, _spectacle.pool if _spectacle.motes_on() else null, _spectacle.quality.wind_motes)
	_spectacle.hand_spells(seen)
	_spectacle.flashes = flash_enabled
	if _spectacle.shadows != null:
		_spectacle.shadows.long_shades = shade_field.rows if shade_field.shown else null
	_spectacle.step(_clock, _actor_table())
	shade_field.step(real_delta, _lit_shades, _actor_view(), _near_bodies, _spectacle.view_boxes(), _spectacle.glow.bodies if _spectacle.glow != null else null, _spectacle.shadows, _spectacle.quality.shade_bodies, _spectacle.jobs)
	_profile_mark(4)
	_dark_halls.step(real_delta, projectiles.grid() if projectiles != null and is_instance_valid(projectiles) else null, _actor_view(), _spectacle.light != null, _spectacle.blockers if _spectacle.shadows != null else null, _near_bodies)
	if _lanes != null:
		_lanes.spells = spells
		_lanes.step(real_delta)
	if _held != null:
		_held.spells = spells
		_job_statuses._status_sounds(real_delta, focus)
		if _fence_looks != null:
			_fence_sounds.step(_fence_looks, real_delta, focus)
		_held.step()
	_job_view._step_rooms(real_delta, seats_here)
	if _body_sounds != null:
		_body_sounds.step(real_delta, _actor_table())
	if _ambience != null:
		_ambience.step(real_delta, focus)
	_profile_mark(5)
	_words.step(real_delta)
	if _ending != null:
		# Before the remnants' own step: what it takes of them is not stepped there again.
		_ending.step(real_delta, _actor_table(), party_camera.visible_rect())
		_marker_layer.visible = _ending.markers_shown()
		_body_sounds.stage_music(_ending.is_staged(), _ending.music())
		if _ambience != null:
			_ambience.hushed = _ending.is_staged()
		_room_noises.hushed = _ending.is_staged()
	if _remnants != null:
		_remnants.step(real_delta)
	if _swallowed != null:
		_swallowed.step(real_delta)
	if _woken != null:
		_woken.step(real_delta)
	if _lopped != null:
		_lopped.step(real_delta)
	if _threads != null:
		_threads.registry = registry
		var threads_table: ActorsScript = _actor_table()
		_threads.step(real_delta, threads_table.view if threads_table != null else null, _near_bodies)
	if _sweeps != null:
		_sweeps.step(real_delta)
	if _numbers != null:
		_numbers.step(real_delta)
	_job_statuses._step_statuses(real_delta)
	_profile_mark(6)


## A biome's rooms as this machine sees and hears them (connected biomes CB12): the places heard
## (Audio's ears ask), the music and the bed of the room followed, the mouths, the gather doors'
## wizards and the dark of the unvisited rooms.
func _step_rooms(real_delta: float, seats_here: int) -> void:
	_job_view._step_rooms(real_delta, seats_here)


## What stands where nobody has seen yet, hidden (for tests).
func unseen_standing() -> UnseenStandingScript:
	return _unseen_standing


## This machine's views now: the split screen's, or the party camera's one picture as one view.
func _views_shown() -> ScreenViewsScript:
	return _job_view._views_shown()


## Sprites flashing right now (for tests).
func reacting_sprites() -> int:
	return _react_count


## Current camera kick in pixels (for tests).
func kick() -> Vector2:
	return _kick


## Current shake strength, 0 to 1.
func trauma() -> float:
	return _trauma


## Discharge arcs showing right now (for tests).
func live_arcs() -> int:
	return _job_flashes.live_arcs()


## How status `id` is shown (spell spectacle 2, S6 item 11): the `status_look()` of the element
## card whose status it is, or for a status no element puts on (freeze), of the one whose status it
## deepens from (`FeelPreset.deep_statuses`): [status, tint, look layer, card id], ElementBase's
## STATUS_LOOK_*. Empty for none (an unknown status shows nothing). Found once in the registry's
## cards.
func _status_card(id: StringName) -> Array:
	return _job_statuses._status_card(id)


## The status shown on `enemy` (empty for none), for tests.
func status_shown(enemy: Node) -> StringName:
	return _job_statuses.status_shown(enemy)


## Statuses showing right now (for tests).
func live_statuses() -> int:
	return _job_statuses.live_statuses()


## Reaction names showing right now (for tests).
func live_labels() -> int:
	return _words.live()


## Play the cue `id` (a `CueBase`, `content/cues/<id>.tres`; `cue_shown` calls this) at `at`, set
## off by `caster` (NONE for none: the enemy ramp; its body is where `away` punches from) along
## `dir`, `size` pixels big (what a part's `reach` is times; the seconds a `lasts_size` part
## lasts), in its ramp with `tint` (as `show_flash`'s `core`) and the cards of the packed `look`,
## on `target` (an actor, for `hold_target`), sent by `shot`, for what broke in the colours of the
## ramp-table source `surface` (a dying body's art; -1: the room's walls), of the spell of `tag` (its
## cards' motes and marks; 0: the tag of `shot`, if any), in `ramp` (a hat ramp, or the enemy ramp:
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
func play_cue(id: StringName, caster: int, at: Vector2, dir: Vector2 = Vector2.ZERO, size: float = 0.0, tint: Color = Color.WHITE, look: int = 0, target: int = ActorsScript.NONE, shot: int = -1, surface: int = -1, tag: int = 0, weight: bool = true, body_color: Color = Color(0.0, 0.0, 0.0, 0.0), ramp: int = CASTER_RAMP, follow: Node2D = null) -> void:
	_job_cues.play_cue(id, caster, at, dir, size, tint, look, target, shot, surface, tag, weight, body_color, ramp, follow)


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
	_job_cues.add_cue_part(type, player, prepare, needs_spray)


## Whether a cue part of the type `type` has a player.
func has_cue_part(type: StringName) -> bool:
	return _job_cues.has_cue_part(type)


## Forget the cues read so far (`cue_of`, and their plans), so the next play reads them again (a
## cue file changed, or a test's own cue).
func forget_cues() -> void:
	_job_cues.forget_cues()


## The cue `id` (`content/cues/<id>.tres`), or null when there is none or no registry yet. Read
## once per id, then kept: a cue allocates nothing.
func cue_of(id: StringName) -> CueBase:
	return _job_cues.cue_of(id)


## Warms the shaders the enemies' and the bosses' own bodies are drawn with (`SpiritBody`), whichever
## of the registry's have one, so no fight's first frame compiles one.
func _warm_bodies() -> void:
	SoulStorm.warm(ShaderWarmupScript.want, ShaderWarmupScript.BATCH, ShaderWarmupScript.RECT)
	if registry == null:
		return
	for folder: StringName in EnemyBase.FOLDERS:
		for found: Resource in registry.get_all(folder):
			if found is EnemyBase:
				ShaderWarmupScript.want_scene((found as EnemyBase).scene)
				ShaderWarmupScript.want_scene((found as EnemyBase).elite_scene)


## The shader that draws the carrier card `carrier_card`'s look in the area `drawer`, or `plain` when its
## card names none (or is drawn by another area).
func _carrier_card_shader_of(carrier_card: StringName, drawer: int, plain: Shader) -> Shader:
	return _job_beams._carrier_card_shader_of(carrier_card, drawer, plain)


## Warms the carrier cards' own shaders Feel draws (beams', one mesh each, and swing trails', a
## batch each: `Spells.look_shaders`) before the first room, as it warms its own; Spells knows
## nothing of how.
func _warm_card_looks() -> void:
	_job_beams._warm_card_looks()


## The merged beams drawn by `shader` this frame (`beam_union.gd`), or null when none has been.
func beam_union(shader: Shader) -> BeamUnion:
	return _beam_unions.get(shader) as BeamUnion


## The colour rule where beams meet (BeamUnion.MIX_*: the screenshots show each).
func set_beam_mix(rule: int) -> void:
	_job_beams.set_beam_mix(rule)


## The mesh a swing's trail is drawn as (`SwingTrailsScript.SWING_QUADS`; Q_* in
## `shot_swing.gdshader`): small quads told in their UV which quad kind and slot they are. The
## shader places them in the world, so the mesh says nothing of where: it is never culled (its box
## is the whole world). Made once.
static func swing_mesh() -> ArrayMesh:
	return FeelBeams.swing_mesh()


## The swing trails (for tests).
func swing_trails() -> SwingTrailsScript:
	return _swing_trails


## The stand-ins of swings and slams no staff holds (for tests).
func stand_ins() -> StandInsScript:
	return _stand_ins


## The lobs' look (tests).
func lob_looks() -> LobLooksScript:
	return _lob_looks


## The bells' look (tests).
func bell_looks() -> BellLooksScript:
	return _bell_looks


## The fence arcs' look (tests).
func fence_looks() -> FenceLooksScript:
	return _fence_looks


## The thunderbolts' look (tests).
func thunderbolt_looks() -> ThunderboltLooksScript:
	return _thunderbolt_looks


## The saw discs' look (tests).
func saw_looks() -> SawLooksScript:
	return _saw_looks
## The wisps' look (tests).
func wisp_looks() -> WispLooksScript:
	return _wisp_looks


## The flash kind `id` (content/flashes), or null.
func flash_kind(id: StringName) -> FlashKind:
	return _job_flashes.flash_kind(id)


## The mesh a flash is drawn as (`shot_flash.gdshader`, PARTICLES ARE GEOMETRY there): small
## quads, each told in its UV which quad kind (FLASH_Q_*) and slot it is, in FLASH_QUADS'
## order. The shader places every quad in the flash's square, or folds it away; a vertex says
## which quad and corner it is in its UV: x the slot + 0.25 or 0.75, y the kind + 0.25 or 0.75.
## Made once.
static func flash_mesh() -> ArrayMesh:
	return FeelFlashes.flash_mesh()


## The mesh an explosion's part is drawn as (`shot_blast.gdshader`): its light and BLAST_PIECES
## small quads, told their kind and slot in their UV as `flash_mesh`'s. Made once.
static func blast_mesh() -> ArrayMesh:
	return FeelFlashes.blast_mesh()


## Find the flashes' special slots and write their rows with the native kernel when `on` and the
## module is loaded, else in GDScript (`flash_native`).
func set_flash_native(on: bool) -> void:
	flash_native = on
	_job_flashes.use_native(on)


## The setting: how many flashes can show at once, snapped by `EffectSlots.snap`. Returns the
## number taken.
func set_effect_slots(slots: int) -> int:
	return _job_flashes.set_effect_slots(slots)


## A shot took `element` from a flower bed at `at`: its chime (`element_sounds.gd`).
func _on_element_lent(element: StringName, at: Vector2) -> void:
	_element_sounds.lent(element, at, _clock)


## A spell's last carrier is gone (`carrier_spell_ended`): the held sounds that last as long as any of them end.
func _on_carrier_spell_ended(caster: int, tag: int) -> void:
	if _held != null:
		_held.end_spell(caster, tag)


func _on_effect_slots_changed(slots: int) -> void:
	_job_flashes.set_effect_slots(slots)


## `tint` for a word over the ground at `point` (`GroundGlare.letters`).
func letters_at(tint: Color, point: Vector2) -> Color:
	return _ground_layout.glare.letters(tint, point) if _ground_layout != null and _ground_layout.glare != null else tint


# --- The spectacle (spectacle.gd): forwards for the tests, the benchmarks and the menus ---------

## The spectacle node.
func spectacle() -> SpectacleScript:
	return _spectacle


## Every wind-up's gathering on the staff tip (for tests).
func wind_gathers() -> WindGathersScript:
	return _wind_gathers


## Every actor's damage numbers (tests).
func damage_numbers() -> DamageNumberDrawerScript:
	return _numbers


## The items on the ground's look (for tests).
func ground_items() -> GroundItemsScript:
	return _ground_items


## The coins on the floor's look (for tests).
func reward_items() -> RewardItemsScript:
	return _reward_items


func coins() -> CoinsScript:
	return _coins


## The piles of Runedust on the floor's look (for tests).
func dust_piles() -> DustPilesScript:
	return _dust_piles


func blueprints() -> BlueprintsScript:
	return _blueprints


func place_looks() -> PlaceLooksScript:
	return _place_looks


## The Rune Hollows' shrines' look (for tests).
func rune_shrines() -> RuneShrinesScript:
	return _rune_shrines


## Card `id`'s icon, from Spells (null without it): the merge look's (`special_room_looks.gd`).
func _card_icon(id: StringName) -> Texture2D:
	return spells.call(&"component_icon", id) as Texture2D if spells != null and spells.has_method(&"component_icon") else null


## The Armory's looks (for tests).
func armory_looks() -> ArmoryLooksScript:
	return _armory


## The staffs on the hub's rack (for tests).
func rack_looks() -> RackLooks:
	return _rack_looks


func smith_looks() -> SmithLooks:
	return _smith_looks


## The staffs sent home in the air (for tests).
func sendoff_flights() -> SendoffFlights:
	return _sendoff_flights


## The special rooms' look: shelves, pools and keys (connected biomes CB11; for tests).
func special_rooms() -> SpecialRoomLooksScript:
	return _special_rooms


## The gather doors' look (connected biomes CB7).
func gather_doors() -> GatherDoorLooksScript:
	return _gather_doors


## A chamber run's doors' look (CH1d; for tests).
func chamber_doors() -> ChamberDoorLooksScript:
	return _chamber_doors


## Its doors' signs (CH3; for tests).
func chamber_signs() -> ChamberDoorSignsScript:
	return _chamber_signs


## The pocket worlds' portals' look (open-world OW13).
func pocket_portals() -> PocketPortalLooksScript:
	return _pocket_portals


## A biome's pieces as heard, its mouths, key doors and secret rocks, the unvisited rooms' dark (for
## tests; connected biomes CB12).
func room_hearing() -> RoomHearingScript:
	return _hearing


func mouth_looks() -> MouthLooksScript:
	return _mouths


## The islands' looks (docs/milestones/across-the-void.md).
func isle_looks() -> IsleLooksScript:
	return _isles


## The band gates' looks (open-world OW5b).
func gate_band_looks() -> GateBandLooksScript:
	return _gate_bands


## The puzzle rooms' looks (tests).
func puzzle_looks() -> PuzzleLooksScript:
	return _puzzles


## The Magician's rooms' looks (tests, screenshots).
func trick_looks() -> TrickLooksScript:
	return _tricks


func lock_looks() -> LockLooksScript:
	return _locks


func rune_looks() -> RuneLooksScript:
	return _runes


## Each view's short fade round a far move (`view_fades.gd`; for tests).
func view_fades() -> ViewFadesScript:
	return _view_fades


## Where a teleported wizard left (for tests).
func teleport_looks() -> TeleportLooksScript:
	return _teleports


## The tiles of motes under a Void Step's wearer (for tests).
func void_tiles() -> VoidTilesScript:
	return _void_tiles


## The hub's islets drawn (meta progression MP7; for tests and the screenshots).
func islet_rise() -> IsletRiseScript:
	return _islet_rise


## The hub's folk drawn, and the beams of folk freed (meta progression MP8; for tests and the screenshots).
func hub_folk() -> HubFolkScript:
	return _hub_folk


func folk_beams() -> FolkBeamsScript:
	return _folk_beams


## The hub's dark (hub awakening HA5; for tests and the screenshots, which turn it on: `enabled`).
func hub_dark() -> HubDarkScript:
	return _hub_dark


## The hub's dark's frame (`HubDark.step`): the live rings asked of the spell runtime's view.
func _step_hub_dark(real_delta: float) -> void:
	var seen: SpellsView = SpellsView.of(spells)
	var bounds: Rect2 = projectiles.shot_view.bounds() if projectiles != null and is_instance_valid(projectiles) else Rect2()
	_hub_dark.step(real_delta, _actor_table(), seen.pulses() if seen != null else _no_rings, bounds, flash_enabled, shake_enabled, _spectacle.pool if _spectacle.motes_on() else null, projectiles.shot_view if projectiles != null and is_instance_valid(projectiles) else null)


func unseen_dark() -> UnseenDarkScript:
	return _unseen


## The parts of the world drawn this frame, for what lies out of every view (`unseen_rooms.gd`): the
## split's views' boxes (`ScreenViews`, laid this frame), else the party camera's picture where it
## was put this frame (`PartyCamera.visible_rect`): the viewport's canvas transform follows the
## camera only after this frame's process, a frame late, and on a long pan a room at the leading
## edge would come in a frame after its place on screen. Without a party camera, the spectacle's.
func _rooms_seen() -> RoomsViewBoxesScript:
	return _job_view._rooms_seen()


## What the unvisited rooms hold, not drawn (for tests).
func unseen_rooms() -> UnseenRoomsScript:
	return _unseen_rooms


## The black void under a biome's slabs (for tests).
func void_backdrop() -> VoidBackdropScript:
	return _void


## Each room's tint by its kind (CB12b; for tests and the screenshots).
func room_tints() -> RoomTintsScript:
	return _tints


## What each mouth tells of the room behind it and the held Y map (for tests; connected biomes CB9).
func mouth_symbols() -> MouthSymbolsScript:
	return _mouth_symbols


func party_map() -> PartyMapViewScript:
	return _party_map


## The gates' need marks (open-world OW4; for tests).
func gate_marks() -> GateMarksScript:
	return _gate_marks


## The need marks over the doors in the world (for tests).
func gate_world_marks() -> GateWorldMarksScript:
	return _gate_world_marks


## True when room `room`'s way is hidden behind its rock: its kind is entered by a secret (a secret
## room, a lair; `LockDoors.RULE_SECRET`), not a treasure room's rock in its own mouth.
func _way_hidden(room: int) -> bool:
	return KindIconScript.hidden_until_opened(_hearing.kind_of(room))


## True when room `room` is a secret not found yet (its kind hidden until opened, not opened): its
## rock shows no need mark (the owner, 2026-12-10: secrets stay secret).
func _secret_unfound(room: int) -> bool:
	return KindIconScript.hidden_until_opened(_hearing.kind_of(room)) and not _hearing.is_opened(room)


## The health bars over wizards whose seat is away (for tests).
func away_bars() -> AwayBarsScript:
	return _away_bars


## The seats' aim lines over the flower beds (for tests).
func bed_aim() -> BedAimScript:
	return _bed_aim


## The statuses drawn on their bodies (for tests and screenshots).
func status_looks() -> StatusLooksScript:
	return _status_looks


## The stagger meters' bars and dazes (for tests and screenshots).
func stagger_bars() -> StaggerBarsScript:
	return _stagger_bars


## The markers for teammates out of the picture (for tests).
func teammate_markers() -> TeammateMarkersScript:
	return _markers


## The markers for a fight's foes out of view (for tests).
func foe_markers() -> FoeMarkersScript:
	return _foe_markers


## The motes (null with the setting off; for tests and the benchmarks).
func motes() -> MotesScript:
	return _spectacle.pool if _spectacle != null else null


## The first room's ground cover's look (a row run's room, a biome's start room; for tests and the
## screenshots).
func cover() -> CoverScript:
	return _cover_rooms.first() if _cover_rooms != null else null


## The laid pieces' slow looks waiting for their frames (`laid_looks.gd`), for tests and the screenshots.
func laid_looks() -> LaidLooksScript:
	return _laid_looks


## Whether a new world's looks near the picture are still being drawn (`world_settle.gd`), for tests.
func world_settle() -> WorldSettleScript:
	return _world_settle


## Every room's ground cover's look (`cover_rooms.gd`: `view_of(number)`), for tests.
func cover_rooms() -> CoverRoomsScript:
	return _cover_rooms


## The floor marks (null with the setting off; for tests and the benchmarks).
func marks() -> MarksScript:
	return _spectacle.marks if _spectacle != null else null


## Spell light (null with the setting off; for tests and the benchmarks).
func light() -> SpellLightScript:
	return _spectacle.light if _spectacle != null else null


## The colour table the motes and the floor marks share.
func ramp_table() -> RampTableScript:
	return _spectacle.ramp_table()


## Use `pool` as the motes (`Spectacle.use_motes`; the benchmarks' timed pool).
func use_motes(pool: MotesScript) -> void:
	_spectacle.use_motes(pool)


## The "Particles" setting (`Spectacle.set_mote_cap`). Returns the number taken.
func set_mote_cap(cap: int) -> int:
	return _spectacle.set_mote_cap(cap)


## The "Particle amount" setting (`Spectacle.set_mote_density`). Returns the share taken.
func set_mote_density(density: float) -> float:
	return _spectacle.set_mote_density(density)


## The "Enemy attack warnings" and "Boss attack warnings" settings (`Lanes.set_shown`): whether those lanes show.
func set_enemy_telegraphs(on: bool) -> void:
	if _lanes != null:
		_lanes.set_shown(TelegraphLanes.Kind.ENEMY, on)


func set_boss_telegraphs(on: bool) -> void:
	if _lanes != null:
		_lanes.set_shown(TelegraphLanes.Kind.BOSS, on)


## The "Floor marks" setting (`Spectacle.set_floor_marks`).
func set_floor_marks(on: bool) -> void:
	_spectacle.set_floor_marks(on)


## Whether the per-frame effects' independent pieces run on the worker threads (`feel_jobs.gd`: on by
## default where the engine has threads (the web's too, perf plan F5) and 4 or more cores, never on fewer, whatever is asked). This
## machine's, never a run's: what is drawn is the same either way, but for the spells' light, which no frame waits for: from
## a worker that is late it is drawn a frame or more behind (glow_field.gd; so the screenshot scripts and the clips turn this
## off). Returns the setting.
func set_effect_threads(on: bool) -> bool:
	_spectacle.jobs.threaded = on and FeelJobsScript.default_threaded()
	return _spectacle.jobs.threaded


## Whether the effects that can are worked out by compute shaders on the GPU (`GpuCompute`: on by
## default on the desktop's Mobile renderer, never on the web's Compatibility one or headless; the light
## grid, `light_grid_gpu.gd`, and the mists' parting, `mist_parting_gpu.gd`). This machine's, never a
## run's: what is drawn is the same within a byte either way. Returns whether the light grid is on the
## GPU now.
func set_gpu_effects(on: bool) -> bool:
	GpuCompute.allowed = on
	_spectacle.use_gpu(on)
	var lit: SpellLightScript = light()
	return lit.use_gpu(on) if lit != null else false


## The "Dynamic lighting" setting (once "Spell light"; `Spectacle.set_spell_light`). Returns the
## setting.
func set_spell_light(on: bool) -> bool:
	return _spectacle.set_spell_light(on)


## The atmosphere's switches (docs/milestones/atmosphere.md, "Settings"; the spectacle hears their
## events itself): "Shadows", "Dust in the air", "Fog" and "Moving plants and props". Each returns
## the setting.
func set_shadows(on: bool) -> bool:
	return _spectacle.set_shadows(on)


func set_ambient_particles(on: bool) -> bool:
	return _spectacle.set_ambient_particles(on)


func set_fog(on: bool) -> bool:
	return _spectacle.set_fog(on)


func set_environment_interaction(on: bool) -> bool:
	return _spectacle.set_environment_interaction(on)


func _on_screen_shake_changed(enabled: bool) -> void:
	shake_enabled = enabled


func _on_screen_flash_changed(enabled: bool) -> void:
	flash_enabled = enabled


## The way home bursts open at `at` (`torn_hole.gd`): one jolt where this machine's picture shows it (the
## screen-shake setting holds).
func _on_hole_burst(at: Vector2) -> void:
	if shake_enabled and _job_view._in_picture(at):
		_job_view._shake(HOLE_JOLT)


## Loot of `tier` landed at `at`, or a chest of `tier` burst open there (world pixels): its sound
## (`loot_landings.gd`), its flash for the views that show it (very rare and up; the flash setting
## holds) and, for the fabled, a small shake where this machine's picture shows it (the screen-shake
## setting holds); nothing for loot in a room the party has not seen (`PartyMapView.reveals_loot`).
func _on_loot_shown(tier: int, at: Vector2) -> void:
	if _party_map != null and not _party_map.reveals_loot(at, LootMarkersScript.ALL_SEATS):
		# A room the party has not seen never gives its loot away (docs/milestones/run-loop.md, RL1).
		return
	_loot_landings.land(tier, at, Engine.get_process_frames())
	if _loot_markers != null:
		_loot_markers.flash(at, tier, flash_enabled)
	if shake_enabled and LootLooksScript.tier_of(tier) >= LootLooksScript.SHAKE_FROM and _job_view._in_picture(at):
		_job_view._shake(LootLooksScript.SHAKE_TRAUMA)


## Loot's labels, edge markers and flashes (for tests).
func loot_markers() -> LootMarkersScript:
	return _loot_markers


## How this machine's screen splits (`SplitScreenSetting`: DYNAMIC, the Voronoi split, or EQUAL,
## equal panes; the pause menu's "Split screen", `split_screen_changed`). View only.
func set_split_mode(mode: int) -> void:
	_job_view.set_split_mode(mode)


## The "Effects" setting's `mode` (`EffectsSetting`; the pause menu's "Effects", `effects_changed`):
## AUTO lets the watcher choose the row from the drawn frames' times, starting at HIGH; LOW, MEDIUM
## and HIGH draw that row. Taken in one frame (the owner's exception to "Smooth", 2026-11-22). View only.
func set_effects_mode(mode: int) -> void:
	_job_view.set_effects_mode(mode)


## The shortest frame this machine draws (seconds; 0: none known): the display's refresh and the
## frame cap (`Engine.max_fps`), so Auto never counts a 50 Hz display's frames as slow. View only.
static func shortest_frame() -> float:
	return FeelView.shortest_frame()


## Show a flash of the kind `id` (content/flashes) at `at`, aimed along `dir`, in the ramp of
## `core` (white: the colours of `ramp`, a caster's `Actors.ramp_of`: 0-3 a hat ramp, anything else
## from NONE up the enemy ramp) with the particles of the packed `look`, at `zoom`, for
## `seconds`. An arc runs `length` pixels from `at` along `dir` (its zoom is then the length). A
## flash given a `follow` node moves with it, and ends when it is gone. It takes the next slot, the
## oldest flash when they are all busy, and returns it (-1 for none, or a kind there is not; a hit's
## own flash past its share of a frame's, `_hit_flashes_full`, is none).
func show_flash(id: StringName, at: Vector2, dir: Vector2, core: Color, ramp: int, look: int, zoom: int, seconds: float, length: float = 0.0, follow: Node2D = null) -> int:
	return _job_flashes.show_flash(id, at, dir, core, ramp, look, zoom, seconds, length, follow)


## How many flashes are showing (for tests and the sheets).
func live_flashes() -> int:
	return _job_flashes.live_flashes()


## How many live flashes are of the kind `id`, and (with a `ramp` 0-4) in that ramp.
func flashes_of(id: StringName, ramp: int = -1) -> int:
	return _job_flashes.flashes_of(id, ramp)


## The core colour and look of the newest live flash of the kind `id` (for tests): [core, look].
func flash_dress(id: StringName) -> Array:
	return _job_flashes.flash_dress(id)


## The newest live flash of the kind `id` (for tests): its place, way, core colour, ramp, zoom,
## look, seconds and room light, or an empty dictionary when none shows.
func flash_info(id: StringName) -> Dictionary:
	return _job_flashes.flash_info(id)


## The actor id of a hit body (a kit Actor's `id`), or Actors.NONE for anything else.
static func _actor_of(target: Node) -> int:
	return (target as Actor).id if target is Actor else ActorsScript.NONE


## The hat ramp (0-3) of the actor `target` is, or -1 for an actor of the enemy ramp, no actor or
## an unknown one.
func _hat_ramp_of(target: Node) -> int:
	return _hat_ramp_of_id(_actor_of(target))


## `_hat_ramp_of` for the actor `id` (its body's, `_actor_of`).
func _hat_ramp_of_id(id: int) -> int:
	if id == ActorsScript.NONE:
		return -1
	var ramp: int = _ramp_of(id)
	return ramp if ProjectileManagerScript.is_hat_ramp(ramp) else -1


## Where the body `body` stands for a flash that follows it: as its event was sent, while a kept
## call shows that event (`_moment_body`), else now (`_place_seen`).
func _place_now(body: Node2D) -> Vector2:
	if body == _moment_body and _moment_place.is_finite():
		return _moment_place
	return _place_seen(body)


## Where the body `body` stands for the drawn frame: its row of the actor table's view
## (`ActorsView.place_of`, perf plan T4-10c), its node's place with no table.
func _place_seen(body: Node2D) -> Vector2:
	var table: ActorsView = _actor_view()
	return table.place_of(body) if table != null else body.global_position


## A mote of dust shaken loose `high` px over the floor at `at` (`passers.gd`).
func _drop_dust(at: Vector2, high: float) -> void:
	_spectacle.drop_dust(at, high)


## A departing wizard's motes (`DepartureRise`): light off its beam, along its trail.
## A void tile's glow (`void_tiles.gd`): `count` of the spectacle's drifting motes round `at`, in the
## Void material's light.
func _throw_void_motes(at: Vector2, count: int) -> void:
	_spectacle.status_motes(&"", LookNames.layer_of(&"drift"), at, 12.0, VoidTilesScript.BODY, count)


## What a body's look throws up (`SweepLook.play_cue`, `LookCues`, a wave that breaks on a body, `Tides`).
func _play_look_cue(cue: StringName, actor: int, at: Vector2, way: Vector2, size: float) -> void:
	_job_cues.play_cue(cue, actor, at, way, size)


## A staff sent home leaves its player's hands (`SendoffFlights`): from their body, or the slingshot with none to be seen.
func _on_staff_sent_home(seat: int, staff: KeptStaff, _instead: KeptStaff, sling: Vector2) -> void:
	var table: ActorsView = _actor_view()
	var id: int = table.shown_of_seat(seat) if table != null else ActorsScript.NONE
	var body: Actor = table.node_of(id) as Actor if id != ActorsScript.NONE else null
	_sendoff_flights.send(seat, table.ramp_of(id) if body != null else seat, staff, table.place_of(body) if body != null else sling, sling)


func _on_boss_beaten(_run_seed: int, _boss: StringName, _before: int, heartwood: int, at: Vector2) -> void:
	if heartwood > 0:
		_heartwood_rise.leave(at)


func _throw_sendoff_motes(at: Vector2, count: int, colour: Color) -> void:
	_spectacle.status_motes(&"", LookNames.layer_of(&"drift"), at, 6.0, colour, count)


func _throw_rise_motes(at: Vector2, count: int) -> void:
	_spectacle.status_motes(&"", LookNames.layer_of(&"drift"), at, 6.0, DepartureRise.MOTE_COLOUR, count)


## The actor table: `actors`, else the "Actors" autoload, kept once found while it is still in the
## tree (performance, 2026-11-02: every hit asks for it, and a lookup by path was the largest part
## of Feel's work for a hit).
func _actor_table() -> ActorsScript:
	if actors != null:
		return actors if is_instance_valid(actors) else null
	if _auto_actors != null and is_instance_valid(_auto_actors) and _auto_actors.is_inside_tree():
		return _auto_actors
	_auto_actors = null
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		_auto_actors = tree.root.get_node_or_null(^"Actors") as ActorsScript
	return _auto_actors


## The actor table for a moment (`ViewLater.hear_at`, made in the tick's steps: on the tick's own
## thread once it has one, perf plan T4-11f): `actors`, else the "Actors" autoload as `_ready` found
## it. It reads two members set only as Feel is set up, writes none and asks the tree nothing,
## which `_actor_table` does (the frame's: it looks the autoload up again when it has gone).
func _moment_table() -> ActorsScript:
	var table: ActorsScript = actors if actors != null else _moment_actors
	return table if is_instance_valid(table) else null


## A wave of the tide goes over `over`: it takes the floor marks along.
func _wash_marks(over: Rect2) -> void:
	if _spectacle != null and _spectacle.marks != null:
		_spectacle.marks.wash(over)


## What the drawn frame and the kept calls read of the actor table (perf plan T4-10c): its view
## (`Actors.view`, core/actors/actors_view.gd), the table's own arrays or, with the tick on a thread
## of its own, the copy the tick's end hands over. Only a moment (`ViewLater.hear_at`, made in the
## tick's steps) reads the table itself (`_moment_table`).
func _actor_view() -> ActorsView:
	var table: ActorsScript = _actor_table()
	return table.view if table != null else null


## Each seat's driven body's place, read from the actor table's view, written into `out` from its
## start (at most its size); how many (the laid looks' look-ahead, `LaidLooks.look_ahead`).
func _wizard_places(out: PackedVector2Array) -> int:
	var table: ActorsView = _actor_view()
	if table == null:
		return 0
	var count: int = 0
	for seat in mini(ActorsScript.SEATS, out.size()):
		var id: int = table.actor_of_seat(seat)
		if id >= 0 and table.is_open(id):
			out[count] = table.places[id]
			count += 1
	return count


## The budget of `caster` (its seat, or SHARED: no actor too), for what Feel keeps per budget.
func _budget_of(caster: int) -> int:
	var table: ActorsView = _actor_view()
	return table.budget_of(caster) if table != null else ActorsScript.SHARED


## The ramp of `caster`'s spells (NONE for no actor: the enemy ramp).
func _ramp_of(caster: int) -> int:
	var table: ActorsView = _actor_view()
	return table.ramp_of(caster) if table != null else ActorsScript.NONE


## A moment of a top flying off (`_lopped`).
func _play_lopped(cue: StringName, at: Vector2, way: Vector2, size: float) -> void:
	_job_cues.play_cue(cue, ActorsScript.NONE, at, way, size)


## The tops cut off props (for tests).
func lopped_tops() -> LoppedTopsScript:
	return _lopped


## The remnants dead layered bodies left (for tests).
func remnants() -> RemnantsScript:
	return _remnants


## The props falling into black holes (for tests).
func swallowed_props() -> SwallowedPropsScript:
	return _swallowed


## The cues the carrier card `carrier_card` names and its radius (`CarrierCard.look_cues`: [cast_cue,
## shown_cue, impact_cue, end_cue, radius, wind_cue, wind_look, expire_cue], CUE_CAST to CUE_EXPIRE), the defaults (`cast` and `impact`, radius
## 0) for an id that is no carrier card; a modifier that shows itself (`carrier_shown` `zap`, `siphon`) brings its
## own `cue` as its shown cue. Read once per card id, then kept: a cast or a hit allocates nothing.
## With no registry yet, or no carrier card id, the defaults are answered but not kept.
func _carrier_card_cues_of(carrier_card: StringName) -> Array:
	return _job_cues._carrier_card_cues_of(carrier_card)


## The lanes under way (for tests).
func lanes() -> LanesScript:
	return _lanes


## Feel's held sounds (for tests).
func held_sounds() -> HeldSoundsScript:
	return _held


## The room's sound under the music (for tests).
func ambience() -> RoomAmbienceScript:
	return _ambience


## The developer menu wants the sounds (`Events.sounds_requested`): the desk that plays them, made and loaded here alone.
func _on_sounds_requested(player: int, ui: Array[StringName]) -> void:
	if audio == null or registry == null or preset == null or _body_sounds == null:
		return
	if _sound_desk == null:
		_sound_desk = (load("res://gameplay/feel/sound_desk.gd") as GDScript).new() as Node
		_sound_desk.name = "SoundDesk"
		var names := load("res://gameplay/feel/sound_names.gd") as GDScript
		var given: Dictionary[StringName, Variant] = {
			&"audio": audio, &"registry": registry, &"events": events, &"body_sounds": _body_sounds, &"ambience": _ambience,
			&"candles": _hall_candles, &"feel_names": names.call(&"feel_names", preset, CAST_SOUND),
			&"focus": func() -> Vector2: return _job_view._focus(_job_view._picture()),
		}
		for member: StringName in given:
			_sound_desk.set(member, given[member])
		add_child(_sound_desk)
	_sound_desk.call(&"list", player, ui)


## The cast sounds (for tests).
func cast_sounds() -> CastSoundsScript:
	return _cast_sounds


## The sound of live beam `i` of `beams` (its card's hum and its infusions' loops, `beam_sounds.gd`)
## for this frame, from its caster's body (else its `origin`): an enemy's ENEMY_CAST_VOLUME quieter,
## as its cast is; a prop's none (the world's); as it dissolves (`fade`, 1 to 0) it fades with it,
## down to BEAM_FADE_FLOOR.
func _sound_beam(beams: BeamView, i: int, caster: int, origin: Vector2, fade: float) -> void:
	_job_beams._sound_beam(beams, i, caster, origin, fade)


## The motes a beam gives off over `seconds` (see BEAM_SPLASH_RATE), into the spectacle's births
## while motes are on: its path is the first `points` of `path` (x, y and how far along), `length`
## pixels long, landing at `end_at` going `end_dir`, `fade` whole (1 to 0), of the shader ramp
## `ramp` (0-3 a hat ramp, -1 the enemies'), the look `look`, the tint `tint`, the spell of `tag`.
func _beam_motes(path: PackedVector3Array, points: int, length: float, end_at: Vector2, end_dir: Vector2, fade: float, ramp: int, look: int, tint: Color, tag: int, seconds: float) -> void:
	_job_beams._beam_motes(path, points, length, end_at, end_dir, fade, ramp, look, tint, tag, seconds)


## The boss intro's sounds (for tests).
func boss_intro_sound() -> BossIntroSoundScript:
	return _intro_sound


## Plays a sound where it happens (`at`; INF: the middle of the picture), `volume` decibels on top of
## its own, at `pitch` times its own; returns the voice used, or -1 for none.
func _play(id: StringName, at: Vector2 = Vector2.INF, volume: float = 0.0, pitch: float = 1.0) -> int:
	if audio == null:
		return -1
	return audio.play(id, at, volume, AudioScript.BUS_SFX, pitch)

