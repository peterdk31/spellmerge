extends Node
## Flow (autoload `Flow`): starts a run in its biome's world, stands the fights the run's map puts
## in its rooms, announces `room_entered` and `room_cleared`, and ends the run back in the hub when
## the boss's room's portal home is taken or every player is down. No waves (boss OB2a,
## docs/milestones/boss-old-broom.md, decision 30): a run is one biome of rooms joined by bridges
## (connected biomes, docs/milestones/connected-biomes.md; the row map of run generation went with
## CB8), walked freely; the rest of the run comes in M3.
##
## Starting: `play_requested(player)` (the tests, the bots, the online spike) or the hub's stone.
## Flow begins the run `run_id_to_play` (`crypt`; the hub's run switch chooses it, `RunSwitch`, and a
## run takes it from its rules, `RunKinds`: chamber runs CH1c): the run area makes its biome map and tells each
## room's fight (`run_begun`, answered by `run_room_filled` for every room and `run_biome_chosen`),
## checks that the start recipes compile, builds one `Node2D` world (every room and bridge of the
## map, a wizard for every joined player, a camera) and makes it the current scene, so the menu goes
## away. The whole thing is built in the same frame, far inside the 10 seconds allowed.
##
## Players: one wizard for every player slot that has a device (`core/input`), so
## 1-4 players. A wizard is an actor (actors G7): the wizard scene, seated with
## `PlayerController.seat_wizard` (its seat, its ramp, its staffs) before it is added; its
## Downed component downs, revives and protects it, and its hurtbox registers it with Combat.
## The keyboard joins slot 0 if the Play button was pressed with the mouse and nobody is
## joined there. Joining and leaving mid-run: `coop` sends
## `player_joined` / `player_left` and Flow adds a wizard at the start room's spawn for
## that slot, or removes it (the run goes on; nobody waits for anyone).
##
## A room's fight (boss OB2a, decision 31): the enemies the run's map puts in it (`run_room_filled`,
## ids of `EnemyBase.FOLDERS`: enemies and bosses; rooms hold layout only), standing once the first
## wizard's own body steps onto it (below). A boss stands at its enemy spawns as the fight starts, so
## its intro opens on a body that is there and drawn. Every other one **spawns in** (enemy spawning
## EA3, docs/milestones/enemy-spawning.md): `_stand_enemy` picks its style (`SpawnStyle.pick`: the
## enemy's own, else the room's biome's, else `rise`; spawn styles AS2) and sets it to `Actor.spawn`
## for that style's seconds and id before it enters the tree, so it is not there yet (no hurt shape,
## no touch, no step of its own) while Feel draws a mark and its body rising out of it; a phase's adds
## spawn in too. They come **in groups as the room gets quiet** (EA5: the fight's queue,
## `RoomSpawning`), at the pace the run tells with the room (a group's cost, the cost standing that
## calls the next, the seconds between a group's bodies): the first group as the fight starts; the
## next only once the cost of the room's enemies standing or spawning drops to the refill, never by a
## timer. A group stands at the spawns farthest from every standing wizard (none over a hole nor
## within `RoomSpawning.NEAR` of one), stacked where one is used again (`stacked_position`) and kept on
## clear ground. An id that cannot stand is dropped, so the room is never stuck. When the queue is
## empty and nothing it must beat stands in the room, `room_cleared`.
##
## The run's end: when every wizard is down, a timer of RESTART_DELAY seconds runs, then the party
## goes back to the hub (connected biomes CB7, decision 14), nothing of the run coming along; the
## portal home of the boss's room ends it there too, won. Either way the party departs first
## (`departure`, a `Departure`: Departure.TICKS while the run steps on), so the HUD's cover is
## black before the hub is made, and it stays black until the hub stands (`_cover_held`,
## `_hub_stands`; owner, 2026-11-19).
##
## Staffs (staffs A6a, docs/milestones/M2-staffs.md; living staffs H3; owner 2026-11-01: one
## staff file per setup, used as it is): every wizard gets the hands of its run's mode
## (`staffs_for_mode`), straight from the registry under `wizard`, never copied or changed: in
## Play and the hub the first two basic staffs of STARTER_HEADS on RB and RT (`content/wizard/staffs/`,
## each its own head; START_HANDS, items I2: the other two hands empty). The build channel plays no part. With them the mode's
## cards (`start_cards_for_mode`; Play's `start_cards`: A `dash`, X `bolt`, Y and B empty),
## which the wizard builds itself; flow never touches a spell.
##
## Each mode's setup (owner, 2026-11-05): a new wizard gets the mode's staffs, start cards and
## card bag (the cards it may build with, counted: `bag_for_mode`, card id to copies, handed over
## with `seat_wizard`; items I3): Play and the hub alike one `dash` and one `bolt` (PLAY_BAG,
## `play_bag`: each entry a copy; owner, 2026-11-19: the hub no longer hands out every card). The
## start cards come with their staffs, beside the bag.
##
## The command `all_cards_requested` (the HUD's cheat code, typed on the keyboard or pressed on a
## gamepad; owner, 2026-11-19) fills the card bag of the wizard of the seat that sent it, and no
## other, with Inventory.DEV_COPIES of every card, and gives it one of every relic it holds none of
## (run loop RL7a: the relics that shape spells are tried there before their chest lines come), at the
## tick's start (`_on_all_cards_requested`); outside the hub it does nothing. It lasts
## as long as that hub: a run from the stone takes the cards along (the whole player), and the hub
## begun again after a run hands out its own bag again.
##
## The intro (living staffs H6, `intro.gd`): on a new save (`save`, the chosen slot's `SaveFile`,
## `save_slot_chosen`, has no INTRO_SEEN flag) Play shows the intro first (state INTRO): one staff dropped per joined player,
## skippable by any of them; when it ends or is skipped the save is marked and the run starts.
## It plays only for people: off (`intro_enabled` false) when the run is automated
## (`CommandLine.automated()`: a test script is the main loop, or the game was started with its own
## arguments, the web page's `args` included: the 4-bot test, the stress run, the replay runs).
##
## Loading (owner, 2026-10-29): Play and the hub first do the work that must be ready before a
## room (`play_tasks`, LoadTasks) behind the loading screen (state LOADING), through
## `core/loading` (the autoload `Loading`, which sends the events the HUD's screen is drawn from);
## then the intro or the run starts. Today that work is the shader warm-up
## (`core/projectiles/shader_warmup.gd`), the sound effects' (`core/audio/sound_warmup.gd`) and the
## shared page, once a session; with nothing to do Play starts at once.
## `play_load_requested` does the same work ahead of a run that cannot wait at its start (one two
## machines start together: a load takes each its own time, and the run must begin on the same
## tick on both).
## To load something more before playing, add a LoadTask in `play_tasks`. It is off
## (`loading_enabled` false) only when a test script is the main loop; the automated runs (the
## four-bot and stress runs) load like a player, and wait for `room_entered`.
##
## The hub (docs/milestones/online-lobby.md, L1): `hub_requested` (the main menu's Play) starts a run
## in the hub room (`hub`), an island in the void where players join and leave as they like (coop's
## `player_joined` / `player_left`, at the room's spawns), try their staffs on the room's dummies,
## and are hurt by hits as anywhere, but a wizard downed there stands up by itself at full health
## `RoomBase.stand_up_after` seconds later (owner, 2026-11-13: duels between parties and test builds
## without consequences), and everyone down restarts nothing. Its wizards
## have Play's staffs (two, RB and RT: START_HANDS; items I2 took the `dev` staff off RT, the
## premade staffs of items I6 replace it, built on the `dev` staff, content/items: the cheat code's since hub awakening HA-C),
## Play's start cards, and Play's bag (above). Its teleporter stone (a
## prop of the role `run_start`, stood on where its area is) is lit while every wizard stands on it:
## counted each tick and whenever a wizard joins or leaves (`hub`, `HubRules`), told by
## `start_stone_changed`, the stone asked to enter `lit` or `unlit` to match, so its look and cue
## are the prop's (props W8).
## The command `run_requested` (a seat's A on the lit stone, from the HUD) starts the party's
## departure at the tick's start, and a run Departure.RISE_TICKS + Departure.TICKS later (the
## party's beams of light, then the screen black over the hub, `run_departure_changed`, as the
## biome takes a second or more to build), every wizard going in as the player it is: every bag, its staffs with their cards and
## its hands (owner, 2026-11-13: what a run's start takes along is the whole player; items
## I4, `start_run`'s `party`, a `PartyLoadout` of each wizard's `PlayerLoadout`); that run's end
## (everyone down) brings everyone back to the hub with nothing of the run, its staffs neither
## (owner, 2026-11-10: the hub is the arsenal a run's tools are picked from). A run started by
## `play_requested` restarts as before.
##
## Rooms (props W8a/W8c, docs/milestones/props.md): a run builds its room's layout once
## (`RoomBase.build()`) and reads what is where from that instance, the one it shows (`RoomPlaces`:
## spawns, doors, placements, zones, its size). The placements' stand-ins and the zones are taken out
## (`RoomPlaces.strip`), and the room's contents stand the real bodies (`contents`, `RoomContents`:
## props and dummies alike, by their data). The items it places (an `ItemStandIn`'s: items I6) are
## no bodies: Flow hands them to the Items area as the room starts (`room_items_placed`). The hub's
## rules (`hub`, `HubRules`) read the props by what they are (`PropBase.role`), never by id.
##
## Back to the main menu (`main_menu_requested`, the pause menu's "Main menu"): `stop_run`, so the
## world goes and Flow is idle, then the services are renewed as at a run's start
## (`Tick.begin_run`), so nothing of the run steps under the menu; the HUD shows the menu again, and
## the frames service and net/ end their part themselves. Not a command: only this machine leaves.
##
## A boss's intro (docs/milestones/boss-intro.md): as a room's fight starts
## (`_open_boss_intro`), the first boss with an intro among the room's own enemies (`EnemyBase.boss_intro`; never a phase's adds) stops the game on
## that tick (`boss_intro`, `BossIntroHold`), when the run's rules have intros on
## (`SessionRules.boss_intros`, off for automation where `intro_enabled` is). The command
## `boss_intro_next_requested` (any seat's A, from the HUD) turns its pages; past the last the game goes
## on. It closes by itself when its boss leaves the tree (a step that runs through its stop: Flow's
## own does not run while the game is stopped) or the last seat leaves, and goes with the room's
## enemies. Presses made while it stood still, and on the tick it closes, are dropped
## (`Frames.drop_presses`), so a staff pressed during it casts nothing as the fight starts. A boss with
## an entrance (`EnemyBase.entrance`, `entrances`) lies asleep until a player is near and comes in first:
## its intro opens once it stands.
##
## A run's new world waits for its screens (`screen_wait`, `ScreenWait`; the owner, 2026-12-15: "the
## run starts when the screen goes"): made in `start_run`, it stands stopped (`Sim.WORLD_SHOWN`, its
## picture drawn on) while the run's rule `SessionRules.screen_waits` is on (off for automation), until
## a seat with a wizard sends `world_shown_requested` (the HUD's loading screen, once its machine's
## view has drawn the world; any seat's machine, the owner's of 2026-12-16), or a step through its stop
## finds no wizard left or QUIET_MOST ticks passed.
##
## The party's way to a chamber run's next place (`journey`, `JourneyHold`; docs/milestones/journey-map.md): as
## `ChamberDoors` moves it into a later place, the game stops (`Sim.JOURNEY`, its picture drawn on) until any seat
## sends `journey_walked_requested`, or its limit in ticks. At a run's start only the view is told
## (`journey_opened`): the world waits for its screens.
##
## Modes: `mode` says which run this is: MODE_RUN (a run in a biome, below) or MODE_HUB (above).
##
## A biome (connected biomes CB3, docs/milestones/connected-biomes.md, "Room life"): a run is one
## walkable world of rooms joined by bridges (`BiomeMap`, laid by `biome`, a
## `BiomeWorld`), each room with its fight (`RoomFight`), its state Flow's (`life`, `RoomLife`). The
## party starts in its start room (room 0, `Events.FIRST_ROOM`) and goes anywhere. A room's fight
## starts as the first wizard's own body steps onto it (`room_entered` of that room, the first time):
## its bosses stand, the rest spawn in at its pace, and its mouths seal one way (nothing inside leaves,
## a wizard outside walks in); with its last enemy down it is cleared (`room_cleared`) and opens. A
## room's fight is what no seat drives standing in it (`Actor.room`): a possessed enemy leaves its room
## (cleared without it) and fights for the room it ends in, which never seals again once cleared.
## Each place sleeps while nothing acts in it (`RoomLife.wake`). A gated room (connected biomes CB7,
## `gates`, `GatherDoors`: a challenge room's gather door, the boss's gate) is shut until every standing
## wizard is at its door (the gate also while a sealed fight holds a wizard), and then the party comes
## in together (the gate: everyone, downed or far away); its boss's intro opens as it is entered. The
## boss's room cleared opens the portal home: every standing wizard in it wins the run, back to the hub;
## everyone down loses it, back to the hub too. A test plays a map of its own (`start_biome`), or a
## room of its choosing pinned as a biome of that room alone (bench/pinned_run.gd).
##
## All timing runs in step(delta), so tests drive it with fixed deltas.

const EventsScript := preload("res://core/events/events.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const FramesScript := preload("res://core/sim/frames.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const PlayerScript := preload("res://gameplay/player/player.gd")
const DownedScript := preload("res://gameplay/player/downed.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const DefaultWizardScene: PackedScene = preload("res://content/wizard/base/wizard.tscn")
const IntroScript := preload("res://gameplay/flow/intro.gd")
const LoadingScript := preload("res://core/loading/loading.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const SoundWarmupScript := preload("res://core/audio/sound_warmup.gd")
const SharedPageTaskScript := preload("res://core/loading/shared_page_task.gd")
const ShapesTaskScript := preload("res://core/loading/shapes_task.gd")
const LoadTask := preload("res://core/loading/load_task.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const PLAYER_SLOTS: int = 4
## The longest a wizard is kept for its lost player, in ticks at 60 a second.
const KEPT_MOST: int = 60 * 60 * 5
## The rooms' registry folder.
const ROOM_FOLDER: StringName = &"rooms"
## The room kinds' registry folder (a biome's rooms' kinds: their doors, connected biomes CB7).
const ROOM_KIND_FOLDER: StringName = &"room_kinds"
## The registry folder of the spell cards (the elements a secret rock may open to, connected biomes
## CB11), and the chance's purpose its element is rolled by on a map made by hand (`_gate_by_rules`; the
## generator rolls every made map's, open-world OW4).
const SPELLS_FOLDER: StringName = &"spells"
const SECRET_PURPOSE: StringName = &"secret_element"
## The roll of which trick a run's first Magician's room plays (`_tricks_for`).
const TRICK_PURPOSE: StringName = &"trick_kind"
## The run's chance the biome's keys are counted under, and each key's room is picked under (keyed by
## the key).
const KEY_COUNT_PURPOSE: StringName = &"key_count"
const KEY_PURPOSE: StringName = &"key_room"
## The registry folder of the run definitions (content/runs).
const RUN_FOLDER: StringName = &"runs"
## The run a run of rooms is unless `run_id_to_play` says otherwise (a run definition's id,
## content/runs).
const DEFAULT_RUN_ID: StringName = RunKinds.DEFAULT
## The two spells every wizard starts with: A is a fire bolt (M1's bolt plus burn), B a plain bolt.
## The cards each staff starts with in Play: A, X, Y, B (owner, 2026-11-05: dash and a bolt).
const DEFAULT_START_CARDS: Array = [[&"dash"], [&"bolt"], [], []]
## Play's bag: the cards a Play wizard may build with (owner, 2026-11-05), one copy an entry (items I3).
const PLAY_BAG: Array[StringName] = [&"dash", &"bolt"]
## The hub's room (which dummies it stands is its scene's, `RoomPlaces.dummies`).
const HUB_ROOM_ID: StringName = RoomBase.HUB
## The zone of a biome room's template where its portal home opens (connected biomes CB7; none: the
## room's middle), and how much clear ground round its middle it wants.
const ZONE_PORTAL: StringName = &"portal"
const PORTAL_GROUND: float = 16.0
## How far behind each other a saved run's wizards arrive in the room it goes on in, in pixels.
const GO_ON_SPREAD: float = 24.0
## Where a seat's pick of staffs lies from its chest (`room_staffs_due`): a step below it.
const STAFF_PICK_STEP: Vector2 = Vector2(0.0, 28.0)
## How far past its room's own chest a level's early chest lies (`ChamberRules.early_chest`).
const EARLY_CHEST_STEP: Vector2 = Vector2(0.0, 40.0)
## How far from the last gate's middle each brought wizard is put (open-world OW12; inside its floor,
## `GatherDoors.PORTAL_SIZE`).
const LAST_GATE_SPREAD: float = 10.0
## Why a rift shard's use is refused (open-world OW13, `_refuse_pocket`): the shard is laid back down.
const POCKET_REFUSED: String = "You can't open a rift here."
## The run modes (`mode`): a run in a biome, the hub.
const MODE_RUN: StringName = &"run"
const MODE_HUB: StringName = &"hub"
## The cue played on every standing wizard in a room as its fight starts (`_enter_biome_room`).
const ROOM_START_CUE: StringName = &"room_start"
## The four basic staffs of Play by button (RB, RT, LB, LT), by id under `wizard`.
const STARTER_HEADS: Array[StringName] = [&"curl", &"star", &"moon", &"crystal"]
## How many of STARTER_HEADS a wizard of Play and the hub holds, from RB on: two, RB and RT; the
## other hands are empty (items I2, owner 2026-11-13: players start with two staffs).
const START_HANDS: int = 2
## Where the enemies stand: round the room's enemy spawns in turn; a spawn used again puts the next
## one a step further along the diagonal (SPAWN_STACK_DEPTH steps, then a lap to the side).
const SPAWN_REPEAT_OFFSET: Vector2 = Vector2(14.0, 14.0)
const SPAWN_STACK_DEPTH: int = 3
## The spawn style (an id of content/spawn_styles) a prop an add leaves behind comes back in.
const LEFT_STYLE: StringName = &"fade"
## How far a grave keeps off the portal home's middle (px): the portal's half and its stone's.
const GRAVE_OFF_PORTAL: float = 40.0
## And off the place a boss's drops land round.
const GRAVE_OFF_DROPS: float = 36.0
## How far from its place in the room the portal home may open (px), and how far its middle keeps off an
## item or a body (its half and a chest's), off a boss's drops and off another portal or a way out.
const PORTAL_REACH: float = 192.0
const PORTAL_OFF_ITEM: float = 38.0
## Half of what it covers of the floor, its torn edge with it, and what a reward's chest covers, from its spot.
const PORTAL_HALF: Vector2 = Vector2(38.0, 30.0)
const CHEST_COVERS: Rect2 = Rect2(-14.0, -28.0, 28.0, 28.0)
const PORTAL_OFF_DROPS: float = 48.0
const PORTAL_OFF_PORTAL: float = 56.0
const SPAWN_LAP_OFFSET: Vector2 = Vector2(-14.0, 14.0)
## Seconds from the last wizard going down until the room restarts (under 3).
const RESTART_DELAY: float = 1.5
## Extra room around the hub's scene where projectiles may still fly, in pixels.
const PROJECTILE_MARGIN: float = 32.0
## Name of the world node.
const WORLD_NAME: String = "Arena"
## The intro's node name, and the save flag set once it has been seen (or skipped).
const INTRO_NAME: String = "Intro"
const INTRO_SEEN: StringName = &"intro_seen"
## The most bodies a room's queue may stand at one call (a boss and its partners): it calls none with fewer
## actor ids free.
const TOGETHER_MOST: int = 4
## The loading bar as a departure's world is made (`_tell_made`): its units, the share of them for laying the
## biome's pieces (the rest: the world put in the tree), and how many children go in between two tellings.
const MADE_UNITS: int = 1000
const LAY_SHARE: float = 0.7
const CHILDREN_A_TELLING: int = 50

enum State { IDLE, RUNNING, INTRO, LOADING }

## Not state: services, caches and scratch, set up again (core/sim/README.md).
const DERIVED: Array[StringName] = [&"events", &"registry", &"frames", &"combat", &"projectiles", &"spells", &"actors", &"world_parent", &"intro", &"loading", &"world", &"save", &"slots", &"_places", &"_layout", &"_layout_of", &"_asking", &"_resumes", &"_kind_before", &"_chosen_map", &"_chosen_fights", &"_chosen_reveal", &"_chosen_shown", &"_chosen_props", &"_cover_held", &"_departure_told", &"_rising_told", &"_driven", &"_driven_all", &"_world_xf", &"_world_inv", &"_party_points", &"_ids_scratch", &"_move_spots", &"_pocket_rooms", &"_rested_in", &"_rested_for", &"_woken"]
## State as who they point at: other bodies, never entered (core/sim/README.md).
const REFS: Array[StringName] = [&"_enemies", &"_wizards"]
## Not state: the functions that only make what is drawn (core/sim/README.md, "The line"): the
## room's camera.
const VIEW: Array[StringName] = [&"_add_camera", &"_add_camera_over", &"_make_current", &"_make_current_later"]

## Why Flow needs no renewing at a run's start (core/sim/sim_area.gd, `fresh_because`).
const FRESH_BECAUSE: String = "it starts the run: start_run sets the run's members itself"

## The services. Only tests set these, before adding the node; otherwise the
## autoloads are used.
var events: EventsScript = null
var registry: RegistryScript = null
var frames: FramesScript = null
var combat: CombatScript = null
var projectiles: ProjectileManagerScript = null
var spells: SpellsScript = null
## The actor table (a biome's waking: `RoomLife.wake`).
var actors: ActorsScript = null
## Where the world goes. Only tests set this; otherwise the world becomes the
## current scene (the main menu is freed).
var world_parent: Node = null
## The world's global transform and its inverse, kept as it is shown (`_show_world`) and after a
## restore: what places are carried between the world and the room's pixels by (`_world_local`,
## `_world_global`), so the tick's steps read no node's transform (perf plan change 4). The world never
## moves while it is shown.
var _world_xf: Transform2D = Transform2D.IDENTITY
var _world_inv: Transform2D = Transform2D.IDENTITY
## What the next run is made of, by registry id. Later features (a loadout)
## set these; the runs, rooms, enemies and spell components themselves are content found by folder,
## so a new one needs no change here. `run_id_to_play` is the run definition a run of rooms begins
## (its rooms and what stands in them are its map's): state, for the hub's run switch changes it
## (`RunSwitch`), said to the frames service (`_run_kind_now`) and taken back from the run's rules
## (`_take_run_kind`, chamber runs CH1c). `wizard_scene` is the wizard every player gets (its art is in
## the scene). The start recipes are component ids (a recipe as in `core/spells`).
var run_id_to_play: StringName = DEFAULT_RUN_ID
var start_cards: Array = DEFAULT_START_CARDS.duplicate(true)
## Play's bag (PLAY_BAG unless a test sets another).
var play_bag: Array[StringName] = PLAY_BAG.duplicate()
var wizard_scene: PackedScene = DefaultWizardScene
## Whether Play may show the intro (see the class doc), and the save it is remembered in: the save
## slot chosen last (`save_slot_chosen`, opened from `slots`; null: none chosen, or a player joining
## another's game, so no intro).
var intro_enabled: bool = true
var save: SaveFile = null
## The save slots' catalogue (core/save); tests give their own before adding the node.
var slots: SaveSlots = null
## The intro on show (null when none), and who pressed Play.
var intro: IntroScript = null
var _intro_requester: int = 0
## Whether Play loads `play_tasks` behind the loading screen first, and the loading service.
var loading_enabled: bool = true
var loading: LoadingScript = null

var state: State = State.IDLE
## The world of the run in progress (null before the first Play).
var world: Node2D = null
## The id of the room of the run in progress.
var room_id: StringName = &""
## The mode of the run in progress, or of the next one (MODE_RUN when idle).
var mode: StringName = MODE_RUN

var _starter: int = 0
var _room: RoomBase = null
## The wizard scene the run in progress started with (joiners get the same one).
var _wizard_scene: PackedScene = null
var _enemies: Array[Node] = []
var _wizards: Array[Node2D] = []
## Scratch: by seat, the body it drives now (`_driven_bodies`), without those gone and with them: a list of
## its own each, so both may be held at once.
var _driven: Array[Node2D] = []
var _driven_all: Array[Node2D] = []
var _downed: Array[bool] = [false, false, false, false]
var _restart_left: float = -1.0
## By seat: seconds until that seat's downed wizard stands up by itself (`RoomBase.stand_up_after`,
## the hub), or -1 for none counting.
var _stand_up_left: Array[float] = [-1.0, -1.0, -1.0, -1.0]
## What is where in the room shown (read from the layout built for this run; worked out from it: a
## joining machine builds the same room by the same `start_run` before a snapshot, so nothing
## rebuilds it).
var _places: RoomPlaces = RoomPlaces.new()
## The bodies its placements stand and the hub's rules (props W8c).
var contents: RoomContents = RoomContents.new()
## The props of the rooms not laid that hold no actor id.
var far_props: FarProps = FarProps.new()
var hub: HubRules = HubRules.new()
## The hub's run switch (chamber runs CH1c, `run_switch.gd`; for the trial, deleted after it).
var run_switch: RunSwitch = RunSwitch.new()
## The hub's islets (meta progression MP7, `HubIslets`): laid from the meta's islets raised, a raising
## played on the tick.
var islets: HubIslets = HubIslets.new()
## The hub's Armory (run loop RL8, `armory.gd`): each seat's pick of a starter build, the stands, and
## what a run from the stone takes along (each seat's build, never the hub's own staffs or bag).
var armory: Armory = Armory.new()
## The hub's rack (kept staffs KS4, `staff_rack.gd`): who takes which of the save's staffs along.
var rack: StaffRack = StaffRack.new()
## The hub's bag for trying builds (`hub_bag.gd`, meta progression MP9b): every wizard in the hub lent
## copies of every unlocked card, and of each card built at the blueprint table since the hub began.
var hub_bag: HubBag = HubBag.new()
## The tome's shares built in the hub since it began, by stat (meta progression MP10, `WizardSection`,
## heard as `meta_built`), and the wizard shares of the pacts turned on (less those turned off) there
## since (MP13b, `pact_turned`): handed to a wizard stood in the hub after them (`PlayerController.hub_shares`),
## which the hub's start's ruling has not. Empty in a run (its ruling has every rank).
var tome_built: Dictionary[StringName, int] = {}
## The party's departure (`departure.gd`): to a run from the hub's stone, to the hub at the run's end.
var departure: Departure = Departure.new()
## Not state (DERIVED): the HUD's cover is held black over a return to the hub after its
## departure is over, until the hub stands (a run's start of its own, sent by the frames service:
## a step later, or later still on a machine playing another's run live); and what was last told.
var _cover_held: bool = false
var _departure_told: bool = false
## Whether the party's rise was last told rising (`party_rising`): what was told, not state (DERIVED).
var _rising_told: bool = false
## The adds standing, each with the body that called it (boss plan OB13).
var adds: RoomAdds = RoomAdds.new()
## The calls whose adds still come one after another, and the adds that circle their caller.
var adds_calls: AddsCalls = AddsCalls.new()
var adds_circles: AddsCircles = AddsCircles.new()
## The pieces of each body that burst, by the body they burst from (`EnemyPhase.bursts`): when the last
## of a line falls, its payoff is told (`burst_paid`).
var bursts: BurstLines = BurstLines.new()
## The boss's intro of the room (docs/milestones/boss-intro.md, `BossIntroHold`).
var boss_intro: BossIntroHold = BossIntroHold.new()
## The run's own ending (the wizard's castle CS9, `EndingHold`).
var ending: EndingHold = EndingHold.new()
## A trial's bosses, which fall by themselves (`FallenBoss`).
var fallen_boss: FallenBoss = FallenBoss.new()
## The boss that meets the party where the last one fell (`BiomeMap.last_foe`).
var last_foe: LastFoe = LastFoe.new()
## The door to that last boss's fight, told to the HUD (no state).
var last_fight_door: LastFightDoor = LastFightDoor.new()
## The bosses still asleep or on their way in (`BossEntrances`).
var entrances: BossEntrances = BossEntrances.new()
## A run's new world waits for its screens (`ScreenWait`; the owner, 2026-12-15).
var screen_wait: ScreenWait = ScreenWait.new()
## The party's way from one place of a chamber run to the next, seen (docs/milestones/journey-map.md, `JourneyHold`).
var journey: JourneyHold = JourneyHold.new()
## A biome's world (connected biomes CB3; its map is the state), its rooms' life, and what the
## run in progress was started with (its map and fights: the run area's, or a test's own,
## `_biome_given`).
var biome: BiomeWorld = BiomeWorld.new()
var life: RoomLife = RoomLife.new()
## Which of the biome's pieces are laid round the party (open-world OW10a, `PieceLaying`): its
## freeing counts and first layings are state; `biome` lays what it says at a tick's boundary.
var laying: PieceLaying = PieceLaying.new()
## The party's bodies' places each tick, for the laying (scratch, DERIVED).
var _party_points: PackedVector2Array = PackedVector2Array()
var _ids_scratch: PackedInt32Array = PackedInt32Array()
## Where the moves that wait for their props this tick go (`_ready_to_move`), emptied at its close
## (`_lay_far_props_for_moves`; scratch, DERIVED).
var _move_spots: PackedVector2Array = PackedVector2Array()
## The dormant bodies by piece, as the layings rested them (`_rest_bodies`, derived): a laying wakes the
## bodies of the pieces it laid from these, never walking the world's dormant bodies. Good while the
## table's dormancy changed by the layings alone (`Actors.dormancy_changes` is `_rested_for`): any other
## change (a restore, a resting body that died) lists them again from every body.
var _rested_in: Array[PackedInt32Array] = []
var _rested_for: int = -1
## Scratch: the ids a laying wakes.
var _woken: PackedInt32Array = PackedInt32Array()
## Scratch: every wizard's body's room this tick (the pockets' close, `_step_pockets`).
var _pocket_rooms: PackedInt32Array = PackedInt32Array()
## A biome's gather doors: its gated rooms' doors (a challenge room's, the boss's gate) and the portal
## home (connected biomes CB7, `GatherDoors`).
var gates: GatherDoors = GatherDoors.new()
## A biome's key doors, secret rocks and keys (connected biomes CB11, `LockDoors`).
var locks: LockDoors = LockDoors.new()
## A biome's gates by rule and which are passed (open-world OW4, `Gates`): its key doors and rocks are
## `locks`'.
var passed_gates: Gates = Gates.new()
## A biome's band gates: thorn vines, heavy blocks, dark ways and holes across the bridges into the
## rooms they gate (open-world OW5b, `BuildGates`): its state (burnt, slid, lit) is Flow's, its bands
## laid from the map.
var build_gates: BuildGates = BuildGates.new()
## A biome's puzzle rooms (open-world OW6, `PuzzleRooms`): a beam and mirrors board or a rune grid in
## each room of a puzzle kind, rolled as the biome begins; its state is Flow's, its boards laid from the
## map. A puzzle solved clears its room (its reward: a sigil or a relic, `room_rewards_due`).
var puzzles: PuzzleRooms = PuzzleRooms.new()
## The Magician's rooms (docs/milestones/magician.md, `TrickRooms`): his trick's state is Flow's, its
## stage laid from the map. A trick played clears its room and pays each player (`trick_rewards_due`).
var tricks: TrickRooms = TrickRooms.new()
## Who lives in the castle's big teacup (docs/milestones/wizards-castle.md, `CupLodger`): where, who, and whom it has
## given to are Flow's state; its gifts are Rewards' (`lodger_gift_due`).
var lodger: CupLodger = CupLodger.new()
## A biome's islands across a gap (docs/milestones/across-the-void.md, `Isles`): warded until their room
## is cleared, then open to whoever can cross, then bridged for everyone.
var isles: Isles = Isles.new()
## The floors that give way in a fight (a boss's, `EnemyPhase.breaks`).
var floor_breaks: FloorBreaks = FloorBreaks.new()
## The teleports from the held Y map and their hints (the owner, 2026-11-19; `MapTeleport`).
var teleports: MapTeleport = MapTeleport.new()
## The short fade round every far move of a wizard (the owner, 2026-12-13, `MoveFade`): its view dark
## while its place is laid and it is moved.
var fades: MoveFade = MoveFade.new()
## A biome's boss gate's invitation to the wizards it did not bring in (open-world OW12, decision 17,
## `BossJoins`): the prompt and the teleport in, until the seal.
var boss_joins: BossJoins = BossJoins.new()
## Each biome's scale, fixed as it is first entered (open-world OW12, decision 16, `WorldScaling`).
var world_scaling: WorldScaling = WorldScaling.new()
## A biome's secret runes: the secret rooms reached by a rune, no bridge (the owner, 2026-11-20;
## `SecretRunes`).
var runes: SecretRunes = SecretRunes.new()
## Who joins a run that is going, and as which wizard (the owner, 2026-12-30; `WizardJoins`).
var joins: WizardJoins = WizardJoins.new()
## The joins between a world's biomes (open-world OW11b): sealed until their biome's boss falls,
## hidden ones held unlaid until both their bosses are down (`WorldJoins`).
var world_joins: WorldJoins = WorldJoins.new()
## A chamber run's doors: the vote at them and the move on (step CH1d, `ChamberDoors`; off on any
## other map).
var chamber_doors: ChamberDoors = ChamberDoors.new()
## The world's pocket worlds (open-world OW13): shut until their portal opens (a secret room's, a rift
## shard's), walked into and out of by their portals, closed for good once cleared and empty
## (`PocketWorlds`).
var pockets: PocketWorlds = PocketWorlds.new()
## The party's map: the rooms seen (connected biomes CB9, `PartyMap`), and how far past a room entered
## the run's map shows (the run stat `map_reveal`, as the run began; a test's own biome: 0).
var party_map: PartyMap = PartyMap.new()
## The props the run stands in its rooms besides their layouts' (meta progression MP8: the folk's cage;
## `RunProps`, from the run area's `run_prop_placed`), each as its room is first entered.
var run_props: RunProps = RunProps.new()
## Where the bosses that are buried lie, and what is still to stand there (`EnemyBase.burial`).
var graves: Graves = Graves.new()
## The broken props that rise again while their room's fight lasts (`RoomBase.regrowth`).
var regrowth: Regrowth = Regrowth.new()
## The props a boss's phase is setting, each in its turn (`EnemyPhase.props`).
var prop_calls: PropCalls = PropCalls.new()
## The props that answer the party as a room's fight is won (`PropStates.on_cleared`).
var room_answers: RoomAnswers = RoomAnswers.new()
var _biome_reveal: int = 0
## The room kinds the party's map shows from a biome's start (their `RoomKind.shown_by` run stat above
## 0 as the run began: the perks Cartographer and Dowsing Rod, meta progression MP14), sorted.
var _biome_shown: Array[StringName] = []
var _biome_start: BiomeMap = null
var _biome_fights: Array[RoomFight] = []
var _biome_given: bool = false
## The room's layout in the world, and the room it is of (a joining machine built the room the run
## started in: a snapshot taken in a later room lays that room's out again, `rebuild_derived`).
var _layout: Node = null
var _layout_of: StringName = &""
## The saved run being continued, while its start is made; null for any other. Not state.
var _resumes: RunCheckpoint = null
## The run kind to play that a saved run chosen put aside, till it goes on (`_kind_back`); empty: none. Not state.
var _kind_before: StringName = &""
## Scratch: the run area's answer to `run_begun` (`run_room_filled` for each room, then
## `run_biome_chosen`), taken only while Flow asks for it (`_asking`, `_ask_for_rooms`) and read
## by the same call.
var _asking: bool = false
var _chosen_map: BiomeMap = null
var _chosen_fights: Array[RoomFight] = []
var _chosen_reveal: int = 0
var _chosen_shown: Array[StringName] = []
var _chosen_props: RunProps = RunProps.new()
## The party a run from the stone takes back to the hub when its map could not be made after the hub
## went (`PartyLoadout` bytes; empty: none): what a run starting now takes along (`_party_now`) until
## the hub starts again, so every wizard comes back as it went.
var _party_back: PackedByteArray = PackedByteArray()
## What each seat's wizard held as its player left mid-run, given back as it joins again (the
## owner, 2026-11-19: `LeftPlayers`).
var left_players: LeftPlayers = LeftPlayers.new()
## By seat, a bit: the seats whose kept loadout in `left_players` is what they left the hub with, its
## Armory pick in it (the owner, 2026-12-04: kept until they come back, through every restart of the
## hub and every run between): they ride in every party a start takes along (`_with_parked`) and are
## kept again as it starts (`_park`). A seat that left a run, or came back, is not parked.
var _parked: int = 0


func _ready() -> void:
	# The tick steps it (core/sim/tick.gd, core/sim/sim_area.gd).
	# Its intro's watch runs through the intro's own stop, when nothing else of Flow steps.
	SimArea.join(self, &"Flow").steps(&"Flow", step).steps(&"Flow", _watch_boss_intro, [BossIntroHold.STOP]).steps(&"Flow", _watch_screen_wait, [Sim.WORLD_SHOWN]).steps(&"Flow", _watch_journey, [Sim.JOURNEY]).steps(&"Flow", _step_ending, [EndingHold.STOP]).fresh_because(FRESH_BECAUSE)
	if slots == null:
		slots = SaveSlots.new()
	# Read from its file now: a step that keeps the run asks it (`_tell_checkpoint`).
	Replay.build_of()
	if _is_automated():
		intro_enabled = false
		# Nobody is there to press A: the runs this machine starts have no boss intros (a rule, so
		# a replay of such a run plays back the same anywhere).
		SessionRules.machine().boss_intros = 0
		# Nor a screen to wait for: its runs start at once (a rule, as the intros).
		SessionRules.machine().screen_waits = 0
	if CommandLine.scripted():
		loading_enabled = false
	if events == null:
		events = EventBus.of(self)
	if registry == null:
		registry = get_node_or_null("/root/Registry") as RegistryScript
	if frames == null:
		frames = get_node_or_null("/root/Frames") as FramesScript
	if combat == null:
		combat = get_node_or_null("/root/Combat") as CombatScript
	if projectiles == null:
		projectiles = get_node_or_null("/root/Projectiles") as ProjectileManagerScript
	if spells == null:
		spells = get_node_or_null("/root/Spells") as SpellsScript
	if actors == null:
		actors = get_node_or_null("/root/Actors") as ActorsScript
	if frames != null:
		frames.set_party_source(_party_now)
		frames.set_run_source(_run_kind_now)
	boss_intro.events = events
	screen_wait.events = events
	journey.events = events
	journey.staffs_held = func() -> Array[StringName]: return JourneyHold.staffs_of(_party_of(), PLAYER_SLOTS, &"")
	ending.events = events
	fallen_boss.events = events
	last_fight_door.events = events
	gates.events = events
	locks.events = events
	passed_gates.events = events
	build_gates.events = events
	puzzles.events = events
	tricks.events = events
	lodger.events = events
	lodger.on_ground = _on_ground
	tricks.scarf.stand = _stand_knot
	tricks.scarf.let_go = _let_go_knot
	isles.events = events
	floor_breaks.events = events
	teleports.events = events
	fades.events = events
	boss_joins.events = events
	runes.events = events
	world_joins.events = events
	pockets.events = events
	chamber_doors.events = events
	chamber_doors.kind_of = _kind_of
	if events == null:
		push_warning("Flow: the Events autoload is missing, so the game cannot be started.")
		return
	events.play_requested.connect(_on_play_requested)
	events.hub_requested.connect(_on_hub_requested)
	events.saved_run_asked.connect(_on_saved_run_asked)
	events.run_checkpoint_chosen.connect(_on_run_checkpoint_chosen)
	events.run_continue_requested.connect(_on_run_continue_requested)
	events.save_slot_chosen.connect(_on_save_slot_chosen)
	events.main_menu_requested.connect(_on_main_menu_requested)
	events.play_load_requested.connect(_on_play_load_requested)
	# Commands, heard at the tick's start (core/events, online-ready N2).
	events.listen(&"run_requested", _on_run_requested)
	events.listen(&"boss_intro_next_requested", _on_boss_intro_next_requested)
	events.listen(&"ending_skip_requested", _on_ending_skip_requested)
	events.listen(&"world_shown_requested", _on_world_shown_requested)
	events.listen(&"journey_walked_requested", _on_journey_walked_requested)
	events.listen(&"all_cards_requested", _on_all_cards_requested)
	events.listen(&"map_teleport_requested", _on_map_teleport_requested)
	events.listen(&"boss_join_requested", _on_boss_join_requested)
	events.listen(&"wizard_pick_requested", _on_wizard_pick_requested)
	events.listen(&"wizard_keep_requested", _on_wizard_keep_requested)
	events.listen(&"run_give_up_requested", _on_run_give_up_requested)
	events.listen(&"starter_pick_requested", _on_starter_pick_requested)
	events.listen(&"rack_take_requested", _on_rack_take_requested)
	events.listen(&"dev_spawn_requested", _on_dev_spawn_requested)
	events.listen(&"dev_run_requested", _on_dev_run_requested)
	# Progression's, as it applies the place command that raised it (meta progression MP7).
	events.islet_raised.connect(_on_islet_raised)
	events.meta_built.connect(_on_meta_built)
	events.staff_grown.connect(_on_staff_grown)
	events.pact_turned.connect(_on_pact_turned)
	events.enemy_died.connect(_on_enemy_died)
	events.player_downed.connect(_on_player_downed)
	events.item_drop_requested.connect(_on_item_drop_requested)
	events.player_revived.connect(_on_player_revived)
	events.player_joined.connect(_on_player_joined)
	events.player_left.connect(_on_player_left)
	events.run_room_filled.connect(_on_run_room_filled)
	events.run_stats_ruled.connect(_on_run_stats_ruled)
	events.run_biome_chosen.connect(_on_run_biome_chosen)
	events.run_best_told.connect(ending.rank)
	events.run_prop_placed.connect(_on_run_prop_placed)
	events.adds_requested.connect(_on_adds_requested)
	events.adds_dismissed.connect(_on_adds_dismissed)
	events.burst_requested.connect(_on_burst_requested)
	events.prop_state_changed.connect(_on_prop_state_changed)
	events.props_raise_requested.connect(_on_props_raise_requested)
	events.card_given.connect(_on_card_given)
	events.hit_landed.connect(_on_hit_landed)
	events.props_set_requested.connect(_on_props_set_requested)
	events.floor_break_requested.connect(_on_floor_break_requested)
	events.prop_dig_requested.connect(_on_prop_dig_requested)
	events.floor_touched.connect(_on_floor_touched)
	events.floor_passed.connect(_on_floor_passed)
	events.floor_shoved.connect(_on_floor_shoved)
	events.floor_struck.connect(_on_floor_struck)
	events.pocket_open_requested.connect(_on_pocket_open_requested)


## Advance the intro and the run's end (restart) timer by `delta` seconds; in the hub,
## the stone.
func step(delta: float) -> void:
	if intro != null:
		intro.step(delta)
	contents.forget_gone(actors)
	if departure.due():
		var parts: Array[Callable] = []
		parts.append(_depart.bind(parts))
		_swap_world_in_parts(parts)
		return
	if world != null and state != State.IDLE:
		_crumble_orphans()
		var foes_stand: bool = _foes_stand()
		if not foes_stand:
			if adds_calls.step(delta, _stand_add):
				adds.changed = true
			adds_circles.step(delta)
		_tell_callers()
		# A burst's piece freed with no death told leaves its line (no payoff for it).
		bursts.forget_gone()
		_step_entrances()
		_step_graves(delta)
		if floor_breaks.step(delta, biome):
			TreeLater.lay(_lay_fallen_floor)
		room_answers.step(delta, contents.bodies, prop_calls)
		if not foes_stand:
			_step_regrowth(delta)
			prop_calls.step(delta, contents.bodies, _room_at, actors, events)
	if mode == MODE_RUN and _bosses_fall():
		if fallen_boss.step(TickScript.rate):
			ending.fell_at = fallen_boss.at
			_end_world(0)
	if mode == MODE_RUN and state == State.RUNNING:
		_step_last_foe()
	var ended: bool = mode == MODE_RUN and state == State.RUNNING and _step_biome(delta)
	# Every far move asked its seats' views dark in the biome's step: they darken, or lighten
	# (`MoveFade`), in any state, so a view never stays dark while the run is not running.
	fades.step()
	if ended:
		# The run ended in its step (the portal home): nothing more of it steps.
		return
	_count_stand_ups(delta)
	_count_armory()
	_count_rack()
	if mode == MODE_HUB and state == State.RUNNING:
		_step_islets()
		_count_stone()
		_count_switch()
		_tell_departure()
		return
	if _restart_left < 0.0:
		return
	_restart_left -= delta
	if _restart_left <= 0.0:
		_restart_left = -1.0
		# A run lost goes back to the hub (connected biomes CB7, decision 14). Back in the hub the
		# party is ready for a new run: nothing of the run comes back with it, its staffs neither
		# (owner, 2026-11-10). The hub is the arsenal the next run's tools are picked from.
		_depart_for_hub(false)


## Whether the enemies' time stands still (`StoppedTime`): nobody they called comes and nothing of theirs rises.
func _foes_stand() -> bool:
	return actors != null and actors.stopped.stands(ActorsScript.TEAM_ENEMIES)


## The run is over (lost, or won through the portal home: `victory`): the party departs for the hub,
## which stands Departure.TICKS later behind the HUD's cover (`_depart`), and the outcome is decided
## now (`run_outcome_decided`, MP5d). The run steps on meanwhile.
func _depart_for_hub(victory: bool) -> void:
	if departure.begin(maxi(_starter, 0), Departure.To.HUB, victory):
		# The outcome is decided now (MP5d): what still lies of the run can no longer be taken. The run's own
		# ending has said so as the game stood still for it, and so has the fall of the last foe.
		if events != null and mode == MODE_RUN and not ending.opened and not last_foe.is_beaten():
			events.run_outcome_decided.emit(victory)
		_tell_departure()


## A departure is due: the run starts from the stone (for the seat that pressed, or one still here),
## or the party goes back to the hub, the cover held black until it stands. A run's world is made in
## `parts`, which it adds to (`TreeLater.on_main_in_slices`: the loading screen is drawn between them).
func _depart(parts: Array[Callable]) -> void:
	var to: Departure.To = departure.to
	var won: bool = departure.won
	var seat: int = departure.take()
	if to == Departure.To.RUN:
		_start_run_from_stone(_seat_still_here(seat), parts)
		return
	_cover_held = true
	# The run's outcome (run loop RL9), under the cover and before the hub's restart
	# clears the run: Run ends its tally and tells the run's end and its summary.
	if events != null and mode == MODE_RUN:
		events.run_outcome_reached.emit(won)
	_return_to_hub(seat)
	_tell_departure()


## The hub a return waited for stands, or will not (it failed, or the game left for the main menu):
## the loading screen held over the return goes.
func _hub_stands() -> void:
	_cover_held = false
	_tell_departure()


## Tells the view whether the party rises (`party_rising`: a run's departure, its first
## Departure.RISE_TICKS) and the HUD whether its cover is wanted (`run_departure_changed`:
## past the rise, and over a return until the hub stands, `_hub_stands`). Each sent when it changes.
func _tell_departure() -> void:
	if events == null:
		return
	# The cover first, then the rise's end: on the tick the rise gives way to the cover the view hears
	# the cover wanted while the party is still drawn rising (its beams go on under it).
	var want: bool = departure.covers() or _cover_held
	if want != _departure_told:
		_departure_told = want
		events.run_departure_changed.emit(want)
	var rising: bool = departure.is_rising()
	if rising != _rising_told:
		_rising_told = rising
		events.party_rising.emit(rising)


## The party goes back to the hub, for seat `starter`, with nothing of the run but each seat's pick at
## the Armory (the run's end; run loop RL8); with `party`, each seat as it says (a run from the stone
## that never started).
func _return_to_hub(starter: int, party: PartyLoadout = null) -> void:
	_leave_trial()
	if party == null:
		party = _with_parked(armory.kept(registry))
	if frames != null:
		# The hub is a run's start of its own: asked of the frames service, which sends it
		# between ticks, the same on every machine, and begins a new recording there
		# when this run is recorded (a recording never grows past one stretch of play).
		stop_run()
		if party != null:
			party.encode_into(_party_back)
		frames.restart(&"hub_requested", starter)
		return
	# Nothing of the biome outlives its run (a later run hashes as a fresh one's), as `stop_run` says.
	_biome_start = null
	_biome_fights.clear()
	_biome_given = false
	_biome_reveal = 0
	_biome_shown.clear()
	run_props.clear()
	mode = MODE_HUB
	if not start_run(starter, party):
		push_warning("Flow: the hub did not start again after the run, so the run is over.")
		stop_run()
	_hub_stands()


## True while the run's end (the way back to the hub) is counting down.
func is_restarting() -> bool:
	return _restart_left >= 0.0


## Where the `times`-th enemy (0 = first) at `spawn` stands: up to SPAWN_STACK_DEPTH
## steps along the diagonal, then the next row starts a lap further to the side, so
## a stack never runs into a wall.
static func stacked_position(spawn: Vector2, times: int) -> Vector2:
	var step: int = times % SPAWN_STACK_DEPTH
	var lap: int = times / SPAWN_STACK_DEPTH
	return spawn + SPAWN_REPEAT_OFFSET * float(step) + SPAWN_LAP_OFFSET * float(lap)


## Enemies of the rooms' fights still to beat: those alive (those still spawning too) and those still
## to come in the fights under way (their queues); never the dummies.
func enemies_left() -> int:
	var left: int = _enemies.size()
	for fight: RoomFight in life.fights:
		left += fight.queue.left()
	return left


## The dummies of the room (the hub's) still standing.
func dummies() -> Array[Node]:
	return contents.of_kind(EnemyBase)


## The props the room's scene stands, still standing (the hub's stone).
func room_props() -> Array[Node]:
	return contents.of_kind(PropBase)


## The wizard of player `index` in the current world (the actor whose home seat it is), or
## null. It stays the seat's wizard body while the seat drives another actor (possess, G9).
func get_wizard(index: int) -> Node2D:
	for wizard: Node2D in _wizards:
		if is_instance_valid(wizard) and _seat_of(wizard) == index:
			return wizard
	return null


## The home seat of a wizard actor (its PlayerController's), or -1.
func _seat_of(wizard: Node) -> int:
	var controller: PlayerScript = PlayerScript.of(wizard)
	return controller.seat if controller != null else -1


## Build the world and start the run now, replacing any run in progress. `party` (as `_party_of`
## makes it; items I4) gives each seat's wizard the player it was before, everything it held (from
## the hub into a run, or the hub begun anew); a seat with no loadout there, and all of them with no
## `party`, starts with what its mode gives (its staffs, start cards and bag). A run (`MODE_RUN`) is
## the run `run_id_to_play`, its world the biome map the run area makes (`_ask_for_rooms`), or
## the map a test gave (`start_biome`). Returns false (and starts nothing) when content is missing or
## no player has a device; a map its templates' shapes cornered (rare) is found only once the last
## run's world went, so Flow is idle then.
func start_run(requester: int, party: PartyLoadout = null) -> bool:
	var parts: Array[Callable] = []
	if not _start_in_parts(requester, party, parts):
		return false
	TreeLater.do_slices(parts)
	return state == State.RUNNING


## `start_run`, all but its checks made by the calls it adds to `parts`, each made in order, again while it
## answers true (`TreeLater.on_main_in_slices`): the same start however they are spread over frames. False:
## refused, nothing touched. `ended` is called last, the run standing or Flow idle (its map was cornered).
func _start_in_parts(requester: int, party: PartyLoadout, parts: Array[Callable], ended: Callable = Callable()) -> bool:
	var room: RoomBase = null
	if not _biome_given and not _take_run_kind():
		return false
	if mode == MODE_RUN and not _biome_given:
		# What keeps the run's map from being made is asked before anything goes; only its rolls
		# (its seed, dealt below) can still corner it (`Registry.run_problems`).
		var problems: PackedStringArray = registry.run_problems(run_id_to_play) if registry != null else PackedStringArray(["No registry."])
		if not problems.is_empty():
			push_warning("Flow: the run '%s' cannot be made, so no run starts: %s" % [run_id_to_play, "; ".join(problems)])
			return false
	elif mode == MODE_RUN:
		room = registry.get_resource(ROOM_FOLDER, _biome_start.room_templates[0]) as RoomBase if registry != null and _biome_start != null and _biome_start.rooms() > 0 else null
		if room == null:
			push_warning("Flow: the biome has no start room the registry knows, so no run starts.")
			return false
	else:
		room = registry.get_resource(ROOM_FOLDER, _room_id_for_mode()) as RoomBase if registry != null else null
		if room == null or room.scene == null:
			push_warning("Flow: the room is missing from the registry, so no run starts.")
			return false
	if spells == null:
		push_warning("Flow: the Spells autoload is missing, so no run starts.")
		return false
	if staffs_for_mode().is_empty():
		push_warning("Flow: a staff for the %s mode is missing from the registry, so no run starts." % mode)
		return false
	if not _is_wizard_scene(wizard_scene):
		push_warning("Flow: the wizard scene is missing or has no player script, so no run starts.")
		return false
	var players: Array[int] = _joined_players()
	if players.is_empty():
		push_warning("Flow: no player has joined a device, so no run starts.")
		return false
	parts.append(_clear_for_start.bind(requester, players, party))
	if mode == MODE_RUN and not _biome_given:
		parts.append(_ask_for_rooms.bind(players.size()))
		parts.append(_take_rooms)
	else:
		parts.append(_set_first_room.bind(room))
	parts.append(_begin_world.bind(players, party, parts, ended))
	return true


## The last run goes, and the game's state is a fresh one's.
func _clear_for_start(requester: int, players: Array[int], party: PartyLoadout) -> void:
	_starter = requester
	_party_back = PackedByteArray()
	_restart_left = -1.0
	# A run starts with no departure under way (every way here has ended it): a recording's start too.
	departure.cancel()
	_stand_up_left.fill(-1.0)
	_clear_run()
	_park(party, players)
	_wizard_scene = wizard_scene
	# The run starts from a fresh game's state (online-ready N3b): the one clock from 0, and every
	# service as a fresh one's (`Tick.begin_run`; the autoload, found on use).
	var tick: TickScript = TickScript.of(self) as TickScript
	if tick == null:
		push_error("Flow: the Tick autoload is missing, so the run starts on the last run's state.")
	else:
		tick.begin_run(_resumes)
	# Each seat's pick at the Armory, as the party it starts with carries it (a hub's loadouts, a
	# run's builds); none without one.
	var ruled: Sim = Sim.found(self)
	armory.begin(party, registry, mode == MODE_RUN, StarterSection.cards_of(ruled.meta_ruling) if ruled != null else 0)
	rack.begin(party, ruled.meta.rack if ruled != null else ([] as Array[KeptStaff]))
	hub_bag.begin()
	run_switch.begin()
	tome_built = {}


func _set_first_room(room: RoomBase) -> void:
	_room = room


## The start's world begun, and the calls that lay it, stand what lives in it and show it added to `parts`.
func _begin_world(players: Array[int], party: PartyLoadout, parts: Array[Callable], ended: Callable) -> void:
	if _room == null:
		_start_failed(ended)
		return
	var room: RoomBase = _room
	var tick: TickScript = TickScript.of(self) as TickScript
	var new_world := Node2D.new()
	new_world.name = WORLD_NAME
	# The bodies are drawn by their feet (view only): one standing in front of a prop is drawn over
	# it, one behind it under it. The room's layout, at the top left, is one piece drawn first, its
	# floor, walls and tops in their own order and z.
	new_world.y_sort_enabled = true
	if mode == MODE_RUN:
		if not _open_biome(new_world):
			new_world.free()
			_start_failed(ended)
			return
		_tell_journey_start(party)
		parts.append(_lay_next.bind(ended.is_valid()))
		parts.append(_begin_biome.bind(new_world))
	else:
		_lay_out(new_world, room, tick.sim if tick != null else null)
		# The hub's islets (meta progression MP7): those the run's meta has raised laid with it.
		islets.begin(_places, registry)
		islets.lay(_layout, _hub_meta())
	parts.append(_stand_party.bind(new_world, room, players, party))
	if mode == MODE_RUN:
		# A later room's placed enemies stand as it is entered (`_enter_biome_room`), not before.
		for other in range(1, biome.map.rooms()):
			parts.append(_stand_room.bind(new_world, other))
	parts.append(_begin_showing.bind(new_world, room, parts, ended))


## The start's map is made: the view is told where on its journey `party` stands, while the world is laid.
func _tell_journey_start(party: PartyLoadout) -> void:
	var kept: KeptRun = _kept_run(_resumes) if _resumes != null else null
	var plain: Array[StaffBase] = staffs_for_mode()
	var staffs: Array[StringName] = JourneyHold.staffs_of(party, PLAYER_SLOTS, plain[0].id if not plain.is_empty() else &"")
	journey.tell_start(biome.map, kept.place if kept != null else 0, kept == null, staffs, Sim.found(self))


## The biome's next piece laid (`BiomeWorld.lay_next`), the loading bar told how far it is when `telling`.
func _lay_next(telling: bool) -> bool:
	var more: bool = biome.lay_next()
	if telling:
		# Once the piece is placed, a slice of the laying's own.
		TreeLater.add_slice(_tell_laid)
	return more


func _tell_laid() -> void:
	_tell_made(biome.laid_count(), biome.places(), 0.0, LAY_SHARE)


## A departure's world is made as far as `done` of the `of` steps of the stage from `from` to `to` (0 to 1).
func _tell_made(done: int, of: int, from: float, to: float) -> void:
	if events != null and of > 0:
		events.loading_progressed.emit(roundi(MADE_UNITS * lerpf(from, to, float(done) / float(of))), MADE_UNITS)


## No world: Flow idle, and `ended` told at once, so no frame is drawn with the cover gone.
func _start_failed(ended: Callable) -> void:
	stop_run()
	if ended.is_valid():
		ended.call()


## A start's wizards, and what its (first) room places, stood in `new_world`.
func _stand_party(new_world: Node2D, room: RoomBase, players: Array[int], party: PartyLoadout) -> void:
	_spawn_players(new_world, room, players, party)
	contents.players = _players_in_play()
	contents.stand(new_world, _places, registry)
	_stand_kind_prop(new_world, EventsScript.FIRST_ROOM)
	entrances.lay_placed(contents.bodies)
	if mode == MODE_HUB:
		run_switch.stand(new_world, contents, _places, registry)


func _stand_room(new_world: Node2D, room: int) -> void:
	contents.stand_more(new_world, biome.room_places(room), registry, false, far_props)


## A start's world, all in it stood, shown: put in the tree child by child (the parts it adds to `parts`,
## in the children's order, so the bodies take the ids they always took), then the run begins in it.
func _begin_showing(new_world: Node2D, room: RoomBase, parts: Array[Callable], ended: Callable) -> void:
	for problem in contents.problems:
		push_warning("Flow: the room's bodies: %s" % problem)
	world = new_world
	room_id = room.id
	state = State.RUNNING
	var children: Array[Node] = new_world.get_children()
	for child: Node in children:
		new_world.remove_child(child)
	_show_world(new_world)
	for at in children.size():
		parts.append(new_world.add_child.bind(children[at]))
		if ended.is_valid() and at % CHILDREN_A_TELLING == 0:
			parts.append(_tell_made.bind(at, children.size(), LAY_SHARE, 1.0))
	# From here on whole parts of a run's start are longer than a frame: they wait for a picture that moves over them.
	parts.append(TreeLater.heavy(_begin_in_world.bind(new_world, room)))
	if mode == MODE_RUN:
		parts.append(_enter_start_room)
		parts.append(_place_items)
		if _resumes != null:
			parts.append(_go_on_from.bind(_resumes))
		parts.append(_wake_and_count)
		# The walls' readers read the whole map's grid as the start room was entered: only the pieces
		# near the party stay laid now (open-world OW10a).
		parts.append(_begin_laying)
	if ended.is_valid():
		parts.append(ended)


## The world shown whole: its far props rest, and it waits for its screens; the hub's room is told.
func _begin_in_world(new_world: Node2D, room: RoomBase) -> void:
	if actors != null:
		far_props.rest_all(actors)
	# The world stands stopped until a seat's machine has drawn it behind its loading screen.
	screen_wait.begin(_wizard_bits(), Sim.found(self))
	if mode == MODE_RUN:
		# Laid by the biome (its grid is the whole biome's, `BiomeWorld`): its start room is entered.
		return
	_set_walls(new_world)
	_announce_room(room)
	_count_stone()
	_count_switch()
	_foresee_from_hub()


## Lay `room`'s layout in `into` (a world), built once by the run's chance `sim`, under everything
## else: what is where is read from the layout shown (props W8c, `_places`), the stand-ins and zones
## taken out (the editor's: the bodies are stood by the room's places), the shots kept to the room,
## and its camera. Any layout and camera there were go. Whoever needs the layout itself (the ground
## cover, worked out from its walls, places and fields) hears it as `room_built`, before the stand-ins
## and zones are taken out (ground cover GC2).
func _lay_out(into: Node2D, room: RoomBase, sim: Sim) -> void:
	_world_only_outside("a room laid out")
	if _layout != null and is_instance_valid(_layout):
		_detach(_layout)
	var layout: Node = room.build(sim)
	_places = RoomPlaces.read(layout)
	for problem in _places.problems():
		push_warning("Flow: the room '%s': %s" % [room.id, problem])
	# Told while its placements and zones are still in it (the cover's fields), before they go.
	if events != null and layout != null:
		# With what its listeners add (`TreeLater.add_slice`), which reads it whole too.
		TreeLater.do_slices([events.room_built.emit.bind(room.id, EventsScript.FIRST_ROOM, layout)])
	RoomPlaces.strip(layout)
	if projectiles != null:
		projectiles.set_bounds(Rect2(Vector2.ZERO, _places.size).grow(PROJECTILE_MARGIN))
	into.add_child(layout)
	into.move_child(layout, 0)
	_layout = layout
	_layout_of = room.id
	_add_camera(into, _places.size)


## After a snapshot was restored (core/sim/README.md, "Snapshots"): a run's biome laid again where
## it differs (`_rebuild_biome`); the hub's room laid out again when this world showed another. Its
## bodies are the snapshot's own. The layout is built again by the run's chance as it is now: the
## same as the host's while rooms are fixed scenes (`RoomBase.build` ignores it).
func rebuild_derived() -> void:
	if world != null and is_instance_valid(world) and world.is_inside_tree():
		_keep_world_xf(world)
	# A departure the snapshot holds (or none) is told to this machine's HUD.
	_tell_departure()
	# So is a world waiting for its screens.
	screen_wait.rebuild_derived()
	journey.rebuild_derived()
	# And the run's ending, wherever it is.
	ending.rebuild_derived()
	# The Armory's stands, reach and picks are told again at the next count.
	armory.tell_all()
	rack.tell_all()
	# Who chooses a wizard is told as the snapshot has it, in a biome or not.
	_tell_choices()
	# How dark each seat's view is, as the snapshot has it.
	fades.forget()
	if mode == MODE_RUN:
		# The hub's run switch, if this machine showed it, is gone (in the hub its step tells it).
		run_switch.tell(false, contents, registry, run_id_to_play, events)
		# So are its stone, its guide and its dark.
		_count_stone()
		_rebuild_biome()
		if events != null and _room != null:
			events.run_restored.emit(run_id_to_play, _room.id)
		return
	# None of a run this machine played before is left.
	far_props.clear()
	lodger.lay(null)
	if world == null or not is_instance_valid(world) or _room == null:
		return
	if _layout_of != _room.id:
		var tick: TickScript = TickScript.of(self) as TickScript
		_lay_out(world, _room, tick.sim if tick != null else null)
	# The hub's islets as the snapshot has them (meta progression MP7): laid, walked and told again.
	islets.read(_places, registry)
	islets.lay(_layout, _hub_meta())
	_set_walls(world)


## The run a start plays now, for its rules (`Frames.set_run_source`).
func _run_kind_now() -> int:
	return RunKinds.place_of(run_id_to_play, registry)


## A start takes its run's kind from its rules (chamber runs CH1c: a replay's header, the host's, for
## the first run it starts; else this Flow's own back): `run_id_to_play` from here on, in the hub too.
## False, with a warning, when the rules name a run this game has not.
func _take_run_kind() -> bool:
	var place: int = frames.next_run_kind() if frames != null else 0
	if place == 0:
		# None said (a run no registry holds, a replay made by hand): this Flow's own.
		return true
	var id: StringName = RunKinds.id_at(place, registry)
	if id == &"":
		push_warning("Flow: the run's rules name run %d, which the registry does not hold, so no run starts." % place)
		return false
	run_id_to_play = id
	return true


## The room the next run of the hub is in (a run's is its map's start room).
func _room_id_for_mode() -> StringName:
	return HUB_ROOM_ID


## A run begins (on the run's fresh state, after `Tick.begin_run`): the run area makes the biome map
## of `run_id_to_play` for `players` players (the seats joined at its start; run generation RG5) and
## answers with each room's fight and the map (`run_begun`, `run_room_filled`, `run_biome_chosen`;
## connected biomes CB8), kept as the run's start (`_biome_start`, `_biome_fights`). The start room,
## or null (with a warning) when no answer came or the registry lacks it.
func _ask_for_rooms(players: int) -> void:
	_chosen_map = null
	_chosen_fights.clear()
	_chosen_reveal = 0
	_chosen_shown.clear()
	_chosen_props.clear()
	if events != null:
		_asking = true
		# Its answers may come over several of the start's parts (`TreeLater.add_slice`): `_take_rooms` is next.
		events.run_begun.emit(run_id_to_play, players)


## The run area has answered: the run's start kept, `_room` its first room (null, with a warning: no run).
func _take_rooms() -> void:
	_asking = false
	var map: BiomeMap = _chosen_map
	_chosen_map = null
	var room: RoomBase = registry.get_resource(ROOM_FOLDER, map.room_templates[0]) as RoomBase if map != null and map.rooms() > 0 and registry != null else null
	if room == null:
		push_warning("Flow: the run '%s' gave no biome it could lay (its map could not be made, or its start room is missing), so no run starts." % run_id_to_play)
		_chosen_fights.clear()
		_room = null
		return
	if _resumes != null and not _fits(_resumes, map) and not _resumes.moved and _resumes.problem == "":
		# Asked again for a new map (`RunCheckpoint.moved`).
		push_warning("Flow: the saved run does not fit its map, so it goes on in a new one.")
		_resumes.moved = true
		_room = null
		TreeLater.add_slice(_ask_for_rooms.bind(_joined_players().size()))
		TreeLater.add_slice(_take_rooms)
		return
	if _resumes != null and not _fits(_resumes, map):
		push_warning("Flow: the saved run cannot go on (%s)." % (_resumes.problem if _resumes.problem != "" else "its party does not fit its map"))
		_chosen_fights.clear()
		_room = null
		return
	_biome_start = map
	_biome_reveal = _chosen_reveal
	_biome_shown = _chosen_shown.duplicate()
	run_props.clear()
	for at in _chosen_props.rooms.size():
		run_props.add(_chosen_props.rooms[at], _chosen_props.props[at])
	_chosen_props.clear()
	_biome_fights.clear()
	for at in map.rooms():
		var fight: RoomFight = _chosen_fights[at] if at < _chosen_fights.size() else null
		if fight == null:
			fight = RoomFight.new()
		fight.level = map.level_of(at)
		_biome_fights.append(fight)
	_chosen_fights.clear()
	_room = room


## The run area's fight of room `room` (`run_room_filled`), kept as a `RoomFight`. Heard only while
## Flow asks (`_ask_for_rooms`).
func _on_run_room_filled(room: int, enemies: Array[StringName], scale: float, group: int, refill_at: int, stagger: float, elites: Array[StringName], elite_staffs: Array, _loot_scale: float) -> void:
	if not _asking:
		# The room about to be entered filled again (`run_refill_requested`).
		life.refill(room, RoomFight.of(enemies, group, refill_at, stagger, scale, elites, elite_staffs))
		return
	if room < 0:
		return
	while _chosen_fights.size() <= room:
		_chosen_fights.append(null)
	_chosen_fights[room] = RoomFight.of(enemies, group, refill_at, stagger, scale, elites, elite_staffs)


## The run area's prop for room `room` (`run_prop_placed`, MP8: the folk's cage), kept with the run's
## start. Heard only while Flow asks (`_ask_for_rooms`).
func _on_run_prop_placed(room: int, prop: StringName) -> void:
	if _asking:
		_chosen_props.add(room, prop)


## The run's own changes of the run stats (`run_stats_ruled`), after the meta's (`StatsSection` of the
## run's `Sim.meta_ruling`: the boons and the perks, meta progression MP14; a run of rooms', never the
## hub's): how far past a room entered the party's map shows (`map_reveal`, connected biomes CB9; the
## map is the party's, and no player has relics yet), and the room kinds it shows from a biome's start
## (`_kinds_shown`). Heard only while Flow asks (`_ask_for_rooms`).
func _on_run_stats_ruled(changes: Array[StatChange]) -> void:
	if not _asking:
		return
	var sim: Sim = Sim.found(self)
	var all: Array[StatChange] = StatsSection.changes_of(sim.meta_ruling if sim != null else null) + changes
	_chosen_reveal = RunStats.whole_of(&"map_reveal", all)
	_chosen_shown = _kinds_shown(all)


## The room kinds of the registry whose `shown_by` run stat is above 0 with `changes`, sorted.
func _kinds_shown(changes: Array[StatChange]) -> Array[StringName]:
	var out: Array[StringName] = []
	if registry == null:
		return out
	for found: Resource in registry.get_all(ROOM_KIND_FOLDER):
		var kind := found as RoomKind
		if kind != null and kind.shown_by != &"" and RunStats.has(kind.shown_by) and RunStats.value_of(kind.shown_by, changes) > 0.0:
			out.append(kind.id)
	out.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return out


## The rooms of `map` whose kind the party's map shows from the biome's start (`_biome_shown`).
func _shown_rooms(map: BiomeMap) -> PackedInt32Array:
	var out := PackedInt32Array()
	if map == null or _biome_shown.is_empty():
		return out
	for room in mini(map.rooms(), map.room_kinds.size()):
		if _biome_shown.has(map.room_kinds[room]):
			out.append(room)
	return out


## The run area's biome map (`run_biome_chosen`; a `BiomeMap`), a copy kept. Heard only while Flow
## asks (`_ask_for_rooms`).
func _on_run_biome_chosen(map: RefCounted) -> void:
	var made := map as BiomeMap
	if _asking and made != null:
		_chosen_map = made.copy()


## A seat pressed A on page `page` of the boss's intro (a command, at the tick's start): the page
## turns while it is still that page, and past the last the game goes on.
func _on_boss_intro_next_requested(player: int, page: int) -> void:
	if player < 0 or player >= PLAYER_SLOTS:
		return
	if boss_intro.turn(page, Sim.found(self)):
		_drop_stood_presses()


## A seat's machine has drawn the new world behind its loading screen (a command, at the tick's start):
## the world goes (any seat with a wizard).
func _on_world_shown_requested(player: int) -> void:
	if screen_wait.shown(player, _wizard_bits(), Sim.found(self)):
		_drop_stood_presses()


## A seat's machine has shown the way to place `place` (a command, at the tick's start): the game goes on.
func _on_journey_walked_requested(player: int, place: int) -> void:
	if journey.walked(player, place, _wizard_bits(), Sim.found(self)):
		_drop_stood_presses()


## A seat skips the run's ending (a command, at the tick's start): it is over for everyone.
func _on_ending_skip_requested(player: int) -> void:
	if ending.opened and get_wizard(player) != null:
		_end_ending()


## The ending's tick while the game still goes (`EndingBeats.FALLS`), and through its own stop.
func _step_ending(_delta: float) -> void:
	if not ending.opened:
		return
	var game: Sim = Sim.found(self)
	var stood: bool = game.stopped_for(EndingHold.STOP)
	var over: bool = ending.step(game, TickScript.rate, _wizard_bits())
	if not stood and game.stopped_for(EndingHold.STOP):
		for seat in PLAYER_SLOTS:
			var wizard := get_wizard(seat) as Actor
			if wizard != null:
				wizard.stand_off_holes()
		if not ending.farewell:
			# From here nobody can reach what lies there: the outcome is decided. (The wizard's own fall decided it already.)
			events.run_outcome_decided.emit(true)
	if over:
		_end_ending()


## The ending is over: the party goes home, won.
func _end_ending() -> void:
	_depart_for_hub(true)
	ending.close(Sim.found(self))
	_drop_stood_presses()


## Flow's step through the screens' stop: every wizard gone, or no word for QUIET_MOST ticks, lets it go.
func _watch_screen_wait(_delta: float) -> void:
	if screen_wait.watch(_wizard_bits(), Sim.found(self)):
		_drop_stood_presses()


## Flow's step through the journey's stop: every wizard gone, or nobody's word for long, closes it.
func _watch_journey(_delta: float) -> void:
	if journey.watch(_wizard_bits(), Sim.found(self)):
		_drop_stood_presses()


## The seats with a wizard, a bit each.
func _wizard_bits() -> int:
	var bits: int = 0
	for seat in PLAYER_SLOTS:
		if get_wizard(seat) != null:
			bits |= 1 << seat
	return bits


## Flow's step through the intro's stop: the intro closes when its boss left the tree.
func _watch_boss_intro(_delta: float) -> void:
	if boss_intro.watch(Sim.found(self)):
		_drop_stood_presses()


## The intro closed: the presses of the ticks it stood still, and of this one, never reach the fight.
func _drop_stood_presses() -> void:
	if frames != null:
		frames.drop_presses()


## The hub's room stands in the world shown: `room_entered`, and the items its scene places
## (`room_items_placed`).
func _announce_room(room: RoomBase) -> void:
	if events == null:
		return
	events.room_entered.emit(room.id, EventsScript.FIRST_ROOM)
	var items: Array = RoomContents.items_of(_places)
	events.room_items_placed.emit(room.id, EventsScript.FIRST_ROOM, items[0], items[1])


## End the run in progress and free its world. Flow is idle again, so the next
## `play_requested` starts a run. The main menu is the HUD's to show (`main_menu_requested`).
func stop_run() -> void:
	if state == State.LOADING and loading != null:
		loading.cancel()
	departure.cancel()
	_tell_departure()
	if intro != null:
		var shown: IntroScript = intro
		intro = null
		if is_instance_valid(shown):
			_detach(shown)
	_restart_left = -1.0
	_stand_up_left.fill(-1.0)
	_party_back = PackedByteArray()
	_clear_run()
	# A biome's start is its run's: nothing of it outlives the run (a later run hashes as a fresh one's).
	_biome_start = null
	_biome_fights.clear()
	_biome_given = false
	_biome_reveal = 0
	_biome_shown.clear()
	run_props.clear()
	state = State.IDLE
	mode = MODE_RUN
	_count_stone()
	_count_switch()


## This machine goes back to the main menu (`main_menu_requested`, the pause menu): the run, the
## intro or the loading stops and its world goes; the HUD shows the menu. One left in its ending, or after its last foe fell, is won.
func _on_main_menu_requested(_player: int) -> void:
	_settle_tick()
	if (ending.opened or last_foe.is_beaten()) and events != null:
		events.run_outcome_reached.emit(true)
	stop_run()
	# The next game is this machine's own, not the kind a party (or its host) chose.
	run_id_to_play = DEFAULT_RUN_ID
	_hub_stands()
	# Every service as a fresh game's (as a run's start makes them, after its bodies left with the
	# world above): no shot, totem or stop of the run goes on under the menu.
	var tick: TickScript = TickScript.of(self) as TickScript
	if tick != null:
		tick.begin_run()


func _on_play_requested(player: int) -> void:
	_settle_tick()
	if state != State.IDLE:
		return
	if not _load_then(_start_play.bind(player)):
		_start_play(player)


## Play, once the work before a room is loaded: the intro first on a new save, else the run.
func _start_play(player: int) -> void:
	mode = MODE_RUN
	_biome_given = false
	_intro_then_run(player)


## A saved run was chosen to go on: its kind is the one played next (a recording's header names it).
func _on_run_checkpoint_chosen(checkpoint: RunCheckpoint) -> void:
	var start: RunStart = RunStart.in_checkpoint(checkpoint)
	if start != null and RunKinds.place_of(start.run_id, registry) > 0:
		_kind_before = run_id_to_play
		run_id_to_play = start.run_id


## The saved run chosen goes on where it was saved, without the hub (`run_continue_requested`).
func _on_run_continue_requested(player: int) -> void:
	_settle_tick()
	var checkpoint: RunCheckpoint = frames.take_run_checkpoint() if frames != null else null
	if state != State.IDLE:
		return
	var why: String = _why_not_continued(checkpoint)
	if why != "":
		push_warning("Flow: the saved run does not go on: %s" % why)
		_kind_back()
		return
	if _kind_before == &"":
		_kind_before = run_id_to_play
	run_id_to_play = RunStart.in_checkpoint(checkpoint).run_id
	if not _load_then(_continue_run.bind(player, checkpoint)):
		_continue_run(player, checkpoint)


## What the saved run `checkpoint` shows (`saved_run_asked`).
func _on_saved_run_asked(checkpoint: RunCheckpoint, told: SavedRun) -> void:
	if state != State.IDLE:
		return
	_settle_tick()
	told.problem = _why_not_continued(checkpoint)
	var start: RunStart = RunStart.in_checkpoint(checkpoint)
	var kept: KeptRun = _kept_run(checkpoint)
	if start == null or kept == null:
		return
	told.run_id = start.run_id
	told.wizards = kept.wizards
	told.rooms = kept.rooms_entered()
	var definition := registry.get_resource(RUN_FOLDER, start.run_id) as RunDefinition if registry != null else null
	if definition != null:
		told.is_world = not definition.is_chambers()
		var levels: Array[MapRules] = definition.level_rules()
		if kept.place >= 0 and kept.place < levels.size() and levels[kept.place] != null:
			told.place = levels[kept.place].shown_name()


## Why the saved run `checkpoint` cannot go on, or "": every area tries its record, and nothing is touched.
func _why_not_continued(checkpoint: RunCheckpoint) -> String:
	if checkpoint == null:
		return "there is none"
	var start: RunStart = RunStart.in_checkpoint(checkpoint)
	if start == null or _kept_run(checkpoint) == null:
		return checkpoint.problem if checkpoint.problem != "" else "it has no start or no party"
	if RunKinds.place_of(start.run_id, registry) == 0:
		return "this build has no run '%s'" % start.run_id
	checkpoint.try_on(KeptWorld.RECORD, KeptWorld.new())
	events.run_checkpoint_tried.emit(checkpoint)
	return checkpoint.problem


## The kind of run played before a saved one was chosen is the next one's again (the saved one did not go on).
func _kind_back() -> void:
	if _kind_before != &"":
		run_id_to_play = _kind_before
	_kind_before = &""


## The saved run goes on, once the work before a room is loaded: its start made as any run's, on its own
## seed and map (`Tick.begin_run`, the run area), then the party put where it was (`_go_on_from`).
func _continue_run(player: int, checkpoint: RunCheckpoint) -> void:
	mode = MODE_RUN
	_biome_given = false
	_resumes = checkpoint
	var seats: int = 0
	for seat: int in _joined_players():
		seats |= 1 << seat
	start_run(player, _kept_run(checkpoint).party_of(seats))
	_resumes = null
	var sim: Sim = Sim.found(self)
	if sim != null:
		sim.resumes = null
	if state != State.RUNNING:
		_kind_back()
	_kind_before = &""


## Flow's record of the saved run `checkpoint`; null with none, or one that cannot be read.
func _kept_run(checkpoint: RunCheckpoint) -> KeptRun:
	var kept := KeptRun.new()
	if checkpoint == null or not checkpoint.has(KeptRun.RECORD) or checkpoint.give_back(KeptRun.RECORD, kept) != "":
		return null
	kept.settle(registry)
	return kept


## Flow's record of the world of the saved run `checkpoint`; null with none (a chamber run's), or one that
## cannot be read.
func _kept_world(checkpoint: RunCheckpoint) -> KeptWorld:
	var kept := KeptWorld.new()
	return kept if checkpoint != null and checkpoint.has(KeptWorld.RECORD) and checkpoint.give_back(KeptWorld.RECORD, kept) == "" else null


## Whether the saved run `checkpoint` is one of a run on `map`: its party and, in a world, all that stands in it.
func _fits(checkpoint: RunCheckpoint, map: BiomeMap) -> bool:
	var kept: KeptRun = _kept_run(checkpoint)
	if checkpoint.moved:
		return kept != null
	if kept == null or not kept.fits(map):
		return false
	if map is ChamberMap:
		return true
	var kept_world: KeptWorld = _kept_world(checkpoint)
	return kept_world != null and kept_world.fits(map)


## What a grave of the saved run left (`Graves.risen_props`) stands there, as it did.
func _stand_risen(row: int) -> void:
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, graves.risen_props[row]) as PropBase
	if data == null:
		return
	var body := contents.stand_prop(world, data, graves.risen_places[row], _places_for(graves.risen_rooms[row]), _actor_services()) as Actor
	if body != null:
		body.find_room()


## The world's doors, stones and marks laid again as a saved run left them, over the whole map's grid, and
## the view told; the run's props that stand in a room entered before stand there again.
func _lay_kept_world() -> void:
	# From nothing: the start laid the doors' and puzzles' stones as a run begins with them.
	biome.relay_grid()
	_tell_biome_state()
	for row in graves.risen_props.size():
		_stand_risen(row)
	for room in life.rooms():
		if room != EventsScript.FIRST_ROOM and life.has(room, RoomLife.ENTERED):
			_stand_run_props(room)
	if projectiles != null:
		_add_camera_over(world, biome.area())


## Where the first wizard standing in `room` came in (world pixels), else a spot in its middle.
func _came_in_at(room: int) -> Vector2:
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null and actor.is_present() and actor.room == room:
			return actor.local_place()
	return MapTeleport.spot_in(biome.room_places(room), biome.room_rect(room))


## By seat: where a party that goes on arrives in `room`, the first at `at` and the others behind each other
## toward the room's middle, so all are in it as its doors shut. (`at` out of the room: from its middle.)
func _spots_from(at: Vector2, room: int) -> PackedVector2Array:
	var rect: Rect2 = biome.room_rect(room)
	var from: Vector2 = at if rect.has_point(at) else MapTeleport.spot_in(biome.room_places(room), rect)
	var spots := PackedVector2Array()
	for seat in PLAYER_SLOTS:
		spots.append(from.move_toward(rect.get_center(), GO_ON_SPREAD * seat))
	return spots


## A saved run's world is laid and its party stands in the first room: the rooms are as they were left,
## every wizard as it was, and the party arrives in the room it was about to enter.
func _go_on_from(checkpoint: RunCheckpoint) -> void:
	var kept: KeptRun = _kept_run(checkpoint)
	if checkpoint.moved:
		kept.move_to(biome.map, _places_before(kept))
	kept.put_rooms(life, party_map, world_scaling)
	if checkpoint.moved:
		_open_places_behind()
	var kept_world: KeptWorld = null if biome.map is ChamberMap or checkpoint.moved else _kept_world(checkpoint)
	if kept_world != null:
		kept_world.put(self)
		kept_world.props.put(world, contents, far_props, biome)
		_lay_kept_world()
	armory.picks = kept.picks.duplicate()
	armory.from_armory = kept.from_armory
	actors.births_go_on(kept.births)
	for seat in PLAYER_SLOTS:
		var wizard: KeptWizard = kept.wizards[seat]
		var body := get_wizard(seat) as Actor
		if wizard == null:
			continue
		if body == null:
			# Its player is away: it waits for them (`LeftPlayers`).
			left_players.keep(seat, wizard.loadout(), wizard.mana(), wizard.recharges())
			left_players.keep_health(seat, wizard.health, wizard.max_health, wizard.down)
		else:
			_put_wizard(body, wizard)
	if kept.room == EventsScript.FIRST_ROOM:
		# A new map's first room: the party stands there already.
		pass
	elif biome.map is ChamberMap:
		chamber_doors.go_on_in(kept.room, _wizards, biome, actors, _on_ground)
	else:
		chamber_doors.put(_wizards, _spots_from(kept_world.at if kept_world != null else Vector2.INF, kept.room), actors, _on_ground)
	if projectiles != null:
		life.tell_seals(projectiles.grid())
	events.run_checkpoint_given.emit(checkpoint)
	_tell_seen(true)
	_tell_cleared(true)
	if checkpoint.moved:
		events.run_moved_on.emit(biome.map.biome_id_of(kept.room))


## By biome of the new map a saved run (`kept`) goes on in, 1 for those behind the party: the places it had
## done, those on the way to the one it was in, and, in the last place, every other.
func _places_before(kept: KeptRun) -> PackedByteArray:
	var map: BiomeMap = biome.map
	var before := PackedByteArray()
	before.resize(map.biome_count())
	var place: int = clampi(kept.place, 0, map.world_biomes() - 1)
	for at in map.world_biomes():
		if (at < kept.done.size() and kept.done[at] != 0) or (at != place and (map.last_place == place or (map is ChamberMap and at < place))):
			before[at] = 1
	if map is ChamberMap:
		return before
	# Down the main joins to the first place: each from the place before it (`WorldJoins.biome_a`).
	var from: int = place
	for _step in map.world_biomes():
		for join in world_joins.joins():
			if world_joins.hidden[join] == 0 and world_joins.biome_b[join] == from:
				from = world_joins.biome_a[join]
				before[from] = 1
				break
	return before


## The new map's places behind the party are open: their gates, locks and joins.
func _open_places_behind() -> void:
	for room in life.rooms():
		if life.has(room, RoomLife.CLEARED):
			gates.open(room, null)
			locks.open(room, null)
			passed_gates.pass_room(room)
	if not biome.map is ChamberMap:
		world_joins.follow(life, biome, null)
		_lay_kept_world()


## `body`, seated with what `kept` holds, has its staffs' mana, its recharges and its health; one that was
## down stands again, as one picked up does.
func _put_wizard(body: Actor, kept: KeptWizard) -> void:
	var mana: Dictionary = kept.mana()
	for number: int in mana:
		body.inventory.set_staff_mana(number, float(mana[number]))
	body.inventory.set_recharges(kept.recharges())
	if body.health != null and kept.max_health > 0.0:
		body.health.rescale(kept.max_health)
		body.health.reset(DownedScript.REVIVE_HEALTH if kept.down or kept.health <= 0.0 else kept.health)


## A run's party is about to enter `room`, a new one: the run as it is told for a save, when somebody keeps it
## (never in a test's own world). Changes nothing of the game.
func _tell_checkpoint(room: int) -> void:
	if events == null or _biome_given or room == EventsScript.FIRST_ROOM or not events.run_checkpoint_told.has_connections():
		return
	var checkpoint := RunCheckpoint.new()
	var start: RunStart = RunStart.of(Sim.found(self), run_id_to_play)
	checkpoint.run = start.told_as()
	checkpoint.build = Replay.build_of()
	checkpoint.take(RunStart.RECORD, start)
	var kept := KeptRun.new()
	kept.take_rooms(room, life, party_map, world_scaling, biome.map, _is_place_done)
	kept.picks = armory.picks.duplicate()
	kept.from_armory = armory.from_armory
	kept.births = actors.births()
	for seat in PLAYER_SLOTS:
		kept.wizards.append(_wizard_to_keep(seat))
	checkpoint.take(KeptRun.RECORD, kept)
	if not chamber_doors.is_on():
		var world_kept: KeptWorld = KeptWorld.of(self, _came_in_at(room))
		world_kept.props = KeptProps.of(contents, far_props, biome, life)
		checkpoint.take(KeptWorld.RECORD, world_kept)
	events.run_checkpoint_asked.emit(checkpoint)
	events.run_checkpoint_told.emit(checkpoint)


## Whether the run's place `place` is behind the party: its bosses down, in a chamber run its level left.
func _is_place_done(place: int) -> bool:
	return place < biome.map.biome_of(chamber_doors.room) if chamber_doors.is_on() else world_joins.bosses.place_done(place, life)


## Seat `seat`'s wizard for a save: the one in play, else what its player left with; null for none.
func _wizard_to_keep(seat: int) -> KeptWizard:
	var body := get_wizard(seat) as Actor
	if body == null or body.inventory == null:
		if not left_players.has(seat):
			return null
		var away: KeptWizard = KeptWizard.of(left_players.of(seat), left_players.mana_of(seat), left_players.recharges_of(seat))
		away.health = left_players.health[seat]
		away.max_health = left_players.most_health[seat]
		away.down = left_players.down[seat] != 0
		return away
	var kept: KeptWizard = KeptWizard.of(PlayerScript.loadout_of(body), body.inventory.staff_mana(), body.inventory.recharges())
	if body.health != null:
		kept.health = body.health.health
		kept.max_health = body.health.max_health
	kept.down = body.is_downed()
	return kept


## The intro first on a new save (the run of `mode` starts when it ends), else the run now, its
## seats' wizards as `party` says (as `start_run` takes it; the intro keeps none).
func _intro_then_run(player: int, party: PartyLoadout = null) -> void:
	# Never in a run that is recorded or played back: the intro takes the machine's own time, and
	# a recording must start the same on the machine that made it and on every one that plays it.
	if wants_intro() and not (frames != null and (frames.is_recording() or frames.is_playing())):
		play_intro(player)
	else:
		start_run(player, party)


## True when Play should show the intro first: it is on and this save has not seen it.
func wants_intro() -> bool:
	return intro_enabled and save != null and not save.has_flag(INTRO_SEEN)


## Show the intro for the joined players (as a run reads them); the run starts
## when it ends or is skipped.
func play_intro(requester: int) -> void:
	_intro_requester = requester
	intro = IntroScript.new()
	intro.name = INTRO_NAME
	intro.setup(_joined_players())
	intro.finished.connect(_on_intro_finished)
	state = State.INTRO
	_show_world(intro)


func _on_intro_finished(_skipped: bool) -> void:
	# The intro ends in Flow's step (`intro.step`): the run's world replaces it on the main thread.
	_swap_world(_finish_intro)


## The world swapped in place, on the main thread, the tick's steps waiting (`TreeLater.on_main`): the
## one place a step builds, shows or takes down a whole world (a run started from the stone or after
## the intro, the party back to the hub). Every function that does (`_show_world`, `_detach`, the
## layouts, the camera, the walls) runs only here or outside the steps (`_world_only_outside`).
func _swap_world(work: Callable) -> Variant:
	return TreeLater.on_main(work)


## `_swap_world` for a run's start, in the parts it is made of: the loading screen may be drawn between them.
func _swap_world_in_parts(parts: Array[Callable]) -> void:
	TreeLater.on_main_in_slices(parts)


## Checks the world is built, shown or taken down outside the tick's steps or in `_swap_world`: an
## error names any other way in (the steps change no node, perf plan change 4).
func _world_only_outside(what: String) -> void:
	if TreeLater.held():
		push_error("Flow: %s in the tick's steps outside _swap_world (perf plan change 4)." % what)


func _finish_intro() -> void:
	var shown: IntroScript = intro
	intro = null
	state = State.IDLE
	if save != null:
		save.set_flag(INTRO_SEEN)
	var started: bool = start_run(_intro_requester)
	# A run replaces the intro as the current scene; under `world_parent`, or with no run, it goes here.
	if shown != null and is_instance_valid(shown) and shown.is_inside_tree():
		_detach(shown)
	if not started:
		push_warning("Flow: the run after the intro did not start; Play starts a new one.")


## What must be ready before a room starts, as LoadTasks done behind the loading screen (empty:
## nothing to wait for). Add a task here to load something more before playing.
func play_tasks() -> Array[LoadTask]:
	var tasks: Array[LoadTask] = []
	if not ShaderWarmupScript.warmed:
		tasks.append(ShaderWarmupScript.new())
	if not SoundWarmupScript.warmed:
		tasks.append(SoundWarmupScript.new(registry))
	if not SharedPageTaskScript.built:
		tasks.append(SharedPageTaskScript.new())
	var definition := registry.get_resource(&"runs", run_id_to_play) as RunDefinition if registry != null else null
	if definition != null and not registry.rooms_unread(definition).is_empty():
		tasks.append(ShapesTaskScript.new(registry, definition))
	return tasks


## Runs `play_tasks` behind the loading screen; when they are done, `next` starts what was
## pressed. False when there is nothing to do or loading is off: the caller starts at once.
func _load_then(next: Callable) -> bool:
	# The autoload comes after Flow (last, so the game's exit frees what it should): found on use.
	if loading == null:
		loading = get_node_or_null("/root/Loading") as LoadingScript
	if not loading_enabled or loading == null:
		return false
	if not loading.run(play_tasks(), _on_loaded.bind(next)):
		return false
	state = State.LOADING
	return true


func _on_loaded(next: Callable) -> void:
	_settle_tick()
	state = State.IDLE
	next.call()


## Before Flow acts on a request the main thread sends in a drawn frame (the HUD's run requests,
## which are no commands; a load's end): the tick's steps, if they run beside the frame on the
## tick's own thread, are waited for and closed (`Tick.settle`, perf plan T4-11j), so the run is
## started or ended between ticks, as on one thread. Nothing on one thread, or when sent in a step.
func _settle_tick() -> void:
	var tick: TickScript = TickScript.of(self) as TickScript
	if tick != null:
		tick.settle()


## True when nobody is playing (core/base/command_line.gd).
func _is_automated() -> bool:
	return CommandLine.automated()


## A run will start soon that cannot wait at its start (`play_load_requested`: one two machines
## start together, net/): what must be ready before a room is loaded now, behind the loading
## screen, and Flow is idle again after. With nothing to load, or a run or a load under way,
## nothing happens.
func _on_play_load_requested() -> void:
	_settle_tick()
	if state == State.IDLE:
		_load_then(func() -> void: pass)


## This machine plays on save slot `slot` from now on (NONE: no save): its intro is that save's.
func _on_save_slot_chosen(slot: int) -> void:
	save = slots.open(slot) if slots != null else null


func _on_hub_requested(player: int) -> void:
	_settle_tick()
	# What the hub's wizards take along (the recording's, read before the hub it was made in goes).
	var party: PartyLoadout = frames.next_run_party() if frames != null else null
	# Read once: a hub that then fails to start leaves no party behind for a later recording.
	_party_back = PackedByteArray()
	# Asked for in the hub, the hub starts anew (a recording of it begins: net/ opens the room), each
	# wizard with everything it held.
	if state == State.RUNNING and mode == MODE_HUB:
		stop_run()
		_leave_trial()
	if state != State.IDLE:
		_hub_stands()
		return
	if not _load_then(_start_hub.bind(player, party)):
		_start_hub(player, party)
	_hub_stands()


## The hub, once the work before a room is loaded: after the intro on a new save, as Play's run;
## each seat's wizard as `party` says (a seat with no loadout: the hub's staffs, start cards and bag).
func _start_hub(player: int, party: PartyLoadout = null) -> void:
	mode = MODE_HUB
	_intro_then_run(player, party)
	if state == State.IDLE:
		# Nothing started (content missing): idle is MODE_RUN.
		mode = MODE_RUN


## In the hub: the run its circle would start now is told, so its world is made while the party is about
## there (`run_foreseen`): as the hub stands, as the switch chooses another run and as a seat comes or
## goes. Not under a test script (`loading_enabled`), which starts its runs as it likes.
func _foresee_from_hub() -> void:
	if loading_enabled and mode == MODE_HUB and state == State.RUNNING and not departure.is_under_way() and not _joined_players().is_empty():
		_foresee_run()


## The run that comes next is told, so its world is made ahead (`run_foreseen`); the party departs for it, or
## is in the hub still.
func _foresee_run() -> void:
	if events != null and not _biome_given:
		events.run_foreseen.emit(run_id_to_play, _joined_players().size())


## The command `run_requested` (a seat pressed A on the lit stone; the HUD sends it, heard at the
## tick's start): the party departs, for that seat, while the stone is lit: it rises
## (`party_rising`, Departure.RISE_TICKS), then the run starts Departure.TICKS later (`step`), behind
## the HUD's cover (`run_departure_changed`). The
## stone's count is the last tick's, made again when a wizard joined or left since, so it is exact here.
func _on_run_requested(player: int) -> void:
	if not is_stone_lit() or state != State.RUNNING or get_wizard(player) == null:
		return
	if departure.begin(player, Departure.To.RUN):
		_foresee_run()
		_tell_departure()


## The command `all_cards_requested` (the HUD's cheat code; owner, 2026-11-19): while the hub
## runs, the own card bag of seat `player`'s wizard, and only that one (owner: only the typer's
## wizard), holds Inventory.DEV_COPIES of every card of the registry from now on (what it held is
## replaced; its staffs keep their cards), its relics bag one of every relic of the registry it
## holds none of (run loop RL7a; `Inventory.dev_relics`), and its staff bag every premade staff it
## holds none like (hub awakening HA-C, the owner's answer 5: the hub shows none; `Inventory.dev_staffs`).
## Anywhere else, or for a seat with no wizard, it does nothing.
func _on_all_cards_requested(player: int) -> void:
	if mode != MODE_HUB or state != State.RUNNING:
		return
	var wizard := get_wizard(player) as Actor
	if wizard != null and wizard.inventory != null:
		wizard.inventory.give_cards(Inventory.dev_cards(registry))
		wizard.inventory.give_relics(Inventory.dev_relics(registry))
		wizard.inventory.give_staffs(Inventory.dev_staffs(registry))


## The command `dev_run_requested` (the developer menu's trial runs; BJ1): the party leaves the hub for
## the trial run `id` as from the rune circle, which starts the default run again after it
## (`_leave_trial`). Anywhere but in the hub, for a seat with no wizard or a run on no trial: nothing.
func _on_dev_run_requested(player: int, id: StringName) -> void:
	if mode != MODE_HUB or state != State.RUNNING or get_wizard(player) == null or not _is_trial(id):
		return
	if departure.begin(player, Departure.To.RUN):
		run_id_to_play = id
		_foresee_run()
		_tell_departure()


func _is_trial(id: StringName) -> bool:
	var run: RunDefinition = registry.get_resource(RUN_FOLDER, id) as RunDefinition if registry != null else null
	return run != null and run.trial


## A trial run is over, or never started: the circle's run is the default one again.
func _leave_trial() -> void:
	if _is_trial(run_id_to_play):
		run_id_to_play = DEFAULT_RUN_ID


## The command `dev_spawn_requested` (the developer menu; the owner, 2026-12-09): the enemy or boss
## `id` stands in front of seat `player`'s standing wizard (`DevSpawns.spot`, then the nearest clear
## ground), in the room it stands in (drawing on no room's drops), as a fight's spawn would: told to
## difficulty, spawning in in its style (a boss stands at once, as a room's boss does), and fighting.
## A boss shows its bar and plays its music by itself (`BossPresence`), and its intro opens as a boss
## room's does when none is open (`BossIntroHold`). Nothing while no world runs, for a seat with no
## standing wizard, or an id with no enemy.
func _on_dev_spawn_requested(player: int, id: StringName) -> void:
	if world == null or state != State.RUNNING:
		return
	var wizard := get_wizard(player) as Actor
	var data: EnemyBase = _enemy_data_of(id)
	if wizard == null or wizard.is_down() or data == null or data.scene == null:
		return
	var radius: float = _body_radius_of(data)
	var at: Vector2 = DevSpawns.spot(wizard.local_place(), wizard.aim, radius)
	if projectiles != null:
		at = _world_local(projectiles.grid().nearest_ground(_world_global(at), radius))
	var room: int = wizard.room
	if mode == MODE_RUN:
		_scale_for(room)
	# No home room: it draws on no room's drops (`Actor.home_room`, the loot budget), so a run's loot is
	# as it would have been.
	var enemy: Actor = _stand_enemy(world, data, at, not data.boss, &"", false, RoomGrid.NO_PLACE)
	if enemy != null and data.boss:
		var bosses: Array[Node] = [enemy]
		_open_boss_intro(bosses)


## The run, from the hub's stone, for seat `seat`: every wizard goes in as the player it
## is, with every bag, its staffs and its hands (owner, 2026-11-13: what a run's start takes along
## is the whole player), and the run's end brings everyone back to the hub.
## Its world is made by the calls it adds to `parts`.
func _start_run_from_stone(seat: int, parts: Array[Callable]) -> void:
	# The party as it stands in the hub, should the run not start; the run takes each picked seat's
	# wizard as it stands, the default build for the others (`Armory.party`).
	var in_hub: PartyLoadout = _party_of()
	var party: PartyLoadout = _with_parked(armory.party(_seats_of_wizards(), _party_of(), registry))
	mode = MODE_RUN
	_biome_given = false
	if _start_in_parts(seat, party, parts, _stone_start_ended.bind(seat, in_hub)):
		return
	# It refused before freeing anything (content missing): the hub stands as it was.
	push_warning("Flow: the run from the stone did not start, so the party stays in the hub.")
	mode = MODE_HUB
	_leave_trial()
	_tell_departure()


## The run from the stone stands, or its map was found cornered once the hub had gone: then the party goes
## back there, each wizard as it went (`in_hub`), the loading screen held down until it stands.
func _stone_start_ended(seat: int, in_hub: PartyLoadout) -> void:
	if state == State.IDLE:
		push_warning("Flow: the run from the stone did not start, so the party goes back to the hub.")
		_cover_held = true
		_return_to_hub(seat, in_hub)
	_tell_departure()


## `seat` while its wizard is in the world, else the lowest seat whose wizard is (the one that
## pressed A on the stone may leave before the run starts; it starts for whoever is left), else `seat`.
func _seat_still_here(seat: int) -> int:
	if get_wizard(seat) != null:
		return seat
	for other in PLAYER_SLOTS:
		if get_wizard(other) != null:
			return other
	return seat


## Every wizard's player loadout now, by its seat (items I4): what `start_run` makes each seat's
## wizard from, so the whole player follows the party from the hub into the run (owner,
## 2026-11-13); nothing comes back from it.
func _party_of() -> PartyLoadout:
	var out := PartyLoadout.new()
	for wizard: Node2D in _wizards:
		var seat: int = _seat_of(wizard) if is_instance_valid(wizard) else -1
		if seat >= 0 and seat < PLAYER_SLOTS:
			var loadout: PlayerLoadout = PlayerScript.loadout_of(wizard as Actor)
			# The Armory's pick rides along with the hub's own loadout (run loop RL8).
			loadout.set_starter(armory.picks[seat])
			out.put(seat, loadout)
	return _with_parked(out) if mode == MODE_HUB else out


## `party` with every parked seat's loadout put in (`_parked`: what it left the hub with, its pick in
## it), in place of anything `party` has for that seat.
func _with_parked(party: PartyLoadout) -> PartyLoadout:
	for seat in PLAYER_SLOTS:
		if _parked & (1 << seat) != 0:
			var kept: PlayerLoadout = left_players.of(seat)
			if kept != null:
				party.put(seat, kept)
	return party


## A start's `party` keeps each seat it carries with no player among `players` as parked (it left the
## hub, `_with_parked`): its loadout given back as it joins again, its pick as the party says.
func _park(party: PartyLoadout, players: Array[int]) -> void:
	_parked = 0
	if party == null:
		return
	for seat in PLAYER_SLOTS:
		var loadout: PlayerLoadout = party.of(seat)
		if loadout != null and not players.has(seat):
			left_players.keep(seat, loadout)
			_parked |= 1 << seat


## The seats whose wizards are in the world now, lowest first.
func _seats_of_wizards() -> Array[int]:
	var seats: Array[int] = []
	for seat in PLAYER_SLOTS:
		if get_wizard(seat) != null:
			seats.append(seat)
	return seats


## What a run that starts now takes along (the frames service asks, and writes it into a recording's
## header; core/sim/party_loadout.gd): in the hub, every wizard's loadout, so the hub begun anew for a
## joining machine keeps them, on every machine; on the way back to the hub (`_party_back`), from a run
## from the stone that never started the party that went, and from a run's end each seat's pick at
## the Armory alone (run loop RL8), since nothing else comes back from a run (owner, 2026-11-10);
## anywhere else nothing.
func _party_now() -> PartyLoadout:
	if mode == MODE_HUB and state == State.RUNNING:
		return _party_of()
	var back := PartyLoadout.new()
	if _party_back.is_empty():
		return back
	var problem: String = back.decode_at(_party_back, 0)
	if problem != "":
		push_warning("Flow: the party going back to the hub could not be read (%s), so it takes nothing." % problem)
		return PartyLoadout.new()
	return back


## The wizards in the world now.
func _wizard_count() -> int:
	var count: int = 0
	for wizard: Node2D in _wizards:
		if is_instance_valid(wizard):
			count += 1
	return count


## True while the hub's stone is lit: every wizard of the hub stands on it, and there is one.
func is_stone_lit() -> bool:
	return mode == MODE_HUB and hub.is_lit()


## The Armory counts each seat's wizard at its stands (none out of the hub) and tells what changed.
func _count_armory() -> void:
	var in_hub: bool = mode == MODE_HUB and state != State.IDLE and _room != null
	armory.count(in_hub, _wizards, contents, registry, events)


## The command `starter_pick_requested` (a seat's A at an Armory stand; the HUD sends it, heard at
## the tick's start): seat `player` takes `build` for the next run while its wizard stands at that
## build's stand in the hub (`Armory.pick`), and its wizard wears it at once, its staffs, hands and bag
## in place of all it held (`Armory.worn`, `Inventory.wear_loadout`; the owner, 2026-12-04).
func _on_starter_pick_requested(player: int, build: StringName) -> void:
	var in_hub: bool = mode == MODE_HUB and state == State.RUNNING and _room != null
	if not armory.pick(player, build, get_wizard(player), in_hub, contents, registry, events):
		return
	var wizard := get_wizard(player) as Actor
	var loadout: PlayerLoadout = armory.worn(player, registry)
	if wizard != null and wizard.inventory != null and loadout != null:
		var lent: int = rack.takes[player]
		wizard.inventory.wear_loadout(loadout, registry)
		if lent != StaffRack.NONE:
			# The staff it took along stays with it, holding the new build's cards.
			rack.takes[player] = StaffRack.NONE
			rack.take(player, lent, true, wizard.inventory, registry)
		# The build in place of all it held, the hub's lent cards too: lent again beside it.
		_lend_hub_bag(wizard)


## The command `rack_take_requested` (kept staffs KS4): seat `player`'s wizard, standing at the hub's rack, takes the staff
## of peg `peg` along, or hangs its own back (`StaffRack.take`).
func _on_rack_take_requested(player: int, peg: int) -> void:
	if player < 0 or player >= PLAYER_SLOTS:
		return
	var in_hub: bool = mode == MODE_HUB and state == State.RUNNING and _room != null
	var wizard := get_wizard(player) as Actor
	var at_rack: bool = in_hub and wizard != null and hub.is_at(wizard, StaffRack.PLACE, contents)
	var refused: StringName = rack.take(player, peg, at_rack, wizard.inventory if wizard != null else null, registry)
	if refused != &"" and events != null:
		events.rack_refused.emit(player, refused)


## Progression grew a staff on the rack, or undid it (kept staffs KS6): whoever takes it along holds it so at once.
func _on_staff_grown(peg: int, staff: KeptStaff) -> void:
	var taker := get_wizard(rack.taker_of(peg)) as Actor if rack.taker_of(peg) != StaffRack.NONE else null
	rack.regrow(peg, staff, taker.inventory if taker != null else null)


## A wizard let an item go: a staff lent to it hangs on the hub's rack again (`StaffRack.let_go`).
func _on_item_drop_requested(actor: int, stack: ItemStack) -> void:
	if mode != MODE_HUB or not stack.is_lent():
		return
	for wizard in _wizards:
		var body := wizard as Actor
		if body != null and body.id == actor:
			rack.let_go(body.controller.seat, stack, body.inventory)


func _count_rack() -> void:
	rack.count(mode == MODE_HUB and state != State.IDLE and _room != null, contents, events)


## The hub's rules count the wizards on its stone (none out of the hub), light the stone
## and tell what changed (`HubRules.count`).
func _count_stone() -> void:
	var in_hub: bool = mode == MODE_HUB and state != State.IDLE and _room != null
	hub.count(in_hub, _wizards, contents, events, islets.spot_places(), islets.spot_points())


## The hub's run switch a tick on, or told gone out of the hub (`RunSwitch.step`).
func _count_switch() -> void:
	var in_hub: bool = mode == MODE_HUB and state != State.IDLE and _room != null
	run_switch.step(in_hub, contents, registry, run_id_to_play, events)


## The run's meta (`Sim.meta`: the header's, the save's as the hub landed; never null).
func _hub_meta() -> RunMeta:
	var game: Sim = Sim.found(self)
	return game.meta if game != null and game.meta != null else RunMeta.new()


## The hub's islets a tick on (meta progression MP7): each raising a step on (one done: its floor and
## bridge laid into the grid at the tick's close), the islets waiting to be raised offered at their coast
## sockets (`HubRules`' spots) and what changed told to the view.
func _step_islets() -> void:
	var meta: RunMeta = _hub_meta()
	if islets.step():
		# Its floor and bridge laid into the grid at the tick's close (Flow's one laying).
		TreeLater.lay(_lay_pieces)
	islets.spots(meta)
	islets.tell(events, meta)


## The pact `pact_id` was turned on (`on`) or off in the hub (`pact_turned`, Progression's, MP13b): its
## wizard shares kept for a wizard stood in the hub from now on, as a tome rank's (the wizards standing
## now change themselves: Player hears it too).
func _on_pact_turned(pact_id: StringName, on: bool) -> void:
	if mode != MODE_HUB or state != State.RUNNING or registry == null:
		return
	var pact := registry.call(&"get_resource", PactBase.FOLDER, pact_id) as PactBase
	if pact == null:
		return
	var shares: Dictionary[StringName, int] = WizardSection.shares_at(pact.effects, 1)
	for stat: StringName in shares:
		tome_built[stat] = tome_built.get(stat, 0) + (shares[stat] if on else -shares[stat])


## A rank of hub entry `entry_id` was built (`meta_built`, Progression's, at the place command's tick):
## in the hub, the Armory's ranks it gives (meta progression MP11) are worn from now on, and a card's
## blueprint built is lent to every wizard there (`HubBag`, MP9b).
func _on_meta_built(entry_id: StringName, rank: int) -> void:
	# A rank of the Armory's (meta progression MP11): heard in the hub's steps, as Progression applies a
	# seat's purchase. The entry's own share of rank cards (`StarterSection.cards_at`), never the hub's
	# whole meta: Flow knows no owner of it.
	if mode != MODE_HUB or state != State.RUNNING or registry == null:
		return
	# A card's blueprint built at the table (meta progression MP9b): lent at once to every wizard in the
	# hub, so it is tried there; a seat away (parked) is lent it as it comes back (`_add_wizard`).
	if hub_bag.card_built(entry_id, registry, _pool()):
		for seat in PLAYER_SLOTS:
			HubBag.lend_card(HubBag.inventory_of(get_wizard(seat)), entry_id)
		return
	var entry := registry.call(&"get_resource", ContentPool.ENTRY_FOLDER, entry_id) as MetaEntry
	if entry == null:
		return
	# The tome's share of this rank (meta progression MP10), kept for a wizard stood in the hub from now
	# on (a seat joining or coming back): the wizards standing now raise themselves (Player, `meta_built`).
	var now: Dictionary[StringName, int] = WizardSection.shares_at(entry.effects, rank)
	var was: Dictionary[StringName, int] = WizardSection.shares_at(entry.effects, rank - 1)
	for stat: StringName in now:
		tome_built[stat] = tome_built.get(stat, 0) + now[stat] - was.get(stat, 0)
	# One rank a purchase (`MetaEntry.apply` builds the next rank only), so this rank's share alone.
	var more: int = StarterSection.cards_at(entry.effects, rank) - StarterSection.cards_at(entry.effects, rank - 1)
	if more <= 0:
		return
	var before: int = armory.ranks_built(more)
	# Each wizard in the hub is handed its build's new rank cards, in its bag beside all it holds, so
	# what it holds is what the run starts with (the owner, 2026-12-04).
	# A seat away from the hub (parked) has them put in what it left with, so it comes back with them.
	for seat in PLAYER_SLOTS:
		var wizard := get_wizard(seat) as Actor
		for card: StringName in armory.rank_cards_between(seat, before, registry):
			if wizard != null and wizard.inventory != null:
				wizard.inventory.add(ItemStack.of(ItemKinds.CARD, card, 1))
			elif _parked & (1 << seat) != 0:
				left_players.give(seat, StarterBuild.CARD_BAG, card)


## The islet `id` was raised (`islet_raised`, Progression's, at the place command's tick): in the hub
## its raising begins, its ground laid at the tick's close (`TreeLater.lay`, Flow's one laying).
func _on_islet_raised(id: StringName) -> void:
	if mode != MODE_HUB or state != State.RUNNING or world == null:
		return
	if islets.raise(id, _hub_meta()):
		TreeLater.lay(_lay_pieces)


## The hub's islets laid as they stand under its layout, and its grid with those up (a laying: the
## tick's close, from `_lay_pieces`).
func _lay_islets() -> void:
	if state != State.RUNNING or world == null or not is_instance_valid(world) or _layout == null or not is_instance_valid(_layout):
		return
	islets.lay(_layout, _hub_meta())
	_set_walls(world)


## By seat, the body it drives now (its wizard, or a foe it possesses; null for none, or one that is
## gone, which is nowhere: `Actor.is_gone`, unless `and_gone`): who takes a
## key and opens a key door with its own (`LockDoors.step`). Without the actors service (a test's
## world), each seat's wizard.
func _driven_bodies(and_gone: bool = false) -> Array[Node2D]:
	var out: Array[Node2D] = _driven_all if and_gone else _driven
	out.resize(PLAYER_SLOTS)
	for seat in PLAYER_SLOTS:
		var id: int = actors.actor_of_seat(seat) if actors != null else ActorsScript.NONE
		var body: Node2D = actors.node_of(id) as Node2D if id != ActorsScript.NONE else get_wizard(seat)
		out[seat] = null if not and_gone and body is Actor and (body as Actor).is_gone() else body
	return out


## A player joined while something is played. In the hub, and in a run of single rooms, its wizard stands at the
## room's spawn for joiners when it has them (the hub: south of its stone), else at the player spawn farthest from
## danger. In a run it comes in right away (the owner, 2026-12-30): as the wizard it chooses among those that
## wait for a player, or a new one with none waiting. Ignored while nothing is up, and for a slot that has a
## wizard; once the party goes home, every seat gets its wizard there.
func _on_player_joined(player: int) -> void:
	if state == State.IDLE or world == null or _room == null or player < 0 or player >= PLAYER_SLOTS:
		return
	if get_wizard(player) != null:
		return
	if mode == MODE_RUN and biome.map != null:
		if departure.is_under_way():
			return
		var picker: int = joins.picked_by[player]
		if joins.arrived(player):
			_seat_in_run(player)
			if _joined_players().has(picker):
				# Another player pressed to join on that seat before the picker's device came: the two devices
				# change places as it comes, so this wizard is the picker's, and the other player chooses.
				joins.choose(picker)
		else:
			joins.choose(player)
		_tell_choices()
		return
	var joiners: PackedVector2Array = _places.joiner_spawns
	_seat_joiner(player, joiners[player] if player < joiners.size() else _joiner_spawn(_room, player))
	_foresee_from_hub()


## True while a wizard of this run may be picked.
func _free_wizards() -> bool:
	for wizard in PLAYER_SLOTS:
		if _is_free(wizard):
			return true
	return false


## Whether wizard `wizard` waits for a player, any player: not one kept for its own.
func _is_free(wizard: int) -> bool:
	return _is_waiting(wizard) and not joins.is_kept(wizard)


func _is_waiting(wizard: int) -> bool:
	return wizard >= 0 and wizard < PLAYER_SLOTS and left_players.has(wizard) and get_wizard(wizard) == null and not joins.is_coming(wizard)


## Seat `player` picks wizard `wizard` (`wizard_pick_requested`, a command): its own at once; another's as its
## device has moved to that seat, or at once where a player who still chooses sits there: the two change places.
## One picked before it stays that player's.
func _on_wizard_pick_requested(player: int, wizard: int) -> void:
	if mode != MODE_RUN or state == State.IDLE or biome.map == null or departure.is_under_way() or not joins.is_choosing(player) or not _is_free(wizard):
		return
	if wizard == player:
		joins.done(player)
		_seat_in_run(wizard)
	elif joins.is_choosing(wizard):
		joins.done(wizard)
		_seat_in_run(wizard)
		events.seat_move_requested.emit(player, wizard)
	else:
		joins.expect(wizard, player)
		events.seat_move_requested.emit(player, wizard)
	_tell_choices()


## Wizard `wizard`'s player was lost with its machine (`wizard_keep_requested`, a command): it is theirs for `ticks`.
func _on_wizard_keep_requested(_player: int, wizard: int, ticks: int) -> void:
	if mode != MODE_RUN or state == State.IDLE or biome.map == null or wizard < 0 or wizard >= PLAYER_SLOTS:
		return
	joins.keep(wizard, clampi(ticks, 0, KEPT_MOST))
	_tell_choices()


## Seat `player` gets a new wizard: its own seat's, or, where a kept one is that seat's, the one of a seat nobody is on
## (its device moves there). With neither, the kept one is anybody's from now on: nobody waits.
func _give_new_wizard(player: int) -> void:
	if not _is_waiting(player):
		joins.done(player)
		_seat_in_run(player)
		return
	var joined: Array[int] = _joined_players()
	for other in PLAYER_SLOTS:
		if not joined.has(other) and not left_players.has(other) and get_wizard(other) == null and not joins.is_coming(other):
			joins.expect(other, player)
			events.seat_move_requested.emit(player, other)
			return
	# Every other seat is played, so who was lost has no seat to come back to either: nobody waits for it.
	joins.keep(player, 0)


## Each seat that chooses is told the wizards that wait, those kept for their own player marked; with none it may have,
## it gets a new one at once.
func _tell_choices() -> void:
	if events == null:
		return
	for seat in PLAYER_SLOTS:
		if joins.is_choosing(seat) and not _free_wizards():
			_give_new_wizard(seat)
	var waiting: Array[KeptWizard] = []
	if joins.choosing != 0:
		for wizard in PLAYER_SLOTS:
			var one: KeptWizard = _wizard_to_keep(wizard) if _is_waiting(wizard) else null
			if one != null:
				one.is_kept = joins.is_kept(wizard)
			waiting.append(one)
	for seat in PLAYER_SLOTS:
		events.wizard_choice_told.emit(seat, waiting if joins.is_choosing(seat) else ([] as Array[KeptWizard]))


## A tick of the joins: a player whose device could not move to the wizard it picked gets its own seat's.
func _step_joins() -> void:
	if joins.choosing != 0 and departure.is_under_way():
		# The party goes home: nobody chooses any more, every seat gets its wizard there.
		joins.choosing = 0
		_tell_choices()
	if joins.step_kept():
		_tell_choices()
	var seat: int = joins.step()
	if seat != WizardJoins.NONE:
		if _joined_players().has(seat) and get_wizard(seat) == null:
			_seat_in_run(seat)
		_tell_choices()


## The wizard of seat `player` comes into the run beside one that stands (else one that is down, else where the
## last of them left), materializing as a party that arrives does.
func _seat_in_run(player: int) -> void:
	var at: Vector2 = joins.left_at
	for wizard: Node2D in _wizards:
		var body := wizard as Actor
		if body != null and is_instance_valid(body) and not body.is_downed():
			at = Actor.local_place_of(body)
			break
		if at == joins.left_at and is_instance_valid(wizard):
			at = Actor.local_place_of(wizard)
	if not at.is_finite():
		at = _joiner_spawn(_room, player)
	elif projectiles != null and not _wizards.is_empty():
		# With nobody in play the room may lie unlaid: where the last one stood was clear ground.
		var taken := PackedVector2Array()
		for wizard: Node2D in _wizards:
			if is_instance_valid(wizard):
				taken.append(Actor.place_of(wizard))
		at = _world_local(WizardJoins.spot_by(_world_global(at), ChamberDoors.ARRIVE_GROUND, projectiles.grid(), taken))
	_seat_joiner(player, at)
	var joiner := get_wizard(player) as Actor
	if joiner != null:
		joiner.find_room()
		if not joiner.is_downed():
			joiner.spawn(MapTeleport.ARRIVE_SECONDS, MapTeleport.ARRIVE_STYLE)


## The wizard of seat `player`, joining the run or the hub under way, stood at `at` (see
## `_on_player_joined`).
func _seat_joiner(player: int, at: Vector2) -> void:
	# A player back after leaving this run comes back holding what it left with (`LeftPlayers`), its
	# staffs' mana too (set once it is made: its Caster's pools start full).
	# What still recharged of its relics recharges on from where it was (the recharge is the item's).
	var mana: Dictionary = left_players.mana_of(player)
	var recharges: Array = left_players.recharges_of(player)
	var health: float = left_players.health[player]
	var most_health: float = left_players.most_health[player]
	var down: bool = left_players.down[player] != 0
	var loadout: PlayerLoadout = left_players.take(player)
	_parked &= ~(1 << player)
	if loadout == null and mode == MODE_HUB:
		# A new seat in the hub wears its pick's build, else the default (`Armory.worn`; the owner,
		# 2026-12-04).
		loadout = armory.worn(player, registry)
	elif loadout == null and mode == MODE_RUN and armory.from_armory:
		# A seat joining a run from the Armory starts with the default build (run loop RL8), and no pick.
		var build: StarterBuild = armory.default_of(registry)
		if build != null:
			loadout = armory.dressed(build, registry)
			loadout.set_starter(&"")
	_add_wizard(world, _room, player, at, loadout)
	var back := get_wizard(player) as Actor
	if back != null and back.inventory != null:
		for number: int in mana:
			back.inventory.set_staff_mana(number, float(mana[number]))
		back.inventory.set_recharges(recharges)
	_count_players()
	var joiner: DownedScript = DownedScript.of(get_wizard(player))
	# In a room where a fall costs nothing (the hub), a joiner needs no moment of protection.
	if joiner != null and not _stands_up_by_itself():
		joiner.protect(DownedScript.JOIN_PROTECTION)
	_downed[player] = false
	_stand_up_left[player] = -1.0
	if mode == MODE_RUN and back != null and back.health != null and most_health > 0.0:
		# As it left: hurt, or down (the owner, 2026-12-30).
		back.health.rescale(most_health)
		back.health.reset(health if health > 0.0 else DownedScript.REVIVE_HEALTH)
		if down and joiner != null:
			joiner.fall()
	if _can_be_lost() and _restart_left >= 0.0 and not _all_down():
		_restart_left = -1.0
	# Heard at the tick's start: the stone goes out under a joiner before any command is applied.
	_count_stone()


## Remove the wizard of a player who left, what it holds kept for its return (`left_players`). If
## everyone still here is down, the restart timer starts, as when the last standing wizard goes down.
func _on_player_left(player: int) -> void:
	if player < 0 or player >= PLAYER_SLOTS:
		return
	joins.done(player)
	var wizard: Node2D = get_wizard(player)
	if wizard == null:
		_tell_choices()
		return
	_wizards.erase(wizard)
	if _wizards.is_empty():
		joins.left_at = _on_ground(Actor.local_place_of(wizard), ChamberDoors.ARRIVE_GROUND)
	# What it holds is kept for its return in this run (the owner, 2026-11-19: the whole inventory); in
	# the hub its Armory pick stays too (the owner, 2026-12-04).
	if state != State.IDLE:
		var body := wizard as Actor
		var held: Inventory = body.inventory if body != null else null
		if mode == MODE_HUB:
			rack.leave(player, held)
		var left_with: PlayerLoadout = PlayerScript.loadout_of(body)
		_parked &= ~(1 << player)
		if mode == MODE_HUB and left_with != null:
			# Parked: what it left the hub with, and its pick, kept through every restart (`_park`).
			left_with.set_starter(armory.picks[player])
			_parked |= 1 << player
		left_players.keep(player, left_with, held.staff_mana() if held != null else {}, held.recharges() if held != null else [])
		if left_with != null and body.health != null:
			left_players.keep_health(player, body.health.health, body.health.max_health, body.is_downed())
	_downed[player] = false
	_stand_up_left[player] = -1.0
	# Out of play at once; in the tick's steps its node leaves the tree, and is freed, after them.
	var body_left := wizard as Actor
	if body_left != null:
		body_left.leave_play()
	else:
		TreeLater.remove(wizard)
	TreeLater.free_node(wizard)
	_count_players()
	_count_stone()
	_foresee_from_hub()
	# Nobody is left to press A, and Flow does not step while the intro stops the game.
	if _wizards.is_empty() and (boss_intro.close(Sim.found(self)) or journey.clear(Sim.found(self))):
		_drop_stood_presses()
	if _can_be_lost() and _restart_left < 0.0 and _all_down() and not _stands_up_by_itself():
		_restart_left = restart_delay()
	# One more wizard waits for a player.
	_tell_choices()


func _on_enemy_died(player: int, enemy: Node, position: Vector2, _shot: int) -> void:
	contents.forget(enemy)
	_leave_prop(enemy as Actor)
	_note_drops(enemy as Actor)
	_dig_grave(enemy as Actor)
	_fill_in(enemy as Actor)
	_set_death_props(enemy as Actor)
	adds.orphan(enemy)
	_tell_callers()
	var finished: Array = bursts.fell(enemy)
	var fallen := enemy as Actor
	if fallen != null and fallen.data != null and fallen.data.boss:
		ending.fell_at = position
	if not departure.is_under_way() and last_foe.fell(enemy):
		# He falls before the party left: won, also with everybody down.
		_restart_left = -1.0
		if events != null:
			events.run_outcome_decided.emit(true)
	if fallen != null and not fallen.partners.is_empty():
		# Its partners fight on: they hear of it, and the last of them brings the payoff.
		finished = []
		for partner: Actor in fallen.partners:
			partner.partner_fell(fallen)
	if not finished.is_empty() and events != null:
		# The last piece of a burst fell: the payoff its body's death held back is due.
		var data: EnemyBase = _enemy_data_of(finished[1] as StringName)
		if data != null:
			events.burst_paid.emit(finished[0] as int, data, player, position)
	var shatter: ShotShatter = null
	if fallen != null and fallen.partners.is_empty() and not fallen.bursting and ((fallen.data != null and fallen.data.boss) or not finished.is_empty()):
		# Its fight is over: nothing it cast strikes any more, nor in the fight of one who comes after it (`LastFoe`).
		shatter = ClearedAir.of_boss(fallen.data if finished.is_empty() else _enemy_data_of(finished[1] as StringName))
		ClearedAir.boss_fell(fallen, position, shatter)
	var at: int = _enemies.find(enemy)
	if at >= 0:
		# Its room is checked at Flow's next step (`_step_biome`).
		_enemies.remove_at(at)
	if fallen != null and mode == MODE_RUN and fallen.room >= 0 and fallen.room < life.rooms():
		_answer_fall(fallen, shatter)


## The foe `body` fell in its room, which answers once it is won (`RoomAnswers`): as its fight is over
## (`_clear_biome_room`), or, with foes its layout placed and no fight of its own (a trial's), as the last of them falls.
## `shatter`: a boss's, whose fight ended with it (null for any other).
func _answer_fall(body: Actor, shatter: ShotShatter) -> void:
	var room: int = body.room
	var at: Vector2 = body.place()
	if life.has(room, RoomLife.STARTED) and life.has(room, RoomLife.CLEARED):
		return  # Its fight was won before: it has answered.
	room_answers.fell(room, at, body.id, shatter)
	if not life.has(room, RoomLife.STARTED) and not _foes_left_in(room) and not contents.has_foe_in(room):
		ClearedAir.room_won(spells, _world_xf * biome.room_rect(room), room_answers, room)
		room_answers.won(room, at)


## A player gave the run up (`run_give_up_requested`, a command): it is lost, and the party goes home at once.
func _on_run_give_up_requested(_player: int) -> void:
	if state != State.RUNNING or mode != MODE_RUN or departure.is_under_way() or ending.opened or last_foe.is_beaten():
		return
	_restart_left = -1.0
	if boss_intro.close(Sim.found(self)):
		_drop_stood_presses()
	journey.clear(Sim.found(self))
	_depart_for_hub(false)


## True while everyone down ends the run: in a run under way (never in the hub, where a fall costs
## nothing, nor once the run's ending has begun: it is won; nor while the boss after the last is on its way).
func _can_be_lost() -> bool:
	return state == State.RUNNING and mode == MODE_RUN and not ending.opened and not last_foe.is_safe()


func _on_player_downed(player: int) -> void:
	if player < 0 or player >= PLAYER_SLOTS:
		return
	_downed[player] = true
	if _stands_up_by_itself():
		# Every fall there costs nothing: the wizard stands up by itself, and nothing restarts.
		_stand_up_left[player] = _room.stand_up_after
		return
	if _can_be_lost() and _all_down() and _restart_left < 0.0:
		_restart_left = restart_delay()


## True while the run's room stands a downed wizard up by itself (`RoomBase.stand_up_after`: the hub).
func _stands_up_by_itself() -> bool:
	return state != State.IDLE and _room != null and _room.stand_up_after >= 0.0


## Count each seat's stand-up down by `delta`; at 0 its wizard stands up where it fell, at full
## health, protected for a moment (`_stand_up`).
func _count_stand_ups(delta: float) -> void:
	for seat in PLAYER_SLOTS:
		if _stand_up_left[seat] < 0.0:
			continue
		_stand_up_left[seat] -= delta
		if _stand_up_left[seat] <= 0.0:
			_stand_up_left[seat] = -1.0
			_stand_up(seat)


## Seat `seat`'s downed wizard stands up by itself at full health, protected for a moment.
func _stand_up(seat: int) -> void:
	var wizard: Node2D = get_wizard(seat)
	var hero: DownedScript = DownedScript.of(wizard) if wizard != null else null
	if hero == null:
		return
	var full: float = (wizard as Actor).health.max_health if (wizard as Actor).health != null else DownedScript.REVIVE_HEALTH
	if hero.revive(seat, full):
		_downed[seat] = false
	hero.protect(DownedScript.JOIN_PROTECTION)


## Seconds from everyone down until the restart.
func restart_delay() -> float:
	return RESTART_DELAY


func _on_player_revived(player: int, _reviver: int) -> void:
	if player < 0 or player >= PLAYER_SLOTS:
		return
	_downed[player] = false
	_stand_up_left[player] = -1.0
	if _can_be_lost() and _restart_left >= 0.0 and not _all_down():
		_restart_left = -1.0


func _all_down() -> bool:
	if _wizards.is_empty():
		return false
	for wizard: Node2D in _wizards:
		var seat: int = _seat_of(wizard) if is_instance_valid(wizard) else -1
		if seat >= 0 and seat < PLAYER_SLOTS and not _downed[seat]:
			return false
	return true


## The seats joined now (the frames service's: the devices', or a replay's), who play a run that
## starts. Nobody has joined when a run is asked for with the mouse: the input layer joins the
## keyboard first (core/input, `_on_run_requested`).
func _joined_players() -> Array[int]:
	return frames.joined_seats() if frames != null else ([] as Array[int])


## Tell the projectile manager where the walls and holes are: every static body on the wall layer
## (`RoomBase.WALL_LAYER`) of the room, and every one on exactly the hole layer (`HOLE_LAYER`). The
## world must be in the tree.
func _set_walls(new_world: Node2D) -> void:
	_world_only_outside("the walls laid")
	if projectiles == null or not new_world.is_inside_tree():
		return
	projectiles.clear_walls()
	for node: Node in new_world.find_children("*", "StaticBody2D", true, false):
		var body := node as StaticBody2D
		if (body.collision_layer & RoomBase.WALL_LAYER) != 0:
			projectiles.add_wall_body(body)
		elif body.collision_layer == RoomBase.HOLE_LAYER:
			# The room's holes (hub rework HR-H1, RoomBase.HOLE_LAYER), in their own grid.
			projectiles.add_hole_body(body)
	# Outside the room is the void in a room with holes (hub rework HR-H2, question 9).
	projectiles.set_holes_outside(Rect2(Vector2.ZERO, _places.size) if _places != null else projectiles.bounds())
	if mode == MODE_HUB:
		# The hub's islets up and their bridges, out of the void (meta progression MP7).
		islets.lay_grid(projectiles.grid(), _hub_meta())


func _add_camera(parent: Node2D, size: Vector2) -> void:
	_add_camera_over(parent, Rect2(Vector2.ZERO, size))


## A camera kept inside `area` (a room's, from the origin; a biome's bounds: connected biomes CB3).
func _add_camera_over(parent: Node2D, area: Rect2) -> void:
	_world_only_outside("a camera added")
	for old: Node in parent.get_children():
		if old is Camera2D:
			_detach(old)
	var camera := Camera2D.new()
	camera.position = area.get_center()
	# Feel's party camera moves and zooms it to hold this machine's wizards; the limits keep it
	# inside the room.
	camera.limit_left = floori(area.position.x)
	camera.limit_top = floori(area.position.y)
	camera.limit_right = ceili(area.end.x)
	camera.limit_bottom = ceili(area.end.y)
	# The picture shows this room from the moment it is in the tree, whatever camera was current.
	camera.ready.connect(_make_current.bind(camera), CONNECT_ONE_SHOT)
	parent.add_child(camera)


## `camera` made the viewport's current one; again when the frame's deferred calls run (before it is
## drawn) when that did not take. Godot keeps, through a processing pass (the nodes' `_process` or
## `_physics_process`, where runs start) or a group call, a list of the nodes that left a group during
## it, by their address, and skips them; a camera made at the address of a node freed earlier in the
## pass is skipped by its own `make_current` (a group call), which then does nothing, and the run had
## no camera (the split and the party camera framed nothing; on the benchmark's fixed clock, a run in
## some processes and not others). Deferred, it runs outside the pass.
static func _make_current(camera: Camera2D) -> void:
	camera.make_current()
	if not camera.is_current():
		_make_current_later.call_deferred(camera.get_instance_id())


## The camera of instance `id` made current, if it is still in the tree and enabled and no other
## camera was made current meanwhile (a run stopped, or its camera replaced, before the deferred
## calls ran).
static func _make_current_later(id: int) -> void:
	var camera := instance_from_id(id) as Camera2D
	if camera != null and camera.is_inside_tree() and camera.enabled and camera.get_viewport().get_camera_2d() == null:
		camera.make_current()


func _spawn_players(parent: Node2D, room: RoomBase, players: Array[int], party: PartyLoadout = null) -> void:
	_wizards.clear()
	for index in PLAYER_SLOTS:
		_downed[index] = false
	for index: int in players:
		var loadout: PlayerLoadout = party.of(index) if party != null else null
		# In the hub a wizard always wears a build (the owner, 2026-12-04): with no loadout, its pick's,
		# else the default (`Armory.worn`); a loadout is taken as it is, emptied or not.
		if loadout == null and mode == MODE_HUB:
			loadout = armory.worn(index, registry)
		_add_wizard(parent, room, index, Vector2.INF, loadout)


## The player spawn for a mid-run joiner: the one farthest from every enemy and
## every wizard already there (the joiner's own slot wins a tie).
func _joiner_spawn(room: RoomBase, index: int) -> Vector2:
	var spawns: PackedVector2Array = _places.player_spawns
	var best: Vector2 = spawns[index] if index < spawns.size() else Vector2.ZERO
	var best_gap: float = -1.0
	for i in spawns.size():
		var point: Vector2 = spawns[i]
		var gap: float = INF
		for enemy: Node in _enemies:
			if is_instance_valid(enemy) and enemy is Node2D:
				gap = minf(gap, point.distance_squared_to(Actor.local_place_of(enemy as Node2D)))
		for other in PLAYER_SLOTS:
			var wizard: Node2D = get_wizard(other)
			if wizard != null:
				gap = minf(gap, point.distance_squared_to(Actor.local_place_of(wizard)))
		if gap > best_gap or (gap == best_gap and i == index):
			best_gap = gap
			best = point
	return best


## True when `scene` is set and its root is an actor with a player's controller (a wizard scene
## must carry `PlayerController`, gameplay/player/player.gd).
func _is_wizard_scene(scene: PackedScene) -> bool:
	if scene == null:
		return false
	var probe: Node = scene.instantiate()
	var ok: bool = probe is Actor and PlayerScript.of(probe) != null
	probe.free()
	return ok


## The four hands of a wizard of this run's `mode`, by button, as the registry has their staffs:
## Play's and the hub's the first START_HANDS basic staffs (STARTER_HEADS) and null for an empty hand
## after them. Empty when one is missing.
func staffs_for_mode() -> Array[StaffBase]:
	var ids: Array[StringName] = []
	for at in STARTER_HEADS.size():
		ids.append(STARTER_HEADS[at] if at < START_HANDS else &"")
	var out: Array[StaffBase] = []
	if registry == null:
		return out
	for id in ids:
		if id == &"":
			out.append(null)
			continue
		var staff: StaffBase = registry.get_resource(&"wizard", id) as StaffBase
		if staff == null:
			out.clear()
			return out
		out.append(staff)
	return out


## The cards each staff of a new wizard starts with in this run's `mode`: `start_cards`, in Play and
## the hub alike.
func start_cards_for_mode() -> Array:
	return start_cards


## The card bag a new wizard gets in this run's `mode`, card id to copies (items I3): `play_bag`
## in Play and the hub alike (an entry a copy; owner, 2026-11-19). Every card is the cheat code's
## (`all_cards_requested`).
func bag_for_mode() -> Dictionary:
	var out: Dictionary = {}
	for id: StringName in play_bag:
		out[id] = int(out.get(id, 0)) + 1
	return out


## Add the wizard of seat `index` at `at` (INF: its spawn): the player `loadout` says (items I4,
## `PlayerController.seat_loadout`), or with none the mode's staffs, start cards and bag.
func _add_wizard(parent: Node2D, room: RoomBase, index: int, at: Vector2 = Vector2.INF, loadout: PlayerLoadout = null) -> void:
	var wizard := _wizard_scene.instantiate() as Actor
	var seated: PlayerController = null
	if loadout != null:
		seated = PlayerScript.seat_loadout(wizard, index, loadout, registry)
	else:
		seated = PlayerScript.seat_wizard(wizard, index, null, start_cards_for_mode().duplicate(true), staffs_for_mode(), bag_for_mode())
	if seated != null and not tome_built.is_empty():
		# The tome's ranks built in the hub since it began (meta progression MP10), beside the ruling's.
		seated.hub_shares = tome_built.duplicate()
	if seated != null and TreeLater.held():
		# Entering play in the tick's steps, out of the tree, its controller finds no service itself.
		if seated.frames == null:
			seated.frames = frames
		if seated.registry == null:
			seated.registry = registry
	if at != Vector2.INF:
		wizard.position = at
	elif index < _places.player_spawns.size():
		wizard.position = _places.player_spawns[index]
	# In play at once (its hurtbox registers it with Combat); in the tick's steps its node joins
	# `parent` after them (perf plan change 4).
	if mode == MODE_HUB:
		# Before it enters play (out of the tree it is set up later), so it starts with them.
		_lend_hub_bag(wizard)
	wizard.enter_play(parent, _actor_services())
	_wizards.append(wizard)


## In the hub, `wizard` is lent the hub's bag beside what it holds (`HubBag.lend_to`: every card of
## the run's pool and every card built since the hub began; meta progression MP9b).
func _lend_hub_bag(wizard: Actor) -> void:
	hub_bag.lend_to(HubBag.inventory_of(wizard), _pool())


## The run's pool of the registry (`Sim.pool_of`: the save's unlocks as the run or hub began).
func _pool() -> ContentPool:
	var sim: Sim = Sim.found(self)
	return sim.pool_of(registry) if sim != null else ContentPool.whole(registry)


## Every enemy still waiting in the queue of a fight under way starts spawning now, as if each group
## had come (for tests: they then land them, tests/support/spawning.gd).
func stand_all_now() -> void:
	if world == null:
		return
	for room in life.rooms():
		if not life.has(room, RoomLife.STARTED) or life.has(room, RoomLife.CLEARED):
			continue
		var queue: RoomSpawning = life.fights[room].queue
		var cards: Array[StringName] = queue.cards.duplicate()
		var staffs: Array = queue.staffs.duplicate(true)
		var ids: Array[StringName] = queue.take_all()
		if not ids.is_empty():
			_scale_for(room)
		for at in ids.size():
			_stand_queued(ids[at], biome.room_places(room), queue, room, cards[at] if at < cards.size() else &"", staffs[at] if at < staffs.size() else [])
		_check_biome_room(room)


## The queued enemy `id` starts spawning at the spawn its group takes (`RoomSpawning.spawn_for`: the
## farthest from every standing wizard first, none over a hole nor within `RoomSpawning.NEAR` of a
## wizard), stacked where one is used again and moved to the nearest clear ground. An id with no
## enemy, or a room with no spawns, stands nothing: it is dropped (it was taken off the queue).
## `elite_card`: an elite's card (connected biomes CB11; empty: no elite); `elite_staffs`: its rolled
## staffs as plain values (`StaffRow`s, RL5b; empty: none).
func _stand_queued(id: StringName, places: RoomPlaces, queue: RoomSpawning, room: int, elite_card: StringName = &"", elite_staffs: Array = []) -> void:
	var data: EnemyBase = _enemy_data_of(id)
	var spawns: PackedVector2Array = places.enemy_spawns
	if data == null or data.scene == null or spawns.is_empty():
		push_warning("Flow: the room's enemy '%s' could not stand, so it is dropped." % id)
		return
	var radius: float = _body_radius_of(data)
	var on_hole: Callable = Callable()
	if projectiles != null and projectiles.grid().has_holes():
		on_hole = func(at: Vector2) -> bool: return projectiles.grid().touches_hole(_world_global(at), radius)
	var at: Vector2 = queue.spawn_for(spawns, _standing_wizard_places(room), on_hole, stacked_position)
	if projectiles != null:
		# A body stacked beside its spawn may reach a wall or a hole's edge: the nearest clear ground
		# (the spot itself when it is clear; hub rework HR-H2).
		at = _world_local(projectiles.grid().nearest_ground(_world_global(at), radius))
	_stand_enemy(world, data, at, true, elite_card, false, room, elite_staffs)


## What the room's enemies standing or spawning cost together (`EnemyBase.cost`): how busy the room is
## (a biome's room `room`: those standing in it; NO_PLACE: all of them).
func _standing_cost(room: int = RoomGrid.NO_PLACE) -> int:
	var cost: int = 0
	var fight: RoomFight = life.fights[room] if room >= 0 and room < life.fights.size() else null
	for enemy: Node in _enemies:
		if not is_instance_valid(enemy):
			continue
		var body := enemy as Actor
		if body != null and room != RoomGrid.NO_PLACE and body.room != room:
			continue
		if body != null and body.data != null:
			cost += fight.cost_of(body.data) if fight != null else body.data.cost
	return cost


## Where the wizards standing (not down) are, in the world (in a biome's room `room` only; NO_PLACE:
## everywhere).
func _standing_wizard_places(room: int = RoomGrid.NO_PLACE) -> PackedVector2Array:
	var places := PackedVector2Array()
	for wizard: Node2D in _wizards:
		if not is_instance_valid(wizard):
			continue
		var actor := wizard as Actor
		if actor != null and room != RoomGrid.NO_PLACE and actor.room != room:
			continue
		if actor != null and not actor.is_down():
			places.append(actor.local_place())
	return places


## The enemy or boss `enemy_id` (`EnemyBase.FOLDERS`, in turn), or null.
func _enemy_data_of(enemy_id: StringName) -> EnemyBase:
	if registry == null:
		return null
	for folder: StringName in EnemyBase.FOLDERS:
		var data: EnemyBase = registry.get_resource(folder, enemy_id) as EnemyBase
		if data != null:
			return data
	return null


## One enemy of `data` stands at `at` in `parent`, among the room's fight: counted for the wizards in
## play (`Actor.players`, boss plan OB13) and told to difficulty (`enemy_standing`: scaled to the
## room, run generation RG5), both before its data is applied. With `spawn_in` it spawns in (enemy
## spawning EA3: `Actor.spawn`, set before it enters the tree, so its hurt shape is never registered
## while it spawns in), in the style `spawn_style_for` picks; `is_add` for an add (`Actor.is_add`);
## `home`: the biome's fight room it was filled into (`Actor.home_room`, its drops' budget; RL3a);
## `elite_staffs`: an elite's rolled staffs as plain values (`StaffRow`s, RL5b; empty: none), made into
## its stacks (`Actor.elite_staffs`); `called_as`, `woke_from`: an add's entry, and the prop it woke
## from. Null when no body could be made, or no actor ids are free for it and its partners.
func _stand_enemy(parent: Node2D, data: EnemyBase, at: Vector2, spawn_in: bool = false, elite_card: StringName = &"", is_add: bool = false, home: int = RoomGrid.NO_PLACE, elite_staffs: Array = [], called_as: EnemyAdds = null, woke_from: PropBase = null) -> Actor:
	if not _has_free_ids(1 + data.partners.size()):
		return null
	var enemy := RoomContents.make_body(data, elite_card != &"") as Actor
	if enemy == null:
		return null
	enemy.position = at
	# An add (boss plan OB13) is one before it comes: it carries no coins (`Actor.is_add`).
	enemy.is_add = is_add
	enemy.called_as = called_as
	enemy.woke_from = woke_from
	enemy.home_room = home
	# An elite (connected biomes CB11, decision 24): its card and its look are the body's, its health
	# Difficulty's (it hears `enemy_standing`).
	enemy.elite_card = elite_card
	if elite_card != &"":
		# Its rolled staffs (RL5b): it fights with them as rolled, and may drop one.
		for row: Variant in elite_staffs:
			var stack: ItemStack = StaffRow.stack_of(row as Array, registry) if row is Array else null
			if stack != null:
				enemy.elite_staffs.append(stack)
	enemy.lay_for(_players_in_play())
	if spawn_in:
		var style: SpawnStyle = spawn_style_for(data, _room_standing_at(at) if home == RoomGrid.NO_PLACE else home)
		enemy.spawn(style.seconds, style.id)
	elif data.entrance != null:
		entrances.lay(enemy)
	if events != null:
		events.enemy_standing.emit(enemy)
	# In play at once; in the tick's steps its node joins `parent` after them (perf plan change 4).
	enemy.enter_play(parent, _actor_services())
	enemy.find_room()
	_enemies.append(enemy)
	if not data.partners.is_empty():
		_stand_partners(enemy, home)
	return enemy


## The partners of the boss `lead` stand beside it (`EnemyBase.partners`), each a foe of the room as it is
## (`home`), and all of them know each other. They are its line (`bursts`): the fight's payoff comes as the
## last of them all falls.
func _stand_partners(lead: Actor, home: int) -> void:
	var together: Array[Actor] = [lead]
	for at in lead.data.partners.size():
		var data: EnemyBase = _enemy_data_of(lead.data.partners[at])
		if data == null or data.scene == null or not data.partners.is_empty():
			push_warning("Flow: '%s' has a partner '%s' that cannot stand beside it." % [lead.name, lead.data.partners[at]])
			continue
		var radius: float = _body_radius_of(data)
		var slide: Callable = projectiles.grid().slide_body if projectiles != null else Callable()
		var spot: Vector2 = RoomAdds.beside(lead.local_place(), at, radius, slide)
		if projectiles != null:
			spot = _world_local(projectiles.grid().nearest_ground(_world_global(spot), radius))
		var partner: Actor = _stand_enemy(world, data, spot, false, &"", false, home)
		if partner != null:
			partner.harm = lead.harm
			together.append(partner)
			bursts.track(partner, lead.id, lead.data.id)
	for body in together:
		for other in together:
			if other != body:
				body.partners.append(other)


## The services a body Flow makes in the tick's steps is handed (`Actor.enter_play`): Flow's own.
func _actor_services() -> ActorServices:
	return ActorServices.of(events, combat, projectiles, spells, actors, registry)


## The style an enemy of `data` spawns in in, in room `room` of the biome played (spawn styles AS2):
## `SpawnStyle.pick` from the registry, the enemy and the biome the room stands in
## (`BiomeMap.biome_id_of`: a borrowed room's is the borrower's), a bridge's that of the room at its
## first end. No such place: the room played now's (none with no room).
func spawn_style_for(data: EnemyBase, room: int = RoomGrid.NO_PLACE) -> SpawnStyle:
	var of_biome: StringName = _room.biome if _room != null else &""
	var map: BiomeMap = biome.map
	if map != null and room >= map.rooms() and room < map.rooms() + map.bridges():
		room = map.end_room(room - map.rooms(), 0)
	if map != null and room >= 0 and room < map.rooms() and map.biome_id_of(room) != &"":
		of_biome = map.biome_id_of(room)
	return SpawnStyle.pick(registry, data, of_biome)


## The room world-local point `at` is in (NO_PLACE: none, or a world with no places).
func _room_standing_at(at: Vector2) -> int:
	return projectiles.grid().place_at(_world_global(at)) if projectiles != null else RoomGrid.NO_PLACE


## The room's enemies are forgotten (they went with the room), those still to come,
## their adds and the boss's intro too (closed if open: the game goes on).
func _forget_enemies() -> void:
	_enemies.clear()
	adds.clear()
	adds_calls.clear()
	adds_circles.clear()
	bursts.clear()
	entrances.clear()
	graves.clear()
	regrowth.clear()
	prop_calls.clear()
	room_answers.clear()
	var was_open: bool = boss_intro.opened
	boss_intro.clear(Sim.found(self))
	if was_open:
		_drop_stood_presses()
	ending.close(Sim.found(self))
	fallen_boss.clear()
	last_foe.clear()


## The wizards in play (1 at least): what an enemy's health and a phase's adds are counted for.
func _players_in_play() -> int:
	return maxi(_wizards.size(), 1)


## A wizard joined or left: every enemy standing counts the wizards in play again (its health by
## `EnemyBase.health_per_player`, keeping its share), in a run never more than it was laid for: one who joins in a
## fight finds the enemies as they were (the owner, 2026-12-30).
func _count_players() -> void:
	var players: int = _players_in_play()
	contents.count_players(players, mode == MODE_RUN)
	for enemy: Node in _enemies:
		var actor := enemy as Actor if is_instance_valid(enemy) else null
		if actor != null:
			actor.count_players(mini(players, actor.laid_for) if mode == MODE_RUN else players)


## The body `actor` calls the adds `entry` (its entry `key`; a `wave` or its phase's burst; boss plan
## OB13): as many as the entry names for the wizards in play, under its cap of those alive, on a
## ring round the body or at the room's enemy spawns, each spawning (`_stand_enemy`). Only for a body Flow stood,
## while a room is up; an id the registry has no enemy for stands nothing (a warning).
func _on_adds_requested(actor: int, entry: EnemyAdds, key: int, wave: bool) -> void:
	var caller: Actor = _enemy_of(actor) if entry != null and world != null and state != State.IDLE else null
	if caller != null:
		_stand_adds(caller, entry, key, wave)


## The body `actor` lets go of the adds of its entry `key` (`adds_dismissed`): those standing crumble
## (`_crumble_orphans`), those to come do not.
func _on_adds_dismissed(actor: int, key: int) -> void:
	var caller: Actor = _enemy_of(actor)
	if caller == null:
		return
	adds.dismiss(caller, key)
	if adds_calls.drop(caller, key):
		adds.changed = true
	_tell_callers()


## The body `actor` bursts into the adds of its phase `phase` (`burst_requested`, `EnemyPhase.bursts`):
## each entry's burst stands as `adds_requested` stands one, and the pieces of the entries that stay
## are its line (`bursts`); if any piece stood, the body is marked `bursting` and crumbles, its payoff
## held back for the last of its line (`burst_paid`). If none could stand it lives on: the fight is
## never won for free.
func _on_burst_requested(actor: int, phase: int) -> void:
	var caller: Actor = _enemy_of(actor) if world != null and state != State.IDLE else null
	if caller == null or caller.data == null or phase < 0 or phase >= caller.data.phases.size() or caller.data.phases[phase] == null:
		return
	var entries: Array[EnemyAdds] = caller.data.phases[phase].adds
	var stood: int = 0
	for k in mini(entries.size(), Phases.ADDS_MOST):
		var entry: EnemyAdds = entries[k]
		if entry == null or entry.count + entry.per_player <= 0:
			continue
		for piece: Actor in _stand_adds(caller, entry, Phases.adds_key(phase, k), false):
			stood += 1
			if entry.stays:
				bursts.track(piece, caller.id, caller.data.id)
	if stood == 0:
		push_warning("Flow: '%s' could not burst (no piece stood); it fights on." % caller.name)
		return
	# Its payoff waits for its line; with no piece that stays (only adds that crumble with it), none.
	caller.begin_burst(bursts.standing(caller.id) > 0 and not caller.is_dying())
	events.crumble_requested.emit(caller.id)


## The adds `entry` of `caller` (its entry `key`; a `wave` or its phase's burst) called: as many as the
## entry names for the wizards in play (every prop it may wake: `EnemyAdds.every_prop`), under its cap
## of those alive and still to come. All at once, or with a `gap` the first now and the rest one after
## another, or none before its `wait` is over (`adds_calls`). Those that stood now.
func _stand_adds(caller: Actor, entry: EnemyAdds, key: int, wave: bool) -> Array[Actor]:
	var stood: Array[Actor] = []
	var data: EnemyBase = _enemy_data_of(entry.enemy)
	if data == null or data.scene == null:
		push_warning("Flow: '%s' calls the adds '%s', which the registry has no enemy for." % [caller.name, entry.enemy])
		return stood
	var players: int = _players_in_play()
	var wanted: int = entry.wave_for(players) if wave else entry.burst_for(players)
	if entry.at == EnemyAdds.At.PROPS and entry.every_prop and players >= entry.least_players:
		# Those a call still under way is to wake are spoken for.
		wanted = maxi(wanted, _wakeable(caller, entry).size() - adds_calls.to_come(caller, key))
	var count: int = entry.allowed(wanted, adds.alive(caller, key) + adds_calls.to_come(caller, key), players)
	var turn: int = adds.stood
	if count > 0:
		caller.show_cue(entry.called_cue)
	var now: int = 0 if entry.wait > 0.0 else mini(count, 1) if entry.gap > 0.0 else count
	for n: int in now:
		var add: Actor = _stand_add(caller, entry, key, n, count, turn)
		if add != null:
			stood.append(add)
	if now < count:
		adds_calls.add(caller, entry, key, now, count, turn)
		# Those to come count at once: a caller held by them is not let go by the first one's fall.
		adds.changed = true
	_tell_callers()
	return stood


## The `n`-th of a call of `of` adds of `caller`'s `entry` stands: at a prop it wakes, at the room's
## enemy spawns, or on a ring round the body (turned by `turn`), spawning in (`_stand_enemy`). Null when
## no body could be made.
func _stand_add(caller: Actor, entry: EnemyAdds, key: int, n: int, of: int, turn: int) -> Actor:
	var woken: Array[Node2D] = _wakeable(caller, entry) if entry.at == EnemyAdds.At.PROPS else ([] as Array[Node2D])
	var prop: Actor = woken[0] as Actor if not woken.is_empty() else null
	var data: EnemyBase = _enemy_data_of(entry.woken_from(prop.prop.role) if prop != null else entry.enemy)
	if data == null or data.scene == null:
		return null
	if mode == MODE_RUN:
		_scale_for(caller.room)
	var spawns: PackedVector2Array = _places_for(caller.room).enemy_spawns
	var radius: float = _body_radius_of(data)
	var at: Vector2
	if entry.at == EnemyAdds.At.SPAWNS and not spawns.is_empty():
		at = stacked_position(spawns[adds.stood % spawns.size()], adds.stood / spawns.size())
	else:
		if prop != null:
			at = _world_local(Actor.place_of(prop))
		elif entry.halves > 0.0:
			at = _world_local(Actor.place_of(caller))
		else:
			var reach: float = caller.hurtbox.outer_radius() if caller.hurtbox != null else caller.wall_radius()
			var slide: Callable = projectiles.grid().slide_body if projectiles != null else Callable()
			at = RoomAdds.ring(_world_local(Actor.place_of(caller)), reach, radius, n, of, slide, turn)
		if projectiles != null and projectiles.grid().touches_hole(_world_global(at), radius):
			# A spot over a hole takes the nearest ground (hub rework HR-H2).
			at = _world_local(projectiles.grid().nearest_ground(_world_global(at), radius))
	# An add spawns in as the room's enemies do (enemy spawning, the owner's question 3).
	var add: Actor = _stand_enemy(world, data, at, not data.boss and entry.halves == 0.0, &"", true, RoomGrid.NO_PLACE, [], entry, prop.prop if prop != null else null)
	if add == null:
		return null
	add.called_from = Actor.place_of(caller)
	add.harm = caller.harm
	if entry.halves > 0.0:
		add.become_half(caller)
		caller.show_cue(entry.tied_cue)
		combat.tow(EventsScript.NO_PLAYER, add, Vector2(entry.halves, 0.0))
		combat.tow(EventsScript.NO_PLAYER, caller, Vector2(-entry.halves, 0.0))
	if prop != null:
		_replace_prop(caller.id, prop)
	adds.track(add, caller, key, entry.stays)
	if entry.circles():
		adds_circles.join(add, caller, key, entry.circle_places(of, _players_in_play()))
	return add


## The props of `caller`'s room an add of `entry` may wake (`EnemyAdds.prop_roles`), the nearest to the
## caller first (of two as near, the one stood first): not one that is going, that still spawns in, that
## somebody possesses, that is in a state with nothing left of it (`PropState.gone`), or, where the entry
## wakes whole ones only (`EnemyAdds.whole_only`), that has left its first state.
func _wakeable(caller: Actor, entry: EnemyAdds) -> Array[Node2D]:
	var found: Array[Node2D] = []
	var from: Vector2 = Actor.place_of(caller)
	for role: StringName in entry.prop_roles:
		for body: Node2D in contents.with_role(role):
			var actor := body as Actor
			var in_state: PropState = actor.state_triggers.current() if actor.state_triggers != null else null
			if actor.is_dying() or actor.is_leaving() or actor.is_spawning() or actor.possessed_by != null or (in_state != null and in_state.gone):
				continue
			if entry.whole_only and actor.state_triggers != null and not actor.state_triggers.in_first_state():
				continue
			if _room_at(Actor.place_of(actor)) != _room_at(from):
				continue
			var far: float = Actor.place_of(actor).distance_squared_to(from)
			var i: int = found.size()
			while i > 0 and Actor.place_of(found[i - 1]).distance_squared_to(from) > far:
				i -= 1
			found.insert(i, body)
	return found


## The room (a place of the grid) at `at` in the world, NO_PLACE with none.
func _room_at(at: Vector2) -> int:
	if projectiles == null or projectiles.grid().places() == 0:
		return RoomGrid.NO_PLACE
	return projectiles.grid().place_at(at)


## The prop `prop` goes, another body in its place (an add of the actor `by`, or a prop risen again: NO_PLAYER):
## told (`prop_woken`), then gone quietly, as one a black hole swallows.
func _replace_prop(by: int, prop: Actor) -> void:
	contents.forget(prop)
	if events != null:
		events.prop_woken.emit(by, prop)
	prop.die(EventsScript.NO_PLAYER)


## The add `add` fell: the prop it woke from stands again where it lies, on the nearest ground, in its
## entry's state (`EnemyAdds.leaves_prop`), fading in.
func _leave_prop(add: Actor) -> void:
	if add == null or add.woke_from == null or add.called_as == null or not add.called_as.leaves_prop or world == null or state == State.IDLE:
		return
	var at: Vector2 = _on_ground(_world_local(Actor.place_of(add)), add.wall_radius())
	var style: SpawnStyle = registry.get_resource(SpawnStyle.FOLDER, LEFT_STYLE) as SpawnStyle if registry != null else null
	var left := contents.stand_prop(world, add.woke_from, at, _places_for(add.room), _actor_services(), style if style != null else SpawnStyle.from_default()) as Actor
	if left == null:
		return
	left.find_room()
	if add.called_as.leaves_state != &"" and left.state_triggers != null and left.state_triggers.state_id() != add.called_as.leaves_state:
		if not left.state_triggers.enter(add.called_as.leaves_state):
			push_warning("Flow: the prop '%s' an add leaves has no state '%s'." % [add.woke_from.id, add.called_as.leaves_state])


## The body `fallen` fell: a boss's drops lie beside where it did (`BossBurial.beside`, as the Items area lays them).
func _note_drops(fallen: Actor) -> void:
	if fallen == null or fallen.data == null or not fallen.data.boss or world == null or projectiles == null or state == State.IDLE:
		return
	graves.fell(_world_local(BossBurial.beside(fallen.data, Actor.place_of(fallen), projectiles.grid())))


## The boss `boss` fell: its grave is where it lies, or as near as there is ground to walk round it, clear of
## what the room lays out as it is cleared and of what the boss dropped (`Graves`). With no such ground near it
## lies on the nearest there is, and nothing is left there.
func _dig_grave(boss: Actor) -> void:
	if boss == null or boss.data == null or boss.data.burial == null or world == null or projectiles == null or state == State.IDLE:
		return
	var grid: RoomGrid = projectiles.grid()
	var died: Vector2 = Actor.place_of(boss)
	var off: Array[Rect2] = _laid_out(boss.room)
	off.append(Rect2(_world_local(BossBurial.beside(boss.data, died, grid)), Vector2.ZERO).grow(GRAVE_OFF_DROPS))
	for row in graves.rooms.size():
		off.append(Rect2(graves.places[row], Vector2.ZERO).grow(Graves.ROOM))
	# What stands there covers what lies up behind it too.
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, boss.data.burial.leaves) as PropBase if registry != null and boss.data.burial.leaves != &"" else null
	if data != null:
		for n in off.size():
			off[n] = off[n].grow_side(SIDE_BOTTOM, data.extent().size.y)
	var is_clear: Callable = func(at: Vector2) -> bool:
		return Graves.room_round(at, grid) and grid.line_clear(died, at) and SpecialPlaces.clear_of(_world_local(at), off)
	var at: Vector2 = Graves.spot(died.floor(), is_clear)
	var bare: bool = at == Vector2.INF
	if bare:
		at = grid.nearest_ground(died.floor(), boss.wall_radius()).floor()
	graves.dig(boss.id, boss.room, _world_local(at), boss.data.burial, bare)


## What lies, or will as it is cleared, on the floor of `room` (world-local boxes, grown by what a stone
## there would cover): its players' rewards, its keys and the portal home.
func _laid_out(room: int) -> Array[Rect2]:
	var off: Array[Rect2] = []
	if mode != MODE_RUN or biome.map == null or room < 0 or room >= biome.map.rooms():
		return off
	var kind: RoomKind = _kind_of(room)
	if kind != null and kind.rewards != &"":
		for spot: Vector2 in _reward_spots(room):
			off.append(Rect2(spot, Vector2.ZERO).grow(SpecialPlaces.KEY_OFF_ITEM))
	if locks.key_drops.has(room):
		for spot: Vector2 in _key_spots(room, locks.key_drops.count(room)):
			off.append(Rect2(spot, Vector2.ZERO).grow(SpecialPlaces.KEY_OFF_ITEM))
	if gates.opens_home(room):
		off.append(Rect2(_portal_middle(room), Vector2.ZERO).grow(GRAVE_OFF_PORTAL))
	return off


## The graves' step: each told once, then what it leaves stands as it is due, its room laid and awake and
## nobody in its way.
func _step_graves(delta: float) -> void:
	for row in range(graves.rooms.size() - 1, -1, -1):
		if graves.told[row] == 0:
			graves.told[row] = 1
			if events != null:
				events.boss_buried.emit(graves.actors[row], _world_global(graves.places[row]))
			if graves.props[row] == &"":
				graves.remove(row)
			continue
		graves.left[row] = maxf(graves.left[row] - delta, 0.0)
		if graves.left[row] <= 0.0 and _stand_on_grave(row):
			graves.rise(row)


## What the grave `row` leaves rises there. True when the row is done with.
func _stand_on_grave(row: int) -> bool:
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, graves.props[row]) as PropBase if registry != null else null
	if data == null:
		push_warning("Flow: the prop '%s' a grave leaves is not in the registry, so it does not stand." % graves.props[row])
		return true
	if not _may_rise(data, graves.places[row], graves.rooms[row]):
		return false
	_raise_prop(data, graves.places[row], graves.rooms[row], graves.styles[row])
	return true


## Whether the prop `data` may rise at `at` (world-local) of `room` now: the room laid and awake, nobody in its way.
func _may_rise(data: PropBase, at: Vector2, room: int) -> bool:
	if mode == MODE_RUN and room >= 0 and room < life.rooms() and not (laying.is_laid(room) and life.is_awake(room)):
		return false
	return _nobody_on(Rect2(_world_global(at) + data.ground_rect().position, data.ground_rect().size))


## The prop `data` rises out of the ground at `at` (world-local) of `room`, in the style `style_id`.
func _raise_prop(data: PropBase, at: Vector2, room: int, style_id: StringName) -> void:
	var style: SpawnStyle = registry.get_resource(SpawnStyle.FOLDER, style_id) as SpawnStyle
	var risen := contents.stand_prop(world, data, at, _places_for(room), _actor_services(), style if style != null else SpawnStyle.from_default()) as Actor
	if risen != null:
		risen.find_room()


# --- Props that rise again ----------------------------------------------------------------


## How the props of `room` rise again, or null.
func _regrowth_of(room: int) -> PropRegrowth:
	if mode != MODE_RUN or biome.map == null or registry == null or room < 0 or room >= biome.map.rooms():
		return null
	var template := registry.get_resource(ROOM_FOLDER, biome.map.room_templates[room]) as RoomBase
	return template.regrowth if template != null else null


## A prop came into another state: broken where its room lets it rise again, its time begins.
func _on_prop_state_changed(actor: int, to: StringName) -> void:
	var prop := actors.node_of(actor) as Actor if actors != null else null
	if prop == null or prop.prop == null:
		return
	if mode == MODE_HUB and run_switch.heard(prop, to):
		if not departure.is_under_way():
			run_id_to_play = RunSwitch.after(run_id_to_play, registry)
			_foresee_from_hub()
		return
	var room: int = _room_at(prop.place())
	var rule: PropRegrowth = _regrowth_of(room)
	if rule != null and rule.takes(prop.prop.id, to) and not life.has(room, RoomLife.CLEARED):
		regrowth.broke(room, actor, rule.after)


## The attack of `actor` calls `count` broken props of its room up.
func _on_props_raise_requested(actor: int, count: int) -> void:
	var caller := actors.node_of(actor) as Actor if actors != null else null
	if caller == null or regrowth.rooms.is_empty():
		return
	var room: int = _room_at(caller.place())
	var players := PackedVector2Array()
	for seat in PLAYER_SLOTS:
		var id: int = actors.actor_of_seat(seat)
		var wizard := actors.node_of(id) as Actor if id >= 0 else null
		if wizard != null and not wizard.is_down() and _room_at(wizard.place()) == room:
			players.append(wizard.place())
	regrowth.call_up(room, count, players, func(row: int) -> Vector2:
		var broken := actors.node_of(regrowth.actors[row]) as Actor
		return broken.place() if broken != null else Vector2.INF)


## The phase `phase` of `actor` sets props of its room (`PropCalls`): for a body Flow stood.
func _on_props_set_requested(actor: int, props: PhaseProps, phase: int) -> void:
	var caller: Actor = _enemy_of(actor) if props != null and world != null and state != State.IDLE else null
	if caller != null:
		prop_calls.add(caller, props, phase, _room_at(caller.place()))


## The floor of the room `actor` is in gives way as `how` says.
func _on_floor_break_requested(actor: int, how: FloorBreak) -> void:
	var body: Actor = _enemy_of(actor) if world != null and state != State.IDLE else null
	if body != null:
		floor_breaks.begin(_room_at(body.place()), how, biome)


## What fell of a floor this tick is a hole from the tick's close on.
func _lay_fallen_floor() -> void:
	if projectiles != null:
		floor_breaks.lay_fallen(projectiles.grid(), biome)


## The body `actor` digs the prop `dig` names near `toward`: where there is ground to walk all round it, clear of what
## its room lays out as it is cleared, of every body and of the others (`Diggings`); nothing with no such place.
func _on_prop_dig_requested(actor: int, dig: PropDig, toward: Vector2) -> void:
	var caller: Actor = _enemy_of(actor) if dig != null and world != null and state != State.IDLE else null
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, dig.prop) as PropBase if caller != null and registry != null else null
	if data == null or caller.digs == null or projectiles == null:
		return
	var grid: RoomGrid = projectiles.grid()
	var room: int = _room_at(caller.place())
	var off: Array[Rect2] = _laid_out(room)
	var claim: Rect2 = Diggings.claim(data, dig)
	for node: Node in room_props():
		# Whoever dug it, and one still being dug, which blocks nothing yet.
		var other := node as Actor
		if other != null and other.prop == data and not other.is_dying() and dig.counts.has(other.state_triggers.state_id()):
			off.append(Rect2(_world_local(other.place()) + claim.position, claim.size).grow(dig.ring))
	var is_clear: Callable = func(at: Vector2) -> bool:
		return _room_at(at) == room and Diggings.keeps_off(Rect2(_world_local(at) + claim.position, claim.size), off) and Diggings.fits(at, data, dig, grid) and grid.line_clear(caller.place(), at) and _nobody_on(Rect2(at + data.ground_rect().position, data.ground_rect().size))
	var at: Vector2 = Graves.spot(toward.floor(), is_clear, dig.within, Diggings.STEP)
	if at == Vector2.INF:
		return
	var dug := contents.stand_prop(world, data, _world_local(at), _places_for(room), _actor_services()) as Actor
	if dug != null:
		dug.find_room()
		caller.digs.add(dug.id, dig)
		if dug.health != null:
			dug.health.spared_by = actor


## The body `dead` fell: the props of its room its data names are set, one after another (`EnemyBase.death_props`).
func _set_death_props(dead: Actor) -> void:
	if dead == null or dead.data == null or not dead.partners.is_empty():
		return
	for props: PhaseProps in dead.data.death_props:
		prop_calls.add(dead, props, PropCalls.DEAD, _room_at(dead.place()))


## The body `dead` fell: what it dug is filled in.
func _fill_in(dead: Actor) -> void:
	if dead == null or dead.digs == null:
		return
	for n in dead.digs.ids.size():
		events.prop_state_requested.emit(dead.digs.ids[n], dead.digs.fills[n])
	dead.digs.let_go()


## The broken props' step, while their rooms' fights last: the due ones rise in the order they broke, no more
## at a time than their room says but for those called up. A room cleared keeps what is broken.
func _step_regrowth(delta: float) -> void:
	var row: int = 0
	while row < regrowth.rooms.size():
		var room: int = regrowth.rooms[row]
		var rule: PropRegrowth = _regrowth_of(room)
		var broken := actors.node_of(regrowth.actors[row]) as Actor if actors != null else null
		if rule == null or life.has(room, RoomLife.CLEARED) or broken == null or broken.is_dying() or broken.prop == null or not rule.takes(broken.prop.id, broken.state_triggers.state_id()):
			regrowth.remove(row)
			continue
		if life.has(room, RoomLife.STARTED):
			regrowth.left[row] = maxf(regrowth.left[row] - delta, 0.0)
			if regrowth.left[row] <= 0.0 and (regrowth.called[row] != 0 or _rising_in(room, rule) < rule.at_once) and _may_rise(broken.prop, _world_local(broken.place()), room):
				var data: PropBase = broken.prop
				var at: Vector2 = _world_local(broken.place())
				regrowth.remove(row)
				_replace_prop(EventsScript.NO_PLAYER, broken)
				_raise_prop(data, at, room, rule.style)
				continue
		row += 1


## How many props of `room` that `rule` lets rise are rising now.
func _rising_in(room: int, rule: PropRegrowth) -> int:
	var count: int = 0
	# Its own walk of the list, not `of_kind`, which makes a list: asked each step while others wait their turn.
	for body in contents.bodies:
		var prop: Actor = body as Actor if is_instance_valid(body) else null
		if prop != null and prop.prop != null and prop.is_spawning() and rule.props.has(prop.prop.id) and _room_at(prop.place()) == room:
			count += 1
	return count


## Whether no body stands in the way of `ground` (world pixels): one that can move near it, or another's solid
## ground in it. What is walked over (rubble) is no hindrance.
func _nobody_on(ground: Rect2) -> bool:
	if actors == null:
		return true
	var count: int = actors.all_ids(_ids_scratch)
	for n in count:
		var body := actors.node_of(_ids_scratch[n]) as Actor
		if body == null or body.is_dying():
			continue
		if body.mover == null:
			if projectiles != null and projectiles.grid().footprint_of(body.id).intersects(ground):
				return false
		elif not Graves.out_of_the_way(body.place(), body.wall_radius(), ground):
			return false
	return true


## As an add stood or went (or a call ended), every body that calls adds is told of its own: how many of
## each entry of its phase live or are to come (`Phases.count_adds`), and the elements it is lent
## (`Caster.lend`).
func _tell_callers() -> void:
	if not adds.changed:
		return
	adds.changed = false
	for enemy: Node in _enemies:
		var caller := enemy as Actor if is_instance_valid(enemy) else null
		if caller == null or caller.phases == null or caller.phases.current < 0:
			continue
		for entry in caller.phases.adds_up.size():
			var key: int = Phases.adds_key(caller.phases.current, entry)
			caller.phases.count_adds(key, adds.alive(caller, key) + adds_calls.to_come(caller, key))
		if caller.caster != null:
			caller.caster.lend(adds.lent_to(caller))


## The enemy standing in the room whose actor id is `actor`, or null.
func _enemy_of(actor: int) -> Actor:
	for enemy: Node in _enemies:
		var body := enemy as Actor if is_instance_valid(enemy) else null
		if actor >= 0 and body != null and body.id == actor:
			return body
	return null


## How wide the ground of an enemy of `data` is against the walls (its scene's `Footprint` circle, else
## the default one), at its data's size: the room an add needs on the ring. Read from its scene's
## state (`SceneState`), no body made.
static func _body_radius_of(data: EnemyBase) -> float:
	var base: float = Footprint.DEFAULT_RADIUS
	var scene_state: SceneState = data.scene.get_state() if data.scene != null else null
	if scene_state != null:
		for node in scene_state.get_node_count():
			if scene_state.get_node_name(node) != &"Footprint" or scene_state.get_node_path(node, true) != NodePath("."):
				continue
			for p in scene_state.get_node_property_count(node):
				if scene_state.get_node_property_name(node, p) == &"radius":
					base = float(scene_state.get_node_property_value(node, p))
	return base * (data.size if data.size > 0.0 else 1.0)


## The adds whose caller died crumble (boss plan OB13), each through Combat (`crumble_requested`):
## its death is told as any other, and the room is cleared when the last is down.
## An add that went without a death told, or that Combat could not crumble (no health), is forgotten
## here, so the room is cleared all the same.
func _crumble_orphans() -> void:
	if events == null or not adds.has_orphans():
		return
	for add: Node in adds.orphans():
		var actor := add as Actor
		if actor == null or actor.is_dying() or actor.is_spawning():
			# One still spawning crumbles once it has landed (a later step), its death told, so it
			# never leaves mid-rise in one jump.
			continue
		events.crumble_requested.emit(actor.id)
		if is_instance_valid(actor) and not actor.is_dying():
			# Combat could not crumble it: it goes from the room's fight as it is.
			adds.orphan(actor)
			_enemies.erase(actor)
			# Out of play at once; its node leaves the tree, and is freed, after the tick's steps.
			actor.leave_play()
			TreeLater.free_node(actor)
	adds.forget_gone()
	for at in range(_enemies.size() - 1, -1, -1):
		if not is_instance_valid(_enemies[at]):
			_enemies.remove_at(at)
	# Their rooms are checked by Flow's step (`_step_biome`).


## Forget the old run: wizards leave `Combat` (the enemies do it themselves when
## they leave the tree) and the old world is freed.
func _clear_run() -> void:
	screen_wait.clear(Sim.found(self))
	journey.clear(Sim.found(self))
	islets.clear()
	if combat != null:
		for wizard: Node2D in _wizards:
			if is_instance_valid(wizard):
				combat.unregister_actor(wizard)
	_wizards.clear()
	left_players.clear()
	_parked = 0
	if biome.map != null and events != null:
		# A biome's world goes as a whole: what was cast in it ends with it.
		events.room_left.emit(EventsScript.ALL_ROOMS)
	if biome.map != null and projectiles != null:
		# No place is left once the biome goes (a later room lays its own grid).
		projectiles.grid().clear_places()
	_forget_enemies()
	contents.clear()
	far_props.clear()
	_move_spots.resize(0)
	biome.clear()
	laying.clear()
	_rested_for = -1
	_tell_biome_areas()
	_tell_last_foe()
	last_fight_door.forget()
	life.clear()
	gates.clear()
	locks.clear()
	build_gates.lay(null, null, null)
	puzzles.forget()
	tricks.forget()
	lodger.forget()
	isles.forget()
	floor_breaks.clear()
	passed_gates.clear()
	runes.clear()
	teleports.forget()
	teleports.waiting.fill(MapTeleport.NONE)
	fades.clear()
	boss_joins.clear()
	boss_joins.forget()
	world_scaling.clear()
	chamber_doors.clear()
	joins.clear()
	_tell_choices()
	# Cleared whole, told only when there were joins: a map with none (a chamber run's) has its bosses.
	var joined: bool = world_joins.joins() > 0
	world_joins.clear()
	if joined:
		world_joins.tell(null, true)
		world_joins.tell_door(null, life, true)
	if pockets.pockets() > 0:
		pockets.clear()
		pockets.tell(null, null, true)
	if party_map.rooms() > 0:
		party_map.clear()
		_tell_seen(false)
		_tell_cleared(false)
	if world != null and is_instance_valid(world):
		_wake_bodies()
		_detach(world)
	world = null
	_layout = null
	_layout_of = &""


## Put the world in the tree. Without `world_parent` it becomes the current scene
## and whatever scene was current (the main menu) goes away.
func _show_world(new_world: Node2D) -> void:
	_world_only_outside("a world shown")
	if world_parent != null:
		world_parent.add_child(new_world)
		_keep_world_xf(new_world)
		return
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var old: Node = tree.current_scene
	tree.root.add_child(new_world)
	_keep_world_xf(new_world)
	tree.current_scene = new_world
	if old != null and old != new_world:
		_detach(old)


## Keeps the world's global transform (`_world_xf`) as it is shown.
func _keep_world_xf(shown: Node2D) -> void:
	_world_xf = shown.get_global_transform()
	_world_inv = _world_xf.affine_inverse()
	# The bodies a step stands in it join it from the tick's own thread too: its transform kept for
	# them as it is shown (in the tree; outside the steps or inside the one wait, `_world_only_outside`),
	# so none asks the main thread and waits a frame (`Actor.keep_play_parent`).
	Actor.keep_play_parent(shown)


## `at` in the room's pixels carried into the world (`world.to_local`, by the kept transform).
func _world_local(at: Vector2) -> Vector2:
	return _world_inv * at


## `at` in the world carried into the room's pixels (`world.to_global`, by the kept transform).
func _world_global(at: Vector2) -> Vector2:
	return _world_xf * at


## Take a node out of the tree now (so its enemies and wizards stop at once) and free it.
func _detach(node: Node) -> void:
	_world_only_outside("a node detached")
	var parent: Node = node.get_parent()
	if parent != null:
		parent.remove_child(node)
	node.queue_free()


# --- A biome (connected biomes CB3) -----------------------------------------------------------

## Start a run in the biome `map`, a map of a test's own (connected biomes CB3; see the class doc; a
## run's own is the run area's, `start_run`): each room's fight `fights[room]` (a room past their
## end, or null, has none), for seat `requester`, each seat's wizard as `party` says (as `start_run`
## takes it). Everyone down ends it back in the hub (CB7).
## False (nothing started) when its map or content is missing or nobody has joined.
func start_biome(requester: int, map: BiomeMap, fights: Array[RoomFight], party: PartyLoadout = null) -> bool:
	if map == null:
		return false
	# Kept, so a start refused before anything went leaves the run in progress as it was.
	var kept: Array = [mode, _biome_start, _biome_fights.duplicate(), _biome_given, _biome_reveal, _biome_shown.duplicate()]
	_biome_start = map.copy()
	# A test's own biome: no run stats, so no reveal and no kinds shown (a run's are `_ask_for_rooms`'s).
	_biome_reveal = 0
	_biome_shown.clear()
	_biome_fights.clear()
	run_props.clear()
	for fight: RoomFight in fights:
		var made: RoomFight = fight.fresh() if fight != null else RoomFight.new()
		if made.level <= 0.0:
			made.level = map.level_of(_biome_fights.size())
		_biome_fights.append(made)
	mode = MODE_RUN
	_biome_given = true
	if start_run(requester, party):
		return true
	if state != State.IDLE:
		mode = kept[0]
		_biome_start = kept[1]
		_biome_fights.assign(kept[2])
		_biome_given = kept[3]
		_biome_reveal = kept[4]
		_biome_shown.assign(kept[5])
	else:
		_biome_reveal = 0
		_biome_shown.clear()
		_biome_start = null
		_biome_fights.clear()
		_biome_given = false
	return false


## Begin to lay the biome's map in `into` (the world being built; `BiomeWorld.lay_next` lays every piece,
## each told as it is laid, `room_built`, then the whole biome's grid). False (a warning) when the map has
## problems.
func _open_biome(into: Node2D) -> bool:
	_attach_biome(into)
	var problems: PackedStringArray = biome.begin_lay(into, _biome_start.copy())
	if not problems.is_empty():
		push_warning("Flow: the biome cannot be laid, so no run starts: %s" % "; ".join(problems))
		return false
	# Before the first piece: the frames drawn as it is laid already know whether an ending may come.
	_tell_last_foe()
	return true


## The biome is laid: its rooms' life begins, its doors, joins and places, and the camera over it.
func _begin_biome(into: Node2D) -> void:
	_layout = null
	_layout_of = &""
	_places = biome.room_places(EventsScript.FIRST_ROOM)
	_tell_biome_areas()
	life.begin(biome.map.rooms(), biome.places(), _biome_fights)
	party_map.begin(biome.map.rooms(), _biome_reveal, _shown_rooms(biome.map))
	_begin_gates(biome.map)
	_begin_locks(biome.map)
	world_joins.begin(biome.map, _is_boss_room, biome.map.room_behind(biome.map.last_place, biome.shapes_of(biome.map)))
	_mark_last_door()
	_hold_boss_gates()
	world_joins.lay(biome, projectiles.grid() if projectiles != null else null)
	world_joins.tell(biome, true)
	world_joins.tell_door(biome, life, true)
	pockets.begin(biome.map)
	pockets.tell(biome.map, life, true)
	world_scaling.begin(biome.map)
	chamber_doors.begin(biome)
	boss_joins.clear()
	if projectiles != null:
		life.tell_seals(projectiles.grid())
		_add_camera_over(into, biome.area())


## True when room `room` of the biome laid is a boss's (its kind's fill: `RoomKind.FILL_BOSS`).
func _is_boss_room(room: int) -> bool:
	var kind: RoomKind = _kind_of(room)
	return kind != null and kind.fill == RoomKind.FILL_BOSS


## The biome's gather doors begin from its rooms' kinds (`RoomKind.door`, `portal_home`; a kind the
## registry lacks has none) and are laid into the grid, every door shut.
func _begin_gates(map: BiomeMap) -> void:
	var rules := PackedByteArray()
	var homes := PackedByteArray()
	rules.resize(map.rooms())
	homes.resize(map.rooms())
	for room in map.rooms():
		var kind: RoomKind = registry.get_resource(ROOM_KIND_FOLDER, map.room_kinds[room]) as RoomKind if registry != null and map.room_kinds[room] != &"" else null
		rules[room] = GatherDoors.RULE_NONE
		if kind != null and kind.door == RoomKind.DOOR_GATHER:
			rules[room] = GatherDoors.RULE_GATHER
		elif kind != null and kind.door == RoomKind.DOOR_GATE:
			rules[room] = GatherDoors.RULE_GATE
		homes[room] = 1 if kind != null and kind.portal_home else 0
	gates.begin(map, rules, homes)
	gates.lay(biome, projectiles.grid() if projectiles != null else null)


## The biome's key doors and secret rocks begin from its map's gates (open-world OW4: a key door
## `GateRule.GATE_KEY`, a rock `GATE_ROCK` with its element, as the generator placed them; a map made
## by hand is gated by the run's rules first, `_gate_by_rules`), the keys and their rooms by the run's
## chance (`_key_drops`), laid into the grid shut and told to the view; the gates passed begin with
## none (`Gates`).
func _begin_locks(map: BiomeMap) -> void:
	if not map.has_gates() and not map is ChamberMap:
		_gate_by_rules(map)
	var rules := PackedByteArray()
	var elements: Array[StringName] = []
	rules.resize(map.rooms())
	var game: Sim = Sim.found(self)
	for room in map.rooms():
		var gate: StringName = map.gate_of(room)
		rules[room] = LockDoors.RULE_NONE
		if gate == GateRule.GATE_KEY:
			rules[room] = LockDoors.RULE_KEY
		elif gate == GateRule.GATE_ROCK:
			# A room entered by a secret keeps its way hidden behind the rock; any other room's way
			# shows, ending at the rock in its own mouth (the owner, 2026-12-10).
			var kind: RoomKind = _kind_of(room)
			rules[room] = LockDoors.RULE_SECRET if kind != null and kind.door == RoomKind.DOOR_SECRET else LockDoors.RULE_ROCK
		elements.append(map.need_of(room) if gate == GateRule.GATE_ROCK else &"")
	locks.begin(map, rules, elements, _key_drops(map, rules, game))
	passed_gates.begin(map)
	runes.lay(map, biome, _kind_of, _on_ground)
	locks.lay(biome, projectiles.grid() if projectiles != null else null, runes.rocks())
	build_gates.begin(passed_gates, biome, projectiles.grid() if projectiles != null else null)
	var puzzle_rules: Array[PuzzleRules] = []
	puzzles.begin(biome, projectiles.grid() if projectiles != null else null, game, _puzzle_rooms(puzzle_rules), puzzle_rules)
	var trick_rooms: PackedInt32Array = _trick_rooms()
	tricks.begin(biome, projectiles.grid() if projectiles != null else null, trick_rooms, _trick_rules(_tricks_for(trick_rooms)))
	lodger.begin(biome, CupLodger.rooms_for(biome, _kind_of, _talkers(trick_rooms)), _lodgers(), game)
	isles.begin(biome, projectiles.grid() if projectiles != null else null, game, _isle_kinds())
	locks.tell_all()
	runes.tell_all(map, locks)


## The rooms the biome's keys drop in, one a key (the owner, 2026-11-19: several treasure rooms, not
## necessarily a key for each): with `n` key rooms, 1 to `n` keys (the run's chance, KEY_COUNT_PURPOSE),
## each in a room picked by the run's chance (KEY_PURPOSE, keyed by the key) among those reached
## without passing a locked door, never the boss's (its clear sends the party home), a room not
## picked yet first. Empty with no key room or no chance (a test's world: then `LockDoors.begin`
## gives each key room a key beside it); NO_KEYS when there is nowhere to drop one (no key at all).
func _key_drops(map: BiomeMap, rules: PackedByteArray, game: Sim) -> PackedInt32Array:
	var drops := PackedInt32Array()
	if rules.count(LockDoors.RULE_KEY) == 0 or game == null:
		return drops
	var open: PackedInt32Array = LockDoors.open_rooms(map, rules)
	# Biome by biome (open-world OW11b): a biome's keys drop in its own rooms, the start biome's rolled
	# under the keys a run of one biome always rolled them by.
	for of_biome in map.biome_count():
		var first: int = map.first_room(of_biome)
		var last: int = map.first_room(of_biome + 1)
		var key_rooms: int = 0
		for room in range(first, last):
			if rules[room] == LockDoors.RULE_KEY:
				key_rooms += 1
		if key_rooms == 0:
			continue
		var may := PackedInt32Array()
		for room: int in open:
			if room >= first and room < last and not gates.opens_home(room) and not _is_boss_room(room):
				may.append(room)
		if may.is_empty():
			continue
		var keys: int = 1 + game.chance_int(KEY_COUNT_PURPOSE, of_biome, 0, key_rooms)
		var left: PackedInt32Array = may.duplicate()
		for key in keys:
			if left.is_empty():
				left = may.duplicate()
			var at: int = game.chance_int(KEY_PURPOSE, drops.size(), 0, left.size())
			drops.append(left[at])
			left.remove_at(at)
	return drops if not drops.is_empty() else LockDoors.NO_KEYS


## A map made by hand (a test's own, `start_biome`; the generator places every map's gates) gated by
## the run's rules (the default run's first biome, `MapRules.gates`): each room behind the first sure
## line (chance 1) before its kind, a rock's element rolled by the run's chance among the elements there
## are (SECRET_PURPOSE, keyed by the room), as the rocks were rolled before gates were rules.
func _gate_by_rules(map: BiomeMap) -> void:
	map.clear_gates()
	var definition: RunDefinition = registry.get_resource(RUN_FOLDER, DEFAULT_RUN_ID) as RunDefinition if registry != null else null
	if definition == null or definition.biomes.is_empty() or definition.biomes[0] == null:
		return
	var choices: Array[StringName] = _element_ids()
	var game: Sim = Sim.found(self)
	for room in map.rooms():
		for rule: GateRule in definition.biomes[0].gates_before(map.room_kinds[room]):
			if rule.chance < 1.0:
				continue
			var need: StringName = GateRule.fixed_need(rule.gate)
			if need == &"" and GateRule.needs_element(rule.gate):
				need = choices[game.chance_int(SECRET_PURPOSE, room, 0, choices.size())] if not choices.is_empty() and game != null else &""
			map.set_gate(room, rule.gate, need)
			break


## The ids of every element card the registry has (`ElementBase`), in id order: what a secret rock
## may open to.
func _element_ids() -> Array[StringName]:
	var found: Array[StringName] = []
	if registry == null:
		return found
	for resource: Resource in registry.get_all(SPELLS_FOLDER):
		var element := resource as ElementBase
		if element != null and element.id != &"":
			found.append(element.id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## Seat `player` picked room `room` on its open Y map (`map_teleport_requested`, a command; the
## owner, 2026-11-19): its own wizard teleports there alone when it still may (`MapTeleport.go`), at
## the room's spawn nearest its middle (a player's, else an enemy's: open floor clear of its props),
## else its middle, on the nearest clear ground.
func _on_map_teleport_requested(player: int, room: int) -> void:
	if mode != MODE_RUN or state != State.RUNNING or biome.map == null or player < 0 or player >= PLAYER_SLOTS:
		return
	if room < 0 or room >= biome.map.rooms() or chamber_doors.is_on():
		return
	# The pick waits (`_teleports_waiting`, this tick's step on): the seat's view darkens first
	# (`MoveFade`), then its room is laid round its spot at a tick's boundary (open-world OW10a), and
	# it goes once laid.
	teleports.waiting[player] = room


## Seat `player`'s wizard teleported to room `room` now if every piece round its spot is laid
## (`MapTeleport.go` checks whether it still may). False when it must wait for the laying.
func _teleport_now(player: int, room: int) -> bool:
	var spot: Vector2 = MapTeleport.spot_in(biome.room_places(room), biome.room_rect(room))
	if not _ready_to_move(spot):
		return false
	var wizard := get_wizard(player) as Actor
	teleports.go(player, wizard, _driven_bodies()[player], life, biome.map, room, _on_ground(spot, PORTAL_GROUND * 0.5))
	return true


## The map teleports waiting for their seat's view to be dark (`MoveFade`) and their room to be laid
## (open-world OW10a), made once both are (each checked again as it goes: `MapTeleport.go`); a pick
## its wizard may no longer make is dropped, its view lightening.
func _teleports_waiting() -> void:
	for player in teleports.waiting.size():
		var room: int = teleports.waiting[player]
		if room == MapTeleport.NONE:
			continue
		if room >= life.rooms() or not MapTeleport.may_go_to(get_wizard(player) as Actor, _driven_bodies()[player], life, biome.map, room):
			teleports.waiting[player] = MapTeleport.NONE
		elif fades.dark(1 << player) and _teleport_now(player, room):
			teleports.waiting[player] = MapTeleport.NONE


## The kind of the biome's room `room` (`RoomKind`, from the registry), or null.
func _kind_of(room: int) -> RoomKind:
	if registry == null or biome.map == null or room < 0 or room >= biome.map.rooms() or biome.map.room_kinds[room] == &"":
		return null
	return registry.get_resource(ROOM_KIND_FOLDER, biome.map.room_kinds[room]) as RoomKind


## An element touched the floor (`floor_touched`, connected biomes CB11): a secret rock of that
## element near it breaks open at Flow's next step (`LockDoors.queue_touch`); fire burns thorn vines,
## fire and lightning light a dark way's lamps (open-world OW5b, `BuildGates`), at the next step too.
func _on_floor_touched(_caster: int, element: StringName, at: Vector2, radius: float, _tag: int) -> void:
	if mode != MODE_RUN or state != State.RUNNING or world == null:
		return
	if locks.doors() > 0:
		locks.queue_touch(element, _world_local(at), radius)
	if element == GateRule.NEED_FIRE and build_gates.wants(BuildGates.TOUCH_FIRE):
		build_gates.queue_fire(_world_local(at), radius)
	if GateRule.LIGHT_ELEMENTS.has(element) and build_gates.wants(BuildGates.TOUCH_LIGHT):
		build_gates.queue_light(_world_local(at), radius)


## Shots passed over the floor (`floor_passed`): a fire or lightning one over a dark way's lamp lights
## it at Flow's next step (open-world OW5b, `BuildGates`).
func _on_floor_passed(_casters: PackedInt32Array, _tags: PackedInt64Array, elements: Array[StringName], at: PackedVector2Array) -> void:
	if mode != MODE_RUN or state != State.RUNNING or world == null or not build_gates.wants(BuildGates.TOUCH_LIGHT):
		return
	for entry in mini(elements.size(), at.size()):
		if GateRule.LIGHT_ELEMENTS.has(elements[entry]):
			build_gates.queue_light(_world_local(at[entry]), 0.0)


## A spell struck the floor (`floor_struck`), of any element or none: a puzzle room's turning mirror
## near it turns at Flow's next step (open-world OW6, `PuzzleRooms`).
func _on_floor_struck(_caster: int, at: Vector2, radius: float, _tag: int) -> void:
	if mode != MODE_RUN or state != State.RUNNING or world == null or not puzzles.wants():
		return
	puzzles.queue_strike(_world_local(at), radius)


## The rooms of the biome's map of a puzzle kind (`RoomKind.FILL_PUZZLE`, open-world OW6), in order,
## each kind's rules added to `rules` when given.
func _puzzle_rooms(rules: Array[PuzzleRules] = []) -> PackedInt32Array:
	var rooms := PackedInt32Array()
	if biome.map == null:
		return rooms
	for room in biome.map.rooms():
		var kind: RoomKind = _kind_of(room)
		if kind != null and kind.fill == RoomKind.FILL_PUZZLE:
			rooms.append(room)
			rules.append(kind.puzzle)
	return rooms


## The rooms of the biome's map of a trick kind (`RoomKind.FILL_TRICK`), in order.
func _trick_rooms() -> PackedInt32Array:
	var rooms := PackedInt32Array()
	if biome.map == null or registry == null:
		return rooms
	for room in biome.map.rooms():
		var kind: RoomKind = _kind_of(room)
		if kind != null and kind.fill == RoomKind.FILL_TRICK:
			rooms.append(room)
	return rooms


## The trick each of `rooms` plays: the run's own (`RunDefinition.trick`), else its kind's by the run's seed,
## each further room the next one.
func _tricks_for(rooms: PackedInt32Array) -> Array[StringName]:
	var ids: Array[StringName] = []
	var run: RunDefinition = registry.get_resource(&"runs", run_id_to_play) as RunDefinition if registry != null else null
	var sim: Sim = Sim.found(self)
	for at in rooms.size():
		var of_kind: Array[StringName] = _kind_of(rooms[at]).tricks
		var first: int = sim.chance_int(TRICK_PURPOSE, 0, 0, of_kind.size()) if sim != null else 0
		ids.append(run.trick if run != null and run.trick != &"" else of_kind[(first + at) % of_kind.size()])
	return ids


func _trick_rules(ids: Array[StringName]) -> Array[TrickBase]:
	var rules: Array[TrickBase] = []
	for id: StringName in ids:
		rules.append(registry.get_resource(TrickBase.FOLDER, id) as TrickBase if registry != null else null)
	return rules


## The Magician's tricks played on: one that ends clears its room and pays each player by how they did.
func _step_tricks(delta: float, driven_all: Array[Node2D]) -> void:
	for room: int in tricks.step(delta, driven_all, Sim.found(self)):
		if life.has(room, RoomLife.CLEARED):
			continue
		_clear_biome_room(room)
		var trick: int = tricks.trick_of(room)
		var rules: TrickBase = tricks.rules_of(trick)
		var seats: int = 0
		var coins := PackedInt32Array()
		for seat in PLAYER_SLOTS:
			var gift: int = tricks.gives(trick, seat)
			seats |= (1 << seat) if gift == TrickPlay.A_PICK else 0
			coins.append(maxi(gift, 0))
		if events != null:
			var spots: PackedVector2Array = SpecialPlaces.reward_spots(null, tricks.middle_of(trick))
			events.trick_rewards_due.emit(room, rules.rewards, seats, coins, spots)


## The rooms somebody talks in besides the lodger: the Magician's (`trick_rooms`) and a caged folk's.
func _talkers(trick_rooms: PackedInt32Array) -> PackedInt32Array:
	var rooms: PackedInt32Array = trick_rooms.duplicate()
	for at in run_props.rooms.size():
		if FolkBase.is_cage(run_props.props[at]):
			rooms.append(run_props.rooms[at])
	return rooms


## Who may live in the cup: the run's own (`RunDefinition.lodger`, a trial's), else any.
func _lodgers() -> Array[StringName]:
	var run: RunDefinition = registry.get_resource(&"runs", run_id_to_play) as RunDefinition if registry != null else null
	return [run.lodger] as Array[StringName] if run != null and run.lodger != &"" else LodgerBase.ids_of(registry)


## Whether room `room`'s fight is over: it is cleared, and no foe its layout placed (a trial's) stands in it.
func _is_won(room: int) -> bool:
	return room >= 0 and room < life.rooms() and life.has(room, RoomLife.CLEARED) and not _foes_left_in(room) and not contents.has_foe_in(room)


## A knot of the Magician's scarf stands in room `room` at `at` (world pixels), on the nearest ground: its
## actor id (`ScarfPlay.stand`).
func _stand_knot(room: int, at: Vector2) -> int:
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, ScarfPlay.KNOT_PROP) as PropBase if registry != null else null
	if data == null or world == null:
		push_warning("Flow: no prop '%s', so the scarf has no knot." % ScarfPlay.KNOT_PROP)
		return ActorsScript.NONE
	var knot := contents.stand_prop(world, data, _on_ground(at, data.radius), _places_for(room), _actor_services()) as Actor
	return knot.id if knot != null else ActorsScript.NONE


## The knot `actor` is open, or pulled back: its body goes (`ScarfPlay.let_go`).
func _let_go_knot(actor: int) -> void:
	events.prop_state_requested.emit(actor, ScarfPlay.LOOSE)


## A hit landed: a seat's spell (its wizard's, or a body it drives) opens the scarf's knot it hit.
func _on_hit_landed(caster: int, target: Node, _amount: float, _position: Vector2, kind: StringName, _shot: int, _card: StringName) -> void:
	if kind == &"heal" or not tricks.scarf.has_knots():
		return
	var knot := target as Actor
	if knot == null or knot.prop == null or knot.prop.id != ScarfPlay.KNOT_PROP or actors == null:
		return
	var home: int = actors.home_seat_of(caster)
	tricks.scarf.hit(tricks, knot.id, home if home != ActorsScript.NONE else actors.seat_of(caster))


## A player gave the Magician a card (Rewards'): its turn is had, and he shows what came of it.
func _on_card_given(player: int, room: int, _card: StringName, _level: int, way: int, _got: StringName, _got_level: int, _count: int, _at: Vector2) -> void:
	tricks.card.gave(tricks, room, player, way)


## A spell shoved (`floor_shoved`): a heavy block near it slides a cell at Flow's next step
## (open-world OW5b, `BuildGates`).
func _on_floor_shoved(_caster: int, at: Vector2, radius: float, pull: bool, _tag: int) -> void:
	if mode != MODE_RUN or state != State.RUNNING or world == null or not build_gates.wants(BuildGates.TOUCH_SHOVE):
		return
	build_gates.queue_shove(_world_local(at), radius, pull)


## The biome lays into `into` with Flow's services, telling Flow each piece built, laid again and
## freed.
func _attach_biome(into: Node2D) -> void:
	biome.attach(into, registry, projectiles, _on_piece_built)
	biome.relaid = _on_piece_relaid
	biome.unlaid = _on_piece_unlaid
	biome.retell = _retell_grid


## A piece of the biome was laid (`BiomeWorld.built`): `room_built` for it.
func _on_piece_built(template: StringName, number: int, layout: Node) -> void:
	if events != null:
		events.room_built.emit(template, number, layout)


## A piece of the biome was laid again (open-world OW10a, `BiomeWorld.relaid`): `piece_laid` for it,
## its first laying announced with the whole biome's (`room_built`, once a piece, as the biome is laid).
func _on_piece_relaid(template: StringName, number: int, layout: Node) -> void:
	if events != null:
		events.piece_laid.emit(template, number, layout)


## A piece of the biome is about to be freed (open-world OW10a, `BiomeWorld.unlaid`): `piece_unlaid`.
func _on_piece_unlaid(number: int) -> void:
	if events != null:
		events.piece_unlaid.emit(number)


## The pieces the laying says are laid, laid (open-world OW10a; at a tick's boundary, `TreeLater.lay`,
## or between ticks), then the grid's other layers told again the way a restore tells them (the
## biome's `retell`, `_retell_grid`: where the pieces laid or freed reach, open-world OW10c).
func _lay_pieces() -> void:
	if mode == MODE_HUB:
		# The hub's pieces are its islets (meta progression MP7): laid as they stand, then the grid.
		_lay_islets()
		return
	if mode != MODE_RUN or biome.map == null or world == null or not is_instance_valid(world):
		return
	# What is laid, and the piece in stages placed or built ahead (`PieceLaying`, open-world OW10c).
	biome.lay_pieces(laying.laid_set(), false, laying.placed_set(), laying.building(), laying.told())
	# A bridge raised this tick (`_step_isles`): the grid is told only that much where no piece changed.
	if projectiles != null:
		isles.lay_risen(projectiles.grid(), biome.laid_set())
	_rest_bodies()


## Dormant pieces (gameplay/flow/README.md): every open body standing in a piece not laid that may rest
## (`RoomLife.may_rest`) made dormant (`Actors.set_dormant`) and rested out of the tree (`Actor.rest`);
## every dormant one whose piece is laid again back in play, as it was, the props without an actor id
## among them (`FarProps`). At a laying (main thread, the
## tick parked). It walks the bodies in play and the pieces' lists of the dormant ones (`_rested_in`),
## never the world's dormant bodies; the whole walk (`_rest_all`) only once the table's dormancy was
## changed by another (a restore, a resting body that died) or the pieces are new.
func _rest_bodies() -> void:
	if actors == null:
		return
	if _rested_for != actors.dormancy_changes or _rested_in.size() != laying.pieces():
		_rest_all()
	else:
		_wake_laid()
		var count: int = actors.open_ids(_ids_scratch)
		for n in count:
			_rest_if_unlaid(_ids_scratch[n])
	_rested_for = actors.dormancy_changes
	# Only where a body is near (`FarProps.AT_ONCE`); the rest in the next ticks (`_lay_far_props`).
	far_props.take_laid(contents, laying, actors, _party_points, _gather_party(), 0)
	# A laying may rest some bodies and wake as many: the views read the table as it is now.
	actors.hand_view()


## `_rest_bodies` over every open body, the dormant ones too, lowest first, with the pieces' lists of
## the dormant ones made again.
func _rest_all() -> void:
	_rested_in.resize(laying.pieces())
	for piece in _rested_in.size():
		_rested_in[piece] = PackedInt32Array()
	var count: int = actors.all_ids(_ids_scratch)
	for n in count:
		var id: int = _ids_scratch[n]
		var body := actors.node_of(id) as Actor
		if body == null:
			continue
		var piece: int = body.room
		var rests: bool = piece >= 0 and piece < laying.pieces() and not laying.is_laid(piece)
		if rests and not actors.is_dormant(id) and not RoomLife.may_rest(body, actors):
			continue
		if rests and not actors.is_dormant(id):
			far_props.rested(body)
		actors.set_dormant(id, rests)
		body.follow_rest()
		if rests:
			_rested_in[piece].append(id)


## Every body resting in a piece laid again back in play (`_rest_bodies`), lowest id first, as it was.
## A listed id no longer dormant (an id closes only once its body came back) is passed over.
func _wake_laid() -> void:
	_woken.resize(0)
	for piece in _rested_in.size():
		if not _rested_in[piece].is_empty() and laying.is_laid(piece):
			_woken.append_array(_rested_in[piece])
			_rested_in[piece] = PackedInt32Array()
	_woken.sort()
	for id: int in _woken:
		var body := actors.node_of(id) as Actor
		if body != null and actors.is_dormant(id):
			actors.set_dormant(id, false)
			body.follow_rest()


## Body `id` in play made dormant and rested when its piece is not laid and it may rest (`_rest_bodies`),
## listed with its piece's.
func _rest_if_unlaid(id: int) -> void:
	var body := actors.node_of(id) as Actor
	if body == null:
		return
	var piece: int = body.room
	if piece < 0 or piece >= laying.pieces() or laying.is_laid(piece) or not RoomLife.may_rest(body, actors):
		return
	far_props.rested(body)
	actors.set_dormant(id, true)
	body.follow_rest()
	_rested_in[piece].append(id)


## The far props' share of a tick with no piece laid or freed: the next few at rest give their actor ids
## back, and the next few of the rooms laid take one (`FarProps`).
func _lay_far_props() -> void:
	if mode != MODE_RUN or biome.map == null or world == null or not is_instance_valid(world):
		return
	# Its own closing of dormant ids needs no whole walk at the next laying (`_rest_bodies`).
	var listed: bool = _rested_for == actors.dormancy_changes
	far_props.give_due(contents, biome, combat, actors, _may_go_without_id, _on_far_id_given if listed else Callable())
	if listed:
		_rested_for = actors.dormancy_changes
	far_props.take_laid(contents, laying, actors, _party_points, _gather_party(), FarProps.MOST_A_TICK)
	actors.hand_view()


## The props near where this tick's waiting moves go (`_move_spots`) back in play now.
func _lay_far_props_for_moves() -> void:
	far_props.take_laid(contents, laying, actors, _move_spots, _move_spots.size(), 0)
	_move_spots.resize(0)
	actors.hand_view()


## The far prop `body` may go without its actor id: not one that is to rise again, or that a call under way
## in its room may still set or wake.
func _may_go_without_id(body: Actor) -> bool:
	return not (regrowth.names(body.id) or prop_calls.may_set(body.prop.id, body.room) or adds_calls.may_wake(body.prop.role, body.room))


## The dormant actor `id` of piece `room` is given back: the next body to hold the id is no body of it.
func _on_far_id_given(id: int, room: int) -> void:
	_rested_in[room].erase(id)


## Every dormant body back in play (the world goes, so each leaves the tree with it and closes its id).
func _wake_bodies() -> void:
	if actors == null or actors.dormant_count() == 0:
		return
	var count: int = actors.all_ids(_ids_scratch)
	for n in count:
		var id: int = _ids_scratch[n]
		if actors.is_dormant(id):
			actors.set_dormant(id, false)
			var body := actors.node_of(id) as Actor
			if body != null:
				body.unrest()


## The game closes in a run: the bodies at rest are out of the tree (`Actor.rest`), so nothing else
## frees them. (A run's own end wakes them first, `_wake_bodies`, and they go with its world.)
func _exit_tree() -> void:
	if actors == null or not is_instance_valid(actors) or actors.dormant_count() == 0:
		return
	var count: int = actors.all_ids(_ids_scratch)
	for n in count:
		var body := actors.node_of(_ids_scratch[n]) as Actor
		if body != null and body.close_at_rest():
			body.free()


## The grid's layers that are areas' state told to it again (after a restore, and after pieces were
## laid or freed): the seals and the places' sleep, the gather doors, the key doors and rocks, the
## band gates and the puzzle rooms' stones. After pieces were laid or freed it is told with the grid's relay
## window open (`BiomeWorld.retell`, open-world OW10c): the places keep their seals and sleep, and each
## layer tells only what reaches the window (`RoomGrid.relay_touches`; the grid writes only the cells
## those pieces reach, so the rest is the same). A new layer is told here, and in a window passes what
## lies out of it.
func _retell_grid() -> void:
	if projectiles == null:
		return
	var grid: RoomGrid = projectiles.grid()
	if grid.relay_open():
		# A laying's window (the doors and bands are the map's, laid already): what reaches it alone.
		if not gates.relay(grid):
			gates.lay(biome, grid)
		if not locks.relay(grid):
			locks.lay(biome, grid, runes.rocks())
		build_gates.relay(grid)
		world_joins.lay(biome, grid)
		puzzles.relay(grid, biome.laid_set())
		tricks.relay(grid, biome.laid_set())
		isles.relay(grid, biome.laid_set())
		floor_breaks.relay(grid, biome)
		return
	life.tell_seals(grid)
	life.tell_awake(grid)
	gates.lay(biome, grid)
	locks.lay(biome, grid, runes.rocks())
	build_gates.lay(passed_gates, biome, grid)
	world_joins.lay(biome, grid)
	# The puzzle rooms' stones, in the rooms laid (open-world OW6; a freed room's go with its grid).
	puzzles.relay(grid, biome.laid_set())
	tricks.relay(grid, biome.laid_set())
	# The islands' wards and bridges, in the rooms laid (docs/milestones/across-the-void.md).
	isles.relay(grid, biome.laid_set())
	# The floors a fight broke.
	floor_breaks.relay(grid, biome)


## The joins between the world's biomes opened as the rooms' life now says (a room entered or cleared:
## open-world OW11b): an opened main join's mouths unshut, a shown hidden join no longer held unlaid
## (laid by the next count once in reach), and the view told.
func _follow_joins() -> void:
	_hold_boss_gates()
	if world_joins.joins() == 0:
		return
	var last: int = world_joins.last_room_shut()
	if world_joins.follow(life, biome, projectiles.grid() if projectiles != null else null):
		if last != WorldJoins.NONE and world_joins.last_room_shut() == WorldJoins.NONE:
			passed_gates.pass_room(last)
		laying.hold(_held_pieces())
		world_joins.tell(biome)
	world_joins.tell_door(biome, life)


## The last place's door told to the views and the bots while it is shut (`GateRule.GATE_BOSSES`, before the room
## behind it), as the biome begins.
func _mark_last_door() -> void:
	var last: int = world_joins.last_room_shut()
	if last != WorldJoins.NONE:
		passed_gates.add(last, GateRule.GATE_BOSSES)


## Each boss's gate held while a boss before it in its place's order stands (`WorldBosses.waits`).
func _hold_boss_gates() -> void:
	for room: int in world_joins.bosses.rooms:
		gates.hold(room, world_joins.bosses.waits(room, life))


## The world's biomes' areas told (open-world OW10a, `biome_areas_told`: the ground's cap a biome):
## the biome laid's, or none.
func _tell_biome_areas() -> void:
	if events == null:
		return
	var areas: Array[Rect2] = []
	if biome.map != null:
		# Each biome's rooms' and its own bridges' box (a world's, open-world OW11b), else the one biome's.
		var count: int = biome.map.biome_count()
		if count <= 1:
			areas.append(biome.bounds())
		else:
			for of_biome in count:
				areas.append(biome.biome_area(of_biome).grow(BiomeWorld.MARGIN))
	events.biome_areas_told.emit(areas)


## Who meets the party after the run's last boss told (`last_foe_told`): the world laid's, or nobody.
func _tell_last_foe() -> void:
	if events != null:
		events.last_foe_told.emit(biome.map.last_foe if biome.map != null else &"")


## The party's bodies' places in the world (open-world OW10a, the laying's points): each body a seat
## drives or owns (a wizard, standing or downed; a possessed foe) and each of the wizards' side (a
## totem, a soul), in id order. Read from the actor table (state). A copy (a biome's start, a move).
func _party_places() -> PackedVector2Array:
	var count: int = _gather_party()
	return _party_points.slice(0, count)


## The party's bodies' places written into `_party_points` (kept as long as the most bodies seen,
## so a tick makes no new array): how many there are. In one native call where the module is loaded
## (`BodyKernel.party_points`, native/src/room_wake.cpp: the same to the bit), else `gd_gather_party`.
func _gather_party() -> int:
	if actors == null:
		return 0
	var count: int = actors.open_ids(_ids_scratch)
	if _party_points.size() < count:
		_party_points.resize(count)
	var kernel: Object = WallSlide.kernel()
	if kernel != null:
		var found: int = kernel.call(&"party_points", actors, _ids_scratch, count, _world_inv, _party_points, ActorsScript.FLAG_BODY, ActorsScript.NONE, ActorsScript.TEAM_WIZARDS)
		if found >= 0:
			return found
	return gd_gather_party(count)


## `_gather_party`'s loop over the first `count` open ids (`_ids_scratch`) in GDScript: the reference
## `BodyKernel.party_points` mirrors, and the fallback.
func gd_gather_party(count: int) -> int:
	var found: int = 0
	for n in count:
		var id: int = _ids_scratch[n]
		# No body in play (never there, or gone); a downed wizard still counts.
		if actors.body_flags[id] & ActorsScript.FLAG_BODY == 0:
			continue
		if actors.seat_of(id) != ActorsScript.NONE or actors.home_seat_of(id) != ActorsScript.NONE or actors.team_of(id) == ActorsScript.TEAM_WIZARDS:
			_party_points[found] = _world_local(actors.places[id])
			found += 1
	return found


## The laying's count for this tick (Flow's step, after the rooms' waking): the pieces laid or freed at
## the tick's boundary when the laid set changed.
func _count_laying() -> void:
	var count: int = _gather_party()
	if laying.step(_party_points, life.awake, count):
		TreeLater.lay(_lay_pieces)
	elif far_props.is_busy():
		TreeLater.lay(_lay_far_props)


## The biome's pieces near the party laid now, the rest freed (a biome's start, after its walls'
## readers read the whole map: open-world OW10a).
func _begin_laying() -> void:
	laying.begin(biome.piece_rects(), biome.bridge_ends(), biome.map.rooms())
	laying.hold(_held_pieces())
	laying.want_near(_party_places())
	# A new world's pieces: the bodies resting are listed again from every body.
	_rested_for = -1
	_lay_pieces()
	# Behind the loading screen: every prop of what is laid stands at once.
	far_props.take_laid(contents, laying, actors, _party_points, 0, FarProps.ALL)


## True when a body may be put at `at` (world): every piece in reach of it is laid. Else those pieces
## are wanted, laid at the next boundary, and the move waits a tick (open-world OW10a: a move to a
## far place in two steps, the same on every machine).
func _ready_to_move(at: Vector2) -> bool:
	if mode != MODE_RUN or biome.map == null or laying.pieces() == 0:
		return true
	if laying.ready_at(at, biome.laid_set()):
		if not far_props.waits_near(at, contents, laying):
			return true
		# Laid, its props still coming in a few a tick: those near it now.
		_move_spots.append(at)
		TreeLater.lay(_lay_far_props_for_moves)
		return false
	if laying.want_near(PackedVector2Array([at])):
		TreeLater.lay(_lay_pieces)
		_move_spots.append(at)
		TreeLater.lay(_lay_far_props_for_moves)
	return false


## The biome's world is up: its start room entered (a new world: `room_entered` of FIRST_ROOM), then
## the items every room's scene places (`room_items_placed`, the start room's first), and its places
## woken or put to sleep.
func _enter_start_room() -> void:
	# Who is where first: the start room's fight (if any) stands away from its wizards.
	life.wake(actors, projectiles)
	_enter_biome_room(EventsScript.FIRST_ROOM)


## Every room's items told.
func _place_items() -> void:
	if events != null:
		for room in life.rooms():
			var items: Array = RoomContents.items_of(biome.room_places(room))
			events.room_items_placed.emit(biome.map.room_templates[room], room, items[0], items[1])


func _wake_and_count() -> void:
	_count_stone()
	_count_switch()
	life.wake(actors, projectiles)


## A biome's tick (Flow's step): every room a wizard's own body stepped onto entered (its fight
## starting; on its floor, never over the void inside its rectangle; a shut room one came into past
## its doors, from the void, opened first: `_enter_from_void`), every fight under way spawning at its pace and cleared once its last enemy is down,
## then the gather doors counted (CB7), then every place woken or put to sleep (`RoomLife.wake`).
## True when the run ended here (the portal home taken).
func _step_biome(delta: float) -> bool:
	for wizard: Node2D in _wizards:
		if not is_instance_valid(wizard):
			continue
		var actor := wizard as Actor
		if actor == null:
			continue
		actor.find_room()
		# A wizard standing (a downed one crawling in starts nothing), on the room's floor.
		# A gated room is entered only once it opened (its lip outside the shut door is its place).
		if actor.is_present() and actor.room >= 0 and actor.room < life.rooms() and not life.has(actor.room, RoomLife.ENTERED) and _on_floor(actor):
			if gates.is_open(actor.room) and locks.is_open(actor.room):
				_enter_biome_room(actor.room)
			elif not gates.at_lip(actor.room, actor.local_place()) and not locks.at_lip(actor.room, actor.local_place()) and not _gate_held(actor.room):
				_enter_from_void(actor.room)
	# The fights under way alone (not every room of the world), each asked again as it comes: one
	# cleared before it in this loop is passed.
	for room: int in life.fights_under_way():
		if life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED):
			if life.is_awake(room):
				_call_room_spawning(room, delta)
			_check_biome_room(room)
	_teleports_waiting()
	_step_pockets()
	var gated: int = gates.count_doors(_wizards, life, _wizard_biome)
	if gated != GatherDoors.NONE and fades.dark(_gate_seats(gated)) and _ready_to_move_all(_gate_spots(gated)):
		_open_gate(gated)
	_step_boss_joins(delta)
	_step_joins()
	# Who drives what, asked once for all that is left of the tick (eight times until 2026-12-29): nothing
	# from here to the map's teleport changes it (a rune moves only a wizard that is there and driven).
	var driven: Array[Node2D] = _driven_bodies()
	var driven_all: Array[Node2D] = _driven_bodies(true)
	locks.step(driven, life, projectiles.grid() if projectiles != null else null)
	runes.step(delta, biome.map, locks, life, get_wizard, driven, _dark_and_ready)
	passed_gates.follow(locks)
	build_gates.step(passed_gates, biome, projectiles.grid() if projectiles != null else null, driven_all, _enemies)
	for room: int in puzzles.step(delta, driven):
		# Solved: its room is cleared (once), its reward offered (open-world OW6).
		if not life.has(room, RoomLife.CLEARED):
			_clear_biome_room(room)
	_step_tricks(delta, driven_all)
	lodger.step(delta, not lodger.is_awake() and _is_won(lodger.room), driven_all)
	_step_isles(driven)
	if chamber_doors.is_on():
		# No way back in a chamber run: its doors take the party on, and the map teleports nobody.
		_step_chamber_doors(delta)
		teleports.tell_none(MapTeleport.WHY_DOORS)
	else:
		teleports.tell(get_wizard, driven, biome, life)
	last_fight_door.step(biome, world_joins, gates, chamber_doors, life, _wizards)
	if _count_portal():
		_take_portal_home()
		return true
	if life.wake(actors, projectiles, laying.out_ticks):
		# A body in play stands in a piece not laid: it rests at the boundary (dormant pieces).
		TreeLater.lay(_lay_pieces)
	_count_laying()
	return false


## The islands' plates (`Isles.step`): a bridge raised is told, and laid at the tick's close.
func _step_isles(driven: Array[Node2D]) -> void:
	var risen: PackedInt32Array = isles.step(driven)
	if risen.is_empty():
		return
	TreeLater.lay(_lay_pieces)
	if events != null:
		for room: int in risen:
			events.isle_bridged.emit(room)


## The kinds of thing an island may hold (content/isles).
func _isle_kinds() -> Array[IsleKind]:
	var found: Array[IsleKind] = []
	if registry != null:
		for id: StringName in registry.get_ids(IsleKind.FOLDER):
			var kind := registry.get_resource(IsleKind.FOLDER, id) as IsleKind
			if kind != null:
				found.append(kind)
	return found


## The kind of room `room`'s island, null with none.
func _isle_kind_of(room: int) -> IsleKind:
	var isle: int = isles.isle_of(room)
	return registry.get_resource(IsleKind.FOLDER, isles.kinds[isle]) as IsleKind if isle >= 0 and registry != null and isles.kinds[isle] != &"" else null


## Room `room`'s island's shop, if that is what it holds, stocked as the room is first entered: any
## shop's (`special_room_opened`), its wares in sight from the start.
func _open_isle_shop(room: int) -> void:
	var kind: IsleKind = _isle_kind_of(room)
	if kind == null or kind.holds != IsleKind.HOLDS_SHOP or events == null:
		return
	var middle: Vector2 = isles.middle_of(isles.isle_of(room))
	events.special_room_opened.emit(room, RoomKind.FILL_SHOP, kind.table, Rect2(), kind.spots(middle), IsleKind.sign_spot(middle, isles.plate_of(isles.isle_of(room))))


## Room `room`'s island's gifts told to the Rewards area: as the room is first entered (its chests, in
## sight from the start) and as its ward goes (`open`: a seat come since gets its chest, and the
## pedestals' items are laid, so no foe ever goes for them).
func _tell_isle_gifts(room: int, open: bool) -> void:
	var kind: IsleKind = _isle_kind_of(room)
	if kind == null or kind.holds == IsleKind.HOLDS_SHOP or events == null:
		return
	events.isle_gifts_due.emit(room, kind.holds, kind.table, kind.spots(isles.middle_of(isles.isle_of(room))), open)


## A chamber run's doors counted, and the party taken through the one it chose (`ChamberDoors`), its
## views dark and the next room laid first, as every far move's.
func _step_chamber_doors(delta: float) -> void:
	var ahead: int = chamber_doors.ahead
	var door: int = chamber_doors.step(delta, _wizards, life, tricks.is_waiting(chamber_doors.room))
	if door == ChamberDoors.NONE:
		# Nobody left standing in the dark: the move is off, its next room held again.
		if ahead != ChamberDoors.NONE and laying.hold(_held_pieces()):
			TreeLater.lay(_lay_pieces)
		return
	var spots: PackedVector2Array = chamber_doors.arrivals(door, biome)
	var seats: int = chamber_doors.seats_of(_wizards)
	if fades.gave_up(seats):
		chamber_doors.vote_again()
		if laying.hold(_held_pieces()):
			TreeLater.lay(_lay_pieces)
	elif fades.dark(seats):
		if chamber_doors.look_ahead(door):
			laying.hold(_held_pieces())
		if not _ready_to_move_all(spots):
			return
		var left: int = chamber_doors.room
		chamber_doors.go(door, _wizards, spots, biome, spells, actors, _on_ground)
		if journey.begin(biome.map, left, chamber_doors.room, Sim.found(self)):
			_drop_stood_presses()
		# The room left goes now, behind the dark (`ChamberDoors.held_pieces`).
		if laying.hold(_held_pieces()):
			TreeLater.lay(_lay_pieces)


## True when `actor` stands on floor, not over the void (Void Step: a wearer over the dark inside a
## room's rectangle, off its slab, is in its place but not on its floor).
func _on_floor(actor: Actor) -> bool:
	return projectiles == null or not projectiles.grid().is_void(actor.place())


## True while room `room` is the gate (`GatherDoors.RULE_GATE`) and its boss waits for one before it
## (`GatherDoors.is_waiting`), or a sealed fight holds a wizard (the
## gate's `held` rule, decision 25): it opens to nobody, from the void neither, until that fight ends.
func _gate_held(room: int) -> bool:
	if gates.rule_of(room) != GatherDoors.RULE_GATE:
		return false
	if gates.is_waiting(room):
		return true
	var of_biome: int = gates.biome_of_room(room)
	for wizard: Node2D in _wizards:
		var other := wizard as Actor if is_instance_valid(wizard) else null
		# Only a sealed fight of its own biome holds it (open-world OW12, as `GatherDoors.count_doors`).
		if other != null and other.room >= 0 and life.has(other.room, RoomLife.SEALED) and _wizard_biome(other) == of_biome:
			return true
	return false


## A wizard came into shut room `room` past its doors (Void Step, the owner, 2026-12-09: only a void
## walker can, across the dark onto its floor): it is entered as through its doorway (its fight starts
## and seals, its boss's intro opens, the party's map marks it). A gathered room's doors open as a
## gathering would open them, and nobody else is moved: the party walks in through them or not. A
## locked room (a key door, a secret's rock) stays locked (the owner: "the door is still locked. So
## player without the relic can't enter (without spending a key)"): only the wearer is in.
func _enter_from_void(room: int) -> void:
	gates.open(room, projectiles.grid() if projectiles != null else null)
	_enter_biome_room(room)
	if gates.rule_of(room) == GatherDoors.RULE_GATE and world_joins.joins() > 0:
		# The boss's gate opened from the void invites the rest as an opening at its doors does (a
		# world's: a run of one biome's gate brings everyone, as always).
		boss_joins.open(room)


## Every standing wizard of its biome is at a door of gated room `room` (and a gate is not held): it
## opens and they come in onto its player spawns, each at its seat's (connected biomes CB7): a gather
## door's standing wizards, the gate's its biome's, downed too (decision 25). Nobody of another biome
## is moved (open-world OW12, decision 17): the boss's gate invites them (`BossJoins`, the prompt). A
## standing one is protected for a moment, as a wizard coming into a row run's room is; a downed one
## stays down for a teammate's revive. The room is entered at once (its fight starts and seals, its
## boss's intro opens).
func _open_gate(room: int) -> void:
	var everyone: bool = gates.rule_of(room) == GatherDoors.RULE_GATE
	var of_biome: int = gates.biome_of_room(room)
	gates.open(room, projectiles.grid() if projectiles != null else null)
	var places: RoomPlaces = biome.room_places(room)
	var middle: Vector2 = biome.room_rect(room).get_center()
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or (actor.is_downed() and not everyone) or _wizard_biome(actor) != of_biome:
			continue
		var seat: int = _seat_of(actor)
		var at: Vector2 = places.player_spawns[seat] if places != null and seat >= 0 and seat < places.player_spawns.size() else middle
		if projectiles != null:
			at = _world_local(projectiles.grid().nearest_ground(_world_global(at), actor.wall_radius()))
		actor.set_local_place(at)
		actor.placed()
		actor.find_room()
		var hero: DownedScript = DownedScript.of(actor)
		if hero != null and not actor.is_downed():
			hero.protect(DownedScript.JOIN_PROTECTION)
	if not life.has(room, RoomLife.ENTERED):
		_enter_biome_room(room)
	if everyone and world_joins.joins() > 0:
		# A world's boss gate invites the wizards of other biomes (a run of one biome has none).
		boss_joins.open(room)


## Where a gather door's opening puts the wizards (`_open_gate`): its room's player spawns and its
## middle, laid first (open-world OW10a).
func _gate_spots(room: int) -> PackedVector2Array:
	var spots := PackedVector2Array([biome.room_rect(room).get_center()])
	var places: RoomPlaces = biome.room_places(room)
	if places != null:
		spots.append_array(places.player_spawns)
	return spots


## The seats a gather door's opening moves (`_open_gate`'s wizards), a bit a seat.
func _gate_seats(room: int) -> int:
	var everyone: bool = gates.rule_of(room) == GatherDoors.RULE_GATE
	var of_biome: int = gates.biome_of_room(room)
	var seats: int = 0
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or (actor.is_downed() and not everyone) or _wizard_biome(actor) != of_biome:
			continue
		var seat: int = _seat_of(actor)
		if seat >= 0:
			seats |= 1 << seat
	return seats


## True when seat `seat`'s view is dark (`MoveFade.dark`, asked: it darkens) and every piece round `at`
## is laid (`_ready_to_move`, asked only once dark: laid behind the dark): a far move of its wizard to
## `at` may be made now.
func _dark_and_ready(seat: int, at: Vector2) -> bool:
	return fades.dark(1 << seat) and _ready_to_move(at)


## True when every piece round each of `spots` is laid; else those are wanted (`_ready_to_move`).
func _ready_to_move_all(spots: PackedVector2Array) -> bool:
	var ready: bool = true
	for spot in spots:
		ready = _ready_to_move(spot) and ready
	return ready


## Every standing wizard stands in the portal home (connected biomes CB7, decision 7): the run is won
## and ends back in the hub, nothing of it coming along (as a row run's end from the stone).
func _take_portal_home() -> void:
	_depart_for_hub(true)


## Room `room` is entered for the first time: `room_entered`, and its fight starts (its bosses stand,
## the first group spawns in, its mouths seal, `room_start` on the wizards in it); a room with no fight
## is cleared at once.
func _enter_biome_room(room: int) -> void:
	_tell_checkpoint(room)
	if events != null and biome.map != null and not _biome_given:
		# For as many as play now, who may be more or fewer than it was filled for.
		events.run_refill_requested.emit(room, _wizards.size())
	# A biome first entered fixes its scale (open-world OW12, decision 16): before its fight stands. Not by the last
	# place's doorstep, which is come to with bosses still standing: by what is behind its door.
	if biome.map != null and not world_joins.is_doorstep(room):
		world_scaling.fix(biome.map.biome_of(room), world_joins.bosses.places_done(life), biome.map)
	life.set_flag(room, RoomLife.ENTERED, true)
	if party_map.enter(room, biome.map):
		_tell_seen(false)
	if room != EventsScript.FIRST_ROOM and world != null:
		# Its placed enemies (a dummy, a stand-in) stand now, as the party first comes (connected
		# biomes CB8); the start room's stood with the world.
		contents.problems.clear()
		entrances.lay_placed(contents.stand_enemies(world, biome.room_places(room), _actor_services()))
		_stand_run_props(room)
		for problem in contents.problems:
			push_warning("Flow: the room's bodies: %s" % problem)
	if events != null:
		events.room_entered.emit(biome.map.room_templates[room], room)
		if biome.map != null:
			events.run_place_told.emit(room, world_scaling.place_now(biome.map.biome_of(room)))
	RoomAnswers.came_in(room, contents.bodies, _wizards)
	_follow_joins()
	_open_secret_pocket(room)
	_open_special_room(room)
	_open_isle_shop(room)
	_tell_isle_gifts(room, false)
	if puzzles.puzzle_of(room) >= 0:
		# A puzzle room (open-world OW6): no foes, never sealed; cleared when its puzzle is solved.
		return
	if tricks.trick_of(room) >= 0:
		# The Magician's: no enemies, never sealed; cleared when his trick is over.
		return
	var fight: RoomFight = life.fights[room]
	if not fight.has_enemies():
		_clear_biome_room(room)
		return
	_let_wanderers_join(room, fight)
	life.set_flag(room, RoomLife.STARTED, true)
	life.set_flag(room, RoomLife.SEALED, true)
	if projectiles != null:
		life.tell_seals(projectiles.grid())
	_tell_fight_begun(room)
	_scale_for(room)
	var places: RoomPlaces = biome.room_places(room)
	var queued: Array[StringName] = []
	var queued_costs := PackedInt32Array()
	var queued_cards: Array[StringName] = []
	var queued_staffs: Array = []
	var bosses: int = 0
	var stood: Array[Node] = []
	for at in fight.enemies.size():
		var id: StringName = fight.enemies[at]
		var data: EnemyBase = _enemy_data_of(id)
		if data == null or data.scene == null or places.enemy_spawns.is_empty():
			push_warning("Flow: the biome's room %d cannot stand '%s', so it is dropped." % [room, id])
			continue
		if data.boss:
			var spawn: int = bosses % places.enemy_spawns.size()
			var boss: Actor = _stand_enemy(world, data, stacked_position(places.enemy_spawns[spawn], bosses / places.enemy_spawns.size()), false, &"", false, room)
			bosses += 1
			if boss != null:
				stood.append(boss)
				continue
			# No actor ids free for it and its partners: it comes as the room's other foes do, once they are
			# (with no intro). `FarProps` leaves ids free, so this is only the last resort.
		queued.append(id)
		queued_costs.append(fight.cost_of(data))
		queued_cards.append(fight.elite_of(at))
		queued_staffs.append(fight.elite_staff_of(at))
	fight.queue.begin(queued, queued_costs, fight.group, fight.refill_at, fight.stagger, queued_cards, queued_staffs)
	_call_room_spawning(room, 0.0)
	if events != null:
		for wizard: Node2D in _wizards:
			var actor := wizard as Actor if is_instance_valid(wizard) else null
			if actor != null and actor.room == room and not actor.is_down():
				events.cue_shown.emit(actor.id, ROOM_START_CUE, actor.place(), Vector2.ZERO, 0.0, Color.WHITE, 0)
	_check_biome_room(room)
	_open_boss_intro(stood)


## Who belongs to no place may come in an ordinary fight's room `room` (`Wanderers`), before its fight begins; how many
## foes it has then is told (`room_foes_changed`).
func _let_wanderers_join(room: int, fight: RoomFight) -> void:
	if biome.map == null:
		return
	var kind: RoomKind = _kind_of(room)
	if kind == null or kind.fill != RoomKind.FILL_ENEMIES:
		return
	if Wanderers.join(fight, room, world_scaling.place_of(biome.map.biome_of(room)), _players_in_play(), registry, Sim.found(self)) and events != null:
		events.room_foes_changed.emit(room, fight.enemies.size())


## Room `room`'s fight began (it sealed; before its foes stand): `room_fight_begun` with the seats
## whose wizards (their own bodies, standing or down) are in it now, for the Rewards area's card
## budget (docs/milestones/run-loop.md, RL3a).
func _tell_fight_begun(room: int) -> void:
	if events == null or actors == null:
		return
	var seats := PackedInt32Array()
	for seat in PLAYER_SLOTS:
		var id: int = actors.home_of_seat(seat)
		var body := actors.node_of(id) as Actor if id != ActorsScript.NONE else null
		if body != null and body.room == room:
			seats.append(seat)
	events.room_fight_begun.emit(room, seats)


## `bosses` stand and their fight starts (a room's as it is entered, one with an entrance once it has
## come in, the developer menu's; docs/milestones/boss-intro.md): the first with an intro opens it and
## the game stops on this tick for everyone (any seat's A moves it on). None opens while one is open. A trial's that falls by
## itself is told of it too (`FallenBoss`).
func _open_boss_intro(bosses: Array[Node]) -> void:
	if _bosses_fall():
		fallen_boss.take(bosses)
	if bosses.is_empty() or state != State.RUNNING or boss_intro.opened:
		return
	var game: Sim = Sim.found(self)
	# The last one's intro is done with (it closed before anyone could walk on): this one's may open.
	boss_intro.clear(game)
	boss_intro.open_in(bosses, game)


## True where the map ends as its bosses fall (`BiomeMap.bosses_fall`); the hub has no map.
func _bosses_fall() -> bool:
	return biome != null and biome.map != null and biome.map.bosses_fall


## The bosses asleep are woken by whoever comes near; the intro of one that stands now opens.
func _step_entrances() -> void:
	if not entrances.bodies.is_empty():
		var stood: Array[Node] = entrances.step(_driven_bodies())
		_open_boss_intro(stood)


## Room `room`'s queue `delta` seconds on: each enemy it calls spawns in at the room's spawns
## (`_stand_queued`, against the wizards in that room). With no actor ids free they wait in the queue.
func _call_room_spawning(room: int, delta: float) -> void:
	var queue: RoomSpawning = life.fights[room].queue
	if queue.is_done() or world == null or _foes_stand() or not _has_free_ids(TOGETHER_MOST):
		return
	var places: RoomPlaces = biome.room_places(room)
	var id: StringName = queue.next(delta, _standing_cost(room))
	if id != &"":
		_scale_for(room)
	while id != &"":
		_stand_queued(id, places, queue, room, queue.card, queue.staff)
		id = queue.next(0.0, _standing_cost(room)) if _has_free_ids(TOGETHER_MOST) else &""


## True while `count` more bodies may stand: one with no actor id could not be hurt, and its room never cleared.
func _has_free_ids(count: int) -> bool:
	return actors == null or actors.open_count() + count <= ActorsScript.ACTORS


## Difficulty told room `room`'s scale and depth level (its `RoomFight.scale` and `level`; 0: as it
## is) and how hard the foes of its place hit (`BiomeMap.harm_at`) before an enemy of its fight stands: two fights at once each stand at their own.
func _scale_for(room: int) -> void:
	if events == null or room < 0 or room >= life.rooms():
		return
	# Its biome's scale (open-world OW12, decision 16: fixed at its first entry; 1 in a run of one biome).
	var world_scale: float = world_scaling.scale_of(biome.map.biome_of(room)) if biome.map != null else 1.0
	if life.fights[room].scale > 0.0:
		events.run_room_scaled.emit(life.fights[room].scale * world_scale)
	if life.fights[room].level > 0.0:
		events.run_room_leveled.emit(life.fights[room].level * world_scale)
	if biome.map != null:
		var harm: Vector3 = biome.map.harm_at(world_scaling.place_of(biome.map.biome_of(room)))
		events.run_place_harmed.emit(harm.x, harm.y, harm.z)


## Room `room`'s fight is over when its queue is empty and nothing it must beat stands in it (an
## enemy no seat drives, `Actor.room` that room): cleared.
func _check_biome_room(room: int) -> void:
	if not life.has(room, RoomLife.STARTED) or life.has(room, RoomLife.CLEARED) or not life.fights[room].queue.is_done():
		return
	if not _foes_left_in(room):
		_clear_biome_room(room)


## Whether a foe still stands in `room` (one a player possesses is none).
func _foes_left_in(room: int) -> bool:
	for enemy: Node in _enemies:
		if not is_instance_valid(enemy):
			continue
		var body := enemy as Actor
		if body != null and not body.is_dying() and body.room == room and (body.controller == null or body.controller.seat < 0):
			return true
	return false


## Room `room` is cleared: its seal opens and `room_cleared` is sent, once.
func _clear_biome_room(room: int) -> void:
	if life.has(room, RoomLife.STARTED):
		ClearedAir.room_won(spells, _world_xf * biome.room_rect(room), room_answers, room)
		room_answers.won(room, _world_global(biome.room_rect(room).get_center()))
	life.set_flag(room, RoomLife.CLEARED, true)
	life.set_flag(room, RoomLife.SEALED, false)
	if projectiles != null:
		life.tell_seals(projectiles.grid())
	var kind: RoomKind = _kind_of(room)
	var ends: bool = _ends_the_world(room)
	_tell_cleared(false)
	if events != null:
		events.room_cleared.emit(biome.map.room_templates[room], room)
		if kind != null and kind.dust > 0:
			# Its rune shrine's pile (meta progression MP5c, the Rune Hollow): the kind's, and how deep
			# in the world its biome is; Rewards grows and scales it.
			var deeper: int = world_scaling.depth_of(biome.map.biome_of(room)) if biome.map != null else 0
			events.room_dust_due.emit(room, kind.dust, deeper)
		if kind != null and kind.rewards != &"" and not (ends and biome.map.last_foe != &""):
			# Each player's reward (connected biomes CB11): however its foes left it. None where another boss
			# follows (`LastFoe`): its chest would lie in the middle of that fight.
			events.room_rewards_due.emit(room, kind.rewards, _reward_spots(room))
			var beside: StringName = _early_chest(room, kind.rewards)
			if beside != &"":
				events.room_rewards_due.emit(room, beside, _reward_spots(room, EARLY_CHEST_STEP))
			if kind.staff_pick and not ends:
				# Beside the chest, a pick of staffs to fight on with: none where the run ends.
				events.room_staffs_due.emit(room, _reward_spots(room, STAFF_PICK_STEP))
	if isles.open(room, projectiles.grid() if projectiles != null else null, biome.laid_set()):
		_tell_isle_gifts(room, true)
	_drop_keys(room)
	_follow_joins()
	if ends:
		_end_world(room)


## True when the run ends in room `room`, just cleared: the world's last boss's, or in a run of one biome its boss's
## (of chambers, its last level's).
func _ends_the_world(room: int) -> bool:
	if world_joins.joins() == 0:
		return gates.opens_home(room) and chamber_doors.may_end_in(room)
	return world_joins.last_boss_fell_in(room, life)


## The run's last boss fell in room `room`: the run ends here, by its own ending where its map asks for one
## (`BiomeMap.last_ending`), else through the last gate (open-world OW12).
func _end_world(room: int) -> void:
	if biome.map.last_ending == WorldRules.ENDING_OWN:
		_open_ending(room)
		return
	_open_portal_home(room)


## The run's own ending (the wizard's castle CS9): won from now on, whoever is down; the wizard picks one of the
## party up (`EndingHold`).
##
## Where somebody meets the party first (`BiomeMap.last_foe`, docs/milestones/wizard-boss.md), that one comes instead, and
## the run is won when it falls (`LastFoe`).
func _open_ending(room: int) -> void:
	if departure.is_under_way():
		# The party is on its way home, lost: a boss that falls after that wins nothing.
		return
	_restart_left = -1.0
	if last_foe.call_in(biome.map.last_foe, ending.fell_at, room):
		events.last_foe_called.emit(last_foe.id)
	if last_foe.stage != LastFoe.Stage.NONE:
		return
	events.run_best_asked.emit()
	ending.open_with(_wizard_bits())


## The boss that meets the party where the last one fell, a tick on.
func _step_last_foe() -> void:
	match last_foe.step(TickScript.rate):
		LastFoe.Stage.COMES:
			_stand_last_foe()
		LastFoe.Stage.FELL:
			if not departure.is_under_way() and not ending.opened:
				# He is dead: the party goes down the hole by itself, and home (`EndingHold`, the farewell).
				events.run_best_asked.emit()
				ending.open_with(_wizard_bits(), true, TickScript.rate)
	if last_foe.stage == LastFoe.Stage.FIGHTS and _restart_left < 0.0 and _can_be_lost() and _all_down():
		# Whoever was last went down as he came in, when nobody could lose.
		_restart_left = restart_delay()


## It stands where the one before it fell, and everybody is on their feet at full health.
func _stand_last_foe() -> void:
	for seat in PLAYER_SLOTS:
		var wizard := get_wizard(seat) as Actor
		if wizard == null:
			continue
		_stand_up(seat)
		if wizard.health != null and not wizard.is_down():
			wizard.health.heal(wizard.health.max_health)
	_restart_left = -1.0
	var data: EnemyBase = _enemy_data_of(last_foe.id)
	var enemy: Actor = null
	if data != null and data.scene != null:
		_scale_for(last_foe.room)
		var at: Vector2 = last_foe.at
		if projectiles != null:
			at = projectiles.grid().nearest_ground(at, _body_radius_of(data))
		enemy = _stand_enemy(world, data, _world_local(at), false, &"", false, RoomGrid.NO_PLACE)
	last_foe.stands(enemy)
	if enemy == null:
		return
	if enemy.is_spawning():
		# It comes in first, at once: nobody has to walk up to it (`_step_entrances` opens its intro).
		enemy.spawn_waits = false
		return
	var bosses: Array[Node] = [enemy]
	_open_boss_intro(bosses)


## Room `room` of a special fill (a shop, a fountain; connected biomes CB11; a Spellmerger, run loop
## RL6b), or whose kind holds some (the rest room's campfire, open-world OW11: `RoomKind.holds`),
## is entered for the first time: the Rewards area is told where each one's shelf, pool or stone is
## (`special_room_opened`, once for each, in `RoomKind.special_fills`' order).
func _open_special_room(room: int) -> void:
	var kind: RoomKind = _kind_of(room)
	if kind == null or events == null:
		return
	var places: RoomPlaces = biome.room_places(room)
	var middle: Vector2 = biome.room_rect(room).get_center()
	for fill: StringName in kind.special_fills():
		var spots := PackedVector2Array()
		var pool := Rect2()
		var board: Vector2 = Vector2.ZERO
		if fill == RoomKind.FILL_SHOP:
			spots = SpecialPlaces.shelf(places, middle)
			# Its reroll sign (the owner's ask of 2026-11-19), on clear ground.
			board = _on_ground(SpecialPlaces.sign_spot(places, middle), PORTAL_GROUND * 0.5)
		elif fill == RoomKind.FILL_SENDOFF:
			# Where its slingshot stands, the kind's own prop.
			board = _kind_prop_spot(room)
		elif fill == RoomKind.FILL_MERGER:
			# The Spellmerger's stone, at the room's middle on clear ground (RL6b).
			board = _on_ground(middle, PORTAL_GROUND * 0.5)
		else:
			pool = SpecialPlaces.pool(places, middle)
		events.special_room_opened.emit(room, fill, kind.shelf, pool, spots, board)


## The table of the chest room `room` leaves beside its own, of the table `own` (`ChamberRules.chest_beside`; empty: none,
## and in every run that is no chamber run).
func _early_chest(room: int, own: StringName) -> StringName:
	var map := biome.map as ChamberMap
	var run := registry.get_resource(RUN_FOLDER, run_id_to_play) as RunDefinition if registry != null else null
	if map == null or run == null or map.biome_of(room) >= run.chambers.size():
		return &""
	return run.chambers[map.biome_of(room)].chest_beside(map.row_of(room), own)


## Where each seat's reward item lies in room `room` as it is cleared (the owner's ask of
## 2026-11-19): `SpecialPlaces.reward_spots`, each `step` further on, on the nearest clear ground.
func _reward_spots(room: int, step: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var spots: PackedVector2Array = SpecialPlaces.reward_spots(biome.room_places(room), biome.room_rect(room).get_center())
	for at in spots.size():
		spots[at] = _on_ground(spots[at] + step, PORTAL_GROUND * 0.5)
	return spots


## Room `room`'s run props (`RunProps`, MP8: the folk's cage) stand as it is first entered: each the
## registry's prop of its id, on clear ground above the room's middle; then its kind's own.
func _stand_run_props(room: int) -> void:
	for id: StringName in run_props.of_room(room):
		var wanted: Vector2 = RunProps.spot_in(biome.room_rect(room), biome.room_places(room))
		var spot: Vector2 = _on_ground(wanted, RunProps.GROUND)
		if spot.distance_to(wanted) > RunProps.GROUND:
			# No ground near it (a pit there): the room's middle on its ground, as a key is put.
			spot = _ground_in(room, biome.room_rect(room).get_center().floor(), wanted)
		_stand_by_id(world, room, id, spot, _actor_services())
	_stand_kind_prop(world, room, _actor_services())


## What room `room`'s kind stands at its middle (`RoomKind.prop`), in `in_world`: the start room's as the world is
## laid, any other's as it is first entered.
func _stand_kind_prop(in_world: Node2D, room: int, services: ActorServices = null) -> void:
	var kind: RoomKind = _kind_of(room)
	if kind != null and kind.prop != &"":
		_stand_by_id(in_world, room, kind.prop, _kind_prop_spot(room), services)


func _kind_prop_spot(room: int) -> Vector2:
	var middle: Vector2 = biome.room_rect(room).get_center()
	return _ground_in(room, middle, middle)


## `spot` on clear ground of room `room`; `otherwise` where the nearest is another room's, as it may be for a room
## not laid yet (a saved run that goes on far from it).
func _ground_in(room: int, spot: Vector2, otherwise: Vector2) -> Vector2:
	var found: Vector2 = _on_ground(spot, RunProps.GROUND)
	return found if biome.room_rect(room).has_point(found) else otherwise


## The registry's prop `id` stood at `spot` in room `room`, in `in_world`.
func _stand_by_id(in_world: Node2D, room: int, id: StringName, spot: Vector2, services: ActorServices) -> void:
	var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, id) as PropBase if registry != null else null
	if data == null:
		push_warning("Flow: the prop '%s' is not in the registry, so it does not stand." % id)
		return
	var body := contents.stand_prop(in_world, data, spot, biome.room_places(room), services) as Actor
	if body != null:
		body.find_room()


## `spot` (world pixels) on the nearest clear ground `radius` round, as a dropped key is put.
func _on_ground(spot: Vector2, radius: float) -> Vector2:
	if projectiles == null or world == null:
		return spot
	return _world_local(projectiles.grid().nearest_ground(_world_global(spot), radius))


## Room `room` was cleared: each key that drops in it lies at its zone `key`, else its middle, on the
## nearest clear ground (connected biomes CB11).
func _drop_keys(room: int) -> void:
	var count: int = 0
	for key in locks.key_drops.size():
		if locks.key_drops[key] == room and locks.key_states[key] == LockDoors.KEY_WAITING:
			count += 1
	if count == 0:
		return
	locks.drop_keys(room, _key_spots(room, count))


## Where `count` keys dropped in room `room` lie: each its own spot, clear of the room's things, then on the
## nearest clear ground.
func _key_spots(room: int, count: int) -> PackedVector2Array:
	var places: RoomPlaces = biome.room_places(room)
	var middle: Vector2 = biome.room_rect(room).get_center()
	var spots: PackedVector2Array = SpecialPlaces.key_spots(places, middle, SpecialPlaces.taken_by(_kind_of(room), places, middle), count)
	if projectiles != null and world != null:
		for at in spots.size():
			spots[at] = _world_local(projectiles.grid().nearest_ground(_world_global(spots[at]), PORTAL_GROUND * 0.5))
	return spots


## Room `room`, cleared, opens the portal home on its floor (connected biomes CB7; `_portal_spot`).
func _open_portal_home(room: int) -> void:
	gates.open_portal(room, _portal_spot(room))


## Where room `room`'s portal home opens: as near `_portal_middle` as its floor is free, with ground all
## round it (no wall, pit or prop), a straight walk from there, out of the waves' reach and with nothing of
## the room's under it (`_kept_off_portal`); with no such floor near, `_portal_middle` itself.
func _portal_spot(room: int) -> Vector2:
	var middle: Vector2 = _portal_middle(room)
	if projectiles == null or world == null:
		return middle
	var grid: RoomGrid = projectiles.grid()
	var from: Vector2 = _world_global(middle)
	var off: Array[Rect2] = _kept_off_portal(room)
	var is_free: Callable = func(at: Vector2) -> bool:
		var there: Vector2 = _world_global(at)
		return SpecialPlaces.clear_of(at, off) and grid.place_at(there) == room and Graves.room_round(there, grid, PORTAL_HALF.x) and grid.walk_clear(from, there) and not _is_washed(there)
	var spot: Vector2 = Graves.spot(middle, is_free, PORTAL_REACH)
	return spot if spot != Vector2.INF else middle


## True when the waves of a room's tide reach a portal home whose middle is `there` (world pixels; asked of
## the tide area, `tide_looked`).
func _is_washed(there: Vector2) -> bool:
	if events == null:
		return false
	var look := TideLook.new()
	for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		events.tide_looked.emit(EventsScript.NO_PLAYER, there + corner * GatherDoors.PORTAL_SIZE, look)
	return look.washed


## What the portal home's middle keeps off in `room` as it opens (world-local boxes): the players' rewards
## and the keys, what the dead bosses dropped, a grave whose stone is still to rise, the ways out, the
## runes and the pocket worlds' portals, and the wizards (none is to stand in it unasked).
func _kept_off_portal(room: int) -> Array[Rect2]:
	var off: Array[Rect2] = []
	var kind: RoomKind = _kind_of(room)
	if kind != null and kind.rewards != &"":
		for spot: Vector2 in _reward_spots(room):
			off.append(Rect2(CHEST_COVERS.position + spot - PORTAL_HALF, CHEST_COVERS.size + PORTAL_HALF * 2.0))
	if locks.key_drops.has(room):
		_keep_off(off, _key_spots(room, locks.key_drops.count(room)), PORTAL_OFF_ITEM)
	_keep_off(off, graves.drops, PORTAL_OFF_DROPS)
	_keep_off(off, runes.spots, PORTAL_OFF_ITEM)
	for pocket in pockets.pockets():
		if pockets.is_open(pocket):
			_keep_off(off, PackedVector2Array([pockets.entries[pocket]]), PORTAL_OFF_PORTAL)
	for row in graves.rooms.size():
		var data: PropBase = registry.get_resource(RoomContents.PROP_FOLDER, graves.props[row]) as PropBase if registry != null and graves.props[row] != &"" else null
		off.append(Rect2(graves.places[row], Vector2.ZERO).grow(GRAVE_OFF_PORTAL).grow_side(SIDE_TOP, data.extent().size.y if data != null else 0.0))
	for bridge in biome.map.bridges():
		for end in 2:
			if biome.map.end_room(bridge, end) == room:
				off.append(biome.mouth_rect(bridge, end).grow(PORTAL_OFF_PORTAL))
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null:
			off.append(Rect2(actor.local_place(), Vector2.ZERO).grow(PORTAL_OFF_ITEM))
	return off


## Each of `spots` grown by `by` added to `off`.
static func _keep_off(off: Array[Rect2], spots: PackedVector2Array, by: float) -> void:
	for spot: Vector2 in spots:
		if spot.is_finite():
			off.append(Rect2(spot, Vector2.ZERO).grow(by))


## About where room `room`'s portal home stands: its zone `ZONE_PORTAL` when its template has one, else
## its middle, on the nearest clear ground.
func _portal_middle(room: int) -> Vector2:
	var places: RoomPlaces = biome.room_places(room)
	var zone: Rect2 = places.zone(ZONE_PORTAL) if places != null else Rect2()
	var middle: Vector2 = zone.get_center() if zone.has_area() else biome.room_rect(room).get_center()
	if projectiles != null and world != null:
		middle = _world_local(projectiles.grid().nearest_ground(_world_global(middle), PORTAL_GROUND))
	return middle


# --- Pocket worlds (open-world OW13) -------------------------------------------------------------

## The pieces held unlaid now: a world's hidden joins not shown and its last place while its door is shut (`WorldJoins`), its pockets not
## open (`PocketWorlds`), and a chamber run's rooms the party is not in (`ChamberDoors`).
func _held_pieces() -> PackedByteArray:
	var held: PackedByteArray = world_joins.held_pieces(biome.map, laying.pieces())
	var shut: PackedByteArray = pockets.held_pieces(biome.map, laying.pieces())
	var chambers: PackedByteArray = chamber_doors.held_pieces(biome.map, laying.pieces())
	for piece in held.size():
		held[piece] |= shut[piece] | chambers[piece]
	return held


## A rift shard was used (`pocket_open_requested`, the player controller's, mid-tick): answered at
## Flow's step in a run's biome (`_step_pockets`), else at once: the item laid back down where it was
## used, and why told.
func _on_pocket_open_requested(actor: int, place: Vector2, kind: StringName, id: StringName) -> void:
	if mode == MODE_RUN and state == State.RUNNING and biome.map != null and pockets.pockets() > 0:
		pockets.ask(actor, place, kind, id)
		return
	_refuse_pocket(actor, place, kind, id)


## A rift shard's use refused: the item laid back down at `place` (the Items area, as a drop) and the
## seat driving `actor` told why (`inventory_refused`).
func _refuse_pocket(actor: int, place: Vector2, kind: StringName, id: StringName) -> void:
	if events == null:
		return
	events.loot_drop_requested.emit(ItemStack.of(kind, id, 1), place, RoomGrid.NO_PLACE)
	var seat: int = actors.seat_of(actor) if actors != null else ActorsScript.NONE
	if seat != ActorsScript.NONE:
		events.inventory_refused.emit(seat, POCKET_REFUSED)


## Secret room `room` first entered (its rock broken): its pocket's portal opens, if it holds one
## (`PocketMaker`: about one secret room in four), where its portal home would stand.
func _open_secret_pocket(room: int) -> void:
	var pocket: int = PocketWorlds.pocket_of_secret(biome.map, room)
	if pocket != PocketWorlds.NONE:
		_open_pocket(pocket, _pocket_spot(room), room, biome.map.biome_of(room))


## Pocket `pocket` opens from biome `from_biome`: its entrance at `entry` (world-local) in room `host`
## (NONE: none), a way out
## in each of its rooms (`_pocket_spot`), its scale fixed (`MapRules.pocket_steps` of the world's
## steps above the biome it opens from: `BiomeMap.pocket_lifts`), its pieces no longer held, and
## `pocket_opened` told.
func _open_pocket(pocket: int, entry: Vector2, host: int, from_biome: int) -> bool:
	var span: Vector2i = PocketWorlds.rooms_of(biome.map, pocket)
	var ways_out := PackedVector2Array()
	for room in range(span.x, span.y):
		ways_out.append(_pocket_spot(room))
	if not pockets.open(biome.map, pocket, entry, host, ways_out):
		return false
	world_scaling.lift(biome.map.pocket_biome(pocket), world_scaling.scale_now(from_biome, world_joins.bosses.places_done(life), biome.map) + biome.map.pocket_lift(pocket))
	# Whoever stands in it as it opens (a shard's user, one beside a secret room's spot) steps out and
	# in again to go: nobody is pulled in.
	for seat in PocketWorlds.SEATS:
		var wizard := get_wizard(seat) as Actor
		if wizard != null and is_instance_valid(wizard) and pockets.portal_at(biome.map, wizard.local_place()) == pocket:
			pockets.standing_in[seat] = pocket
	laying.hold(_held_pieces())
	if events != null:
		events.pocket_opened.emit(biome.map.pocket_sources[pocket], entry)
	pockets.tell(biome.map, life)
	return true


## Where a pocket's portal stands in room `room` (world-local): its zone `ZONE_PORTAL` when its template
## has one, else `PocketWorlds.portal_spot`, on floor by the room's own shape (a room of a shut pocket is
## not laid, so never the grid's ground).
func _pocket_spot(room: int) -> Vector2:
	var places: RoomPlaces = biome.room_places(room)
	var zone: Rect2 = places.zone(ZONE_PORTAL) if places != null else Rect2()
	if zone.has_area():
		return zone.get_center()
	return PocketWorlds.portal_spot(places, biome.room_rect(room))


## The pockets' tick (Flow's step, open-world OW13): the rift shards used answered (each opens the next
## shard pocket where it was used, else is refused), each wizard that may move walked through the
## portal it stands in (its far end laid first), each open pocket closed once cleared and empty, and
## the view told.
func _step_pockets() -> void:
	if pockets.pockets() == 0:
		return
	for at in pockets.ask_actors.size():
		_answer_shard(pockets.ask_actors[at], pockets.ask_places[at], pockets.ask_kinds[at], pockets.ask_ids[at])
	pockets.asked()
	var driven: Array[Node2D] = _driven_bodies()
	for seat in PocketWorlds.SEATS:
		_walk_portals(seat, get_wizard(seat) as Actor, driven[seat] if seat < driven.size() else null)
	_pocket_rooms.resize(0)
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor != null:
			_pocket_rooms.append(actor.room)
	for pocket in pockets.pockets():
		if pockets.may_close(biome.map, pocket, life, _pocket_rooms):
			_close_pocket(pocket)
	pockets.tell(biome.map, life)


## A rift shard used by `actor` at `place` (world): the next shard pocket opens there when the body
## stands in a room or on a bridge of the world (no pocket's), else the shard is refused.
func _answer_shard(actor: int, place: Vector2, kind: StringName, id: StringName) -> void:
	var body := actors.node_of(actor) as Actor if actors != null else null
	var room: int = body.room if body != null and is_instance_valid(body) else RoomGrid.NO_PLACE
	var pocket: int = pockets.free_shard_pocket(biome.map)
	var in_room: int = room if room >= 0 and room < biome.map.rooms() else PocketWorlds.NONE
	# A bridge's own room (its first end) says which biome it is of (a join's: its near one).
	var bridge_room: int = biome.map.end_room(room - biome.map.rooms(), 0) if room >= biome.map.rooms() and room - biome.map.rooms() < biome.map.bridges() else PocketWorlds.NONE
	var of_room: int = in_room if in_room != PocketWorlds.NONE else bridge_room
	if pocket == PocketWorlds.NONE or of_room == PocketWorlds.NONE or biome.map.pocket_of(of_room) >= 0:
		# Refused inside a pocket, the shard is laid beside that pocket's entrance, out of it, so its
		# close never takes it (its ground goes with it).
		var inside: int = biome.map.pocket_of(of_room) if of_room != PocketWorlds.NONE else -1
		_refuse_pocket(actor, _world_global(pockets.entries[inside] + PocketWorlds.STEP_OUT) if inside >= 0 else place, kind, id)
		return
	# On clear ground near where it was used (as the portal home stands), so every wizard can step on it.
	_open_pocket(pocket, _on_ground(_world_local(place), PORTAL_GROUND), in_room, biome.map.biome_of(of_room))


## Seat `seat`'s wizard `wizard` (its own body; `driven`, the body it drives) and the pockets' portals:
## one it was set down in kept until it steps out; one it stands in now, when it may move
## (`MapTeleport.may_go`) and the portal's room is not sealed, wanted; a wish made once the far end is
## laid (`_ready_to_move`), else kept for a later tick.
func _walk_portals(seat: int, wizard: Actor, driven: Node2D) -> void:
	if wizard == null or not is_instance_valid(wizard):
		pockets.standing_in[seat] = PocketWorlds.NONE
		pockets.wanted[seat] = PocketWorlds.NONE
		return
	var portal: int = pockets.portal_at(biome.map, wizard.local_place())
	if pockets.standing_in[seat] != PocketWorlds.NONE:
		if portal == pockets.standing_in[seat]:
			return
		pockets.standing_in[seat] = PocketWorlds.NONE
	if portal == PocketWorlds.NONE or not pockets.is_ready(portal, life) or not MapTeleport.may_go(wizard, driven, life, biome.map):
		pockets.wanted[seat] = PocketWorlds.NONE
		return
	pockets.wanted[seat] = portal
	var at: Vector2 = _portal_far_end(seat, portal)
	if not _dark_and_ready(seat, at):
		return
	if projectiles != null and world != null:
		at = _world_local(projectiles.grid().nearest_ground(_world_global(at), wizard.wall_radius()))
	MapTeleport.arrive(seat, wizard, at, events)
	pockets.wanted[seat] = PocketWorlds.NONE
	pockets.standing_in[seat] = pockets.portal_at(biome.map, at)


## Where seat `seat`'s wizard comes out of portal `portal` (world-local): an entrance's at the seat's
## player spawn in its pocket's first room (else that room's spot, `MapTeleport.spot_in`); a way out's
## just beside its pocket's entrance (`PocketWorlds.STEP_OUT`).
func _portal_far_end(seat: int, portal: int) -> Vector2:
	var pocket: int = pockets.pocket_of_portal(biome.map, portal)
	if not pockets.is_entrance(portal):
		return pockets.entries[pocket] + PocketWorlds.STEP_OUT
	var first: int = PocketWorlds.rooms_of(biome.map, pocket).x
	var places: RoomPlaces = biome.room_places(first)
	if places != null and seat < places.player_spawns.size():
		return places.player_spawns[seat]
	return MapTeleport.spot_in(places, biome.room_rect(first))


## Pocket `pocket` closes for good (open-world OW13): its foes crumble, its rooms are forgotten by the
## party's map, its pieces are held unlaid again, and `pocket_closed` tells the Items area to drop its
## ground.
func _close_pocket(pocket: int) -> void:
	pockets.close(biome.map, pocket)
	var span: Vector2i = PocketWorlds.rooms_of(biome.map, pocket)
	for enemy: Node in _enemies:
		var body := enemy as Actor if is_instance_valid(enemy) else null
		if body != null and not body.is_dying() and biome.map.pocket_of(body.room) == pocket and events != null:
			events.crumble_requested.emit(body.id)
	if party_map.forget(span.x, span.y):
		_tell_seen(false)
	laying.hold(_held_pieces())
	TreeLater.lay(_lay_pieces)
	if events != null:
		var area: Rect2 = biome.biome_area(biome.map.pocket_biome(pocket)).grow(BiomeWorld.MARGIN)
		events.pocket_closed.emit(biome.map.pocket_sources[pocket], area)


# --- The run's end and the boss's invitation in a world (open-world OW12) ---------------------

## The biome wizard `actor` counts in (open-world OW12: a gather door, the gate and the last gate
## count their own biome's wizards): its room's, its bridge's (a join between two biomes: none), else,
## off every piece (a Void Step's wearer), the biome whose area holds it, else WorldJoins.NONE. A run of
## one biome: always the start biome's.
func _wizard_biome(actor: Actor) -> int:
	var map: BiomeMap = biome.map
	if map == null or actor == null or map.biome_count() <= 1:
		return 0
	var place: int = actor.room
	if place >= 0 and place < map.rooms():
		return map.biome_of(place)
	if place >= map.rooms() and place - map.rooms() < map.bridges():
		var bridge: int = place - map.rooms()
		var near: int = map.biome_of(map.end_room(bridge, 0))
		return near if near == map.biome_of(map.end_room(bridge, 1)) else WorldJoins.NONE
	var at: Vector2 = actor.local_place()
	for of_biome in map.biome_count():
		if biome.biome_area(of_biome).grow(BiomeWorld.MARGIN).has_point(at):
			return of_biome
	return WorldJoins.NONE


## True for a wizard the portal home counts (`GatherDoors.count_portal`): one of its room's biome
## (open-world OW12: the last gate waits for its own biome's wizards and brings the rest).
func _last_gate_counts(actor: Actor) -> bool:
	return _wizard_biome(actor) == gates.biome_of_room(gates.portal_room)


## The portal home counted (Flow's step): true when the run is won. In a run of one biome every
## standing wizard walks in, as always. In a world the last gate (open-world OW12) counts its own
## biome's standing wizards; once every one of them stands in it, every other standing wizard is
## brought into it from anywhere (another biome, a rest room), its target laid first, unless a sealed
## fight holds one (decision 25: never pulled out of a fight); the run is won once all stand in it,
## the brought ones done materializing (`GatherDoors.all_in_portal`).
func _count_portal() -> bool:
	if world_joins.joins() == 0:
		return gates.count_portal(_wizards)
	if not gates.count_portal(_wizards, _last_gate_counts):
		return false
	if gates.all_in_portal(_wizards):
		return true
	_bring_to_last_gate()
	return false


## Every standing wizard not in the open last gate brought into it (`MapTeleport.arrive`: it
## materializes there, `wizard_teleported` told), each at its seat's spot round the portal's middle,
## once every piece round each spot is laid (OW10a's two steps) and no standing wizard is in a sealed
## fight. Downed wizards stay where they lie.
func _bring_to_last_gate() -> void:
	var spots := PackedVector2Array()
	var seats: int = 0
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or actor.is_downed() or actor.is_leaving() or actor.is_dying():
			continue
		if actor.room >= 0 and life.has(actor.room, RoomLife.SEALED):
			return
		if not gates.portal_area.has_point(actor.local_place()):
			var seat: int = _seat_of(actor)
			spots.append(_last_gate_spot(seat))
			if seat >= 0:
				seats |= 1 << seat
	# None to bring (only some still materializing in it): the run ends once they stand. Their views
	# dark first (`MoveFade`), then their spots laid.
	if spots.is_empty() or not fades.dark(seats) or not _ready_to_move_all(spots):
		return
	for wizard: Node2D in _wizards:
		var actor := wizard as Actor if is_instance_valid(wizard) else null
		if actor == null or actor.is_downed() or actor.is_leaving() or actor.is_dying() or gates.portal_area.has_point(actor.local_place()):
			continue
		var seat: int = _seat_of(actor)
		var at: Vector2 = _last_gate_spot(seat)
		if projectiles != null and world != null:
			at = _world_local(projectiles.grid().nearest_ground(_world_global(at), actor.wall_radius()))
		MapTeleport.arrive(seat, actor, at, events)


## Where seat `seat`'s wizard is brought into the last gate: a corner of a small square round the
## portal's middle (inside its floor, PORTAL_SIZE).
func _last_gate_spot(seat: int) -> Vector2:
	var corner: int = clampi(seat, 0, 3)
	return gates.portal_area.get_center() + Vector2(float(corner % 2) * 2.0 - 1.0, float(corner / 2) * 2.0 - 1.0) * LAST_GATE_SPREAD


## Seat `player` takes its boss gate's invitation (`boss_join_requested`, a command; open-world OW12,
## decision 17): kept when it is offered (`BossJoins.take`), refused after the seal; its wizard is
## moved in by Flow's step once its spot is laid (`_step_boss_joins`).
func _on_boss_join_requested(player: int) -> void:
	if mode != MODE_RUN or state != State.RUNNING or biome.map == null or player < 0 or player >= PLAYER_SLOTS:
		return
	boss_joins.take(player, _may_join_boss)


## True when seat `seat` may take its boss gate's invitation now: its own wizard standing, driven and
## in no fight (`MapTeleport.may_go`), not in the boss's room already.
func _may_join_boss(seat: int) -> bool:
	var wizard := get_wizard(seat) as Actor
	if wizard == null or not is_instance_valid(wizard) or wizard.room == boss_joins.room:
		return false
	return MapTeleport.may_go(wizard, _driven_bodies()[seat], life, biome.map)


## The boss gate's invitation's tick (open-world OW12): the seal comes nearer; each wish taken is made
## once its spot in the boss's room is laid (the seat's player spawn there, else the room's middle,
## on clear ground; a wizard that may no longer go is let go); each seat told its offer.
func _step_boss_joins(delta: float) -> void:
	if boss_joins.room == BossJoins.NONE:
		boss_joins.tell(_may_join_boss)
		return
	for seat in BossJoins.SEATS:
		if boss_joins.wanted[seat] == 0:
			continue
		var wizard := get_wizard(seat) as Actor
		if wizard == null or not _may_join_boss(seat):
			boss_joins.drop(seat)
			continue
		var places: RoomPlaces = biome.room_places(boss_joins.room)
		var spot: Vector2 = places.player_spawns[seat] if places != null and seat < places.player_spawns.size() else biome.room_rect(boss_joins.room).get_center()
		if not _dark_and_ready(seat, spot):
			continue
		var at: Vector2 = spot
		if projectiles != null and world != null:
			at = _world_local(projectiles.grid().nearest_ground(_world_global(spot), wizard.wall_radius()))
		MapTeleport.arrive(seat, wizard, at, events)
		boss_joins.drop(seat)
	boss_joins.step(delta)
	boss_joins.tell(_may_join_boss)


## What is where in the room a body of `room` stands in: a biome's room's (its places in the world),
## else the room shown's.
func _places_for(room: int) -> RoomPlaces:
	if mode == MODE_RUN and room >= 0 and room < life.rooms():
		return biome.room_places(room)
	return _places


## After a snapshot was restored into a biome: the biome laid again where it differs (the world's
## own `rebuild_derived`, or here into a world that laid none), its start room's places, and the
## seals and the places' sleep told to the grid again (they are not state there).
func _rebuild_biome() -> void:
	if world == null or not is_instance_valid(world):
		return
	if _layout != null and is_instance_valid(_layout):
		# A row room's layout this world showed before (a restore from another kind of run).
		_detach(_layout)
		_layout = null
		_layout_of = &""
	_attach_biome(world)
	biome.rebuild_derived()
	far_props.rebuild(world, contents, biome)
	if biome.map != null:
		_places = biome.room_places(EventsScript.FIRST_ROOM)
		laying.rebuild(biome.piece_rects(), biome.bridge_ends(), biome.map.rooms())
		laying.hold(_held_pieces())
		_rested_for = -1
		# The walls' readers read the whole map's grid (told below), then the pieces the restored
		# state says are laid are laid (open-world OW10a).
		biome.lay_whole_grid()
		if projectiles != null:
			_add_camera_over(world, biome.area())
	_tell_biome_state()
	if biome.map != null and laying.pieces() == biome.places():
		# The whole grid laid, the layers told again (`BiomeWorld.retell`), the piece in stages placed
		# as the host had it (open-world OW10c).
		biome.lay_pieces(laying.laid_set(), true, laying.placed_set(), laying.building(), laying.told())


## Everything the biome holds besides its bodies laid into the grid and told to the view as the state says
## (after a restore; a saved run's world, `_lay_kept_world`).
func _tell_biome_state() -> void:
	# The puzzle rooms' boards read from the map and told (open-world OW6); their stones are laid with
	# the grid's other layers (`_retell_grid`).
	puzzles.lay(biome, _puzzle_rooms())
	tricks.lay(biome, _trick_rooms(), _trick_rules(tricks.ids))
	lodger.lay(biome)
	isles.lay(biome)
	floor_breaks.tell_all(biome)
	# The ground's cap a biome reads the areas, a biome's or none (open-world OW10a).
	_tell_biome_areas()
	_tell_last_foe()
	last_fight_door.forget()
	_retell_grid()
	gates.tell_all(_wizards, life, _wizard_biome, _last_gate_counts if world_joins.joins() > 0 else Callable())
	boss_joins.forget()
	locks.tell_all(true)
	passed_gates.tell_all(true)
	runes.tell_all(biome.map, locks)
	world_joins.tell(biome, true)
	world_joins.tell_door(biome, life, true)
	pockets.forget()
	pockets.tell(biome.map, life, true)
	chamber_doors.rebuild(biome, life)
	teleports.forget()
	_tell_seen(true)
	_tell_cleared(true)


## The party's map told to the view (`rooms_seen`; connected biomes CB9): as a room is seen, and
## `again` after a restore (drawn as it stands; a machine that joined learns the map so).
func _tell_seen(again: bool) -> void:
	if events != null:
		events.rooms_seen.emit(party_map.seen.duplicate(), again)


## The rooms cleared told to the view (`rooms_cleared`; the owner, 2026-11-20): as a room is
## cleared, empty as the biome goes (its life cleared already), and `again` after a restore.
func _tell_cleared(again: bool) -> void:
	if events != null:
		events.rooms_cleared.emit(life.cleared_rooms(), again)
