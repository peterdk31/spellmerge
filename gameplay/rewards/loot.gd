class_name Loot
extends RefCounted
## The fights' drops (docs/milestones/run-loop.md, RL3a, "Drops: coins and a card for each player"; the
## owner, 2026-12-02: coins the main reward, and a little loot in the world, "little but good", about
## one card a player a fight, leaning toward the party's builds). A part of the Rewards area
## (gameplay/rewards/rewards.gd), which calls it from its handlers; state like the area's, walked and
## snapshotted member by member (core/sim/README.md); `new()` with no arguments makes a blank one.
##
## - **A room's card budget:** a fight room's foes that drop (`filled`: its enemies as the run filled
##   it, `run_room_filled`, bosses left out, a refill counted from the start) and, as its fight
##   begins (`begin`, from Flow's `room_fight_begun`), the cards it gives (`cards_due`: the present
##   players' `loot_cards` times the room's loot scale, rounded), frozen then: a seat that joins or
##   leaves later changes nothing. A fight off the way to the boss is richer (open-world OW2,
##   decision 10): its loot scale (`run_room_filled`, `MapRules.off_way_loot`, 1.5 in the crypt) times
##   its budget, and its cards' tiers a step richer (`LootRules.richer_of`).
## - **A foe's death draws on its home room's budget** (`draw`): one roll (DROP_PURPOSE, keyed by the
##   room, counted by `_drop_rolls`), `floor(due / left)` cards and one more with chance
##   `frac(due / left)`; then `left` falls by one and `due` by what it gave. Drawing without
##   replacement, so a fight gives exactly its budget whatever its size or the order of its deaths,
##   and the last foe gives what is left. A foe that never dies takes its share with it.
## - **Which card** (`card`): its tier first (TIER_PURPOSE, `LootRules` at the room's depth, `loot_luck`), a tier with no
##   card falling to the next lower; then its card among that tier's by the build lean (CARD_PURPOSE,
##   `LootLean`, `loot_lean`), the floor on complexity rising with the fights begun before the room's.
##
## - **A foe's coins and healing drop, by the run stats** (meta progression MP6, the Runekeeper's boons):
##   the coins it drops times `coin_drop_scale` (`coins`: the whole part, and one more by the
##   fraction's chance, COIN_MORE_PURPOSE; a scale of 1 rolls nothing), and a healing drop by the
##   `heal_drop` chance (`heals`, HEAL_PURPOSE; a chance of 0 rolls nothing), each keyed by the foe and
##   counted on its own, so the game as it was before a boon rolls exactly as before.
##
## - **A foe's blueprints** (meta progression MP9, "Blueprints"): whether its drops' blueprints come
##   (`blueprints_come`: by their chance, BLUEPRINT_PURPOSE, keyed by the foe; a chance of 1 rolls
##   nothing) and which (`blueprints`: each a different id of those open, BLUEPRINT_PICK_PURPOSE,
##   keyed by the foe or its lair's room), each counted on its own.
##
## It reads no node: the run's chance, the cards, their tiers and what the party holds are handed in.

## The run's chance's purposes: whether a death drops one more card, a card's tier, which card. Each
## keyed by the home room and counted on its own, so one never shifts another.
const DROP_PURPOSE: StringName = &"loot_drop"
const TIER_PURPOSE: StringName = &"loot_tier"
const CARD_PURPOSE: StringName = &"loot_card"
## The run's chance's purposes of the boons (MP6): one more coin of a scaled drop's fraction, and
## whether a foe drops a healing drop.
const COIN_MORE_PURPOSE: StringName = &"coin_drop_more"
const HEAL_PURPOSE: StringName = &"heal_drop"
## The run's chance's purposes of the blueprints (MP9): whether a foe's come, and which each is.
const BLUEPRINT_PURPOSE: StringName = &"blueprint_drop"
const BLUEPRINT_PICK_PURPOSE: StringName = &"blueprint_pick"
## No fight begun in a room (`_due`).
const NOT_BEGUN: int = -1

## A saved run keeps (`RunKeep`): all of it, so what drops next is what would have.
const MOVES: Array[StringName] = [&"_fights", &"_drop_rolls", &"_tier_rolls", &"_card_rolls", &"_coin_more_rolls", &"_heal_rolls", &"_blueprint_rolls", &"_blueprint_picks"]
const SAVED: Array[StringName] = [&"_filled", &"_scale", &"_due", &"_left", &"_depth", &"_paid", &"_places", &"_bosses", &"_fights", &"_drop_rolls", &"_tier_rolls", &"_card_rolls", &"_coin_more_rolls", &"_heal_rolls", &"_blueprint_rolls", &"_blueprint_picks"]

## By room: the foes that drop as the run filled it (`filled`), and its loot scale (1: as any room).
var _filled: PackedInt32Array = PackedInt32Array()
var _scale: PackedFloat32Array = PackedFloat32Array()
## By room: the cards still to drop (NOT_BEGUN before its fight), the foes still to die and the fights
## begun before its own (the lean's depth).
var _due: PackedInt32Array = PackedInt32Array()
var _left: PackedInt32Array = PackedInt32Array()
var _depth: PackedInt32Array = PackedInt32Array()
## By room: how many of its elites gave their spoils (`elite_pays`), and the place of the run it is of
## (`set_place`; `StaffGrowth.FIRST` until told).
var _paid: PackedInt32Array = PackedInt32Array()
var _places: PackedInt32Array = PackedInt32Array()
## By room: the id of the boss that fell in it last (`set_boss`; empty: none).
var _bosses: Array[StringName] = []
## The fights begun this run.
var _fights: int = 0
## The rolls made under each purpose this run (its counter).
var _drop_rolls: int = 0
var _tier_rolls: int = 0
var _card_rolls: int = 0
var _coin_more_rolls: int = 0
var _heal_rolls: int = 0
var _blueprint_rolls: int = 0
var _blueprint_picks: int = 0


## What is wrong with the drops a saved run gave (`RunKeep`): a row for each room in every list. (A list
## added later is filled here to `_filled`'s length first, or every older save is refused.)
func saved_problem() -> String:
	while _bosses.size() < _filled.size():
		_bosses.append(&"")
	for rows: int in [_bosses.size(), _scale.size(), _due.size(), _left.size(), _depth.size(), _paid.size(), _places.size()]:
		if rows != _filled.size():
			return "rooms whose drops do not match"
	return ""


## How many coins a foe keyed `key` drops of the `count` it carried, times `scale`
## (`coin_drop_scale`): the whole part, and one more by the fraction's chance (one roll of `sim`, only
## when there is a fraction). Never below 0.
func coins(count: int, scale: float, key: int, sim: Sim) -> int:
	if count <= 0 or scale == 1.0:
		return maxi(count, 0)
	# Held to a millionth, so a scale summed from tenths (1.1 + 0.1 ...) never misses a whole number by
	# a float's crumb.
	var exact: float = roundf(float(count) * maxf(scale, 0.0) * 1000000.0) / 1000000.0
	var whole: int = floori(exact)
	var part: float = exact - float(whole)
	if part > 0.0:
		var roll: float = sim.chance(COIN_MORE_PURPOSE, key, _coin_more_rolls)
		_coin_more_rolls += 1
		if roll < part:
			whole += 1
	return whole


## Whether a foe keyed `key` drops a healing drop, by `chance` (`heal_drop`): one roll of `sim`, none
## for a chance of 0.
func heals(chance: float, key: int, sim: Sim) -> bool:
	if chance <= 0.0:
		return false
	var roll: float = sim.chance(HEAL_PURPOSE, key, _heal_rolls)
	_heal_rolls += 1
	return roll < chance


## Room `room` was filled with `foes` foes that drop (bosses and adds left out), its drops `scale`
## times richer (`run_room_filled`'s loot scale; 0: they drop no cards, a chamber run's; between 0 and
## 1 counts as 1). A room filled again (for another number of players) gives by its new foes, but no card
## twice: a fight begun before, and begun anew in a run gone on, still owes what it owed.
func filled(room: int, foes: int, scale: float = 1.0) -> void:
	if room < 0:
		return
	_grow(room)
	_filled[room] = maxi(foes, 0)
	_scale[room] = maxf(scale, 1.0) if scale > 0.0 else 0.0


## Whether an elite of home room `room`, dying now, gives its spoils (`EliteSpoils`): the first `most` of a room do.
## One of no room always does.
func elite_pays(room: int, most: int) -> bool:
	if room < 0:
		return true
	_grow(room)
	if _paid[room] >= most:
		return false
	_paid[room] += 1
	return true


## Room `room` is of the run's `place`th place (`run_place_told`, Flow's).
func set_place(room: int, place: int) -> void:
	if room >= 0:
		_grow(room)
		_places[room] = place


## The place of the run room `room` is of, which the staffs found in it grow with (`StaffGrowth`); the first for no room.
func place_of(room: int) -> int:
	return _places[room] if room >= 0 and room < _places.size() else StaffGrowth.FIRST


## The boss `boss` (its id) fell in room `room`.
func set_boss(room: int, boss: StringName) -> void:
	if room >= 0:
		_grow(room)
		_bosses[room] = boss


## The boss that fell in room `room`, for the staffs it leaves (`BossStaffs`); empty for none.
func boss_of(room: int) -> StringName:
	return _bosses[room] if room >= 0 and room < _bosses.size() else &""


## Room `room` has `foes` foes that drop, not what it was filled with (`room_foes_changed`), before its fight begins.
func recount(room: int, foes: int) -> void:
	if room >= 0 and room < _filled.size() and _due[room] == NOT_BEGUN:
		_filled[room] = maxi(foes, 0)


## Room `room`'s fight began, giving `cards_due` cards over its foes: its budget, frozen now. Once a
## room; a room never filled has no foes to give them.
func begin(room: int, cards_due: int) -> void:
	if room < 0:
		return
	_grow(room)
	if _due[room] != NOT_BEGUN:
		return
	_due[room] = maxi(cards_due, 0)
	_left[room] = _filled[room]
	_depth[room] = _fights
	_fights += 1


## A foe of home room `room` died: how many cards it drops (0 for a room with no fight begun, or no
## foe left to count), drawn from the room's budget with one roll of `sim`.
func draw(room: int, sim: Sim) -> int:
	if room < 0 or room >= _due.size() or _due[room] == NOT_BEGUN or _left[room] <= 0:
		return 0
	var left: int = _left[room]
	var due: int = _due[room]
	@warning_ignore("integer_division")
	var cards: int = due / left
	var roll: float = sim.chance(DROP_PURPOSE, room, _drop_rolls)
	_drop_rolls += 1
	if roll * float(left) < float(due % left):
		cards += 1
	_left[room] = left - 1
	_due[room] = due - cards
	return cards


## The card a drop of home room `room` is (empty for none): its tier rolled by the weights at the
## room's depth (`depth_of`) with `luck` (RL3b: deeper rooms shift a few points up), then
## one of that tier's (`tiers`: each card of `cards`' tier, by its index; a tier with none falls to the
## next lower, and with none below either to the next higher) by `weights` (`LootLean.weigh` for the
## party and `depth_of(room)`, worked out once a death).
func card(room: int, sim: Sim, cards: RewardCards, tiers: PackedInt32Array, weights: PackedFloat64Array, luck: float) -> StringName:
	if cards == null or cards.size() == 0 or tiers.size() != cards.size() or weights.size() != cards.size():
		return &""
	var tier: int = LootRules.tier_of(LootRules.tier_weights(luck, depth_of(room), LootRules.richer_of(scale_of(room))), sim.chance(TIER_PURPOSE, room, _tier_rolls))
	_tier_rolls += 1
	var among := of_tier(tiers, tier)
	var picked: int = LootLean.pick(weights, among, sim.chance(CARD_PURPOSE, room, _card_rolls))
	_card_rolls += 1
	return cards.ids[picked] if picked >= 0 else &""


## Room `room`'s loot scale (`filled`; 1 for a room never filled).
func scale_of(room: int) -> float:
	return _scale[room] if room >= 0 and room < _scale.size() else 1.0


## The fights begun before room `room`'s (the lean's and the tiers' depth; 0 for a room with none begun).
func depth_of(room: int) -> int:
	return _depth[room] if room >= 0 and room < _depth.size() else 0


## The fights begun this run (a chest's depth: what it rolls its cards' tiers at, RL3b).
func fights() -> int:
	return _fights


## The cards of `tiers` (their indices) of tier `tier`; with none, of the first lower tier that has
## any, and with none below either, of the first higher one. `among`, when given: only those indices.
static func of_tier(tiers: PackedInt32Array, tier: int, among: PackedInt32Array = PackedInt32Array()) -> PackedInt32Array:
	var found := _of_tier(tiers, tier, -1, among)
	return found if not found.is_empty() else _of_tier(tiers, tier + 1, 1, among)


## The cards of `tiers` (their indices; only those of `among` when it holds any) of the first tier
## from `tier` on, stepping `way` (-1 down, 1 up), that has any; none past the tiers.
static func _of_tier(tiers: PackedInt32Array, tier: int, way: int, among: PackedInt32Array) -> PackedInt32Array:
	var found := PackedInt32Array()
	while tier >= LootTier.COMMON and tier <= LootTier.FABLED:
		if among.is_empty():
			for at in tiers.size():
				if tiers[at] == tier:
					found.append(at)
		else:
			for at: int in among:
				if tiers[at] == tier:
					found.append(at)
		if not found.is_empty():
			break
		tier += way
	return found


## Room `room`'s cards still to drop (NOT_BEGUN before its fight).
func due_of(room: int) -> int:
	return _due[room] if room >= 0 and room < _due.size() else NOT_BEGUN


## Room `room`'s foes still to die and draw on its budget.
func left_of(room: int) -> int:
	return _left[room] if room >= 0 and room < _left.size() else 0


func _grow(room: int) -> void:
	while _filled.size() <= room:
		_filled.append(0)
		_scale.append(1.0)
		_due.append(NOT_BEGUN)
		_left.append(0)
		_depth.append(0)
		_paid.append(0)
		_places.append(StaffGrowth.FIRST)
		_bosses.append(&"")


## Whether a foe's blueprints come, at `chance` (1: always, no roll), keyed by `key` (MP9).
func blueprints_come(chance: float, key: int, sim: Sim) -> bool:
	if chance >= 1.0:
		return true
	if chance <= 0.0 or sim == null:
		return false
	var roll: float = sim.chance(BLUEPRINT_PURPOSE, key, _blueprint_rolls)
	_blueprint_rolls += 1
	return roll < chance


## `count` different ids of `open` (the blueprints that may drop, in id order), each picked evenly
## from those left, keyed by `key` (MP9); fewer when fewer are open, none with none.
func blueprints(open: Array[StringName], count: int, key: int, sim: Sim) -> Array[StringName]:
	var picked: Array[StringName] = []
	if sim == null or count <= 0 or open.is_empty():
		return picked
	var left: Array[StringName] = open.duplicate()
	while picked.size() < count and not left.is_empty():
		var at: int = sim.chance_int(BLUEPRINT_PICK_PURPOSE, key, _blueprint_picks, left.size())
		_blueprint_picks += 1
		picked.append(left[at])
		left.remove_at(at)
	return picked
