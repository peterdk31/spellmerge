extends FrameSource
## A bot: plays one player slot. It joins with a virtual device, as a gamepad joins, and fills its
## seat's input frames (online-ready N2: `Frames.set_source`, core/sim/frames.gd), as a device's
## local input layer does: the one input path, so a recorded bot run replays like a person's. It
## never touches a spell field or the projectile manager's shots, so it plays the way a person
## does: the wizard casts what its frame's buttons say.
##
## Fighter (enemy AI L5, docs/milestones/M2-enemy-ai.md): its decisions come from the same brain
## every enemy plays by (`AIBrain`, gameplay/ai/brain.gd), with the bot's profile
## (`bot_profile.tres`: no rest, pressing on, quick to react, dodging). The brain drives the
## wizard but writes a spare `ActorIntent`, never the wizard's own, and the bot turns that into its
## frame (`send`): the walk (as a stick: any way, not only eight), the aim, a press for
## each press and the button held while a staff is held. The wizard is on
## the players' team, so the brain winds up nothing (enemies telegraph, allies don't: owner,
## 2026-11-01) and casts the step a staff is ready. It reads what each staff casts next
## (`CastSense`), never a card: it fires the staff that hurts and reaches, walks round walls
## (`AISight`), dodges shots and the telegraphs aimed at it, and when getting away is urgent it
## taps whichever staff's next cast moves the caster (no button is "the dash"). It goes to a downed
## teammate and stands beside it till the coop rule revives it, when no foe is near that one
## (gameplay/ai/behaviours/revive.gd; its profile's `revives`). It holds no grudge
## (a teammate's blast never makes it fight a teammate). **Downed** (connected biomes CB3's crawl;
## the owner, 2026-11-19) it crawls toward the nearest standing teammate (seat order between two as
## near), round the walls, leaning aside from every enemy ahead within CRAWL_SHY of it so it never
## crawls into one, and stops once within CRAWL_BESIDE of that teammate; with none standing it lies still.
## Travel (connected biomes CB8): out of a fight (its room under way or not, `RoomLife`), a fighter
## walks the biome's bridges to the nearest room whose fight is still to come or under way (the fewest bridges from
## where it stands; one behind a shut door, the boss's gate, it waits at: `Flow.gates`), along the
## shortest walk over the wall grid (`bot_route.gd`: round a room's walls, along a walkway of any
## shape and mirroring, through its mouths; on to a shut door's bridge to wait there; round the walls
## toward the landing where no walk is open), then steps in, and its fight seals it in; in a fight the brain plays as
## above, and a revive goes first (its brain's `revive` behaviour running: it stays by the one downed,
## cleared room or not; to one downed in another room it travels as above, that room its goal). A boss's
## gate that opened without it invites it in (`boss_join_offered`), and it goes. While a teammate of its
## biome is in a fight no gather door there opens, so a shut one is no goal and it goes to help. In a room whose boss lies asleep it walks up to it (`_to_sleeper`). It reads Flow's map and rooms (`biome`, `life`, `gates`), as a player reads the screen.
## In a chamber run (`ChamberMap`), its room cleared, it stands at a door to vote for it (the one a teammate
## stands at first, else one its team's seed picks) and in the last room walks into the portal home.
## Rewards: a fighter answers a "pick 1 of N" offer waiting for its seat (gameplay/rewards, as the
## reward menu shows it) with the same command a player's A sends (`reward_pick_requested` on the bus,
## as the menu sends it), its first choice, the next one if that was refused (a full bag), so it never
## stands waiting in a reward room. An offer every choice of which was refused is passed over for the
## next one waiting (all asked again once the offers change); with nothing left to ask while a menu
## holds its seat (the reward menu opens again on a refusal) it closes it with `back`, as a person would.
## Shopping (run loop RL9b; the owner's answer O): out of a fight a fighter takes the drops that fit
## its build, buys at a shop's altars, merges at a Spellmerger and sells a useless card when its bag is
## full (`bot_shop.gd`: what it decides, each decision a pure function of what its seat sees; `shop`),
## each through its seat's commands as the HUD sends them. Its travel counts a shop it has not visited
## and a Spellmerger where it could merge as rooms to go to while no fight is under way (`wants_visit`).
## Idler: stands still; it only opens its builder.
##
## The hub (the owner, 2026-11-20, after #886): a bot told its errand (`plan_hub`) plays the hub
## before a run, fighter and idler alike (`bot_hub.gd`): it picks the starter build its errand names at
## the Armory (run loop RL9b; none named: the default, the set's first), draws its build (from the hub's dice),
## asks for the premade staff the build names with the cheat code and puts it on its free hand (the
## hub shows none since hub awakening HA-C; `_send_ask`), sets its build, walks onto the teleporter
## stone, and the starter presses A (`take`) once the stone is lit, so the run starts through the
## hub's own run start and its loadout (the premade staff, the builds) goes along. Its brain
## plays nothing in the hub (the training dummies are no fight).
##
## Starting builds (the owner, 2026-11-20): `build_drawn(team)` sets the build drawn for its seat
## (bot_builds.gd: a fighter's strong staff on RT and a dash on RB, from the run's dice; in a team
## of two or more, P2's mend on RB, a dash on RT and the premade Firebolt as an attack on LB), each staff as one `staff_cards_requested`, as the builder sends it. Its brain reads its teammates' health from a
## team board of the bot's own (`_report_mates`, as a person reads the health bars), so the AI's
## `heal ally` behaviour casts a heal at the most hurt teammate it reaches along a clear line; a
## heal heals whatever it hits, so the bot holds every heal while a foe's body stands near its line
## of fire out to the heal's whole reach (`foe_in_line`, `held_heal`).
## Builder: `build_random(seed)` builds a random staff into staff 1 (BUILD_STAFF, RB: `dash` at the
## start, so RT keeps its `bolt` and the room is still cleared; LB is an empty hand since items I2) with the same `staff_change_requested` events a person sends (slot by slot, from the
## card bag of the wizard, never more copies than it holds). The cards come from `staff_fuzzer.gd`, seeded, so a failing run can be
## replayed. `open_builder()` is how bot 4 of the 4-bot test works: one press of `back` (B),
## and it stays there (the full builder, fights included).
##
## The brain thinks at each tick's start, when the frames service asks for the frame
## (`fill_frame`), so a run repeats. Nothing is allocated per step.

enum Mode { FIGHTER, IDLER }

const FuzzerScript := preload("res://bench/bots/staff_fuzzer.gd")
const ReviveScript := preload("res://gameplay/ai/behaviours/revive.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RouteScript := preload("res://bench/bots/bot_route.gd")
const BuildsScript := preload("res://bench/bots/bot_builds.gd")
const HubScript := preload("res://bench/bots/bot_hub.gd")
const ShopScript := preload("res://bench/bots/bot_shop.gd")
## How a bot plays (the brain's numbers).
const PROFILE: AIProfile = preload("res://bench/bots/bot_profile.tres")

## The staff a bot builds into: RB, over its start `dash` (RT keeps its `bolt`).
const BUILD_STAFF: int = 0
## The staff buttons, by staff.
const STAFF_ACTIONS: Array[StringName] = [&"staff_1", &"staff_2", &"staff_3", &"staff_4"]
## A random staff has at most this many cards, so a built staff stays quick to cast.
const BUILD_CARDS: int = 6
## The brain of bot `i` is seeded SEED + i, so a run repeats.
const SEED: int = 4111
## How far into a room from a mouth a traveller aims for where no route is open (pixels).
const LANDING: float = 20.0
## A route (`bot_route.gd`): how near a fight room's middle a traveller walks to, how far into the
## room at a bridge's end its area reaches, and what each route is for.
const GOAL_REACH: float = 24.0
## How near the portal's middle a bot walks to stand in it (`GatherDoors.PORTAL_SIZE`, 48 wide): wide
## enough for a place to stand beside a small prop on the middle, and still inside its floor.
const PORTAL_REACH: float = 16.0
## How far inside a chamber door's floor (or the portal's) it stops, in pixels.
const DOOR_INSIDE: float = 8.0
## How near a pocket world's portal's middle a bot walks to go through it (open-world OW13; within
## `PocketWorlds.PORTAL_REACH`), and where it steps first when it was set down in one.
const POCKET_REACH: float = 4.0
const POCKET_ASIDE: Vector2 = Vector2(40.0, 0.0)
## Within this of a portal's middle a bot steps straight onto it.
const POCKET_NEAR: float = 20.0
const ROUTE_INTO: float = 64.0
const ROUTE_ON_BRIDGE: int = 0
const ROUTE_OFF_BRIDGE: int = 1
const ROUTE_IN_ROOM: int = 2
const ROUTE_TO_DOOR: int = 3
## It walks up to a sleeping boss to this share of how near wakes it.
const SLEEPER_SHARE: float = 0.75
## A walk to a shopping errand's spot in its room (`bot_shop.gd`): its route's `to`, past every room.
const ROUTE_ERRAND_TO: int = -1
## How near a shut door's mouth a traveller waits, on its bridge (`GatherDoors` counts it there).
const DOOR_REACH: float = 48.0
## How far a detour round a wall looks (`AISight.detour`).
const DETOUR_PROBE: float = 32.0
## A downed bot's crawl: how near a teammate it stops, and how far an enemy pushes it aside.
const CRAWL_BESIDE: float = 14.0
const CRAWL_SHY: float = 64.0
## How near a teammate's body may be to its line of fire before it holds fire (pixels: a body's
## hurt circle and a bolt's width, with a margin).
const MATE_CLEAR: float = 16.0
## How near a foe's body may be to a heal's line of fire, out to the heal's whole reach (a heal that
## misses flies on), before it holds the heal (pixels: a body's hurt circle, a bolt's width, the
## aim's error and a foe's step while the bolt flies; at 24 the 4-bot playtests of 2026-11-20 healed
## a foe a few times a run, at 40 none).
const FOE_CLEAR: float = 40.0
## How near the caster a foe's body holds a heal whichever way it is aimed (pixels: a shot leaves at
## the staff's tip, ahead of the body, and a foe pressed against the caster is hit as it leaves; a
## bone husk on top of the mender took a heal in the playtest of 2026-11-20).
const FOE_CLOSE: float = 32.0
## Ticks a menu it did not open may hold a fighter's seat before it presses `back` (`_close_menus`).
const MENU_RETRY: int = 30
## Ticks a bot reads each page of a boss's intro before it asks for the next (as a person reads on;
## only where intros are on, never automation, and only on a machine that speaks for its seat).
const INTRO_PAGE_TICKS: int = 90

var player: int = 0
var mode: Mode = Mode.FIGHTER
## The fighter's brain, and the intent it writes (the bot's, never the wizard's own).
var brain: AIBrain = AIBrain.new()
var intent: ActorIntent = ActorIntent.new()
## How it plays and what its dice start from (another kind of player has its own: bench/bots/novice.gd).
var profile: AIProfile = PROFILE
var brain_seed: int = SEED

var _input: Node = null
var _flow: Node = null
var _frames: Node = null
## The frame it wants for the next tick (`send`), handed over in `fill_frame`.
var _wanted: InputFrame = InputFrame.new()
## The rooms' bridges from the nearest fight, and the walk out that works them out (sized once a map).
var _hops: PackedInt32Array = PackedInt32Array()
var _hops_queue: PackedInt32Array = PackedInt32Array()
## The map's ends by room, worked out once a map (a big world's bridges walked for every room, by every bot
## at every tick, took longer than the game's own tick): room r's are `_ways` from `_ways_from[r]` up to
## `_ways_from[r + 1]`, in the bridges' order, each its bridge * 2 + the end that is the room's.
var _ways: PackedInt32Array = PackedInt32Array()
var _ways_from: PackedInt32Array = PackedInt32Array()
var _ways_of: BiomeMap = null
## The traveller's way over the walls, and the map it was worked out on.
var _route: RouteScript = RouteScript.new()
var _route_map: BiomeMap = null
## The open actors, read for a crawl (sized once).
var _ids: PackedInt32Array = PackedInt32Array()

## The offers waiting for its seat, as the Rewards area last told them (`rewards_waiting_changed`, as
## the reward menu hears them), the offer it last asked for and how many of its choices it asked (in
## `choice_order`), and the offers it gave up on (every choice refused) since they last changed.
var _waiting: Array[Dictionary] = []
var _asked_offer: int = -1
var _asked_choice: int = -1
var _given_up: PackedInt32Array = PackedInt32Array()
var _events: EventBus = null

## The cards of the last `build_random`, one per slot of the staff (empty before the first).
var built_cards: Array[StringName] = []
## The build of the last `draw` (bot_builds.gd: its name, its premade staff and its staffs' cards; empty
## before, and while a hub errand with no build to draw runs).
var build: Dictionary = {}
## The team board its brain reads its teammates' health from (`AIBrain.hurt_mate`, the `heal ally`
## behaviour): its own, filled each step with what it sees of its teammates (`_report_mates`), as a
## person reads their health bars. The bots' own, never the AI area's, so it changes no simulation
## state. Its slot on it for each seat's wizard.
var _board: TeamBoard = TeamBoard.new()
var _board_slots: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
## How many `staff_change_requested` events the bot has sent.
var requests_sent: int = 0
## Its errand in the hub (`plan_hub`; null: it stands there), the team its build is drawn for there
## (0: it sets none), and whether it is the one that starts the run.
var hub: HubScript = null
var _hub_team: int = 0
var _starter: bool = false
## The starter build its hub errand picks at the Armory (`&""`: none, the default).
var _hub_pick: StringName = &""
## The Armory's stands as last shown, by build: an errand planned once the hub stands needs them too.
var _stands: Dictionary = {}
## Its shopping out of a fight (`bot_shop.gd`): what it decides and remembers.
var shop: ShopScript = ShopScript.new()
## The other standing wizards' feet (`shop_way`'s, reused).
var _others: PackedVector2Array = PackedVector2Array()
## The shut rooms teammates wait at the doors of (`_fill_hops`'s, reused).
var _door_rooms: PackedInt32Array = PackedInt32Array()
## The direct way (open-world OW11b's timed runs, tests/bots/playtest.gd `--direct`): its goals are
## the bosses still standing alone (the fights on the way to them fought as they are walked into),
## never the fights off the way.
var direct: bool = false
## It shops in the place it is in alone (tests/bots/playtest.gd `--near-shops`). Without it a bot goes back through the
## whole world for each shop its coins reach, which in a world of five places is most of a run's time.
var near_shops: bool = false
## The place it was last in a room of (a bridge is of none).
var _own_place: int = 0
## A farming party's pick (meta progression MP15, tests/bots/playtest.gd `--farm`): at a Rune Hollow's
## shrine it asks for the pile of Runedust first (`choice_order`), where it otherwise asks the offer's
## first choice first (wherever the shrine rolled the pile, answer 43).
var dust_first: bool = false
var _items: Node = null
var _rewards: Node = null
var _registry: Node = null
## Ticks a menu it did not open has held its seat (`_close_menus`).
var _menu_ticks: int = 0
## Whether a boss's intro is open (`boss_intro_opened` to `boss_intro_closed`), the page it is on,
## and the ticks the bot has read that page.
var _intro_open: bool = false
var _intro_page: int = 0
var _intro_ticks: int = 0
## The boss's room its seat is offered to join and has not asked for yet (-1: none).
var _boss_offer: int = -1
## The step's delta, for the shop's clock (seconds it waits and walks).
var _delta: float = 0.0
## The wizard its errand is for (a new one starts it again).
var _hub_wizard: Actor = null


## `input` is the `PlayerInput` autoload and `flow` the `Flow` autoload. Takes the
## virtual device of `index` and fills that seat's frames (the `Frames` autoload); returns false
## if that slot is not free.
func join(index: int, bot_mode: Mode, input: Node, flow: Node) -> bool:
	player = index
	mode = bot_mode
	_input = input
	use_flow(flow)
	_wanted.seat = index
	_wanted.clear()
	if int(_input.call("add_virtual_device", player)) == int(_input.get("NO_DEVICE")):
		return false
	_frames = _input.get_tree().root.get_node_or_null("Frames")
	use_events(EventBus.of(_input.get_tree().root))
	if _frames != null:
		_frames.call("set_source", player, self)
	return true


## Read the biome, its rooms and its doors from `flow` (the `Flow` autoload, as `join` does; a
## stand-in with `biome`, `life` and `gates` in the travel tests).
func use_flow(flow: Node) -> void:
	_flow = flow


## Press and release `back` (B) once: in play it opens the builder.
func tap_back() -> void:
	tap(&"back")


## Build a random staff into staff 3, slot by slot. The cards are chosen from the wizard's bag
## with `build_seed`. Returns false when the bot has no wizard or the bag has no carrier. True
## means the requests were sent; check the wizard's `caster.cards_of(BUILD_STAFF)`.
func build_random(build_seed: int) -> bool:
	var root: Node = _flow.get_tree().root
	var events: EventBus = EventBus.of(root)
	var spells: Node = root.get_node_or_null("Spells")
	var wizard := _flow.call("get_wizard", player) as Actor
	if events == null or spells == null or wizard == null or wizard.caster == null:
		return false
	# One entry a copy in the wizard's card bag (items I3: cards are counted), so the bot never asks
	# for more copies than it holds.
	var bag: Array[StringName] = _copies(wizard)
	var fuzzer := FuzzerScript.new(bag, func(id: StringName) -> StringName: return spells.call("component_kind", id))
	if not fuzzer.can_build():
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = build_seed
	var slots: int = wizard.caster.slot_count()
	var cards: Array[StringName] = fuzzer.random_cards(rng, mini(BUILD_CARDS, slots))
	built_cards.clear()
	var left: Array[StringName] = bag.duplicate()
	for slot in slots:
		var card: StringName = cards[slot] if slot < cards.size() else &""
		# A card drawn more often than the bag holds it stays out (the slot empty).
		if card != &"" and not left.has(card):
			card = &""
		left.erase(card)
		built_cards.append(card)
		events.emit_signal("staff_change_requested", player, BUILD_STAFF, slot, built_cards[slot], wizard.key(), 1)
		requests_sent += 1
	return true


## Build the starting build drawn for its seat in a team of `team` fighting bots (`draw`, then
## `send_build`). Returns false when the bot has no wizard or no run's dice.
func build_drawn(team: int) -> bool:
	return draw(team) and send_build()


## Draw the starting build for its seat in a team of `team` fighting bots (bot_builds.gd, `pick`:
## from the dice of the run under way, the hub's or a run's, so the same seed draws the same build)
## into `build`. False with no run's dice.
func draw(team: int) -> bool:
	var tick: Node = _flow.get_tree().root.get_node_or_null("Tick")
	var sim: Sim = tick.get(&"sim") as Sim if tick != null else null
	if sim == null:
		return false
	build = BuildsScript.pick(sim, player, team)
	return true


## Set `build` on the wizard's staffs, hand by hand (the staff on each hand by its number), each as
## one `staff_cards_requested`, as the builder sends it. A hand past the build's list keeps its
## cards. The cards come from the wizard's bag (a run stocked with `BuildsScript.bag()`); one it
## lacks is refused (`build_refused`), as a person's would be. Returns false when the bot has no
## build or no wizard, or a hand of the build holds no staff.
func send_build() -> bool:
	var events: EventBus = EventBus.of(_flow.get_tree().root)
	var wizard := _flow.call("get_wizard", player) as Actor
	if build.is_empty() or events == null or wizard == null or wizard.caster == null or wizard.inventory == null:
		return false
	var hands: PackedInt32Array = wizard.inventory.hands()
	var all_set: bool = true
	for hand in BuildsScript.hands_of(build):
		var number: int = hands[hand] if hand < hands.size() else Inventory.NO_STAFF
		if number == Inventory.NO_STAFF:
			all_set = false
			continue
		events.emit_signal("staff_cards_requested", player, number, BuildsScript.cards_of(build, hand), wizard.key(), PackedInt32Array())
		requests_sent += 1
	return all_set


## True when `wizard`'s staffs hold the cards of its last build, hand by hand (each staff's slots
## past the build's cards empty), and a premade staff in the build is on a hand.
func holds_build(wizard: Actor) -> bool:
	if build.is_empty() or wizard == null or wizard.inventory == null:
		return false
	var premade: StaffItem = BuildsScript.premade_of(build)
	if premade != null and not HubScript.holds_premade(wizard, premade):
		return false
	var hands: PackedInt32Array = wizard.inventory.hands()
	for hand in BuildsScript.hands_of(build):
		if hand >= hands.size() or hands[hand] == Inventory.NO_STAFF:
			return false
		var want: Array[StringName] = BuildsScript.cards_of(build, hand)
		var has: Array[StringName] = wizard.inventory.cards_of(hands[hand])
		for slot in has.size():
			if has[slot] != (want[slot] if slot < want.size() else &""):
				return false
		if has.size() < want.size():
			return false
	return true


## True when `wizard` holds starter build `id`'s staffs on their hands (`&""`: the default, the set's
## first, `StarterBuild.all_of`; run loop RL8: a run from the hub's stone takes each seat's Armory build,
## its pick or else the default, never what the bot built or took in the hub).
func holds_starter(wizard: Actor, id: StringName = &"") -> bool:
	if wizard == null or wizard.caster == null or _flow == null:
		return false
	var all: Array[StarterBuild] = StarterBuild.all_of(_flow.get_tree().root.get_node_or_null("Registry"))
	var wanted: StarterBuild = null
	for starter: StarterBuild in all:
		if starter.id == id or (id == &"" and wanted == null):
			wanted = starter
	if wanted == null:
		return false
	for at in wanted.staffs.size():
		var want: Array[StringName] = wanted.staffs[at].cards
		if not wizard.caster.holds(at) or wizard.caster.cards_of(at).slice(0, want.size()) != want:
			return false
	return true


## Play the hub before a run (`bot_hub.gd`): pick the starter build `pick` at the Armory (`&""`: none,
## the run takes the default), draw a build for a team of `team` fighting bots and set it there (0:
## none, as an idler or a playtest's `--plain`), and start the run from the stone when `starter`. Call
## it before the hub starts; each new wizard in the hub does it again.
func plan_hub(team: int, starter: bool, pick: StringName = &"") -> void:
	hub = new_errand()
	hub.stands = _stands
	hub.pick = pick
	_hub_team = team
	_starter = starter
	_hub_pick = pick
	_hub_wizard = null


## A hub errand of this kind of player.
func new_errand() -> HubScript:
	return HubScript.new()


## Press and release `action` once on its virtual device, as a gamepad's button.
func tap(action: StringName) -> void:
	_input.call("send_virtual", player, action, 1.0)
	_input.call("send_virtual", player, action, 0.0)


## One step of the hub's errand for `wizard`: the walk, a tap, a request, the build when its turn
## comes.
func _step_hub(wizard: Actor) -> void:
	_release()
	if wizard != _hub_wizard:
		_hub_wizard = wizard
		hub.reset()
		hub.pick = _hub_pick
		build = {}
		if _hub_team > 0:
			draw(_hub_team)
	if hub.stage == HubScript.Stage.BUILD:
		if not build.is_empty():
			send_build()
		hub.built()
	_wanted.set_move(hub.step(player, wizard, build, _starter, _flow))
	if hub.tap != &"":
		tap(hub.tap)
	if hub.command != &"" and _events != null:
		# The armory hint's A: the command the HUD sends there (the frames service puts it in the frame).
		_events.emit_signal(hub.command, player, hub.pick)
	if hub.ask != HubScript.Ask.NONE:
		_send_ask(wizard)


## Send the request the hub's errand asks for (`HubScript.Ask`), as the HUD sends it for a person:
## the cheat code as the CheatCode widget does, a staff onto its free hand as the inventory menu does.
func _send_ask(wizard: Actor) -> void:
	var events: EventBus = EventBus.of(_flow.get_tree().root)
	if events == null:
		return
	match hub.ask:
		HubScript.Ask.CODE:
			events.emit_signal("all_cards_requested", player)
		HubScript.Ask.HAND:
			events.emit_signal("staff_hand_requested", player, hub.ask_staff, wizard.inventory.free_hand(), wizard.key())


## The wizard's card bag, one entry a copy.
static func _copies(wizard: Actor) -> Array[StringName]:
	var out: Array[StringName] = []
	if wizard.inventory == null:
		return out
	for stack: ItemStack in wizard.inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		for _copy in stack.count:
			out.append(stack.id)
	return out


## Open the builder as a person does: one press of `back` (B).
func open_builder() -> void:
	tap_back()


## Let go of everything the bot holds, stop filling its seat's frames and free the slot.
func leave() -> void:
	_release()
	if _frames != null and _frames.call("source_of", player) == self:
		_frames.call("set_source", player, null)
	_input.call("leave", player)
	if _events != null:
		ViewLater.unhear(_events.boss_intro_opened, _on_intro_opened)
		ViewLater.unhear(_events.boss_intro_paged, _on_intro_paged)
		ViewLater.unhear(_events.boss_intro_closed, _on_intro_closed)
		ViewLater.unhear(_events.boss_join_offered, _on_boss_join_offered)
	_intro_open = false
	_intro_ticks = 0
	_boss_offer = -1


## The frames service asks for this tick's frame: the brain thinks for the wizard and the frame
## says what it wants. An idler wants nothing.
func fill_frame(frame: InputFrame, delta: float) -> void:
	step(delta)
	frame.move = _wanted.move
	frame.aim = _wanted.aim
	frame.held_bits = _wanted.held_bits
	frame.pressed_bits = _wanted.pressed_bits
	_wanted.pressed_bits = 0
	if mode == Mode.FIGHTER:
		pick_reward()
		_join_boss()
		_close_menus()
	_read_intro()


## While a boss's intro is open, the next page asked for once the bot has read this one
## (INTRO_PAGE_TICKS): its own command, `boss_intro_next_requested`, as the HUD sends it for a person's
## A. Only for a seat its machine speaks for (`Frames.screen_seats`: a bot's on a machine with no
## device playing, the menu's Benchmark), so a run of bots alone never stands at an intro, and in a
## person's run the person reads it.
func _read_intro() -> void:
	if not _intro_open or _events == null or _frames == null or int(_frames.call(&"screen_seats")) & (1 << player) == 0:
		_intro_ticks = 0
		return
	_intro_ticks += 1
	if _intro_ticks >= INTRO_PAGE_TICKS:
		_intro_ticks = 0
		_events.boss_intro_next_requested.emit(player, _intro_page)


## While its seat is offered to join a boss's fight whose gate opened without it (`boss_join_offered`,
## the HUD's prompt), a fighter takes it, once an offer, as a person's take does (`boss_join_requested`).
func _join_boss() -> void:
	if _boss_offer < 0 or _events == null:
		return
	_boss_offer = -1
	_events.boss_join_requested.emit(player)


func _on_boss_join_offered(seat: int, room: int, _seconds: float) -> void:
	if seat == player:
		_boss_offer = room


## A fighter in play (its hub errand over) never stands in a menu it did not open for an offer
## (`pick_reward` handles those): with
## one holding its seat (the frames service then drops its walk and its casts), it presses `back`
## every MENU_RETRY ticks, as a person closes a menu that came up under them.
func _close_menus() -> void:
	_menu_ticks += 1
	if (hub != null and hub.stage != HubScript.Stage.DONE) or not _waiting.is_empty() or _input == null or not bool(_input.call("is_captured", player)):
		_menu_ticks = 0
		return
	if _menu_ticks >= MENU_RETRY:
		_menu_ticks = 0
		tap_back()


## Hear the offers waiting from `events` (the `Events` autoload, as `join` does; a test's bus).
func use_events(events: EventBus) -> void:
	_events = events
	shop.use_events(player, events)
	if events != null and not events.is_connected(&"rewards_waiting_changed", _on_rewards_waiting_changed):
		events.connect(&"rewards_waiting_changed", _on_rewards_waiting_changed)
		events.connect(&"armory_shown", _on_armory_shown)
		events.connect(&"armory_near_changed", _on_armory_near_changed)
		events.connect(&"starter_picked", _on_starter_picked)
	if events != null:
		# Outside the guard: `leave` lets these go, and a bot that joins again hears them again.
		ViewLater.hear(events.boss_intro_opened, _on_intro_opened)
		ViewLater.hear(events.boss_intro_paged, _on_intro_paged)
		ViewLater.hear(events.boss_intro_closed, _on_intro_closed)
		ViewLater.hear(events.boss_join_offered, _on_boss_join_offered)


func _on_intro_opened(_actor: int, _boss_name: String, _lore: String, _intro: BossIntro, page: int, _fresh: bool) -> void:
	_intro_open = true
	_intro_page = page
	_intro_ticks = 0


func _on_intro_paged(page: int) -> void:
	_intro_page = page
	_intro_ticks = 0


func _on_intro_closed(_actor: int) -> void:
	_intro_open = false
	_intro_ticks = 0


func _on_armory_shown(places: PackedVector2Array, builds: Array[StringName]) -> void:
	_stands.clear()
	for at in mini(places.size(), builds.size()):
		_stands[builds[at]] = places[at]


func _on_armory_near_changed(seat: int, near: StringName, _at: Vector2) -> void:
	if hub != null and seat == player:
		hub.near_stand = near


func _on_starter_picked(seat: int, picked: StringName) -> void:
	if hub != null and seat == player:
		hub.picked = picked


func _on_rewards_waiting_changed(seat: int, offers: Array[Dictionary]) -> void:
	if seat != player:
		return
	# A chest across a gap (docs/milestones/across-the-void.md) is none of its until the bridge is up.
	var reached: Array[Dictionary] = []
	reached.assign(offers.filter(func(offer: Dictionary) -> bool: return not bool(offer.get("across", false))))
	if reached.size() != _waiting.size():
		# Taken or a new one: whatever was given up may fit now (a bag freed).
		_given_up.clear()
	_waiting = reached


## Forget what it asked (a new wizard: a new run numbers its offers afresh).
func _forget_rewards() -> void:
	_asked_offer = -1
	_asked_choice = -1
	_given_up.clear()


## Ask for a pick of the oldest offer waiting for its seat that it has not given up on
## (`reward_pick_requested` on the bus, as the reward menu's A: the frames service puts it in the
## seat's frame): its first choice, or, the same offer still waiting after that ask (a refusal), the
## next; past its last choice the offer is given up and the next one is asked. With nothing left to
## ask while a menu holds its seat, a `back` closes it. Nothing with none waiting.
func pick_reward() -> void:
	if _events == null:
		return
	for offer: Dictionary in _waiting:
		var number: int = int(offer["offer"])
		if _given_up.has(number):
			continue
		var tried: int = _asked_choice + 1 if number == _asked_offer else 0
		var order: PackedInt32Array = order_of(offer["choices"] as Array)
		if tried >= order.size():
			_given_up.append(number)
			continue
		_asked_offer = number
		_asked_choice = tried
		_events.emit_signal("reward_pick_requested", player, number, order[tried])
		return
	if not _waiting.is_empty() and _input != null and bool(_input.call("is_captured", player)):
		tap_back()


## The order this bot asks for an offer's `choices` in.
func order_of(choices: Array) -> PackedInt32Array:
	return choice_order(choices, dust_first)


## The order a bot asks for an offer's `choices` (each a choice's view, its `kind`): as offered, or with
## `dust_first` a pile of Runedust (`MetaRules.PILE_KIND`) before the rest.
static func choice_order(choices: Array, piles_first: bool) -> PackedInt32Array:
	var order := PackedInt32Array()
	if piles_first:
		for at in choices.size():
			if (choices[at] as Dictionary).get("kind", &"") == MetaRules.PILE_KIND:
				order.append(at)
	for at in choices.size():
		if not order.has(at):
			order.append(at)
	return order


## One step: the brain thinks for the wizard and the bot wants what it wants (`send`). An idler
## does nothing. The frames service calls it each tick (`fill_frame`).
func step(delta: float) -> void:
	var wizard := _flow.call("get_wizard", player) as Actor
	if hub != null:
		if _flow.get(&"mode") != _flow.get(&"MODE_HUB"):
			if _hub_wizard != null:
				hub.left_hub()
		elif hub.stage != HubScript.Stage.DONE:
			if wizard != null and not wizard.is_down():
				_step_hub(wizard)
			return
	if mode == Mode.IDLER:
		return
	if wizard != null and _flow.get("world") != null and wizard.is_downed():
		# Downed (not falling or spawning in): it crawls.
		_release()
		_wanted.set_move(crawl_way(wizard))
		return
	if wizard == null or _flow.get("world") == null or wizard.is_down() or wizard.caster == null:
		_release()
		return
	if brain.actor != wizard:
		# A new wizard (a new run): a fresh brain for it.
		intent.clear()
		brain.setup(wizard, profile, brain_seed + player)
		brain.board = _board
		_board.clear()
		_board_slots.fill(-1)
		_forget_rewards()
		shop.reset()
	_report_mates(wizard, delta)
	intent.begin_step()
	brain.think(delta, intent)
	# A revive under way (the brain's `revive` behaviour) goes first: it would walk off its teammate.
	# Out of a fight a shopping errand comes before the travel on (`shop_way`).
	var way: Vector2 = Vector2.ZERO
	var far: int = _downed_place(wizard)
	if far != RoomGrid.NO_PLACE:
		# Whatever its brain does this step: a boss circling the one downed had it drop the revive and take
		# it up again in turn, and the bot stood between two goals (found 2026-12-24).
		way = travel(wizard, far)
	elif not brain.behaviour is ReviveScript:
		_delta = delta
		way = shop_way(wizard)
		if way == Vector2.INF:
			way = travel(wizard)
		elif way == Vector2.ZERO:
			# At its errand's spot: it stands there.
			intent.move = Vector2.ZERO
	if way != Vector2.ZERO:
		intent.move = way
	var reach: float = INF
	if brain.target != null:
		reach = (brain.target.global_position + _offset_of(brain.target)).distance_to(wizard.global_position + wizard.body_offset)
	var fire_aim: Vector2 = intent.aim if intent.aim != Vector2.ZERO else wizard.aim
	var blocker: Vector2 = mate_blocking(wizard, fire_aim, reach)
	if blocker.is_finite():
		# Its spells hurt teammates too (everything hurts everything): it holds fire rather than shoot
		# through one, as a person does; a cast that moves it (a dodge's dash) still goes.
		intent.pressed_bits = held_fire(intent.pressed_bits)
		intent.held_bits = held_fire(intent.held_bits)
		if intent.move == Vector2.ZERO and brain.plan_staff >= 0 and not brain.behaviour is ReviveScript:
			# Standing to cast with its shot held, it steps out of the line, as a person does (found
			# 2026-12-15: four bots bunched round a run's last foe each held fire for another and stood
			# there for the whole run).
			intent.move = step_aside(wizard, fire_aim, blocker)
	var heal_aim: Vector2 = intent.aim if intent.aim != Vector2.ZERO else wizard.aim
	if heal_aim == Vector2.ZERO or foe_in_line(wizard, heal_aim, heal_reach()):
		# A heal heals whatever it hits, friend or foe: never one along a line a foe stands near, nor
		# with a foe pressed against it.
		intent.pressed_bits = held_heal(intent.pressed_bits)
		intent.held_bits = held_heal(intent.held_bits)
	intent.pressed_bits = held_moves(intent.pressed_bits, intent)
	send(intent)


## Its board hears how each standing teammate is (its own reports are its brain's) and moves on
## by `delta`.
func _report_mates(wizard: Actor, delta: float) -> void:
	_board.step(delta)
	for seat in 4:
		var mate := _flow.call("get_wizard", seat) as Actor
		if seat == player or mate == null or not mate.is_inside_tree() or mate.is_down():
			continue
		_board_slots[seat] = _board.report(wizard.team(), mate.id, mate.global_position, AIBrain.health_of(mate), _board_slots[seat])


## True when a standing teammate's body stands in `wizard`'s line of fire along `aim`, nearer than
## `reach` (its target's distance, body to body; INF: any): within MATE_CLEAR of the line, in front of it. Before
## 2026-11-20 the bots shot through each other, and their bolts did more harm to teammates than the
## enemies did (the losing seeds of the sweep, tests/README.md, `bots/`).
func mate_in_line(wizard: Actor, aim: Vector2, reach: float) -> bool:
	return mate_blocking(wizard, aim, reach).is_finite()


## The body (its hurt circle's middle) of the nearest standing teammate in `wizard`'s line of fire
## along `aim`, nearer than `reach` (`mate_in_line`), or INF with none.
func mate_blocking(wizard: Actor, aim: Vector2, reach: float) -> Vector2:
	if aim == Vector2.ZERO:
		return Vector2.INF
	var way: Vector2 = aim.normalized()
	var from: Vector2 = wizard.global_position + wizard.body_offset
	var nearest: Vector2 = Vector2.INF
	for seat in 4:
		if seat == player:
			continue
		var mate := _flow.call("get_wizard", seat) as Actor
		if mate == null or not mate.is_inside_tree() or mate.is_down():
			continue
		var body: Vector2 = mate.global_position + mate.body_offset
		if _near_line(from, way, body, reach, MATE_CLEAR) and (not nearest.is_finite() or from.distance_squared_to(body) < from.distance_squared_to(nearest)):
			nearest = body
	return nearest


## The way out of its line of fire along `aim` when a teammate's body at `blocker` stands in it: square
## to the line, to the side away from that teammate (one straight on the line: by which stands first
## along it, so two bots face to face part two ways), unit length. Never while it stands to revive.
func step_aside(wizard: Actor, aim: Vector2, blocker: Vector2) -> Vector2:
	var way: Vector2 = aim.normalized()
	var side: float = way.cross(blocker - (wizard.global_position + wizard.body_offset))
	# Square to the line, away from a teammate on the side a positive cross names.
	var away: Vector2 = Vector2(way.y, -way.x)
	if absf(side) < 0.5:
		# Straight on the line: the side the world's (down, or right on a line straight down), and which
		# of the two stands first along the line, so two bots face to face part two ways whatever their
		# seats (on one spot: by its seat's parity).
		if away.y < 0.0 or (away.y == 0.0 and away.x < 0.0):
			away = -away
		var along: float = Vector2(-away.y, away.x).dot(blocker - (wizard.global_position + wizard.body_offset))
		if absf(along) < 0.5:
			return away if player % 2 == 0 else -away
		return away if along > 0.0 else -away
	return away if side > 0.0 else -away


## True when a foe's body (an open actor of another team than `wizard`'s, standing, dying or
## spawning in) stands within FOE_CLEAR of `wizard`'s line of fire along `aim`, ahead of it and
## nearer than `reach` (INF: any; 0: none, false), or within FOE_CLOSE of it any way round (`aim`
## ZERO: only that). A heal held for
## one never lands on a foe. A prop (the world's team) counts too: a heal is wasted on one.
func foe_in_line(wizard: Actor, aim: Vector2, reach: float) -> bool:
	if reach <= 0.0:
		return false
	var table := _flow.get_node_or_null(^"/root/Actors") as ActorsScript
	if table == null:
		return false
	var way: Vector2 = aim.normalized()
	var from: Vector2 = wizard.global_position + wizard.body_offset
	if _ids.size() < ActorsScript.ACTORS:
		_ids.resize(ActorsScript.ACTORS)
	var count: int = table.open_ids(_ids)
	for at in count:
		var id: int = _ids[at]
		if table.team_of(id) == wizard.team():
			continue
		var foe := table.node_of(id) as Node2D
		if foe == null or not foe.is_inside_tree():
			continue
		var body: Vector2 = foe.global_position + _offset_of(foe)
		if from.distance_squared_to(body) < FOE_CLOSE * FOE_CLOSE:
			return true
		if way != Vector2.ZERO and _near_line(from, way, body, reach, FOE_CLEAR):
			return true
	return false


## True when `point` lies ahead of `from` along the unit `way`, no farther along it than `reach`,
## and within `clear` of the line.
static func _near_line(from: Vector2, way: Vector2, point: Vector2, reach: float, clear: float) -> bool:
	var rel: Vector2 = point - from
	var ahead: float = rel.dot(way)
	return ahead > 0.0 and ahead <= reach and absf(rel.cross(way)) < clear


## The farthest a ready heal of its staffs flies (its next cast's reach, as the brain last read
## them, `AIBrain.senses`, and a little more), or 0 with none that heals.
func heal_reach() -> float:
	var most: float = 0.0
	for at in brain.staff_count:
		var sense: CastSense = brain.senses[at]
		if sense != null and not sense.empty and sense.heals:
			most = maxf(most, maxf(sense.reach, sense.close_reach) + FOE_CLEAR)
	return most


## `bits` (a staff a bit) less the staffs whose next cast heals: what it may still press with a foe
## near its line of fire.
func held_heal(bits: int) -> int:
	for at in brain.staff_count:
		var sense: CastSense = brain.senses[at]
		if sense != null and not sense.empty and sense.heals:
			bits &= ~(1 << at)
	return bits


## `bits` (a staff a bit) less the staffs whose next cast hurts and does not move the caster (as the
## brain last read them, `AIBrain.senses`): what it may still press with a teammate in its line.
func held_fire(bits: int) -> int:
	for at in brain.staff_count:
		var sense: CastSense = brain.senses[at]
		if sense != null and not sense.empty and sense.harms() and not sense.moves_caster:
			bits &= ~(1 << at)
	return bits


## `bits` (a staff a bit) less the staffs whose next cast would move the caster to end over a hole or in
## a hazard along the way it truly goes: the brain asked it (`AIBrain.move_ends_well`) of the way it
## wanted, which the bot's own route may have changed since.
func held_moves(bits: int, wanted: ActorIntent) -> int:
	var way: Vector2 = wanted.move
	if way == Vector2.ZERO:
		way = wanted.aim
	for at in brain.staff_count:
		if bits & (1 << at) and not brain.move_ends_well(at, way):
			bits &= ~(1 << at)
	return bits


## A body's hurt circle's middle from its feet (its `body_offset`; ZERO for a body that is no actor).
static func _offset_of(body: Node2D) -> Vector2:
	var as_actor := body as Actor
	return as_actor.body_offset if as_actor != null else Vector2.ZERO


## Want `wanted` in the next frame: the walk (as a stick's: rounded to the move keys' eight
## ways it lost every slant under 20 degrees, and a bot stood at a wall's corner for good), the aim
## (ZERO keeps it, and the wizard aims where it walks), a press per pressed staff and the button
## held per held staff. A press waits for the frame, so none is lost.
func send(wanted: ActorIntent) -> void:
	_wanted.set_move(wanted.move)
	_wanted.set_aim(wanted.aim)
	_wanted.held_bits = wanted.held_bits
	_wanted.pressed_bits |= wanted.pressed_bits


## The place (a room, or a bridge past them, as `Actor.room` says) of the nearest downed
## teammate, when going to it is no walk of the brain's: that one goes round what is near
## (`AIBrain.walk_round`), not through a world's rooms, and stood against a wall for minutes (found
## 2026-12-24). NO_PLACE when the brain's walk does: none is down, it is in this room or on a bridge from here, or a fight holds the
## wizard; in a chamber run, whose party is in one room; and when no open way leads there (it goes on with
## its own errands and fights meanwhile).
func _downed_place(wizard: Actor) -> int:
	var biome: BiomeWorld = _flow.get(&"biome") as BiomeWorld
	var life: RoomLife = _flow.get(&"life") as RoomLife
	var mate: Actor = brain.downed_mate()
	if mate == null or biome == null or life == null or biome.map == null or biome.map is ChamberMap:
		return RoomGrid.NO_PLACE
	var map: BiomeMap = biome.map
	var here: int = wizard.room
	var there: int = mate.room
	if there == here or there < 0 or there >= map.rooms() + map.bridges() or here < 0:
		return RoomGrid.NO_PLACE
	if here < map.rooms() and life.has(here, RoomLife.STARTED) and not life.has(here, RoomLife.CLEARED):
		return RoomGrid.NO_PLACE
	var bridge: int = there - map.rooms()
	if bridge >= 0 and (map.end_room(bridge, 0) == here or map.end_room(bridge, 1) == here):
		return RoomGrid.NO_PLACE
	_size_hops(map)
	if not _fill_hops_to(map, _flow.get(&"gates") as GatherDoors, _flow.get(&"locks") as LockDoors, wizard, there):
		return RoomGrid.NO_PLACE
	return there


## The way to walk to the nearest fight still to come (unit length), or, with `to` a place, to that room
## (a bridge: to the nearer room it joins); or ZERO: in a fight under way, with no biome,
## no open way to `to`, or nothing left to go to (`step`'s, and the travel tests').
func travel(wizard: Actor, to: int = RoomGrid.NO_PLACE) -> Vector2:
	var biome: BiomeWorld = _flow.get(&"biome") as BiomeWorld
	var life: RoomLife = _flow.get(&"life") as RoomLife
	var gates: GatherDoors = _flow.get(&"gates") as GatherDoors
	var locks: LockDoors = _flow.get(&"locks") as LockDoors
	if biome == null or life == null or biome.map == null or life.rooms() == 0:
		return Vector2.ZERO
	var map: BiomeMap = biome.map
	var here: int = wizard.room
	if here >= 0 and here < map.rooms() and life.has(here, RoomLife.STARTED) and not life.has(here, RoomLife.CLEARED):
		return _to_sleeper(wizard, biome, here)
	if map is ChamberMap:
		return _to_chamber_door(wizard, biome, gates, here)
	# The bridges from each room, and how far each room is from the nearest fight still to come.
	_size_hops(map)
	# While no fight is under way, a shop not visited and a Spellmerger where it could merge come first
	# (`bot_shop.gd`, `wants_visit`), each behind an open door only; with none, or none it can reach from
	# where it stands, the fights still to come.
	var under_way: bool = false
	for room in map.rooms():
		if life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED) and life.fights[room].has_enemies():
			under_way = true
			break
	if to != RoomGrid.NO_PLACE:
		if not _fill_hops_to(map, gates, locks, wizard, to):
			return Vector2.ZERO
	elif under_way or not _fill_hops(map, life, gates, locks, wizard, true):
		_fill_hops(map, life, gates, locks, wizard, false)
	var feet: Vector2 = wizard.global_position
	if biome.map != _route_map:
		# A new biome: its places are numbered afresh.
		_route_map = biome.map
		_route.reset()
	if here >= map.rooms():
		# On a bridge: on to the end nearer the goal.
		var bridge: int = here - map.rooms()
		if bridge >= map.bridges():
			return Vector2.ZERO
		var end: int = 0 if _hops_of(_hops, map.end_room(bridge, 0)) <= _hops_of(_hops, map.end_room(bridge, 1)) else 1
		var room: int = map.end_room(bridge, end)
		var over: Rect2 = biome.bridge_rect(bridge)
		if gates != null and not gates.is_open(room):
			# Its door is shut: it waits on the bridge, by the door.
			return _walk_to(wizard, over, here, biome.mouth_rect(bridge, end).get_center(), DOOR_REACH, _route_key(ROUTE_TO_DOOR, here, room), _landing(biome, bridge, end))
		return _walk_to(wizard, over.merge(_inside(biome.room_rect(room), over)), room, Vector2.ZERO, INF, _route_key(ROUTE_OFF_BRIDGE, here, room), _landing(biome, bridge, end))
	if here < 0 or _hops[here] < 0:
		return Vector2.ZERO
	if _hops[here] == 0:
		var middle: Vector2 = biome.room_rect(here).get_center()
		var reach: float = GOAL_REACH
		if gates != null and gates.portal_room == here and not _fights_left(map, life):
			# The last gate (open-world OW12), nothing left to fight: into its portal.
			middle = gates.portal_area.get_center()
			reach = PORTAL_REACH
		return _walk_to(wizard, biome.room_rect(here), here, middle, reach, _route_key(ROUTE_IN_ROOM, here, here), middle)
	# A pocket world's portal toward the goal (open-world OW13): into its entrance, or out by a way out.
	var portal: Vector2 = _portal_on(map, here, _flow.get(&"pockets") as PocketWorlds)
	if portal.is_finite():
		# Near it, straight onto its middle (the route's cells may end short of it), round a wall.
		if wizard.global_position.distance_to(portal) <= POCKET_NEAR:
			return _toward(wizard.projectiles, wizard.global_position, portal)
		return _walk_to(wizard, biome.room_rect(here), here, portal, POCKET_REACH, _route_key(ROUTE_IN_ROOM, here, here), portal)
	# The bridge out of this room toward the goal: along its walkway into the room at its far end.
	var joins: WorldJoins = _flow.get(&"world_joins") as WorldJoins
	for bridge in map.bridges():
		if joins != null and not joins.passable(bridge):
			continue
		for end in 2:
			if map.end_room(bridge, end) != here:
				continue
			var other: int = map.end_room(bridge, 1 - end)
			if _hops[other] < 0 or _hops[other] >= _hops[here]:
				continue
			var over: Rect2 = biome.bridge_rect(bridge)
			if gates != null and not gates.is_open(other):
				# A shut door (a gather door, the boss's gate): along the walkway to it, and wait there.
				return _walk_to(wizard, biome.room_rect(here).merge(over), map.rooms() + bridge, biome.mouth_rect(bridge, 1 - end).get_center(), DOOR_REACH, _route_key(ROUTE_TO_DOOR, here, bridge), _landing(biome, bridge, 1 - end))
			var area: Rect2 = biome.room_rect(here).merge(over).merge(_inside(biome.room_rect(other), over))
			return _walk_to(wizard, area, other, Vector2.ZERO, INF, _route_key(ROUTE_ON_BRIDGE, here, bridge), _landing(biome, bridge, 1 - end))
	return Vector2.ZERO


## In a chamber run, its room cleared or the Magician's he waits in: onto the door it votes for (`_door_wanted`), where it stands until
## the party goes; in the last room into the portal home. ZERO there, and in a room not cleared.
func _to_chamber_door(wizard: Actor, biome: BiomeWorld, gates: GatherDoors, here: int) -> Vector2:
	var votes: ChamberDoors = _flow.get(&"chamber_doors") as ChamberDoors
	if biome.map != _route_map:
		_route_map = biome.map
		_route.reset()
	var goal: Rect2 = Rect2()
	if gates.portal_room == here:
		goal = gates.portal_area
	elif votes != null and votes.room == here and _may_go_on(here) and not votes.doors_here().is_empty():
		goal = votes.zone_of(_door_wanted(votes))
	if not goal.has_area() or goal.grow(-DOOR_INSIDE).has_point(wizard.global_position):
		return Vector2.ZERO
	var middle: Vector2 = goal.get_center()
	if wizard.global_position.distance_to(middle) <= GOAL_REACH:
		return _toward(wizard.projectiles, wizard.global_position, middle)
	return _walk_to(wizard, biome.room_rect(here), here, middle, PORTAL_REACH, _route_key(ROUTE_IN_ROOM, here, ROUTE_ERRAND_TO - roundi(middle.x) * 4096 - roundi(middle.y)), middle)


## The door it votes for: the one the first other seat at a door is at (the party goes together), else
## one picked by its team's seed and the room, the same for every bot of the team.
func _door_wanted(votes: ChamberDoors) -> int:
	for seat in ActorsScript.SEATS:
		if seat != player and votes.at_door[seat] != ChamberDoors.NONE:
			return votes.at_door[seat]
	var doors: PackedInt32Array = votes.doors_here()
	return doors[posmod(hash(Vector2i(SEED, votes.room)), doors.size())]


## The way up to a boss that lies asleep in the wizard's room `here` until a player is near it
## (`BossEntrance`), as a player walks up to it; ZERO with none: a fight is its brain's.
func _to_sleeper(wizard: Actor, biome: BiomeWorld, here: int) -> Vector2:
	var entrances: BossEntrances = _flow.get(&"entrances") as BossEntrances
	if entrances == null:
		return Vector2.ZERO
	for body: Node in entrances.bodies:
		var boss := body as Actor if is_instance_valid(body) else null
		if boss != null and boss.spawn_waits and boss.room == here:
			return _walk_to(wizard, biome.room_rect(here), here, boss.place(), boss.data.entrance.near * SLEEPER_SHARE, _route_key(ROUTE_IN_ROOM, here, here), boss.place())
	return Vector2.ZERO


## True when the doors of the chamber `here` take a vote: it is cleared, or the Magician waits in it
## (a bot plays none of his tricks, and passes him by).
func _may_go_on(here: int) -> bool:
	return (_flow.get(&"life") as RoomLife).has(here, RoomLife.CLEARED) or (_flow.get(&"tricks") as TrickRooms).is_waiting(here)


## Fill `_hops` with how far each room is from the nearest goal, over open doors: with `shopping`, the
## special rooms its shopping wants (`bot_shop.gd`, `wants_visit`), else the fights still to come or
## under way (a room behind a shut door, the boss's gate, is one too: the bot walks to its door and
## waits there with the party; no way leads through it). A room still locked (`locks`: a key door, a
## secret rock, the mini boss's lair behind one) is neither a goal nor a way: a bot carries no key and
## breaks no rock, and its door never opens by waiting at it (found 2026-12-10: the four bots stood at
## a lair's hidden doorway until test_bot_growth.gd's time ran out). True when a goal can be reached
## from where `wizard` stands (a room, or either end of the bridge it stands on).
func _fill_hops(map: BiomeMap, life: RoomLife, gates: GatherDoors, locks: LockDoors, wizard: Actor, shopping: bool) -> bool:
	_hops.fill(-1)
	var tail: int = 0
	var merge_now: String = ""
	var coins: int = _coins() if shopping else 0
	# A door a teammate already waits at (on a bridge to a shut room still to fight): the party's door,
	# the bot's goal too, with the fights under way, so the party gathers at one door (a gather door, the
	# boss's gate, opens only with every standing wizard at it) even when a shopping detour left it
	# nearer another.
	var party_door: bool = false
	if not shopping and gates != null:
		_door_rooms.clear()
		for seat in ActorsScript.SEATS:
			var mate: Actor = _wizard_of(seat) if seat != player else null
			if mate == null or mate.is_down() or mate.room < map.rooms() or mate.room >= map.rooms() + map.bridges():
				continue
			for end in 2:
				var shut: int = map.end_room(mate.room - map.rooms(), end)
				if not gates.is_open(shut) and not life.has(shut, RoomLife.CLEARED) and life.fights[shut].has_enemies():
					_door_rooms.append(shut)
		party_door = not _door_rooms.is_empty()
	var passed: Gates = _flow.get(&"passed_gates") as Gates
	var pockets: PocketWorlds = _flow.get(&"pockets") as PocketWorlds
	# Inside an open pocket world with a room still to clear (open-world OW13): that pocket first, its
	# rooms the only goals, no shopping (the bots finish it and it closes behind them).
	var inside: int = _pocket_to_finish(map, pockets, life, wizard.room)
	if inside >= 0 and shopping:
		return false
	var held: int = _held_biomes(map, life) if gates != null and not shopping else 0
	if wizard.room >= 0 and wizard.room < map.rooms():
		_own_place = map.biome_of(wizard.room)
	for room in map.rooms():
		if (locks != null and not locks.is_open(room)) or _gate_shut(passed, room) or _pocket_shut(map, pockets, room):
			continue
		if held & (1 << map.biome_of(room)) != 0 and not gates.is_open(room):
			continue
		var goal: bool = false
		if inside >= 0:
			goal = map.pocket_of(room) == inside and not life.has(room, RoomLife.CLEARED)
		elif party_door:
			goal = _door_rooms.has(room) or (life.has(room, RoomLife.STARTED) and not life.has(room, RoomLife.CLEARED) and life.fights[room].has_enemies())
		elif not shopping:
			# A fight under way is a goal: a teammate who walked in first is fighting there (2026-11-19:
			# the others stood still once it was entered).
			goal = not life.has(room, RoomLife.CLEARED) and life.fights[room].has_enemies()
			if direct and goal and not life.has(room, RoomLife.STARTED):
				goal = _is_boss(room)
			# An open pocket world's every room not cleared yet (open-world OW13): its chest room too, so
			# the bots clear it all and it closes behind them.
			if not goal and not direct and map.pocket_of(room) >= 0:
				goal = not life.has(room, RoomLife.CLEARED)
		elif (not near_shops or map.biome_of(room) == _own_place) and (gates == null or gates.is_open(room)):
			var fill: StringName = shop.fill_of(map, room, _registry_node())
			if fill == RoomKind.FILL_MERGER and merge_now == "":
				merge_now = ShopScript.merge_key(wizard, coins)
			goal = fill != &"" and shop.wants_visit(room, fill, merge_now, coins)
		if goal:
			_hops[room] = 0
			_hops_queue[tail] = room
			tail += 1
	if tail == 0 and not shopping and gates != null and gates.portal_room >= 0 and gates.portal_room < map.rooms():
		# No fight left to go to and the portal home (a world's last gate, open-world OW12) open: it is
		# the goal, the run's end.
		_hops[gates.portal_room] = 0
		_hops_queue[tail] = gates.portal_room
		tail += 1
	return _spread_hops(map, gates, locks, wizard, tail)


## The rooms its travel last took for its goal (`_fill_hops`), for a playtest's log.
func goals() -> PackedInt32Array:
	var out := PackedInt32Array()
	for room in _hops.size():
		if _hops[room] == 0:
			out.append(room)
	return out


## The biomes (a bit each) with a teammate in a fight under way: no shut door there opens until it is over
## (a gather door and the boss's gate wait for every standing wizard of their biome, and the fight seals
## its own in), so none is a goal, and the bot goes to help instead. Found 2026-12-24: one bot stood at a
## challenge room's door for the rest of the run, the other alone in a fight it could not end.
func _held_biomes(map: BiomeMap, life: RoomLife) -> int:
	var held: int = 0
	for seat in ActorsScript.SEATS:
		var mate: Actor = _wizard_of(seat) if seat != player else null
		if mate != null and mate.room >= 0 and mate.room < map.rooms() and life.has(mate.room, RoomLife.STARTED) and not life.has(mate.room, RoomLife.CLEARED):
			held |= 1 << map.biome_of(mate.room)
	return held


## `_hops` and its queue as long as `map` has rooms, and each room's bridges (`_ways`) listed. The members themselves (a packed array copied to a
## local and resized would be a new one each step).
func _size_hops(map: BiomeMap) -> void:
	if _hops.size() != map.rooms():
		_hops.resize(map.rooms())
		_hops_queue.resize(map.rooms())
	if _ways_of == map and _ways.size() == map.bridges() * 2:
		return
	_ways_of = map
	_ways.clear()
	_ways_from.resize(map.rooms() + 1)
	for room in map.rooms():
		_ways_from[room] = _ways.size()
		for bridge in map.bridges():
			for end in 2:
				if map.end_room(bridge, end) == room:
					_ways.append(bridge * 2 + end)
	_ways_from[map.rooms()] = _ways.size()


## Fill `_hops` with how far each room is from the place `to` (a room, or the open rooms a bridge joins):
## as `_fill_hops`, with that its only goal. False when it is behind a shut door or no way leads to it.
func _fill_hops_to(map: BiomeMap, gates: GatherDoors, locks: LockDoors, wizard: Actor, to: int) -> bool:
	_hops.fill(-1)
	var tail: int = 0
	var passed: Gates = _flow.get(&"passed_gates") as Gates
	for end in (1 if to < map.rooms() else 2):
		var room: int = to if to < map.rooms() else map.end_room(to - map.rooms(), end)
		if not ((gates == null or gates.is_open(room)) and (locks == null or locks.is_open(room)) and not _gate_shut(passed, room)):
			continue
		if _hops[room] < 0:
			_hops[room] = 0
			_hops_queue[tail] = room
			tail += 1
	return _spread_hops(map, gates, locks, wizard, tail)


## Fill the rest of `_hops` out from the `tail` goals at the head of `_hops_queue`, over open ways only.
## True when a goal can be reached from where `wizard` stands (`_fill_hops`).
func _spread_hops(map: BiomeMap, gates: GatherDoors, locks: LockDoors, wizard: Actor, tail: int) -> bool:
	if tail == 0:
		return false
	var head: int = 0
	var passed: Gates = _flow.get(&"passed_gates") as Gates
	var pockets: PocketWorlds = _flow.get(&"pockets") as PocketWorlds
	var joins: WorldJoins = _flow.get(&"world_joins") as WorldJoins
	while head < tail:
		var room: int = _hops_queue[head]
		head += 1
		# A pocket world's portals are ways too (open-world OW13): its entrance from its host room into its
		# first room, and each room's way out back to the host room.
		tail = _link_pockets(map, pockets, room, tail)
		for at in range(_ways_from[room], _ways_from[room + 1]):
			# A join between biomes still sealed or hidden is no way (open-world OW11b).
			if joins != null and not joins.passable(_ways[at] / 2):
				continue
			var other: int = map.end_room(_ways[at] / 2, 1 - _ways[at] % 2)
			if _hops[other] < 0 and (gates == null or gates.is_open(other)) and (locks == null or locks.is_open(other)) and not _gate_shut(passed, other):
				_hops[other] = _hops[room] + 1
				_hops_queue[tail] = other
				tail += 1
	var here: int = wizard.room
	if here >= 0 and here < map.rooms():
		return _hops[here] >= 0
	var bridge: int = here - map.rooms()
	return bridge >= 0 and bridge < map.bridges() and (_hops[map.end_room(bridge, 0)] >= 0 or _hops[map.end_room(bridge, 1)] >= 0)


## True when room `room` is a boss's, as the world's own bosses say (`WorldBosses`).
func _is_boss(room: int) -> bool:
	var joins: WorldJoins = _flow.get(&"world_joins") as WorldJoins
	return joins != null and joins.bosses.is_boss(room)


## True while a fight the bot would go to is left (`_fill_hops`' goals without shopping; the direct
## way's: a boss standing): the open last gate waits until none is.
func _fights_left(map: BiomeMap, life: RoomLife) -> bool:
	var pockets: PocketWorlds = _flow.get(&"pockets") as PocketWorlds
	for room in map.rooms():
		if life.has(room, RoomLife.CLEARED) or not life.fights[room].has_enemies() or _pocket_shut(map, pockets, room):
			continue
		if not direct or life.has(room, RoomLife.STARTED) or _is_boss(room):
			return true
	return false


## True when room `room` is a pocket world's that is not open (open-world OW13): shut or closed for
## good, never a goal or a way.
static func _pocket_shut(map: BiomeMap, pockets: PocketWorlds, room: int) -> bool:
	var pocket: int = map.pocket_of(room)
	return pocket >= 0 and (pockets == null or not pockets.is_open(pocket))


## The open pocket place `room` is in (a room, or one of its own bridges) while it has a room still
## to clear (NONE otherwise).
static func _pocket_to_finish(map: BiomeMap, pockets: PocketWorlds, life: RoomLife, room: int) -> int:
	if room >= map.rooms() and room < map.rooms() + map.bridges():
		room = map.end_room(room - map.rooms(), 0)
	var pocket: int = map.pocket_of(room) if room >= 0 and room < map.rooms() else -1
	if pocket < 0 or pockets == null or not pockets.is_open(pocket):
		return -1
	var span: Vector2i = PocketWorlds.rooms_of(map, pocket)
	for at in range(span.x, span.y):
		if not life.has(at, RoomLife.CLEARED):
			return pocket
	return -1


## `_hops` past room `room` through the open pockets' portals (open-world OW13), from queue length
## `tail`: its host room one hop past a pocket's first room (walked into by the entrance), and every
## room of a pocket hosted in `room` one hop past it (each its way out). The queue's new length.
func _link_pockets(map: BiomeMap, pockets: PocketWorlds, room: int, tail: int) -> int:
	if pockets == null:
		return tail
	for pocket in pockets.pockets():
		var host: int = pockets.host_rooms[pocket]
		if not pockets.is_open(pocket) or host < 0:
			continue
		var span: Vector2i = PocketWorlds.rooms_of(map, pocket)
		if room == span.x and _hops[host] < 0:
			_hops[host] = _hops[room] + 1
			_hops_queue[tail] = host
			tail += 1
		elif room == host:
			for inside in range(span.x, span.y):
				if _hops[inside] < 0:
					_hops[inside] = _hops[room] + 1
					_hops_queue[tail] = inside
					tail += 1
	return tail


## Where the bot walks to take a pocket's portal from room `here` toward its goal (`_hops`), else INF:
## the entrance of an open pocket hosted here whose first room is nearer the goal; in a pocket's room
## whose host room is nearer, its way out (or, set down in it, a step aside first, to walk in anew).
func _portal_on(map: BiomeMap, here: int, pockets: PocketWorlds) -> Vector2:
	if pockets == null or here < 0 or here >= map.rooms():
		return Vector2.INF
	var inside: int = map.pocket_of(here)
	if inside >= 0 and pockets.is_open(inside):
		var host: int = pockets.host_rooms[inside]
		if host >= 0 and _hops[host] >= 0 and _hops[host] < _hops[here]:
			var way_out: int = pockets.pockets() + here - pockets.first_room
			var exit: Vector2 = pockets.portal_place(way_out)
			return exit + POCKET_ASIDE if pockets.standing_in[player] == way_out else exit
		return Vector2.INF
	for pocket in pockets.pockets():
		if not pockets.is_open(pocket) or pockets.host_rooms[pocket] != here:
			continue
		var first: int = PocketWorlds.rooms_of(map, pocket).x
		if _hops[first] >= 0 and _hops[first] < _hops[here]:
			return pockets.entries[pocket] + POCKET_ASIDE if pockets.standing_in[player] == pocket else pockets.entries[pocket]
	return Vector2.INF


## True when room `room` stands behind a gate not passed yet (open-world OW4 to OW6: a band across its
## way, a puzzle's seal): a bot neither goes there nor through it (it solves no gate).
static func _gate_shut(passed: Gates, room: int) -> bool:
	return passed != null and passed.gate_of(room) != &"" and not passed.is_passed(room)


## Out of a fight, the way to its shopping errand's spot in the room it stands in (`bot_shop.gd`;
## ZERO once there: it acts or stands), or Vector2.INF with none (its travel goes on). A special room
## it has nothing more to do in is marked visited here.
func shop_way(wizard: Actor) -> Vector2:
	var biome: BiomeWorld = _flow.get(&"biome") as BiomeWorld
	var life: RoomLife = _flow.get(&"life") as RoomLife
	if biome == null or life == null or biome.map == null or wizard.projectiles == null:
		return Vector2.INF
	var here: int = wizard.room
	if here < 0 or here >= biome.map.rooms() or (life.has(here, RoomLife.STARTED) and not life.has(here, RoomLife.CLEARED)):
		return Vector2.INF
	_others.clear()
	for seat in ActorsScript.SEATS:
		var other: Actor = _wizard_of(seat) if seat != player else null
		if other != null and not other.is_down():
			_others.append(other.global_position)
	var area: Rect2 = biome.room_rect(here)
	var point: Vector2 = shop.step(wizard, here, area, _others, _node(&"Items"), _node(&"Rewards"), _registry_node(), _delta)
	if point == Vector2.INF:
		var fill: StringName = shop.fill_of(biome.map, here, _registry_node())
		if fill != &"":
			var coins: int = _coins()
			shop.finish_visit(here, fill, ShopScript.merge_key(wizard, coins) if fill == RoomKind.FILL_MERGER else "", coins)
		return Vector2.INF
	# Its route's name: the room, and past every room (`to` below zero) the errand and its thing.
	var key: int = _route_key(ROUTE_IN_ROOM, here, ROUTE_ERRAND_TO - absi(hash([shop.errand, shop.target, roundi(point.x), roundi(point.y)])) % 1000003)
	var feet: Vector2 = wizard.global_position
	var left: float = feet.distance_to(point)
	if left <= ShopScript.REACH:
		return Vector2.ZERO
	# Near (anywhere in a cell of the route's goal), with nothing on the way: the last steps straight
	# at it, past the route's coarse cells.
	var reach: float = shop.route_reach()
	if left <= reach + RoomGrid.WALL_CELL and wizard.projectiles.line_clear(feet, point) and wizard.projectiles.grid().walk_clear(feet, point):
		return (point - feet).normalized()
	return _walk_to(wizard, area, here, point, reach, key, point)


## Seat `seat`'s wizard, read off its flow (null for none, or a stand-in flow with no wizards).
func _wizard_of(seat: int) -> Actor:
	return _flow.call("get_wizard", seat) as Actor if _flow.has_method(&"get_wizard") else null


## Its seat's coins (`Rewards.coins_of`, as its HUD shows them; 0 with no Rewards).
func _coins() -> int:
	var rewards: Node = _node(&"Rewards")
	return int(rewards.call(&"coins_of", player)) if rewards != null else 0


## The autoload `name` (Items, Rewards), found once; null with none (a test's stand-in flow).
func _node(name: StringName) -> Node:
	var cached: Node = _items if name == &"Items" else _rewards
	if cached == null or not is_instance_valid(cached):
		cached = _flow.get_node_or_null(NodePath("/root/" + String(name))) if _flow.is_inside_tree() else null
		if name == &"Items":
			_items = cached
		else:
			_rewards = cached
	return cached


func _registry_node() -> Node:
	if _registry == null or not is_instance_valid(_registry):
		_registry = _flow.get_node_or_null(^"/root/Registry") if _flow.is_inside_tree() else null
	return _registry


## The way for `wizard` to walk inside `area` to place `place` (within `reach` of `point`; INF:
## anywhere in it), down the route's field (`bot_route.gd`); where the field has no way (a shut
## door, the boss's gate: it waits there), toward `fallback` round the walls, as before routes.
func _walk_to(wizard: Actor, area: Rect2, place: int, point: Vector2, reach: float, key: int, fallback: Vector2) -> Vector2:
	var feet: Vector2 = wizard.global_position
	var way: Vector2 = _route.aim(wizard.projectiles, feet, area, place, point, reach, wizard.wall_radius(), key)
	if way != Vector2.ZERO or _route.has_way(feet):
		return way
	return _toward(wizard.projectiles, feet, fallback)


## The part of room rectangle `room` within ROUTE_INTO of `bridge`'s rectangle: where a walk off
## the bridge into that room ends.
static func _inside(room: Rect2, bridge: Rect2) -> Rect2:
	return room.intersection(bridge.grow(ROUTE_INTO))


## A route's name: what it is for (ROUTE_*), the place it starts in and where it goes.
static func _route_key(kind: int, from: int, to: int) -> int:
	return kind + 4 * (from + 4096 * to)


static func _hops_of(hops: PackedInt32Array, room: int) -> int:
	return hops[room] if hops[room] >= 0 else 1 << 20


## A point LANDING inside the room at bridge `bridge`'s end `end`, in front of its mouth.
static func _landing(biome: BiomeWorld, bridge: int, end: int) -> Vector2:
	var mouth: Vector2 = biome.mouth_rect(bridge, end).get_center()
	var far: Vector2 = biome.mouth_rect(bridge, 1 - end).get_center()
	return mouth + (mouth - far).normalized() * LANDING


## The way from `feet` to `goal` over `projectiles`' grid, round a wall (a short look: `AISight.detour`).
static func _toward(projectiles: ProjectilesScript, feet: Vector2, goal: Vector2) -> Vector2:
	if feet.distance_to(goal) <= 1.0:
		return Vector2.ZERO
	return AISight.detour(projectiles, feet, goal, DETOUR_PROBE)


## The way a downed `wizard` crawls (unit length, or ZERO): toward the nearest standing teammate,
## round the walls, leaning aside from the enemies near it ahead (see the top of this file).
func crawl_way(wizard: Actor) -> Vector2:
	var feet: Vector2 = wizard.global_position
	var mate: Vector2 = Vector2.INF
	var best: float = INF
	for seat in 4:
		var other := _flow.call("get_wizard", seat) as Actor
		if seat == player or other == null or not other.is_inside_tree() or other.is_down():
			continue
		var gap: float = feet.distance_squared_to(other.global_position)
		if gap < best:
			best = gap
			mate = other.global_position
	if mate == Vector2.INF or best <= CRAWL_BESIDE * CRAWL_BESIDE:
		return Vector2.ZERO
	var way: Vector2 = _toward(wizard.projectiles, feet, mate)
	var table := _flow.get_node_or_null(^"/root/Actors") as ActorsScript
	if table == null:
		return way
	if _ids.size() < ActorsScript.ACTORS:
		_ids.resize(ActorsScript.ACTORS)
	var count: int = table.open_ids(_ids)
	var away: Vector2 = Vector2.ZERO
	for at in count:
		var id: int = _ids[at]
		if table.team_of(id) != ActorsScript.TEAM_ENEMIES:
			continue
		var foe := table.node_of(id) as Node2D
		if foe == null or not foe.is_inside_tree():
			continue
		var rel: Vector2 = foe.global_position - feet
		var near: float = rel.length()
		var ahead: float = rel.dot(way)
		if near >= CRAWL_SHY or ahead < 0.0:
			# Far, or behind it (crawling on is crawling away).
			continue
		# Aside from the foe ahead, never back: across the way, to the side away from it (the way's
		# left when it lies straight ahead).
		var side: Vector2 = rel - way * ahead
		var push: Vector2 = -side.normalized() if side.length() > 0.5 else way.orthogonal()
		away += push * (1.0 - near / CRAWL_SHY) * 2.0
	way += away
	return way.normalized() if way.length() > 0.001 else Vector2.ZERO


## The frame it wants next (read only; tests).
func wanted_frame() -> InputFrame:
	return _wanted


func _release() -> void:
	_wanted.clear()
	if brain.actor != null:
		brain.reset()
		brain.actor = null
