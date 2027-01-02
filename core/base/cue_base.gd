class_name CueBase
extends Resource
## A cue: a moment's look and weight, as data (gameplay/feel plays it: `Feel.play_cue`, or the
## `cue_shown` event). One `.tres` per cue under `content/cues/`, found by its `id` (the registry's
## folder `cues`), so a new moment (an exploding barrel, a boss's death) is a new file and no list
## is edited. A cue is played at a point with what set it off: who (its ramp), which way, how big
## (its `size` in pixels, the radius of an explosion or the reach of a ground strike; seconds for
## a telegraph), its element's colour and its cards. Feel's moments with a life of their own
## (beams, swing trails, statuses, ghosts) are not cues; a dash's start, path and landing are (S5;
## its path a `stream` part of its start).
##
## The cue's `parts` are each a Dictionary of a part type (its `part`; PART_TYPES, each with the
## keys it may have). Feel plays each part by the player of its type (`Feel.add_cue_part`;
## docs/milestones/spell-spectacle-2.md, S1), so a new kind of part is a row in PART_TYPES (and
## its checks in `_type_problems`, if it has any) and a player in Feel or its spectacle.
##
## A `lane` part (docs/milestones/cast-timing.md, T6b) is a telegraph: a lane from its caster's
## staff tip along its live aim, as long as the carrier of the cue's `tag` reaches (times `reach`,
## 1 by default) and as wide as it hits, in the cue's tint (or its own `color`, a Color, for a caster
## whose line must be told from the others' at a glance), brightening, its dashes marching and its
## arrowhead growing until the cast leaves (`Spells.is_winding`; `size` is the wind-up's seconds).
## A carrier that is not aimed (a nova, an orbit) shows none, but for a beam that circles its caster:
## a lane for each copy, its arrow the way it will turn. `gameplay/feel/lanes.gd` draws it.
##
## A `spiral` part (the owner, 2026-12-04: "The wind_up of a black hole should be spiraling(?) motes
## being sucked into the wand tip") is a wind-up's look on its caster's staff tip: motes drawn in from
## around the tip, spiralling inward and gone into it, quicker as the wind-up runs out, following the
## tip as the staff turns, for its look's window of the wind-up (its carrier's share, a multicast's in
## turn: `gameplay/feel/wind_looks.gd`; the whole wind-up where it is the last; a chill or a freeze
## stretches or holds it; `size` is the window's seconds), in its caster's colours and the cue's tint;
## a spiral whose window follows on takes it over seamlessly; when its window ends, the cast leaves or
## it is cancelled the motes left fall in hard and are gone. Played only by a
## wind-up's cue (a card's `wind_look`); elsewhere it shows nothing. Its keys:
##   `reach`      how far out of the tip its motes are drawn from, pixels (SPIRAL_REACH when not given)
##   `pace`       how many times as fast it turns and draws in as the wind-up ends (SPIRAL_PACE when
##                not given; 1 keeps its pace)
## `gameplay/feel/wind_spirals.gd` draws it, as a black hole's arms (`hole_arms.gd`).
##
## A `wool` part is a wind-up's look on its caster's staff tip too: tufts of wool drift in from `reach` pixels
## round it (WOOL_REACH when not given; SPIRAL_REACHES' range) and pile up into a ball, packed tight as the cast
## leaves (a foe's Polymorph). Played only by a wind-up's cue. `gameplay/feel/wool_winds.gd` draws it.
##
## A `plume` part (the owner, 2026-12-17) leaves a smoke plume standing where the cue played: a
## burst's smoke, thinning as its seconds run (`gameplay/feel/plumes.gd`). Its keys:
##   `kind`       a plume kind's id (content/plumes; required)
##   `reach`      how far round the point its puffs are born, times the cue's size (or `radius`
##                pixels; 0 when neither is given: its kind's own spread)
##   `seconds`    how long it stands (PLUME_SECONDS when not given; at most PLUME_SECONDS_MOST)
##   `along`      where on the cue's line it stands, as every part's
##   `way`        the way its puffs are pushed off (`WAYS`: `back` out behind a cast, a rocket's
##                back-blast); each its own way out when not given
##
## A `sky_strike` part draws one strike of the storm on its caster (a body with a crown, `SkyStrikes`), of no
## carrier and with no hit: the storm's own. It has no keys.
##
## A `storm_ring` part sends rings out from its caster over a roof under a storm (`StormRings`): slates lift, rain is
## pressed aside, and the props its fences stand between hum as they pass. It has no keys.
##
## A `held` part (boss plan OB15) is a sound that lasts while its moment lasts, the `stream` part's
## counterpart: looping from its caster's body as it goes (or where it was played, with none) until
## the moment ends: a wind-up cue's until the cast leaves or is cancelled (`Spells.is_winding`), a
## move's (a staff's `move_cue`, a dash setting off) until that move ends (`carrier_ended`), any
## other cue's after its `seconds` (4 when not given), whichever comes first; the body gone ends it. Its keys:
##   `sound`      its sound id (required; silent until an `.ogg` exists)
##   `seconds`    the most it lasts
##   `volume`     decibels on top of the sound's own (0 when not given; a louder scrape, +4)
##   `with_carrier` true: it lasts until its spell has no carrier left (`carrier_spell_ended`: the last
##                of a black hole's holes, however it ends), `seconds` the most, and it sounds where the cue played, not from its caster
##                (a black hole's hum)
## A held sound the same caster already holds is taken over (its end and seconds the new part's). Feel plays it
## (`gameplay/feel/held_sounds.gd`, on core/audio).
##
## A part with no `part` (or `"part": "flash"`) is a flash Feel draws:
##   `flash`      a flash kind's id (required; content/flashes, `FlashKind`)
##   `zoom`       its size step, fixed (1 when neither this nor `reach` is given; a fraction is
##                rounded after the cue's `power`)
##   `reach`      its size from the cue's: `size` x reach pixels (Feel turns pixels into its zoom)
##   `seconds`    how long it shows (the flash's own when not given)
##   `lasts_size` true: it lasts the cue's `size` in seconds instead (a telegraph: the wait until
##                what it warns of comes), and is left out when that is 0
##   `color`      this exact colour, instead of the caster's ramp and the cue's tint
##   `plain`      true: white in no one's ramp, without the cards (stone chips)
##   `bare`       true: in the caster's ramp, without the cards (a dash's landing ring, a cast's flash)
##   `no_cards`   true: in the cue's ramp and tint, without the cards (a wall's impact ring)
##   `body`       true: in the own colour of the body the cue is of (a dying enemy's
##                `EnemyBase.hit_color`: its death puff, S6), in no one's ramp and without the
##                cards; plain white when the cue has no body colour
##   `way`        `aim` (the cue's direction, the default), `back` (against it), `right` or `up`
##   `particles`  true: left out while particles are off (the stress benchmark)
##   `floor`      true: drawn on the floor, under the bodies, instead of over everything (a ground
##                strike's flash: a slam's; an arc, an explosion's part or a status stays where it is)
##   `if_cards`   true: played only when the cue has cards (a look layer; an element's flare)
##   `if_layer`   a look layer (1 to MoteKind.LOOK_LAYERS; the LOOK_* kinds of core/projectiles):
##                played only when the cue's cards have it (lightning's arc: 5)
##   `if_size_over`, `if_size_upto`  played only when the cue's size is over this, or this or less
##                (a zap's spark into the air, 22 px at the most, burns out sooner than a zap)
## A flash kind drawn along a length (`FlashKind.along`: the `arc`) runs the cue's `size` x its
## `reach` (1 when not given) pixels from the cue's point along its way (left out when that is 0),
## and takes no `zoom`.
## A cue's line (S6, item 9): its way for its `size` pixels from its point (a staff swap is played
## at the staff's grip, along it, its size the staff's length). A flash, a motes part or a light
## may say where on it it plays: `along`, 0 (the cue's point, the default) to 1 (the line's end; 0.5
## its middle). A motes part with `line` true is thrown from all along the line instead of from one
## point (each mote from a point of it at random): a staff unravelling into motes.
## A motes part's `life` is times its kinds' own lives (0.5: a moment over twice as fast).
## A motes part with `for` (seconds, at most MOTES_FOR_MOST) is a jet: its `count` is thrown spread
## evenly over that time instead of at once, from the cue's point along its way, each with the
## part's other keys (gameplay/feel/jets.gd): a stream poured out of a staff. It takes a `count`,
## and neither `share` nor `often`.
## A motes part with `lasts_size` true is a jet as `for` is, lasting the cue's `size` in seconds
## instead (at most MOTES_FOR_MOST; left out when that is 0): a wind-up's look pouring for its window
## as long as it was told (a Charge's longer one too; a chill or a freeze after it began neither
## stretches nor holds it, as it does a `lasts_size` flash): a Thunderbolt's sparks crawling up the
## staff. It takes a `count`,
## neither `share` nor `often`, and no `for`.
## A motes part with `gather` (pixels) leaves from a cloud that wide round the cue's point and
## comes to a point at the end of the cue's line: each mote aimed at it, flying exactly that far
## (times `reach`), so they meet there (a siphon's mana knocked off a body, back into the staff
## tip). One kind by its id only; it takes no `spread`, `ring` or `line`.
## A cue played on a body (`Feel.play_cue`'s `follow`: a staff's poof, a possession's ring) follows
## it: its flashes move with the body while they last, where they were played from it, and end
## when it is gone. Its motes, marks and lights stay where it played (they fly, lie and glow in
## the room).
## A part with `"part": "motes"` throws motes instead (docs/milestones/spell-spectacle.md, P1; Feel's
## `mote.gd`, left out with the "Particles" setting or particles off), each count times the
## "Particle amount" setting:
##   `kind`       `spell` (the default): the kinds of the cue's cards (its look's layers), in its
##                ramp and colour; `surface`: the surface kinds, in the colours of what broke (the
##                room's walls, or the art of a body that died); or a kind's id (content/motes),
##                coloured as its own kind is
##   `colours`    `spell` or `surface`: the colours they cool through, in place of their kind's
##                (ash, a kind no card names, in the colours of what burned)
##   `count`      how many in all, split between the kinds (each kind's own count when not given)
##   `reach`      they fly out to the cue's `size` x reach pixels at the most (the kinds' own speed
##                when not given, or when the cue has no size)
##   `spread`     degrees round the way (the kind's own when not given; 360 all round)
##   `up`         times the kind's own speed up (1 when not given)
##   `radius`     they fly out this many pixels at the most when the cue has no size (or the part
##                no `reach`)
##   `ring`       true: all go out as fast, a ring
##   `way`        as a flash's
##   `below`      thrown from this many pixels below the cue's point (a body's feet: 8)
##   `often`      true: a moment of many a frame (a hit's spray), which stops once only the frame's
##                rows the rarer moments keep are left (`Motes.MOMENT_ROWS`), as a shot's shed does
##   `color`      this exact colour, instead of the caster's ramp and the cue's tint (not for
##                what cools through a surface's colours)
##   `body`       true: in the own colour of the body the cue is of, as a flash's `body` (a death
##                puff's sparks)
##   `bare`       true: in the caster's ramp, without the cards, as a flash's `bare` (a cast's
##                sparks, in the seat's colours)
##   `share`      each kind thrown its own count times this, the share split between the kinds,
##                as one of many a frame (a shot's end, S6: `expire`; `often` too): it leaves the moments' rows
##                to the moments and is skipped once only those are left (`Motes.shed_closed`).
##                Takes no `count`, `reach`, `radius` or `ring`: the kinds fly as they shed
## A part with `"part": "mark"` is not a flash but a floor mark (docs/milestones/spell-spectacle.md,
## P2a): stamped once into the room's mark layer, it stays until the room ends. Its keys (MARK_KEYS):
##   `mark`       the mark kind's id (`MarkKind`, content/marks; required, unless `cards`)
##   `reach`      its radius from the cue's: `size` x reach pixels
##   `radius`     its radius in pixels, when the cue has no size (or with no `reach`; 8 when neither)
##   `rot`        `random` (the default), `aim` (turned the cue's way) or `right` (not turned): a
##                crack under a quake is turned as the quake is (its `way`), so the two draw one crack
##   `step`       its radius in whole steps of this many pixels, as a flash's zoom is (a crack under a
##                quake: the quake's `step` and `reach`, so the glow cools into its own mark; the
##                owner's orchestrator, 2026-12-18, docs/STYLE.md "Smooth")
##   `cards`      true: the marks of the cue's cards instead when they have any (a frost blast
##                leaves frost where a plain one leaves its scorch); with no `mark`, only theirs
##                (a frost dash's landing leaves frost, a plain one nothing)
## A part with `"part": "light"` lights the room round the cue's point while the "Dynamic lighting" setting
## is on (S6, item 4; gameplay/feel/spell_light.gd), fading to nothing over its seconds. Its keys
## (LIGHT_KEYS):
##   `strength`   how bright at first (1 when not given; 2 at the most)
##   `reach`      how far it reaches from the cue's: `size` x reach pixels
##   `radius`     how far in pixels, when the cue has no size (or with no `reach`; 40 when neither)
##   `seconds`    how long it lasts (0.3 when not given)
##   `color`, `plain`, `bare`  its colour, as a flash's
## A part with `"part": "stream"` gives off motes from its cue's caster while it moves (a dash's
## speed streaks and its cards' particles; gameplay/feel/streams.gd): from the moment the cue plays
## until the carrier it shows ends (`carrier_ended` of its caster and spell), its caster has no
## anchor (core/projectiles' `get_anchor`), or its `seconds` run out, following that anchor and
## thrown back against the way it goes (the cue's way until it has moved). Left out with the
## "Particles" setting or particles off. Its keys (STREAM_KEYS):
##   `kind`       `dash_path` (the default: the dash path kinds, `MoteKind.dash_path`, in the
##                caster's ramp without its cards) or `spell` (the cue's cards: each try picks one of
##                its look's layers that give off particles and keeps it at a shot's rate for that
##                layer, `ProjectileManager.SPARK_RATES`, as a shot's trail does; none for no cards)
##   `rate`       tries a second (60 when not given)
##   `side`       pixels across the way it goes they leave from (spread evenly; 0 when not given)
##   `ahead`      pixels along it, either side, they leave from (0 when not given)
##   `feet_layers` the look layers that leave from its feet instead (fire's embers and frost's
##                flecks: [1, 2]), `below` pixels under it
##   `below`      how far under it its feet are (8 when not given)
##   `seconds`    the most it lasts (2 when not given), should its carrier's end never come
## A cue with a light part lights by its light parts alone: its flashes do not light the room by
## their kinds as they otherwise do (`FlashKind.room_light`), so content says how a rune or a
## heal lights.
## Its weight: `shake` (screen trauma, 0 to 1, on top of anything else's), `kick` pixels of camera
## punch `kick_way` (`down` the screen, `away` from the caster's body towards the cue, `back`
## against the cue's direction, `aim` along it: these two only when it has one, a cast's kick back),
## `hold` seconds of local stop on the caster and
## `hold_target` on the target (each held alone; nobody else waits), `hold_shot` to hold the shot
## being sent too, `stop_game` seconds of the game-wide stop (only a downed player and a boss's
## death: melee I7), and the `sound` id asked from the registry (silent until an `.ogg` exists).
## `duck` (decibels, DUCK_MOST to 0; 0, the default, none) lowers the music while its sound plays, so
## a reaction or a boss's slam is heard over it (docs/milestones/sound.md, section 5: Feel asks
## Audio's `duck` for the sound's length when it plays it; a cue with no sound file ducks nothing).
## The holds and the game-wide stop are the game's: `gameplay/combat/hit_stop.gd` plays them where
## the simulation's moments happen (online-ready N4), Feel only the rest.
##
## Its own colour and strength (S6): `color`, when it has one, is the exact colour of every flash and
## motes part that names no colour (nor `plain`, nor `bare`) of its own, and of what Feel draws of the
## moment in code (a reaction's name). `power` scales how strong it plays, by one rule (`Feel.play_cue`):
## times every flash's size (its zoom, or its size from `reach`), every motes part's count and how
## far they fly, every mark's radius and every light's reach, its holds, shake and punch; never a part's seconds, nor an
## arc's length (where it runs). A reaction's cues differ in their colour and power only.
##
## Its size (the owner, 2026-11-18: a blast sounds and looks as big as it is): `size_ref` is the size
## in pixels it is made at (0, the default: none). Played at another `size`, its motes' counts, its
## flashes' seconds, its shake and kick and its sound (deeper and louder when bigger) grow by how
## many times that it is, besides what its parts' `reach` already grows by its size (one rule,
## `gameplay/feel/cue_size.gd`). The blast's `fireball` is made at a Blast card's own radius.
##
## How often (S6, item 13): `every` seconds is the least time between two plays of the cue for the
## same actor (the one it is of; none counts as one more), so a moment that comes by the hundred (a
## body caught by a pull, every step) shows a few times a second; a play sooner is left out whole, parts and
## weight. 0 (the default) plays every time.

## The cues of moments both the game's hit-stop (gameplay/combat/hit_stop.gd) and Feel play: one
## name each, here, so the two always pick the same cue.
const REACTION_CUE: StringName = &"reaction"
const PARRY_CUE: StringName = &"parry"
const DOWNED_CUE: StringName = &"player_downed"
const ENEMY_DEATH_CUE: StringName = &"enemy_death"
const BOSS_DEATH_CUE: StringName = &"boss_death"
## A reaction's cue weighs in (its holds; Feel's sound and shake) at most once in this many
## seconds, per reaction.
const REACTION_REPEAT: float = 0.3

const WAYS: Array[StringName] = [&"aim", &"back", &"right", &"up"]
const KICK_WAYS: Array[StringName] = [&"down", &"away", &"back", &"aim"]
## The keys of each kind of part: a flash (`flash`), motes and a floor mark.
const PART_KEYS: Array[String] = ["part", "flash", "zoom", "reach", "seconds", "lasts_size", "color", "plain", "bare", "no_cards", "body", "way", "particles", "if_cards", "if_layer", "if_size_over", "if_size_upto", "along", "floor"]
const MOTE_KEYS: Array[String] = ["part", "kind", "colours", "count", "reach", "radius", "spread", "up", "ring", "way", "below", "color", "bare", "often", "share", "body", "along", "line", "life", "for", "lasts_size", "gather"]
## The longest a `motes` part throws for (its `for`, seconds).
const MOTES_FOR_MOST: float = 4.0
const MARK_KEYS: Array[String] = ["part", "mark", "reach", "radius", "rot", "step", "cards"]
const LIGHT_KEYS: Array[String] = ["part", "strength", "reach", "radius", "seconds", "color", "plain", "bare", "along"]
const STREAM_KEYS: Array[String] = ["part", "kind", "rate", "side", "ahead", "feet_layers", "below", "seconds"]
const LANE_KEYS: Array[String] = ["part", "reach", "color"]
const HELD_KEYS: Array[String] = ["part", "sound", "seconds", "volume", "with_carrier"]
const SPIRAL_KEYS: Array[String] = ["part", "reach", "pace"]
const WOOL_KEYS: Array[String] = ["part", "reach"]
const WOOL_REACH: float = 40.0
const SKY_STRIKE_KEYS: Array[String] = ["part"]
const STORM_RING_KEYS: Array[String] = ["part"]
## A `slabs` part: the floor broken under a heavy landing (`gameplay/feel/slam_slabs.gd`): its slabs jump, clack down and lie
## broken a while, out to the cue's `size` x `reach` pixels, as high as `high` pixels.
const SLABS_KEYS: Array[String] = ["part", "reach", "high"]
## A `smear` part: a heavy head's fall left in the air behind it (the same script), from over its caster to the cue's point.
const SMEAR_KEYS: Array[String] = ["part", "seconds", "wide"]
const PLUME_KEYS: Array[String] = ["part", "kind", "reach", "radius", "seconds", "along", "way"]
## A `plume` part's seconds when not given, and the most it stands.
const PLUME_SECONDS: float = 1.5
const PLUME_SECONDS_MOST: float = 8.0
## A `spiral` part's reach (pixels) and pace when not given, and their ranges.
const SPIRAL_REACH: float = 18.0
const SPIRAL_PACE: float = 3.0
const SPIRAL_REACHES: Vector2 = Vector2(4.0, 64.0)
const SPIRAL_PACES: Vector2 = Vector2(1.0, 8.0)
## The most seconds a `held` part lasts, and its volume's range in decibels.
const HELD_SECONDS: float = 30.0
const HELD_VOLUME: float = 24.0
## The deepest `duck` (decibels; core/audio's buses hold the same).
const DUCK_MOST: float = -24.0
## The part types a cue may have (a part's `part`; none is `flash`), each with the keys it may have.
const PART_TYPES: Dictionary = {&"flash": PART_KEYS, &"motes": MOTE_KEYS, &"mark": MARK_KEYS, &"light": LIGHT_KEYS, &"stream": STREAM_KEYS, &"lane": LANE_KEYS, &"held": HELD_KEYS, &"spiral": SPIRAL_KEYS, &"wool": WOOL_KEYS, &"plume": PLUME_KEYS, &"sky_strike": SKY_STRIKE_KEYS, &"storm_ring": STORM_RING_KEYS, &"slabs": SLABS_KEYS, &"smear": SMEAR_KEYS}
## What a `stream` part gives off (its `kind`).
const STREAM_KINDS: Array[StringName] = [&"dash_path", &"spell"]
## The kinds a `motes` part names besides a kind's id, and a mark part's turns.
const MOTE_GROUPS: Array[StringName] = [&"spell", &"surface"]
const MARK_ROTS: Array[StringName] = [&"random", &"aim", &"right"]

## Its name; the registry finds it by this under `cues`, and the file is `<id>.tres`.
@export var id: StringName = &""
@export var parts: Array[Dictionary] = []
@export_range(0.0, 1.0, 0.01) var shake: float = 0.0
@export_range(0.0, 8.0, 0.1) var kick: float = 0.0
@export var kick_way: StringName = &"down"
@export_range(0.0, 0.5, 0.01) var hold: float = 0.0
@export_range(0.0, 0.5, 0.01) var hold_target: float = 0.0
@export var hold_shot: bool = false
@export_range(0.0, 0.5, 0.01) var stop_game: float = 0.0
@export var sound: StringName = &""
## How far the music is lowered while its sound plays (see above; 0: not at all).
@export_range(-24.0, 0.0, 0.5) var duck: float = 0.0
## Its own colour (none while its alpha is 0), and how strong it plays (see above).
@export var color: Color = Color(0.0, 0.0, 0.0, 0.0)
@export_range(0.1, 4.0, 0.05) var power: float = 1.0
## The least seconds between two plays for the same actor (see above); 0 every time.
@export_range(0.0, 5.0, 0.01) var every: float = 0.0
## The size it is made at, in pixels (see above); 0 for none.
@export_range(0.0, 400.0, 1.0) var size_ref: float = 0.0


## Whether 0 for not yet known, then 1 or 2: the cue has a `light` part (`lights`).
var _lights: int = 0


func kind() -> StringName:
	return &"cue"


## Whether it has a `light` part, so it lights by its light parts alone (its flashes unlit). Read
## from its parts once.
func lights() -> bool:
	if _lights == 0:
		_lights = 1
		for part: Dictionary in parts:
			if StringName(part.get("part", "flash")) == &"light":
				_lights = 2
	return _lights == 2


## What is wrong with this cue, one line each (empty when nothing is): an unknown part type, way or
## key, or a number out of its range. Whether its flash kinds exist is `kind_problems`.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("a cue needs an id")
	if power <= 0.0:
		found.append("%s: power %s is 0 or less" % [id, power])
	if every < 0.0:
		found.append("%s: every %s is below 0" % [id, every])
	if size_ref < 0.0:
		found.append("%s: size_ref %s is below 0" % [id, size_ref])
	if duck > 0.0 or duck < DUCK_MOST:
		found.append("%s: duck %s is not from %s to 0 decibels" % [id, duck, DUCK_MOST])
	if not KICK_WAYS.has(kick_way):
		found.append("%s: kick_way '%s' is not one of %s" % [id, kick_way, KICK_WAYS])
	for i in parts.size():
		var part: Dictionary = parts[i]
		var type: StringName = StringName(part.get("part", "flash"))
		if not PART_TYPES.has(type):
			found.append("%s: part %d's type '%s' is not one of %s" % [id, i, type, PART_TYPES.keys()])
			continue
		var keys: Array = PART_TYPES[type]
		for key: Variant in part.keys():
			if not keys.has(String(key)):
				found.append("%s: %s part %d has an unknown key '%s'" % [id, type, i, key])
		if part.has("way") and not WAYS.has(StringName(part["way"])):
			found.append("%s: %s part %d's way '%s' is not one of %s" % [id, type, i, part["way"], WAYS])
		found.append_array(_type_problems(type, i, part))
	return found


## What else is wrong with the part `i` (`part`) of the type `type`: what its type checks beyond
## its keys and its way. A type with nothing more to check needs no line here.
func _type_problems(type: StringName, i: int, part: Dictionary) -> PackedStringArray:
	if part.has("along") and (float(part["along"]) < 0.0 or float(part["along"]) > 1.0):
		return PackedStringArray(["%s: part %d's along is not from 0 to 1" % [id, i]])
	match type:
		&"flash":
			return _flash_problems(i, part)
		&"motes":
			return _mote_problems(i, part)
		&"mark":
			return _mark_problems(i, part)
		&"light":
			return _light_problems(i, part)
		&"stream":
			return _stream_problems(i, part)
		&"held":
			return _held_problems(i, part)
		&"spiral":
			return _spiral_problems(i, part)
		&"wool":
			return _wool_problems(i, part)
		&"plume":
			return _plume_problems(i, part)
	return PackedStringArray()


## What is wrong with the `plume` part `i` (`part`): no kind, or its seconds out of range. Whether
## its kind exists is the cues' test's (content/plumes).
func _plume_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if StringName(part.get("kind", "")) == &"":
		found.append("%s: plume part %d names no kind (content/plumes)" % [id, i])
	var seconds: float = float(part.get("seconds", PLUME_SECONDS))
	if seconds <= 0.0 or seconds > PLUME_SECONDS_MOST:
		found.append("%s: plume part %d's seconds are not over 0 and at most %s" % [id, i, PLUME_SECONDS_MOST])
	return found


## What is wrong with the `spiral` part `i` (`part`): its reach or pace out of range.
func _spiral_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var reach: float = float(part.get("reach", SPIRAL_REACH))
	if reach < SPIRAL_REACHES.x or reach > SPIRAL_REACHES.y:
		found.append("%s: spiral part %d's reach %s is not from %s to %s pixels" % [id, i, reach, SPIRAL_REACHES.x, SPIRAL_REACHES.y])
	var pace: float = float(part.get("pace", SPIRAL_PACE))
	if pace < SPIRAL_PACES.x or pace > SPIRAL_PACES.y:
		found.append("%s: spiral part %d's pace %s is not from %s to %s" % [id, i, pace, SPIRAL_PACES.x, SPIRAL_PACES.y])
	return found


## What is wrong with the `wool` part `i` (`part`): its reach out of range.
func _wool_problems(i: int, part: Dictionary) -> PackedStringArray:
	var reach: float = float(part.get("reach", WOOL_REACH))
	if reach < SPIRAL_REACHES.x or reach > SPIRAL_REACHES.y:
		return PackedStringArray(["%s: wool part %d's reach %s is not from %s to %s pixels" % [id, i, reach, SPIRAL_REACHES.x, SPIRAL_REACHES.y]])
	return PackedStringArray()


## What is wrong with the `held` part `i` (`part`): no sound, or its seconds or volume out of range.
func _held_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if StringName(part.get("sound", "")) == &"":
		found.append("%s: held part %d names no sound" % [id, i])
	var seconds: float = float(part.get("seconds", 4.0))
	if seconds <= 0.0 or seconds > HELD_SECONDS:
		found.append("%s: held part %d's seconds are not over 0 and at most %s" % [id, i, HELD_SECONDS])
	if absf(float(part.get("volume", 0.0))) > HELD_VOLUME:
		found.append("%s: held part %d's volume is not within %s dB" % [id, i, HELD_VOLUME])
	return found


## What is wrong with the flash part `i` (`part`): no kind, or sizes that clash or are 0 or less.
func _flash_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if StringName(part.get("flash", "")) == &"":
		found.append("%s: part %d names no flash kind" % [id, i])
	if part.has("zoom") and part.has("reach"):
		found.append("%s: part %d has both zoom and reach" % [id, i])
	if part.has("lasts_size") and (part.has("seconds") or part.has("reach")):
		found.append("%s: part %d lasts the cue's size, so it takes no seconds or reach" % [id, i])
	if float(part.get("seconds", 1.0)) <= 0.0 or float(part.get("reach", 1.0)) <= 0.0 or float(part.get("zoom", 1.0)) < 1.0:
		found.append("%s: part %d has a seconds, reach or zoom of 0 or less" % [id, i])
	if int(part.has("color")) + int(bool(part.get("plain", false))) + int(bool(part.get("bare", false))) + int(bool(part.get("no_cards", false))) + int(bool(part.get("body", false))) > 1:
		found.append("%s: part %d takes one of color, plain, bare, no_cards and body" % [id, i])
	if part.has("if_layer") and (int(part["if_layer"]) < 1 or int(part["if_layer"]) > MoteKind.LOOK_LAYERS):
		found.append("%s: part %d's if_layer is not a look layer (1-%d)" % [id, i, MoteKind.LOOK_LAYERS])
	if part.has("if_size_over") and part.has("if_size_upto") and float(part["if_size_upto"]) <= float(part["if_size_over"]):
		found.append("%s: part %d's if_size_over and if_size_upto leave no size it plays at" % [id, i])
	return found


## What is wrong with this cue's flash parts with the flash kinds `kinds` (id -> FlashKind; the
## registry's content/flashes): a kind there is not, or a zoom or lasts_size on a kind drawn along a
## length (`tests/content/test_cues.gd` checks every cue).
func kind_problems(kinds: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	for i in parts.size():
		var part: Dictionary = parts[i]
		if StringName(part.get("part", "flash")) != &"flash":
			continue
		var flash: StringName = StringName(part.get("flash", ""))
		var kind: FlashKind = kinds.get(flash) as FlashKind
		if kind == null:
			found.append("%s: part %d's flash '%s' is no flash kind (content/flashes)" % [id, i, flash])
		elif kind.along() and (part.has("zoom") or part.has("lasts_size")):
			found.append("%s: part %d's %s is drawn along the cue's size: it takes no zoom or lasts_size" % [id, i, flash])
	return found


## What is wrong with the `motes` part `i` (`part`): a kind of no name, or a number out of its
## range. Whether its kind exists is the registry's (tests/gameplay/feel/test_motes.gd).
func _mote_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if StringName(part.get("kind", "spell")) == &"":
		found.append("%s: motes part %d names no kind" % [id, i])
	if int(part.get("count", 1)) < 1 or float(part.get("reach", 1.0)) <= 0.0 or float(part.get("radius", 1.0)) <= 0.0 or float(part.get("up", 1.0)) < 0.0:
		found.append("%s: motes part %d has a count, reach or radius of 0 or less, or an up below 0" % [id, i])
	if float(part.get("spread", 0.0)) < 0.0 or float(part.get("spread", 0.0)) > 360.0:
		found.append("%s: motes part %d's spread is not 0 to 360 degrees" % [id, i])
	if part.has("colours") and not MOTE_GROUPS.has(StringName(part["colours"])):
		found.append("%s: motes part %d's colours are not one of %s" % [id, i, MOTE_GROUPS])
	var paints: int = int(part.has("color")) + int(bool(part.get("bare", false))) + int(bool(part.get("body", false)))
	if paints > 1:
		found.append("%s: motes part %d has more than one of color, bare and body" % [id, i])
	if bool(part.get("bare", false)) and StringName(part.get("kind", "spell")) == &"spell":
		found.append("%s: motes part %d is bare (without the cards) but throws the cards' kinds" % [id, i])
	if float(part.get("life", 1.0)) <= 0.0 or float(part.get("life", 1.0)) > 4.0:
		found.append("%s: motes part %d's life is not over 0 and at most 4 times its kinds'" % [id, i])
	if float(part.get("below", 0.0)) < 0.0 or float(part.get("below", 0.0)) > 32.0:
		found.append("%s: motes part %d's below is not 0 to 32 pixels" % [id, i])
	if part.has("for"):
		var lasts: float = float(part["for"])
		if lasts <= 0.0 or lasts > MOTES_FOR_MOST:
			found.append("%s: motes part %d's for is not over 0 and at most %s seconds" % [id, i, MOTES_FOR_MOST])
		if not part.has("count") or part.has("share") or bool(part.get("often", false)):
			found.append("%s: motes part %d pours for a while (for), so it takes a count, and neither share nor often" % [id, i])
	if bool(part.get("lasts_size", false)):
		if part.has("for"):
			found.append("%s: motes part %d pours for the cue's size (lasts_size), so it takes no for" % [id, i])
		if not part.has("count") or part.has("share") or bool(part.get("often", false)):
			found.append("%s: motes part %d pours for the cue's size (lasts_size), so it takes a count, and neither share nor often" % [id, i])
	if part.has("gather"):
		if float(part["gather"]) < 0.0 or float(part["gather"]) > 64.0:
			found.append("%s: motes part %d's gather is not 0 to 64 pixels" % [id, i])
		if MOTE_GROUPS.has(StringName(part.get("kind", "spell"))):
			found.append("%s: motes part %d gathers to a point, so it names one kind by its id" % [id, i])
		for key: String in ["spread", "ring", "line", "share"]:
			if part.has(key):
				found.append("%s: motes part %d gathers to a point, so it takes no %s" % [id, i, key])
	if part.has("share"):
		if float(part["share"]) <= 0.0:
			found.append("%s: motes part %d's share is 0 or less" % [id, i])
		for key: String in ["count", "reach", "radius", "ring"]:
			if part.has(key):
				found.append("%s: motes part %d sheds a share of its kinds, so it takes no %s" % [id, i, key])
	return found


## What is wrong with the mark part `part` (number `i`). Whether its mark exists is the
## registry's to say (`tests/content/test_cues.gd`).
func _mark_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if StringName(part.get("mark", "")) == &"" and not bool(part.get("cards", false)):
		found.append("%s: mark part %d names no mark (and takes no cards' marks)" % [id, i])
	if part.has("rot") and not MARK_ROTS.has(StringName(part["rot"])):
		found.append("%s: mark part %d's rot '%s' is not one of %s" % [id, i, part["rot"], MARK_ROTS])
	if float(part.get("reach", 1.0)) <= 0.0 or float(part.get("radius", 1.0)) <= 0.0:
		found.append("%s: mark part %d has a reach or radius of 0 or less" % [id, i])
	if float(part.get("step", 1.0)) <= 0.0:
		found.append("%s: mark part %d's step is 0 or less" % [id, i])
	return found


## What is wrong with the light part `part` (number `i`): a number out of its range, or more than
## one of its colours.
func _light_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	var strength: float = float(part.get("strength", 1.0))
	if strength <= 0.0 or strength > 2.0:
		found.append("%s: light part %d's strength is not above 0 and at most 2" % [id, i])
	if float(part.get("reach", 1.0)) <= 0.0 or float(part.get("radius", 1.0)) <= 0.0 or float(part.get("seconds", 1.0)) <= 0.0:
		found.append("%s: light part %d has a reach, radius or seconds of 0 or less" % [id, i])
	if int(part.has("color")) + int(bool(part.get("plain", false))) + int(bool(part.get("bare", false))) > 1:
		found.append("%s: light part %d takes one of color, plain and bare" % [id, i])
	return found


## What is wrong with the stream part `part` (number `i`): a kind it does not know, a number out
## of its range, or a feet layer that is not a look layer.
func _stream_problems(i: int, part: Dictionary) -> PackedStringArray:
	var found := PackedStringArray()
	if not STREAM_KINDS.has(StringName(part.get("kind", "dash_path"))):
		found.append("%s: stream part %d's kind '%s' is not one of %s" % [id, i, part.get("kind"), STREAM_KINDS])
	if float(part.get("rate", 1.0)) <= 0.0 or float(part.get("seconds", 1.0)) <= 0.0:
		found.append("%s: stream part %d has a rate or seconds of 0 or less" % [id, i])
	if float(part.get("side", 0.0)) < 0.0 or float(part.get("ahead", 0.0)) < 0.0 or float(part.get("below", 0.0)) < 0.0 or float(part.get("below", 0.0)) > 32.0:
		found.append("%s: stream part %d has a side or ahead below 0, or a below not 0 to 32 pixels" % [id, i])
	for layer: Variant in part.get("feet_layers", []):
		if int(layer) < 1 or int(layer) > MoteKind.LOOK_LAYERS:
			found.append("%s: stream part %d's feet layer %s is not a look layer (1-%d)" % [id, i, layer, MoteKind.LOOK_LAYERS])
	return found


## The cue of the reaction `reaction_id`: its own (`reaction_<id>`) where `find` (a cue id to its
## CueBase, or null) has one, else REACTION_CUE.
static func reaction_cue(reaction_id: StringName, find: Callable) -> StringName:
	var own: StringName = StringName("reaction_" + String(reaction_id))
	return own if find.call(own) != null else REACTION_CUE
