class_name IsleKind
extends Resource
## What lies on an island across a gap (docs/milestones/across-the-void.md; the owner, 2026-12-23: "Some
## rooms can have some void, that blocks a player if he does not have hover, or teleport or any other mean
## of crossing it. A chest or key could be a reward. Or a secret shop or something else cool"). One file
## a kind, `content/isles/<id>/<id>.tres`, found by the registry under `isles`: nothing central lists
## one. Flow (`Isles`) picks one for each room whose template marks an island (the zones below), by
## weight, from the run's chance, and tells the Rewards area what to put there; the view draws its
## keeper and its stands. Read-only content.

## The registry's folder.
const FOLDER: StringName = &"isles"
## What a kind holds: each seat's own chest; a shop of a few wares; one relic and one staff on
## pedestals, the first to come takes each.
const HOLDS_CHEST: StringName = &"chest"
const HOLDS_SHOP: StringName = &"shop"
const HOLDS_PEDESTAL: StringName = &"pedestal"
const HOLDS: Array[StringName] = [HOLDS_CHEST, HOLDS_SHOP, HOLDS_PEDESTAL]
## The zones of a template with an island (`RoomZone`): a box whose floor is the island's alone, the
## square its things are laid round, the plate that raises its bridge, and the bridge's rectangle over
## the gap, reaching the ground on both sides.
const ZONE_ISLE: StringName = &"isle"
const ZONE_GIFTS: StringName = &"isle_gifts"
const ZONE_PLATE: StringName = &"isle_plate"
const ZONE_BRIDGE: StringName = &"isle_bridge"
const ZONES: Array[StringName] = [ZONE_ISLE, ZONE_GIFTS, ZONE_PLATE, ZONE_BRIDGE]
## How far apart the things on it lie, in pixels (the seats' chests, the wares, the pedestals), and where
## a shop's keeper and sign stand from the middle (the sign on the side away from the plate).
const CHEST_STEP: float = 24.0
const WARE_STEP: float = 32.0
const PEDESTAL_STEP: float = 40.0
const WARE_DOWN: float = 10.0
const KEEPER_UP: float = 14.0
const SIGN_ASIDE: Vector2 = Vector2(44.0, -18.0)
## The most wares a shop has room for.
const MOST_WARES: int = 3

## Unique name, also its folder's.
@export var id: StringName = &""
## How likely it is, against the other kinds (above 0).
@export var weight: float = 1.0
## What it holds (one of HOLDS).
@export var holds: StringName = HOLDS_CHEST
## The reward table it is rolled from (`RewardTable`, content/rewards; a shop's shelf table).
@export var table: StringName = &""
## Whether a pocket world's room may have it (a pocket closes for good: nothing that lasts belongs there).
@export var in_pockets: bool = true
## Its keeper, drawn only (no body: it is not hurt, hurts nobody and stops nobody): a strip of `frames`
## frames of `frame_size` art pixels at 2x detail, its feet at each frame's bottom middle; none: no keeper.
@export var look: Texture2D = null
@export_range(1, 32) var frames: int = 1
@export var fps: float = 4.0
@export var frame_size: Vector2i = Vector2i.ZERO
## What it says as the bridge rises: one line of speech, at most 60 characters (empty: nothing).
@export var line: String = ""


## The part of `look` frame `frame` is (it wraps).
func frame_rect(frame: int) -> Rect2:
	return Rect2(Vector2(float(posmod(frame, frames) * frame_size.x), 0.0), Vector2(frame_size))


## Where its things lie round `middle` (world pixels), a template mirrored either way alike: the seats'
## chests by seat, the wares or the pedestals in a row.
func spots(middle: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count: int = 4 if holds == HOLDS_CHEST else (MOST_WARES if holds == HOLDS_SHOP else 2)
	var step: float = CHEST_STEP if holds == HOLDS_CHEST else (WARE_STEP if holds == HOLDS_SHOP else PEDESTAL_STEP)
	var down: float = WARE_DOWN if holds == HOLDS_SHOP else 0.0
	for at in count:
		out.append(middle + Vector2((float(at) - float(count - 1) * 0.5) * step, down))
	return out


## Where its keeper's feet stand.
static func keeper_spot(middle: Vector2) -> Vector2:
	return middle - Vector2(0.0, KEEPER_UP)


## Where a shop's reroll sign stands: aside of the keeper, away from the plate at `plate`.
static func sign_spot(middle: Vector2, plate: Vector2) -> Vector2:
	return middle + Vector2(-SIGN_ASIDE.x if plate.x > middle.x else SIGN_ASIDE.x, SIGN_ASIDE.y)


## What is wrong with it, one line each.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "The isle kind '%s'" % id
	if id == &"":
		found.append("An isle kind has no id.")
	if not is_finite(weight) or weight <= 0.0:
		found.append("%s weighs %s; it must weigh more than 0." % [name, weight])
	if not HOLDS.has(holds):
		found.append("%s holds '%s', which is none of %s." % [name, holds, HOLDS])
	if table == &"":
		found.append("%s names no reward table." % name)
	if holds == HOLDS_SHOP and in_pockets:
		found.append("%s is a shop, which outlasts a pocket world: in_pockets must be false." % name)
	if look != null and (frame_size.x <= 0 or frame_size.y <= 0 or look.get_width() < frame_size.x * frames or look.get_height() < frame_size.y):
		found.append("%s's look %s does not hold its %d frames of %s." % [name, look.get_size(), frames, frame_size])
	return found
