extends RefCounted
## Where the Equipment panel's parts go (the owner's B3, 2026-12-21: "Don't fill the whole screen for a
## single player, instead move the menu to the center of the screen for 1p. If there are multiple
## players keep it in the corners"). Pure geometry, in layout pixels: `lay_out` places the panel and
## every cell from what it holds, and `neighbour` says where the cursor goes from a cell in a
## direction. `equipment_menu.gd` draws it and moves the cursor by it; it reads no node.
##
## The panel, sized to what it holds: its title line; then along one band the four staff tiles (each
## its button, its staff and a row of sigil sockets along its top), the quick slots as a 2 x 2 block
## of cells and the relic slots in two rows of RELIC_COLUMNS (the run's, then the locked to the most);
## then the bag's grid (BAG_ROWS rows shown, BAG_ROWS_QUARTER in a quarter, as many columns as the
## band is wide); then the slim bar. One player: centred in its room. Two to four: in the room's
## corner away from the view's middle (`corner`: x 0 left / 1 right, y 0 top / 1 bottom).
##
## The cells' keys (`rects`): "hand0".."hand3", "socket<hand>_<at>", "relic<at>" (the run's slots),
## "quick0".."quick3" (0 up, 1 right, 2 down, 3 left), and the bag's shown cells "bag<row>_<column>"
## (the panel adds its scroll to find the item).

## A cell's side and the gap between two, a whole view's and a quarter's.
const CELL: float = 20.0
const CELL_QUARTER: float = 16.0
const GAP: float = 2.0
const RELIC_COLUMNS: int = 5
const BAG_ROWS: int = 3
const BAG_ROWS_QUARTER: int = 4
const HANDS: int = 4
const ARMS: int = 4
## The quick block's cells by arm (column, row): up and right on top, left and down under them.
const ARM_PLACES: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]
## The room round the panel's edge (a whole view; a quarter) and inside it.
const MARGIN: float = 10.0
const MARGIN_QUARTER: float = 2.0
const PAD: float = 6.0
const PAD_QUARTER: float = 4.0
## Space between the band's three parts.
const PART_GAP: float = 8.0


## The panel laid out in a room of `room` pixels (`compact`: a quarter's), its words' line `line` (the
## label role's at the text size now) and its slim bar's height `bar`: `sockets` the socket count by
## hand, `relics` the run's relic slots, `most_relics` the most there may be. The result:
## {"panel": Rect2, "cell": float, "rects": {key: Rect2}, "locked": Array[Rect2], "title": Vector2,
## "staffs_label": Vector2, "quick_label": Vector2, "relics_label": Vector2, "bag_label": Vector2,
## "bag_width": float, "bag_origin": Vector2, "bag_columns": int, "bag_rows": int, "bar": Vector2,
## "band_rule": Vector2, "bag_rule": Vector2, "inner_width": float}.
static func lay_out(room: Vector2, compact: bool, corner: Vector2i, line: float, bar: float, sockets: PackedInt32Array, relics: int, most_relics: int) -> Dictionary:
	var c: float = CELL_QUARTER if compact else CELL
	var pad: float = PAD_QUARTER if compact else PAD
	var margin: float = MARGIN_QUARTER if compact else MARGIN
	var tile := Vector2(c * 2.0 + 8.0, c * 1.5 + 6.0)
	var staffs_width: float = tile.x * float(HANDS) + GAP * float(HANDS - 1)
	var quick_width: float = 2.0 * (c + GAP) - GAP
	var relic_rows: int = 2
	var relics_width: float = float(RELIC_COLUMNS) * (c + GAP) - GAP
	var inner_width: float = staffs_width + PART_GAP + quick_width + PART_GAP + relics_width
	var band_height: float = maxf(tile.y, float(relic_rows) * (c + GAP) - GAP)
	var bag_rows: int = BAG_ROWS_QUARTER if compact else BAG_ROWS
	var rest: float = pad + line + 4.0 + line + 3.0 + band_height + 6.0 + line + 3.0 + 4.0 + bar + pad
	# The bag gives up rows (down to one) where the room is too short for them (a quarter at Large text).
	while bag_rows > 1 and rest + float(bag_rows) * (c + GAP) - GAP > room.y - margin * 2.0:
		bag_rows -= 1
	var bag_height: float = float(bag_rows) * (c + GAP) - GAP
	var height: float = rest + bag_height
	var size := Vector2(inner_width + pad * 2.0, height)
	var at := Vector2.ZERO
	if compact:
		at.x = margin if corner.x == 0 else room.x - margin - size.x
		at.y = margin if corner.y == 0 else room.y - margin - size.y
	else:
		at = ((room - size) * 0.5).floor()
	at = at.max(Vector2.ZERO).floor()
	var out: Dictionary = {"panel": Rect2(at, size), "cell": c, "inner_width": inner_width, "locked": [] as Array[Rect2]}
	var rects: Dictionary = {}
	var x: float = at.x + pad
	var y: float = at.y + pad
	out["title"] = Vector2(x, y)
	y += line + 4.0
	var quick_x: float = x + staffs_width + PART_GAP
	var relics_x: float = quick_x + quick_width + PART_GAP
	out["staffs_label"] = Vector2(x, y)
	out["quick_label"] = Vector2(quick_x, y)
	out["relics_label"] = Vector2(relics_x, y)
	out["band_rule"] = Vector2(x, y + line + 1.0)
	y += line + 3.0
	# The staff tiles, each its sockets along its top right.
	var side: float = floorf(c * 0.5)
	for hand in HANDS:
		var box := Rect2(x + float(hand) * (tile.x + GAP), y, tile.x, tile.y)
		rects["hand%d" % hand] = box
		var count: int = sockets[hand] if hand < sockets.size() else 0
		for socket in count:
			rects["socket%d_%d" % [hand, socket]] = Rect2(box.end.x - 3.0 - float(count - socket) * (side + 2.0) + 2.0, box.position.y + 2.0, side, side)
	for arm in ARMS:
		var place: Vector2i = ARM_PLACES[arm]
		rects["quick%d" % arm] = Rect2(quick_x + float(place.x) * (c + GAP), y + float(place.y) * (c + GAP), c, c)
	var locked: Array[Rect2] = []
	for slot in mini(maxi(most_relics, relics), RELIC_COLUMNS * relic_rows):
		var cell := Rect2(relics_x + float(slot % RELIC_COLUMNS) * (c + GAP), y + float(slot / RELIC_COLUMNS) * (c + GAP), c, c)
		if slot < relics:
			rects["relic%d" % slot] = cell
		else:
			locked.append(cell)
	out["locked"] = locked
	y += band_height + 6.0
	out["bag_label"] = Vector2(x, y)
	out["bag_rule"] = Vector2(x, y + line + 1.0)
	y += line + 3.0
	var columns: int = maxi(int(floorf((inner_width + GAP) / (c + GAP))), 1)
	out["bag_origin"] = Vector2(x, y)
	out["bag_columns"] = columns
	out["bag_rows"] = bag_rows
	out["bag_width"] = float(columns) * (c + GAP) - GAP
	for row in bag_rows:
		for column in columns:
			rects["bag%d_%d" % [row, column]] = Rect2(x + float(column) * (c + GAP), y + float(row) * (c + GAP), c, c)
	y += bag_height + 4.0
	out["bar"] = Vector2(x, y)
	out["rects"] = rects
	return out


## The bag's shown cell (`row`, `column`) as a key.
static func bag_key(row: int, column: int) -> String:
	return "bag%d_%d" % [row, column]


## A bag key's (row, column); (-1, -1) for a key that is not the bag's.
static func bag_place(key: String) -> Vector2i:
	if not key.begins_with("bag"):
		return Vector2i(-1, -1)
	var parts: PackedStringArray = key.substr(3).split("_")
	if parts.size() != 2:
		return Vector2i(-1, -1)
	return Vector2i(parts[1].to_int(), parts[0].to_int())


## Where the cursor goes from `from` (a key of `rects`) in `direction` (one of the four), among the
## keys `allowed` (empty: every key of `rects`): the nearest cell whose middle lies that way, its
## distance across the direction counting double (so a step stays in its line). `from` itself when
## none lies that way.
static func neighbour(rects: Dictionary, from: String, direction: Vector2i, allowed: Array[String] = []) -> String:
	if not rects.has(from) or direction == Vector2i.ZERO:
		return from
	var start: Vector2 = (rects[from] as Rect2).get_center()
	var way := Vector2(direction).normalized()
	var best: String = from
	var best_score: float = INF
	var keys: Array = allowed if not allowed.is_empty() else rects.keys()
	for key: Variant in keys:
		var name: String = String(key)
		if name == from or not rects.has(name):
			continue
		var offset: Vector2 = (rects[name] as Rect2).get_center() - start
		var along: float = offset.dot(way)
		if along <= 0.5:
			continue
		var across: float = absf(offset.cross(way))
		var score: float = along + across * 2.0
		if score < best_score:
			best_score = score
			best = name
	return best
