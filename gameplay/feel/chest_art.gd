extends RefCounted
## The reward chests' drawn sheet (`art/chests/chests@2x.png`, by tools/chest_art.py) and what stands
## where in it: a cell a chest's kind, its player's ramp and how far its lid is open; its tier's
## fittings and its player's pips, laid over it; its silhouette, for its outline. Which kind stands
## for which reward table is `KIND_OF` (a lodger's gift, content/lodgers, as a parcel; a table not in it as the plain wooden chest), and the
## light within it `LIGHTS`. Static only; it keeps nothing and allocates nothing as it is read.

const SHEET: Texture2D = preload("res://art/chests/chests@2x.png")
## A cell (art pixels), its size in the world, and where a chest's foot stands in it (world units).
const CELL: Vector2 = Vector2(64.0, 80.0)
const SIZE: Vector2 = Vector2(32.0, 40.0)
const FOOT: Vector2 = Vector2(16.0, 38.0)
## How wide a chest stands and how tall its box is (world units); the rest of its cell is room for its
## lid and its crest.
const BOX: Vector2 = Vector2(28.0, 12.0)

## The kinds, in the sheet's order (tools/chest_art.py, `KINDS`).
enum Kind { WOOD, CARDS, STAFF, COINS, RELIC, FIRE, MELEE, TRIGGERS, ELEMENTS, TROPHY, STONE, VOID, PARCEL }
const KINDS: int = 13
const KIND_OF: Dictionary[StringName, int] = {
	&"treasure": Kind.WOOD,
	&"chamber_cards": Kind.CARDS,
	&"chamber_staff": Kind.STAFF,
	&"boss_staffs": Kind.STAFF,
	&"chamber_coins": Kind.COINS,
	&"chamber_relic": Kind.RELIC,
	&"chamber_fire": Kind.FIRE,
	&"chamber_melee": Kind.MELEE,
	&"chamber_triggers": Kind.TRIGGERS,
	&"chamber_elements": Kind.ELEMENTS,
	&"challenge": Kind.TROPHY,
	&"boss": Kind.TROPHY,
	&"lair": Kind.TROPHY,
	&"chamber_mini_boss": Kind.TROPHY,
	&"secret": Kind.STONE,
	&"puzzle": Kind.STONE,
	&"pocket": Kind.VOID,
}
## The palette material (docs/STYLE.md) each kind's light within is of, by kind.
const LIGHTS: Array[StringName] = [&"spark", &"spark", &"bone", &"spark", &"mana", &"fire", &"bone", &"ice", &"water", &"fire", &"ice", &"void", &"spark"]

## How far back the lid is turned in each column (degrees), and how far that is in shares of open
## (`OPEN`: the column it rests open at; the last swings past it).
const ANGLES: PackedFloat32Array = [0.0, 7.0, 17.0, 33.0, 53.0, 75.0, 97.0, 108.0]
const OPEN: int = 6
const RAMPS: int = 4
const TIERS: int = 5
const SILHOUETTES_A_ROW: int = 4


static func kind_of(table: StringName) -> int:
	return Kind.PARCEL if LodgerBase.is_gift(table) else KIND_OF.get(table, Kind.WOOD)


## Whether a chest of `kind` wears its tier's fittings: a parcel is a small tin with nothing to put them on.
static func wears_fittings(kind: int) -> bool:
	return kind != Kind.PARCEL


## The column of a lid `share` open (0 shut, 1 at rest open, past 1 swung over): the nearest drawn.
static func column_of(share: float) -> int:
	var angle: float = share * ANGLES[OPEN]
	for column in ANGLES.size() - 1:
		if angle < (ANGLES[column] + ANGLES[column + 1]) * 0.5:
			return column
	return ANGLES.size() - 1


static func chest(kind: int, ramp: int, column: int) -> Rect2:
	return _cell(clampi(ramp, 0, RAMPS - 1) * ANGLES.size() + column, kind)


static func fittings(tier: int) -> Rect2:
	return _cell(clampi(tier, 0, TIERS - 1), KINDS)


static func pips(seat: int) -> Rect2:
	return _cell(TIERS + clampi(seat, 0, RAMPS - 1), KINDS)


static func silhouette(kind: int, column: int) -> Rect2:
	@warning_ignore("integer_division")
	return _cell((kind % SILHOUETTES_A_ROW) * ANGLES.size() + column, KINDS + 1 + kind / SILHOUETTES_A_ROW)


static func _cell(column: int, row: int) -> Rect2:
	return Rect2(Vector2(float(column), float(row)) * CELL, CELL)
