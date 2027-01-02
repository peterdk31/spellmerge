extends "res://tests/support/suite.gd"
## Every place's mini boss pays in play (the owner, 2027-01-02: "The mini boss always drops some"), on the real
## autoloads: in a chamber run each one, felled in its own room, lays its pile of Runedust on ground a wizard can
## stand on, clear of the walls, the chest and every door, and it is the wizard's who walks over it.
# unit-test-heavy
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const HandMade := preload("res://tests/support/hand_made_chambers.gd")
const Spawning := preload("res://tests/support/spawning.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const DT: float = 1.0 / 60.0
const MINI: int = 1
const AFTER: int = 2
## Each place's mini boss and the room it lives in.
const LAIRS: Dictionary[StringName, StringName] = {
	&"bound_three": &"crypt_lair", &"spade": &"grave_dug", &"fishing_rod": &"shore_snags", &"rake": &"rake_lawn", &"snuffer": &"castle_round",
}

var flow: FlowScript
var events: EventBus
var tick: TickScript
var input: Node
var registry: Node
var _taken: Array[int] = []
var _laid: Array[int] = []


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	_taken.clear()
	_laid.clear()
	events.dust_taken.connect(_on_taken)
	events.dust_pile_changed.connect(_on_pile)
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)


func after_each() -> void:
	events.dust_taken.disconnect(_on_taken)
	events.dust_pile_changed.disconnect(_on_pile)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	input.call(&"leave", 0)
	tick.begin_run()


func _on_taken(_seat: int, amount: int) -> void:
	_taken.append(amount)


func _on_pile(_pile: int, _at: Vector2, amount: int, lying: bool) -> void:
	if lying:
		_laid.append(amount)


func test_every_lair_is_listed() -> void:
	for item: Resource in registry.call(&"get_all", &"bosses"):
		var foe := item as EnemyBase
		if foe != null and foe.is_mini_boss():
			check(LAIRS.has(foe.id), "%s has its room in LAIRS" % foe.id)


func test_the_vaults_mini_boss_pays() -> void:
	_meet(&"bound_three")


func test_the_graveyards_mini_boss_pays() -> void:
	_meet(&"spade")


func test_the_shores_mini_boss_pays() -> void:
	_meet(&"fishing_rod")


func test_the_gardens_mini_boss_pays() -> void:
	_meet(&"rake")


func test_the_castles_mini_boss_pays() -> void:
	_meet(&"snuffer")


func _meet(foe: StringName) -> void:
	var map: ChamberMap = HandMade.made([&"crypt_start", LAIRS[foe], &"arena_05"] as Array[StringName], [&"start", &"chamber_mini_boss", &"chamber_cards"] as Array[StringName], [Vector2i(0, MINI), Vector2i(MINI, AFTER)] as Array[Vector2i])
	var fights: Array[RoomFight] = [RoomFight.new(), RoomFight.of([foe] as Array[StringName]), RoomFight.of([&"ember_imp"] as Array[StringName])]
	input.call(&"add_virtual_device", 0)
	check(flow.start_biome(0, map, fights), "%s: the chamber run starts" % foe)
	_ticks(2)
	_go(MINI)
	var wizard: Actor = flow.get_wizard(0) as Actor
	wizard.health.invincible = true
	var entry: Vector2 = wizard.place()
	var combat: Node = root.get_node("Combat")
	_ticks(60)
	check(flow.life.has(MINI, RoomLife.SEALED), "%s: its fight seals the room" % foe)
	for _at in 1200:
		if flow.life.has(MINI, RoomLife.CLEARED):
			break
		Spawning.land(flow)
		for enemy: Node in (flow.get(&"_enemies") as Array).duplicate():
			# Once it is in, and then gone at once: a death lasts as long as its picture, which no tick draws.
			if is_instance_valid(enemy) and combat.call(&"crumble", enemy):
				(enemy as Actor).die(-1)
		tick.run(DT)
	check(flow.life.has(MINI, RoomLife.CLEARED), "%s: its room is cleared" % foe)
	# Far from the pile, so it is seen lying.
	for _at in 60:
		wizard.set_place(entry)
		tick.run(DT)
	var dust: int = (registry.call(&"get_resource", &"meta", foe) as MetaDrops).dust
	check_equal(_laid, [dust] as Array[int], "%s: its pile is laid, once" % foe)
	var piles: DustPiles = root.get_node("Rewards").get(&"dust") as DustPiles
	check(piles.at.size() == 1 and _taken.is_empty(), "%s: it lies there, nobody near it" % foe)
	if not piles.at.is_empty():
		var at: Vector2 = piles.at[0]
		check(not flow.projectiles.grid().circle_blocked(at, RewardsScript.CLEAR_FLOOR, true), "%s: clear floor round it" % foe)
		for door: int in flow.chamber_doors.doors_here():
			check(not flow.chamber_doors.zone_of(door).has_point(at), "%s: not in a door's zone" % foe)
		for offer: RewardOffer in root.get_node("Rewards").get(&"_offers"):
			check(not offer.lying or offer.at.distance_to(at) >= RewardsScript.CLEAR_FLOOR, "%s: not under a chest" % foe)
		wizard.set_place(at)
		_ticks(2)
	check_equal(_taken, [dust] as Array[int], "%s: and it is the party's once walked over" % foe)
	_go(AFTER)
	check_equal(_taken.size(), 1, "%s: once" % foe)


## Seat 0's wizard at the door to room `room`, until the party is there.
func _go(room: int) -> void:
	var doors: ChamberDoors = flow.chamber_doors
	for door: int in doors.doors_here():
		if (flow.biome.map as ChamberMap).door_to(door) == room:
			(flow.get_wizard(0) as Actor).set_place(doors.zone_of(door).get_center())
	for _at in 1200:
		if doors.room == room:
			return
		tick.run(DT)
	check_equal(doors.room, room, "the party goes on")


func _ticks(count: int) -> void:
	for _at in count:
		tick.run(DT)
