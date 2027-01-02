extends "res://tests/support/chamber_continue_suite.gd"
## The rescue room of a chamber run played on the real autoloads (docs/milestones/rescue-room.md): its door is there on
## the way; its cage holds while its guards stand, then shakes loose and who is in it calls; a seat's spell opens it, and
## each folk's gift is the run's, for every player; and the party that left the game in that room, or later, finds all of
## it as it was.
# unit-test-heavy

var _freed: Array[StringName] = []
var _called: Array[StringName] = []
var _heals: int = 0


func before_each() -> void:
	super()
	_freed.clear()
	_called.clear()
	_heals = 0


func after_each() -> void:
	for row: Array in [[events.folk_freed, _on_freed], [events.folk_called, _on_called], [events.walk_over_drop_requested, _on_dropped]]:
		if (row[0] as Signal).is_connected(row[1]):
			(row[0] as Signal).disconnect(row[1])
	root.get_node("Frames").call(&"set_meta_source", Callable(root.get_node("Run"), &"meta_now"))
	super()


func _find() -> void:
	super()
	# The game made afresh keeps its event bus.
	_listen(events.folk_freed, _on_freed)
	_listen(events.folk_called, _on_called)
	_listen(events.walk_over_drop_requested, _on_dropped)


func _listen(heard: Signal, by: Callable) -> void:
	if not heard.is_connected(by):
		heard.connect(by)


func _on_freed(_seat: int, folk: StringName, _at: Vector2) -> void:
	_freed.append(folk)


func _on_called(folk: StringName, _at: Vector2) -> void:
	_called.append(folk)


func _on_dropped(_stack: ItemStack, _at: Vector2, _room: int) -> void:
	_heals += 1


## A chamber run of `players` begun with `home` rescued already, and the party in its rescue room, its guards up.
func _to_the_rescue_room(players: int, home: Array[StringName]) -> int:
	var meta := RunMeta.new()
	for folk: StringName in home:
		meta.add(RunMeta.FOLK, folk)
	root.get_node("Frames").call(&"set_meta_source", func() -> RunMeta: return meta)
	_start(players)
	var rescue: int = _map().room_kinds.find(&"rescue")
	check(rescue > 0, "a rescue room on the map")
	for _at in 4:
		if flow.chamber_doors.room == rescue or rescue <= 0:
			break
		_clear(players)
		var doors: PackedInt32Array = flow.chamber_doors.doors_here()
		var on: int = doors[0]
		for door: int in doors:
			if _map().door_to(door) == rescue:
				on = door
		_leave_by(on, players)
	check_equal(flow.chamber_doors.room, rescue, "the party is in the rescue room")
	return rescue


## The fight of the room the party is in, won.
func _clear(players: int) -> void:
	for seat in players:
		_wizard(seat).health.invincible = true
	_win(flow.chamber_doors.room)
	check(flow.life.has(flow.chamber_doors.room, RoomLife.CLEARED), "room %d is won" % flow.chamber_doors.room)
	for seat in players:
		_wizard(seat).health.invincible = false


func _leave_by(door: int, players: int) -> void:
	var here: int = flow.chamber_doors.room
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _at in 300:
		if flow.chamber_doors.room != here and flow.life.has(flow.chamber_doors.room, RoomLife.ENTERED):
			break
		tick.run(DT)


func _cage() -> Actor:
	var found: Array[Actor] = []
	for node: Node in flow.room_props():
		var prop := node as Actor
		if prop != null and prop.prop.id == FolkBase.CAGE_PROP and prop.room == flow.chamber_doors.room:
			found.append(prop)
	check_equal(found.size(), 1, "one cage stands in the room")
	return found[0] if found.size() == 1 else null


func _hit(cage: Actor) -> void:
	events.hit_landed.emit(_wizard(0).id, cage, 10.0, cage.place(), &"shot", -1, &"bolt")
	_ticks(3)


## The guards felled and the cage opened by the first wizard's spell.
func _rescue(players: int) -> void:
	_clear(players)
	var cage: Actor = _cage()
	if cage != null:
		_hit(cage)


## What each wizard's stats are: [most health, power, staff regen, walk].
func _stats(seat: int) -> Array[float]:
	var body: Actor = _wizard(seat)
	return [body.health.max_health, body.stats.power, body.caster.regen_scale, body.mover.speed]


func _check_times(was: Array[float], now: Array[float], by: float, what: String) -> void:
	for at in was.size():
		check(is_equal_approx(now[at], was[at] * by), "%s: stat %d is %s, %s times %s" % [what, at, now[at], by, was[at]])


func test_the_guarded_cage_and_the_scribe_s_gift_kept_by_a_save() -> void:
	var rescue: int = _to_the_rescue_room(2, [])
	var cage: Actor = _cage()
	if cage == null:
		return
	check(cage.place().distance_to(flow.biome.room_rect(rescue).get_center()) < 24.0, "in the middle of its room")
	check(flow.life.has(rescue, RoomLife.STARTED) and not flow.life.has(rescue, RoomLife.CLEARED), "its guards are there")
	_hit(cage)
	check(_freed.is_empty() and cage.state_triggers.state_id() == &"caged", "a stray spell in the fight opens nothing")
	var entered: PackedByteArray = _told.back()
	_clear(2)
	check_equal(_called, [&"scribe"] as Array[StringName], "its guards down, the Scribe calls")
	check_equal(cage.state_triggers.state_id(), FolkBase.CAGE_LOOSE, "and shakes the bars")
	var was: Array[Array] = [_stats(0), _stats(1)]
	_hit(cage)
	check_equal(_freed, [&"scribe"] as Array[StringName], "freed by a spell")
	check_equal(cage.state_triggers.state_id(), FolkBase.CAGE_OPEN, "the cage is open")
	check_equal(tick.sim.gifts, [&"scribe"] as Array[StringName], "the gift is the run's")
	for seat in 2:
		_check_times(was[seat] as Array[float], _stats(seat), 1.1, "seat %d" % seat)
	# A snapshot holds all of it.
	var areas: Dictionary = tick.call(&"state_areas")
	var snapshot := Snapshot.take(areas, root)
	check_equal(snapshot.problems, PackedStringArray(), "a snapshot is taken without problems")
	# On to the next room, and the game left there.
	_leave_by(flow.chamber_doors.doors_here()[0], 2)
	var stats: Array[float] = _stats(0)
	_fresh()
	_continue(_told.back(), 2)
	_ticks(3)
	check_equal(tick.sim.gifts, [&"scribe"] as Array[StringName], "come back: the gift is still the run's")
	_check_times(stats, _stats(0), 1.0, "come back")
	check_equal((root.get_node("Run").get(&"cages") as Array[CagedFolk]).map(func(one: CagedFolk) -> StringName: return one.folk), [&"wright"], "and the Wright still waits with the boss")
	# The game left in the rescue room itself: its fight begins again, its cage shut.
	_fresh()
	_freed.clear()
	_called.clear()
	_continue(entered, 2)
	_ticks(3)
	for _at in 120:
		if flow.life.has(rescue, RoomLife.ENTERED):
			break
		tick.run(DT)
	check_equal(flow.chamber_doors.room, rescue, "come back in the rescue room")
	check_equal(tick.sim.gifts, [] as Array[StringName], "nobody freed yet")
	cage = _cage()
	if cage == null:
		return
	_hit(cage)
	check(_freed.is_empty(), "guarded again")
	_rescue(2)
	check_equal([_called, _freed], [[&"scribe"], [&"scribe"]], "and freed as before")


func test_the_binder_s_gift() -> void:
	_to_the_rescue_room(1, [&"scribe"])
	_rescue(1)
	check_equal(_freed, [&"binder"] as Array[StringName], "the Binder is freed")
	_check_offers(1, &"card", 2)


func test_the_archivist_s_gift() -> void:
	_to_the_rescue_room(1, [&"scribe", &"binder"])
	var was: float = rewards.stat_of(0, &"reward_choices")
	_rescue(1)
	check_equal(_freed, [&"archivist"] as Array[StringName], "the Archivist is freed")
	check_equal(rewards.stat_of(0, &"reward_choices"), was + 1.0, "one more choice in every chest")


func test_the_steward_s_gift_to_four() -> void:
	_to_the_rescue_room(4, [&"scribe", &"binder", &"archivist"])
	_clear(4)
	_heals = 0
	_hit(_cage())
	check_equal(_freed, [&"steward"] as Array[StringName], "the Steward is freed")
	check_equal(_heals, 8, "two potions a player")


func test_the_wright_s_gift_once_the_others_are_home() -> void:
	_to_the_rescue_room(2, [&"scribe", &"binder", &"archivist", &"steward"])
	_rescue(2)
	check_equal(_freed, [&"wright"] as Array[StringName], "the Wright is freed in the rescue room")
	_check_offers(2, &"relic", 1)


## An offer for each of `players` seats lies by the cage, each of its choices a `kind` of level `level`.
func _check_offers(players: int, kind: StringName, level: int) -> void:
	var seats := PackedInt32Array()
	for offer: RewardOffer in rewards.get(&"_offers"):
		if offer.room != flow.chamber_doors.room:
			continue
		seats.append(offer.seat)
		check(offer.size() >= 2, "seat %d: some to pick from (%d)" % [offer.seat, offer.size()])
		for choice in offer.size():
			var stack: ItemStack = offer.stack_of(choice)
			check_equal([offer.kinds[choice], stack.level if stack != null else 1], [kind, level], "seat %d: %s" % [offer.seat, offer.ids[choice]])
	seats.sort()
	check_equal(seats, PackedInt32Array(range(players)), "an offer a player")
