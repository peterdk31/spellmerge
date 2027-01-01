extends RefCounted
## What burning pools light the floor with (the owner, 2027-01-01: "Let fire pools glow. An exception for burning pools
## only: they light the floor a little, so the flames get brighter and more yellow"; every other spell lights it as
## `world_glow.gd` says, by the decision of 2026-12-26): a still carrier card names the infusion and the strength
## (`CarrierCard.look_glow`), and its shots that are of it first give spot rows, as burning oil's cells do
## (`cover_lights.gd`), which the spectacle hands to the spell light (`SpellLight.light_ground`).
##
## - **Many pools are one fire:** the shots are gathered into patches of PATCH px, one light a patch at the middle of its
##   shots, never brighter than one pool's, and lights that overlap share that strength by how much they do (`_shared`);
##   so a trail or a heap of pools lights the floor no brighter than a pool does.
## - **Smooth** (docs/STYLE.md): a shot's share comes from where it lies there (`look_glow_from`) and goes with its look (`look_open`, `look_fade`), and a patch's
##   strength, place and reach are eased to what its shots give, so one that ends early, or a shot that moves on to the
##   next patch, never makes the light jump.
##
## Its shots are read as the manager draws them (`StillShotView`), kept as sums until Feel's next step. View only;
## allocates nothing a frame once its patches were met.

const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const StillMotesScript := preload("res://gameplay/feel/still_motes.gd")

## The most patches lit at once (past them a new one waits for room).
const MOST: int = 48
## A patch's side (px), and how far a light reaches past its pool's own half width.
const PATCH: float = 32.0
const PAST: float = 26.0
## How long a whole change of a patch's light takes (s).
const EASE_SECONDS: float = 0.15
const FLICKER: float = 0.25
## How near a shot's first infusion's colour is to its material's own.
const SAME_COLOUR: float = 0.03

## The rows (MOST of them, made once) and how many are written. Read only.
var rows: PackedFloat32Array = PackedFloat32Array()
var count: int = 0
## Each watched card body's look, and its light's shades: {body: CardLook}, {body: colours}.
var _looks: Dictionary[int, CardLook] = {}
var _shades: Dictionary[int, PackedColorArray] = {}
## The patches lit, each its slot: {patch: slot}; and by slot (`_used`: 1 for one taken) the patch, its light as shown, and the sums of its shots
## in the last drawing (place times share in x and y, reach times share in z, the shares in w) with their colour.
var _slots: Dictionary[Vector2i, int] = {}
var _patch: Array[Vector2i] = []
var _strength: PackedFloat32Array = PackedFloat32Array()
var _place: PackedVector2Array = PackedVector2Array()
var _reach: PackedFloat32Array = PackedFloat32Array()
var _sum: PackedVector4Array = PackedVector4Array()
var _most: PackedFloat32Array = PackedFloat32Array()
var _colour: PackedColorArray = PackedColorArray()
var _used: PackedByteArray = PackedByteArray()
## The manager's clock of the drawing the sums are of, whether it was read since the last step, and the manager's count
## of drawings then.
var _seen: float = -1.0
var _seen_since: bool = false
var _draws: int = -1


func _init() -> void:
	rows.resize(MOST * SpellLightScript.STRIDE)
	_patch.resize(MOST)
	_strength.resize(MOST)
	_place.resize(MOST)
	_reach.resize(MOST)
	_sum.resize(MOST)
	_most.resize(MOST)
	_colour.resize(MOST)
	_used.resize(MOST)


## Watch the body of every still card whose shots light the floor (`shots` the view of the manager that numbered and
## draws them). Again when the view's batches grow: a card whose body is not numbered yet is skipped until then.
func attach(shots: ShotView, spells: SpellRuntime) -> void:
	_looks.clear()
	_shades.clear()
	if shots == null or spells == null:
		return
	for carrier_card: StringName in spells.glow_cards():
		var look: CardLook = spells.look_of(carrier_card, Carrier.LOOK_STILL)
		var body: int = shots.body_of(look.shader, ProjectilesScript.MESH_QUAD) if look.shader != null else 0
		if body != 0:
			_looks[body] = look
			_shades[body] = Palette.shades_of(look.glow)
			shots.watch_body(body, true)


## A watched body's still shots were drawn (`view`; read now, never kept).
func see(view: StillShotView) -> void:
	var look: CardLook = _looks.get(view.body)
	if look == null:
		return
	# Drawn again before Feel stepped (a frame with no step): the newer drawing's shots only.
	if view.time != _seen or not _seen_since:
		_seen = view.time
		_seen_since = true
		_forget()
	var shades: PackedColorArray = _shades[view.body]
	var own := Vector3(shades[1].r, shades[1].g, shades[1].b)
	for n in view.count:
		var core: Color = view.core(n)
		if Vector3(core.r, core.g, core.b).distance_to(own) > SAME_COLOUR:
			continue
		var clock: Vector2 = view.clock(n)
		var share: float = StillMotesScript.strength(clock.x - look.glow_from, clock.y, look.open, look.fade)
		if share <= 0.0:
			continue
		var at: Vector2 = view.at(n)
		var slot: int = _slot_of(Vector2i((at / PATCH).floor()))
		if slot < 0:
			continue
		var reach: float = view.reach(n) * look.shape.x + PAST
		_sum[slot] += Vector4(at.x * share, at.y * share, reach * share, share)
		_most[slot] = look.glow_strength
		_colour[slot] = shades[2]


## The patches' lights `delta` seconds on, into `rows`. `draws` counts the manager's drawings: with one since the last
## step that showed none of these shots, none are left.
func step(delta: float, draws: int) -> void:
	if draws != _draws and not _seen_since:
		_forget()
	_draws = draws
	_seen_since = false
	var eased: float = clampf(delta / EASE_SECONDS, 0.0, 1.0)
	for slot in MOST:
		if _used[slot] == 0:
			continue
		var sum: Vector4 = _sum[slot]
		if sum.w > 0.0:
			var place := Vector2(sum.x, sum.y) / sum.w
			var new: bool = _strength[slot] <= 0.0
			_place[slot] = place if new else _place[slot].lerp(place, eased)
			_reach[slot] = sum.z / sum.w if new else lerpf(_reach[slot], sum.z / sum.w, eased)
		_strength[slot] = move_toward(_strength[slot], _most[slot] * minf(sum.w, 1.0), _most[slot] * eased)
		if _strength[slot] <= 0.0:
			if sum.w <= 0.0:
				_used[slot] = 0
				_slots.erase(_patch[slot])
	count = 0
	for slot in MOST:
		if _strength[slot] <= 0.0:
			continue
		# A seed of its patch's own: its flicker never changes as its shots do.
		var seed: float = fposmod(_patch[slot].x * 0.377 + _patch[slot].y * 0.611, 1.0)
		SpellLightScript.write_spot_row(rows, count, _place[slot], _reach[slot], _colour[slot], _shared(slot), FLICKER, seed)
		count += 1


## The strength of `slot`'s light beside the others: its own, less by how much of each other's light lies on its middle
## (the light grid's falloff, squared), so what they add up to there is one pool's.
func _shared(slot: int) -> float:
	var on_it: float = 1.0
	for other in MOST:
		if other == slot or _strength[other] <= 0.0:
			continue
		var near: float = 1.0 - _place[slot].distance_to(_place[other]) / _reach[other]
		if near > 0.0:
			on_it += near * near * _strength[other] / _most[other]
	return _strength[slot] / on_it


## No light at all (another world laid).
func clear() -> void:
	count = 0
	_slots.clear()
	_strength.fill(0.0)
	_used.fill(0)
	_forget()


func _forget() -> void:
	_sum.fill(Vector4.ZERO)


## The slot of `patch`'s light, a free one for a patch not lit yet (-1: no room).
func _slot_of(patch: Vector2i) -> int:
	var known: int = _slots.get(patch, -1)
	if known >= 0:
		return known
	var slot: int = _used.find(0)
	if slot >= 0:
		_used[slot] = 1
		_slots[patch] = slot
		_patch[slot] = patch
	return slot
