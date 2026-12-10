extends RefCounted
## The gates' need marks as the Y map draws them (open-world OW4, docs/milestones/open-world.md, "A.
## Come back with the right build: gates"): which room stands behind which gate, what passes it and
## whether it was passed (Flow's `gates_shown`, `gate_passed`), and whether any seat holds what meets
## the need (a key in its currency bag, or the element's card in its card bag or on a staff it owns: the
## seats' bags and staffs as the builder hears them, `bag_changed`, `owned_staff_changed`,
## `inventory_announced`). The party's map is one for everyone, so a mark is lit while any seat holds
## the answer and dimmed while none does; it goes once its gate is passed (`party_map_view.gd` steps
## it). Plain data the view reads; nothing in the game reads it.
##
## **A mark** (MARK_SIDE × MARK_SIDE pixels, as a kind's symbol is drawn: `KindSymbol`): a key door's a
## small key in brass (the spark's shades, as the padlock's), a rock's a gem in its element's tint (the
## palette material nearest the card's tint, as the rock's cracks: `LockLooks.nearest_material`), a
## water gate's waves in the ice's shades (OW5); OW5b's band gates: the vines' thorns in fire's shades
## (fire burns them), the block's square and the push under it in stone's, the dark way's lamp in the
## spark's (a light lights it) and the hole's pit with a leap over it in mana's; OW6's puzzle gates:
## the runes' row under their clue in mana's, a brazier's flame in fire's, a plate with a stone over it
## in stone's. A puzzle needs nothing (any build solves it), so its mark is always lit.
##
## **Holding the answer:** an element's need is met by its own card; the dark's light, the block's push
## and the hole's crossing by any card `GateRule.card_meets` says meets it (read from the registry
## once a card, `_meets`).

const LockLooksScript := preload("res://gameplay/feel/lock_looks.gd")

## A mark's light stages: 0 dimmed (no seat holds the answer: drawn all in its shadow), 1 half (its
## light in its base), LIT its own shades.
const LIT: int = 2
## The most seats.
const SEATS: int = 4
## A mark's side, in map pixels.
const MARK_SIDE: int = 5
## Where the elements are (their tints), and the bags read.
const SPELLS_FOLDER: StringName = &"spells"
const CARD_BAG: StringName = &"cards"
const KEY_BAG: StringName = &"currency"
## The marks' pictures, rows of MARK_SIDE (`#` the lit shade, `+` the base, `.` none).
const KEY_MARK: String = ".###.\n.+.+.\n.+++.\n..+..\n..##."
const ROCK_MARK: String = "..#..\n.#++.\n#+++#\n.+++.\n..+.."
## A water gate's (open-world OW5): waves in the ice's shades (frost passes it).
const WATER_MARK: String = ".#...\n#+#.#\n...#.\n.#...\n#+#.#"
## OW5b's: thorn vines, a heavy block pushed, a lamp, a pit leapt over.
const VINES_MARK: String = "#.+.#\n.#+#.\n..+..\n.#+#.\n#.+.#"
const BLOCK_MARK: String = ".+++.\n.+#+.\n.+++.\n.....\n#####"
const DARK_MARK: String = "..#..\n.###.\n.+#+.\n..+..\n.+++."
const HOLE_MARK: String = ".###.\n#...#\n.....\n+++++\n.+++."
## OW6's puzzles: runes under a clue, a brazier's flame, a stone over a plate.
const RUNES_MARK: String = "#####\n.....\n#.+.#\n.....\n+#+#+"
const BRAZIERS_MARK: String = "..#..\n.#+#.\n.+++.\n#####\n.+++."
const PLATES_MARK: String = ".###.\n.#+#.\n.###.\n.....\n+++++"
## Each gate's mark's picture and its palette material (a rock's is its element's tint).
const MARKS: Dictionary[StringName, String] = {
	GateRule.GATE_KEY: KEY_MARK, GateRule.GATE_ROCK: ROCK_MARK, GateRule.GATE_WATER: WATER_MARK,
	GateRule.GATE_VINES: VINES_MARK, GateRule.GATE_BLOCK: BLOCK_MARK, GateRule.GATE_DARK: DARK_MARK, GateRule.GATE_HOLE: HOLE_MARK,
	GateRule.GATE_RUNES: RUNES_MARK, GateRule.GATE_BRAZIERS: BRAZIERS_MARK, GateRule.GATE_PLATES: PLATES_MARK,
}
const MATERIALS: Dictionary[StringName, StringName] = {
	GateRule.GATE_KEY: &"spark", GateRule.GATE_WATER: &"ice", GateRule.GATE_VINES: &"fire",
	GateRule.GATE_BLOCK: &"stone", GateRule.GATE_DARK: &"spark", GateRule.GATE_HOLE: &"mana",
	GateRule.GATE_RUNES: &"mana", GateRule.GATE_BRAZIERS: &"fire", GateRule.GATE_PLATES: &"stone",
}

## The registry the elements are read from (Feel's; null in a test: the spark's tint).
var registry: Node = null
## By room: its gate (empty: none), its need, passed (1), the mark's pixels and shades.
var gates: Array[StringName] = []
var needs: Array[StringName] = []
var passed: PackedByteArray = PackedByteArray()
var _pixels: Array[PackedByteArray] = []
## By room, its shades at each light stage (0 ... LIT), made as the gates are told.
var _shades: Array = []
## How many times the gates were told anew after a restore (`again`): the view draws them as they stand.
var told_again: int = 0
## By seat: the cards in its card bag, the cards on each staff it owns (staff number to its cards) and
## its keys.
var _bag_cards: Array = [[], [], [], []]
var _staff_cards: Array = [{}, {}, {}, {}]
var _keys: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
## By room: some seat holds what passes its gate (1), worked out as the gates or a seat's holdings are
## told, never while drawn.
var _held: PackedByteArray = PackedByteArray()
## Each gate's mark's pixels (made once).
var _gate_pixels: Dictionary[StringName, PackedByteArray] = {}
## Whether a card meets a need that is no card of its own (the light, the push, the holes), by need
## then card id: read from the registry once (`_meets`).
var _met: Dictionary = {}


func _init() -> void:
	for gate: StringName in MARKS:
		_gate_pixels[gate] = _pixels_of(MARKS[gate])


func bind(events: EventBus) -> void:
	if events == null:
		return
	ViewLater.hear(events.gates_shown, _on_gates_shown)
	ViewLater.hear(events.gate_passed, _on_gate_passed)
	ViewLater.hear(events.bag_changed, _on_bag_changed)
	ViewLater.hear(events.owned_staff_changed, _on_owned_staff_changed)
	ViewLater.hear(events.inventory_announced, _on_inventory_announced)


## True when room `room` shows a need mark: it stands behind a gate not passed yet.
func shows(room: int) -> bool:
	return room >= 0 and room < gates.size() and gates[room] != &"" and passed[room] == 0


## True when some seat holds what passes room `room`'s gate (a key; the element's card).
func held(room: int) -> bool:
	return room >= 0 and room < _held.size() and _held[room] != 0


## Each room's `_held` worked out again from the seats' holdings.
func _work_out_held() -> void:
	_held.resize(gates.size())
	for room in gates.size():
		_held[room] = 1 if _held_now(room) else 0


func _held_now(room: int) -> bool:
	if gates[room] == &"":
		return false
	if GateRule.is_puzzle(gates[room]):
		# Any build solves a puzzle (OW6): its answer is always held.
		return true
	for seat in SEATS:
		if gates[room] == GateRule.GATE_KEY:
			if _keys[seat] > 0:
				return true
		elif _holds_card(seat, needs[room]):
			return true
	return false


## Room `room`'s mark's pixels (MARK_SIDE squared of `RoomKind.SYMBOL_*`; empty: no gate).
func pixels_of(room: int) -> PackedByteArray:
	return _pixels[room] if room >= 0 and room < _pixels.size() else PackedByteArray()


## Room `room`'s mark's shades (shadow, base, light) at light stage `lit` (0 dimmed ... LIT).
func shades_of(room: int, lit: int = LIT) -> PackedColorArray:
	if room < 0 or room >= _shades.size():
		return Palette.shades_of(&"spark")
	return (_shades[room] as Array)[clampi(lit, 0, LIT)]


func _holds_card(seat: int, need: StringName) -> bool:
	if need == &"":
		return false
	for card: StringName in _bag_cards[seat]:
		if _meets(need, card):
			return true
	for cards: Array in (_staff_cards[seat] as Dictionary).values():
		for card: StringName in cards:
			if _meets(need, card):
				return true
	return false


## True when card `card` meets need `need`: its own id, else what `GateRule.card_meets` says of the
## registry's card (kept once read; no registry: only its own id).
func _meets(need: StringName, card: StringName) -> bool:
	if card == need:
		return true
	if registry == null or card == &"" or not [GateRule.NEED_LIGHT, GateRule.NEED_PUSH, GateRule.NEED_HOLES].has(need):
		return false
	var of_need: Dictionary = _met.get(need, {})
	if not of_need.has(card):
		of_need[card] = GateRule.card_meets(need, registry.call(&"get_resource", SPELLS_FOLDER, card) as SpellComponent)
		_met[need] = of_need
	return bool(of_need[card])


func _on_gates_shown(of_gates: Array[StringName], of_needs: Array[StringName], of_passed: PackedByteArray, again: bool) -> void:
	gates = of_gates.duplicate()
	needs = of_needs.duplicate()
	needs.resize(gates.size())
	passed = of_passed.duplicate()
	passed.resize(gates.size())
	_pixels.clear()
	_shades.clear()
	for room in gates.size():
		var gate: StringName = gates[room]
		_pixels.append(_gate_pixels.get(gate, PackedByteArray()))
		var own: PackedColorArray = _tint_of(needs[room]) if gate == GateRule.GATE_ROCK else Palette.shades_of(MATERIALS.get(gate, &"spark"))
		_shades.append([PackedColorArray([own[0], own[0], own[0]]), PackedColorArray([own[0], own[0], own[1]]), own])
	_work_out_held()
	if again:
		told_again += 1


func _on_gate_passed(room: int, _gate: StringName) -> void:
	if room >= 0 and room < passed.size():
		passed[room] = 1


func _on_bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, _capacity: int, _levels: PackedInt32Array) -> void:
	if player < 0 or player >= SEATS:
		return
	if bag == CARD_BAG:
		_bag_cards[player] = ids.duplicate()
	elif bag == KEY_BAG:
		var at: int = ids.find(KeyBase.ID)
		_keys[player] = counts[at] if at >= 0 and at < counts.size() else 0
	_work_out_held()


func _on_owned_staff_changed(player: int, staff: int, plan: Dictionary) -> void:
	if player < 0 or player >= SEATS:
		return
	var owned: Dictionary = _staff_cards[player]
	if plan.is_empty():
		owned.erase(staff)
	else:
		owned[staff] = (plan.get("cards", []) as Array).duplicate()
	_work_out_held()


## Everything seat `player`'s body holds is said anew right after: what was said before is gone.
func _on_inventory_announced(player: int, _body: int) -> void:
	if player < 0 or player >= SEATS:
		return
	_bag_cards[player] = []
	_staff_cards[player] = {}
	_keys[player] = 0
	_work_out_held()


## The shades of the palette material nearest the element `element`'s tint (the spark's for none).
func _tint_of(element: StringName) -> PackedColorArray:
	var card := registry.call(&"get_resource", SPELLS_FOLDER, element) as ElementBase if registry != null and element != &"" else null
	if card == null:
		return Palette.shades_of(&"spark")
	return Palette.shades_of(LockLooksScript.nearest_material(card.tint))


static func _pixels_of(picture: String) -> PackedByteArray:
	var out := PackedByteArray()
	for line in picture.split("\n"):
		for at in MARK_SIDE:
			var pixel: String = line[at] if at < line.length() else "."
			out.append(RoomKind.SYMBOL_LIT if pixel == "#" else (RoomKind.SYMBOL_BASE if pixel == "+" else RoomKind.SYMBOL_NONE))
	return out
