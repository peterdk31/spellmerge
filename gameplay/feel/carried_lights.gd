extends RefCounted
## Carried lights (docs/milestones/atmosphere.md, A): every seat's wizard carries a small light at
## its staff tip, in its hat's light shade, so in a dark room the players are lit pools and still
## the easiest thing to read (crypt rework, rule 6). While a seat drives another body (it possesses
## one) the light goes with the body it drives, still in the seat's hat colour, since that is where
## the player looks. View only: it reads where the bodies are drawn (the actor table's nodes) once
## a frame and writes one spot row a seat (`SpellLight.write_spot_row`) into a buffer made once,
## which the spectacle hands the spell light (`SpellLight.light_carried`). It knows the actors, not
## the light's batches; the spell light knows the batches, not the actors.
##
## A body that is no seat's may carry one too, by data: a `BodyLamp` under it (gameplay/actor/
## body_lamp.gd; a ghost's glow on the grass). They come after the seats' rows, LAMPS at most, and
## their strength is their body's look's to set.
##
## Smooth (docs/STYLE.md): a light never pops. Each seat's strength eases toward what it should be
## (full, dimmer while downed, out as its body falls into a hole, out when its body is gone) over
## EASE_SECONDS, at least 3 frames, and a light whose body is gone fades where it last was.

const ActorsScript := preload("res://core/actors/actors.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")

## How far a carried light reaches (px, its radius: to where it is gone), and how bright it is at
## its middle: about a torch's reach, dimmer than one (LightSpot.DEFAULT_STRENGTH 0.7), so a
## wizard is lit round itself but a candle's pool still reads as the place to stand.
const CARRIED_REACH: float = 52.0
const CARRIED_STRENGTH: float = 0.4
## The same in a boss's night (`boss_night.gd`), when the players are the light that is left.
const NIGHT_REACH: float = 120.0
const NIGHT_STRENGTH: float = 2.6
## How much of it a downed wizard keeps (its staff dims while it waits for a teammate).
const DOWNED_SHARE: float = 0.5
## The most lamps of other bodies lit at once.
const LAMPS: int = 8
## Room after the lights' own rows for what a frame adds to them before they are handed on (the spells'
## uncovering a dark hall, `WorldGlow.uncover`).
const SPARE_ROWS: int = 64
## A carried light's flicker (a little: a staff's glow, not a flame's).
const CARRIED_FLICKER: float = 0.08
## How long a whole change of strength takes (s): 0.15 is 9 frames at 60 per second.
const EASE_SECONDS: float = 0.15
## How long a whole change of a lamp's takes (s): a dead body's glow lingers a moment.
const LAMP_SECONDS: float = 0.3
## Below this strength a light is out (no row).
const OUT: float = 0.002

## The rows (ActorsScript.SEATS and LAMPS of them, made once) and how many are written this frame. Read only.
var rows: PackedFloat32Array = PackedFloat32Array()
var count: int = 0
## The actor carrying each row's light (the body its seat drives; NONE once that body is gone), so
## a body's shadow is not cast by its own light (atmosphere C, `body_shadows.gd`). Read only.
var owners: PackedInt32Array = PackedInt32Array()
## Each seat's light as drawn: its strength now, where it was last and its colour (kept so a light
## whose body is gone fades where it stood). Read only.
var strength: PackedFloat32Array = PackedFloat32Array()
var _at: PackedVector2Array = PackedVector2Array()
## Where each light stands on the floor from its tip: its body's feet (what blocking goes by).
var _ground: PackedVector2Array = PackedVector2Array()
var _colour: PackedColorArray = PackedColorArray()
## Every light put out (the hub's dark, `hub_dark.gd`: hub awakening HA5): each eases out as a light
## whose body is gone, and back in when it is lifted. View only.
var out: bool = false
## How far a boss's night has fallen (0 to 1, eased by it).
var night: float = 0.0
## Feel's clock at the last step (-1: none yet), for the ease's time.
var _last: float = -1.0

## Each lamp's slot: its instance (0: free), the strength asked, its whole and its own now, and what
## it was last (kept while it fades with its body gone).
var _lamp_id: PackedInt64Array = PackedInt64Array()
var _lamp_want: PackedFloat32Array = PackedFloat32Array()
var _lamp_whole: PackedFloat32Array = PackedFloat32Array()
var _lamp_strength: PackedFloat32Array = PackedFloat32Array()
var _lamp_at: PackedVector2Array = PackedVector2Array()
var _lamp_ground: PackedVector2Array = PackedVector2Array()
var _lamp_reach: PackedFloat32Array = PackedFloat32Array()
var _lamp_tint: PackedColorArray = PackedColorArray()
var _lamp_flicker: PackedFloat32Array = PackedFloat32Array()
var _lamp_owner: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	rows.resize((ActorsScript.SEATS + LAMPS + SPARE_ROWS) * SpellLightScript.STRIDE)
	strength.resize(ActorsScript.SEATS)
	owners.resize(ActorsScript.SEATS + LAMPS)
	_at.resize(ActorsScript.SEATS)
	_ground.resize(ActorsScript.SEATS)
	_colour.resize(ActorsScript.SEATS)
	_lamp_id.resize(LAMPS)
	_lamp_want.resize(LAMPS)
	_lamp_whole.resize(LAMPS)
	_lamp_strength.resize(LAMPS)
	_lamp_at.resize(LAMPS)
	_lamp_ground.resize(LAMPS)
	_lamp_reach.resize(LAMPS)
	_lamp_tint.resize(LAMPS)
	_lamp_flicker.resize(LAMPS)
	_lamp_owner.resize(LAMPS)


## Write this frame's rows from `table` (the actor table; null: every light fades) at Feel's clock
## `now` (real seconds).
func step(actor_table: ActorsScript, now: float) -> void:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	var delta: float = clampf(now - _last, 0.0, 0.25) if _last >= 0.0 else 0.0
	_last = now
	var whole: float = lerpf(CARRIED_STRENGTH, NIGHT_STRENGTH, night)
	var most: float = whole * delta / EASE_SECONDS
	count = 0
	for seat in ActorsScript.SEATS:
		var want: float = 0.0
		var body: Actor = _body_of(actor_table, seat)
		var owner: int = body.id if body != null else ActorsScript.NONE
		if body != null and not out:
			# What it reads of the body is its view row (`Actor.seen`, perf plan T4-10d).
			var row: BodyView = body.seen
			want = whole * (DOWNED_SHARE if row.is_downed() else 1.0) * (1.0 - row.fall_share()) * row.fade_shown()
			# The staff's tip is the row's (its last tick); it is carried where the body is drawn. The
			# ground is an offset from the tip, the same either way.
			_at[seat] = row.muzzle_position() + row.place_seen() - body.global_position
			_ground[seat] = body.global_position - row.muzzle_position()
			_colour[seat] = ProjectileManagerScript.ramp_light(table.ramp_of(table.home_of_seat(seat)))
			if strength[seat] <= OUT and delta <= 0.0:
				# The very first frame (nothing to ease from): no light yet, it eases in from the next.
				want = 0.0
		strength[seat] = move_toward(strength[seat], want, most)
		if strength[seat] <= OUT:
			continue
		# Each seat's own seed, so four staffs do not flicker together.
		var seed: float = (float(seat) + 0.5) / float(ActorsScript.SEATS)
		SpellLightScript.write_spot_row(rows, count, _at[seat], lerpf(CARRIED_REACH, NIGHT_REACH, night), _colour[seat], strength[seat], CARRIED_FLICKER, seed, _ground[seat])
		owners[count] = owner
		count += 1
	_step_lamps(delta)


## The lamps other bodies carry (`BodyLamp.lit`), each while its body is drawn. A lamp keeps a slot
## from when it comes till it has faded out where it last was, so one that comes or goes never pops.
func _step_lamps(delta: float) -> void:
	_lamp_want.fill(0.0)
	for lamp in BodyLamp.lit:
		if out or not lamp.is_visible_in_tree():
			continue
		var slot: int = _slot_of(lamp.get_instance_id())
		if slot < 0:
			continue
		var body: Actor = lamp.body()
		_lamp_id[slot] = lamp.get_instance_id()
		_lamp_want[slot] = lamp.strength * lamp.level * (body.seen.fade_shown() if body != null else 1.0)
		_lamp_whole[slot] = maxf(lamp.strength, OUT)
		# Where its body is drawn, as the staffs' tips above.
		_lamp_at[slot] = lamp.global_position + (body.seen.place_seen() - body.global_position if body != null else Vector2.ZERO)
		_lamp_ground[slot] = lamp.ground
		_lamp_reach[slot] = lamp.reach
		_lamp_tint[slot] = lamp.tint
		_lamp_flicker[slot] = lamp.flicker
		_lamp_owner[slot] = body.id if body != null else ActorsScript.NONE
	for slot in LAMPS:
		if _lamp_id[slot] == 0:
			continue
		_lamp_strength[slot] = move_toward(_lamp_strength[slot], _lamp_want[slot], _lamp_whole[slot] * delta / LAMP_SECONDS)
		if _lamp_strength[slot] <= OUT:
			if _lamp_want[slot] <= 0.0:
				_lamp_id[slot] = 0
			continue
		SpellLightScript.write_spot_row(rows, count, _lamp_at[slot], _lamp_reach[slot], _lamp_tint[slot], _lamp_strength[slot], _lamp_flicker[slot], 0.0, _lamp_ground[slot])
		owners[count] = _lamp_owner[slot]
		count += 1


## The slot lamp `id` has, else a free one (-1: none is left).
func _slot_of(id: int) -> int:
	var at: int = _lamp_id.find(id)
	return at if at >= 0 else _lamp_id.find(0)


## The body seat `seat` drives (its own wizard, or the body it possesses: `shown_of_seat`) while it
## is drawn in a tree, else null.
func _body_of(actor_table: ActorsScript, seat: int) -> Actor:
	# The frame reads the table's view, never the table (perf plan T4-10c).
	var table: ActorsView = actor_table.view if actor_table != null else null
	if table == null:
		return null
	var id: int = table.shown_of_seat(seat)
	if id == ActorsScript.NONE:
		return null
	var body := table.node_of(id) as Actor
	if body == null or not body.is_inside_tree() or body.is_queued_for_deletion() or not body.is_visible_in_tree():
		return null
	return body
