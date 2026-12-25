class_name ScarfTrickBase
extends TrickBase
## The endless scarf's numbers (docs/milestones/magician.md, "The endless scarf"): he pulls a knotted scarf
## out of his hat, some knots a pull, and any hit of a player's spell opens a knot. Played by Flow's
## `ScarfPlay`; the view reads `slide_seconds` to run the cloth out.

## The most knots a scarf may have (the state's row a trick).
const MOST_KNOTS: int = 18
const SEATS: int = 4

## How many knots a pull brings, how many pulls one player gets and how many more each further one adds.
@export var knots_a_pull: int = 3
@export var pulls: int = 3
@export var pulls_a_player: int = 1
## The seconds he has scarf for, from one pull to the next at most (sooner once every knot out is open),
## and that the cloth takes to run out to a pull's knots, which can be hit from then on.
@export var scarf_seconds: float = 30.0
@export var pull_seconds: float = 4.0
@export var slide_seconds: float = 0.6
## Where the knots lie, from the zone's middle, in the order they come; each up to
## `scatter` pixels off its place either way.
@export var path: PackedVector2Array = PackedVector2Array([
	Vector2(126, -34), Vector2(136, 20), Vector2(98, 56),
	Vector2(46, 50), Vector2(0, 38), Vector2(-46, 58),
	Vector2(-94, 50), Vector2(-134, 18), Vector2(-130, -36),
	Vector2(-180, -52), Vector2(-190, 16), Vector2(-168, 74),
	Vector2(-124, 100), Vector2(-70, 114), Vector2(-14, 102),
	Vector2(44, 116), Vector2(102, 104), Vector2(158, 78),
])
@export var scatter: float = 12.0
## The share of the knots that must be open for those who opened one to get the last of `coins`.
@export_range(0.0, 1.0, 0.05) var good_share: float = 0.5


## How many pulls, and so knots, `players` get.
func pulls_for(players: int) -> int:
	return pulls + pulls_a_player * (clampi(players, 1, SEATS) - 1)


func knots_for(players: int) -> int:
	return pulls_for(players) * knots_a_pull


func problems() -> PackedStringArray:
	var found: PackedStringArray = super()
	var most: int = knots_for(SEATS)
	if knots_a_pull < 1 or pulls < 1 or pulls_a_player < 0:
		found.append("%s: one knot a pull and one pull at least." % id)
	if most > MOST_KNOTS or most > path.size():
		found.append("%s: %d knots for %d players; %d at most, and a place on `path` each." % [id, most, SEATS, MOST_KNOTS])
	if pull_seconds <= 0.0 or slide_seconds <= 0.0 or slide_seconds >= pull_seconds:
		found.append("%s: a pull takes time, and longer than its cloth's slide." % id)
	if (pulls_for(SEATS) - 1) * pull_seconds + slide_seconds >= scarf_seconds:
		found.append("%s: the last pull comes after the scarf is over." % id)
	if coins.size() != 2:
		found.append("%s: coins is two rows: under good_share open, and over." % id)
	return found
