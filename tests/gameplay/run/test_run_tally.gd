extends "res://tests/support/suite.gd"
## The run's tally and its end (run loop RL9, docs/milestones/run-loop.md, "The run's end";
## gameplay/run/run_tally.gd, gameplay/run/run.gd), on the real autoloads: a scripted run's events add
## up by seat, each actor mapped to its seat through the actor table (never an actor id taken as a
## seat); the counters are fixed-size; the party's best is worked out at the end; Flow's outcome makes
## Run send `run_ended` and then `run_summary_told`, for a victory and a defeat; out of a run, and a
## second time, nothing is told; the HUD's stat keys are the tally's.

const TickScript := preload("res://core/sim/tick.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const EndPanelScript := preload("res://hud/panels/end/end_panel.gd")
const EventsScript := preload("res://core/events/events.gd")

var run: Node
var events: EventBus
var tick: TickScript
var actors: ActorsScript
## Every `run_ended` and `run_summary_told`, in order: [&"ended", victory] and [&"summary", rows].
var told: Array = []
## The actor ids a test opened, closed before the next run's start.
var opened: Array[int] = []


func before_each() -> void:
	run = root.get_node("Run")
	events = EventBus.of(root)
	tick = root.get_node("Tick") as TickScript
	actors = root.get_node("Actors") as ActorsScript
	told.clear()
	events.connect("run_ended", _on_ended)
	events.connect("run_summary_told", _on_summary)


func after_each() -> void:
	events.disconnect("run_ended", _on_ended)
	events.disconnect("run_summary_told", _on_summary)
	_close_opened()
	tick.begin_run()


func _close_opened() -> void:
	for id: int in opened:
		actors.close(id)
	opened.clear()


func _open(team: int, ramp: int, seat: int = ActorsScript.NONE) -> int:
	var id: int = actors.open(team, ramp, seat)
	opened.append(id)
	return id


func _on_ended(victory: bool) -> void:
	told.append([&"ended", victory])


func _on_summary(rows: Array[Dictionary]) -> void:
	told.append([&"summary", rows.duplicate(true)])


func _tally() -> RunTally:
	return run.get(&"tally") as RunTally


## A run of the crypt begun on a fresh state, with `seats` each given a wizard of its own in the actor
## table (the actor ids opened after a foe's, so no id is its seat). Returns each seat's wizard id.
func _begin(seats: Array) -> Array[int]:
	_close_opened()
	tick.begin_run()
	tick.sim.run_seed = 77
	var wizards: Array[int] = []
	# Foes first, so the wizards' ids are not their seats.
	for foe in 3:
		_open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY)
	for seat: int in seats:
		var id: int = _open(ActorsScript.TEAM_WIZARDS, seat, seat)
		actors.set_home(id, seat)
		wizards.append(id)
	events.emit_signal("run_begun", &"crypt", seats.size())
	return wizards


func _foe() -> Node:
	var foe := own(Actor.new()) as Actor
	foe.id = _open(ActorsScript.TEAM_ENEMIES, ActorsScript.RAMP_ENEMY)
	return foe


func _wizard_node(id: int) -> Node:
	var body := own(Actor.new()) as Actor
	body.id = id
	return body


func test_the_tally_adds_up_over_a_scripted_run() -> void:
	var wizards: Array[int] = _begin([0, 2])
	check(_tally().counting(), "the tally counts once the run's map is made")
	check(wizards[0] != 0 and wizards[1] != 2 and wizards[0] != 2 and wizards[1] != 0, "the wizards' actor ids are not their seats (%s)" % [wizards])
	var foe: Node = _foe()
	events.emit_signal("enemy_died", wizards[0], foe, Vector2.ZERO, -1)
	events.emit_signal("enemy_died", wizards[0], foe, Vector2.ZERO, -1)
	events.emit_signal("enemy_died", wizards[1], foe, Vector2.ZERO, -1)
	events.emit_signal("enemy_died", ActorsScript.NONE, foe, Vector2.ZERO, -1)
	events.emit_signal("damage_dealt", wizards[0], foe, 12.5, Vector2.ZERO)
	events.emit_signal("damage_dealt", wizards[1], foe, 4.0, Vector2.ZERO)
	# A foe's hit on seat 2's wizard is seat 2's damage taken; a wizard's hit on itself counts for nothing dealt.
	events.emit_signal("damage_dealt", (foe as Actor).id, _wizard_node(wizards[1]), 7.0, Vector2.ZERO)
	events.emit_signal("damage_dealt", wizards[0], _wizard_node(wizards[0]), 3.0, Vector2.ZERO)
	events.emit_signal("item_picked_up", wizards[1], ItemKinds.COIN, CoinBase.ID, Vector2.ZERO)
	events.emit_signal("item_picked_up", wizards[1], ItemKinds.COIN, CoinBase.ID, Vector2.ZERO)
	events.emit_signal("item_picked_up", wizards[0], ItemKinds.CARD, &"bolt", Vector2.ZERO)
	events.emit_signal("item_picked_up", wizards[0], EventsScript.PICKUP_REWARD, &"bolt", Vector2.ZERO)
	events.emit_signal("reward_taken", 0, 1, 0, {"kind": ItemKinds.CARD, "id": &"bolt"})
	events.emit_signal("reward_taken", 2, 2, 0, {"kind": &"relic", "id": &"ember"})
	events.emit_signal("card_sold", 2, &"bolt", 3)
	events.emit_signal("coins_spent", 0, 8)
	events.emit_signal("card_merged", 0, &"bolt", 2, 5, Vector2.ZERO)
	events.emit_signal("coins_spent", 0, 5)
	events.emit_signal("room_cleared", &"crypt_a", 1)
	events.emit_signal("player_downed", 2)
	var tally: RunTally = _tally()
	check_equal(tally.counts.size(), RunTally.SEATS * RunTally.STATS, "the counters are a fixed size")
	check_equal(tally.value(0, RunTally.Stat.FOES), 2.0, "seat 0 downed two foes")
	check_equal(tally.value(2, RunTally.Stat.FOES), 1.0, "seat 2 one")
	check_equal(tally.value(0, RunTally.Stat.DEALT), 12.5, "seat 0 dealt its hit, not the one on itself")
	check_equal(tally.value(2, RunTally.Stat.DEALT), 4.0, "seat 2 dealt its hit")
	check_equal(tally.value(2, RunTally.Stat.TAKEN), 7.0, "seat 2 took the foe's hit")
	check_equal(tally.value(0, RunTally.Stat.TAKEN), 3.0, "seat 0 took its own hit")
	check_equal(tally.value(2, RunTally.Stat.COINS_GATHERED), 5.0, "seat 2 gathered two coins and three from a sale")
	check_equal(tally.value(0, RunTally.Stat.COINS_SPENT), 13.0, "seat 0 spent a buy's and a merge's coins")
	check_equal(tally.value(0, RunTally.Stat.CARDS), 2.0, "seat 0 picked up a card off the ground and a reward's card")
	check_equal(tally.value(2, RunTally.Stat.CARDS), 0.0, "a relic taken is no card")
	check_equal(tally.value(0, RunTally.Stat.MERGES), 1.0, "seat 0 merged once")
	check_equal(tally.value(0, RunTally.Stat.ROOMS) + tally.value(2, RunTally.Stat.ROOMS), 2.0, "the room cleared is each standing seat's")
	check_equal(tally.value(2, RunTally.Stat.DOWNED), 1.0, "seat 2 went down once")
	for stat in RunTally.STATS:
		check_equal(tally.value(1, stat), 0.0, "nothing counted for the seat with no wizard (%s)" % RunTally.KEYS[stat])
	# Many more hits allocate nothing new: the same counters, added to.
	for i in 200:
		events.emit_signal("damage_dealt", wizards[0], foe, 1.0, Vector2.ZERO)
	check_equal(tally.counts.size(), RunTally.SEATS * RunTally.STATS, "still the same counters")
	check_equal(tally.value(0, RunTally.Stat.DEALT), 212.5, "every hit added")


func test_a_possessed_foe_s_kill_is_its_driver_s() -> void:
	var wizards: Array[int] = _begin([1])
	var foe: Node = _foe()
	var puppet: Node = _foe()
	actors.set_driver((puppet as Actor).id, ActorsScript.TEAM_WIZARDS, 1)
	events.emit_signal("enemy_died", (puppet as Actor).id, foe, Vector2.ZERO, -1)
	check_equal(_tally().value(1, RunTally.Stat.FOES), 1.0, "the foe seat 1 drives downed it for seat 1")
	check(wizards.size() == 1, "one wizard")


func test_victory_and_defeat_each_tell_a_summary() -> void:
	for victory: bool in [true, false]:
		told.clear()
		var wizards: Array[int] = _begin([0, 1])
		var foe: Node = _foe()
		events.emit_signal("enemy_died", wizards[1], foe, Vector2.ZERO, -1)
		events.emit_signal("damage_dealt", wizards[0], foe, 30.0, Vector2.ZERO)
		tick.sim.tick = 600
		events.emit_signal("run_outcome_reached", victory)
		check_equal(told.size(), 2, "the end and the summary were told (%s)" % ("victory" if victory else "defeat"))
		if told.size() < 2:
			continue
		check_equal(told[0], [&"ended", victory], "run_ended first, with the outcome")
		check_equal(told[1][0], &"summary", "then run_summary_told")
		var rows: Array = told[1][1]
		check_equal(rows.size(), 2, "a row for each seat")
		var first: Dictionary = rows[0]
		check_equal(int(first["seat"]), 0, "in seat order")
		check_equal(bool(first["victory"]), victory, "with the outcome")
		check_equal(int(first["ticks"]), 600, "the run's time in ticks")
		check_equal(int(first["seed"]), 77, "its seed")
		check_equal(first["run"], &"crypt", "its definition")
		check_equal(int(first["players"]), 2, "and the seats in it")
		check_equal(int(first["stats"]["dealt"]), 30, "seat 0's damage dealt")
		check((first["leads"] as Array).has(&"dealt"), "seat 0 holds the party's best damage dealt")
		var second: Dictionary = rows[1]
		check_equal(int(second["stats"]["foes"]), 1, "seat 1's foe")
		check_equal(int(second["best_seat"]["dealt"]), 0, "the party's best damage dealt is seat 0's")
		check_equal(int(second["best"]["dealt"]), 30, "of 30")
		check((second["leads"] as Array).has(&"foes"), "seat 1 holds the party's best foes downed")
		check((second["leads"] as Array).has(&"taken"), "a tie at the least damage taken is both seats' best")
		check((first["leads"] as Array).has(&"taken"), "both")
		check(not _tally().counting(), "the tally stops counting at the end")


func test_nothing_is_told_out_of_a_run_or_a_second_time() -> void:
	_close_opened()
	tick.begin_run()
	events.emit_signal("run_outcome_reached", false)
	check(told.is_empty(), "out of a run (no map) nothing is told")
	_begin([0])
	events.emit_signal("run_outcome_reached", true)
	events.emit_signal("run_outcome_reached", false)
	check_equal(told.size(), 2, "the end is told once")
	var wizard: int = actors.home_of_seat(0)
	events.emit_signal("enemy_died", wizard, _foe(), Vector2.ZERO, -1)
	check_equal(_tally().value(0, RunTally.Stat.FOES), 0.0, "nothing is counted after the end")


func test_a_run_s_start_renews_the_tally() -> void:
	var wizards: Array[int] = _begin([0])
	events.emit_signal("enemy_died", wizards[0], _foe(), Vector2.ZERO, -1)
	_close_opened()
	tick.begin_run()
	check_equal(_tally().value(0, RunTally.Stat.FOES), 0.0, "a run's start renews the tally")
	check(not _tally().counting(), "and it counts nothing until a run's map is made")


func test_alone_a_seat_leads_nothing() -> void:
	var tally := RunTally.new()
	tally.begin(1, &"crypt", &"stone", 0)
	tally.add(3, RunTally.Stat.FOES, 4.0)
	var rows: Array[Dictionary] = tally.rows()
	check_equal(rows.size(), 1, "one row")
	check_equal(int(rows[0]["seat"]), 3, "for the seat that played")
	check((rows[0]["leads"] as Array).is_empty(), "alone, no best is called out")


func test_the_hud_shows_the_tally_s_stats_in_order() -> void:
	check_equal(EndPanelScript.STAT_KEYS, RunTally.KEYS, "the end panel's stats are the tally's, in order")
	for key: StringName in RunTally.KEYS:
		check(EndPanelScript.STAT_WORDS.has(key), "the end panel words %s" % key)


## Save slots (the owner's request of 2026-12-04): a run's end on the chosen slot's save counts the
## run, a win, and the most rooms cleared with the run's name; a worse run keeps the best; with no slot
## chosen (a joiner) nothing is written.
func test_a_runs_end_records_its_stats_on_the_chosen_slot() -> void:
	var prefix: String = "user://test_run_tally_slot_"
	var slots: SaveSlots = SaveSlots.new(prefix)
	var kept_slots: SaveSlots = run.get(&"slots") as SaveSlots
	var kept_save: SaveFile = run.get(&"save") as SaveFile
	slots.delete(0)
	slots.create(0)
	run.set(&"slots", slots)
	events.emit_signal("save_slot_chosen", 0)
	_begin([0, 1])
	events.emit_signal("room_cleared", &"a", 1)
	events.emit_signal("room_cleared", &"b", 2)
	events.emit_signal("run_outcome_reached", true)
	var save: SaveFile = slots.open(0)
	check_equal(save.runs(), 1, "the run is counted")
	check_equal(save.wins(), 1, "a win")
	check_equal(save.best_rooms(), 2, "two rooms cleared")
	check_equal(save.best_place(), "The Crypt", "in the crypt, by its name for people")
	check(save.played_at() > 0, "and played now")
	_begin([0])
	events.emit_signal("room_cleared", &"a", 1)
	events.emit_signal("run_outcome_reached", false)
	save = slots.open(0)
	check_equal(save.runs(), 2, "the second run is counted")
	check_equal(save.wins(), 1, "a loss is no win")
	check_equal(save.best_rooms(), 2, "a worse run keeps the best")
	events.emit_signal("save_slot_chosen", SaveSlots.NONE)
	check(run.get(&"save") == null, "no slot: no save")
	_begin([0])
	events.emit_signal("run_outcome_reached", false)
	check_equal(slots.open(0).runs(), 2, "a run on no save writes nothing")
	slots.delete(0)
	run.set(&"slots", kept_slots)
	run.set(&"save", kept_save)
