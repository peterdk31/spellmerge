extends RefCounted
## What the game's detached views hold, against the simulation as it is now (perf plan T4-11h,
## docs/milestones/perf-t4-11.md): asked at a drawn frame's start (before its passes), each view the
## frame will read is compared with what an attached view (or the simulation itself) answers at that
## moment. On one thread the copies were taken at the close and nothing of the simulation may change
## between the close and the frame, so every line here is a view copied too early (a write after the
## hand-over: the tree's changes, a listener of `ticked`, a node's `_physics_process` after the Tick's)
## or a member its copy misses. Each line is "view: member" and what differs; `differences` gives
## them for one frame.
##
## The views (`Tick.detach_views`): the actor table's (`ActorsView`, its arrays against the table's),
## each body's row (`BodyView`: every answer of the body's own `seen` against an attached row of the
## same body), the shots' (`ShotView`: its copied arrays and numbers against the manager's, and the
## manager's draw log, which the close empties), Combat's (`CombatView`), the room grid's
## (`RoomGridView`) and the spell runtime's (`SpellsView`: its arrays, and every typed view, wound
## row and staff animation against an attached view of the runtime's, member by member).

const ActorsScript := preload("res://core/actors/actors.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")

## The answers of a body's view row compared (no arguments; `foot_box_at` asked at the body's row).
const BODY_ANSWERS: Array[StringName] = [&"place_seen", &"is_down", &"is_downed", &"is_dying", &"is_spawning", &"spawn_share", &"is_falling", &"fall_share",
		&"is_airborne", &"air_height", &"is_moving", &"is_dashing", &"move_direction", &"foot_radius", &"foot_solid", &"hurt_radius", &"hurt_top",
		&"state_id", &"revive_progress", &"wall_radius", &"is_protected", &"protect_left", &"reach", &"aim_pivot", &"muzzle_position",
		&"is_telegraphing", &"telegraph_progress", &"winds_by", &"telegraph_staff", &"is_transitioning", &"is_possessed", &"possess_left", &"possess_seconds", &"possess_ramp",
		&"possess_bars", &"hovers", &"hover_left", &"hover_age", &"is_over_props", &"fade_shown", &"fade_glow", &"is_gone", &"is_empty"]
const BODY_MEMBERS: Array[StringName] = [&"aim", &"velocity", &"intent_move", &"size", &"spawn_style", &"health", &"max_health", &"staff_current", &"staff",
		&"mana", &"max_mana", &"phase"]
## Members of a view object never compared: its links to what it is the view of, its switch, and its
## back buffer (`SpellsView._back`, perf plan T4-11l: the next tick's, which no frame reads).
const LINKS: Array[StringName] = [&"_back", &"_table", &"_rt", &"_pm", &"_grid", &"_combat", &"_body", &"_of", &"detached", &"_beam_rows", &"_swing_rows",
		&"_pulse_rows", &"_portal_rows", &"_poses_seen", &"_profiles_at", &"_wound_tag", &"_wound_landing", &"_wound_pass", &"poses"]


## Every difference between the game's detached views under `root` and the simulation now, as lines.
static func differences(root: Window) -> PackedStringArray:
	var out := PackedStringArray()
	var table: ActorsScript = root.get_node_or_null(^"Actors") as ActorsScript
	var shots: ManagerScript = root.get_node_or_null(^"Projectiles") as ManagerScript
	var combat: CombatScript = root.get_node_or_null(^"Combat") as CombatScript
	var spells: SpellRuntime = root.get_node_or_null(^"Spells") as SpellRuntime
	if table != null:
		_actors(table, out)
	if shots != null:
		_shots(shots, out)
		_grid(shots.grid(), out)
	if combat != null:
		_combat(combat, out)
	if spells != null:
		_spells(spells, out)
	return out


## The node ids of the open ids of the game's detached actor table under `root` whose node is
## queued for deletion or freed already (empty: none): bodies freed after the close's hand-overs
## (the engine's flush of `queue_free`).
static func freed_after_close(root: Window) -> PackedInt64Array:
	var out := PackedInt64Array()
	var table: ActorsScript = root.get_node_or_null(^"Actors") as ActorsScript
	if table == null:
		return out
	var seen: ActorsView = table.view
	var ids := PackedInt32Array()
	var n: int = seen.open_ids(ids)
	for i in n:
		var node_id: int = seen.nodes()[ids[i]]
		if node_id == 0:
			continue
		var node: Node = instance_from_id(node_id) as Node if is_instance_id_valid(node_id) else null
		if node == null or node.is_queued_for_deletion():
			out.append(node_id)
	return out


static func _actors(table: ActorsScript, out: PackedStringArray) -> void:
	var seen: ActorsView = table.view
	for name: StringName in ActorsView.SIM:
		_same("ActorsView", name, seen.get(name), table.get(name), out)
	_same("ActorsView", &"_high", seen._high, table._high, out)
	_same("ActorsView", &"_count", seen._count, table._count, out)
	# Each body's row against an attached row of it, read now.
	var live := ActorsView.new(table)
	var ids := PackedInt32Array()
	var n: int = table.open_ids(ids)
	for i in n:
		var body: Actor = table.node_of(ids[i]) as Actor
		if body == null or body.seen == null:
			continue
		var now := BodyView.new(body)
		now.made()
		now.follow(live)
		for name: StringName in BODY_ANSWERS:
			_same("BodyView", name, body.seen.call(name), now.call(name), out)
		for name: StringName in BODY_MEMBERS:
			_same("BodyView", name, body.seen.get(name), now.get(name), out)
		var feet: Vector2 = table.places[ids[i]]
		_same("BodyView", &"foot_box_at", body.seen.foot_box_at(feet), now.foot_box_at(feet), out)


static func _shots(pm: ManagerScript, out: PackedStringArray) -> void:
	var view: ShotView = pm.shot_view
	# A shot's slots as far as one was ever written (`ShotView._slots`, perf plan T4-11i2): the
	# manager's to there, its zeros past it.
	_same("ShotView", &"_slots", view._slots, mini(pm._slots_used, pm._cap), out)
	for name: StringName in ShotView.SLOTS:
		var whole: Variant = pm.get(name)
		_same("ShotView", name, view.get(name), whole.slice(0, view._slots), out)
		var past: Variant = whole.slice(view._slots)
		var zeros: Variant = whole.slice(0, 0)
		zeros.resize(past.size())
		_same("ShotView", StringName("%s past the slots written" % name), past, zeros, out)
	for name: StringName in ShotView.WHOLE:
		_same("ShotView", name, view.get(name), pm.get(name), out)
	for name: StringName in [&"_high", &"sim_time", &"_last_delta", &"_group_live", &"_any_solid", &"_batch_total", &"_cap", &"_bounds"]:
		_same("ShotView", name, view.get(name), pm.get(name), out)
	_same("ShotView", &"_body_shaders", view._body_shaders, pm._body_shaders, out)
	_same("ShotView", &"_solids", view._solids.keys(), pm._solids.keys(), out)
	_same("ShotView", &"guarded_count", view.guarded_count(), pm._member_count[ManagerScript.B_SHIELD], out)
	for n in mini(view.guarded_count(), pm._member_count[ManagerScript.B_SHIELD]):
		_same("ShotView", &"guarded_slot", view.guarded_slot(n), pm.guarded_slot(n), out)
	if pm.draw_log.rows > 0:
		out.append("ShotView: draw_log: %d rows told the drawing after the close" % pm.draw_log.rows)


static func _grid(grid: RoomGrid, out: PackedStringArray) -> void:
	var view: RoomGridView = grid.view
	_same("RoomGridView", &"_sealed", view._sealed, grid._sealed, out)
	_same("RoomGridView", &"_asleep", view._asleep, grid._asleep, out)
	_same("RoomGridView", &"_shut", view._shut.keys(), grid._shut_cells.keys(), out)


static func _combat(combat: CombatScript, out: PackedStringArray) -> void:
	var view: CombatView = combat.view
	for name: StringName in [&"_body", &"_node_id", &"_status_left", &"_health"]:
		_same("CombatView", name, view.get(name), combat.get(name), out)
	_same("CombatView", &"_row_by_node", view._row_by_node, combat._row_by_node, out)
	# The stagger meters' rows (perf plan T4-11l: what a trade of the back view swaps too).
	for pair: Array in [[&"_stagger_fill", &"_fill"], [&"_stagger_toward", &"_toward"], [&"_stagger_mark", &"_mark"], [&"_stagger_whole", &"_whole"], [&"_stagger_dazed", &"_dazed_left"], [&"_stagger_flags", &"_flags"]]:
		_same("CombatView", pair[0], view.get(pair[0]), combat.stagger.get(pair[1]), out)


static func _spells(rt: SpellRuntime, out: PackedStringArray) -> void:
	var view: SpellsView = rt.view
	for name: StringName in SpellsView.SIM:
		_same("SpellsView", name, view.get(name), rt.get(name), out)
	_same("SpellsView", &"_move_goal", view._move_goal, rt._moves.move_goal, out)
	# A view of the runtime detached now: its typed views, wound rows and staff animations.
	var now := SpellsView.new(rt)
	now.detach()
	_objects("SpellsView", view, now, out, 0)
	# The staff animations: what the copy takes (`StaffPosesSeen`); the rest is the frame's own
	# (the looks pass's scratch and its rows).
	for name: StringName in StaffPosesSeen.PACKED + StaffPosesSeen.SHARED + [&"clock", &"aims"]:
		_same("SpellsView.poses", name, view.poses.get(name), now.poses.get(name), out)
	# The wound rows' lists only grow: their first `_wound` rows.
	for row in mini(view._wound, now._wound):
		_same("SpellsView", &"_wound_tag", view._wound_tag[row], now._wound_tag[row], out)
		_same("SpellsView", &"_wound_landing", view._wound_landing[row], now._wound_landing[row], out)
		_same("SpellsView", &"_wound_pass", view._wound_pass[row], now._wound_pass[row], out)


## `a` and `b`, two objects of a view's, member by member (their script members both have; LINKS
## left out), objects inside them to `depth` 3.
static func _objects(at: String, a: Object, b: Object, out: PackedStringArray, depth: int) -> void:
	var names: Dictionary[StringName, bool] = {}
	for property: Dictionary in b.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			names[StringName(property["name"])] = true
	for property: Dictionary in a.get_property_list():
		var name := StringName(property["name"])
		if not (int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE) or not names.has(name) or LINKS.has(name):
			continue
		var x: Variant = a.get(name)
		var y: Variant = b.get(name)
		if x is Object and y is Object and x != null and y != null and not (x is Node) and not (x is Resource) and depth < 3:
			_objects("%s.%s" % [at, name], x, y, out, depth + 1)
		elif depth > 0 and typeof(x) >= TYPE_ARRAY and typeof(x) == typeof(y):
			# A typed view's columns only grow (`hold`): the rows the view made now, as long as the
			# view made now has them; past its count a row is left as it was. A swing view's columns
			# are one entry a row, so its live rows are its count's (`rows`, compared by itself).
			var rows: int = mini(x.size(), y.size())
			if b is SwingView:
				rows = mini(rows, (b as SwingView).rows)
			_same(at, name, x.slice(0, rows), y.slice(0, rows), out)
		else:
			_same(at, name, x, y, out)


## A line to `out` when `held` (the view's) is not `now` (the simulation's); the same bits are the
## same (a NaN is its own).
static func _same(view: String, member: StringName, held: Variant, now: Variant, out: PackedStringArray) -> void:
	if _equal(held, now):
		return
	out.append("%s: %s: %s, now %s" % [view, member, _short(held), _short(now)])


static func _equal(a: Variant, b: Variant) -> bool:
	if typeof(a) != typeof(b):
		return false
	match typeof(a):
		TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY, TYPE_CALLABLE, TYPE_SIGNAL:
			return a == b
	return var_to_bytes(a) == var_to_bytes(b)


static func _short(value: Variant) -> String:
	var text: String = str(value)
	return text if text.length() <= 120 else text.substr(0, 117) + "..."
