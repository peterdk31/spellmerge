extends RefCounted
## The builds a player of the build-steering bench chases (tests/bots/build_odds.gd), as data, and what a held set
## of cards is worth to one. It rolls nothing and knows no run.
##
## - **core**: groups of cards, one of each group needed. The starter build's own cards count.
## - **supports**: cards that make the build better, a copy of each counted once.
## - **keys**: the cards worth merging up.
## - **staff**: one finished build, its cards in slot order: the proof that they work together
##   (`problems`, checked by tests/bots/test_build_odds.gd with the game's own compiler).
##
## **On its way**: the core is held. **Good**: the core and GOOD_SUPPORTS supports. **Great**: good, and GREAT_KEYS
## of the keys at MERGED or above.

const GOOD_SUPPORTS: int = 3
const GREAT_KEYS: int = 2
const MERGED: int = 2
## The slots a build may need: a starter's attack staff has 6.
const SLOTS: int = 6

## How far a build has come.
enum Stage { NONE, ON_ITS_WAY, GOOD, GREAT }

## What one card is worth to a build: a missing part of the core, a support still needed, a copy toward a merge,
## one support more, and what a copy already merged up is worth on top.
const CORE: float = 10.0
const SUPPORT: float = 6.0
const COPY: float = 4.0
const EXTRA: float = 2.0
const LEVELLED: float = 3.0


class Target:
	extends RefCounted
	var id: StringName = &""
	var title: String = ""
	## What kind of build it is, for the report.
	var sort: String = ""
	var starter: StringName = &""
	var core: Array[Array] = []
	var supports: Array[StringName] = []
	var keys: Array[StringName] = []
	var staff: Array[StringName] = []

	## Every card of its core and supports, once.
	func cards() -> Array[StringName]:
		var out: Array[StringName] = []
		for card: StringName in core.reduce(func(sum: Array, group: Array) -> Array: return sum + group, []) + supports:
			if not out.has(card):
				out.append(card)
		return out


## The cards a seat holds, as the bench counts them: by card, its copies and its highest level.
class Held:
	extends RefCounted
	var copies: Dictionary[StringName, int] = {}
	var levels: Dictionary[StringName, int] = {}

	func add(card: StringName, count: int, level: int) -> void:
		copies[card] = int(copies.get(card, 0)) + count
		levels[card] = maxi(int(levels.get(card, 0)), level)

	func has(card: StringName) -> bool:
		return copies.has(card)

	func level_of(card: StringName) -> int:
		return int(levels.get(card, 0))


static func all() -> Array[Target]:
	return [
		_make(&"fire_pools", "Burning pools", "Fire", &"marksman", [[&"fire"], [&"pool", &"spray", &"rune"], [&"oil", &"spill"]], [&"oil", &"spill", &"bigger", &"nova", &"blast", &"overcharge", &"echo", &"plus_two"], [&"fire", &"pool", &"spray", &"rune", &"bigger"], [&"spill", &"overcharge", &"bigger", &"echo", &"fire", &"pool"]),
		_make(&"whirl", "Spinning blades", "melee", &"brawler", [[&"scythe", &"flail", &"claws"], [&"reach", &"siphon"]], [&"reach", &"siphon", &"bigger", &"overcharge", &"deflect", &"faster_casting", &"echo", &"heavy"], [&"scythe", &"flail", &"claws", &"reach", &"siphon"], [&"reach", &"siphon", &"bigger", &"overcharge", &"scythe"]),
		_make(&"chain_cast", "Hit and burst", "triggers", &"marksman", [[&"bolt"], [&"on_hit", &"on_kill", &"on_expire"], [&"pulse", &"thunderbolt", &"lob", &"rocket"]], [&"plus_two", &"plus_three", &"pierce", &"faster", &"timer", &"on_kill", &"on_expire", &"homing"], [&"on_hit", &"bolt", &"pulse", &"thunderbolt", &"plus_two"], [&"on_hit", &"plus_two", &"pierce", &"faster", &"bolt", &"pulse"]),
		_make(&"seekers", "Seeking bolts", "bolts, no door", &"marksman", [[&"bolt"], [&"homing"], [&"plus_two", &"plus_three", &"burst"]], [&"faster", &"pierce", &"overcharge", &"bigger", &"bounce", &"chain", &"faster_casting", &"second_look"], [&"bolt", &"homing", &"plus_two", &"plus_three", &"overcharge"], [&"homing", &"faster", &"overcharge", &"pierce", &"plus_two", &"bolt"]),
		_make(&"long_beam", "The long beam", "beam, no door", &"stormcaller", [[&"beam"], [&"overcharge", &"bigger"]], [&"overcharge", &"bigger", &"pierce", &"plus_two", &"mirror", &"lightning", &"fire", &"siphon"], [&"beam", &"overcharge", &"bigger", &"pierce"], [&"overcharge", &"bigger", &"pierce", &"plus_two", &"beam"]),
		_make(&"saws", "Rolling saws", "saws, no door", &"stormcaller", [[&"saw"], [&"plus_two", &"plus_three", &"nova"]], [&"bigger", &"overcharge", &"faster", &"slow", &"heavy", &"mirror", &"echo", &"faster_casting"], [&"saw", &"plus_two", &"plus_three", &"bigger", &"overcharge"], [&"plus_two", &"bigger", &"overcharge", &"faster", &"saw"]),
		_make(&"deep_freeze", "Deep freeze", "Frost", &"marksman", [[&"frost"], [&"atom", &"spray", &"beam", &"pool"]], [&"plus_two", &"plus_three", &"bigger", &"faster_casting", &"pierce", &"water", &"siphon", &"overcharge"], [&"frost", &"atom", &"spray", &"beam", &"plus_two"], [&"plus_two", &"pierce", &"faster_casting", &"frost", &"atom"]),
		_make(&"orbiters", "Circling shots", "modifiers", &"warden", [[&"bolt"], [&"orbit"], [&"plus_two", &"plus_three", &"hold"]], [&"bigger", &"shield", &"pierce", &"overcharge", &"plus_two", &"deflect", &"siphon", &"fire"], [&"orbit", &"bolt", &"plus_two", &"bigger"], [&"orbit", &"plus_two", &"bigger", &"shield", &"pierce", &"bolt"]),
		_make(&"totems", "Totem nest", "modifiers", &"warden", [[&"bolt"], [&"totem"]], [&"plus_two", &"plus_three", &"homing", &"faster", &"overcharge", &"bigger", &"faster_casting", &"pierce"], [&"totem", &"bolt", &"plus_two", &"homing", &"overcharge"], [&"totem", &"homing", &"faster", &"overcharge", &"plus_two", &"bolt"]),
	]


## The target `id` (null: none of that id).
static func of(id: StringName) -> Target:
	for target: Target in all():
		if target.id == id:
			return target
	return null


## What is wrong with `target` for the cards and rules of `registry`: an unknown card or starter, a key that is
## none of its cards, a finished build that is not good by its own word, too long, or that the game's compiler
## finds a wasted card, no spell or too dear a cast in. `starter`: its starter build (null: missing).
static func problems(target: Target, builder: StaffBuilder, starter: StarterBuild) -> PackedStringArray:
	var out := PackedStringArray()
	if starter == null:
		return PackedStringArray(["%s: no starter build '%s'" % [target.id, target.starter]])
	var named: Array[StringName] = target.supports + target.keys + target.staff
	for group: Array in target.core:
		named.append_array(group)
	for card: StringName in named:
		if not builder.cards.ids.has(card):
			out.append("%s: no card '%s'" % [target.id, card])
	for card: StringName in target.keys:
		if not target.supports.has(card) and not target.core.any(func(group: Array) -> bool: return group.has(card)):
			out.append("%s: its key '%s' is none of its cards" % [target.id, card])
	var finished := Held.new()
	for card: StringName in target.staff:
		finished.add(card, 1, CardLevels.FIRST)
	if stage_of(target, finished) != Stage.GOOD:
		out.append("%s: its finished staff is not a good build of it" % target.id)
	if target.staff.size() > SLOTS:
		out.append("%s: %d cards, more than a starter's staff holds" % [target.id, target.staff.size()])
	var base: StaffBase = starter.staffs.back().staff
	var stack := ItemStack.of_staff(base)
	var compiled: CompiledStaff = builder.compiled(target.staff, stack)
	var wrong: Array[StringName] = BuildCheck.problems(compiled, stack.numbers())
	for problem: StringName in [BuildCheck.EMPTY, BuildCheck.WASTED, BuildCheck.PRICE, BuildCheck.HARMLESS]:
		if wrong.has(problem):
			out.append("%s: %s on the %s's staff %s" % [target.id, problem, target.starter, compiled.wasted])
	# And each support works beside the core alone (a trigger needs a spell of its own to cast, so it is left out).
	var core: Array[StringName] = target.staff.filter(func(card: StringName) -> bool: return target.core.any(func(group: Array) -> bool: return group.has(card)))
	for card: StringName in target.supports:
		if core.has(card) or builder.cards.kind_of(card) == &"trigger":
			continue
		var beside: Array[StringName] = [card]
		beside.append_array(core)
		if not builder.compiled(beside, stack).wasted.is_empty():
			out.append("%s: its support '%s' does nothing beside its core" % [target.id, card])
	return out


static func stage_of(target: Target, held: Held) -> Stage:
	if not missing_core(target, held).is_empty():
		return Stage.NONE
	if supports_held(target, held) < GOOD_SUPPORTS:
		return Stage.ON_ITS_WAY
	var merged: int = 0
	for card: StringName in target.keys:
		merged += 1 if held.level_of(card) >= MERGED else 0
	return Stage.GREAT if merged >= GREAT_KEYS else Stage.GOOD


## The groups of `target`'s core `held` has no card of.
static func missing_core(target: Target, held: Held) -> Array[Array]:
	return target.core.filter(func(group: Array) -> bool: return not group.any(func(card: StringName) -> bool: return held.has(card)))


## How many supports `held` has. One that stands for a group of the core is not counted for both.
static func supports_held(target: Target, held: Held) -> int:
	var count: int = 0
	for card: StringName in target.supports:
		count += 1 if held.has(card) else 0
	for group: Array in target.core:
		var others: bool = group.any(func(card: StringName) -> bool: return held.has(card) and not target.supports.has(card))
		if not others and group.any(func(card: StringName) -> bool: return held.has(card)):
			count -= 1
	return count


## What `count` copies of `card` at `level` are worth to `target` beside `held` (0: nothing).
static func worth(target: Target, held: Held, card: StringName, level: int = CardLevels.FIRST, count: int = 1) -> float:
	var key: bool = target.keys.has(card)
	var value: float = 0.0
	if not held.has(card):
		if missing_core(target, held).any(func(group: Array) -> bool: return group.has(card)):
			value = CORE
		elif target.supports.has(card):
			value = SUPPORT if supports_held(target, held) < GOOD_SUPPORTS else EXTRA
	elif key and held.level_of(card) < MERGED:
		value = COPY
	if key and held.level_of(card) < MERGED and value > 0.0 and (level >= MERGED or count >= 2):
		value += LEVELLED
	return value


static func _make(id: StringName, title: String, sort: String, starter: StringName, core: Array[Array], supports: Array[StringName], keys: Array[StringName], staff: Array[StringName]) -> Target:
	var made := Target.new()
	made.id = id
	made.title = title
	made.sort = sort
	made.starter = starter
	made.core = core
	made.supports = supports
	made.keys = keys
	made.staff = staff
	return made
