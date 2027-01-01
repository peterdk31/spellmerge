extends "res://tests/support/suite.gd"
## The Sendoff's slingshot and its room (kept staffs KS2, docs/milestones/kept-staffs.md): cover nothing breaks, no body
## caught under its stones; it stands by its kind (`RoomKind.prop`), whichever clearing hosts that.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const PropNames := preload("res://tests/content/props/prop_names.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SLING: PropBase = preload("res://content/props/sendoff_sling/sendoff_sling.tres")
const KIND: RoomKind = preload("res://content/room_kinds/send_home.tres")
const TRIAL: StringName = &"sendoff_trial"


func test_it_is_sound() -> void:
	var world: Fixture = Fixture.new(root)
	check_equal(SLING.problems(PropNames.known(world.registry)), PackedStringArray(), "its data")
	world.free_all()
	check_equal(SLING.look_problems(), PackedStringArray(), "its looks")
	check(SLING.invincible and not SLING.swallowable(), "nothing takes it down, nor a hole")
	check_equal(KIND.problems(), PackedStringArray(), "its room's kind")
	check_equal(KIND.prop, SLING.id, "which names it")
	check(not KIND.holds_fight(), "a room of no fight")


func test_every_place_with_a_spellmerger_can_host_it() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	var content: RunContent = registry.run_content()
	for biome: StringName in [&"crypt", &"graveyard", &"shore", &"gardens", &"castle"]:
		var hosts: Array[RoomBase] = content.templates_for(biome, content.host_kind(KIND.id))
		check(not hosts.is_empty(), "%s has a clearing for it" % biome)
		for room: RoomBase in hosts:
			# It stands at the room's middle: nothing of the room's own does, and nobody comes in there.
			var places: RoomPlaces = room.places()
			var ground := Rect2(SLING.ground_rect().position + places.size * 0.5, SLING.ground_rect().size).grow(6.0)
			for at in places.of_kind(PropBase):
				var prop := places.placed[at] as PropBase
				var own_ground := Rect2(prop.ground_rect().position + places.placed_at[at], prop.ground_rect().size)
				check(not prop.states.list[0].blocks or not ground.intersects(own_ground), "%s: clear of its %s" % [room.id, prop.id])
			for spawn: Vector2 in places.player_spawns:
				check(not ground.has_point(spawn), "%s: clear of who comes in at %s" % [room.id, spawn])


func test_it_stands_once_at_the_middle_of_its_room() -> void:
	var registry := root.get_node("Registry") as RegistryScript
	check((registry.get_resource(&"runs", TRIAL) as RunDefinition).trial, "a trial, from the developer menu")
	var flow := root.get_node("Flow") as FlowScript
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	root.get_node("PlayerInput").call(&"add_virtual_device", 0)
	EventBus.of(root).hub_requested.emit(0)
	flow.step(1.0 / 60.0)
	EventBus.of(root).apply_command(&"dev_run_requested", [0, TRIAL])
	for i in 900:
		if flow.mode == FlowScript.MODE_RUN and flow.state == FlowScript.State.RUNNING:
			break
		flow.step(1.0 / 60.0)
		await physics_frame
	check(flow.mode == FlowScript.MODE_RUN and flow.biome.map.room_kinds[0] == KIND.id, "in its room")
	var found: Array[Actor] = []
	for body: Node in flow.contents.bodies:
		if body is Actor and (body as Actor).prop == SLING:
			found.append(body as Actor)
	check_equal(found.size(), 1, "one stands")
	if not found.is_empty():
		var middle: Vector2 = flow.biome.room_rect(0).get_center()
		check(found[0].global_position.distance_to(middle) < 32.0, "at the middle: %s of %s" % [found[0].global_position, middle])
		var ground := Rect2(SLING.ground_rect().position + found[0].global_position, SLING.ground_rect().size)
		check(not ground.grow(6.0).has_point(flow.get_wizard(0).global_position), "who comes in stands clear of its stones")
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	root.get_node("PlayerInput").call(&"leave", 0)
	await commands_applied()
	root.get_node("Tick").call(&"begin_run")


## A key dropped in the room lies clear of its stones.
func test_a_key_keeps_off_it() -> void:
	var middle := Vector2(200, 200)
	var spot: Vector2 = SpecialPlaces.key_spot(null, middle, SpecialPlaces.taken_by(KIND, null, middle))
	check(not SLING.ground_rect().grow(8.0).has_point(spot - middle), "at %s" % (spot - middle))
