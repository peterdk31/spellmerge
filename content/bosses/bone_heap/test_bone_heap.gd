extends "res://tests/support/suite.gd"
## The Bone Heap (the owner, 2026-12-08: the crypt's first mini boss): a hulking heap of bones that
## hurls skulls and slams the ground, and at half health bursts into three smaller heaps, the Bone
## Piles, that must all fall. Its data and its pieces' are sound and found by the registry; it is a
## mini boss of the crypt from a depth on; every staff casts and wastes no card, and every move winds
## up with a cue of its own (never a hit without warning); its body is layered, with a face of its
## own; and on the real autoloads, in a room of its own, it bursts into three as its transition ends,
## each rising protected, and the room is cleared only once all three are down.
##
## This test is the heap's own: deleting its folder deletes it (decision 28).
const SpellsScript := preload("res://core/spells/spells.gd")
const FlowScript := preload("res://gameplay/flow/flow.gd")
const PinnedRun := preload("res://bench/pinned_run.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const HEAP: EnemyBase = preload("res://content/bosses/bone_heap/bone_heap.tres")
const PILE: EnemyBase = preload("res://content/bosses/bone_heap/bone_heap_small/bone_heap_small.tres")
const ARENA: RoomBase = preload("res://content/rooms/crypt/arena_01.tres")
## A copy of the heap fighting in a biome of its own, so a pinned run of one room stands it.
const COPY_ID: StringName = &"test_bone_heap_copy"
const LAIR: StringName = &"test_bone_heap_lair"


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = root.get_node("Registry")
	return spells


func _all_staffs() -> Array[StaffCards]:
	var entries: Array[StaffCards] = HEAP.staffs.duplicate()
	entries.append_array(PILE.staffs)
	return entries


func test_it_is_sound() -> void:
	check_equal(HEAP.problems(), PackedStringArray(), "its data")
	check_equal(PILE.problems(), PackedStringArray(), "its pieces' data")
	check_equal(HEAP.id, &"bone_heap", "its id is its folder's")
	check(HEAP.boss and HEAP.stagger == &"mini_boss", "a mini boss: a boss's bar and a mini boss's stagger")
	check_equal(HEAP.shown_name(), "The Bone Heap", "its name")
	var registry: Node = root.get_node("Registry")
	check(registry.call("get_resource", &"bosses", &"bone_heap") == HEAP, "the registry finds it under bosses")
	check(registry.call("get_resource", &"bosses", &"bone_heap_small") == PILE, "and its pieces in its folder")
	check(HEAP.fights_in(&"crypt", HEAP.min_depth) and not HEAP.fights_in(&"crypt", 0), "the crypt's, deeper than its first rooms (depth %d)" % HEAP.min_depth)
	check(not PILE.boss and PILE.biomes.is_empty(), "its pieces are no boss and stand in no run by themselves")


func test_its_lore_is_one_short_line() -> void:
	for data: EnemyBase in [HEAP, PILE]:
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
	check(HEAP.profile.aim_lock >= HEAP.staffs[0].staff.wind_up, "its aim locks as a wind-up starts: a throw goes where it showed")
	check(HEAP.staffs[0].cards.has(&"triple") and HEAP.staffs[0].cards.count(&"bolt") == 3, "the skull volley: three heavy skulls")
	check(HEAP.staffs[1].cards.has(&"slam"), "the ground slam")
	check(HEAP.staffs[2].cards.has(&"skyfall"), "the lobbed skull, falling where its mark shows")


func test_the_burst_at_half_health() -> void:
	check_equal(HEAP.phases.size(), 1, "one phase: the burst")
	var burst: EnemyPhase = HEAP.phases[0]
	check(is_equal_approx(burst.health_below, 0.5), "at half health")
	check(burst.bursts and burst.transition >= 1.0, "it bursts after a protected shudder of %s s" % burst.transition)
	check(burst.look != null and burst.look.cue != &"" and burst.look.face_row == 1, "it cracks with a cue and its burst's eyes")
	check_equal(burst.adds.size(), 1, "one entry")
	var pieces: EnemyAdds = burst.adds[0]
	check(pieces.enemy == &"bone_heap_small" and pieces.stays, "Bone Piles that stay")
	check_equal([pieces.burst_for(1), pieces.burst_for(4)], [3, 3], "three, for any number of players")
	check(PILE.shows_bar and not PILE.boss, "each pile shows a bar of its own, as no boss")
	check(burst.burst_sound != &"" and burst.burst_sound != HEAP.death_sound, "its burst crumbles with a sound of its own; its death sound waits for the last pile")
	check(PILE.move_speed > HEAP.move_speed, "the piles are faster")
	check(PILE.max_health < HEAP.max_health * 0.5 / 3.0 + 1.0, "and weaker, together no more than its other half")
	check(PILE.staffs[0].cards.count(&"bolt") < HEAP.staffs[0].cards.count(&"bolt"), "their skull throws weaker")
	check_equal(PILE.staffs[1].cards, [&"slam"] as Array[StringName], "their slam small")


## Its own track (the owner, 2026-12-08): a tense layer while it stands, a second over it from its
## burst on, and its Bone Piles wear the same track from there (`music_from`), so the music goes on.
func test_its_music_goes_on_through_the_burst() -> void:
	var registry: Node = root.get_node("Registry")
	check(HEAP.music != null and HEAP.music.problems("bone_heap").is_empty(), "a track of its own")
	check_equal(HEAP.music.layers.size(), 2, "two layers")
	for layer: StringName in HEAP.music.layers:
		check(registry.call("get_sound", layer) != null, "its layer '%s' is made" % layer)
	check(HEAP.music.stacked, "stacked: the burst plays over the first layer")
	check_equal(HEAP.phases[0].intensity, 2, "its burst raises the music")
	check(PILE.music == HEAP.music, "the piles wear the same track")
	check_equal(PILE.music_from, HEAP.phases[0].intensity, "from where the burst left it")


func test_its_layered_body_and_face() -> void:
	var body: Node = HEAP.scene.instantiate()
	var sprite: Node = body.get_node("Sprite")
	var parts: Array[BodyPart] = []
	BodyPart.parts_of(sprite, parts)
	var names: Array[StringName] = []
	for part: BodyPart in parts:
		names.append(part.name)
		check(part.texture != null and part.texture.resource_path.contains("@2x"), "%s is drawn at 2x detail" % part.name)
		check(part.fling > 0.0, "%s flies apart on its death" % part.name)
	check_equal(names, [&"Pile", &"Mound", &"Skull", &"ArmLeft", &"ArmRight", &"Rattle"] as Array[StringName], "its parts")
	var carriers: int = parts.filter(func(part: BodyPart) -> bool: return part.carries_face).size()
	check_equal(carriers, 1, "one part carries the face: its skull")
	var face := body.get_node("Face") as Face
	check(face.art != null and face.art.problems().is_empty(), "a face of its own that can be drawn")
	body.free()


## On the real autoloads: the heap alone in a room of its own; under half health it shudders,
## protected, then bursts into three Bone Piles that rise round it (spawning: nothing hits them
## yet), and the room is cleared only after the third falls.
func test_it_bursts_into_three_and_the_room_ends_when_all_fall() -> void:
	var flow := root.get_node("Flow") as FlowScript
	var input: Node = root.get_node("PlayerInput")
	var events: EventBus = EventBus.of(root)
	var combat: Node = root.get_node("Combat")
	var registry: Node = root.get_node("Registry")
	var copy: EnemyBase = HEAP.duplicate() as EnemyBase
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
	var heap: Actor = null
	for enemy: Node in flow._enemies:
		if (enemy as Actor).data == copy:
			heap = enemy as Actor
	check(heap != null, "the heap stands")
	if heap != null:
		combat.call("hit", -1, heap, heap.health.max_health * 0.55)
		heap.phases.step(0.01)
		check_equal(heap.phases.current, 0, "under half health its burst begins")
		check(heap.health.is_protected(), "protected while it shudders")
		check_equal(flow.enemies_left(), 1, "nothing yet")
		for i in 100:
			if not is_instance_valid(heap) or heap.is_dying():
				break
			heap.phases.step(0.05)
		check(not is_instance_valid(heap) or heap.is_dying(), "it bursts as its transition ends")
		var piles: Array[Actor] = []
		for enemy: Node in flow._enemies:
			if (enemy as Actor).data == PILE:
				piles.append(enemy as Actor)
		check_equal(piles.size(), 3, "three Bone Piles")
		check(piles.all(func(pile: Actor) -> bool: return pile.is_spawning()), "each rising: nothing hits it while it comes")
		Spawning.land(flow)
		flow.step(0.01)
		check_equal(flow.enemies_left(), 3, "they fight on as the room's own")
		for at in piles.size():
			check_equal(cleared[0], 0, "not cleared with %d down" % at)
			combat.call("hit", -1, piles[at], 10000.0)
			flow.step(0.01)
		check_equal(cleared[0], 1, "cleared once the third falls")
		check_equal(paid, [copy], "and its payoff (coins, stop, death sound) told once, as the last falls")
		check(piles.all(func(pile: Actor) -> bool: return not is_instance_valid(pile) or pile.data.has_bar()), "each pile showed a bar of its own")
	events.disconnect("room_cleared", on_cleared)
	events.burst_paid.disconnect(on_paid)
	flow.stop_run()
	flow.world_parent = null
	flow.run_id_to_play = was_run
	registry.call("remove", &"bosses", COPY_ID)
	input.leave(0)
	await commands_applied()
