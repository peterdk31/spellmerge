extends Node
## Run (autoload `Run`): the run's map (run generation RG3, docs/milestones/run-generation.md; a
## biome's map since connected biomes CB8, docs/milestones/connected-biomes.md). A run begins when
## Flow says so (`run_begun`, on the run's fresh state, its seed dealt): this area makes the run's
## world once from the run's definition (`RUN_FOLDER`, content/runs), the content there is
## (`Registry.run_content`), its templates' shapes (`Registry.run_shapes`) and the run's chance
## (`WorldGenerator.generate`, open-world OW11: every biome's map, set side by side and joined), takes
## its start biome's map, and answers with each room's fight (`run_room_filled`: its enemies,
## its scale, run generation RG5, its elites, connected biomes CB11, each elite's rolled staffs, run
## loop RL5b (`EliteStaffs`), and the pace they come in at, enemy spawning EA4, worked out from
## its biome's `MapRules.spawning` at its scaled budget), then the map itself (`run_biome_chosen`),
## which Flow lays and plays. Areas never call each other: Flow knows the run by these events only,
## and this area knows nothing of a world, a body or a scene.
## As a run begins it also says the run's own changes of the run stats (`run_stats_ruled`, connected
## biomes CB10: its rule changes of a run stat whose flags the run's unlocks hold), which the Rewards
## area works each player's stats out from.
##
## **A chamber run** (`RunDefinition.chambers`, docs/milestones/chamber-runs.md) has a map of rooms joined
## by doors instead (`ChamberGenerator`, a `ChamberMap`), told to Flow the same way: its levels are its
## biomes (the world's unlock, the folk's cage read them so), its foes drop no cards (`CHAMBER_LOOT`),
## and it has no world's scaling steps, since its rows go on from one level to the next.
##
## The map is the run's state (`map`: hashed, saved in snapshots), the same on every machine; a
## joining machine gets it from the snapshot. A run's start renews it (`begin_run`): out of a run
## (the hub) there is no map.
##
## **Meta progression's hook** (run generation RG6): the map is made by the run definition as the
## run's unlocks change it (`RunDefinition.changed_by`: each `RunRuleChange` whose save flag they
## hold). The unlocks are the run's start's (`Sim.unlocks`, core/sim/run_unlocks.gd): the host's
## save, carried in the replay's header, never this machine's save during a run. This area says
## which they are on this machine (`unlocks_now`, the frames service's unlocks source): the flags of
## this machine's save (`save`) that some run's rule change names, so nothing else of the save
## travels. Beside them it says the meta progression the save holds (`meta_now`, the frames service's
## meta source; meta progression MP3a, core/sim/run_meta.gd): the save's `[meta]` with only the ids
## the content still has, read once as a recording begins. The meta's rule changes (meta progression
## MP3b: `RuleEffect`s, the `rules` section of the run's ruling, `Sim.meta_ruling`) change the
## definition after the flags' (`RulesSection.applied_to`), and their run-stat changes are said with
## the run's own.
##
## A run that cannot be made from the content there is (`Registry.run_problems`, which Flow asks
## before anything goes), or a map its templates' shapes left no room for in every try, answers
## nothing (`BiomeMap.not_made`): Flow starts no run, and the warning says why.
##
## **The run's end** (run loop RL9, docs/milestones/run-loop.md, "The run's end"): the run's tally
## (`tally`, a `RunTally`: state) counts what the run already tells (`enemy_died`, `damage_dealt`,
## `item_picked_up`, `reward_taken`, `coins_spent`, `card_sold`, `card_merged`, `room_cleared`, `player_downed`) by
## seat, each actor mapped to its seat through the actor table (`_seat_of`: the seat whose own body it
## is, else the seat driving it), never an actor id taken as a seat. When Flow says the run's outcome
## (`run_outcome_reached`) the tally ends and this area sends `run_ended`, then `run_summary_told` with
## its rows, before the restart to the hub clears the run.
##
## **The folk's cages** (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and
## islets"; docs/milestones/rescue-room.md): once the map is made, who the run's meta has not rescued
## (from the run's start's `Sim.meta`) is caged: in a world run the first of them in one room
## (`FolkCages.room_for`, under its own purpose), in a chamber run one in the rescue room and the Wright with
## the first boss (`FolkCages.in_chambers`). Each is told to Flow while it asks (`run_prop_placed(room,
## FolkBase.cage_of(folk))`), which stands the cage as the room is entered. A chamber run's cage is guarded: nothing opens it
## until its room is cleared; then it is asked `FolkBase.CAGE_LOOSE` and who is in it calls (`folk_called`). Only a seat breaks it: by a hit (`hit_landed` on the
## cage, the hitter a seat's wizard or a body a seat drives; a foe's shot or a boss's sweep never does) or by any spell cast
## at it from close by (`staff_cast`, CAST_AT_CAGE): it is
## asked open (`prop_state_requested`, `FolkBase.CAGE_OPEN`) and the folk is told freed
## (`folk_freed(seat, folk, at)`), which Progression keeps (`folk_rescued`). Its gift (`FolkGift`) is the run's from then
## on (`Sim.give`, `run_stats_ruled` again), and the areas that lay something hear `folk_gift_given`.

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## The registry folder of the run definitions (content/runs).
const RUN_FOLDER: StringName = &"runs"
## Every room's loot scale in a chamber run (docs/milestones/chamber-runs.md, the owner's answer 1): its
## foes drop no cards, since each room's chest is the card source; their coins drop as ever.
const CHAMBER_LOOT: float = 0.0
## How near a folk's cage a spell cast at it breaks it whatever it does (pixels, from the hand to the cage's middle).
const CAST_AT_CAGE: float = 72.0

## Not state: services (core/sim/README.md).
const DERIVED: Array[StringName] = [&"events", &"registry", &"frames", &"save", &"slots", &"actors", &"_ahead", &"_foreseen_run", &"_foreseen_players", &"_refill", &"_bodies"]

## The services, and this machine's save: the save slot chosen last (`save_slot_chosen`, opened from
## `slots`; null: none). Only `unlocks_now` and `meta_now` read the save, for a run's start; Run writes nothing to
## it (a run's stats are written by the view, hud/panels/save_keeper.gd, after the steps). Only tests set these, before adding the node; otherwise the autoloads and
## the game's slots are used.
var events: EventsScript = null
var registry: RegistryScript = null
var frames: FramesScript = null
var save: SaveFile = null
var slots: SaveSlots = null
## The actor table, which says whose seat an actor is (the tally's).
var actors: ActorsScript = null
## A saved run keeps (`RunKeep`, the record `RECORD`): what it counted, the world's unlock and the folk's
## cage. The map is a record of its own (`MAP_RECORD`), read into the kind of map the run has.
const RECORD: StringName = &"run"
const MAP_RECORD: StringName = &"map"
const SAVED: Array[StringName] = [&"tally", &"unlock_flag", &"unlock_bosses", &"cages", &"filled_for"]
const ANEW: Array[StringName] = [&"map"]

## The next run's world, made while the party is in the hub, and the run and players it was last told
## (`run_foreseen`; empty: none since a run began).
var _ahead: WorldAhead = WorldAhead.new()
var _foreseen_run: StringName = &""
var _foreseen_players: int = 0
## What fills a room of this run again (null: none was yet).
var _refill: RoomRefill = null
## The open ids, as a cast is heard (`_on_staff_cast`), filled anew each time.
var _bodies: PackedInt32Array = PackedInt32Array()

## The run's biome map (null out of a run).
var map: BiomeMap = null
## The run's tally (RL9): what each seat did, told as the run's summary at its end.
var tally: RunTally = RunTally.new()
## The world's unlock (open-world OW12, decision 18; the owner, 2026-12-11): the save flag the run
## earns once every biome's boss is down, win or not (`WorldRules.bosses_unlock`; empty: none, or
## earned already), and the boss rooms (world-wide numbers) still standing. Told once
## (`unlock_gained`); the view writes it to the save.
var unlock_flag: StringName = &""
var unlock_bosses: PackedInt32Array = PackedInt32Array()
## The cages of this run (MP8, docs/milestones/rescue-room.md) somebody still waits in: gone from it once a seat's spell
## has opened it.
var cages: Array[CagedFolk] = []
## By room, how many players it is filled for.
var filled_for: PackedInt32Array = PackedInt32Array()


func _ready() -> void:
	# Renewed at every run's start (core/sim/tick.gd, core/sim/sim_area.gd); it takes no step.
	SimArea.join(self, &"Run").renewed_by(begin_run)
	if events == null:
		events = EventBus.of(self)
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if frames == null:
		frames = get_node_or_null("/root/Frames") as FramesScript
	if slots == null:
		slots = SaveSlots.new()
	if actors == null:
		actors = get_node_or_null("/root/Actors") as ActorsScript
	if frames != null:
		frames.set_unlocks_source(unlocks_now)
		frames.set_meta_source(meta_now)
	if events == null:
		push_warning("Run: the Events autoload is missing, so no run can begin.")
		return
	events.run_begun.connect(_on_run_begun)
	events.run_foreseen.connect(_on_run_foreseen)
	events.hub_meta_told.connect(_on_hub_meta_told)
	events.save_slot_chosen.connect(_on_save_slot_chosen)
	events.run_outcome_reached.connect(_on_run_outcome_reached)
	events.run_best_asked.connect(_on_run_best_asked)
	events.last_foe_called.connect(_on_last_foe_called)
	events.enemy_died.connect(_on_enemy_died)
	events.damage_dealt.connect(_on_damage_dealt)
	events.item_picked_up.connect(_on_item_picked_up)
	events.reward_taken.connect(_on_reward_taken)
	events.coins_spent.connect(_on_coins_spent)
	events.card_sold.connect(_on_card_sold)
	events.card_merged.connect(_on_card_merged)
	events.room_cleared.connect(_on_room_cleared)
	events.player_downed.connect(_on_player_downed)
	events.hit_landed.connect(_on_hit_landed)
	events.staff_cast.connect(_on_staff_cast)
	events.run_checkpoint_asked.connect(_on_run_checkpoint_asked)
	events.run_checkpoint_given.connect(_on_run_checkpoint_given)
	events.run_checkpoint_tried.connect(_on_run_checkpoint_tried)
	events.run_refill_requested.connect(_on_run_refill_requested)
	events.rooms_cleared.connect(_on_rooms_cleared)


func _exit_tree() -> void:
	_ahead.forget()


## A run's start: no map until a run begins (`run_begun`).
func begin_run() -> void:
	SimFresh.renew(self)


## The roll tiers' rules by id (`content/staff_rolls`, `EliteStaffs.TIER_RULES`), for the elites'
## staffs.
static func elite_rules(from: RegistryScript) -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in EliteStaffs.TIER_RULES:
		var found := from.get_resource(StaffRoll.FOLDER, id) as StaffRollRules if from != null else null
		if found != null:
			out[id] = found
	return out


## What puts the elites' staffs together: `cards`, the run's an elite may hold, and every recipe (`content/staff_recipes`).
static func elite_builder(from: RegistryScript, cards: RewardCards) -> StaffBuilder:
	var found: Array[Resource] = from.get_all(StaffRecipe.FOLDER) if from != null else ([] as Array[Resource])
	return StaffBuilder.new(cards.for_elites(), StaffBuilder.gather(found))


## The save flags this machine's save has unlocked now (`save`): those some run definition's rule
## change names (`RunDefinition.flags`), so a run's start carries nothing else of the save. The
## frames service asks it at a run's start with no replay on the deck, and as a recording begins.
func unlocks_now() -> RunUnlocks:
	if save == null or registry == null:
		return RunUnlocks.new()
	var named: Array[StringName] = []
	for found: Resource in registry.get_all(RUN_FOLDER):
		var definition: RunDefinition = found as RunDefinition
		if definition != null:
			named.append_array(definition.flags())
	return RunUnlocks.of(save.flags_among(named))


## The meta progression this machine's save holds now (`save`'s `[meta]`, core/save/save_meta.gd),
## as a run's start takes it (`RunMeta`): the Runedust, the things built and their ranks, and each of
## the save's id sets a run carries (`RunMeta.SETS`, by the same names), with only the ids the content
## still has (`RunMeta.known_in`: a deleted entry kept in an old save goes no further). With no save
## chosen (a test, a bot, a benchmark) everything is unlocked (`RunMeta.everything`). The frames service
## asks it as a recording begins, and at a run's start with nothing held and no replay on the deck.
## A guest's machine never asks: it plays the host's header.
func meta_now() -> RunMeta:
	if save == null:
		return RunMeta.everything()
	var kept: SaveMeta = save.meta()
	var made := RunMeta.new()
	made.set_runedust(kept.runedust)
	var ranks: Dictionary[StringName, int] = kept.ranks()
	for id: StringName in ranks:
		made.set_rank(id, mini(ranks[id], RunMeta.MAX_RANK))
	for kind: StringName in SaveMeta.SETS:
		if RunMeta.SETS.has(kind):
			for id: StringName in kept.ids(kind):
				made.add(kind, id)
	made.set_heartwood(kept.heartwood)
	var beaten: Dictionary[StringName, int] = kept.beaten()
	for id: StringName in DeedRule.beaten_by(kept.ids(SaveMeta.DEEDS), registry.get_all(&"meta") if registry != null else []):
		beaten[id] = maxi(beaten.get(id, 0), 1)
	for id: StringName in beaten:
		made.set_beaten(id, beaten[id])
	for staff: KeptStaff in kept.rack:
		made.hang(staff)
	return made.known_in(RunMeta.index_of(registry))


## The run's last boss fell and wins nothing yet (`last_foe_called`): the tally's rows say so.
func _on_last_foe_called(who: StringName) -> void:
	tally.last_foe = who


## A run of the definition `run_id` begins (Flow, after the run's start) for `players` players: its
## biome map is made from the run's seed for them, and Flow is told each room's fight
## (`run_room_filled`, room by room) and then the map (`run_biome_chosen`, a copy).
func _on_run_begun(run_id: StringName, players: int) -> void:
	_foreseen_run = &""
	map = null
	cages.clear()
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, run_id) as RunDefinition if registry != null else null
	if definition == null:
		push_warning("Run: no run '%s' in the registry, so no run begins." % run_id)
		return
	var sim: Sim = Sim.found(self)
	# The rules the run's unlocks leave (the run's start's, never this machine's save now). A
	# definition the content cannot make a map of says so in the map (`RunDefinition.biome_problems`).
	var content: RunContent = _content_of(sim)
	var played: RunDefinition = _played_of(definition, content, sim)
	var shapes: Dictionary = registry.run_shapes(played)
	var chambers: bool = played.is_chambers()
	# A chamber run's map is one map of rooms and doors; any other run's is its world, played whole as one
	# map (`_made_world`).
	var resumed: BiomeMap = _resumed_map(sim.resumes, chambers, played, shapes)
	var ahead: WorldAhead.Job = _ahead.take(run_id, sim, players) if sim.resumes == null else null
	# Another's, or none: what was made for a run that never came is wanted no more.
	_ahead.give_up()
	if sim.resumes != null and resumed == null:
		# Its map is no map of this build's: the run goes on in a new one of its seed.
		sim.resumes.moved = true
	var world: WorldMap = null
	if not chambers:
		world = _made_world(played, content, shapes, sim, players, ahead.world if ahead != null else null) if resumed == null else WorldMap.apart(resumed)
	var made: BiomeMap = resumed
	if made == null and chambers:
		made = ahead.chambers if ahead != null else ChamberGenerator.generate(played, content, shapes, sim, players)
	elif made == null:
		made = world.combined()
	if made == null or not made.is_made():
		push_warning("Run: no map for the run '%s': %s" % [run_id, "; ".join(world.not_made if world != null else made.not_made)])
		return
	if played.world != null and not chambers:
		# The world's scaling steps (open-world OW12, decision 16), for Flow to fix each biome's scale
		# as it is first entered. A chamber run grows by its rows alone, so it has none.
		made.world_steps = PackedFloat32Array([played.world.depth_step, played.world.boss_step])
		# Its last place and how the run ends there (the wizard's castle CS8b): Flow's joins keep its door.
		made.last_place = played.last_place()
		made.last_ending = played.world.last_ending if made.last_place >= 0 else &""
	if played.scaling != null:
		made.place_harm = played.scaling.harm_table()
	if played.ending == WorldRules.ENDING_OWN:
		made.last_ending = played.ending
	made.bosses_fall = played.bosses_fall
	# (Nobody comes in a run that ends by the gate.)
	if made.last_ending == WorldRules.ENDING_OWN:
		made.last_foe = played.last_foe_for(sim.meta, registry.get_all(RegistryScript.META_FOLDER))
	map = made
	_watch_unlock(played, content, sim.unlocks)
	tally.begin(sim.run_seed, run_id, made.style, sim.tick)
	filled_for.resize(made.rooms())
	filled_for.fill(players)
	var goes_on: bool = false
	if sim.resumes != null:
		# Now for the cages, and again once the world stands (`run_checkpoint_given`): its first room counted.
		goes_on = _takes_back(sim.resumes) and not sim.resumes.moved
	# The run's own changes of the run stats (connected biomes CB10, `RunStats`), before its rooms:
	# the save flags', then the meta's rule changes' (MP3b).
	_rule_stats(definition, sim)
	if chambers:
		_fill_chambers(made, played, content, sim)
	else:
		_fill_rooms(world, played, content, sim)
	TreeLater.add_slice(_tell_map.bind(made, played, sim, goes_on))


## The map of the saved run `checkpoint` goes on from, as the party had it; null with none, or (a warning)
## when this build's rooms do not fit it.
func _resumed_map(checkpoint: RunCheckpoint, chambers: bool, played: RunDefinition, shapes: Dictionary) -> BiomeMap:
	if checkpoint == null:
		return null
	var made: BiomeMap = ChamberMap.new() if chambers else BiomeMap.new()
	if checkpoint.moved:
		return null
	var problem: String = checkpoint.give_back(MAP_RECORD, made)
	var problems := PackedStringArray([problem] if problem != "" else [])
	if problem == "":
		problems = made.problems(shapes, false)
	if problems.is_empty():
		if made.room_scales.size() != made.rooms() or not (_has_levels(made, played) if chambers else _has_biomes(made, played)):
			problems.append("rooms not filled, or a level or a biome the run has no rules for")
	if problems.is_empty():
		return made
	push_warning("Run: the saved run's map cannot be played: %s" % "; ".join(problems))
	return null


static func _has_levels(made: BiomeMap, played: RunDefinition) -> bool:
	return made.biome_count() <= played.level_rules().size()


## Whether `played` has the rules of every biome and pocket of the world `made`.
static func _has_biomes(made: BiomeMap, played: RunDefinition) -> bool:
	var world: WorldMap = WorldMap.apart(made)
	if world == null or world.biomes() > played.biomes.size():
		return false
	for host: int in world.pocket_hosts:
		if played.biomes[host].pocket_rules == null:
			return false
	return true


## A new room is entered: what the run is, for a save.
func _on_run_checkpoint_asked(checkpoint: RunCheckpoint) -> void:
	if map != null:
		checkpoint.take(MAP_RECORD, map)
		checkpoint.take(RECORD, self)


## Whether a saved run's records can be read, before it is started.
func _on_run_checkpoint_tried(checkpoint: RunCheckpoint) -> void:
	var start: RunStart = RunStart.in_checkpoint(checkpoint)
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, start.run_id) as RunDefinition if registry != null and start != null else null
	checkpoint.try_on(MAP_RECORD, ChamberMap.new() if definition != null and definition.is_chambers() else BiomeMap.new())
	checkpoint.try_on(RECORD, self)


## A saved run goes on: what it had counted, its unlock and its cage.
func _on_run_checkpoint_given(checkpoint: RunCheckpoint) -> void:
	_takes_back(checkpoint)


## What the saved run `checkpoint` had counted, its unlock and its cage; in a new map (`RunCheckpoint.moved`)
## what it had counted alone, the rest being that map's. False when it kept nothing that can be read.
func _takes_back(checkpoint: RunCheckpoint) -> bool:
	var of_map: Array = [unlock_flag, unlock_bosses, cages, filled_for]
	if not checkpoint.has(RECORD) or checkpoint.give_back(RECORD, self) != "":
		return false
	tally.go_on(RunStart.in_checkpoint(checkpoint), Sim.found(self))
	if checkpoint.moved or filled_for.size() != (of_map[3] as PackedInt32Array).size():
		filled_for = of_map[3]
	if checkpoint.moved:
		unlock_flag = of_map[0]
		unlock_bosses = of_map[1]
		cages = of_map[2]
	return true


## A blank cage for a saved run to read into (`RunKeep`).
func saved_blank(member: StringName) -> Object:
	return CagedFolk.new() if member == &"cages" else null


## The run's own changes of the run stats, told.
func _rule_stats(definition: RunDefinition, sim: Sim) -> void:
	events.run_stats_ruled.emit(definition.stat_changes_by(sim.unlocks) + RulesSection.of(sim.meta_ruling).stat_changes())


## Flow says again which rooms are cleared (a saved run in a new map: the places behind it): their bosses are
## down for the world's unlock too.
func _on_rooms_cleared(cleared: PackedByteArray, again: bool) -> void:
	for at in range(unlock_bosses.size() - 1, -1, -1):
		if again and unlock_bosses.size() > 1 and unlock_bosses[at] < cleared.size() and cleared[unlock_bosses[at]] != 0:
			unlock_bosses.remove_at(at)


## The party is about to enter `room`, `players` playing: it is filled again when it was filled for another
## number, or holds a foe this build has no more of, and told (`run_room_filled`).
func _on_run_refill_requested(room: int, players: int) -> void:
	if map == null or registry == null or players < 1 or room < 0 or room >= filled_for.size() or (players == filled_for[room] and not RoomRefill.is_gone(map, room, registry)):
		return
	filled_for[room] = players
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, tally.run_id) as RunDefinition
	var sim: Sim = Sim.found(self)
	if definition == null or sim == null:
		return
	if _refill == null or not _refill.is_of(map, sim):
		var content: RunContent = _content_of(sim)
		_refill = RoomRefill.new(map, _played_of(definition, content, sim), content, sim, _elite_rolls(content, sim))
	_refill.begin(room, players)
	if map is ChamberMap:
		_fill_chambers(map as ChamberMap, _refill.definition, _refill.content, sim, _refill)
	elif _refill.world != null:
		_fill_rooms(_refill.world, _refill.definition, _refill.content, sim, _refill)


## Every room told: the folk's cages (`goes_on`: a saved run's, those nobody opened yet; else caged now), then the map.
func _tell_map(made: BiomeMap, played: RunDefinition, sim: Sim, goes_on: bool) -> void:
	if not goes_on:
		_cage_folk(made, played, sim)
	for cage: CagedFolk in cages:
		events.run_prop_placed.emit(cage.room, FolkBase.cage_of(cage.folk))
	# A copy: what hears it never holds the run's own map.
	events.run_biome_chosen.emit(made.copy())


## Run `run_id` for `players` players comes next (Flow: as the hub stands, as either changes, and as the
## party departs).
func _on_run_foreseen(run_id: StringName, players: int) -> void:
	_foreseen_run = run_id
	_foreseen_players = players
	_make_ahead()


## The hub's meta changed (a purchase, a pact, a perk): the next run's world may be another. Told in a run too
## (a snapshot of one restored in the hub): none is made there.
func _on_hub_meta_told(_meta: RunMeta) -> void:
	if _foreseen_run != &"" and map == null:
		_make_ahead()


## The world of the run that comes next made ahead, of the seed, unlocks and meta it would start with now;
## nothing when that very world is made already.
func _make_ahead() -> void:
	var run_id: StringName = _foreseen_run
	var players: int = _foreseen_players
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, run_id) as RunDefinition if registry != null else null
	if definition == null or frames == null or not WorldAhead.can():
		_ahead.give_up()
		return
	var sim: SimApart = SimApart.of_seed(frames.seed_ahead())
	sim.unlocks = frames.next_run_unlocks()
	sim.meta = frames.next_run_meta()
	if _ahead.holds(run_id, sim, players):
		return
	sim.meta_content = registry
	sim.rule_meta()
	var content: RunContent = _content_of(sim)
	var played: RunDefinition = _played_of(definition, content, sim)
	_ahead.begin(run_id, played, content, registry.run_shapes(played), sim, players)


## What a run of `sim`'s meta can be made of: the registry's, its cards the run's pool's (meta progression
## MP4, `ContentPool`): what the meta unlocked.
func _content_of(sim: Sim) -> RunContent:
	var content: RunContent = registry.run_content()
	content.cards = sim.pool_of(registry).cards()
	return content


## `definition` as a run of `sim` plays it: changed by its unlocks, then by its meta's rule changes.
func _played_of(definition: RunDefinition, content: RunContent, sim: Sim) -> RunDefinition:
	var played: RunDefinition = RulesSection.of(sim.meta_ruling).applied_to(definition.changed_by(sim.unlocks))
	# And a chamber run has only the doors that pool can fill a chest behind (`RunDefinition.for_pool`).
	played = played.for_pool(content, sim.pool_of(registry))
	# The rescue room only while somebody waits in it.
	played = played.for_rescue(FolkCages.anyone_left(FolkBase.all_of(registry), sim.meta))
	# A kind of room met only in some runs is in this one or not by its seed (`RoomKind.run_share`).
	return played.for_sim(content, sim)


## The world of `played` (open-world OW11: every biome's map made now, joined side by side), which is
## played whole as one map (OW11b, `WorldMap.combined`): the start biome's rooms numbered as a run of one
## biome always numbered them, each later biome's after them. One whose later biomes found no place is
## its start biome alone; a world not made has no biomes, and says why (`WorldMap.not_made`). `ahead`: the
## same world made already (`WorldAhead`), or null.
func _made_world(played: RunDefinition, content: RunContent, shapes: Dictionary, sim: Sim, players: int, ahead: WorldMap = null) -> WorldMap:
	var world: WorldMap = ahead if ahead != null else WorldGenerator.generate(played, content, shapes, sim, players)
	if world.is_made():
		return world
	# A world whose later biomes found no place still has its start biome to play (its map the
	# same either way).
	push_warning("Run: no world for the run '%s', so its start biome alone: %s" % [played.id, "; ".join(world.not_made)])
	var alone: BiomeMap = BiomeGenerator.generate(played, content, shapes, sim, players)
	world = WorldMap.new()
	if alone.is_made():
		world.add_biome(played.biomes[0].level_id(), alone, Vector2.ZERO)
	else:
		world.not_made = alone.not_made
	return world


## The folk's cages (MP8): who the run's meta has not rescued, nor the run freed already (a saved run gone on with in a
## new map), caged in `made`, the map of `played` (`FolkCages`). None when every folk is home or no room fits.
func _cage_folk(made: BiomeMap, played: RunDefinition, sim: Sim) -> void:
	cages.clear()
	var folk: Array[FolkBase] = FolkBase.all_of(registry).filter(func(one: FolkBase) -> bool: return not sim.gifts.has(one.id))
	if not FolkCages.anyone_left(folk, sim.meta):
		return
	if played.is_chambers():
		cages = FolkCages.in_chambers(folk, sim.meta, made as ChamberMap, played.chambers, sim)
		return
	var next: FolkBase = FolkBase.next_caged(folk, sim.meta)
	var room: int = FolkCages.room_for(next, made, sim)
	if room != FolkCages.NONE:
		cages.append(CagedFolk.of(room, next.id, false))


## What rolls the elites' staffs of a run of `content`.
func _elite_rolls(content: RunContent, sim: Sim) -> EliteRolls:
	return EliteRolls.new(elite_rules(registry), elite_builder(registry, content.cards), content.enemies, sim, sim.pool_of(registry))


## Each room of `world` told to Flow (`run_room_filled`), biome by biome, by its world-wide number:
## its enemies, scale, pace and elites as its own biome's rules (`played.biomes`, by the biome's
## number) and map made them, each elite's staffs rolled keyed by its world-wide room and its depth in
## its own biome, so a world's start biome rolls as a run of one biome always did and one biome's
## rooms never share a key with another's (open-world OW11b, "Pieces are numbered across the world").
## Then each pocket world's rooms (open-world OW13), after every biome's, as its host biome's pocket
## rules made them, every one at the host's `MapRules.pocket_loot`. With `refill`, only its room, at once.
func _fill_rooms(world: WorldMap, played: RunDefinition, content: RunContent, sim: Sim, refill: RoomRefill = null) -> void:
	var rolls: EliteRolls = refill.rolls if refill != null else _elite_rolls(content, sim)
	var firsts: PackedInt32Array = world.first_rooms()
	var places: PackedInt32Array = world.places_ahead(played.last_place())
	for host: int in world.pocket_hosts:
		places.append(places[host])
	for biome in world.biomes() + world.pockets():
		if refill != null:
			if biome == map.biome_of(refill.room):
				_fill_biome(biome, firsts[biome], world, played, content, rolls, places[biome], refill)
		else:
			TreeLater.add_slice(_fill_biome.bind(biome, firsts[biome], world, played, content, rolls, places[biome]))


## The rooms of biome (or, past them, pocket) `biome` of `world`, its first the run's room `first`, counted as the
## run's `place`th place.
func _fill_biome(biome: int, first: int, world: WorldMap, played: RunDefinition, content: RunContent, rolls: EliteRolls, place: int, refill: RoomRefill = null) -> void:
	var pocket: int = biome - world.biomes()
	var own: BiomeMap = world.biome_maps[biome] if pocket < 0 else world.pocket_maps[pocket]
	var rules: MapRules = played.biomes[biome] if pocket < 0 else played.biomes[world.pocket_hosts[pocket]].pocket_rules
	var loot_scales: PackedFloat32Array = BiomeGenerator.loot_scales(own, rules, content)
	if pocket >= 0:
		# A pocket's loot is richer (open-world OW13: its fights' cards and its chest a tier up).
		loot_scales.fill(played.biomes[world.pocket_hosts[pocket]].pocket_loot)
	for local in own.rooms():
		if refill != null:
			if first + local != refill.room:
				continue
			refill.roll(own, local, rules)
		_tell_room(first + local, own, local, own.depths[local] if local < own.depths.size() else 0, rules, loot_scales[local], rolls, place)


## Each room of a chamber run's map `made` told to Flow (`run_room_filled`), as its level's rules
## (`played.level_rules`, by the room's level) and the map made it, at CHAMBER_LOOT; its elites' staffs by
## its row in its level, as a biome's are by its depth in it. With `refill`, only its room.
func _fill_chambers(made: ChamberMap, played: RunDefinition, content: RunContent, sim: Sim, refill: RoomRefill = null) -> void:
	var rolls: EliteRolls = refill.rolls if refill != null else _elite_rolls(content, sim)
	var levels: Array[MapRules] = played.level_rules()
	for room in made.rooms():
		if refill != null:
			if room != refill.room:
				continue
			var level: int = made.biome_of(room)
			refill.roll(made, room, levels[level], played.chambers[level].row_scale(made.row_of(room), refill.players))
		_tell_room(room, made, room, made.row_of(room), levels[made.biome_of(room)], CHAMBER_LOOT, rolls, made.biome_of(room) + 1)


## Room `room` of the run told to Flow (`run_room_filled`): room `local` of `own`, the map it was filled
## in, by its `rules`, its foes' drops `loot_scale` as rich, its elites' staffs rolled by `rolls` as
## `depth` deep in the run's `place`th place.
func _tell_room(room: int, own: BiomeMap, local: int, depth: int, rules: MapRules, loot_scale: float, rolls: EliteRolls, place: int) -> void:
	var enemies: Array[StringName] = own.enemies_of(local)
	var scale: float = own.room_scales[local]
	var pace: Array = RoomFill.pace(rules.spawning, RunScaling.scaled_budget(rules.room_budget, scale)) if not enemies.is_empty() else [0, 0, 0.0]
	var elites: Array[StringName] = own.elites_of(local)
	events.run_room_filled.emit(room, enemies, scale, pace[0], pace[1], pace[2], elites, rolls.staffs_of(enemies, elites, room, depth, place), loot_scale)


# --- The world's unlock (OW12, decision 18) --------------------------------------------------

## The world's unlock watched from the run's start: `played`'s world's flag and every biome's boss
## room of the map (`content`'s kinds), in a world of more than one biome only, and only while the
## run's `unlocks` lack the flag (earned already: nothing to watch).
func _watch_unlock(played: RunDefinition, content: RunContent, unlocks: RunUnlocks) -> void:
	unlock_flag = &""
	unlock_bosses.clear()
	if played.world == null or played.world.bosses_unlock == &"" or map.world_biomes() < 2 or unlocks.has(played.world.bosses_unlock):
		return
	var bosses := WorldBosses.new()
	bosses.begin(map, func(room: int) -> bool:
		var kind: RoomKind = content.kind(map.room_kinds[room])
		return kind != null and kind.fill == RoomKind.FILL_BOSS)
	unlock_bosses = bosses.rooms.duplicate()
	if not unlock_bosses.is_empty():
		unlock_flag = played.world.bosses_unlock


## Room `room` cleared: a boss room's fall counted, and once every one is down the world's unlock is
## told (`unlock_gained`), once a run.
func _boss_down(room: int) -> void:
	var at: int = unlock_bosses.find(room)
	if unlock_flag == &"" or at < 0:
		return
	unlock_bosses.remove_at(at)
	if unlock_bosses.is_empty():
		var flag: StringName = unlock_flag
		unlock_flag = &""
		events.unlock_gained.emit(flag)


# --- The run's end (RL9) ----------------------------------------------------------------------

## The run reached its outcome (Flow): the tally ends, with a row for every seat standing then, and
## the run is over (`run_ended`), its summary told (`run_summary_told`). Nothing out of a run (the hub)
## and nothing a second time.
func _on_run_outcome_reached(victory: bool) -> void:
	if map == null or not tally.counting():
		return
	for seat in RunTally.SEATS:
		if actors != null and actors.home_of_seat(seat) != ActorsScript.NONE:
			tally.mark(seat)
	tally.finish(victory, Sim.found(self).tick)
	events.run_ended.emit(victory)
	events.run_summary_told.emit(tally.rows())


## Flow asks who did best (the run's ending): the seats by the damage they dealt.
func _on_run_best_asked() -> void:
	events.run_best_told.emit(tally.best_at(RunTally.Stat.DEALT))


## This machine plays on save slot `slot` from now on (NONE: no save).
func _on_save_slot_chosen(slot: int) -> void:
	save = slots.open(slot) if slots != null else null


## The seat actor `actor` is: the seat whose own body it is, else the seat driving it now (a possessed
## foe's hits are its driver's); NONE for neither.
func _seat_of(actor: int) -> int:
	if actors == null or actor == ActorsScript.NONE:
		return ActorsScript.NONE
	for seat in RunTally.SEATS:
		if actors.home_of_seat(seat) == actor:
			return seat
	return actors.seat_of(actor)


## The seat whose own body (its wizard) actor `actor` is, or NONE: what is hurt or downed is the body.
func _home_seat_of(actor: int) -> int:
	if actors == null or actor == ActorsScript.NONE:
		return ActorsScript.NONE
	for seat in RunTally.SEATS:
		if actors.home_of_seat(seat) == actor:
			return seat
	return ActorsScript.NONE


static func _id_of(body: Node) -> int:
	var actor := body as Actor
	return actor.id if actor != null else ActorsScript.NONE


## A hit landed (MP8): on a folk's cage, by a seat's spell (its wizard's, or a body it drives), it breaks the cage open. A
## heal, a foe's or the world's hit does nothing.
func _on_hit_landed(caster: int, target: Node, _amount: float, _position: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
	if cages.is_empty() or kind == &"heal":
		return
	var body := target as Actor
	if _is_cage(body):
		_break_open(body, _seat_of(caster))


## The seat `player` cast at `origin`: close to a folk's cage and towards it, any spell breaks it, one that hits nothing (a
## dash, a shield) as well, so nobody stands before it with nothing that opens it.
func _on_staff_cast(player: int, _staff: int, origin: Vector2, direction: Vector2) -> void:
	if cages.is_empty() or actors == null:
		return
	for index in actors.all_ids(_bodies):
		var body := actors.node_of(_bodies[index]) as Actor
		if _is_cage(body):
			var way: Vector2 = body.place() + body.body_offset - origin
			if way.length() <= CAST_AT_CAGE and way.dot(direction) >= 0.0:
				_break_open(body, player)


## The cage `body` broken by the seat `seat`, if nobody guards it any more: its folk freed, once, and the folk's gift the
## run's.
func _break_open(body: Actor, seat: int) -> void:
	var at: int = _cage_in(body.room)
	if at < 0 or cages[at].guarded or seat == ActorsScript.NONE:
		return
	var folk: StringName = cages[at].folk
	cages.remove_at(at)
	events.prop_state_requested.emit(body.id, FolkBase.CAGE_OPEN)
	_give(folk)
	events.folk_freed.emit(seat, folk, body.place())
	events.folk_gift_given.emit(folk, body.room, body.place())


## The gift of the folk `folk` is the run's for the rest of it (`Sim.give`), its run stats told again.
func _give(folk: StringName) -> void:
	var sim: Sim = Sim.found(self)
	sim.give(folk)
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, tally.run_id) as RunDefinition if registry != null else null
	if definition != null:
		_rule_stats(definition, sim)


## The guards of room `room` are down: a cage there can be opened now, and who is in it calls out.
func _unguard(room: int) -> void:
	var at: int = _cage_in(room)
	if at < 0 or not cages[at].guarded:
		return
	cages[at].guarded = false
	if actors == null:
		return
	var ids := PackedInt32Array()
	for index in actors.all_ids(ids):
		var body := actors.node_of(ids[index]) as Actor
		if _is_cage(body) and body.room == room:
			events.prop_state_requested.emit(body.id, FolkBase.CAGE_LOOSE)
			events.folk_called.emit(cages[at].folk, body.place())


static func _is_cage(body: Actor) -> bool:
	return body != null and body.prop != null and FolkBase.is_cage(body.prop.id)


## The index of the cage in room `room`, -1 for none.
func _cage_in(room: int) -> int:
	return cages.find_custom(func(cage: CagedFolk) -> bool: return cage.room == room)


func _on_enemy_died(killer: int, _enemy: Node, _position: Vector2, _shot: int) -> void:
	tally.add(_seat_of(killer), RunTally.Stat.FOES)


## A hit: on a seat's wizard it is that seat's damage taken; any other body's is the hitter's seat's
## damage dealt (one wizard hitting another, or itself, deals none).
func _on_damage_dealt(caster: int, target: Node, amount: float, _position: Vector2) -> void:
	if amount <= 0.0:
		return
	var hurt: int = _home_seat_of(_id_of(target))
	if hurt != ActorsScript.NONE:
		tally.add(hurt, RunTally.Stat.TAKEN, amount)
		return
	tally.add(_seat_of(caster), RunTally.Stat.DEALT, amount)


## A coin walked over is one coin gathered; a card (off the ground, off a shelf) one card picked up.
func _on_item_picked_up(actor: int, kind: StringName, _id: StringName, _at: Vector2) -> void:
	if kind == ItemKinds.COIN:
		tally.add(_seat_of(actor), RunTally.Stat.COINS_GATHERED)
	elif kind == ItemKinds.CARD:
		tally.add(_seat_of(actor), RunTally.Stat.CARDS)


## A reward's card taken is a card picked up (the pickup itself says only `PICKUP_REWARD`).
func _on_reward_taken(player: int, _offer: int, _choice: int, view: Dictionary) -> void:
	if StringName(view.get("kind", &"")) == ItemKinds.CARD:
		tally.add(player, RunTally.Stat.CARDS)


func _on_coins_spent(player: int, coins: int) -> void:
	tally.add(player, RunTally.Stat.COINS_SPENT, float(coins))


## A card sold is coins gathered.
func _on_card_sold(player: int, _card: StringName, coins: int) -> void:
	tally.add(player, RunTally.Stat.COINS_GATHERED, float(coins))


func _on_card_merged(player: int, _card: StringName, _level: int, _coins: int, _at: Vector2) -> void:
	tally.add(player, RunTally.Stat.MERGES)


## A room cleared is every standing seat's: the party clears it.
func _on_room_cleared(_room_id: StringName, room: int) -> void:
	_boss_down(room)
	_unguard(room)
	if actors == null:
		return
	for seat in RunTally.SEATS:
		if actors.home_of_seat(seat) != ActorsScript.NONE:
			tally.add(seat, RunTally.Stat.ROOMS)


func _on_player_downed(player: int) -> void:
	tally.add(player, RunTally.Stat.DOWNED)
