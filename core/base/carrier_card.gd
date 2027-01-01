class_name CarrierCard
extends SpellComponent
## A carrier (bolt, beam, rune, dash, teleport, ...): what leaves the caster
## and ends a group when a staff is read (docs/milestones/M2-staffs.md). It sets the base
## numbers the infusions and modifiers before it then change. Its kind is `&"carrier"`.

## Staff animations (`staff_pose`): the phases a key can be in, the eases into a key, the moods
## a key can show on the staff's face (its brows), the channels a key moves and the numbers each
## key is packed into for playing (`packed_pose`: phase, at, the CHANNELS, ease, mood).
const POSE_PHASES: Dictionary = {"wind": 0, "strike": 1, "hold": 2, "after": 3}
const POSE_EASES: Dictionary = {"inout": 0, "out": 1, "in": 2, "slam": 3}
const POSE_MOODS: Array[StringName] = [&"raised", &"angry", &"furious", &"worried"]
const POSE_CHANNELS: Array[String] = ["turn", "lift", "push", "glow", "stretch", "shake", "land", "form"]
## Where each number is in a packed key, and how many a key has.
const PK_PHASE: int = 0
const PK_AT: int = 1
const PK_CHANNELS: int = 2
const PK_EASE: int = 10
const PK_MOOD: int = 11
const POSE_STRIDE: int = 12
## The shapes a staff can turn into (`staff_form`): each is drawn by the looks' `StaffForms`, which
## has one for every name here (tests/gameplay/player/test_staff_forms.gd).
const STAFF_FORMS: Array[StringName] = [&"hammer", &"spear", &"scythe", &"whip", &"flail", &"wrecker", &"bazooka", &"claws", &"chakram", &"katana"]
## The ranges of the channels a key may set (`turn` in degrees, `lift`, `push` and `shake` in
## pixels, `glow`, `land` and `form` 0 to 1, `stretch` as a share: 0.3 is 30% longer along the aim
## and thinner across).
const POSE_RANGES: Dictionary = {
	"turn": Vector2(-720.0, 720.0), "lift": Vector2(-6.0, 16.0), "push": Vector2(-12.0, 12.0),
	"glow": Vector2(0.0, 1.0), "stretch": Vector2(-0.5, 1.0), "shake": Vector2(0.0, 4.0),
	"land": Vector2(0.0, 1.0), "form": Vector2(0.0, 1.0),
}


## Damage of one hit before the element and modifiers. It may be below 1 (an atom's speck):
## health is decimal, so a 0.3 hit takes 0.3 of it.
@export var base_damage: float = 1.0
## Mana taken per cast.
@export var mana_cost: float = 0.0
## Seconds the staff is busy after this carrier leaves (its wind-down; docs/milestones/
## cast-timing.md): a cast's wind-down is its own group's carriers' and multicast cards' added up;
## a payload's adds nothing, as no staff waits on it.
@export var wind_down: float = 0.5
## Pixels per second. Ignored by STILL and RAY.
@export var speed: float = 0.0
## Seconds a shot lives. For RAY, how long the beam stays on (it hits every `SpellLimits.BEAM_TICK`).
@export var lifetime: float = 1.0
## Hit circle of one shot in pixels. For RAY, the half-width of the beam.
@export var radius: float = 4.0
## Shots per cast before modifiers (a bolt has one; split and other cards add more).
@export var shots: int = 1
## Angle in degrees the shots are spread over (360 for a full ring).
@export_range(0.0, 360.0) var spread: float = 0.0
## What it fires: the id of its carrier (`core/spells/carriers/`, docs/CARRIERS.md): &"atom" (the
## atom and bolt), &"rune",
## &"beam", &"dash", &"teleport", &"swap", &"wall", &"totem",
## &"swing" or &"hammer". The carrier decides what every other card does on it.
@export var carrier: StringName = &"atom"
## Extra targets each shot passes through before it ends.
@export var pierce: int = 0
## RAY: how far it reaches in pixels. DASH and TELEPORT: how far the caster
## moves (fixed: speed only changes how long a dash takes).
@export var ray_length: float = 0.0
## SWING: degrees the sweep hits over, centred on the aim.
@export var arc: float = 0.0
## In a wizard's hands (their souls' and copies' too): `ray_length` times this, and how many times its damage it
## fills the stagger meter of what it hits. A foe with the same card has neither (`StaffCompiler.compile`, `foe`), so
## a weapon may serve a player better and be no harder to face.
@export var wizard_reach: float = 1.0
@export var wizard_stagger: float = 1.0
## In a wizard's hands (their souls' and copies' too): this card is cast as this one instead, whole: another
## carrier with its own numbers, looks and sounds (null: as it is). It is the same card to the player, so its `id`
## and `display_name` are this card's (`move_problems`); its name, text, icon and place in the pools are this card's. A foe
## with the card, or that copies it, keeps the card as it is. Whoever reads the card's numbers asks
## `in_hands` for the one meant. Its cues are this card's too: Feel and the hit stop find them by the card's id alone.
## Written in this card's own `.tres`, as a sub-resource.
@export var wizard_move: CarrierCard = null
## How many times a plain one its weapon is, with no card on it: a slam's head, drawn and hitting as many times as wide,
## and no further out.
@export_range(1.0, 4.0, 0.05) var weapon_size: float = 1.0
## A slam's landing (cues by id, `cue_shown` where it strikes): `lands_cue` when it strikes somebody, `misses_cue` when
## nobody is under it, in place of its `end_cue`. Both or neither.
@export var lands_cue: StringName = &""
@export var misses_cue: StringName = &""
## Seconds its hit presses a body flat and holds it there before the knock takes it (0: none; never a boss).
@export_range(0.0, 0.5, 0.01) var crush: float = 0.0
## Seconds a cast of it winds up before it leaves (docs/milestones/cast-timing.md): the staff's
## pose winds, the aim follows the caster, then the carrier leaves and strikes at once. A swing
## leans back, a slam rises; most carriers have none. A payload winds up where its trigger fired.
@export var wind_up: float = 0.0
## How the staff moves when this carrier is cast (its look only; a wizard's own cast, not a payload's):
## keys, each a dictionary, played in order from the staff's pose at the cast (rest, or where the
## last animation had it) and back on the aim after the last. A key says when, as `phase` and `at`:
##   "wind"    `at` 0 to 1 of the carrier's `wind_up`
##   "strike"  `at` 0 to 1 of its strike, the carrier's own working time: a swing's sweep, a slam's
##             ring, a beam's or dash's life (a held one's until its last shot ends);
##             the others have none, so their strike keys pass at once
##   "hold"    `at` in seconds; these keys repeat for as long as the strike lasts (a held beam
##             straining), each round from the last of them
##   "after"   `at` in seconds after the strike
## and where the staff is then, every channel it leaves out at rest (0): `turn` (degrees off the aim
## locked at the cast: for a swing the way it swings, a backhand the other way; for the others
## negative lifts the head toward the top of the screen whichever way it faces), `lift` (pixels up
## off its hover; its shadow stays on the floor), `push` (pixels along the aim; negative draws it
## back), `glow` (0 to 1: light round the staff in its infusion's colour, else its player's),
## `stretch` (longer along the aim and thinner across, negative squashed), `shake` (pixels of
## jitter) and `land` (0 to 1: how far the staff is moved so its drawn tip lies on the point its
## carrier strikes, a slam's impact; nothing for a carrier that names none), `form` (0 to 1: how far
## the staff has turned into its card's `staff_form`, a slam's hammer, a javelin's spear, a scythe's blade, which grows
## out of it and goes back into it; as big as its cards grew the spell, so a bigger card grows it); the
## `ease` into it ("inout", "out" slowing into it, "in" speeding up into it, "slam" barely moving at
## first and then whipping into it: a heavy blow coming down) and a
## `mood` the face shows from then on (POSE_MOODS). Ranges in POSE_RANGES; the validator checks it.
## Example: [{"phase": "after", "at": 0.04, "push": -3, "ease": "out"}, {"phase": "after", "at": 0.2}].
@export var staff_pose: Array[Dictionary] = []
## What the staff turns into while its animation's `form` channel is above 0: one of STAFF_FORMS
## (`&"hammer"` a slam's, `&"spear"` a javelin's, `&"scythe"` a scythe's, `&"whip"` a whip's, `&"flail"` a flail's, `&"wrecker"` a flail's whose ball is off it while it is out, `&"bazooka"` a rocket's, `&"claws"` the claws' talons, `&"chakram"` a chakram's, `&"katana"` the Katana card's), `&""` for none. One shape a form, shared by every
## card that names it: a carrier names a form, it never draws one (the looks' `StaffForms`).
@export var staff_form: StringName = &""

## `staff_pose` packed into numbers for playing (POSE_STRIDE a key), made once.
var _packed_pose: PackedFloat32Array = PackedFloat32Array()
var _pose_packed: bool = false
## Knockback of one hit in pixels per second; 0 for the usual `SpellLimits.KNOCKBACK`.
@export var knockback: float = 0.0
## What its hit turns whom it hits into for a while (`PolymorphKind`; the Polymorph card's sheep); null for
## every card that turns nobody.
@export var turns_into: PolymorphKind = null
## And for how many seconds at level 1 (its `levels` make it longer).
@export var turned_seconds: float = 0.0
## A pulling carrier's (a black hole's, docs/milestones/black-hole-carrier.md): how far from its middle
## its pull begins (pixels; Bigger and Growth widen it with its radius) and how hard it pulls at its
## core (pixels per second, before a body's mass). 0 on every carrier that does not pull.
@export var pull_reach: float = 0.0
@export var pull_strength: float = 0.0
## A carrier that opens small and grows as it goes (a black hole: the owner, 2026-12-03): the share
## of its full size it opens at (0 to 1; 0, the default, for one that opens full), the seconds it is
## born for, still and that small where it opens, and then the seconds it takes to open fully (0: over
## the rest of its life, full only as it ends: the black hole, the owner, 2026-12-04).
@export var grow_from: float = 0.0
@export var birth_time: float = 0.0
@export var grow_time: float = 0.0
## How violently a black hole's collapse bursts with what it consumed (0: as ever; each 1 a bang,
## `SpellLimits.HOLE_BANG_*`): no card sets it, a relic raises it (The Big Bang, a card change of
## `collapse_bang`, plus 1 a copy).
@export var collapse_bang: float = 0.0
## The cues this carrier plays at its moments (`content/cues/`, by id; `gameplay/feel` plays them,
## docs/milestones/spell-spectacle-2.md, S6 2), so how a carrier looks is cue files, not keys of its
## own: `cast_cue` on its caster's staff as a seat's cast of it leaves (`spell_cast`, at the end of its wind-up: the flash, a ring with
## it, the camera kicked back; `cast` when not given); `shown_cue` where the carrier shows itself
## (`carrier_shown`, whoever casts it: where a teleport leaves, each
## end of a swap's trade, a totem appearing), as big as the event's `length`; `impact_cue`
## where its shots strike, on a body or a wall (`projectile_impact`: the flare in the shot's colours
## and cards; `impact` when not given), as big as its `radius`; and `end_cue` where a carrier with no
## shot ends (`carrier_ended`: a teleport or dash landing, a slam's strike, a totem
## going), as big as that event says; `expire_cue` where one of its shots' life runs out (not on a
## wall: `projectile_expired`; a wall crumbling; a bolt with none plays `expire`), as big as its
## `radius`; `wind_cue` while a cast of it winds up (`cast_winding`:
## an enemy's telegraph, only for a caster not on the players' team; its `size` the wind-up's
## seconds; `wind`, a lane along the aim, when not given; docs/milestones/cast-timing.md, T6b);
## and `wind_look` on its caster's staff tip while a cast of it winds up, for any caster, wizards
## too (`cast_winding`'s `look_cards`: a Black Hole's motes spiralling into the tip; its `size` its share's
## seconds, a `spiral` part lasting its share and following the tip; none when not given). A cast of several carriers (a multicast) shows each carrier's in turn, in staff order,
## each for its own share of the wind-up (its `wind_up`; its staff's own share goes to the first that
## names one; a carrier that names none shows nothing for its share: `CompiledGroup.wind_look_cards`).
## Empty plays nothing there. A new carrier names its cues in its own `.tres`; Feel's preset has none
## of them.
@export var cast_cue: StringName = &"cast"
## Its own cast sound (a sound id): what any actor's cast of it sounds as it leaves the staff (Feel's
## cast sounds, `gameplay/feel/cast_sounds.gd`; the infusions it carries add their faint
## `ElementBase.cast_hint`s over it). Empty: the shared `cast`. Its recipe is in the card's own
## `sounds/<id>/` folder (audio/README.md).
@export var cast_sound: StringName = &""
## Its own hit sound (a sound id): what a hit of its shots, sweep or ray sounds on a body (Feel's
## hits; the hit names its card, `HitProfile.card`, and Feel reads this from it). Empty: its hit
## kind's sound (Feel's preset, `kind_looks`). Its recipe is in the card's own `sounds/<id>/` folder.
@export var hit_sound: StringName = &""
## Its held sound (a sound id; empty: none): a loop held from its caster while one of it is live (a
## beam's hum, Feel's beam sounds, `gameplay/feel/beam_sounds.gd`), its infusions' `ElementBase.held_hint`s
## under it. Its recipe is in the card's own `sounds/<id>/` folder.
@export var held_sound: StringName = &""
@export var shown_cue: StringName = &""
@export var impact_cue: StringName = &"impact"
@export var end_cue: StringName = &""
@export var expire_cue: StringName = &""
@export var wind_cue: StringName = &"wind"
## The cue on its caster's staff tip while any caster winds it up (see the cues above; empty: none).
@export var wind_look: StringName = &""
## The shader that draws its carrier's look, whichever area draws it (`Carrier.look_drawer`;
## docs/milestones/card-looks.md): null for that area's plain one in core (a flying shot a bolt's
## head, a still one the plain still quad), or a canvas-item shader of the card's own, in its folder.
## For a still carrier it draws one quad a shot (each stone of a solid one) from the projectile
## manager's instance data (a wall's `stone.gdshader`, a pool's `pool.gdshader`: copy
## `carriers/pool/pool.gdshader`); for one that flies or orbits it places a shot's head from its
## instance as `shot_head.gdshader` does (include `core/projectiles/shot_head.gdshaderinc`, as the
## bolt's `bolt.gdshader` does, or copy it). The manager gives it
## a pair of batches of its own (`ProjectileManager.register_body`; every card may have its own) and
## the shader warm-up compiles it before the first room (core/README.md, "The shot shaders").
@export var look_shader: Shader = null
## The motes its carrier's still shots give off all the time while they stand (the owner,
## 2026-11-09: "use motes for everything you can", the world's magic building blocks): one
## `CardMoteStream` a stream (its kind, rate, where it leaves from in `look_shape`, how high, from
## when, how far apart), as many as its look needs (a rune's drips and the motes rising off its
## ring). Fewer while it comes and as it goes (`look_open`, `look_fade`). Feel gives them off
## (`gameplay/feel/still_motes.gd`) in the shot's colours, its infusions in turn, a share of them its
## infusions' own kinds. Empty for none.
@export var look_motes: Array[CardMoteStream] = []
## The shape of a still card's look, in its hit size as drawn (`ProjectileManager.STILL_HIT` of its
## quad): an oval's half width and half depth (a pool, seen at a slant), or a piece's half span of
## its row and its seam's depth below its middle (a wall). Its look shader reads it as the uniform
## `look_shape` (`ProjectileManager.set_body_shape`) and its motes leave from it, so the two never
## part.
@export var look_shape: Vector2 = Vector2(1.0, 1.0)
## Seconds a still card's look takes to open once placed, and the seconds of its end it fades over
## (at most `ProjectileManager.STILL_START` and `STILL_END`: its still clock tells no more). Its look
## shader reads them as the uniform `look_clock` (x open, y fade) when it draws its own coming and
## going by them (a wall's seam), and its motes come in and thin with them.
@export var look_open: float = 0.3
@export var look_fade: float = 0.8
## A still card's look lies on the floor (a pool): drawn under every body and over the floor's
## marks, not over everyone as a shot is (`ProjectileManager.set_body_ground`).
@export var look_on_floor: bool = false
## A still card's shots that overlap are drawn as one (a pool's puddles run together): its look
## shader is handed every one of its body's shots drawn this frame (`ProjectileManager.MERGE_MOST`
## at most, the uniforms `merge_count`, `merge_place` and `merge_seed`), and draws each pixel from
## the one nearest (copy `carriers/pool/pool.gdshader`).
@export var look_merges: bool = false
## A still card's shots are holes in the world (a black hole): Feel draws the floor round each drawn in
## toward it (a lens in its light apply) and motes spiralling into it, by its look's own numbers
## (gameplay/feel/hole_looks.gd), its `look_open` its birth and its `look_fade` its collapse.
@export var look_hole: bool = false
## A still card's shots whose first infusion is of this palette material light the floor round them in its light, a
## little (&"fire": a burning pool, as burning oil does; gameplay/feel/ground_glow.gd), `look_glow_strength` bright
## (0 to 1). Empty for none, as for every other spell: an exception of the owner's for burning pools alone (2027-01-01)
## to the spells' light never lying on the floor as a disc (2026-12-26).
@export var look_glow: StringName = &""
@export_range(0.0, 1.0, 0.05) var look_glow_strength: float = 0.0
## Seconds after it is placed from which it lights the floor (a pool's: thrown, it lands `SpellLimits.POOL_LAND` later).
@export_range(0.0, 2.0, 0.05) var look_glow_from: float = 0.0
## The old names of renamed look fields this card was loaded with (`_set`), each still taken (a
## `shot_shader` is its `look_shader`), and named by `look_problems` so the card is fixed.
var _renamed: PackedStringArray = PackedStringArray()


func kind() -> StringName:
	return &"carrier"


## This card as whoever holds it casts it: its `wizard_move` for a wizard, itself for a foe (`foe`) or
## when it has none.
func in_hands(foe: bool) -> CarrierCard:
	return self if foe or wizard_move == null else wizard_move


## Every way this card is cast (`in_hands`): itself, and its `wizard_move` when it has one. For what
## reads all its looks and sounds before play.
func moves() -> Array[CarrierCard]:
	var out: Array[CarrierCard] = [self]
	if wizard_move != null:
		out.append(wizard_move)
	return out


## What is wrong with its `wizard_move` as this card's own, one line each: another `id` or
## `display_name`, other cues, or a move with a move.
func move_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if wizard_move == null:
		return found
	if wizard_move.id != id or wizard_move.display_name != display_name:
		found.append("wizard_move: it is the same card, so its `id` and `display_name` are this card's ('%s', '%s')." % [id, display_name])
	if [wizard_move.cast_cue, wizard_move.shown_cue, wizard_move.impact_cue, wizard_move.end_cue, wizard_move.wind_cue, wizard_move.wind_look, wizard_move.expire_cue] != [cast_cue, shown_cue, impact_cue, end_cue, wind_cue, wind_look, expire_cue]:
		found.append("wizard_move: its cues are this card's (looks find them by the card's id).")
	if wizard_move.wizard_move != null:
		found.append("wizard_move: a move has no move of its own.")
	return found


## A field this card's `.tres` sets that no longer exists: `shot_shader`, renamed `look_shader`
## (docs/milestones/card-looks.md), is taken as it and remembered for `look_problems`, so a card
## written before the rename (or a branch) never loads clean and draws plain in silence.
func _set(property: StringName, value: Variant) -> bool:
	if property == &"shot_shader":
		look_shader = value as Shader
		if not _renamed.has("shot_shader"):
			_renamed.append("shot_shader")
		return true
	return false


## Its cues and how big its impact cue plays, for looks (`gameplay/feel`, which reads no spell
## field): [cast_cue, shown_cue, impact_cue, end_cue, radius, wind_cue, wind_look, expire_cue]. A new
## Array each call.
func look_cues() -> Array:
	return [cast_cue, shown_cue, impact_cue, end_cue, radius, wind_cue, wind_look, expire_cue]


## What is wrong with its looks, one line each (empty when nothing is): a look shader that is not
## a canvas-item shader, one its carrier never draws, an old field name, motes never given off, a
## floor or merging look on a shot that is not still. Whether the cues it names exist is the registry's to say
## (tests/content/spells/test_carrier_looks.gd).
func look_problems() -> PackedStringArray:
	var found := PackedStringArray()
	for name: String in _renamed:
		found.append("%s: `%s` was renamed `look_shader`: rename it in the card's .tres" % [id, name])
	if look_shader != null and look_shader.get_mode() != Shader.MODE_CANVAS_ITEM:
		found.append("%s: look_shader '%s' is not a canvas_item shader" % [id, look_shader.resource_path])
	if look_shader != null and Carriers.exists(carrier) and Carriers.of(carrier).look_drawer() == Carrier.LOOK_NONE:
		found.append("%s: look_shader '%s' is never drawn: its carrier `%s` has no look of its own (Carrier.look_drawer)" % [id, look_shader.resource_path, carrier])
	if not look_motes.is_empty() and Carriers.exists(carrier) and (Carriers.of(carrier).look_drawer() != Carrier.LOOK_STILL or look_shader == null):
		found.append("%s: look_motes are never given off: only a still carrier's shots drawn by a look_shader of the card's own give them off" % id)
	if look_glow != &"" and not Palette.has(look_glow):
		found.append("%s: look_glow '%s' is no material of the palette" % [id, look_glow])
	if (look_glow != &"") != (look_glow_strength > 0.0):
		found.append("%s: look_glow and look_glow_strength go together: one without the other lights nothing" % id)
	if look_glow != &"" and Carriers.exists(carrier) and (Carriers.of(carrier).look_drawer() != Carrier.LOOK_STILL or look_shader == null):
		found.append("%s: look_glow is a still look's: only a still carrier's shots drawn by a look_shader of the card's own light the floor" % id)
	if look_hole and Carriers.exists(carrier) and (Carriers.of(carrier).look_drawer() != Carrier.LOOK_STILL or look_shader == null):
		found.append("%s: look_hole is a still look's: only a still carrier's shots drawn by a look_shader of the card's own are holes" % id)
	if (look_on_floor or look_merges) and Carriers.exists(carrier) and (Carriers.of(carrier).look_drawer() != Carrier.LOOK_STILL or look_shader == null):
		found.append("%s: look_on_floor and look_merges are a still look's: only a still carrier's shots drawn by a look_shader of the card's own lie on the floor or merge" % id)
	for stream: CardMoteStream in look_motes:
		if stream == null:
			found.append("%s: an empty look mote stream" % id)
		else:
			found.append_array(stream.problems(id))
	if look_shape.x <= 0.0 or look_shape.y < 0.0:
		found.append("%s: look_shape %s has no size: its width must be above 0 and its depth not below" % [id, look_shape])
	if look_open < 0.0 or look_fade < 0.0:
		found.append("%s: look_open %s and look_fade %s are seconds, never below 0" % [id, look_open, look_fade])
	return found


## True when its staff animation lands the staff on the point its carrier strikes (a key with a
## `land`): what the alignment checks cast (docs/CARRIERS.md, "Lining a staff animation up with its
## look").
func lands() -> bool:
	for key: Dictionary in staff_pose:
		if float(key.get("land", 0.0)) > 0.0:
			return true
	return false


## `staff_pose` as numbers, POSE_STRIDE a key (phase, at, the POSE_CHANNELS, ease, mood: 0 for
## none, else 1 + its place in POSE_MOODS), made the first time it is asked for. A key with a
## name it does not know packs as rest (the validator reports it).
func packed_pose() -> PackedFloat32Array:
	if _pose_packed:
		return _packed_pose
	_pose_packed = true
	_packed_pose = pack_pose(staff_pose)
	return _packed_pose


static func pack_pose(keys: Array[Dictionary]) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(keys.size() * POSE_STRIDE)
	for n in keys.size():
		var key: Dictionary = keys[n]
		var at: int = n * POSE_STRIDE
		out[at + PK_PHASE] = float(POSE_PHASES.get(key.get("phase", "after"), POSE_PHASES["after"]))
		out[at + PK_AT] = float(key.get("at", 0.0))
		for c in POSE_CHANNELS.size():
			out[at + PK_CHANNELS + c] = float(key.get(POSE_CHANNELS[c], 0.0))
		out[at + PK_EASE] = float(POSE_EASES.get(key.get("ease", "inout"), 0))
		out[at + PK_MOOD] = float(POSE_MOODS.find(StringName(str(key.get("mood", "")))) + 1)
	return out


func ranges() -> Dictionary:
	var limits: Dictionary = super()
	limits.merge({
		"base_damage": Vector2(0.05, 200),
		"wizard_reach": Vector2(1.0, 4.0),
		"wizard_stagger": Vector2(1.0, 16.0),
		"weapon_size": Vector2(1.0, 4.0),
		"crush": Vector2(0.0, 0.5),
		"mana_cost": Vector2(0.0, 100.0),
		"wind_down": Vector2(0.0, 10.0),
		"speed": Vector2(0.0, 2000.0),
		"lifetime": Vector2(0.05, 20.0),
		"radius": Vector2(1.0, 64.0),
		"shots": Vector2(1, 24),
		"spread": Vector2(0.0, 360.0),
		"pierce": Vector2(0, 16),
		"ray_length": Vector2(0.0, 1024.0),
		"arc": Vector2(0.0, 360.0),
		"wind_up": Vector2(0.0, 2.0),
		"knockback": Vector2(0.0, 2000.0),
		"pull_reach": Vector2(0.0, 512.0),
		"pull_strength": Vector2(0.0, 2000.0),
		"grow_from": Vector2(0.0, 1.0),
		"grow_time": Vector2(0.0, 20.0),
		"birth_time": Vector2(0.0, 5.0),
		"collapse_bang": Vector2(0.0, 4.0),
	})
	return limits


## The ranges, and a carrier id that names no carrier.
func range_problems() -> PackedStringArray:
	var problems: PackedStringArray = super()
	if (lands_cue == &"") != (misses_cue == &""):
		problems.append("lands_cue, misses_cue: a slam names both or neither")
	if not Carriers.exists(carrier):
		problems.append("carrier: %s is no carrier (one of %s)" % [carrier, ", ".join(Carriers.ids())])
	return problems
