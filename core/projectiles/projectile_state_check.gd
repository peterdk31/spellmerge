class_name ProjectileStateCheck
extends RefCounted
## Whether the projectile manager's state, sent by another machine, is sound (`StateReader`, core/sim/README.md, "The
## state on the wire"). The native kernels take the manager's tables by raw pointer and believe what they read there (a
## slot, an actor id, a link), so a number out of place would read or write past a table, and a chain that bites its
## tail would never end. Held here once, as the state comes in, so no kernel has to ask in play.
##
## A new per-slot table needs nothing here: each is held to the size it has in this game. One that grows is named in
## GROWS, one sized the first time it is used in LAZY, and one whose numbers are places in another is looked through in
## `_rows` (every slot's, a free one's too: what a list names may be any slot) or one of the lists' checks.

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
	&"_minted_keys", &"_over_rows", &"_path", &"_threat_head", &"_world_rows", &"dropped", &"gate_shot_gates", &"gate_shots", &"guard_slots",
	&"impact_body", &"impact_look", &"impact_tag", &"ray_path", &"wall_hits",
]
## Tables with a place for each actor, sized the first time one is used: this game may not have used them yet.
const LAZY: Array[StringName] = [&"_pass_allies", &"_pass_actor", &"_pass_owned"]
## What the manager is never without.
const PARTS: Array[StringName] = [&"_room_grid", &"fronts"]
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
	if now == null:
		return "a projectile manager that is not the game's"
	var found: String = _sizes(state, now)
	for check: Callable in [_numbers, _rows, _members, _slots, _groups, _targets, _solids, _chains]:
		if found == "":
			found = check.call(state)
	return found


static func _sizes(state: Dictionary[StringName, Variant], now: Manager) -> String:
	var grows: Dictionary[StringName, bool] = {}
	for group: Array in GROWS:
		for name: StringName in group:
			grows[name] = true
			if state[name].size() != state[group[0]].size():
				return "%s is not as long as %s" % [name, group[0]]
	for name in PARTS:
		if state[name] == null:
			return "%s is missing" % name
	for name in LAZY:
		if state[name].size() != 0 and state[name].size() != Manager.ACTORS:
			return "%s has %d rows" % [name, state[name].size()]
	for name: StringName in state:
		if LAZY.has(name) or grows.has(name) or LISTS.has(name):
			continue
		var here: Variant = now.get(name)
		if AS_HERE.has(name) and state[name] != here:
			return "%s is %s, here %s" % [name, state[name], here]
		var size: int = StateForm.size_of(state[name])
		if size >= 0 and typeof(here) >= TYPE_ARRAY and size != here.size():
			return "%s has %d rows, here %d" % [name, size, here.size()]
	return ""


static func _numbers(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	var most: Dictionary[StringName, int] = {
		&"_high": cap, &"_count": cap, &"_resume": cap, &"_mark_stamp": STAMP_MOST, &"_threat_stamp": STAMP_MOST, &"_mem_step": STAMP_MOST,
		&"_hazard_live": state[&"_hazard_slot"].size(), &"_well_live": state[&"_well_on"].size(), &"_gate_live": state[&"_gate_on"].size(),
		&"_threat_over_count": state[&"_threat_over"].size(),
	}
	for name: StringName in most:
		if state[name] < 0 or state[name] > most[name]:
			return "%s is %d of %d" % [name, state[name], most[name]]
	if state[&"_ray_caster"] < -1 or state[&"_ray_caster"] >= cap or state[&"_event_slot"] < -1 or state[&"_event_slot"] >= cap:
		return "the ray's caster or the event's shot is no slot"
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


## Every slot's row.
static func _rows(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	for row: Array in [[&"_actor", -1, Manager.ACTORS - 1], [&"_group", 0, Manager.GROUPS - 1], [&"_caster_slot", Manager.CASTER_POINT, cap - 1], [&"_shield_order", 0, cap - 1]]:
		if not _within(state[row[0]], 0, cap, row[1], row[2]):
			return "%s is out of its table" % row[0]
	for name: StringName in [&"_pos", &"_prev", &"_untested", &"_vel"]:
		if not _near(state[name], cap):
			return "%s is out of the world" % name
	for name: StringName in [&"_radius", &"_radius0", &"_life", &"_speed", &"_growth"]:
		var row: PackedFloat32Array = state[name]
		for slot in cap:
			if not absf(row[slot]) <= FAR or (row[slot] < 0.0 and (name == &"_radius" or name == &"_radius0")):
				return "%s of shot %d is %f" % [name, slot, row[slot]]
	for entry: Array in [[&"_hazard_slot", state[&"_hazard_live"]], [&"_threat_over", state[&"_threat_over_count"]]]:
		if not _within(state[entry[0]], 0, entry[1], 0, cap - 1):
			return "%s names no slot" % entry[0]
	return ""


## The shots by behaviour (`ProjectileMoves._join`): each of `_members` is a live shot with that behaviour, once, and
## knows its place there; and every live shot is with each behaviour it has.
static func _members(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	var alive: PackedByteArray = state[&"_alive"]
	var kinds: PackedInt32Array = state[&"_kinds"]
	var members: PackedInt32Array = state[&"_members"]
	var member_at: PackedInt32Array = state[&"_member_at"]
	var counts: PackedInt32Array = state[&"_member_count"]
	for kind in counts.size():
		var with: int = 0
		for slot in cap:
			with += (kinds[slot] >> kind) & 1 if alive[slot] != 0 else 0
		if counts[kind] != with:
			return "behaviour %d has %d shots, not %d" % [kind, with, counts[kind]]
		for n in with:
			var slot: int = members[kind * cap + n]
			if slot < 0 or slot >= cap or alive[slot] == 0 or (kinds[slot] >> kind) & 1 == 0 or member_at[kind * cap + slot] != n:
				return "a behaviour's shot is none of its"
	return ""


## Every slot is a live shot's, in its budget's list once, or free, once.
static func _slots(state: Dictionary[StringName, Variant]) -> String:
	var cap: int = state[&"_cap"]
	var alive: PackedByteArray = state[&"_alive"]
	var free: PackedInt32Array = state[&"_free_slots"]
	var budget: PackedByteArray = state[&"_budget"]
	var next: PackedInt32Array = state[&"_own_next"]
	var prev: PackedInt32Array = state[&"_own_prev"]
	var live: int = state[&"_count"]
	if state[&"_free_count"] != cap - live or (live > 0) != (state[&"_high"] > 0):
		return "%d slots are free beside %d shots" % [state[&"_free_count"], live]
	for slot in range(state[&"_high"], cap):
		if alive[slot] != 0:
			return "a shot above the highest"
	var seen := PackedByteArray()
	seen.resize(cap)
	for n in cap - live:
		if free[n] < 0 or free[n] >= cap or alive[free[n]] != 0 or seen[free[n]] == 1:
			return "a free slot that is not"
		seen[free[n]] = 1
	for owner in state[&"_own_head"].size():
		var before: int = -1
		var count: int = 0
		var slot: int = state[&"_own_head"][owner]
		while slot != -1:
			if slot < 0 or slot >= cap or alive[slot] == 0 or seen[slot] == 1 or budget[slot] != owner or prev[slot] != before:
				return "a budget's list of shots is broken"
			seen[slot] = 1
			before = slot
			count += 1
			slot = next[slot]
		if state[&"_own_tail"][owner] != before or state[&"_owned"][owner] != count:
			return "a budget has %d shots, not %d" % [count, state[&"_owned"][owner]]
	return "a slot is neither free nor a budget's" if seen.has(0) else ""


## The live shots by group (`ProjectileManager._join_group`).
static func _groups(state: Dictionary[StringName, Variant]) -> String:
	var alive: PackedByteArray = state[&"_alive"]
	var group: PackedInt32Array = state[&"_group"]
	var counts := PackedInt32Array()
	counts.resize(Manager.GROUPS)
	var live: int = 0
	for slot in alive.size():
		if alive[slot] != 0:
			live += 1 if counts[group[slot]] == 0 else 0
			counts[group[slot]] += 1
	if counts != state[&"_group_count"] or live != state[&"_group_live"]:
		return "the groups are not the shots'"
	for n in live:
		var at: int = state[&"_groups"][n]
		if at < 0 or at >= Manager.GROUPS or counts[at] == 0 or state[&"_group_at"][at] != n:
			return "a group that is not live"
	return ""


## The shots that are walls: each a live one's, on cells of the grid the bounds make.
static func _solids(state: Dictionary[StringName, Variant]) -> String:
	var solids: Snapshot.Table = state[&"_solids"]
	var bounds: Rect2 = state[&"_bounds"]
	var cells: int = maxi(ceili(bounds.size.x / Manager.WALL_CELL), 1) * maxi(ceili(bounds.size.y / Manager.WALL_CELL), 1)
	var places: int = StateWalk.plan(Manager.Solid)[0].find(&"cells")
	for i in solids.keys.size():
		var slot: Variant = solids.keys[i]
		var solid: Snapshot.Obj = solids.values[i] as Snapshot.Obj
		if typeof(slot) != TYPE_INT or slot < 0 or slot >= state[&"_cap"] or state[&"_alive"][slot] == 0 or solid == null or solid.of != Manager.Solid:
			return "a wall that is no shot's"
		for cell: int in solid.values[places]:
			if cell < 0 or cell >= cells:
				return "a wall on no cell"
	return ""


static func _targets(state: Dictionary[StringName, Variant]) -> String:
	for name: StringName in [&"_target_pos", &"_target_offset", &"_target_half", &"_well_pos", &"_gate_pos"]:
		if not _near(state[name], state[name].size()):
			return "%s is out of the world" % name
	for name: StringName in [&"_target_radius", &"_well_core", &"_well_reach", &"_well_edge", &"_gate_radius"]:
		for size: float in state[name]:
			if not (size >= 0.0 and size <= FAR):
				return "%s is %f" % [name, size]
	# Rows as they were when the targets were last sorted: one gone since is passed over by whoever reads them.
	for name: StringName in [&"_over_rows", &"_world_rows"]:
		if not _within(state[name], 0, state[name].size(), 0, StateForm.MAX_SLOTS):
			return "%s names no target" % name
	return ""


## Every list kept as links from entry to entry: its links lead to entries, and no entry is in two lists, or twice in one.
static func _chains(state: Dictionary[StringName, Variant]) -> String:
	var free := PackedInt32Array([state[&"_mem_free"]])
	var moves := PackedInt32Array([state[&"_move_free"]])
	var cells: PackedInt32Array = (state[&"_threat_head"] as PackedInt32Array).slice(0, state[&"_threat_w"] * state[&"_threat_h"])
	for chain: Array in [[&"_mem_next", state[&"_mem_head"] + free], [&"_move_next", state[&"_move_head"] + moves], [&"_threat_next", cells]]:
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
