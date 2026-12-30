extends "res://tests/support/continue_suite.gd"
## A saved run goes on (run saves RS2, docs/milestones/run-saves.md): a chamber run on the real autoloads is
## played on to a room, told for a save as it enters it, and played on to the next; a fresh game made from
## the bytes alone and played the same way is told the same at that next room, to the bit: its map, what the
## party holds, its coins, what waits to be picked, what comes next.

const ChamberMaps := preload("res://tests/support/chamber_maps.gd")


func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


func _start(players: int, run_seed: int = 5) -> void:
	_start_run(ChamberMaps.RUN, players, run_seed)


## The party plays the room it is in to its end (every foe felled as it stands), then goes through its first
## door: each step on its own count of ticks, so two games do the same.
func _play_on(players: int) -> void:
	var here: int = flow.chamber_doors.room
	for seat in players:
		_wizard(seat).health.invincible = true
	for _at in 600:
		if flow.life.has(here, RoomLife.CLEARED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	check(flow.life.has(here, RoomLife.CLEARED), "room %d is won" % here)
	_ticks(30)
	var door: int = flow.chamber_doors.doors_here()[0]
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _at in 300:
		if flow.chamber_doors.room != here:
			break
		tick.run(DT)
	check_equal(flow.chamber_doors.room, _map().door_to(door), "the party went on")
	for seat in players:
		_wizard(seat).health.invincible = false
	for _at in 60:
		if flow.life.has(flow.chamber_doors.room, RoomLife.ENTERED):
			break
		tick.run(DT)


func _check_goes_on(players: int) -> void:
	_start(players)
	_give_things()
	_play_on(players)
	check_equal(_told.size(), 1, "told once, at the first new room")
	_give_things()
	_play_on(players)
	check_equal(_told.size(), 2, "and at the next")
	_play_on(players)
	check_equal(_told.size(), 3, "and the next")
	var saved: PackedByteArray = _told[1]
	var room: int = _rooms[1]
	var next: PackedByteArray = _told[2]
	_fresh()
	_told.clear()
	_continue(saved, players)
	check_equal(flow.chamber_doors.room, room, "in the room it was saved in")
	check_equal(_wizard(0).room, room, "the wizard too")
	for _at in 60:
		if not _told.is_empty():
			break
		tick.run(DT)
	check_equal(_told.size(), 1, "it is told again as it enters it")
	if _told.size() != 1:
		return
	_check_same(saved, _told[0], "the same as it was saved")
	_play_on(players)
	check_equal(_told.size(), 2, "it plays on to the next room")
	_check_same(next, _told[1], "the same as the run that went on")


func test_a_run_alone_goes_on_the_same() -> void:
	_check_goes_on(1)


func test_a_run_of_two_goes_on_the_same() -> void:
	_check_goes_on(2)


## What a player would look for as they come back, in the game itself: who stood, who was down, whose
## player is away, and the staffs that wait in an offer.
func test_who_was_down_or_away_is_there() -> void:
	_start(3)
	_give_things()
	_play_on(3)
	_give_things()
	var coins: int = rewards.coins_of(0)
	# (Hurt, down and away as the next room is entered: said to the save as they are then.)
	var here: int = flow.chamber_doors.room
	for seat in 3:
		_wizard(seat).health.invincible = true
	for _at in 600:
		if flow.life.has(here, RoomLife.CLEARED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	_wizard(2).health.grow(15.0)
	_wizard(2).health.reset(61.5)
	var away_most: float = _wizard(2).health.max_health
	root.get_node("PlayerInput").call(&"leave", 2)
	_ticks(2)
	_wizard(1).health.invincible = false
	_wizard(1).health.empty()
	check(_wizard(1).is_downed(), "the second player is down")
	_wizard(0).set_place(flow.chamber_doors.zone_of(flow.chamber_doors.doors_here()[0]).get_center())
	for _at in 400:
		if _told.size() == 2:
			break
		tick.run(DT)
	check_equal(_told.size(), 2, "told at the next room")
	coins = rewards.coins_of(0)
	var most: float = _wizard(0).health.max_health
	var hurt: float = _wizard(0).health.health
	var offers: int = (rewards.get(&"_offers") as Array).size()
	check(offers > 0, "offers wait")
	var saved: PackedByteArray = _told[1]
	_fresh()
	_continue(saved, 2)
	check_equal([_wizard(0).health.max_health, _wizard(0).health.health], [most, hurt], "the first is as hurt as it was, its greater health too")
	check(not _wizard(1).is_downed() and _wizard(1).health.health == Downed.REVIVE_HEALTH, "the second stands again, as if picked up")
	check(flow.get_wizard(2) == null and flow.left_players.has(2), "the third waits for its player")
	check_equal([flow.left_players.health[2], flow.left_players.most_health[2]], [61.5, away_most], "as healthy as it left")
	check_equal(rewards.coins_of(0), coins, "the coins")
	check_equal((rewards.get(&"_offers") as Array).size(), offers, "the offers wait")
	for offer: RewardOffer in rewards.get(&"_offers"):
		for at in offer.size():
			check(offer.kinds[at] != ItemKinds.STAFF or offer.stack_of(at) != null and offer.stack_of(at).staff != null, "a staff on offer is one again")
	var held: PlayerLoadout = _wizard(0).inventory.loadout()
	check(held.staff_numbers().size() >= 3, "its staffs, the rolled ones too")
	root.get_node("PlayerInput").call(&"add_virtual_device", 2)
	_ticks(2)


## A continued run is recorded and played back: its header carries the save.
func test_a_continued_run_replays() -> void:
	_start(1)
	_play_on(1)
	var room: int = _rooms[0]
	var frames: Node = root.get_node("Frames")
	flow.stop_run()
	var read := RunCheckpoint.new()
	check_equal(read.decode(_told[0]), "", "read")
	events.run_checkpoint_chosen.emit(read)
	var replay: Replay = frames.call(&"record", Replay.CONTINUES, 0, 77)
	_ticks(30)
	check_equal(flow.chamber_doors.room, room, "it goes on, recorded")
	var hash_then: int = SimHash.whole(SimHash.areas(tick.state_areas(), StateWalk.new()))
	frames.call(&"stop_recording")
	flow.stop_run()
	var again: Replay = Replay.from_bytes(replay.to_bytes())
	check(again != null and again.checkpoint_bytes == read.encode(), "its header has the save")
	if again == null:
		return
	frames.call(&"play", again)
	_ticks(30)
	check_equal(flow.chamber_doors.room, room, "and is played back")
	check_equal(SimHash.whole(SimHash.areas(tick.state_areas(), StateWalk.new())), hash_then, "the same, tick for tick")
	frames.call(&"stop_playing")


## What cannot go on starts nothing, and what nobody keeps is not asked for.
func test_what_cannot_go_on_starts_nothing() -> void:
	_start(1)
	events.run_checkpoint_told.disconnect(_on_told)
	var asked: Array[int] = [0]
	var on_ask: Callable = func(_checkpoint: RunCheckpoint) -> void: asked[0] += 1
	events.run_checkpoint_asked.connect(on_ask)
	_play_on(1)
	check_equal(asked[0], 0, "with nobody to keep it, a run is not asked")
	events.run_checkpoint_asked.disconnect(on_ask)
	events.run_checkpoint_told.connect(_on_told)
	_play_on(1)
	check_equal(_told.size(), 1, "somebody listens again")
	flow.stop_run()
	flow.run_id_to_play = FlowScript.DEFAULT_RUN_ID
	var whole: String = _told[0].get_string_from_ascii()
	var records: Dictionary = _records(_told[0])
	var no_run: String = whole.replace("\"run_id\":\"chambers\"", "\"run_id\":\"gone\"")
	var no_room: String = whole.replace(String((records["map"]["room_templates"] as Array)[1]), "no_such_room")
	var no_party: String = whole.replace("\"party\":{", "\"party_gone\":{")
	var no_offer: String = whole.replace("\"_rolls\":", "\"_rolls\":true,\"_gone\":")
	var no_seat: String = whole.replace("\"seat\":0", "\"seat\":-1")
	var no_fill: String = whole.replace("\"room_enemy_ends\":[0,", "\"room_enemy_ends\":[100000,")
	var far: String = whole.replace("\"room\":%d," % int(records["party"]["room"]), "\"room\":999,")
	for text: String in ["", no_run, no_room, no_party, far, no_offer, no_seat, no_fill]:
		var read := RunCheckpoint.new()
		check((text == "") != (read.decode(text.to_ascii_buffer()) == ""), "read")
		check(text == "" or text != whole, "another save")
		if text != "":
			events.run_checkpoint_chosen.emit(read)
		events.run_continue_requested.emit(0)
		check(flow.state == FlowScript.State.IDLE and flow.get_wizard(0) == null, "nothing starts: %s" % text.left(20))
		check(tick.sim.resumes == null, "and nothing of it is left")
		check_equal(flow.run_id_to_play, FlowScript.DEFAULT_RUN_ID, "the kind chosen before is played next")
	# The game after it is a whole one.
	flow.run_id_to_play = ChamberMaps.RUN
	check(flow.start_run(0) and flow.chamber_doors.room == 0, "a new run starts in its first room")


## A chamber save with a world's record put into it goes on as the chamber run it is.
func test_a_world_put_into_a_chamber_save_is_passed_over() -> void:
	_start(1)
	_play_on(1)
	var whole: Dictionary = JSON.parse_string(_told[0].get_string_from_ascii())
	var world := KeptWorld.new()
	world.lodger.room = 9999
	whole["records"]["world"] = RunKeep.write(world)
	_fresh()
	_continue(JSON.stringify(whole).to_ascii_buffer(), 1)
	check(flow.chamber_doors.room == _wizard(0).room and flow.chamber_doors.room > 0, "in the room, its doors with it")
	check(flow.lodger.room != 9999, "and nothing of a world put on it")


## A barrier up as a run is kept is up again in the game that goes on, and a start barrier still due there
## is not given on top.
func test_a_barrier_comes_back() -> void:
	_start(1)
	_ticks(90)
	root.get_node("Combat").call(&"give_shield", _wizard(0).id, 3, 500.0)
	var asked := RunCheckpoint.new()
	events.run_checkpoint_asked.emit(asked)
	var shields := KeptShields.new()
	check_equal(asked.give_back(KeptShields.RECORD, shields), "", "kept")
	check_equal(shields.hits, PackedInt32Array([3, 0, 0, 0]), "the barrier of the one who has one")
	var only := RunCheckpoint.new()
	only.take(KeptShields.RECORD, shields)
	_fresh()
	_start(1)
	var combat: Node = root.get_node("Combat")
	combat.set(&"_barrier_due", 1)
	events.run_checkpoint_given.emit(only)
	check_equal(combat.call(&"shield", _wizard(0).id), 3, "up again, though it still materializes")
	check_equal(combat.get(&"_barrier_due"), 0, "and none is due")


## Taking a run down changes nothing of it: the same run with somebody listening and with nobody is the
## same game, in every area.
func test_telling_a_run_changes_nothing() -> void:
	var hashes: Array[int] = []
	for listens: bool in [true, false]:
		if not listens:
			_fresh()
			events.run_checkpoint_told.disconnect(_on_told)
		_start(2)
		_give_things()
		_play_on(2)
		_ticks(20)
		hashes.append(SimHash.whole(SimHash.areas(tick.state_areas(), StateWalk.new())))
	check_equal(_told.size(), 1, "told once")
	check_equal(hashes[0], hashes[1], "the same game")
	events.run_checkpoint_told.connect(_on_told)
