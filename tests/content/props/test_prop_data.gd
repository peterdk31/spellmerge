extends "res://tests/support/suite.gd"
## Every prop (props W6, docs/milestones/props.md): its data is sound (`PropBase.problems`, with the
## names the game knows), its staffs pass the spell validator, a body of it can be made from the
## shared scene, and every cast its triggers make it can pay from a full pool (a still prop's pools
## never refill). Found by folder (`content/props/<id>/<id>.tres`), so a new prop is checked too; the
## test exploding barrel (tests/gameplay/actor/fixtures) stands in for the casts until the first props (W9).
const MoteKinds := preload("res://tests/content/mote_kinds.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const SCENE: PackedScene = preload("res://content/props/base/prop.tscn")

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func _props() -> Array[PropBase]:
	var found: Array[PropBase] = []
	for item: Variant in _world.registry.call("get_all", "props"):
		if item is PropBase:
			found.append(item as PropBase)
	return found


func test_every_prop_is_sound() -> void:
	var known: Dictionary = PropNames.known(_world.registry)
	for data in _props():
		check_equal(data.problems(known), PackedStringArray(), "%s: its data is sound" % data.id)
		for entry: StaffCards in data.staffs:
			check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: its staff is valid" % data.id)


## Every prop's look loads (props W7): each state has one (`PropBase.problems` names one missing),
## every layer's picture is there, its motes are a kind content/motes has (as every source in a
## scene, tests/content/test_mote_sources.gd), and a mask has lit pixels to give off from.
func test_every_props_look_loads_and_its_masks_are_not_empty() -> void:
	var all: Array[PropBase] = _props()
	for data in all:
		check_equal(data.look_problems(), PackedStringArray(), "%s: its looks are sound" % data.id)
		for look in data.looks:
			for i in look.layers.size():
				var layer: PropLayer = look.layers[i]
				for source in layer.motes:
					check_equal(MoteKinds.problems(source.kind, "%s: %s, layer %d" % [data.id, look.state_id, i]), PackedStringArray(), "%s: its motes are a kind content/motes has" % data.id)
					if source.from == MoteSource.From.MASK:
						check(not ArtPixels.pixels_of(layer.texture).is_empty(), "%s: the mask of %s's layer %d has lit pixels" % [data.id, look.state_id, i])


func test_the_shared_body_has_every_part_a_prop_needs() -> void:
	for data in _props():
		check(data.scene == SCENE, "%s stands on the shared body" % data.id)
	var body: Actor = SCENE.instantiate() as Actor
	var kinds: Array[String] = []
	for child in body.get_children():
		for kind: Script in [Health, Hurtbox, Footprint, Caster, PropStateTriggers, ActorController, Mover]:
			if is_instance_of(child, kind):
				kinds.append(kind.get_global_name())
	check_equal(kinds, ["Health", "Hurtbox", "Footprint", "Caster", "PropStateTriggers"] as Array[String], "health, a hurt shape, ground, staffs and state triggers; no controller, no Mover")
	check_equal(body.idle_team, Fixture.ActorsScript.TEAM_WORLD, "the world's")
	check(body.get_node_or_null("Sprite") is Sprite2D, "a Sprite for its looks' first layer (a hit flashes it)")
	check(body.get_node_or_null("PropLook") is PropLook, "its look")
	body.free()


func test_every_cast_a_prop_reacts_with_is_paid_from_a_full_pool() -> void:
	var all: Array[PropBase] = _props()
	for data in all:
		var body: Actor = _world.add(PropBody.make(data), Vector2.ZERO)
		for state in data.states.list:
			for row in state.triggers:
				if row.cast <= 0:
					continue
				var at: int = row.cast - 1
				check(body.caster.has_staff(at), "%s: %s casts staff %d, which it holds built" % [data.id, state.state_id, row.cast])
				var cost: float = body.caster.next_cast_mana(at)
				check(cost >= 0.0 and cost <= body.caster.max_mana_of(at), "%s: staff %d costs %s of its %s" % [data.id, row.cast, cost, body.caster.max_mana_of(at)])


## What a prop is to the game's rules (props W8c, `PropBase.role`): a role is one the rules read
## (`HubRules`), and a prop of a role has what those rules need: a `run_start` stone the states `lit`
## and `unlit` and an area to stand on, a `guide` (the Runekeeper, hub
## awakening HA2) is talked to from round it, not stood on; an `armory_stand` (run loop RL8) an area, as the `staff_rack` (kept staffs KS4); a `run_switch` (chamber runs CH1c) is hit, not stood on; a `lodging` (`CupLodger`) is lived in, not stood on; one that starts with `ROLE_WAKES` is for adds to wake and needs
## nothing. A prop with no role stands in the hub's
## yard. (The row run's `room_exit` and the lectern's `start_lectern` went with CB8.)
func test_every_props_role_is_kept() -> void:
	var roles: Array[StringName] = [HubRules.ROLE_RUN_START, PropBase.ROLE_GUIDE, Armory.ROLE_STAND, StaffRack.ROLE, RunSwitch.ROLE, LodgerBase.HOME_ROLE]
	for data in _props():
		if data.role == &"" or String(data.role).begins_with(PropBase.ROLE_WAKES):
			continue
		check(roles.has(data.role), "%s: its role '%s' is one the rules read (%s)" % [data.id, data.role, roles])
		if data.role not in [PropBase.ROLE_GUIDE, RunSwitch.ROLE, LodgerBase.HOME_ROLE]:
			check(data.area_rect().has_area(), "%s: a %s has an area to stand on" % [data.id, data.role])
		if data.role == HubRules.ROLE_RUN_START:
			for state: StringName in [HubRules.LIT, HubRules.UNLIT]:
				check(data.states.state_at(state) >= 0, "%s: a run_start has the state %s" % [data.id, state])

