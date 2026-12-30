class_name ProjectileStateCheck
extends RefCounted
## Whether the projectile manager's state, sent by another machine, is sound (`StateReader`, core/sim/README.md, "The
## state on the wire"). The native kernels take the manager's tables by raw pointer and believe what they read there (a
## slot, an actor id, a link), so a number out of place would read or write past a table, and a chain that bites its
## tail would never end. Held here once, as the state comes in, so no kernel has to ask in play.
##
## A new per-slot table needs nothing here: each is held to the size it has in this game. One that grows is named in
## GROWS, and one whose numbers are places in another is looked through in `_shots` or `_chains`.

const Manager := preload("res://core/projectiles/projectile_manager.gd")

## Tables that grow, each beside those that are always as long as it.
const GROWS: Array[Array] = [
	[&"_mem_id", &"_mem_target", &"_mem_seen", &"_mem_next"],
	[&"_move_left", &"_move_vel", &"_move_turn", &"_move_range", &"_move_home", &"_move_curve", &"_move_total", &"_move_next"],
	[&"_target_key", &"_target_radius", &"_target_half", &"_target_layer", &"_target_pos", &"_target_offset", &"_target_owner", &"_target_team"],
	[&"_well_on", &"_well_pos", &"_well_core", &"_well_reach", &"_well_bend", &"_well_edge", &"_well_feed"],
	[&"_gate_on", &"_gate_pos", &"_gate_face", &"_gate_radius", &"_gate_group", &"_gate_tag", &"_gate_mouth"],
	[&"_hazard_slot", &"_hazard_seq"],
	[&"_threat_slot", &"_threat_next"],
	[&"_threat_over", &"_threat_seen"],
]
## Lists of what a step or a cast left, of any length: no kernel takes them.
const LISTS: Array[StringName] = [
	&"_minted_keys", &"_path", &"_threat_head", &"_world_rows", &"dropped", &"gate_shot_gates", &"gate_shots", &"guard_slots",
	&"impact_body", &"impact_look", &"impact_tag", &"ray_path", &"wall_hits",
]
## Numbers that must be as they are in the world that takes the state.
const AS_HERE: Array[StringName] = [&"_cap"]
## The largest place, length or speed there is.
const FAR: float = StateForm.FAR
## The most cells a grid over the bounds may have.
const CELLS_MOST: int = 4_000_000
## A stamp counts up by itself from here for as long as any run lasts.
const STAMP_MOST: int = 1 << 30


## What is wrong with `state` (the manager's members by name) for the manager `now`, or "".
static func problem(state: Dictionary[StringName, Variant], now: Manager) -> String:
	var found: String = _sizes(state, now)
	if found == "":
		found = _numbers(state)
	if found == "":
		found = _shots(state)
	if found == "":
		found = _targets(state)
	return found if found != "" else _chains(state)


static func _sizes(state: Dictionary[StringName, Variant], now: Manager) -> String:
	var grows: Dictionary[StringName, bool] = {}
	for group: Array in GROWS:
		for name: StringName in group:
			grows[name] = true
			if state[name].size() != state[group[0]].size():
				return "%s is not as long as %s" % [name, group[0]]
	for name: StringName in state:
		if grows.has(name) or LISTS.has(name):
			continue
		var here: Variant = now.get(name)
		if AS_HERE.has(name) and state[name] != here:
			return "%s is %s, here %s" % [name, state[name], here]
		var size: int = _size_of(state[name])
		if size >= 0 and typeof(here) >= TYPE_ARRAY and size != here.size():
			return "%s has %d rows, here %d" % [name, size, here.size()]
	return ""


## The length of a table as a snapshot keeps it, or -1 for a value that is none.
static func _size_of(value: Variant) -> int:
	if value is Snapshot.List:
		return (value as Snapshot.List).items.size()
	return value.size() if typeof(value) >= TYPE_ARRAY else -1


static func _numbers(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	var most: Dictionary[StringName, int] = {
		&"_high": cap, &"_count": cap, &"_free_count": cap, &"_resume": cap, &"_mark_stamp": STAMP_MOST, &"_threat_stamp": STAMP_MOST, &"_mem_step": STAMP_MOST,
		&"_hazard_live": state[&"_hazard_slot"].size(), &"_well_live": state[&"_well_on"].size(), &"_gate_live": state[&"_gate_on"].size(),
		&"_threat_over_count": state[&"_threat_over"].size(),
	}
	for name: StringName in most:
		if state[name] < 0 or state[name] > most[name]:
			return "%s is %d of %d" % [name, state[name], most[name]]
	var bounds: Rect2 = state[&"_bounds"]
	if not bounds.is_finite() or bounds.size.x < 0.0 or bounds.size.y < 0.0 or maxf(bounds.position.abs().x, bounds.position.abs().y) > FAR or maxf(bounds.size.x, bounds.size.y) > FAR:
		return "the bounds are %s" % bounds
	var w: int = Manager.grid_cells(bounds.size.x)
	var h: int = Manager.grid_cells(bounds.size.y)
	if state[&"_grid_w"] != w or state[&"_grid_h"] != h or w * h > CELLS_MOST or state[&"_grid_x"] != bounds.position.x or state[&"_grid_y"] != bounds.position.y:
		return "the grid is not the bounds'"
	if state[&"_threat_w"] < 0 or state[&"_threat_w"] > Manager.THREAT_GRID_MAX or state[&"_threat_h"] < 0 or state[&"_threat_h"] > Manager.THREAT_GRID_MAX \
			or state[&"_threat_w"] * state[&"_threat_h"] > state[&"_threat_head"].size() or not (state[&"_threat_cell"] >= Manager.THREAT_CELL):
		return "the threat grid is no grid"
	return ""


## The live shots' rows, and the lists of slots.
static func _shots(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	var high: int = state[&"_high"]
	var members: PackedInt32Array = state[&"_members"]
	var counts: PackedInt32Array = state[&"_member_count"]
	for kind in counts.size():
		if counts[kind] < 0 or counts[kind] > cap:
			return "behaviour %d has %d shots" % [kind, counts[kind]]
		if not _within(members, kind * cap, kind * cap + counts[kind], 0, cap - 1):
			return "a behaviour's shot is no slot"
	for entry: Array in [[&"_free_slots", state[&"_free_count"]], [&"_hazard_slot", state[&"_hazard_live"]], [&"_threat_over", state[&"_threat_over_count"]], [&"_shield_order", cap]]:
		if not _within(state[entry[0]], 0, entry[1], 0, cap - 1):
			return "%s names no slot" % entry[0]
	if not _within(state[&"_actor"], 0, high, -1, Manager.ACTORS - 1) or not _within(state[&"_group"], 0, high, 0, Manager.GROUPS - 1):
		return "a shot is no actor's, or of no group"
	for name: StringName in [&"_pos", &"_prev", &"_untested", &"_vel"]:
		if not _near(state[name], high):
			return "%s is out of the world" % name
	for name: StringName in [&"_radius", &"_radius0", &"_life", &"_speed", &"_growth"]:
		var row: PackedFloat32Array = state[name]
		for slot in high:
			if not absf(row[slot]) <= FAR or (row[slot] < 0.0 and (name == &"_radius" or name == &"_radius0")):
				return "%s of shot %d is %f" % [name, slot, row[slot]]
	return ""


static func _targets(state: Dictionary[StringName, Variant]) -> String:
	for name: StringName in [&"_target_pos", &"_target_offset", &"_target_half", &"_well_pos", &"_gate_pos"]:
		if not _near(state[name], state[name].size()):
			return "%s is out of the world" % name
	for name: StringName in [&"_target_radius", &"_well_core", &"_well_reach", &"_well_edge", &"_gate_radius"]:
		for size: float in state[name]:
			if not (size >= 0.0 and size <= FAR):
				return "%s is %f" % [name, size]
	return ""


## Every list kept as links from entry to entry: its links lead to entries, and no entry is in two lists, or twice in one.
static func _chains(state: Dictionary[StringName, Variant]) -> String:
	var free := PackedInt32Array([state[&"_mem_free"]])
	var moves := PackedInt32Array([state[&"_move_free"]])
	var cells: PackedInt32Array = (state[&"_threat_head"] as PackedInt32Array).slice(0, state[&"_threat_w"] * state[&"_threat_h"])
	for chain: Array in [[&"_mem_next", state[&"_mem_head"] + free], [&"_move_next", state[&"_move_head"] + moves], [&"_own_next", state[&"_own_head"]], [&"_threat_next", cells]]:
		if not _ends(chain[1], state[chain[0]]):
			return "a list by %s does not end" % chain[0]
	return "" if _reached_within(cells, state[&"_threat_next"], state[&"_threat_slot"], state[&"_cap"] - 1) else "the threat grid names no slot"


## Whether `row` from `from` up to `to` holds numbers from `least` to `most` only.
static func _within(row: PackedInt32Array, from: int, to: int, least: int, most: int) -> bool:
	for at in range(from, to):
		if row[at] < least or row[at] > most:
			return false
	return true


## Whether the first `count` of `places` are in the world.
static func _near(places: PackedVector2Array, count: int) -> bool:
	for at in count:
		if not (absf(places[at].x) <= FAR and absf(places[at].y) <= FAR):
			return false
	return true


static func _ends(heads: PackedInt32Array, next: PackedInt32Array) -> bool:
	var seen := PackedByteArray()
	seen.resize(next.size())
	for head in heads:
		var at: int = head
		while at != -1:
			if at < 0 or at >= next.size() or seen[at] == 1:
				return false
			seen[at] = 1
			at = next[at]
	return true


## Whether what each entry reached from `heads` holds in `row` is 0 to `most` (the lists end: `_ends`).
static func _reached_within(heads: PackedInt32Array, next: PackedInt32Array, row: PackedInt32Array, most: int) -> bool:
	for head in heads:
		var at: int = head
		while at != -1:
			if row[at] < 0 or row[at] > most:
				return false
			at = next[at]
	return true
