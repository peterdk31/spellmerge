extends "res://tests/support/suite.gd"
## The Bound Three (the owner, 2026-12-08 and 2026-12-09: the crypt's first mini boss, "emphasizing
## the whole staff theme"): three old staffs lashed at the hilt, their heads its three faces, each its
## own element and spell, taking turns; at half health the binding snaps and the three fly apart, each
## fighting alone, and the room ends when all three fall. Its data and the free staffs' are sound and
## found by the registry; it is a mini boss of the crypt from a depth on; every staff casts, wastes no
## card and winds up with a cue of its own (never a hit without warning); each head's element shows in
## its cards and its free staff; its body is layered; its music goes on through the snap; and on the
## real autoloads, in a lair of its own, it snaps into its three as its transition ends, each rising
## protected, its payoff told once as the last falls and the room cleared only then.
##
## This test is the Bound Three's own: deleting its folder deletes it (decision 28).
const SpellsScript := preload("res://core/spells/spells.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const BOUND: EnemyBase = preload("res://content/bosses/bound_three/bound_three.tres")
const FLARE: EnemyBase = preload("res://content/bosses/bound_three/flare_staff/flare_staff.tres")
const RIME: EnemyBase = preload("res://content/bosses/bound_three/rime_staff/rime_staff.tres")
const CAIRN: EnemyBase = preload("res://content/bosses/bound_three/cairn_staff/cairn_staff.tres")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## A copy of it fighting in a biome of its own, so a pinned run of one room stands it.
const COPY_ID: StringName = &"test_bound_three_copy"
const LAIR: StringName = &"test_bound_three_lair"


func _free() -> Array[EnemyBase]:
	return [FLARE, RIME, CAIRN] as Array[EnemyBase]


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	return spells


func _all_staffs() -> Array[StaffCards]:
	var entries: Array[StaffCards] = BOUND.staffs.duplicate()
	for data: EnemyBase in _free():
		entries.append_array(data.staffs)
	return entries


func test_it_is_sound() -> void:
	check_equal(BOUND.problems(), PackedStringArray(), "its data")
	check_equal(BOUND.id, &"bound_three", "its id is its folder's")
	check(BOUND.boss and BOUND.stagger == &"mini_boss", "a mini boss: a boss's bar and a mini boss's stagger")
	check_equal(BOUND.shown_name(), "The Bound Three", "its name")
	check(BOUND.boss_intro == null and BOUND.health_per_player > 0.0, "no intro; more players face more of it")
	var registry: Node = root.get_node("Registry")
	check(registry.call("get_resource", &"bosses", &"bound_three") == BOUND, "the registry finds it under bosses")
	check(BOUND.fights_in(&"crypt", BOUND.min_depth) and BOUND.min_depth <= 2, "the crypt's, from depth %d" % BOUND.min_depth)
	for data: EnemyBase in _free():
		check_equal(data.problems(), PackedStringArray(), "%s's data" % data.id)
		check(registry.call("get_resource", &"bosses", data.id) == data, "%s found in its folder" % data.id)
		check(not data.boss and data.biomes.is_empty(), "%s is no boss and stands in no run by itself" % data.id)
		check(data.shows_bar, "%s shows a bar of its own" % data.id)


func test_its_lore_is_one_short_line() -> void:
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		check(data.lore != "", "%s has its line of lore" % data.id)
		check_equal(StoryValidator.check_lore(data.resource_path, data.lore, data.boss).size(), 0, "%s: within the story's rules" % data.id)


func test_every_staff_casts_and_wastes_no_card() -> void:
	var spells: SpellsScript = _spells()
	var registry: Node = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check_equal(SpellValidator.check_staff(entry.staff).size(), 0, "%s: the staff is valid" % name)
		for id: StringName in entry.cards:
			check(registry.call("get_resource", &"spells", id) is SpellComponent, "%s: %s is a card" % [name, id])
		var view: Dictionary = spells.staff_view(entry.cards, entry.staff)
		check(not bool(view.get("empty", true)), "%s casts" % name)
		check_equal(view.get("wasted"), {}, "%s wastes no card (slot: wasted)" % name)


func test_every_move_is_telegraphed() -> void:
	var registry: Node = root.get_node("Registry")
	for entry: StaffCards in _all_staffs():
		var name: String = entry.staff.display_name
		check(entry.staff.wind_up >= 0.7, "%s winds up long enough to read (%s s)" % [name, entry.staff.wind_up])
		check(registry.call("get_resource", &"cues", entry.staff.wind_cue) is CueBase, "%s: its wind-up cue '%s'" % [name, entry.staff.wind_cue])
	for data: EnemyBase in [BOUND, FLARE, RIME, CAIRN]:
		for entry: StaffCards in data.staffs:
			check(data.profile.aim_lock >= entry.staff.wind_up, "%s: its aim locks as %s winds up: it goes where it showed" % [data.id, entry.staff.display_name])
			if entry.staff.cast_cue != &"":
				check(registry.call("get_resource", &"cues", entry.staff.cast_cue) is CueBase, "%s: its cast cue '%s'" % [entry.staff.display_name, entry.staff.cast_cue])
		check(registry.call("get_sound", data.death_sound) != null, "%s: its death sound '%s' is made" % [data.id, data.death_sound])
	check(registry.call("get_resource", &"cues", BOUND.phases[0].look.cue) is CueBase, "its strain's cue")
	check(registry.call("get_sound", BOUND.phases[0].burst_sound) != null, "its snap's sound is made")


## A head each, its own element and spell, and its free staff casting that same spell alone.
func test_each_head_is_its_own_element_and_spell() -> void:
	check_equal(BOUND.staffs.size(), 3, "three heads, three staffs: they take turns")
	check(BOUND.staffs[0].cards.has(&"fire") and BOUND.staffs[0].cards.has(&"triple"), "the Flare head: a volley of fire")
	check(BOUND.staffs[1].cards.has(&"frost") and BOUND.staffs[1].cards.has(&"skyfall"), "the Rime head: a lobbed frost, falling where its mark shows")
	check(BOUND.staffs[2].cards.has(&"slam"), "the Cairn head: a slam of stone")
	check(FLARE.staffs[0].cards.has(&"fire"), "the Flare Staff alone: fire")
	check(RIME.staffs[0].cards.has(&"frost") and RIME.staffs[0].cards.has(&"skyfall"), "the Rime Staff alone: a frost lob")
	check(CAIRN.staffs[0].cards.has(&"slam"), "the Cairn Staff alone: a slam")
	for data: EnemyBase in _free():
		check(data.move_speed > BOUND.move_speed, "%s is faster free" % data.id)
	check(FLARE.staffs[0].cards.count(&"bolt") < BOUND.staffs[0].cards.count(&"bolt"), "the free Flare throws two embers, not three")
	for data: EnemyBase in _free():
		check(data.max_health < BOUND.max_health * 0.25, "%s is weaker free (%s health)" % [data.id, data.max_health])


func test_the_binding_snaps_at_half_health() -> void:
	check_equal(BOUND.phases.size(), 1, "one phase: the snap")
	var snap: EnemyPhase = BOUND.phases[0]
	check(is_equal_approx(snap.health_below, 0.5), "at half health")
	check(snap.bursts and snap.transition >= 1.0, "it snaps after a protected strain of %s s" % snap.transition)
	check(snap.look != null and snap.look.cue != &"" and snap.look.motes != null, "it strains with a cue and splinters")
	check(snap.burst_sound != &"" and snap.burst_sound != BOUND.death_sound, "its snap sounds its own; its death sound waits for the last staff")
	var enemies: Array[StringName] = []
	for entry: EnemyAdds in snap.adds:
		check(entry.stays and entry.burst_for(1) == 1 and entry.burst_for(4) == 1, "one of each, staying, for any number of players")
		enemies.append(entry.enemy)
	check_equal(enemies, [&"flare_staff", &"rime_staff", &"cairn_staff"] as Array[StringName], "the three staffs fly apart")
	var total: float = 0.0
	for data: EnemyBase in _free():
		total += data.max_health
	check(total <= BOUND.max_health * 0.5 + 1.0, "together no more than its other half")


func test_its_music_goes_on_through_the_snap() -> void:
	var registry: Node = root.get_node("Registry")
	check(BOUND.music != null and BOUND.music.problems("bound_three").is_empty(), "a track of its own")
	for layer: StringName in BOUND.music.layers:
		check(registry.call("get_sound", layer) != null, "its layer '%s' is made" % layer)
	check_equal(BOUND.phases[0].intensity, 2, "its snap raises the music")
	for data: EnemyBase in _free():
		check(data.music == BOUND.music and data.music_from == 2, "%s wears the same track from where the snap left it" % data.id)


func test_its_layered_body_reads_as_three_staffs() -> void:
	var body: Node = BOUND.scene.instantiate()
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(body.get_node("Sprite"), parts)
	var names: Array[StringName] = []
	for part: BodyPart in parts:
		names.append(part.name)
		check(part.texture != null and part.texture.resource_path.contains("@2x"), "%s is drawn at 2x detail" % part.name)
		check(part.fling > 0.0, "%s flies apart on its death" % part.name)
	check_equal(names, [&"Foot", &"StaffLeft", &"FlareEyes", &"StaffRight", &"RimeEyes", &"StaffMiddle", &"Binding"] as Array[StringName], "its parts")
	check_equal(parts.filter(func(part: BodyPart) -> bool: return part.carries_face).size(), 1, "one head carries the live face")
	body.free()
	# Each free staff its own art: its head and a shaft, the very staff it was in the binding.
	for data: EnemyBase in _free():
		var free: Node = data.scene.instantiate()
		var staff := free.get_node("Sprite/Staff") as BodyPart
		check(staff != null and staff.texture.resource_path.begins_with("res://content/bosses/bound_three/%s/" % data.id), "%s: its own staff art" % data.id)
		free.free()


## On the real autoloads: it alone in a lair of its own; under half health it strains, protected,
## then snaps into its three free staffs, which rise round it (spawning: nothing hits them yet); its
## payoff is told once, as the last falls, and the room is cleared only then.
func test_it_snaps_into_three_and_the_room_ends_when_all_fall() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var events: EventBus = EventBus.of(root)
	var combat: Node = root.get_node("Combat")
	var registry: Node = root.get_node("Registry")
	var copy: EnemyBase = BOUND.duplicate() as EnemyBase
	copy.id = COPY_ID
	copy.biomes = [LAIR] as Array[StringName]
	copy.min_depth = 0
	registry.call("add", &"bosses", copy)
	var was_run: StringName = flow.run_id_to_play
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	flow.run_id_to_play = PinnedRun.pin(registry, ARENA, LAIR, RoomKind.FILL_MINI_BOSS)
	var cleared: Array[int] = [0]
	var on_cleared: Callable = func(_room: StringName, _number: int) -> void: cleared[0] += 1
	events.connect("room_cleared", on_cleared)
	var paid: Array = []
	var on_paid: Callable = func(_actor: int, data: EnemyBase, _killer: int, _position: Vector2) -> void: paid.append(data)
	events.burst_paid.connect(on_paid)
	input.add_virtual_device(0)
	events.emit_signal("play_requested", 0)
	Spawning.land(flow)
	var bound: Actor = null
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data == copy:
			bound = enemy as Actor
	check(bound != null, "it stands")
	if bound != null:
		combat.call("hit", -1, bound, bound.health.max_health * 0.55)
		bound.phases.step(0.01)
		check_equal(bound.phases.current, 0, "under half health the binding strains")
		check(bound.health.is_protected(), "protected while it strains")
		check_equal(flow.enemies_left(), 1, "nothing yet")
		for i in 100:
			if not is_instance_valid(bound) or bound.is_dying():
				break
			bound.phases.step(0.05)
		check(not is_instance_valid(bound) or bound.is_dying(), "it snaps as its transition ends")
		var free: Array[Actor] = []
		var ids: Array[StringName] = []
		for enemy: Node in flow._enemies:
			var body := enemy as Actor
			if body.data != copy:
				free.append(body)
				ids.append(body.data.id)
		ids.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
		check_equal(ids, [&"cairn_staff", &"flare_staff", &"rime_staff"] as Array[StringName], "its three staffs, one of each")
		check(free.all(func(body: Actor) -> bool: return body.is_spawning()), "each rising: nothing hits it while it comes")
		Spawning.land(flow)
		flow.step(0.01)
		check_equal(flow.enemies_left(), 3, "they fight on as the room's own")
		for at in free.size():
			check_equal(cleared[0], 0, "not cleared with %d down" % at)
			check(paid.is_empty(), "no payoff with %d down" % at)
			combat.call("hit", -1, free[at], 10000.0)
			flow.step(0.01)
		check_equal(cleared[0], 1, "cleared once the third falls")
		check_equal(paid, [copy], "its payoff (coins, stop, death sound) told once, as the last falls")
	events.disconnect("room_cleared", on_cleared)
	events.burst_paid.disconnect(on_paid)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	registry.call("remove", &"bosses", COPY_ID)
	input.leave(0)
	await commands_applied()
