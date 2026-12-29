extends "res://tests/support/suite.gd"
## The rewards behind a chamber run's doors (docs/milestones/chamber-runs.md, CH2): each `chamber_*` kind
## is a fight with a chest of its own for every player, a themed chest gives only cards of its theme and
## three different ones, a chest that promises a thing always has it, a save that cannot fill a chest gets
## no such door.
const Fixture := preload("res://tests/gameplay/player/wizard_fixture.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")

const SEATS: int = 4
const CLEARS: int = 25
## What a themed chest's every choice is: a kind of card, or a theme.
const CARD_KIND_OF: Dictionary[StringName, StringName] = {&"chamber_triggers": &"trigger", &"chamber_elements": &"element"}
const THEME_OF: Dictionary[StringName, StringName] = {&"chamber_fire": &"fire", &"chamber_melee": &"melee"}
## What a chest's first choice always is, by item kind.
const OPENS_WITH: Dictionary[StringName, StringName] = {&"chamber_staff": ItemKinds.STAFF, &"chamber_coins": ItemKinds.COIN, &"chamber_relic": ItemKinds.RELIC}
const MINI_BOSS: StringName = &"chamber_mini_boss"
## The kinds of its own a chamber run's door may lead to, which a world run has too.
const OWN_ROOMS: Array[StringName] = [&"shop", &"spellmerger", &"rest", &"challenge", &"rune_hollow", &"boss"]
## How many of a symbol's 49 pixels two rooms' of a world run must differ in at least.
const SYMBOLS_APART: int = 10

var _world: Fixture
var _rewards: RewardsScript


func before_each() -> void:
	_world = Fixture.new(root)
	for seat in SEATS:
		_world.wizard(seat, Vector2(40.0 * seat, 0.0))


func after_each() -> void:
	if is_instance_valid(_rewards):
		_rewards.free()
	_world.free_all()


## Each player's choices from CLEARS rooms' clears rolled from `table` by a party of four, in one run:
## one entry a chest.
func _chests(table: StringName) -> Array[Array]:
	_rewards = RewardsScript.new()
	_rewards.events = _world.bus
	_rewards.actors = _world.table
	_rewards.projectiles = _world.projectiles
	_rewards.spells = _world.spells
	_rewards.registry = _world.registry
	_rewards.sim = Sim.seeded(7)
	root.add_child(_rewards)
	for room in CLEARS:
		_world.bus.room_rewards_due.emit(room + 1, table, PackedVector2Array())
	_rewards.step(Fixture.STEP)
	var out: Array[Array] = []
	for seat in SEATS:
		var waiting: Array[Dictionary] = _rewards.waiting_of(seat)
		check_equal(waiting.size(), CLEARS, "%s: a chest a clear for seat %d" % [table, seat])
		for offer: Dictionary in waiting:
			out.append(offer["choices"])
	_rewards.free()
	return out


func _chamber_kinds() -> Array[RoomKind]:
	var found: Array[RoomKind] = []
	for kind: RoomKind in _world.registry.get_all(&"room_kinds"):
		if String(kind.id).begins_with("chamber_"):
			found.append(kind)
	return found


func _table(id: StringName) -> RewardTable:
	return _world.registry.get_resource(RewardsScript.TABLES, id) as RewardTable


func test_every_chamber_kind_is_a_fight_with_a_chest() -> void:
	for kind: RoomKind in _chamber_kinds():
		check(kind.problems().is_empty(), "%s: %s" % [kind.id, kind.problems()])
		check_equal(kind.hosted_as, &"lair" if kind.id == MINI_BOSS else &"fight", "%s stands in the fight's templates, the mini boss in the lair's" % kind.id)
		check_equal(kind.fill, RoomKind.FILL_MINI_BOSS if kind.id == MINI_BOSS else RoomKind.FILL_ENEMIES, "%s is a fight" % kind.id)
		check(_table(kind.rewards) != null, "%s's table %s is there" % [kind.id, kind.rewards])


## Better than a fight's chest and less than what a boss leaves: every choice a relic or a staff, no staff as
## common as a staff fight's least and no fabled one. A boss's lie beside its chest
## (`BossStaffs`; the owner, 2026-12-29), so the chest itself holds none.
func test_the_mini_boss_chest_stands_between_a_fights_and_a_boss_s() -> void:
	var tiers := {}
	for table: StringName in [&"chamber_staff", MINI_BOSS, &"boss"]:
		tiers[table] = [] as Array[StringName]
		for entry: RewardEntry in _table(table).entries:
			if entry.kind == ItemKinds.STAFF:
				tiers[table].append(entry.id)
			if table == MINI_BOSS:
				check(entry.kind == ItemKinds.STAFF or entry.kind == ItemKinds.RELIC, "a %s line is a relic or a staff" % entry.kind)
	check(tiers[&"chamber_staff"].has(&"uncommon") and not tiers[MINI_BOSS].has(&"uncommon"), "no uncommon staff, as a staff fight has")
	check(tiers[&"boss"].is_empty(), "no staff in the boss's chest")
	check(not tiers[MINI_BOSS].has(&"fabled"), "no fabled one in a mini boss's")


func test_every_player_gets_three_different_choices_from_every_kind() -> void:
	for kind: RoomKind in _chamber_kinds():
		var alike := PackedStringArray()
		for choices: Array in _chests(kind.rewards):
			var things: Dictionary[String, bool] = {}
			for choice: Dictionary in choices:
				things[str(choice)] = true
			if things.size() != 3:
				alike.append(str(choices))
		check(alike.is_empty(), "%s: three different choices each: %s" % [kind.id, alike])


func test_a_themed_chest_gives_only_its_theme() -> void:
	for table: StringName in CARD_KIND_OF.keys() + THEME_OF.keys():
		var strays := PackedStringArray()
		for choices: Array in _chests(table):
			var ids: Dictionary[StringName, bool] = {}
			for choice: Dictionary in choices:
				var id := StringName(choice["id"])
				var card := _world.registry.get_resource(&"spells", id) as SpellComponent
				var fits: bool = card != null and (card.kind() == CARD_KIND_OF[table] if CARD_KIND_OF.has(table) else card.themes.has(THEME_OF[table]))
				if not fits or ids.has(id):
					strays.append(String(id))
				ids[id] = true
		check(strays.is_empty(), "%s gave cards of another theme, or one twice: %s" % [table, strays])


## A chest's any-card line never gives a common card while a richer one is allowed (`ChestOdds`); a
## theme's does, or half the triggers would never be found behind the door that promises them.
func test_a_themed_chest_gives_its_common_cards_too() -> void:
	var seen: Dictionary[StringName, bool] = {}
	for choices: Array in _chests(&"chamber_triggers"):
		for choice: Dictionary in choices:
			seen[StringName(choice["id"])] = true
	check(seen.has(&"on_hit") and seen.has(&"on_kill"), "the common triggers are found: %s" % [seen.keys()])


func test_a_chest_always_has_what_its_door_promises() -> void:
	for table: StringName in OPENS_WITH:
		check(_chests(table).all(func(choices: Array) -> bool: return choices[0]["kind"] == OPENS_WITH[table]), "%s opens with a %s" % [table, OPENS_WITH[table]])
	check(_chests(&"chamber_fire").all(func(choices: Array) -> bool: return choices[0]["id"] == &"fire"), "a Fire chest opens with Fire")


## A theme is worth a door only with more cards than one party is offered at once.
func test_every_theme_is_deep_enough() -> void:
	var cards: RewardCards = ContentPool.whole(_world.registry).cards()
	for table: StringName in CARD_KIND_OF.keys() + THEME_OF.keys():
		check(_table(table).different_offers(cards) >= ChamberRules.LEAST_OFFERS * 2, "%s: %d cards" % [table, _table(table).different_offers(cards)])


func test_a_theme_on_a_card_is_one_a_table_gives() -> void:
	var given: Array[StringName] = []
	for table: RewardTable in _world.registry.get_all(RewardsScript.TABLES):
		for entry: RewardEntry in table.entries:
			if entry.theme != &"":
				given.append(entry.theme)
	for card: Resource in _world.registry.get_all(&"spells"):
		if card is SpellComponent:
			for theme: StringName in (card as SpellComponent).themes:
				check(given.has(theme), "%s's theme '%s' is a table's" % [card.get(&"id"), theme])


func test_a_run_has_no_door_its_save_cannot_fill() -> void:
	var content: RunContent = _world.registry.run_content()
	var fresh: ContentPool = ContentPool.of(_world.registry, RunMeta.new())
	var played: Array[StringName] = _kinds_for(content, fresh)
	check(not played.has(&"chamber_triggers"), "a fresh save, with no trigger, has no trigger door: %s" % [played])
	for kind: StringName in [&"chamber_staff", &"chamber_coins", &"chamber_relic", &"shop", &"boss"]:
		check(played.has(kind), "a fresh save still has %s: %s" % [kind, played])
	for id: StringName in played:
		var table: RewardTable = content.reward_table(content.kind(id).rewards)
		if table != null:
			check(fresh.table(table).different_offers(fresh.cards()) >= ChamberRules.LEAST_OFFERS, "%s can fill its chest" % id)
	check(_kinds_for(content, ContentPool.whole(_world.registry)).has(&"chamber_triggers"), "a whole save has it")


## The kinds left of a made level that names every chamber kind, played with `pool`.
func _kinds_for(content: RunContent, pool: ContentPool) -> Array[StringName]:
	var level := ChamberRules.new()
	level.rules = MapRules.new()
	for kind: RoomKind in _chamber_kinds():
		level.rules.kinds.append(KindRule.make(kind.id, 1, -2))
	level.rules.kinds.append(KindRule.make(&"shop", 1, -2))
	level.rules.kinds.append(KindRule.make(&"boss", -1, -1))
	var run := RunDefinition.new()
	run.chambers = [level] as Array[ChamberRules]
	var named: int = level.rules.kinds.size()
	var out: Array[StringName] = []
	for line: KindRule in run.for_pool(content, pool).chambers[0].rules.kinds:
		out.append(line.kind)
	check_equal(level.rules.kinds.size(), named, "the definition itself is not changed")
	return out


## The symbols a world run's bridges and map show (a chamber run's doors show icons: test_kind_icons.gd).
func test_the_world_runs_symbols_read_apart() -> void:
	var doors: Array[RoomKind] = []
	for id: StringName in OWN_ROOMS:
		doors.append(_world.registry.get_resource(&"room_kinds", id) as RoomKind)
	for at in doors.size():
		var mine: PackedByteArray = doors[at].symbol_pixels()
		check_equal(mine.size(), RoomKind.SYMBOL_SIDE * RoomKind.SYMBOL_SIDE, "%s has a symbol" % doors[at].id)
		for other in at:
			var theirs: PackedByteArray = doors[other].symbol_pixels()
			var apart: int = 0
			for pixel in mine.size():
				apart += 1 if (mine[pixel] == RoomKind.SYMBOL_NONE) != (theirs[pixel] == RoomKind.SYMBOL_NONE) else 0
			check(apart >= SYMBOLS_APART, "%s and %s differ in %d pixels" % [doors[at].id, doors[other].id, apart])


## The chambers run as its save fills it: every map made, its breathers where their rows put them, a
## fresh save's doors a choice too.
func test_the_chambers_run_is_made_for_any_save() -> void:
	var definition := _world.registry.get_resource(&"runs", &"chambers") as RunDefinition
	var shapes: Dictionary = _world.registry.run_shapes(definition)
	for pool: ContentPool in [ContentPool.of(_world.registry, RunMeta.new()), ContentPool.whole(_world.registry)]:
		var content: RunContent = _world.registry.run_content()
		content.cards = pool.cards()
		var played: RunDefinition = definition.for_pool(content, pool)
		check(played.biome_problems(content, shapes).is_empty(), "sound: %s" % [played.biome_problems(content, shapes)])
		var seen: Dictionary[StringName, bool] = {}
		for seed in CLEARS:
			var map: ChamberMap = ChamberGenerator.generate(played, content, shapes, Sim.seeded(seed), SEATS)
			check(map.is_made() and ChamberGenerator.rule_problems(map, played, content, shapes).is_empty(), "seed %d: %s %s" % [seed, map.not_made, ChamberGenerator.rule_problems(map, played, content, shapes) if map.is_made() else PackedStringArray()])
			for room in map.rooms():
				seen[map.room_kinds[room]] = true
				var kinds: Dictionary[StringName, bool] = {}
				for to: int in map.leads_to(room):
					kinds[map.room_kinds[to]] = true
				if kinds.size() < mini(map.leads_to(room).size(), 2):
					check(false, "seed %d: room %d's doors are all alike: %s" % [seed, room, kinds.keys()])
			for level in played.chambers.size():
				for breather: BreatherRow in played.chambers[level].breather_rows:
					var row: int = KindRule.row_at(breather.row, played.chambers[level].rows)
					for room: int in ChamberGenerator.rooms_in(map, level, row):
						if not breather.kinds.has(map.room_kinds[room]):
							check(false, "seed %d: a '%s' in breather row %d" % [seed, map.room_kinds[room], row])
		for level: ChamberRules in played.chambers:
			for line: KindRule in level.rules.kinds:
				check(seen.has(line.kind), "%s stands behind some door" % line.kind)
		for own: StringName in OWN_ROOMS:
			check(seen.has(own), "%s stands in some run" % own)
