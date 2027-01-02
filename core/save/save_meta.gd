class_name SaveMeta
extends RefCounted
## A save's meta progression (meta progression MP1, docs/milestones/meta-progression.md, "The
## model"): what a save slot keeps between runs in its `[meta]` section. The party's Runedust, the
## hub entries built and their ranks, and sets of ids: deeds done, blueprints found, folk rescued,
## islets raised, the codex's seen entries and its milestones reached, the pacts on (MP13b, the owner's
## "Stay on": a set an id also leaves, `remove_id`, as a pact is turned off) and the perks set (MP14b, the
## same way); and the section's version.
##
## Two halves, one format. `read(config)` makes a value from a ConfigFile, a copy that never writes;
## the change functions (`add_runedust`, `raise_rank`, `add_id`) apply one change to a ConfigFile, so
## the save is written **as changes, never a total** (the plan, "One writer: the save keeper"): a
## change made by one writer never overwrites another's. `SaveFile` owns the file and calls them
## (`SaveFile.meta`, `add_runedust`, `raise_meta_rank`, `add_meta_id`); nothing else writes `[meta]`.
##
## Old saves (answer 8): a save with no section reads as a new one's (nothing, no grant). A later
## version only adds keys. An id is kept as written, whether or not the registry still has it (a card
## deleted, an entry removed): its readers ignore what they do not know, so a save never breaks on
## content changing. A value of the wrong type reads as nothing, never as an error.
##
## **Everything** (`everything(registry)`, answer 29): the meta of a fully unlocked save, worked out
## from the registry, never from a list: every resource that is `MetaContent` (core/base) owned whole
## (built to its top rank, held in its sets), and UNLOCKED_RUNEDUST. `add_to(config)` writes a value
## into a save as changes, as every other write.
##
## Out of the simulation, as the rest of the save: written by the HUD's save keeper after the steps,
## read once at a recording's start (`Run.meta_now`, MP3a); never hashed or snapshotted.

const SECTION: String = "meta"
## The section's version, written with every change. A later version only adds keys.
const VERSION: int = 1

## The keys of the section.
const VERSION_KEY: String = "version"
const RUNEDUST: String = "runedust"
const RANKS: String = "ranks"
## The Heartwood, how often each boss was beaten (a table, by id) and the staffs on the rack (a list of
## `KeptStaff` records; kept staffs KS1, docs/milestones/kept-staffs.md).
const HEARTWOOD: String = "heartwood"
const BEATEN: String = "beaten"
const RACK: String = "rack"

## The id sets, each one key (`add_id`, `ids`, `has`). A new kind of set is one more name here.
const DEEDS: StringName = &"deeds"
const BLUEPRINTS: StringName = &"blueprints"
const FOLK: StringName = &"folk"
const ISLETS: StringName = &"islets"
const CODEX_SEEN: StringName = &"codex_seen"
const MILESTONES: StringName = &"milestones"
## The pacts on at the pact stone (MP13b): the same name as `RunMeta.PACTS_ON`, so a landing's meta
## (`Run.meta_now`) has them on again.
const PACTS_ON: StringName = &"pacts_on"
## The perks set at the perk satchel (MP14b, the orchestrator's answer of 2026-12-17, as the pacts):
## the same name as `RunMeta.PERKS_ON`, so a landing's meta has them set again.
const PERKS_ON: StringName = &"perks_on"
## The staffs behind a deed that lay in a chest once: the same name as `RunMeta.FINDS`.
const FINDS: StringName = &"finds"
## The signs found out on the bosses' bars (docs/milestones/resistances.md): what each resists or is weak
## to that a hit showed, an id a boss's element (`boss_sign`). Only the bar reads it.
const BOSS_SIGNS: StringName = &"boss_signs"
const SETS: Array[StringName] = [DEEDS, BLUEPRINTS, FOLK, ISLETS, CODEX_SEEN, MILESTONES, PACTS_ON, PERKS_ON, FINDS, BOSS_SIGNS]

## The Runedust of a fully unlocked save (`everything`): enough to test anything bought later.
const UNLOCKED_RUNEDUST: int = 999
## Ids a save may hold that the game now knows under another name, read as that one (`read`): the
## Decoy carrier card became the Totem modifier (the owner, 2026-12-17), so a save that found the
## Totem's blueprint, ranked it or saw it in the codex holds the Totem's. The Shard and Scattershot
## carrier cards were taken out (the owner, 2026-12-17: "They can literally be made from existing
## cards"), so a save that held them holds the cards they were made of instead: the Bolt's, the Spray's.
## The Slam carrier card was renamed the Hammer (the owner, 2026-12-18), so its `slam` reads as `hammer`.
## The Swing card became the Katana (the owner, 2026-12-18: "Rename swing into katana"), so a
## save that held the Swing holds the Katana.
const RENAMED: Dictionary[StringName, StringName] = {&"decoy": &"totem", &"shard": &"bolt", &"scattershot": &"spray", &"slam": &"hammer", &"swing": &"katana"}

## The section's version as read (0: no section, a save from before MP1).
var version: int = 0
## The party's Runedust, never below 0.
var runedust: int = 0
## The party's Heartwood, never below 0.
var heartwood: int = 0
## The staffs on the rack, in the order hung (each never changed). One that cannot be read (a later version's) is
## left out here and kept in the file.
var rack: Array[KeptStaff] = []

var _beaten: Dictionary[StringName, int] = {}
var _ranks: Dictionary[StringName, int] = {}
var _sets: Dictionary[StringName, Array] = {}


func _init() -> void:
	for kind: StringName in SETS:
		_sets[kind] = [] as Array[StringName]


## The meta kept in `config`; a new save's when it has no `[meta]` section.
static func read(config: ConfigFile) -> SaveMeta:
	var meta: SaveMeta = SaveMeta.new()
	if not config.has_section(SECTION):
		return meta
	meta.version = _int_at(config, VERSION_KEY)
	meta.runedust = maxi(_int_at(config, RUNEDUST), 0)
	meta.heartwood = maxi(_int_at(config, HEARTWOOD), 0)
	meta._ranks = _numbers_at(config, RANKS)
	meta._beaten = _numbers_at(config, BEATEN)
	for record: Variant in _list_at(config, RACK):
		var staff: KeptStaff = KeptStaff.of_record(record, RENAMED)
		if staff != null:
			meta.rack.append(staff)
	for kind: StringName in SETS:
		var into: Array = meta._sets[kind]
		for id: String in _ids_at(config, kind):
			var named: StringName = RENAMED.get(StringName(id), StringName(id))
			if not into.has(named):
				into.append(named)
	return meta


## The meta of a fully unlocked save (answer 29): every resource of `registry` (anything that answers
## `get_folders()` and `get_all(folder)`) that is `MetaContent`, built to its top rank and held in
## its sets, and UNLOCKED_RUNEDUST. A set a content type names that is not one of `SETS` is left out
## with a warning (a new kind of set is one more name in `SETS`). Empty but for the Runedust with no
## registry.
static func everything(registry: Object) -> SaveMeta:
	var meta: SaveMeta = SaveMeta.new()
	meta.version = VERSION
	meta.runedust = UNLOCKED_RUNEDUST
	if registry == null:
		return meta
	for folder: StringName in registry.call(&"get_folders"):
		for content: Resource in registry.call(&"get_all", folder):
			if not MetaContent.is_one(content):
				continue
			var id: StringName = MetaContent.id_of(content)
			var rank: int = MetaContent.top_rank_of(content)
			if rank > 0:
				meta._ranks[id] = maxi(meta.rank_of(id), rank)
			for kind: StringName in MetaContent.sets_of(content):
				if not SETS.has(kind):
					push_warning("SaveMeta: '%s' (%s) names the set '%s', which a save does not keep; add it to SaveMeta.SETS." % [id, content.resource_path, kind])
				elif not meta.has(kind, id):
					(meta._sets[kind] as Array).append(id)
	return meta


## The id in `BOSS_SIGNS` of the enemy `foe`'s sign of `element`.
static func boss_sign(foe: StringName, element: StringName) -> StringName:
	return StringName("%s/%s" % [foe, element])


## Write this meta into `config` as changes (`add_runedust`, `raise_rank`, `add_id`): its Runedust
## added, each rank raised to (never lowered), each id added once. Into an empty save it is this meta.
func add_to(config: ConfigFile) -> void:
	if runedust != 0:
		add_runedust(config, runedust)
	if heartwood != 0:
		add_heartwood(config, heartwood)
	for id: StringName in _ranks:
		raise_rank(config, id, _ranks[id])
	for id: StringName in _beaten:
		add_beaten(config, id, _beaten[id] - 1)
	for staff: KeptStaff in rack:
		hang(config, staff)
	for kind: StringName in SETS:
		for id: StringName in _sets[kind]:
			add_id(config, kind, id)


## True when nothing of the meta was ever kept (a new save, or one from before MP1).
func is_empty() -> bool:
	if runedust != 0 or not _ranks.is_empty() or heartwood != 0 or not _beaten.is_empty() or not rack.is_empty():
		return false
	for kind: StringName in SETS:
		if not (_sets[kind] as Array).is_empty():
			return false
	return true


## The rank `id` was built to (0: never built).
func rank_of(id: StringName) -> int:
	return _ranks.get(id, 0)


## Every entry built, by id, with its rank (a copy).
func ranks() -> Dictionary[StringName, int]:
	return _ranks.duplicate()


## How often the boss `id` was beaten (0: never, or before the save counted it).
func beaten_of(id: StringName) -> int:
	return _beaten.get(id, 0)


## Every boss beaten, by id, with how often (a copy).
func beaten() -> Dictionary[StringName, int]:
	return _beaten.duplicate()


## Whether the save ever had Heartwood: some now, or some in a staff on its rack.
func knows_heartwood() -> bool:
	return heartwood > 0 or rack.any(func(hung: KeptStaff) -> bool: return hung.spent > 0)


## True when `id` is in the set `kind` (one of `SETS`).
func has(kind: StringName, id: StringName) -> bool:
	return _sets.has(kind) and (_sets[kind] as Array).has(id)


## The ids of the set `kind` (one of `SETS`), in the order they were added (a copy; empty for a kind
## that is not one).
func ids(kind: StringName) -> Array[StringName]:
	var found: Array[StringName] = []
	if _sets.has(kind):
		found.assign(_sets[kind])
	return found


## Add `amount` to the Runedust in `config` (a payment's minus, a pile taken's plus); it never goes
## below 0. A payment beyond the balance stops at 0 and loses the rest, so the writer checks the
## balance before paying (Progression refuses a purchase it cannot pay).
static func add_runedust(config: ConfigFile, amount: int) -> void:
	config.set_value(SECTION, RUNEDUST, maxi(_int_at(config, RUNEDUST) + amount, 0))
	_stamp(config)


## Add `amount` to the Heartwood in `config`, as `add_runedust`.
static func add_heartwood(config: ConfigFile, amount: int) -> void:
	config.set_value(SECTION, HEARTWOOD, maxi(_int_at(config, HEARTWOOD) + amount, 0))
	_stamp(config)


## The boss `id` was beaten once more, after at least `before` times (what is known but was never counted: a deed's).
## False, changing nothing, for an empty id.
static func add_beaten(config: ConfigFile, id: StringName, before: int = 0) -> bool:
	if id == &"":
		return false
	var fell: Dictionary = _table_at(config, BEATEN)
	var now: Variant = fell.get(String(id), 0)
	fell[String(id)] = maxi(int(now) if now is int else 0, maxi(before, 0)) + 1
	config.set_value(SECTION, BEATEN, fell)
	_stamp(config)
	return true


## Hang `staff` last on the rack in `config`, or in the place of `instead`, which is taken down and gives back what was
## spent on it; last when that one hangs there no more. Returns false, changing nothing, for no staff or one that hangs
## there already (`KeptStaff.is_from`). How many the rack may hold is asked where
## a staff is sent (`RunMeta.MOST_SENT`): none is ever lost here.
static func hang(config: ConfigFile, staff: KeptStaff, instead: KeptStaff = null) -> bool:
	if staff == null or staff.saved_problem() != "":
		return false
	# The list as written, each record left as it is (a later version's own may be among them).
	var records: Array = _list_at(config, RACK)
	var place: int = records.size()
	for at in records.size():
		var hung: KeptStaff = KeptStaff.of_record(records[at], RENAMED)
		if hung == null:
			continue
		if hung.is_from(staff):
			return false
		if instead != null and hung.is_from(instead):
			place = at
			instead = hung
	if place < records.size():
		add_heartwood(config, instead.spent)
		records[place] = staff.to_record()
	else:
		records.append(staff.to_record())
	config.set_value(SECTION, RACK, records)
	_stamp(config)
	return true


## The staff on the rack in `config` that `staff` is (`KeptStaff.is_from`) hangs there as `staff` from now on: grown, or as
## it was found again. What is spent on it less or more is given back or paid in the same write. Returns false, changing
## nothing, for one that hangs there no more or that the Heartwood does not pay.
static func rehang(config: ConfigFile, staff: KeptStaff) -> bool:
	if staff == null or staff.saved_problem() != "":
		return false
	var records: Array = _list_at(config, RACK)
	for at in records.size():
		var hung: KeptStaff = KeptStaff.of_record(records[at], RENAMED)
		if hung == null or not hung.is_from(staff):
			continue
		var back: int = hung.spent - staff.spent
		if _int_at(config, HEARTWOOD) + back < 0:
			return false
		add_heartwood(config, back)
		records[at] = hung.grown_as(staff).to_record()
		config.set_value(SECTION, RACK, records)
		_stamp(config)
		return true
	return false


## Raise the entry `id` to `rank` in `config`; a rank is never lowered (a change heard twice, or late,
## leaves the higher). Returns false for an empty id or a rank below 1, which change nothing.
static func raise_rank(config: ConfigFile, id: StringName, rank: int) -> bool:
	if id == &"" or rank < 1:
		return false
	var ranks: Dictionary = _table_at(config, RANKS)
	var now: Variant = ranks.get(String(id), 0)
	ranks[String(id)] = maxi(int(now) if now is int else 0, rank)
	config.set_value(SECTION, RANKS, ranks)
	_stamp(config)
	return true


## Take `id` off what was built in `config`, under any name it ever had. False, changing nothing, when it was not built.
static func take_rank(config: ConfigFile, id: StringName) -> bool:
	var ranks: Dictionary = _table_at(config, RANKS)
	var names: Array = ranks.keys().filter(func(named: Variant) -> bool: return (named is String or named is StringName) and RENAMED.get(StringName(named), StringName(named)) == id)
	if names.is_empty():
		return false
	for named: Variant in names:
		ranks.erase(named)
	config.set_value(SECTION, RANKS, ranks)
	_stamp(config)
	return true


## Add `id` to the set `kind` (one of `SETS`) in `config`, once. Returns false for a kind that is not
## one or an empty id, which change nothing.
static func add_id(config: ConfigFile, kind: StringName, id: StringName) -> bool:
	if not SETS.has(kind) or id == &"":
		return false
	# The list as written, every entry left as it is (a later version's own may be among them); only
	# `id` is appended, and only when it is not there.
	var kept: Array = []
	var value: Variant = config.get_value(SECTION, String(kind), [])
	if value is Array or value is PackedStringArray:
		kept.assign(value)
	if not _ids_at(config, kind).has(String(id)):
		kept.append(String(id))
	config.set_value(SECTION, String(kind), kept)
	_stamp(config)
	return true


## Take `id` out of the set `kind` (one of `SETS`) in `config` (a pact turned off, MP13b): every other
## entry left as written. Returns false for a kind that is not one, an empty id, or an id not there,
## which change nothing.
static func remove_id(config: ConfigFile, kind: StringName, id: StringName) -> bool:
	if not SETS.has(kind) or id == &"" or not _ids_at(config, kind).has(String(id)):
		return false
	var kept: Array = []
	var value: Variant = config.get_value(SECTION, String(kind), [])
	if value is Array or value is PackedStringArray:
		for entry: Variant in value:
			if not ((entry is String or entry is StringName) and String(entry) == String(id)):
				kept.append(entry)
	config.set_value(SECTION, String(kind), kept)
	_stamp(config)
	return true


## The version written with a change: this one's, never a later one's lowered.
static func _stamp(config: ConfigFile) -> void:
	config.set_value(SECTION, VERSION_KEY, maxi(_int_at(config, VERSION_KEY), VERSION))


static func _int_at(config: ConfigFile, key: String) -> int:
	var value: Variant = config.get_value(SECTION, key, 0)
	return int(value) if value is int else 0


## The ids kept under `kind`, as strings; anything but a list of strings reads as none, and a
## repeated or empty id is kept once or not at all.
static func _ids_at(config: ConfigFile, kind: StringName) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	var value: Variant = config.get_value(SECTION, String(kind), PackedStringArray())
	if not (value is PackedStringArray or value is Array):
		return found
	for id: Variant in value:
		if (id is String or id is StringName) and String(id) != "" and not found.has(String(id)):
			found.append(String(id))
	return found


## The list kept under `key` (a copy); anything else reads as none.
static func _list_at(config: ConfigFile, key: String) -> Array:
	var value: Variant = config.get_value(SECTION, key, [])
	return Array((value as Array).duplicate()) if value is Array else []


## The table kept under `key` (a copy); anything else reads as none.
static func _table_at(config: ConfigFile, key: String) -> Dictionary:
	var value: Variant = config.get_value(SECTION, key, {})
	return (value as Dictionary).duplicate() if value is Dictionary else {}


## The numbers above 0 kept by id under `key`, each id by its name now (`RENAMED`; two that are one now: the higher).
static func _numbers_at(config: ConfigFile, key: String) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	var table: Dictionary = _table_at(config, key)
	for id: Variant in table:
		var number: Variant = table[id]
		if (id is String or id is StringName) and number is int and int(number) > 0:
			var named: StringName = RENAMED.get(StringName(id), StringName(id))
			found[named] = maxi(found.get(named, 0), int(number))
	return found
