class_name RayHit
extends RefCounted
## What a hit with no shot slot carries (a beam's ray, a swing's sweep, a slam's squash, a dash's
## pass, a zap or a chain jump of any of them): the projectile manager sends such
## a hit with `shot` -1, so `Spells` reads what it is from the ray being sent instead. One
## record per nesting level (a hit handler may send another ray), kept in `Spells`' stack and
## reused, so sending a ray allocates nothing (`Spells._ray_begin`, `_ray_end`).

## The tag of the carrier whose ray is being sent (0 for none: no hit matches it).
var tag: int = 0
## The way the ray goes at the body being hit: a payload fired by the hit leaves along it.
var dir: Vector2 = Vector2.ZERO
## Chain jumps the hit still has, and the target it jumped from (its key, `ProjectileManager.key_of`; 0 for none).
var chain: int = 0
var prev: int = 0
## What the hit does when it is not its spell's own `hit` (null): an echo's half, a zap's share,
## what the hit a jump came from hit with.
var hit: HitProfile = null
## A beam that crosses flower beds (`SpellBeds`) hits with more the farther along it: how many parts it
## has past its first, where each begins (pixels along its path) and what it hits with from there on
## (`hit` before the first). 0 parts for any other ray.
const PARTS_MOST: int = 4
var parts: int = 0
var part_from: PackedFloat64Array = PackedFloat64Array()
var part_hit: Array[HitProfile] = []
## The slot of the shot whose zap this is (-1 for none): the zap is a hit of that shot.
var zap_slot: int = -1
## True for a zap (a shot's or a live beam's, which has no slot): a wall it ends on sets off nothing.
var zapping: bool = false


func set_to(ray_tag: int, way: Vector2, jumps: int, from: int, with: HitProfile, of_shot: int) -> void:
	tag = ray_tag
	dir = way
	chain = jumps
	prev = from
	hit = with
	zap_slot = of_shot
	zapping = of_shot >= 0
	parts = 0


## From `along` pixels on, the ray hits with `with` (in order along it; past PARTS_MOST the last changes).
func add_part(along: float, with: HitProfile) -> void:
	if part_from.is_empty():
		part_from.resize(PARTS_MOST)
		part_hit.resize(PARTS_MOST)
	if parts < PARTS_MOST:
		part_from[parts] = along
		parts += 1
	part_hit[parts - 1] = with


## What it hits the body it is being sent at with (`ProjectileManager.ray_along`), null for its spell's own.
func hit_now(projectiles: SpellRuntime.ProjectilesScript) -> HitProfile:
	var n: int = parts
	while n > 0:
		n -= 1
		if projectiles.ray_along >= part_from[n]:
			return part_hit[n]
	return hit
