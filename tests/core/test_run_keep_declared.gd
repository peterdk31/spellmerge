extends "res://tests/support/suite.gd"
## What a saved run keeps is declared (run saves RS1, core/sim/README.md, "Run saves"): in every
## simulation script with a SAVED or ANEW list, each state member is in one of the two, and what SAVED
## lists is of a type `RunKeep` keeps. Each failure names the file, the member and the fix.

const SimSource := preload("res://tests/support/sim_source.gd")
## The scripts that must keep something: one that loses its list fails here, not in a player's save.
const KEEPERS: PackedStringArray = [
	"res://core/items/item_stack.gd",
	"res://core/items/staff_numbers.gd",
	"res://gameplay/combat/kept_shields.gd",
	"res://gameplay/flow/build_gates.gd",
	"res://gameplay/flow/cup_lodger.gd",
	"res://gameplay/flow/gates.gd",
	"res://gameplay/flow/gather_doors.gd",
	"res://gameplay/flow/graves.gd",
	"res://gameplay/flow/isles.gd",
	"res://gameplay/flow/kept_props.gd",
	"res://gameplay/flow/kept_run.gd",
	"res://gameplay/flow/kept_world.gd",
	"res://gameplay/flow/lock_doors.gd",
	"res://gameplay/flow/pocket_worlds.gd",
	"res://gameplay/flow/puzzle_rooms.gd",
	"res://gameplay/flow/trick_rooms.gd",
	"res://gameplay/flow/world_joins.gd",
	"res://gameplay/items/ground_item.gd",
	"res://gameplay/items/items.gd",
	"res://gameplay/progression/progression.gd",
	"res://gameplay/progression/run_facts.gd",
	"res://gameplay/rewards/altars.gd",
	"res://gameplay/rewards/blueprint_drops.gd",
	"res://gameplay/rewards/dev_gifts.gd",
	"res://gameplay/rewards/dust_piles.gd",
	"res://gameplay/rewards/isle_gifts.gd",
	"res://gameplay/rewards/loot.gd",
	"res://gameplay/rewards/merger.gd",
	"res://gameplay/rewards/sendoffs.gd",
	"res://gameplay/rewards/reward_offer.gd",
	"res://gameplay/rewards/rewards.gd",
	"res://gameplay/rewards/rune_shrines.gd",
	"res://gameplay/rewards/staff_finds.gd",
	"res://gameplay/run/biome_map.gd",
	"res://gameplay/run/chamber_map.gd",
	"res://gameplay/run/run.gd",
	"res://gameplay/run/run_tally.gd",
]

## The records made only for a save, outside the simulation's folders.
const RECORDS: Dictionary[String, Script] = {
	"kept_wizard.gd": preload("res://core/sim/kept_wizard.gd"),
	"run_start.gd": preload("res://core/sim/run_start.gd"),
}


func test_every_state_member_is_saved_or_anew() -> void:
	var found := PackedStringArray()
	for entry: Dictionary in SimSource.scripts():
		var script: Script = entry["script"]
		var saved: PackedStringArray = RunKeep.kept_by(script)
		var anew: PackedStringArray = StateWalk.listed(script, RunKeep.ANEW)
		if saved.is_empty() and anew.is_empty():
			continue
		found.append(String(entry["name"]))
		for line: String in problems_of(String(entry["name"]), script):
			check(false, line)
	for name: String in RECORDS:
		for line: String in problems_of(name, RECORDS[name]):
			check(false, line)
	for keeper: String in KEEPERS:
		check(found.has(keeper), "%s has lost its SAVED list; put it back, or take the script out of KEEPERS here" % keeper)


## A node's kept members are its own script's SAVED alone: that list is all `RunKeep` reads off it on the tick's
## thread.
func test_a_node_keeps_by_one_list() -> void:
	var nodes: int = 0
	for keeper: String in KEEPERS:
		var script := load(keeper) as Script
		if not ClassDB.is_parent_class(script.get_instance_base_type(), &"Node"):
			continue
		nodes += 1
		check_equal(PackedStringArray(script.get_script_constant_map().get(RunKeep.SAVED, [])), RunKeep.kept_by(script), keeper)
	check(nodes > 0, "some are nodes")


## What a new map keeps (MOVES) is of what a save keeps.
func test_what_moves_is_saved() -> void:
	for keeper: String in KEEPERS:
		var lists: Dictionary = (load(keeper) as Script).get_script_constant_map()
		for member: StringName in lists.get("MOVES", []) as Array:
			check((lists["SAVED"] as Array).has(member), "%s: %s is in MOVES and not in SAVED" % [keeper, member])


## A script with a member in no list, one in both, one that is none and one of a type not kept: each named.
func test_what_is_missed_is_named() -> void:
	var lines: PackedStringArray = problems_of("wrong", Wrong)
	check_equal(lines.size(), 4, "four mistakes, four lines: %s" % [lines])
	var all: String = "\n".join(lines)
	check(all.contains("forgotten is in neither SAVED nor ANEW; add it to SAVED"), "a member in no list, with the fix")
	check(all.contains("twice is in SAVED and ANEW"), "a member in both")
	check(all.contains("SAVED or ANEW lists gone"), "a name that is no member")
	check(all.contains("a_node holds"), "a type not kept")
	check(problems_of("right", Right).is_empty(), "a script with every member listed has none")


static func problems_of(name: String, script: Script) -> PackedStringArray:
	var out := PackedStringArray()
	var saved: PackedStringArray = RunKeep.kept_by(script)
	var anew: PackedStringArray = StateWalk.listed(script, RunKeep.ANEW)
	var members: PackedStringArray = StateWalk.members(script)
	for member: String in members:
		if saved.has(member) and anew.has(member):
			out.append("%s: %s is in SAVED and ANEW; take it out of one" % [name, member])
		elif not saved.has(member) and not anew.has(member):
			out.append("%s: %s is in neither SAVED nor ANEW; add it to SAVED (a saved run keeps it) or ANEW (a continued run starts without it) (core/sim/README.md, \"Run saves\")" % [name, member])
	for listed: String in saved + anew:
		if not members.has(listed):
			out.append("%s: SAVED or ANEW lists %s, which is no state member (renamed?); take it out" % [name, listed])
	var types: Dictionary[String, Dictionary] = {}
	for info: Dictionary in script.get_script_property_list():
		types[String(info["name"])] = info
	for member: String in saved:
		if members.has(member) and not _is_kept(types[member], _makes_blanks(script)):
			out.append("%s: %s holds a %s, which RunKeep does not keep; move it to ANEW, or keep plain values in its place" % [name, member, type_string(int(types[member]["type"]))])
	return out


static func _is_kept(info: Dictionary, blanks: bool) -> bool:
	var type: int = info["type"]
	var named: String = String(info["class_name"])
	if type == TYPE_ARRAY:
		named = String(info["hint_string"])
		if ["StringName", "int", "float", "bool", "Rect2"].has(named):
			return true
		if not blanks:
			return false
	elif type != TYPE_OBJECT:
		return RunKeep.KEPT_TYPES.has(type)
	for entry: Dictionary in ProjectSettings.get_global_class_list():
		if String(entry["class"]) == named:
			return not RunKeep.kept_by(load(String(entry["path"])) as Script).is_empty()
	return false


## Whether a script (or one it extends) makes objects to read into.
static func _makes_blanks(script: Script) -> bool:
	return script.get_script_method_list().any(func(info: Dictionary) -> bool: return StringName(info["name"]) == RunKeep.BLANKS)


class Right:
	extends RefCounted
	const SAVED: Array[StringName] = [&"kept", &"ids", &"inside"]
	const ANEW: Array[StringName] = [&"left_out"]
	const DERIVED: Array[StringName] = [&"service"]
	var kept: int = 0
	var ids: Array[StringName] = []
	var inside: StaffFinds = StaffFinds.new()
	var left_out: Node = null
	var service: Node = null


class Wrong:
	extends RefCounted
	const SAVED: Array[StringName] = [&"twice", &"gone", &"a_node"]
	const ANEW: Array[StringName] = [&"twice"]
	var twice: int = 0
	var forgotten: int = 0
	var a_node: Node = null
