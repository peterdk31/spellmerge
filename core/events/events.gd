class_name EventBus
extends RefCounted
## The event bus: one object, one typed signal per event, held by the autoload "Events"
## (`events_host.gd`) and fetched with `EventBus.of(node)`.
##
## **The bus is no Node** (perf plan T4-11, docs/milestones/perf-t4-11-signals.md): the engine
## refuses `emit`, `connect`, `disconnect` and `is_connected` on a Node in the tree from any thread
## but the main one, and the tick is to run on its own; an object that is no Node may be signalled
## from any thread (and locks its listener list). Listeners are called in the order they connected,
## as a Node's are. A RefCounted lives while anything holds it: do not connect a lambda that
## captures the bus to the bus (a cycle that is never freed).
##
## Areas never call each other; they emit and connect here. Each event has exactly one
## sender, named in its comment. Two kinds of first argument (actors G3b,
## docs/milestones/M2-actors.md, "Events"):
##
## - `caster` (or `actor`): an actor id (`core/actors`), for what an actor does or has done to
##   it: spells, shots, hits, moves. A wizard and an enemy are named the same way; who it is
##   (its seat, team, colour) is the actor table's to say. NO_PLAYER (`Actors.NONE`) only where
##   no actor did it.
## - `player`: a seat (0-3), a human: HUD intent, devices, the builder, stats, downed and
##   revived, joined and left, and the casts the wizard announces for the HUD and Feel.

## Commands (online-ready N2, docs/milestones/online-ready.md): the HUD's `*_requested` events the
## simulation hears (`InputFrame.COMMAND_NAMES`: the builder's, the pause menu's,
## the hub's, the items', rewards and doors) apply at the start of the next tick, never in the middle of one. The
## HUD sends them as before; the bus hands each to `command_sink` (the frames service,
## core/sim/frames.gd, the autoload "Frames"), which puts it into its seat's next input frame and
## applies it with `apply_command` when that tick starts, so a replay (and later the network) gives
## the same command at the same tick. With no sink (a test's own bus) a command applies as it is
## sent. The simulation hears a command through `listen`, never by connecting to its signal (that
## would hear it as it is sent); the HUD and tests may still connect to see it sent. The requests
## that start a run (`play_requested`, `hub_requested`) are not commands: a
## replay's header says how its run started.
##
## "No actor" (`Actors.NONE`): the world, where no actor did it. Also "no seat".
const NO_PLAYER: int = -1
## The rooms of a world (connected biomes CB3, "Room events"): `room_entered`, `room_left`,
## `room_cleared`, `room_built` and `room_items_placed` name the room by number, a biome's by its
## place in the map (`BiomeMap`: 0 its start room; a bridge numbered after the rooms), the hub's
## FIRST_ROOM (its one room). FIRST_ROOM entered is a new world:
## what a listener keeps of the world (totems, revives, the camera, the ground's items) starts over
## then, and only then. ALL_ROOMS: every room of the world at once (`room_left` as the world goes).
const FIRST_ROOM: int = 0
## How fast a push on a body fades, in pixels a second each second (Combat's knockback, `body_washed`):
## one of speed v that is no longer given carries a body v * v / (2 * PUSH_FADE) pixels on.
const PUSH_FADE: float = 1200.0
## `item_picked_up`'s kind for a reward item's offer taken (not an `ItemKinds` kind: the reward item
## on the floor, gameplay/rewards).
const PICKUP_REWARD: StringName = &"reward"
## `reward_item_changed`'s tier for a reward item gone without being picked (lost with its world, or
## forgotten by a restore): its look goes quietly, with no burst open.
const GONE_QUIETLY: int = -1
## `shelf_changed`'s and `shelf_near_changed`'s view kind for a shop's reroll sign (not an item kind).
const SHELF_SIGN: StringName = &"shelf_sign"
const ALL_ROOMS: int = -1
## The kinds of number `damage_number_shown` tells (props W5): a hit, a heal, and a hit that took
## nothing (an invincible actor). Its sender and its listener both name them from here.
const NUMBER_HIT: StringName = &"hit"
const NUMBER_HEAL: StringName = &"heal"
const NUMBER_SPARED: StringName = &"spared"
## A hit that did more, or less, for the body being weak to its element or resisting it
## (docs/milestones/resistances.md).
const NUMBER_WEAK: StringName = &"weak"
const NUMBER_RESISTED: StringName = &"resisted"

# --- Player intent from the HUD (sender: hud) -------------------------------

## A run of rooms, at once, for `player`: the automated runs (the bots, the stress run), the tests and
## the online spike's Host/Join send it (the main menu's Play sends `hub_requested` since online-lobby
## L1). Heard by flow. A run's start, not a command.
signal play_requested(player: int)
## Sender: hud. `player` asked to put the card `card_id` into slot `slot` of their staff number `staff` (its number in the inventory, on a hand or in the bag: `owned_staff_changed`; items I3); `&""` empties the slot. Counted: the card comes out of the card bag, the one it replaces goes back. `body` is the key of the body the menu showed (`Actor.key`, from `inventory_announced`; items I8): a request for a body the seat no longer shows is refused, so a late one never changes another body's staff of that number. Heard by player, which applies it (staffs, docs/milestones/M2-staffs.md). `level`: the card's level (run loop RL6a; the copy taken is of that level; 1 for an emptied slot).
signal staff_change_requested(player: int, staff: int, slot: int, card_id: StringName, body: int, level: int)
## Sender: hud. `player` asked to set every slot of their staff number `staff` (as `staff_change_requested`'s) at once: `cards` holds the card ids by slot (`&""` for an empty slot), as many as the staff has slots or fewer (the rest are emptied). The radial builder sends it for a push-right insert, a take-out that closes the gap, an undo and a clear, so each is one change. `body` as `staff_change_requested`'s. `levels`: the cards' levels by slot (run loop RL6a; a slot past it at the first level). Heard by player.
signal staff_cards_requested(player: int, staff: int, cards: Array[StringName], body: int, levels: PackedInt32Array)
## Sender: hud. `player` asked, in the inventory (items I7), to put their staff number `staff` (as `staff_change_requested`'s) on hand `hand` (0-3: RB, RT, LB, LT): from the bag, the staff on that hand goes into the bag; from another hand, the two change places. `hand` -1 takes it off into the staff bag. `body` as `staff_change_requested`'s. A command: heard by player at the next tick's start, which applies it or says `inventory_refused`.
signal staff_hand_requested(player: int, staff: int, hand: int, body: int)
## Sender: hud. `player` asked, in the Equipment screen (the owner's "Equip + move cards" of 2026-12-21), to put their staff number `staff` on hand `hand` (0-3) as `staff_hand_requested` does, and to move the cards of the staff that was on that hand onto it (`CardMove.plan`: in their order, as many as fit; the rest and the cards it held go to the card bag); a staff from another hand changes places with it and the two trade their cards, each hand keeping its own (`CardMove.trade`). `body` as `staff_change_requested`'s. A command: heard by player at the next tick's start, which applies it (`Inventory.equip_moving_cards`) or says `inventory_refused`.
signal staff_equip_moving_requested(player: int, staff: int, hand: int, body: int)
## Sender: hud. `player` asked, in the inventory (items I7), to drop one thing on the ground: their staff number `staff` (as `staff_change_requested`'s; `bag` and `id` are then the staff bag's and its id), or with `staff` -1 one copy of `id` from the bag `bag` (one of `ItemKinds.BAGS`). A command: heard by player at the next tick's start; the inventory lets it go (`item_drop_requested`, which the Items area lays beside the body) or player says `inventory_refused`. `body` as `staff_change_requested`'s. `level`: a card's level (run loop RL6a: the copy dropped is of that level; 0 for any, `Inventory.ANY_LEVEL`, as for anything but a card).
signal bag_drop_requested(player: int, bag: StringName, id: StringName, staff: int, body: int, level: int)
## Sender: hud (the inventory, the owner's of 2026-11-19). A command: `player` drinks (uses) one `id`
## of `bag` (a potion), from the body its menu showed (`body`, `Actor.key`). Heard by player, which
## takes one and does what it does (`PotionBase`: through Combat, `health_gift_requested`), or
## refuses it (`inventory_refused`).
signal bag_use_requested(player: int, bag: StringName, id: StringName, body: int)
## Sender: hud (the reward menu, connected biomes CB10). `player` picked choice number `choice` of
## their reward offer number `offer` (`reward_rolled`'s; naming the offer, so a pick sent as another
## offer arrives never takes that one's). A command: heard by rewards at the next tick's start,
## which gives it (`reward_taken`) or keeps the offer unspent (no room in the bag, an offer gone).
signal reward_pick_requested(player: int, offer: int, choice: int)
## Sender: hud (the reward menu's X; the owner, 2026-11-19). `player` asked to spend a reward reroll
## (`RerollBase.REWARD`) on their reward offer number `offer`: every choice rolled again. A command:
## heard by rewards at the next tick's start, which rerolls it (`reward_rerolled`) or refuses it
## (`reward_reroll_refused`: none held).
signal reward_reroll_requested(player: int, offer: int)
## Sender: hud (A on the open Y map; the owner, 2026-11-19). `player` asked to teleport its own wizard
## to the biome's room `room`, picked on the map from the rooms it was told it may go to
## (`teleport_rooms_shown`). A command: heard by flow at the next tick's start, which teleports the
## wizard there alone (`wizard_teleported`) when it still may (the room cleared, the wizard standing
## and in no fight); else nothing happens.
signal map_teleport_requested(player: int, room: int)
## Sender: hud (the take button on the boss's invitation prompt; open-world OW12, decision 17).
## `player` takes the invitation of a biome's boss gate that opened without its wizard
## (`boss_join_offered`). A command: heard by flow at the next tick's start, which keeps it while the
## seat is offered (before the seal) and teleports its wizard into the boss's room once that room is
## laid round its spot (`wizard_teleported`); after the seal, or for a seat not offered, nothing happens.
signal boss_join_requested(player: int)
## Sender: hud (a command). Seat `player`, choosing its wizard as it joins a run that is going
## (`wizard_choice_told`), picks the one of seat `wizard`. Heard by flow; refused when it waits no more.
signal wizard_pick_requested(player: int, wizard: int)
## Sender: net (a command, a host's only). Wizard `wizard`, whose player's machine was lost, is kept for that player for
## `ticks` (at 60 a second): the others see it wait and cannot pick it. 0: it is free again, or its player is back.
## Heard by flow. `player`: a seat of the host's.
signal wizard_keep_requested(player: int, wizard: int, ticks: int)
## Sender: hud (a command). Seat `player` gave the run up in the pause menu, asked first (the owner, 2026-12-30: "It
## counts as a lost run, and you keep what you've earned for the hub, just like when you die"). Heard by flow: the
## party goes home, the run lost; refused out of a run and once it is won.
signal run_give_up_requested(player: int)
## Sender: hud (the large map's pick, the owner's of 2026-11-19 and 2026-12-08). The room seat
## `player` has picked on its large map to teleport to (`room`; -1: none, the map shut) and the room
## each d-pad arm would step the pick to (`ways`, in `InputManager.QUICK_ACTIONS`' order: up, right,
## down, left; -1 where an arm leads nowhere). For the view only. Heard by feel (the pick and its
## arrows drawn on that player's map).
signal map_pick_changed(player: int, room: int, ways: PackedInt32Array)
## Sender: hud (a tap of Y; the owner, 2026-12-08). Seat `player`'s large map opened (`open`) or
## closed: the map drawn in the middle of its own view, bigger, where it picks a room to teleport to.
## For the view only. Heard by feel (`party_map_view.gd`).
signal map_full_shown(player: int, open: bool)
## Sender: hud (the inventory menu's d-pad on an item; the owner, 2026-11-20). `player` asked to bind
## their quick-use slot `slot` (a d-pad arm: 0 up, 1 right, 2 down, 3 left) to `id` of `bag` (a usable
## item with a use: `ItemKinds.usable`): bound on another slot already, it moves (with none left too); bound there already (or `id`
## `&""`), the slot is let go. `body` as `staff_change_requested`'s. A command: heard by player at the
## next tick's start, which binds it (`quick_bound`) or says `inventory_refused`.
signal quick_bind_requested(player: int, slot: int, bag: StringName, id: StringName, body: int)
## Sender: hud (the inventory, staff-language L4). A command: `player` puts the sigil `id` from their
## sigils bag on their staff number `staff` (as `staff_change_requested`'s), from the body its menu
## showed (`body`, `Actor.key`). Heard by player at the next tick's start, which puts it on
## (`Inventory.put_sigil`) or says `inventory_refused` (no such sigil, three on it already, that one on it already).
signal sigil_put_requested(player: int, staff: int, id: StringName, body: int)
## Sender: hud (the inventory, staff-language L4). A command: `player` takes the sigil `id` off their
## staff number `staff` into the sigils bag, as `sigil_put_requested`. Heard by player
## (`Inventory.take_sigil`), which takes it off or says `inventory_refused`.
signal sigil_take_requested(player: int, staff: int, id: StringName, body: int)
## Sender: hud (the inventory's Relics, the owner's relic slots of 2026-12-07). A command: `player` wears
## one copy of the relic `id` from their relics bag in relic slot `slot` (-1: the first free one); what
## that slot wore goes back into the bag. `body` as `staff_change_requested`'s. Heard by player at the
## next tick's start (`Inventory.wear_relic`), which wears it (`relics_worn_changed`) or says
## `inventory_refused` (no such slot, none of it unworn, every slot full).
signal relic_wear_requested(player: int, slot: int, id: StringName, body: int)
## Sender: hud (as `relic_wear_requested`). A command: `player` takes the relic worn in relic slot
## `slot` off into the relics bag. Heard by player (`Inventory.take_off_relic`), or `inventory_refused`.
signal relic_off_requested(player: int, slot: int, body: int)
## Sender: hud (a d-pad arm pressed in play, the map shut; the owner, 2026-11-20). `player` uses one of
## the item bound to their quick-use slot `slot`. A command: heard by player at the next tick's start,
## which uses it as `bag_use_requested` does, or says `inventory_refused` (none left, down, not needed).
signal quick_use_requested(player: int, slot: int)
## Sender: feel (the held Y map, `party_map_view.gd`). Seat `player`'s map frame (screen pixels) and
## whether it is fully open (`open`); an empty `frame` as it shuts. Sent when either changes. View
## only: heard by hud (the map's legend under the frame).
signal map_frame_shown(player: int, frame: Rect2i, open: bool)
## Sender: feel (the large map, `party_map_view.gd`). Where seat `player`'s pick is outlined on its
## open large map (`box`, screen pixels: the outline's outer edge), once it is drawn whole; an empty
## `box` while there is none or it steps out. Sent when it changes. View only: heard by hud (the A
## "Teleport" tag beside the pick, `map_legend.gd`).
signal map_pick_shown(player: int, box: Rect2i)
## A player voted for door number `door`. Heard by flow.
signal door_vote_requested(player: int, door: int)
## Sender: hud. The "Max effects" slider in the pause menu (Settings) moved: how many effects
## (the glowing flares of casts, impacts, rings and dashes) may show at once. Heard by feel.
signal effect_slots_changed(slots: int)
## Sender: hud. The "Screen shake" switch in the pause menu (Settings) flipped, or the saved choice was loaded when the menu was bound. Heard by feel, which sets `shake_enabled`.
signal screen_shake_changed(enabled: bool)
## Sender: hud. The "Flashes" switch in the pause menu (Settings, beside screen shake; for
## photosensitivity) flipped, or the saved choice was loaded when the menu was bound. Heard by feel,
## which sets `flash_enabled` (loot's flashes, docs/milestones/run-loop.md, RL1).
signal screen_flash_changed(enabled: bool)
## Sender: hud. The "Split screen" setting in the pause menu (Settings, Interface) changed, or the saved choice was loaded when the menu was bound: how this machine's screen splits once its players part (`SplitScreenSetting` in core/settings: DYNAMIC, the Voronoi split, or EQUAL, equal panes). Heard by feel, which lays its split views out that way. The view's only: it changes nothing in the game.
signal split_screen_changed(mode: int)
## Sender: hud. The "Text size" setting in the pause menu (Settings, Interface; HUD redesign H1, the owner, 2026-12-07) changed, or the saved choice was loaded when the menu was bound: how large this machine draws the HUD's thin text (`TextSize` in core/settings: NORMAL or LARGE). Heard by core/display (`Display`), which sets every text role's size (`UiText.apply`). The view's only: it changes nothing in the game.
signal text_size_changed(size: int)
## Sender: hud. The "Frame rate" setting in the pause menu (Settings, Graphics; the owner, 2026-12-14) changed: the most frames this machine draws a second (`FrameCap` in core/settings: CAP_60, CAP_120 or DISPLAY). Heard by core/display (`Display`), which sets `Engine.max_fps` (the saved choice is applied as the game starts, `Display.take_saved_frame_cap`). The view's only: it changes nothing in the game.
signal frame_cap_changed(mode: int)
## Sender: hud. The web's "Picture enlarged by" setting in the pause menu (Settings, Graphics) changed: who makes the picture as large as the window (`PictureEnlarging` in core/settings: GAME, BROWSER; this machine's view only). core/display applies it.
signal picture_enlarging_changed(mode: int)
## Sender: feel. Where each seat's HUD sits on this machine's screen changed (the equal split's panes, the owner, 2026-11-20): by seat, a spot `quarter * 2 + inner` (quarter 0 top left, 1 top right, 2 bottom left, 3 bottom right; inner 1: the quarter's side toward the screen's middle line, 0: the screen's edge). Unsplit, each seat's is its own corner's (`seat * 2`). Heard by hud, which moves the seat's corner panel, builder, inventory and reward menu there by whole pixels. The view's only: nothing in the game hears it.
signal hud_corners_changed(corners: PackedInt32Array)
## Sender: hud. The "Damage numbers" switch in the pause menu (Settings) flipped, or the saved choice was loaded when the menu was bound (props W5). Heard by feel, which shows or hides every actor's damage numbers. The view's only: it changes nothing in the game.
signal damage_numbers_changed(on: bool)
## Sender: hud. The "Max shots" slider in the pause menu (Settings) moved, or a saved choice was loaded when the menu was bound: this machine's cap on live shots (`ShotCap` in core/settings). Heard by core/sim (the Tick), which keeps it for the next run (`SessionRules.machine()`, online-ready N11); a run playing changes only by `shot_cap_requested`.
signal projectile_cap_changed(cap: int)
## Sender: hud. `player` moved the "Max shots" slider while a run plays: the run's cap on live shots from the next tick on (a command, recorded with the tick; online-ready N11). Heard by core/sim (the Tick), which sets `sim.rules.shot_cap` and hands it to core/projectiles (`set_cap`: the shots in the air end).
signal shot_cap_requested(player: int, cap: int)
## Sender: hud. The "Particles" slider in the pause menu (Settings) moved, or a saved choice was loaded when the menu was bound: how many motes may be in the world at once (`MoteCap` in core/settings; 0 is off). Heard by feel, which remakes its mote ring (the motes in the air end).
signal mote_cap_changed(cap: int)
## Sender: hud. The "Particle amount" slider in the pause menu (Settings) moved, or a saved choice was loaded when the menu was bound: the share of its count every moment's motes are thrown at (`MoteDensity` in core/settings; 0 throws none). Heard by feel, which hands it to its mote ring.
signal mote_density_changed(density: float)
## Sender: hud. The "Floor marks" switch in the pause menu (Settings) flipped, or a saved choice was loaded when the menu was bound: whether the room keeps its floor marks (`FloorMarks` in core/settings). Heard by feel, which makes or frees its mark layer (the marks so far go).
signal floor_marks_changed(on: bool)
## Sender: hud. The "Enemy attack warnings" switch in the pause menu (Settings, Gameplay) flipped, or a saved choice was loaded when the menu was bound: whether the lanes of regular enemies' wind-ups are drawn (`TelegraphLanes` in core/settings). Heard by feel; the view's only.
signal enemy_telegraphs_changed(on: bool)
## Sender: hud. The "Boss attack warnings" switch (as `enemy_telegraphs_changed`) for bosses' and mini bosses' lanes.
signal boss_telegraphs_changed(on: bool)
## Sender: hud. The "Brighter dark halls" switch in the pause menu (Settings, Gameplay) flipped, or a saved choice was loaded when the menu was bound: whether a hall that starts black is drawn dim (`DarkHallsSetting` in core/settings). Heard by feel; the view's only.
signal dark_halls_dim_changed(on: bool)
## Sender: hud. The "Pause on big hits" switch in the pause menu (Settings, Gameplay; the owner, 2026-12-14) flipped, or a saved choice was loaded when the menu was bound: whether hits hold bodies and shots and a downed wizard or a boss's death stops the game (`HitStopSetting` in core/settings). Heard by core/sim (the frames service), which keeps it for the runs that start from now on (`SessionRules.machine().hit_stop`; the saved choice is read at the game's start too, `SessionRules.take_saved`); a run playing changes only by `hit_stop_requested`.
signal hit_stop_changed(on: bool)
## Sender: hud. `player` flipped the "Pause on big hits" switch while a run plays: the run's rule from the next tick on (`rule` 1 on, 0 off; a command, recorded with the tick, the host's seats' alone online, `InputFrame.HOST_ONLY`). Heard by core/sim (the Tick), which sets `sim.rules.hit_stop`.
signal hit_stop_requested(player: int, rule: int)
## Sender: hud (the loading screen). This machine has drawn the new world behind its loading screen
## (Feel's `view_settling_changed` false): one command for each seat it plays (`Frames.seats_here`),
## a command, recorded with the tick. Heard by flow (`ScreenWait`): the run's world, stopped from its
## start (`Sim.WORLD_SHOWN`, while the run's rule `screen_waits` is on), goes once any seat with a
## wizard has said so (the owner, 2026-12-15: "the run starts when the screen goes").
signal world_shown_requested(player: int)
## Sender: hud (a hub place's menu, meta progression MP6; docs/milestones/meta-progression.md, "The
## hub's places"). `player` acted on the row `row` of the hub place `place` (a purchase, a toggle, a
## perk set, an islet raised: each a row's own `apply`), with `arg` as the row reads it (0 for none).
## The one command of every place and verb (a new verb is a new row, never a new command): any seat
## may send it, a guest's online too (answer 10). Applied at the next tick's start in seat order,
## recorded with the tick. Heard by progression (MP5), which finds the row and applies it.
signal place_act_requested(player: int, place: StringName, row: StringName, arg: int)
## Sender: progression (meta progression MP6). `player`'s act on the row `row` of the hub place `place`
## (`place_act_requested`) was applied (`why` empty: done) or refused, and why, plainly ("Not enough
## Runedust": two seats buying the last rank in one tick, the lower seat's first). In the tick's steps.
## For the view only. Heard by hud (the seat's place menu says it).
signal place_act_done(player: int, place: StringName, row: StringName, why: String)
## Sender: progression (meta progression MP6). The meta the hub plays by now (`meta`: a copy, the
## ledger's: the run's start's and everything bought since), told at a run's first step, after each
## change and again after a restore. For the view only, never changed by it. Heard by hud (the place
## menus make their rows' views from it, `PlaceRow.view`) and feel (which folk hail, `hub_folk.gd`).
signal hub_meta_told(meta: RunMeta)
## Sender: hud (a command). `player`'s own save has done a deed that wakes a run's last foe (`DeedRule.wakes`), and the
## host's has not: an online guest's machine says so, once a landing in the hub, for each seat it plays. Heard by
## progression at the next tick's start (`RunMeta.waking`), so the run from the circle has its last foe.
signal waking_told_requested(player: int)
## Sender: progression (meta progression MP13, "Pacts"). The pacts on in the hub's meta now (`pacts`:
## their ids, sorted; empty: none), told at a run's first step, after a change of them (a pact toggled
## at the pact stone) and again after a restore. In the tick's steps. For the view only. Heard by hud
## (the circle's line: "Pacts: Thin Veil, Lean Purse", over the hub's teleporter stone).
signal pacts_changed(pacts: Array[StringName])
## Sender: progression (meta progression MP14, "Perks"). The perks set in the hub's meta now (`perks`:
## their ids, sorted, one a group at most; empty: none), told at a run's first step, after a change of
## them (a perk bought, set or taken off at the perk satchel) and again after a restore. In the tick's
## steps. For the view only. Heard by hud (the circle's line, under the pacts: "Perks: Dowsing Rod").
signal perks_changed(perks: Array[StringName])
## Sender: progression (meta progression MP13b, the owner's "Stay on"). The pact `pact_id` (a
## `PactBase`) was turned on (`on`) or off at the pact stone (a seat's act, or its purchase, which turns
## it on). In the tick's steps. Heard by the HUD's save keeper, which keeps the pacts on in the slot's
## `[meta]` after the steps (never while a replay plays), so every later landing has them on; by player
## and flow, which give the hub's wizards the pact's wizard shares (or take them back) at once, as a tome
## rank's.
signal pact_turned(pact_id: StringName, on: bool)
## Sender: progression (meta progression MP14b, the orchestrator's answer of 2026-12-17: perks stay set
## as pacts stay on). The perk `perk_id` (a `PerkBase`) was set (`on`) or taken off at the perk satchel
## (a seat's act, its purchase, which sets it, or another perk of its group set, which takes it off). In
## the tick's steps. Heard by the HUD's save keeper, which keeps the perks set in the slot's `[meta]`
## after the steps (never while a replay plays), so every later landing has them set.
signal perk_turned(perk_id: StringName, on: bool)
## Sender: flow (meta progression MP6). Seat `player`'s wizard stands within the place zone of a prop
## that keeps the hub place `place` (`PropBase.place`, within `place_reach` of its feet; `&""`: of
## none), `at` the top middle of its hurt box in world pixels (where the hint sits). Sent when it
## changes, and again after a restore. For the view only. Heard by hud (A there opens the seat's place
## menu).
signal place_near_changed(player: int, place: StringName, at: Vector2)
## Sender: flow (meta progression MP7, the hub's islets, `HubIslets`). The islet `islet_id` as the hub
## lays it: `stage` (`IsletBase.Stage`: HIDDEN, READY: a dark rune at its coast socket, RISING, UP),
## `ticks` since its raising began (RISING: 0 to its `IsletBase.lit_at()`; else 0), its coast socket at
## `socket` facing `facing` (`RoomSocket.Facing`), its bridge `bridge` (`CoastSocket.bridge_rect`) and
## its ground's rectangle `area` (world pixels). Sent when it changes, every tick while it rises (the
## rise is the tick's, the same on every machine), and again after a restore. For the view only.
## Heard by feel (the dark rune, the rise, the bridge's glyphs, the field on the islet).
signal islet_shown(islet_id: StringName, stage: int, ticks: int, socket: Vector2, facing: int, bridge: Rect2, area: Rect2)
## Sender: flow (`ScreenWait`). The run's world stands stopped for its screens (`waiting` true, from
## the run's start) or goes (false: a seat's machine has drawn it, or the run ended). Sent when it
## changes, and again after a snapshot is restored. Heard by hud: the loading screen stays down while
## true, sends `world_shown_requested` once this machine's view has settled, and goes up at false.
## View only; the simulation never reads it back.
signal world_waiting_changed(waiting: bool)
## Sender: flow (`JourneyHold`, docs/milestones/journey-map.md). A chamber run's party is on its way from place
## `from` to place `to` of `places` (the run's, by biome id, in order; -1 as `from`: a new run's first steps; the
## same as `to`: a saved run gone on with). `fresh` false: told again after a restore. Sent as the game stops for it,
## and at a run's start, whose world waits for its screens anyway. `staffs`: by seat, the staff each has in hand (its
## content id; `&""`: none, or nobody there), at a run's start the one it brings. Heard by hud (the journey). View only.
signal journey_opened(places: Array[StringName], from: int, to: int, fresh: bool, staffs: Array[StringName])
## Sender: flow (`JourneyHold`). The game goes on; sent after a restore too when none is open. Heard by hud. View only.
signal journey_closed()
## Sender: hud. The "30 ticks a second (experimental)" switch in the pause menu (Settings, Gameplay; the owner's trial of 2026-12-14) flipped: whether the runs that start from now on play the simulation at 30 ticks a second in place of 60 (`SimRateSetting` in core/settings). Heard by core/sim (the frames service), which keeps it for the next runs (`SessionRules.machine().sim_rate`; the saved choice and `--sim-rate=N` are read at the game's start, `SessionRules.take_saved`). Never a run playing's: the rate changes only at a run's start.
signal sim_rate_changed(on_30: bool)
## Sender: hud. The "Dynamic lighting" switch in the pause menu (Settings, Graphics; "Spell light" before the atmosphere's settings, the name kept here and in the save) flipped, or a saved choice was loaded when the menu was bound: whether shots and the room's lights light the world round them (`SpellLightSetting` in core/settings). Heard by feel, which makes or frees its light buffer (and with it the shadows and the mist).
signal spell_light_changed(on: bool)
## Sender: hud. The "Shadows" switch in the pause menu (Settings, Graphics) flipped, or a saved choice was loaded when the menu was bound: whether walls and pillars block the light and bodies cast shadows (`ShadowsSetting` in core/settings; atmosphere C; only while the light is on). Heard by feel, which makes or frees its shadow batch and hands the light its blockers or none.
signal shadows_changed(on: bool)
## Sender: hud. The "Dust in the air" switch in the pause menu (Settings, Graphics) flipped, or a saved choice was loaded when the menu was bound: whether a room's air gives off its dust (`AmbientParticles` in core/settings; atmosphere B; only while the light is on). Heard by feel.
signal ambient_particles_changed(on: bool)
## Sender: hud. The "Fog" switch in the pause menu (Settings, Graphics) flipped, or a saved choice was loaded when the menu was bound: whether a room's floor mist is drawn (`FogSetting` in core/settings; atmosphere F; only while the light is on). Heard by feel, which makes or frees its mist.
signal fog_changed(on: bool)
## Sender: hud. The "Effects" setting in the pause menu (Settings, Graphics) changed, or the saved choice was loaded when the menu was bound (sent then always, since feel draws the high row until told): how much the screen's effects cost on this machine (`EffectsSetting` in core/settings: AUTO, the frames' times choose the row, or LOW, MEDIUM, HIGH). Heard by feel, which draws its effects at that row (`EffectsQuality`) or lets its frame-time watcher choose (`EffectsAuto`). The view's only: it changes nothing in the game.
signal effects_changed(mode: int)
## Sender: feel. The row of the screen's effects drawn changed, or was set again by an "Effects" mode (`effects_changed`): `row` is `EffectsSetting.LOW`, MEDIUM or HIGH. Heard by hud, whose pause menu shows Auto's row ("Effects: Auto (Medium)"; the owner, 2026-11-22). The view's only.
signal effects_row_changed(row: int)
## Sender: hud. The "Moving plants and props" switch in the pause menu (Settings, Graphics) flipped, or a saved choice was loaded when the menu was bound: whether the room's lights, cover, dust and mist take notice of the shots and blasts (`EnvironmentInteraction` in core/settings; atmosphere E). Heard by feel, which turns its stirs on or off (off: what was stirred eases back to rest).
signal environment_interaction_changed(on: bool)
## Sender: hud. The "Ambience volume" slider in the pause menu (Settings, Audio) moved, or a saved choice was loaded when the menu was bound: how loud the room's sound is, in percent (`AmbienceVolume`, `AudioVolumes` in core/settings; atmosphere D). Heard by core/audio, which eases its `Ambience` bus to it.
signal ambience_volume_changed(percent: int)
## Sender: hud. The "Music volume" slider in the pause menu (Settings, Audio; sound plan AU8) moved, or a saved choice was loaded when the menu was bound, in percent (`AudioVolumes` in core/settings). Heard by core/audio, which eases its `Music` bus to it.
signal music_volume_changed(percent: int)
## Sender: hud. The "Sound volume" slider in the pause menu (Settings, Audio) moved, or a saved choice was loaded when the menu was bound, in percent (`AudioVolumes`). Heard by core/audio, which eases its `SFX` bus to it.
signal sound_volume_changed(percent: int)
## Sender: hud. The "UI volume" slider in the pause menu (Settings, Audio) moved, or a saved choice was loaded when the menu was bound, in percent (`AudioVolumes`). Heard by core/audio, which eases its `UI` bus to it.
signal ui_volume_changed(percent: int)
## Sender: hud (sound plan AU8; the ids are `UiSounds`', hud/widgets/ui_sounds.gd). A menu wants its sound `id` heard (a move, a choice, back, a refusal, a card placed or removed): the HUD never plays a sound itself. Heard by core/audio, which plays it on its UI voices, at most once an id a frame.
signal ui_sound_requested(id: StringName)
## Sender: hud. The "Particles without tails" dev slider in the pause menu (Settings) moved, or a saved choice was loaded when the menu was bound: the spark pool the shots' births share while the tails are off (`TaillessMotes` in core/settings; S5 step 4). Heard by core/projectiles (`tailless_particle_cap`) and feel (`Motes.frame_rows`, `TaillessMotes.frame_rows_of`).
signal tailless_motes_changed(pool: int)
## Sender: hud. The main menu's Play was pressed: everyone goes to the hub, the island where players
## join and start a run from the teleporter stone (docs/milestones/online-lobby.md, L1). Heard by
## flow, which starts it, and core/input, which joins the keyboard first. A run's start, as
## `play_requested` is (`Replay.STARTS`), not a command.
signal hub_requested(player: int)
## Sender: hud (the save picker, the main menu). What does the saved run `checkpoint` show, and can it go on?
## Flow fills in `told` before the sending is over, and touches nothing else. Not in a run.
signal saved_run_asked(checkpoint: RunCheckpoint, told: SavedRun)
## Sender: whoever continues a saved run, just before `run_continue_requested`: the run as it was saved
## (`RunCheckpoint`, core/sim; run saves, docs/milestones/run-saves.md), read whole already. This machine's
## own, never a command. Heard by the frames service, which gives it to the start (a recording's header
## carries it), and by flow (the run's kind).
signal run_checkpoint_chosen(checkpoint: RunCheckpoint)
## Sender: as `run_checkpoint_chosen`'s. The saved run goes on at the start of the room it was saved in,
## without the hub. A run's start, as `hub_requested` is (`Replay.STARTS`), not a command. Heard by flow,
## which starts it, and core/input, which joins the keyboard first.
signal run_continue_requested(player: int)
## Sender: flow, as the party is about to enter a new room of a run of rooms, only while somebody listens
## to `run_checkpoint_told`. Every area with something of the run keeps its record in `checkpoint`
## (`RunCheckpoint.keep`) and changes nothing. In the tick's steps.
signal run_checkpoint_asked(checkpoint: RunCheckpoint)
## Sender: flow, right after `run_checkpoint_asked`: the run as it can be saved now (`problem` not empty:
## it cannot). For the view only, which writes it after the steps, never in them.
signal run_checkpoint_told(checkpoint: RunCheckpoint)
## Sender: flow, before a saved run's start touches anything: every area tries its record
## (`RunCheckpoint.try_on`) and changes nothing. With a `problem` after, the run does not go on.
signal run_checkpoint_tried(checkpoint: RunCheckpoint)
## Sender: flow. A saved run goes on: its rooms are laid and its wizards stand in the room it was saved in.
## Every area takes its record back (`RunCheckpoint.give_back`) and tells its views.
signal run_checkpoint_given(checkpoint: RunCheckpoint)
## Sender: flow, as the party is about to enter room `room` of the run for the first time, `players` playing.
## Heard by run, which fills it again when it was filled for another number (a player joined or left, a saved
## run gone on by others) or with a foe this build has no more of, and answers with its `run_room_filled`.
signal run_refill_requested(room: int, players: int)
## Sender: flow. A saved run went on in a new map, since an update took rooms of its own away: the party
## stands in the first room of `place` (a biome's id). For the view, which says so.
signal run_moved_on(place: StringName)
## Sender: hud (the save picker, after Play; the main menu's Join with `SaveSlots.NONE`). This
## machine plays on save slot `slot` (`SaveSlots`, core/save; NONE: no save, a player joining
## another's game) from now on, until another is chosen. Heard by flow (the intro seen) and run (the
## unlocks at a run's start, the stats at its end), which each open the slot's save. Sent before the
## `hub_requested` it goes with. This machine's own, never a command: no
## run hears it (a run's unlocks travel in its replay's header).
signal save_slot_chosen(slot: int)
## Sender: hud. `player` picked "Main menu" in the pause menu: this machine leaves what it plays and
## shows the main menu again (online lobby, docs/milestones/online-lobby.md: a machine whose host
## left joins another room from there). This machine's own, never a command: a recorded command
## would take every machine of an online party out. Heard by flow (the run stops, its world goes),
## core/sim (the frames service: what it records or plays ends), net (whatever it holds online
## is let go: the other machines see this one leave) and hud (the main menu is shown). None of
## them asks another.
signal main_menu_requested(player: int)
## Sender: hud. `player` picked "Leave game" in the pause menu (items I2: it replaced the `leave`
## action): that seat lets its device go (a seat waiting for its unplugged gamepad too). Not a command itself: heard by
## core/input, whose `device_left` puts the seat's LEAVE in its next frame, so the seat goes at
## that tick on every machine and in a replay.
signal seat_leave_requested(player: int)
## Sender: hud. `player` pressed A (`take`: F or Enter on the keyboard, the pickup key; never `accept`,
## so never Space, the owner's playtest of 2026-12-04) with no menu open while the hub's teleporter
## stone was lit (`start_stone_changed`): start the run (online-lobby L1). A command: heard by flow at the next
## tick's start, which starts the run if the stone is still lit then.
signal run_requested(player: int)
## Sender: hud. `player` pressed A (`take`: F or Enter on the keyboard, never Space, which casts) with no menu open while the item
## `item` lay in reach of the body they drive (`item_near_changed`; the lit stone comes first, the
## altar after): take it (items I6). A command: heard by items at the next tick's start, which takes
## it if it still lies in reach and its bag has room; no room says `item_refused`, an item gone
## meanwhile (taken by a seat before it in that tick) or out of reach by then says nothing.
signal item_take_requested(player: int, item: int)
## Sender: hud. `player` pressed A (`take`, as `item_take_requested`) with no menu open while shop
## item `item` lay in reach of their own wizard (`shelf_near_changed`; a ground item in reach comes
## first, a waiting reward after): buy it (connected biomes CB11, the owner's answer of
## 2026-11-19). A command: heard by rewards at the next tick's start, which sells it to the first seat
## (seat order) that still stands at it, can pay and has room; a refused buy says `shelf_refused`, an
## item gone meanwhile or out of reach by then says nothing.
signal shelf_buy_requested(player: int, item: int)
## Sender: hud. `player` pressed A on page `page` of the boss's intro, written out on their screen
## (docs/milestones/boss-intro.md, rule 2): the next page for everyone, or past the last the fight.
## Any seat on any machine moves it on (decision 1). A command: heard by flow at the next tick's
## start, whose intro (`BossIntroHold`) turns the page only while `page` is still the page, so two
## seats pressing on one tick turn one page.
signal boss_intro_next_requested(player: int, page: int)
## Sender: hud (the journey). `player`'s machine has shown the party's way to place `place` (by number in the run),
## or `player` pressed A past it: the game goes on for everyone. A command: heard by flow at the next tick's start
## (`JourneyHold`), while the party is still on its way there; nothing otherwise.
signal journey_walked_requested(player: int, place: int)
## Sender: hud. `player` skips the run's ending (offered only on a machine that has seen it to its end): a command,
## heard by flow at the next tick's start, whose ending (`EndingHold`) is over for everyone; nothing with none open.
signal ending_skip_requested(player: int)
## Sender: flow (`LastFoe`; docs/milestones/wizard-boss.md). The run's last boss fell and wins nothing yet: the boss `who`
## (its `EnemyBase.id`) meets the party there, and the run is won when that one falls. Once a run. Heard by run (its tally).
signal last_foe_called(who: StringName)
## Sender: hud (the cheat code, `hud/widgets/cheat_code.gd`; owner, 2026-11-19). `player` typed the
## cheat code on the keyboard or pressed it on their gamepad: that seat's wizard in the hub, and no other, gets every card, every relic and every premade staff (hub awakening HA-C). A command: heard by flow at
## the next tick's start, which fills their bags only while the hub runs.
signal all_cards_requested(player: int)
## Sender: hud (the developer menu, `hud/menus/dev/`; the owner, 2026-12-09). `player` asked for one
## `kind` `id` (an `ItemKinds` kind, or `DevGifts.ROLLED` for a staff rolled by the roll tier `id`),
## a card at `level`. A command: heard by rewards at the next tick's start, which puts it in that
## seat's wizard's bag, or at its feet when the bag is full (`DevGifts`). Only the host's seats send
## it (`InputFrame.HOST_ONLY`).
signal dev_give_requested(player: int, kind: StringName, id: StringName, level: int)
## Sender: hud (the developer menu). `player` asked for the enemy or boss `id` (`EnemyBase.FOLDERS`)
## in front of its wizard. A command: heard by flow at the next tick's start, which stands it there
## as a fight's spawn would, its bar, music, phases and intro as any boss's. Only the host's seats
## send it (`InputFrame.HOST_ONLY`).
signal dev_spawn_requested(player: int, id: StringName)
## Sender: hud (the developer menu's Tools; BJ1). `player` asked for the trial run `id`
## (`RunDefinition.trial`). A command: heard by flow at the next tick's start, which sends the party
## from the hub into it as the rune circle would (anywhere else: nothing); its end brings them back to
## the hub, the circle's run the default one again. Only the host's seats send it
## (`InputFrame.HOST_ONLY`).
signal dev_run_requested(player: int, id: StringName)
## Sender: hud (the developer menu's Sounds). `player` opened them: it wants every sound the game names, with the
## menus' own (`ui`, `UiSounds.IDS`). This machine's own: nothing in the game hears it. Heard by feel, which answers with
## `sounds_listed` (`sound_desk.gd`, made the first time).
signal sounds_requested(player: int, ui: Array[StringName])
## Sender: feel. The sounds to listen to, a Dictionary each: `id`, `section` (`SoundDesk`'s) and `tag` ("" or a word such as
## NEW). For the view only. Heard by hud (the developer menus).
signal sounds_listed(rows: Array[Dictionary])
## Sender: hud (the developer menu's Sounds). Play the sound `id` as the game would for `player`, or stop it when it is the one
## that goes on (music, a room's bed, a held sound); empty: `player` left them, and with the last one gone the game has its own
## music and bed again. Heard by feel.
signal sound_try_requested(player: int, id: StringName)
## Sender: hud (the developer menu's Sounds). The music that follows a hall's candles is heard as with `share` (0 to 1) of them
## lit, while sounds are tried: one share for every seat. Heard by feel and by hud (every developer menu shows it).
signal sound_light_requested(share: float)
## Sender: feel. The sound tried that goes on now (empty: none does). For the view only. Heard by hud (the developer menus).
signal sound_tried(id: StringName)
## `player` opened (`on` 1) or closed (`on` 0) the pause menu: offline the game stops while it is
## open (online-ready N4). A command: heard by the Tick (core/sim/tick.gd, `Sim.stop`), which pauses
## the tree for the picture once the game stands stopped.
signal pause_requested(player: int, on: int)

# --- Playing online (netcode spike S4, docs/milestones/netcode-spike.md) --------
# Online in the pause menu and on the start screen, and the main menu's Join online. The HUD knows no network: it sends what its player asked and
# shows what comes back. None is a command (no run plays yet; the run they start is a replay's
# start, as Play's is).

## Sender: the tools and tests that link two machines by hand (no menu asks): this machine makes a code for the other player. Heard by net.
signal online_host_requested(player: int)
## Sender: hud. `player` pressed Join and gave the host's code `code` (pasted text: untrusted, checked by net before anything uses it). Heard by net, which answers with this machine's own code.
signal online_join_requested(player: int, code: String)
## Sender: the tools and tests, as `online_host_requested`. The host's `player` gave the code `code` the joining player sent back (pasted text, as above). Heard by net.
signal online_answer_requested(player: int, code: String)
## Sender: hud. `player` opened Online (the pause menu's, or the start screen's): open this party to other machines. Not a command: the simulation never knows a network exists. Heard by net, which opens a room (asked again while one is open, it is told again) and says how it stands (`online_room_changed`); nothing connects anywhere before this.
signal online_open_requested(player: int)
## Sender: hud. `player` wants a new code: the room is closed and another opened. Whoever is in stays in. Heard by net.
signal online_code_requested(player: int)
## Sender: hud. `player` closed the room: nobody else joins, whoever is in stays in. Heard by net.
signal online_close_requested(player: int)
## The states of `online_room_changed`, by name.
const ROOM_SHUT: StringName = &"shut"
const ROOM_MAKING: StringName = &"making"
const ROOM_OPEN: StringName = &"open"
const ROOM_GONE: StringName = &"gone"
## Sender: net. How this party's room stands: `state` is `&"shut"` (none), `&"making"` (its code is on the way), `&"open"` (others join by `code`, which works for `left_s` more seconds from now; -1: no end) or `&"gone"` (it closed by itself, or could not be opened: `reason`, one of `OnlineWhy`'s names). Said as it changes, and when a machine that joins renews the code. Heard by hud.
signal online_room_changed(state: StringName, code: String, left_s: int, reason: StringName)
## Sender: hud. `player` gave up hosting or joining before the run began. Heard by net.
signal online_leave_requested(player: int)
## Sender: net. A run will start soon that cannot wait at its start: do the work that must be ready before a room now (behind the loading screen, `loading_started` to `loading_finished`), so the run starts on the tick it is asked for. Two machines that start one run together must: a load takes each its own time. Heard by flow (its `play_tasks`); with nothing to load, nothing happens.
signal play_load_requested()
## The phases of `online_changed`, by name.
const ONLINE_OFF: StringName = &"off"
const ONLINE_MAKING: StringName = &"making"
const ONLINE_CODE: StringName = &"code"
const ONLINE_LINKING: StringName = &"linking"
const ONLINE_LINKED: StringName = &"linked"
const ONLINE_PLAYING: StringName = &"playing"
const ONLINE_ENDED: StringName = &"ended"
## The link to the host was lost and this machine tries to come back by itself; and it cannot any more, the room it
## knows being gone.
const ONLINE_RETURNING: StringName = &"returning"
const ONLINE_WAY_LOST: StringName = &"way_lost"
const ONLINE_FAILED: StringName = &"failed"
## Sender: net. Where hosting or joining stands: `phase` is `&"off"` (nothing asked, or given up), `&"making"` (this machine's code is being made), `&"code"` (`code` is this machine's code, for the other player), `&"linking"` (both codes given, the machines look for each other), `&"linked"` (they found each other; the run starts in a moment), `&"playing"` (the run plays), `&"ended"` (the other machine left a run that played), `&"returning"` (the link to the host was lost, and this machine tries to come back by itself), `&"way_lost"` (it tries no more: a new code is needed) or `&"failed"`. `reason` says why, as one of `OnlineWhy`'s names (`core/events/online_why.gd`; `&""`: nothing to say), with its few `facts` (numbers, yes or no, names, a room's code): why it failed, why a code was refused, who left. Never a sentence: net names it and the HUD alone words it (online-lobby L5b), so another way to link machines says the same names. Heard by hud (the main menu, the online line).
signal online_changed(phase: StringName, code: String, reason: StringName, facts: Dictionary)
## Sender: net. The line about the run played online, about once a second while it plays: `facts` say what stands (`OnlineWhy`'s `LINE_` keys: an open room's code and the machines in it, catching up, the machines' games parted), worded by the HUD; `counters` is the run's counters in a developer's shorthand, shown as it is. Both empty clears the line. Heard by hud.
signal online_line_changed(facts: Dictionary, counters: String)
## Sender: hud. This machine's start screen stands so, for the friends' machines whose players choose there too (`PartyTold`; null: it was left). As it starts, `starting` is set and it is said last. Heard by net.
signal online_party_told(told: PartyTold)
## Sender: net. Player `local` of the friend's machine `machine` (its number, from 1) did `what` (`PartyTold.Act`; LOOK and PICK with wizard `wizard`) on this machine's start screen; GONE: the whole machine is gone. Heard by hud.
signal online_party_acted(machine: int, local: int, what: int, wizard: int)
## Sender: net. The start screen of the host this machine joined stands so, `holders` naming this machine's players (null: it is over). Once `starting`, this machine is on its way in (`online_coming_in_changed`). Heard by hud.
signal online_party_shown(told: PartyTold)
## Sender: hud. This machine's player on spot `spot` of the host's start screen does `what` (`PartyTold.Act`; LOOK and PICK with wizard `wizard`). Heard by net.
signal online_party_act_requested(spot: int, what: int, wizard: int)
## Sender: net. This machine is on its way into a run under way (`coming`), `share` of the way (0 to 1): its state comes
## in and is read, and what was played since is caught up on; false once its players are there, or it is over. Heard by
## hud: the loading screen is down meanwhile.
signal online_coming_in_changed(coming: bool, share: float)
## Sender: hud (the main menu's Join again). `player` joins the game this machine was in last, by the code and the number it kept. Heard by net.
signal online_rejoin_requested(player: int)
## Sender: hud (the screen of a lost link). `player` plays on alone: this machine tries no more to come back. Heard by net.
signal online_alone_requested(player: int)
## Sender: hud (the main menu as it comes up): can the game this machine was in last still be joined again? Net answers at once with `online_way_back_told`.
signal online_way_back_asked
signal online_way_back_told(possible: bool)

# --- Devices (sender: core/input) -------------------------------------------

## Sender: core/input. `device` (ids in input_manager.gd) took the free slot `player`, by a button press or as a bot's virtual device.
signal device_joined(player: int, device: int)
## Sender: core/input. `device` left slot `player` (the pause menu's "Leave game"; an unplugged gamepad keeps its slot, `pad_wait_requested`). The slot is free again.
signal device_left(player: int, device: int)
## Sender: core/input. Seat `player`'s gamepad was unplugged (`on` 1) or the seat has one again
## (`on` 0): the seat keeps its wizard, and the game stops for everyone while it waits (owner,
## 2026-11-13). A command: heard by coop at the next tick's start (`Sim.stop`, a reason a seat), so
## it stops at one tick on every machine and in a replay.
signal pad_wait_requested(player: int, on: int)
## Sender: coop. The seats the game stands stopped for because their gamepad is unplugged, a bit
## each (0: none), sent whenever a seat starts or stops waiting. Heard
## by hud (the line that says whose controller is gone; the pause menu).
signal pad_wait_changed(seats: int)

# --- Seats (sender: core/sim, the frames service) -----------------------------

## Sender: the frames service (core/sim/frames.gd). The seat `player` plays from now on: the
## simulation's join (Coop hears it), never a device's. Offline as its device joins; while a replay
## plays (a file, or an online client's live one), at the start of the tick whose frame says so.
signal seat_joined(player: int)
## Sender: the frames service. The seat `player` plays no more (as `seat_joined`).
signal seat_left(player: int)

# --- Spells and combat ------------------------------------------------------

## Sender: player. A cast left the staff of the actor the seat `player` drives (seat-keyed: for the HUD and Feel), as it leaves (`cast_left`: the end of its wind-up, or the press for a cast with none): `spell_id` is that cast's own first carrier card, `origin` and `direction` where it leaves from and along. Heard by Feel (the card's `cast_cue`).
signal spell_cast(player: int, spell_id: StringName, origin: Vector2, direction: Vector2)
## Sender: the actor kit (`Caster`). The actor `caster` (its node `actor`) has just cast, any actor, for visual reactions only (its body's movement is its carrier's `staff_pose`, drawn by its look from Spells). It is sent as the staff is pressed, so for a seat's actor it comes right after `staff_cast` (its `spell_cast` comes as the cast leaves: then too for a cast with no wind-up, later for one that winds up). Heard by nobody in the game yet (tests count casts with it).
signal actor_cast(caster: int, actor: Node)
## Sender: the actor kit (`Caster`). The actor `caster` (its node `actor`) put another of its staffs on show, `staff` (living staffs H4: a press of a different staff button; the personality swap), before that press casts. For visual reactions only (Feel's poof).
signal staff_shown(caster: int, actor: Node, staff: int)
## Sender: core/projectiles. A projectile fired by the actor `caster` touched `target`.
## `tag` is the value given to `Projectiles.spawn()`, for looking up the damage. `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage, or a merged hit whose shot's slot was taken back at the cap before it was sent): read the shot from it while the event is sent.
## Every hit, of every sender (shots, rays, sweeps, blasts), is this one event. A shot's hits are merged (the one hit model, the owner, 2026-11-17; hit batch A3b): a step's hits of one caster's spell on one body go out after the projectile manager's hit pass as one `projectile_hit`, its `impact_count` the hits it stands for (a shot with a hit profile of its own alone); a ray's, a sweep's or a strike's are sent as they land. A listener that wants to share work across a frame's hits keeps what each asks for and does it once in its own step.
signal projectile_hit(caster: int, target: Node, position: Vector2, tag: int, shot: int)
## Sender: core/projectiles. Where and which way a projectile struck, for looks only (sparks, dust). `target` is the node it hit, sent just before `projectile_hit` for the same hit, or `null` when it ended on a wall or pillar. `caster` is the actor who fired it (NO_PLAYER for a shot of no actor), `position` the point it stopped at and `direction` the unit vector it was flying.
signal projectile_impact(caster: int, target: Node, position: Vector2, direction: Vector2)
## Sender: core/projectiles, once after a tick's steps in which a shot or a ray struck a wall (outside a tick at each), for looks only: where each struck (`projectile_impact` with no target), in order, and the simulation's time as it did (`times`). The arrays are the manager's own: read them while it is sent. Heard by Feel (the wall's own looks: a still shot's stream parts there, a mouth flares).
signal walls_struck(points: PackedVector2Array, times: PackedFloat32Array)
## Sender: core/projectiles, while its hit pass merges a step's shot hits (hit batch A2). A shot
## hit `target`, and the pass has not asked of it since its last event: Combat fills `room` at once
## (`HitRoom`: whether hits take its health, how much it has, its hex, its barrier's charges and the
## spell it spares), so the manager stops spending shots on a body its pass has already killed.
## Heard by combat; heard by nobody, `room` stays unknown (every shot hits as it comes). An ask with
## its answer: its handlers only read (the manager keeps the answer until its next event).
signal hit_room_asked(target: Node, room: HitRoom)
## Sender: core/projectiles, with `hit_room_asked` (hit batch A2). A shot tagged `tag` (slot `shot`)
## hit a body, and the pass has not asked of its spell since its last event (a shot that hits alone
## asks for itself): Combat fills `answer` at once (`HitDamage`: one hit's damage before the body's
## hex). Heard by combat; heard by nobody, it stays 0. An ask with its answer: its handlers only read.
signal hit_damage_asked(tag: int, shot: int, answer: HitDamage)
## Sender: core/projectiles. A projectile fired by the actor `caster` ended without a hit: its life ran out or it struck a wall. `tag` is the value given to `Projectiles.spawn()`. Heard by core/spells (on expire) and feel (a small pop where a life ran out). `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal projectile_expired(caster: int, position: Vector2, tag: int, shot: int)
## Sender: core/spells. A carrier of the actor `caster` just showed itself, for looks only (they have no shot to draw). `carrier_card` names the carrier card whose looks show (Feel plays its `shown_cue` here): `&"beam"` (`length` is how far it got, along `direction`) or `&"dash"` (the wizard dashes from `origin` along `direction` for `length` pixels, as far as the walls let it) or `&"hammer"` (its strike at `origin`, `length` its head's striking end, `CarrierHammer.face_reach`) or a teleport's card (it leaves `origin` along `direction` for `length` pixels), a swap's (one end of its trade, at `origin`, the other `length` pixels along `direction`; sent for each end), a totem's (it appears at `origin`), a bell's (it lands at `origin`, `length` its rim's radius); or a modifier that shows itself, named by its card in the same place: a zap (`Spells.ZAP_CARD`, the Zap modifier's id; `length` its arc), or a siphon's mana coming back (`Spells.SIPHON_CARD`: from a hit at `origin` along `direction` to its caster's staff tip, `length` pixels away). `tint` is the colour of the spell's element (white for plain arcane) and `look` its packed look kinds (`CompiledSpell.look`), so the cue shows its cards.
signal carrier_shown(caster: int, carrier_card: StringName, origin: Vector2, direction: Vector2, length: float, tint: Color, look: int)
## Sender: core/spells. A carrier of the actor `caster` with no shot to end it ended at `at`, for looks only: a teleport or dash where its body landed (the carrier's end point), a slam where it struck, a bell where it was struck and rings (it stands on; `size` its rim's radius). `carrier_card` names its carrier card (Feel plays the card's `end_cue` there), `direction` the way it went, `size` how big in pixels (a slam's head's striking end, `CarrierHammer.face_reach`), `tint` and `look` as `carrier_shown`'s.
signal carrier_ended(caster: int, carrier_card: StringName, at: Vector2, direction: Vector2, size: float, tint: Color, look: int)
## Sender: core/spells (a black hole's carrier, when the last of the spell `tag`'s holes is gone, collapsed or dropped quietly: a revoked build, its caster closed or left the room, `clear`). The spell `tag` of `caster` has no carrier left showing: what holds a sound for the whole of its carriers (a cue's `held` part with `with_carrier`, a hole's hum) lets go. Heard by gameplay/feel (`HeldSounds.end_spell`).
signal carrier_spell_ended(caster: int, tag: int)
## Sender: core/spells (a `blast` going off: the cue its card names, `ModifierBase.cue`), and anything else with a moment to show (an exploding barrel: `&"fireball"`; a prop's look, the cue of the state it enters, props W7; S6 item 13: flow `room_start` and `stone_lit` (the hub's stone lighting, as no actor), player `revive`, combat `shield_block` and `pull`). Play the cue `cue` (a `CueBase`, `content/cues/<cue>.tres`; an unknown one shows nothing) at `at`, for looks and feel only (the hits are sent apart: each body a blast catches is a `projectile_hit` of its carrier). `caster` is the actor it is of (NO_PLAYER for none), `direction` the way it faces (zero for none), `size` how big in pixels (an explosion's radius, a ground strike's reach; what a part's `reach` is times), `tint` its element's colour (white for plain) and `look` its packed look kinds (`CompiledSpell.look`; 0 for none). Heard by gameplay/feel (`Feel.play_cue`).
signal cue_shown(caster: int, cue: StringName, at: Vector2, direction: Vector2, size: float, tint: Color, look: int)
## Sender: player. A build change asked for by `player` was refused; `reason` says why in plain words.
signal build_refused(player: int, reason: String)
## Sender: player. A request of `player`'s inventory menu (`staff_hand_requested`, `bag_drop_requested`; items I7) or a d-pad arm's use (`quick_use_requested`) was refused, or a relic was taken with every relic slot full (carried, not worn); `reason` says why in plain words. Heard by hud (the Equipment panel's own line while it is open, else a note by the seat's corner panel, `refusal_notes.gd`).
signal inventory_refused(player: int, reason: String)
## Sender: player. Everything the body `player`'s HUD shows holds is said anew right after (every bag, every staff it owns, its hands; items I7): what was said of an earlier body of that seat (a possession began or ended, items I8; a run ended, the hub begun again) is gone, so a staff only it owned is forgotten. `body` is that body's key (`Actor.key`), which the menus send back with their requests. Sent each time the body the seat's HUD shows changes. Heard by hud (the builder, the inventory, the panels).
signal inventory_announced(player: int, body: int)
## Sender: player. What the bag `bag` (one of `ItemKinds.BAGS`) of `player`'s own wizard holds now (items I3): the ids of its stacks in the order they came, with the copies of each (`counts`, as long as `ids`; a card with none left is not there), and its `capacity` in copies (-1: no limit). Sent for every bag when the wizard appears and for a bag whenever it changes. Heard by hud (the builder reads the card bag). `levels`: beside `ids`, each stack's level (run loop RL6a: a card at another level is a stack of its own; 1 for all but a card above the first).
signal bag_changed(player: int, bag: StringName, ids: Array[StringName], counts: PackedInt32Array, capacity: int, levels: PackedInt32Array)
## Sender: player. The staff number `staff` of `player`'s own wizard (its number in the inventory, stable while it owns it; on a hand or in the bag) was built or changed: `plan` as `staff_changed`'s, empty when the staff is no longer owned (items I3). Sent for every staff when the wizard appears. Heard by hud (the builder: every staff it builds).
signal owned_staff_changed(player: int, staff: int, plan: Dictionary)
## Sender: player. Which staff is on which hand of `player`'s own wizard: by button (0 RB, 1 RT, 2 LB, 3 LT) the number of the staff on it, -1 for an empty hand (items I3). Sent when the wizard appears and whenever it changes. Heard by hud (the builder's strip of staffs).
signal hands_changed(player: int, hands: PackedInt32Array)
## Sender: player. What quick-use slot `slot` (a d-pad arm: 0 up, 1 right, 2 down, 3 left) of the body `player` shows is bound to: `id` of `bag` (`&""`: nothing). Sent for every slot when the body is announced (after `inventory_announced`) and whenever one changes; how many are left is `bag_changed`'s. Heard by hud (the corner panel's d-pad, the inventory menu).
signal quick_bound(player: int, slot: int, bag: StringName, id: StringName)
## Sender: player (the owner's relic slots of 2026-12-07). What the body `player` shows wears: by relic
## slot, the id of the relic worn there (`&""`: none; as many as its slots, `Inventory.relic_slots`). Only
## a worn relic does anything; the rest of its relics bag (`bag_changed`) is carried. Sent after
## `inventory_announced` and whenever it changes. Heard by hud (the inventory menu's Relics).
signal relics_worn_changed(player: int, worn: Array[StringName])
## Sender: player (the owner, 2026-11-20). `id` of `bag` of the body `player` shows recharges after a
## use (an active relic's cooldown, `ItemUse.cooldown`): `left` seconds of its `whole` cooldown, as it
## starts, at each sixteenth of it and each whole second (`ItemStack.step_recharge`), after `inventory_announced`, and 0 as
## it is ready again. Heard by the HUD (the corner panel's cross and the inventory's ring show it as
## told, never counting on a clock of their own, so a pause or a hit-stop holds it as it holds the
## simulation).
signal item_recharging(player: int, bag: StringName, id: StringName, left: float, whole: float)
## Sender: player. The staff on hand `staff` (0-3: RB, RT, LB, LT) of `player`'s own wizard was built or changed (never another actor's the seat drives). `plan` holds plain values for the builder (the cards, the casts of its cycle, wasted cards with their reasons, the numbers), as `Spells.staff_view` gives them; empty for an empty hand. Heard by hud (the corner panel).
signal staff_changed(player: int, staff: int, plan: Dictionary)
## Sender: player. `player` cast their staff `staff` from `origin` along `direction`. Heard by run (a spell cast at a folk's cage breaks it); Feel sounds every actor's cast on `cast_left` instead.
signal staff_cast(player: int, staff: int, origin: Vector2, direction: Vector2)
## Sender: core/spells. A card of the actor `caster` moves it: `mode` is `&"dash"`, `&"teleport"`, `&"leap"` (a jump: in the air, out of reach, for its `seconds`), `&"burrow"` (its own walk under the ground, out of reach, for its `seconds` at most, `move` as far as it could go), `&"pull"`, `&"swap"` or `&"recoil"`; `move` is the way and the distance (the body stops at walls), over `seconds` (0 is at once); `tag` is the card's tag. Heard by player (a wizard's actor) and ai (an enemy's), each for its own actor id, which answer each with `caster_move_finished`. Every move adds up (rules R4 F1): several requests in one step (a scatter, a burst, `mirror`) or while one runs all move the body, each over its own time.
signal caster_move_requested(caster: int, mode: StringName, move: Vector2, seconds: float, tag: int)
## Sender: player (a wizard's move) and ai (an enemy's; staffs F8c). A move the actor `caster` was asked for by `caster_move_requested` ended at `position` (every move is answered once). `walled` is true when a wall ended it there: a dash stopped head on, or one whose carried body was pinned (Plow; boss plan OB10-OB12), so its card's `on wall` fires. Heard by core/spells (the end point of a dash, teleport, leap, burrow or pull).
signal caster_move_finished(caster: int, mode: StringName, position: Vector2, tag: int, walled: bool)
## Sender: core/spells. A card of the actor `caster` (swap) moves `target` to `to`. Heard by ai.
signal target_move_requested(caster: int, target: Node, to: Vector2)
## Sender: core/spells, and gameplay/actor's Caster for a soul (`SigilBase.SOUL`: its tag the hand of the staff whose sigil summons it, `seconds` INF, gameplay/ai/README.md, "Souls"). A card of the actor `caster` makes an entity of `kind` (`&"totem"`, `SigilBase.SOUL`) at `position` that lasts `seconds` (INF, or 0 or less: until `entity_end_requested`, the room or the run ends); `tag` is the card's tag. Heard by ai, which names the actor it made for a totem in `Spells.entity_body` while this is sent.
signal entity_spawn_requested(caster: int, kind: StringName, position: Vector2, seconds: float, tag: int)
## Sender: core/spells, and gameplay/actor's Caster for souls (`tag` the hand). The entities of the actor `caster` made by the card with `tag` end now (a `hold` switched off, or its staff rebuilt; a staff's souls: it left the hand, lost its summoning sigil or was built again). Heard by ai, which answers with `entity_ended` for each.
signal entity_end_requested(caster: int, tag: int)
## Sender: ai. The entity of the actor `caster` of `kind` with `tag` ended at `position` (a totem died or its time ran out, a soul was sent away). Heard by core/spells (its end point); ai names the entity's key in `Spells.entity_key` while this is sent, so only that entity's timers leave.
signal entity_ended(caster: int, kind: StringName, position: Vector2, tag: int)
## Sender: core/spells. Mana of the actor `caster`'s staff `staff` (the staff whose shot hit) comes back (siphon). Heard by every actor's Caster, each for its own actor.
signal mana_refund_requested(caster: int, staff: int, amount: float)
## Sender: core/spells. A cast of the actor `caster`'s staff `staff` that wound up has left, and costs `amount` mana now (docs/milestones/cast-timing.md: checked at the press, paid as it leaves). Heard by every actor's Caster, each for its own actor.
signal mana_spend_requested(caster: int, staff: int, amount: float)
## Sender: core/spells. A press of the actor `caster`'s staff `staff` found no cast left in its cycle that its mana pays: each was skipped, the cycle ended there and its cooldown runs (docs/milestones/cast-timing.md, T3). Heard by a prop's state triggers (props W9c: a trigger's cast refused `dry`).
signal cast_fizzled(caster: int, staff: int)
## Sender: core/spells. A cast of the actor `caster`'s staff `staff` started winding up (docs/milestones/cast-timing.md): its first carrier is the carrier card `carrier_card`, from `origin` along `direction` (the aim follows the caster until it leaves), for `seconds` (a chill or a freeze stretches it; `Spells.is_winding` says when it is over), in its element's `tint` with its packed `look`, under `tag`. `cue` is the staff's own wind-up look (`StaffBase.wind_cue`: a barrel's fuse), `&""` for the card's. `look_cards` and `look_seconds` are the wind-up's looks in turn (`CompiledGroup.wind_look_cards`, `wind_look_seconds`; read only): for each carrier in staff order, its card where it names a wind-up look (else `&""`) and its own share of the wind-up in seconds; what `seconds` has past their sum is its staff's own share. Heard by gameplay/feel, which plays each card's `wind_look` on the staff tip for its share, in turn, for any caster, and `cue`, else the card's `wind_cue` (an enemy's telegraph: only for a caster not on the players' team).
signal cast_winding(caster: int, staff: int, carrier_card: StringName, origin: Vector2, direction: Vector2, seconds: float, tint: Color, look: int, tag: int, cue: StringName, look_cards: Array[StringName], look_seconds: PackedFloat32Array)
## Sender: core/spells. A cast the actor `caster`'s staff `staff` wound up was broken (gameplay/combat/README.md, "Stagger": the meter passed its mark, or a daze; the owner's decision of 2026-12-07): it fizzles, never leaves, its mana is paid (`mana_spend_requested`, sent after this), no cooldown starts and the staff may wind it up again at once. `tag` is its first spell's, as `cast_winding` told it. Heard by gameplay/feel (the telegraph breaks apart, `wind_broken` plays on the staff tip).
signal cast_interrupted(caster: int, staff: int, tag: int)
## Sender: core/spells. Something heavy came down on the body of `actor` as it lies flat on the floor (`ProjectileManager.lies_low`): a bell. Heard by the body itself (gameplay/actor `Ambush`).
signal body_pressed(actor: int)
## Sender: ai (boss plan OB14, decision 26). The AI driving the actor `caster` stopped following its target with the cast of staff `staff` it winds up (its profile's `aim_lock`): the cast leaves along the aim it has now. Only for a caster that warns (not on the players' team). Heard by gameplay/feel, which gives the cast's lane a beat (a flash).
signal aim_locked(caster: int, staff: int)
## Sender: core/spells. A cast of the actor `caster`'s staff `staff` leaves now: at once for a cast that does not wind up, else as its wind-up ends; sent just before its shots start, so what the caster becomes as its cast leaves is what they meet (props W6: a barrel's fuse burns out, it is rubble, its blast goes off); a cast that then finds no room for any shot (every one inside a wall) was told all the same. While it is sent, `Spells.leaving_cast()` is the cast. Heard by the actor kit (a prop's `PropStateTriggers`, for its `cast` triggers), player (a seat's `spell_cast`, `Spells.leaving_origin`, `leaving_aim`) and Feel (the staff's own `cast_cue`, else the cast's carrier sounds and infusion hints, `gameplay/feel/cast_sounds.gd`).
signal cast_left(caster: int, staff: int)
## Sender: core/spells. The actor `caster`'s staff `staff` casts from a spot its body has left (the sigil Left Behind; `Spells.cast_from_spot`): a copy of the staff stands with its hand at `at`, aimed along `aim`, for `seconds` (its wind-up, and as long as a beam stays on it). Not sent for a swing or a slam, which a stand-in plays there (`StandInView`). For looks only: heard by gameplay/feel (`stand_ins.gd`).
signal staff_left_behind(caster: int, staff: int, at: Vector2, aim: Vector2, seconds: float)
## Sender: core/spells. `amount` of the mana of staff `staff` of the seat `player`'s actor is now held by sustained cards (`hold`); 0 when none is on. Sent only for an actor a seat drives (every actor's Caster reads `Spells.reserved_mana`). Heard by nobody yet.
signal mana_reserved(player: int, staff: int, amount: float)
## Sender: core/projectiles. A shot of the actor `caster` with `tag` stopped another team's shot at `position` with one of its shield charges (or a carrier's own shield did: `Projectiles.impact_carrier` is then that carrier's id while this is sent: its own `id()` (`swing`, `beam`, `slam`, `dash`, `teleport`, `totem`, ...), a chain jump's `beam` as a ray's; a swing's is a parry). Heard by core/spells and feel. `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal shot_blocked(caster: int, position: Vector2, tag: int, shot: int)
## Sender: core/projectiles. The carrier with `tag` of the actor `caster` (a deflecting shot, a swing or a beam) deflected another team's shot at `position`: it turned, sped up and is `caster`'s now (melee I3). The deflected shot is `shot`. Heard by core/spells (`on block`: a deflect is a block, owner 2026-10-29) and feel (the deflect's flash). `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal shot_deflected(caster: int, position: Vector2, tag: int, shot: int)
## Sender: combat. The reaction `reaction_id` (for example &"shatter") fired for the actor `caster` (or NO_PLAYER) at `position`. `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal reaction_triggered(caster: int, reaction_id: StringName, position: Vector2, shot: int)
## Sender: core/spells (meta progression MP12b). The staffs of the actor `caster` make the combo `combo` (a `ComboRecipe` id, `Registry.combos`: each of its runs of cards a contiguous run on one of its staffs), told as one of those staffs is built (`Spells.install_staff`), again each time. Heard by the HUD's codex keeper (a seat's: the codex's combos page).
signal combo_cast(caster: int, combo: StringName)
## Sender: combat. A discharge of the actor `caster` jumped from `from` (the body struck) to `to` (a body zapped), both in world pixels; one is sent for the body zapped (a discharge zaps one, picked at random), next to its `reaction_triggered` `discharge`. Also sent by gameplay/actor (`SkyCall.run_off`): what the body planted ran off into a prop. Heard by feel, which draws the arc.
signal discharge_arc(caster: int, from: Vector2, to: Vector2)
## Sender: combat. The actor `caster` (or NO_PLAYER) dealt `amount` damage to `target`.
signal damage_dealt(caster: int, target: Node, amount: float, position: Vector2)
## Sender: combat. A status effect from the actor `caster` (or NO_PLAYER) was put on `target`.
signal status_applied(caster: int, target: Node, status_id: StringName)
## Sender: actor (a prop's `PropStateTriggers`, props W6). The prop `actor` entered its state `state` (`PropState.state_id`), by one of its triggers. For other areas: the prop's own look hears its component's `entered` directly, as an actor's parts hear its body. Heard by nobody in the game yet (tests).
signal prop_state_changed(actor: int, state: StringName)
## Sender: flow (its hub rules, `HubRules`, props W8c; a phase's props, `PropCalls`), and the tide area (a wave that flattens, `RoomTide.flattens`). The prop `actor` is asked to enter its state `state` from outside its triggers (the hub's `run_start` stone, lit while every wizard stands on it), during the tick, as a trigger's `then` would. Heard by actor (that prop's `PropStateTriggers`, which enters it at once; a state it lacks, or one it is in, changes nothing). Not a command: the simulation asks itself.
signal prop_state_requested(actor: int, state: StringName)
## Sender: combat. A hit of the actor `caster` that cuts (`StaffBase.cuts`) landed on the prop `actor` along `direction` (a unit
## vector, or zero). Heard by actor (that prop's `PropStateTriggers`: its `cut` triggers) and feel (which way what is cut
## off it flies).
signal prop_cut(caster: int, actor: int, direction: Vector2)
## Sender: actor (a prop's look, as it is drawn: `PropState.stump`). The top of the prop `actor` came off: its `picture`'s
## `region` (art pixels), whose middle was at `at` (world pixels), over the floor at `feet`. Heard by feel, which has it fly.
signal prop_lopped(actor: int, picture: Texture2D, region: Rect2, at: Vector2, feet: float)
## Sender: core/spells, and the cover area (ground cover GC5, rule 4: the status of the cover a body
## stands in, burning grass's burn, by NO_PLAYER). Something that hits nothing gives `target` a status
## (a portal's infusion on the bodies that go through it; burning grass on whoever stands in it):
## Combat applies it as `apply_status` does, with no hit, by its own rules (resist and all).
signal status_requested(caster: int, target: Node, status_id: StringName, duration: float, strength: float)
## Sender: flow. The enemy or boss body `enemy` (an `Actor` with its data, not yet in the tree) is
## about to stand in the room (run generation RG5). Heard by difficulty, which scales its numbers to
## the room's (`Actor.stat_scale`) before its data is applied.
signal enemy_standing(enemy: Node)
## Sender: actor (a body's `Phases`, boss plan OB13). The body `actor` calls the adds `adds` (an
## `EnemyAdds` of its phase in play): the phase's burst as it starts, or one of its waves (`wave`).
## `key` says which of its entries they are (`Phases.adds_key`), for the count of those alive under
## the entry's cap. Heard by flow, which stands them (none for a body it did not stand).
signal adds_requested(actor: int, adds: EnemyAdds, key: int, wave: bool)
## Sender: flow (graveyard GY11). An add of the body `actor` takes the place of the prop `prop` (an `Actor`), which goes at
## once and quietly (no death trigger, no rubble): it wakes (`EnemyAdds.At.PROPS`). Heard by feel, which
## fades its art out as the add rises.
signal prop_woken(actor: int, prop: Node)
## Sender: flow. The boss that was the actor `actor` died and is buried (`EnemyBase.burial`) at `at` (world
## pixels), clear of what its room lays out. Told at Flow's step after its death. Heard by feel, whose drawing
## of it goes down there.
signal boss_buried(actor: int, at: Vector2)
## Sender: ai (an attack that starts, `AttackPlan.raises`, graveyard GY10). `count` broken props of the
## room of the body `actor` rise again now, dealt round its standing players. Heard by flow (nothing in a
## room whose props do not, `RoomBase.regrowth`).
signal props_raise_requested(actor: int, count: int)
## Sender: ai (an attack that starts, `AttackPlan.digs`). The body `actor` digs the prop `dig` names, near the
## place `toward`. Heard by flow, which finds clear ground for it and stands it (nothing with none), and tells the
## body's `Digs`.
signal prop_dig_requested(actor: int, dig: PropDig, toward: Vector2)
## Sender: actor (a body's `Phases` as its phase `phase` starts, `EnemyPhase.props`). The body `actor` has the
## props of its room that `props` names set into a state, in the order and time it says, while that phase lasts.
## Heard by flow, which asks each prop in its turn (`prop_state_requested`), never one that would close on a body.
signal props_set_requested(actor: int, props: PhaseProps, phase: int)
## Sender: actor (a body's `Phases` as a phase starts, `EnemyPhase.tides`). From now on the waves of the body
## `actor`'s room run by `tides`, one after another in turn, the first `RoomTide.LEAVE` seconds after the sea is still, until it dies or others are called. Heard
## by the tide area (nothing in a room that has no tide of its own).
signal tides_called(actor: int, tides: Array[RoomTide])
## Sender: actor (a body's `Phases` as a phase starts, `EnemyPhase.breaks`). The floor of the body `actor`'s room begins
## to give way as `how` says. Heard by flow.
signal floor_break_requested(actor: int, how: FloorBreak)
## Sender: flow (`FloorBreaks`). The floor of room `room`, whose corner is `at` (world pixels), gives way as `how` says and
## has done so for `seconds`: sent as it begins, as a piece cracks or falls, and
## after a restore. Room -1 (the rest empty): every one forgotten.
## For the view only. Heard by feel.
signal floor_breaks_shown(room: int, how: FloorBreak, at: Vector2, seconds: float)
## Sender: actor (its `Phases`, graveyard GY12). The adds of the actor `actor`'s entry `key`
## (`Phases.adds_key`) are let go: those standing crumble, but for an entry's that stays, and those
## still to come do not. Heard by flow.
signal adds_dismissed(actor: int, key: int)
## Sender: flow (boss plan OB13). The body `actor` dies with no hit and nobody's kill: an add whose
## caller died crumbles, or a body bursts into its pieces (`burst_requested`). Heard by combat, which
## takes its health and tells its death as any other (`enemy_died` with NO_PLAYER for a foe of the
## wizards).
signal crumble_requested(actor: int)
## Sender: actor (`Phases`, a phase that bursts: `EnemyPhase.bursts`). The body `actor` bursts into
## the adds of its phase `phase` (an index of its data's `phases`) as that phase's transition ends.
## Heard by flow, which stands them and, if any stood, marks the body `Actor.bursting` and crumbles it
## (`crumble_requested`); if none could stand, the body lives on and never bursts.
signal burst_requested(actor: int, phase: int)
## Sender: flow. The last of the pieces the body `actor` burst into has fallen (`killer` its killer,
## at `position`): the burst's line is finished, and the payoff the body's death held back is due,
## as its data `data` says (its coins, kept by rewards as it burst; its death's stop, combat's; its
## death sound and boss death cue, feel's). Its loot, keys and staffs dropped at the burst.
## A boss with partners is paid the same way, as the last of them falls (`EnemyBase.partners`). Heard by rewards,
## combat, feel and progression (the boss counts as downed from here).
signal burst_paid(actor: int, data: EnemyBase, killer: int, position: Vector2)
## Sender: rewards (connected biomes CB11: a fountain's draw) and player (a potion drunk from the
## inventory, `bag_use_requested`; the owner, 2026-11-19). The actor `actor`
## gains `more_most` most health (and as much health, unless it is down) and is then healed `heal`.
## Heard by combat, which keeps an actor's health: it changes the body's Health and tells a heal as
## any other (`heal_dealt`, by nobody).
signal health_gift_requested(actor: int, heal: float, more_most: float)
## Sender: actor (a boss body's `BossPresence` look, boss plan OB16). The boss `actor` entered play:
## `boss_name` its name for people (`EnemyBase.shown_name`: its `display_name`, else its id in words), `lore` its one line, `marks`
## each phase's health share (`EnemyPhase.health_below`, largest first; none for a phase by time).
## `has_intro` whether its data has an intro (`EnemyBase.boss_intro`, docs/milestones/boss-intro.md):
## then the bar waits for `boss_intro_closed`, and no banner shows.
## Sent once each time its body enters the tree; `boss_health_changed` follows at once. View only:
## heard by the HUD (the boss bar and the entrance banner) and feel (the `boss_intro` cue).
signal boss_shown(actor: int, boss_name: String, lore: String, marks: PackedFloat32Array, has_intro: bool)
## Sender: flow (`BossIntroHold`, docs/milestones/boss-intro.md, rule 2). The boss `actor`'s intro is
## open: the game stands stopped on the room's tick until its last page is turned. `boss_name`
## its title (`BossIntro.title_or`), `lore` as `boss_shown`'s, `intro` its data, `page` the page it is on. `fresh` true as it opens (the
## HUD plays the timeline from the start), false when a snapshot restored it open (the HUD shows that
## page already revealed). View only; heard by the HUD and feel.
signal boss_intro_opened(actor: int, boss_name: String, lore: String, intro: BossIntro, page: int, fresh: bool)
## Sender: flow (`BossIntroHold`). The open intro turned to page `page` (a seat's A,
## `boss_intro_next_requested`). View only; heard by the HUD.
signal boss_intro_paged(page: int)
## Sender: flow (`BossIntroHold`). The boss `actor`'s intro closed: its last page was turned (the game
## goes on from this tick), its boss left, the last seat left or the run ended; `actor` NO_PLAYER after a
## snapshot restored with none open (whatever the HUD shows closes). View only; heard by the HUD (the
## overlay goes, the boss bar comes) and feel.
signal boss_intro_closed(actor: int)
## Sender: flow (`EndingHold`, the wizard's castle CS9). The run's own ending is open: the wizard comes for seat
## `seat`'s wizard; the run's last boss fell at `fell_at` (the world's pixels). `ticks` in already (0 as it opens,
## or where the farewell starts, `EndingBeats.FAREWELL`: `farewell` true, after the wizard himself fell, when nobody is taken),
## `fresh` true only as it opens: sent again, not fresh, when he comes for another (the first left) and after a snapshot
## restored it. Heard by feel, which plays it, the HUD, and rewards (what the boss dropped is the party's).
signal ending_opened(seat: int, fell_at: Vector2, ticks: int, fresh: bool, farewell: bool)
## Sender: flow (`EndingHold`). The ending came to beat `beat` (`EndingBeats`). View only; heard by feel and the HUD.
signal ending_beat_told(beat: int)
## Sender: flow (`EndingHold`). The ending is over, played out or skipped, or its run is gone (and after a snapshot
## restored with none open). View only; heard by feel and the HUD.
signal ending_closed()
## Sender: actor (`BossPresence`, boss plan OB16). The shown boss `actor` has `health` of
## `max_health` now (a hit, a heal, a player joining or leaving, a snapshot put back). View only;
## heard by the HUD.
signal boss_health_changed(actor: int, health: float, max_health: float)
## Sender: actor (`BossPresence`). The health of the shown boss `actor` stands at a phase's mark and waits there while it
## makes its big attack (`EnemyPhase.health_waits`), or waits no more (`waits` false); told after each `boss_shown` too.
## Heard by the HUD, and by coop (nobody is helped up while it waits).
signal boss_health_waits(actor: int, waits: bool)
## Sender: actor (`BossPresence`, boss plan OB16). The shown boss `actor` is out of play: it died
## (its `died`, beside combat's `enemy_died`) or its body left the tree (the room or the run ended).
## Once for each `boss_shown`. View only; heard by the HUD.
signal boss_hidden(actor: int)
## Sender: actor (`BossPresence`). What the shown body `actor` (a boss's, or one with a bar only) resists of each
## element, by `ActorStats.ELEMENTS`' place (below 0 a weak spot, 0 neither), after each `boss_shown` and `bar_shown`;
## `foe` its enemy's id, which the save remembers the signs found by. View only; heard by the HUD, which shows only
## those found out (docs/milestones/resistances.md).
signal boss_elements_told(actor: int, foe: StringName, resists: PackedFloat32Array)
## Sender: actor (`BossPresence`). A hit of `element` did more or less to the shown body `actor` (the enemy `foe`) for
## what it resists or is weak to, whoever's it was: once an element each time the body is shown, never for an element it
## neither resists nor is weak to. View only; heard by the HUD (the sign on its bar, and the save that remembers it).
signal boss_element_struck(actor: int, foe: StringName, element: StringName)
## Sender: actor (`BossPresence`). An enemy that is no boss but shows a bar (`EnemyBase.shows_bar`: a
## burst's pieces) entered play: its id, its name for people and its marks, as `boss_shown`, with no
## banner and no entrance cue. Its health follows on `boss_health_changed` and it goes with
## `boss_hidden`, as a boss's. View only; heard by the HUD's bars.
signal bar_shown(actor: int, bar_name: String, marks: PackedFloat32Array)
## Sender: feel (`drawn_bosses.gd`). The body `actor`, which has a bar (`boss_shown`, `bar_shown`), is drawn
## in `box` of this machine's screen now: its corner and size as shares of the screen (0 to 1), empty when
## none of it is in the picture. Sent as it moves. View only; heard by the HUD's bars, which go see-through
## over it.
signal boss_drawn(actor: int, box: Rect2)
## Sender: combat. `enemy` died; the actor `killer` landed the last hit (or NO_PLAYER). `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal enemy_died(killer: int, enemy: Node, position: Vector2, shot: int)
## Sender: actor (hub rework HR-H2, docs/milestones/hub-rework.md, "Holes" 4). The actor `actor` (its
## id) ended a move over a hole and falls now, for `HoleRules.FALL_SECONDS` (`Actor.fall_left`); while
## it falls it is down to everything that asks. Heard by nobody in the game yet (Feel draws a fall from
## the body's state, `FallLook`, so a machine that joins mid-fall draws it); tests hear it.
signal body_fell(actor: int)
## Sender: actor (HR-H2). The wizard `actor` (its id) came back from a fall at `at` (its last ground),
## having paid its fall's cost (Combat). Anything else that falls dies instead (`enemy_died` for a
## foe). Heard by nobody in the game yet; tests hear it.
signal body_returned(actor: int, at: Vector2)

## Sender: combat. A barrier on the actor `actor` (shield charges from the card with `tag`) stopped a hit at `position`. Heard by core/spells and feel.
signal shield_blocked(actor: int, position: Vector2, tag: int)
## Sender: combat. The actor `actor`'s full stagger meter dazes it (gameplay/combat/README.md, "Stagger"; a kind of body that dazes: a boss, a mini boss): it acts no more for `seconds`, then its meter empties. Its winding casts were broken first (`cast_interrupted`). Heard by gameplay/feel (the `dazed` cue; the daze is drawn from Combat's view while it lasts).
signal actor_dazed(actor: int, seconds: float)
## Sender: combat. The stagger meter of the actor `actor`, of a kind whose meter is told (`StaggerKind.told`: a wizard, a boss), changed: `share` of it is full (0 to 1), the next wind-up is broken at `mark_share` of it (0 to 1), and `dazed` while a daze holds it. Sent as a hit fills it, as it is emptied, and as it drains by a step of `CombatStagger.TOLD_STEP` of it. For looks only. Heard by hud (the corner panel's and the boss bar's stagger lines).
signal stagger_changed(actor: int, share: float, mark_share: float, dazed: bool)
## Sender: combat. The barrier on the actor `actor` changed: it now blocks `charges` more hits for `seconds` more (0 and 0: it is gone), from the card with `tag`. `way` is the way the hit a block stopped flew (zero when no block changed it: given, grown, run out or cleared), `radius` the actor's hurt circle. For looks only (feel draws the barrier). Heard by feel.
signal barrier_changed(actor: int, charges: int, seconds: float, tag: int, way: Vector2, radius: float)
## Sender: combat. A hit of the actor `caster` with `tag` killed `target` at `position`. Heard by core/spells (on kill). `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal kill_landed(caster: int, target: Node, position: Vector2, tag: int, shot: int)
## Sender: combat. The actor `actor` took `amount` damage at `position` from a hit with `tag` (a spell's tag, whose `SpellTag.caster_of` is the actor that cast it; 0 for contact damage and a reaction's damage) of kind `kind` (`&"shot"`, `&"ray"`, `&"swing"`, `&"cut"`, `&"burst"`, `&"reaction"`, `&"status"`; a burn tick is not a hit, so it is not sent here). Heard by core/spells (on hurt: the hurt actor's own carriers fire) and gameplay/actor (a prop's `hit` triggers).
signal actor_hurt(actor: int, amount: float, position: Vector2, tag: int, kind: StringName)
## Sender: combat. A hit of the actor `caster` with `tag` on `target` at `position` set off the reaction `reaction_id`. Heard by core/spells (on reaction); feel keeps `reaction_triggered`. `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent.
signal reaction_landed(caster: int, reaction_id: StringName, target: Node, position: Vector2, tag: int, shot: int)
## Sender: combat. A reaction that runs from the body a hit of the actor `caster` with `tag` set it
## off to another body (Current: CONDUCT) struck `target` as that hit's (the owner, 2026-11-25),
## whatever carrier the hit was (a shot, a beam, a swing, the floor's strike). Heard by core/spells:
## a Siphon on that spell pays for a foe struck so, as for its own hits.
signal reaction_struck(caster: int, reaction_id: StringName, target: Node, tag: int)
## Sender: core/spells. The actor `caster` gets a barrier of `charges` blocked hits for `seconds` (shield on a dash, a teleport or the caster); the card has `tag`. Heard by combat.
signal wizard_shield_requested(caster: int, charges: int, seconds: float, tag: int)
## Sender: core/spells. A card of the actor `caster` (magnet) pulls every enemy within `radius` of the line from `position` to `to` toward its nearest point on it at `strength` pixels per second (a shot's: `to` is `position`; a beam's: one piece of its path); the card has `tag`. Heard by combat.
signal pull_requested(caster: int, position: Vector2, radius: float, strength: float, tag: int, to: Vector2)
## Sender: core/spells (a black hole, every step it lives). A well of the actor `caster` pulls every foe of its team whose body is within `reach` of `position` toward it, at `core_strength` pixels per second at its middle falling in a straight line to `edge_strength` at `reach`; where another pull reaches a body in the same step, the stronger there wins (a tie: the last sent). The card has `tag`. Heard by combat (`Combat.pull_well`).
signal well_pulled(caster: int, position: Vector2, reach: float, core_strength: float, edge_strength: float, tag: int)
## Sender: core/spells (a black hole, every step it lives but its freeze; docs/milestones/black-hole-carrier.md H8). A well of the actor `caster` swallows every breakable prop (`PropBase.swallowable`: not `invincible`, no `role`) standing in a state it can be hit in whose middle is within `reach` of `position`. `shot` is the projectile manager's row of the hole's shot, `tag` its card's. Heard by actor (each prop's `PropStateTriggers`: a prop in reach sends `prop_swallowed` and is gone, with no death trigger).
signal well_engulfed(caster: int, position: Vector2, reach: float, tag: int, shot: int)
## Sender: actor (a prop's `PropStateTriggers`, H8). The prop `prop` (its node, still in play until the tick's close) fell into the well of the actor `caster` at `position` (the hole's middle) and is gone: no death trigger, no rubble. `health` is its most health (what it feeds the hole). `tag` and `shot` are the hole's, as `well_engulfed` gave them. Heard by core/spells (the hole's tally, `CarrierBlackHole.hole_fed` and `hole_eaten`) and feel (the prop drawn falling in and shrinking, `swallowed_props.gd`).
signal prop_swallowed(caster: int, prop: Node, position: Vector2, health: float, tag: int, shot: int)
## Sender: core/spells. A carrier of the actor `caster` with `possess` hit the actor `target` (an actor id): the caster's controller is to possess it for `seconds`; the card has `tag`. One per hit. Heard by actor (the Possession rule).
signal possess_requested(caster: int, target: int, seconds: float, tag: int)
## Sender: core/spells (Reel). A carrier of the actor `caster` hit the body `target`, which is to be drawn in to it by cards of `strength` in all (the mass it draws all the way); `tint` and `look` are the spell's. One per hit. Heard by combat (`CombatReels`).
signal reel_requested(caster: int, target: Node, strength: float, tint: Color, look: int)
## Sender: core/spells (Second Chance). A hit of the actor `caster`'s spell killed `target` at `position` (its node still in play while this is sent): it is to get up again as a ghost on the caster's side for `seconds`. One per kill. Heard by ai (Entities, `Risen`), which says who rises.
signal ghost_requested(caster: int, target: Node, position: Vector2, seconds: float)
## Sender: core/spells (the whip). The lash of the actor `caster` cracked at `at` and has struck `struck`, the first body on its line (null: none, or a wall). One per lash, after its hits. Heard by actor (the caster's `Hooks`).
signal lash_struck(caster: int, struck: Node, at: Vector2)
## Sender: core/spells (Plow, boss plan OB11). The body `target`, which a carrier of the actor `caster`'s card `tag` carried, is no longer carried: `pinned` against a wall (it takes the pin its hit armed, and `carrier`, the actor id of the body that carried it, or -1 for a shot, ends its dash there), or let go with a shove along `way` (zero: none, it slipped off or was dropped). One per carry. Heard by combat (the pin and the shove) and actor (the carrier's Mover, for its own id).
signal carry_ended(caster: int, target: Node, carrier: int, way: Vector2, pinned: bool, tag: int)
## Sender: actor. A controller now possesses the actor `actor` (it drives it, or a puppet copies it); `caster` is that controller's home body (the body that cast `possess` when it has none). Heard by feel (a ring in the caster's ramp and the sound `possess`).
signal possess_started(caster: int, actor: int)
## Sender: actor. The possession of the actor `actor` by the controller whose home body is `caster` ended (time up, the actor down or dead, a newer possession); the actor has its own controller back. Heard by feel (a ring going out).
signal possess_ended(caster: int, actor: int)
## Sender: combat. Just before `damage_dealt`: the hit of the actor `caster` on `target` for `amount` is of `kind` (`&"shot"`, `&"ray"`, `&"swing"`, `&"cut"`, `&"burst"`, `&"reaction"`, `&"status"`, and `&"heal"` for a heal). A wizard's contact hit counts as `&"shot"`. A wizard hit by their own spell has `caster` equal to their own actor id. Heard by feel. `shot` is the projectile manager's row of the shot it is about (`Projectiles` slot), -1 for none (a ray, a strike, contact damage): read the shot from it while the event is sent. `card` is the carrier card whose hit it is (`HitProfile.card`, so Feel sounds a carrier's own `hit_sound`), `&""` for a hit of none (contact, a fall, a reaction, a status, a heal, a blast's strike, a zap's arc).
signal hit_landed(caster: int, target: Node, amount: float, position: Vector2, kind: StringName, shot: int, card: StringName)
## Sender: combat. A heal hit of the actor `caster` gave `target` (any actor, friend or foe) `amount` health at `position`. Heard by player and feel.
signal heal_dealt(caster: int, target: Node, amount: float, position: Vector2)
## Sender: actor (its `DamageNumbers` look, props W5). A hit on the actor `actor` shows its number: `amount` rising `rise` pixels from `position` (world pixels, above its hurt shape) for `seconds`, at `size` times the plain text. `kind` is `NUMBER_HIT` (in the colour of the element `element`, white for `&""`), `NUMBER_HEAL`, `NUMBER_SPARED` (a hit that took nothing: an invincible actor, the hub), or `NUMBER_WEAK` and `NUMBER_RESISTED` (it did more or less for what the actor is weak to or resists; `element` is that element). View only; heard by feel, which draws every actor's numbers in one place.
signal damage_number_shown(actor: int, position: Vector2, amount: float, element: StringName, kind: StringName, rise: float, seconds: float, size: float)

# --- Players ----------------------------------------------------------------

## Sender: player. `player` has no health left.
signal player_downed(player: int)
## Sender: player. `player` was revived by `reviver`.
signal player_revived(player: int, reviver: int)
## Sender: coop. `player` is downed and being revived: `progress` (0 to 1) is how far the hold has got. Sent when it changes (so every frame while a revive fills or drains); 0 means the revive stopped or is done.
signal revive_progress(player: int, progress: float)
## Sender: player. The health of `player`'s own wizard, the whole-number mana of its staff on show (`Caster.current`; every staff has its own pool), or which staff is on show changed (also while the seat drives another actor or an enemy drives the wizard), or the wizard appeared. Carries all the numbers so a listener never has to ask.
signal player_stats_changed(player: int, health: float, max_health: float, mana: float, max_mana: float)
## Sender: player. The whole-number mana of staff `staff` (0-3) of `player`'s own wizard changed, or the wizard appeared: that staff's own pool (owner, 2026-11-01). Heard by the builder (the viewed staff's bar and mana shares).
signal staff_mana_changed(player: int, staff: int, mana: float, max_mana: float)
## Sender: player. All the staffs of the body `player`'s HUD is about are shut for `left` more seconds of `whole`: it is a sheep (`Polymorph`, gameplay/actor/README.md). Sent every tick while they are, and once with 0, 0 as they open. Heard by hud (the corner panel's tiles).
signal staffs_shut(player: int, left: float, whole: float)
## Sender: player. Staff `staff` (0-3) of `player`'s shown body has a sigil that began (`on`) or stopped
## holding, so it casts by itself (staff-language L4; `Caster.sigil_holds`), or the body appeared. Heard
## by hud (the corner panel's staff row glows).
signal staff_sigils_live(player: int, staff: int, on: bool)
## Sender: coop. `player` joined the game.
signal player_joined(player: int)
## Sender: coop. `player` left the game.
signal player_left(player: int)

# --- Run and rooms ----------------------------------------------------------

## Sender: run. A run began with `player_count` players.
signal run_started(player_count: int)
## Sender: run, on `run_outcome_reached` (run loop RL9): the run is over; `victory` is true if the players won. Sent before the restart to the hub clears the run (Entities clear their totems and souls on it); `run_summary_told` follows.
signal run_ended(victory: bool)
## Sender: flow. A run of the run definition `run_id` (content/runs) begins, on the run's fresh
## state (its seed dealt; run generation RG3), for `players` players (the seats joined at its start,
## the same on every machine and in every replay; RG5). Heard by run, which makes the run's biome map
## (connected biomes CB8) and answers with `run_room_filled` for every room, then `run_biome_chosen`.
signal run_begun(run_id: StringName, players: int)
## Sender: flow. The run that comes next: told as the hub stands, each time its run or its players change,
## and as the party departs. `run_begun` will come with the same `run_id` and `players`, unless one of them
## changes after it or the departure is called off. Heard by run, which makes
## the run's world ahead (gameplay/run/world_ahead.gd), and by hud (the journey's pictures); it changes nothing the simulation reads.
signal run_foreseen(run_id: StringName, players: int)
## Sender: hud (the main menu). The party gathers to go on with a saved run of `run_id` (`&""`: no more). Heard by hud (the
## journey, which has its pictures loaded meanwhile). View only.
signal saved_run_foreseen(run_id: StringName)
## Sender: run, in answer to `run_begun` (connected biomes CB8). Room `room` of the run's biome map
## (by number, 0 the start room) holds the fight `enemies` (enemy and boss ids, one per body; none: no
## fight), `scale` times harder than the run's first room with one player (run generation RG5: its
## depth and the run's players, the run definition's `scaling`), its enemies coming in groups of
## `group` cost (0: the whole list at once), the next when the cost still standing or spawning in the
## room drops to `refill_at` or below, the bodies of a group `stagger` seconds apart (enemy spawning
## EA4: plain costs, the run works them out from its biome's `SpawnRules` shares at the room's scaled
## budget). `elites` (connected biomes CB11, decision 24), by the same index as `enemies`: the card
## an elite enemy gets in its staff, empty for one that is no elite (an empty list: none is).
## `elite_staffs` (docs/milestones/run-loop.md, RL5b), by the same index: each elite's rolled staffs, an
## Array of plain values (`StaffRow`s: head, numbers, name, cards and sigils; `EliteStaffs`, by the room's
## depth, under `staff_roll_elite`, keyed by the room, counted by the elite staffs filled), an empty
## Array for one that is no elite; it fights with exactly those staffs and now and then drops one of them as it was.
## `loot_scale` (open-world OW2, decision 10): how much richer its drops are, a plain number, 1 for
## most rooms, the biome's `MapRules.off_way_loot` for a fight off the way to the boss (its card
## budget times it, its cards' tiers a step richer above 1), 0 for a room whose foes drop no cards (a
## chamber run's, docs/milestones/chamber-runs.md).
## Sent for every room before `run_biome_chosen`, and again for a room filled anew (`run_refill_requested`).
## Heard by flow (the room's `RoomFight`) and rewards
## (the drops' budget).
signal run_room_filled(room: int, enemies: Array[StringName], scale: float, group: int, refill_at: int, stagger: float, elites: Array[StringName], elite_staffs: Array, loot_scale: float)
## Sender: run, in answer to `run_begun`, after the rooms' `run_room_filled` and before
## `run_biome_chosen` (meta progression MP8: the folk's cage). The prop `prop` (a `PropBase` id,
## registry folder `props`) stands in room `room` (its world-wide number) besides what its layout
## places, from the first time the room is entered. Heard by flow, which keeps it as the run's state and
## stands it then, on clear ground above the room's middle.
signal run_prop_placed(room: int, prop: StringName)
## Sender: run, in answer to `run_begun`, after every room's `run_room_filled` (connected biomes
## CB8). The run's biome map, `map`: a `BiomeMap` (gameplay/run; typed here as what it extends, since
## core names no area's class), a copy of the run's own. Heard by flow, which keeps a copy as its
## world's state and lays it. None comes when the map could not be made.
signal run_biome_chosen(map: RefCounted)
## Sender: flow, as the run's own ending opens: who did best in the run? Heard by run, which answers at once with
## `run_best_told`.
signal run_best_asked()
## Sender: run, in answer to `run_best_asked`: the seats that took part, the one that dealt the most damage first
## (equal: the lower seat first). Heard by flow while it asks.
signal run_best_told(seats: PackedInt32Array)
## Sender: flow. The room a fight of the biome stands in is `scale` times harder than the run's first
## room with one player (`run_room_filled`'s scale), sent before each enemy of the room's fight
## stands (two fights at once each stand at their own). Heard by difficulty, which scales every enemy
## and boss that stands then (`enemy_standing`).
signal run_room_scaled(scale: float)
## Sender: flow. The depth level of the room whose enemy is about to stand (`BiomeMap.level_of`: its
## scale with one player, by its depth only; the owner, 2026-11-19), sent with `run_room_scaled`.
## Heard by difficulty, which keeps it on each enemy (`Actor.room_level`) for its aim (`AimTuning`).
signal run_room_leveled(level: float)
## Sender: flow. The world's room `room`, just entered for the first time (after its `room_entered`), is of the
## run's `place`th place, from 1 in the order the party enters them (a chamber run's level, a world's biome; a
## pocket world is no further place: of the last one entered). Heard by rewards: the staffs found there grow with it (`StaffGrowth`).
signal run_place_told(room: int, place: int)
## Sender: flow. How much harder the foes of the place the room lies in hit (`RunScaling.per_place`): its bosses, its
## elites and the others, sent with `run_room_scaled`. Heard by difficulty, which puts it on each that stands
## (`Actor.harm`).
signal run_place_harmed(bosses: float, elites: float, others: float)
## Sender: run (connected biomes CB10, "Run stats"). The run's own changes of the run stats
## (`RunStats`: its definition's rule changes of the `RUN_STAT` target whose flags the run's
## unlocks hold, in order; empty for none), as a run begins (`run_begun`), before its rooms' fights
## (`run_room_filled`). Every player's stats are these, then their relics'. Heard by rewards.
signal run_stats_ruled(changes: Array[StatChange])
## Sender: flow. The world's room `room` goes, before anything of it goes: what was cast in it ends
## quietly with it. Heard by core/spells (`leave_room`: carriers, holds, waiting launches and moves
## end; builds stay). A biome's party never leaves a room as a whole, so it is sent only as a
## world goes, for ALL_ROOMS (connected biomes CB3); the hub's is FIRST_ROOM.
signal room_left(room: int)
## Sender: flow. The players entered the room `room_id` (its template), the world's room `room`
## (`FIRST_ROOM`, ...): the hub's room, a biome's each room the first time a wizard steps into
## it (its start room as the biome starts). Entering FIRST_ROOM is entering a new world (see
## FIRST_ROOM); never sent by a restore.
signal room_entered(room_id: StringName, room: int)
## Sender: flow. A snapshot was restored into a run: the game stands in the run `run_id` now, its first
## room `room_id`, whatever this machine showed before (a friend's machine that comes into a run under way
## was in a hub of its own), and `run_begun` and `room_entered` are never sent by a restore. For the view
## only. Heard by hud (the menus and the keepers that ask whether a run goes on) and feel (the first room's
## light and ambience).
signal run_restored(run_id: StringName, room_id: StringName)
## Sender: flow (`_lay_out`, ground cover GC2; a biome's pieces as `BiomeWorld` lays them, connected
## biomes CB3: every room and bridge, `room` its number, FIRST_ROOM first). The room `room_id` was
## laid out: `layout_root` is the
## layout the game shows, built and read but not yet in the tree, its placements and zones still in it
## (the cover's fields). Sent whenever a room is laid out: a run's start, each room entered, and a
## snapshot restored into another room (`Flow.rebuild_derived`); a restore into the room shown sends
## nothing. Heard at once, before the placements and zones are taken out: a listener works out what it
## needs from it then, or in a slice it adds (`TreeLater.add_slice`) (`CoverLayout.of`) and keeps neither the node nor anything in it. It changes no
## state. Heard by the cover area and feel (GC3, GC5). One listener draws onto it: Feel's ground
## (connected biomes CB4, gameplay/feel/ground/ground_layout.gd) puts the ground drawn from a mirrored
## room's shape on its `Floor` (textures) and makes its rims' and drips' mote lines again (an unmirrored
## room keeps its baked art, which is that drawing); so no listener reads
## the `Floor`'s art or its mote lines here (they read the walls, holes and places, which it leaves).
## In a biome the layout is placed where the piece stands (its `position`, and its mirroring's meta,
## `PieceShape.GROUND_MIRROR_META`), and one room's cover is played (Cover's, FIRST_ROOM's; CB3).
signal room_built(room_id: StringName, room: int, layout_root: Node)
## Sender: flow (open-world OW10a, docs/milestones/open-world.md, "Laid around the players"). A biome's
## piece `room` (a room, or a bridge after the rooms) freed before was laid again round the players
## (`BiomeWorld.lay_pieces`, at a tick's boundary or after a restore): `layout_root` is its layout
## built again from its template and mirroring, at its place, its placements and zones still in it,
## as `room_built` hands it. Its first laying was announced with the biome's (`room_built`, once a
## piece): this tells only the parts that lay something onto the node or keep it (Feel's ground and
## decals, the unseen rooms' layouts, the cover area's binding) to do so again. It changes no state.
## Heard by feel and cover.
signal piece_laid(room_id: StringName, room: int, layout_root: Node)
## Sender: flow (open-world OW10a). A biome's piece `room` is freed (out of every party body's reach
## and asleep for `PieceLaying.UNLAY_TICKS`): its layout node goes right after this is heard, so a
## listener drops what it keeps of it (the unseen rooms' layouts, Feel's waiting looks for it). Its
## state stays in every area. Heard by feel.
signal piece_unlaid(room: int)
## Sender: flow (open-world OW10a). The world's biomes' areas (world pixels, by biome; empty: none,
## the hub and a row run), as a biome is laid and after a restore: the Items area keeps the cap of
## the foes' drops lying a biome (`LOOT_LYING_MOST`), the biome a row lies in by its position. The
## map's, not state. Heard by items.
signal biome_areas_told(areas: Array[Rect2])
## Sender: flow (docs/milestones/wizard-boss.md). Who meets the party after the run's last boss (`BiomeMap.last_foe`, its
## `EnemyBase.id`; empty: nobody, and the run's own ending may come), as a world is laid or left and after a restore. The
## map's, not state. Heard by feel: no ending follows him, so its pictures are not loaded.
signal last_foe_told(who: StringName)
## Sender: flow (`LastFightDoor`; docs/milestones/wizard-boss.md). Whether a wizard is near the door that leads to the run's
## last boss's fight while somebody follows that boss (`last_foe_told`), and the middle of its mouth's lower edge in world pixels. Sent
## as it changes, and (false, zero) as the map goes and after a restore. For the view only. Heard by hud (the line at that door,
## `hud/panels/last_door_line.gd`).
signal last_fight_door_shown(standing: bool, at: Vector2)
## Sender: flow (open-world OW11b, `WorldJoins`). The joins between a world's biomes as they stand:
## `sealed` the pieces (the world map's numbers, rooms then bridges) of the main joins still sealed
## (their near biome's boss alive), `mouths` their mouths in the world (two a sealed piece, in its
## order), `hidden` the pieces of the hidden joins not shown yet (on no map, never drawn); told as it
## changes and `again` after a restore or a world begun (empty lists: no joins, the hub, a row run, a
## world of one biome). The map's and Flow's state, never read back. Heard by feel.
signal world_joins_shown(sealed: PackedInt32Array, mouths: Array[Rect2], hidden: PackedInt32Array, again: bool)
## Sender: flow (the wizard's castle, `WorldJoins`). The door of the world's last place and the bosses it
## waits for: it leaves room `room` by its mouth `mouth` (world pixels), `way` out of the room; `down` one a
## boss outside the last place, in the places' order: 1 once it has fallen (all of them: the door is open).
## Told as a boss falls and `again` after a restore or a world begun (`down` empty: a world without a last
## place, or none). Never read back. Heard by feel (a skull a boss, `boss_skulls.gd`).
signal last_door_shown(room: int, mouth: Rect2, way: Vector2, down: PackedByteArray, again: bool)
## Sender: player (open-world OW13, a rift shard's use: the inventory's use or a d-pad arm, an item
## whose use `ItemUse.opens_pocket`). The actor `actor` used one `kind` `id` (taken from its bag) to
## open a pocket world's portal where it stands, `place` (world pixels). Heard by flow, which opens one
## at its step (`pocket_opened`), or, where none may open (out of a run, off a room, inside a pocket,
## every shard's pocket opened already), lays the item back down at `place` (`loot_drop_requested`)
## and says why (`inventory_refused`).
signal pocket_open_requested(actor: int, place: Vector2, kind: StringName, id: StringName)
## Sender: flow (open-world OW13, `PocketWorlds`). The pocket world of `source` (a secret room's
## world-wide number, else a rift shard's: -1 for the first opened, -2 the next) opened its portal at
## `place` (in the world node's own pixels, as `biome_areas_told`'s areas): once a pocket. Heard by
## the bots' playtest (its timing); the view draws the portals from `pocket_portals_shown`.
signal pocket_opened(source: int, place: Vector2)
## Sender: flow (open-world OW13). The pocket world of `source` closed for good (its last room
## cleared and no wizard's body in it): its portals are gone, and whatever lies on the ground in its
## `area` (the world node's own pixels, as `biome_areas_told`'s) with it. Once a pocket. Heard by
## items (the ground there dropped) and rewards (a chest left unopened there gone).
signal pocket_closed(source: int, area: Rect2)
## Sender: flow (open-world OW13). The pocket worlds' portals as they stand: by open pocket its
## `sources`, and its portals' places (the world node's own pixels; its entrance first, then one a
## pocket room: its way out) from `ends[p - 1]` (0 for the first) to `ends[p]`; `ready` 1 where the portals may be
## walked into (0 while its pocket's room is sealed: a way out waits for the fight). Told as it
## changes and `again` after a restore or a world begun (empty lists: none open). Flow's state, never
## read back. Heard by feel (each portal opens and closes in stepped frames).
signal pocket_portals_shown(sources: PackedInt32Array, places: PackedVector2Array, ends: PackedInt32Array, ready: PackedByteArray, again: bool)
## Sender: core/spells (ground cover GC5, rule 5). An element of a spell touched the floor: `element`
## (a card id, &"fire") within `radius` of `at`, by the actor `caster` (NO_PLAYER for none). Sent
## where a blast or a pulse's ring goes off, as a pool lies and on each of its ticks
## (`SpellLimits.POOL_TICK`), and where a shot ends (a hit that spends it, its life, a wall); never
## by a shot in flight (decision 1). One event per element of the spell, in its infusions' order.
## Heard by the cover area, which queues it and fires the `element` triggers of the cells inside the
## circle at its next step (the cells it moves remember who lit them: `caster` and `tag`, the
## spell's, 0 for none: the floor's first slice, docs/milestones/floor.md), and by the element locks
## and secret rocks (Flow) and their looks. Spells knows nothing of cover.
signal floor_touched(caster: int, element: StringName, at: Vector2, radius: float, tag: int)
## Sender: core/spells, once after a tick's steps in which an element touched the floor (outside a tick
## at each), for looks only: every `floor_touched` of the tick, in order. The arrays are Spells' own:
## read them while it is sent. Heard by Feel (the water's rings, a secret rock's glow).
signal floors_touched(elements: Array[StringName], points: PackedVector2Array, radii: PackedFloat32Array)
## Sender: core/spells (the floor's first slice, docs/milestones/floor.md; the owner, 2026-11-25:
## everything touches the floor as it passes). What passed over the floor since the last, at the end
## of Spells' step when anything did (a beam or a swing launched later in a tick touches as it starts
## and is sent with the next tick's): entry n is the element `elements[n]` over the one cell under
## `at[n]`, by the actor `casters[n]` with the spell of `tags[n]`: every live shot of an element as it
## enters a new cell (`Projectiles.trail_slot`, in slot order), then a beam's end, a dash's way and
## a swing's tip, in their steps' order. One entry an element. The arrays are Spells' own, written in
## place: read them while it is sent. Heard by the cover area and by flow's dark ways (a lamp a fire or
## lightning shot passes over is lit, open-world OW5b, `BuildGates`); a lock or a secret rock opens to
## `floor_touched`, never to a shot passing.
signal floor_passed(casters: PackedInt32Array, tags: PackedInt64Array, elements: Array[StringName], at: PackedVector2Array)
## Sender: gameplay/tide. What a wave's `element` left on the floor of room `number` goes from the cell
## under each of `at` (the sea draws back from a row of cells). A cell an actor's own touch has wetted
## or renewed keeps it, and one that is something else by now (ice, live) goes once it is water again.
## The array is the tide's own: read it while it is sent. Heard by the cover area, at once,
## and by Feel, which breaks that water up as the sea's.
signal floor_drained(number: int, element: StringName, at: PackedVector2Array)
## Sender: core/spells (open-world OW5b). A spell that shoves (a modifier of `GateRule.PUSH_BEHAVIOURS`
## or a hit's knockback of `GateRule.PUSH_LEAST` or more) went off within `radius` of `at`, by the
## actor `caster` with the spell of `tag`: wherever its elements would touch the floor
## (`floor_touched`: a blast, a pulse's ring, a slam's or a leap's strike, where a shot ends), once, of
## any element or none. `pull` when it draws toward `at` (Pull). Heard by flow (a heavy block slides a
## cell, `BuildGates`).
signal floor_shoved(caster: int, at: Vector2, radius: float, pull: bool, tag: int)
## Sender: core/spells (open-world OW6). A spell of any element or none struck the floor within
## `radius` of `at`, by the actor `caster` with the spell of `tag`: once wherever it would touch the
## floor (`floor_touched`'s places: a blast, where a shot ends, a carrier's spill) and where a carrier lands
## that touches nothing of its own (a slam's impact, a swing's tip, a dash's end, a beam's end). Heard by
## flow (a puzzle room's mirror turns, `PuzzleRooms`).
signal floor_struck(caster: int, at: Vector2, radius: float, tag: int)
## Sender: the cover area (the floor's first slice). A body standing in cover whose state strikes
## (`CoverState.strike_element`: live water) is struck by `element` for `damage`, as the hit of the
## actor `caster` with the spell of `tag` that lit the cell (NO_PLAYER and 0 for none). Heard by
## Combat, which strikes it as a spell's hit of that element (its reactions: Current on a soaked
## body; its kills `kill_landed` with `tag`), and core/spells (a Siphon on that spell refunds).
signal floor_strike_requested(caster: int, target: Node, element: StringName, damage: float, tag: int)
## Sender: the cover area (ground cover GC5, rule 6). The cells `cells` of the cover of room `room`
## (the piece's number, as `room_built` gave it: connected biomes CB3b; its `CoverLayout`'s cell
## indices) are now in the states `states` (each an index in its kind's
## `CoverKind.states`; 0 at rest), one event a tick with that tick's changes; after each
## `room_built`, every cell not at rest once (a machine that joins mid-fire draws the fire), and after
## a restore every cell whose state the view was last told otherwise. Read the arrays while it is
## sent; they are reused. Heard by feel (the tufts' look, `cover.gd`).
signal cover_changed(room: int, cells: PackedInt32Array, states: PackedInt32Array)
## Sender: the cover area (the gardens' flower beds, docs/milestones/castle-gardens.md). `lends` says
## which cells of room `room` lend an element to the spells that cross them; it is the cover area's own,
## kept up to date as its cells change (read only), sent when the room is laid and again after a restore.
## Null: the room lends nothing any more. Never sent for a room with no cover that lends. Heard by
## core/spells (`SpellBeds`).
signal floor_lends_told(room: int, lends: FloorLends)
## Sender: core/spells (`SpellBeds`). A shot took `element` from the floor it crossed or started on at `at`
## (a flower bed's), on top of what it had; not one that falls from the sky, nor a spell with no shot. Once a
## tick an element, for the first shot that does. Heard by
## feel (the element's chime, `element_sounds.gd`).
signal element_lent(element: StringName, at: Vector2)
## Sender: ai (an actor's brain; ground cover GC7, rule 8). The actor `actor` looks at where the floor
## within `reach` of `at` would harm a body standing on it: the cover area fills `sight` at once
## (`CoverSight`: a window of the room's cover cells, each marked where its state gives a status, as
## burning grass does). Heard by the cover area; heard by nobody, or in a room with no cover, `sight`
## stays empty (every cell safe). An ask with its answer, so the AI never calls the cover area.
signal cover_danger_looked(actor: int, at: Vector2, reach: float, sight: CoverSight)
## Sender: ai (an attack that rides a wave, `AttackPlan.on_wave`). The actor `actor`, standing at `at`, looks out for
## the next wave, or the flow area (no actor) whether waves reach the floor a portal home would open on: the tide area fills `look` at once (`TideLook`); in a room with no tide it stays empty.
signal tide_looked(actor: int, at: Vector2, look: TideLook)
## Sender: the tide area (BJ1, docs/milestones/third-place.md). The foam of a wave of `tide` set out in
## room `room` `seconds` ago: 0 as it does, more after a restore. Its lanes, `RoomTide.CELL` wide, are
## counted along `along` from `corner`, and each runs `reaches[lane]` pixels along `inland`; the wave
## itself follows at the tide's `warn`, at its `speed` (`tide_moved` has its time). Heard
## by feel (`tides.gd`) and a line's look (`LineLook`). A sea at rest is told with no lanes, after a restore and as
## a boss stands up in its room.
signal tide_told(room: int, tide: RoomTide, corner: Vector2, inland: Vector2, along: Vector2, reaches: PackedFloat32Array, seconds: float)
## Sender: the tide area, each tick of a wave coming in: it is `seconds` old now, by the game's own
## time (which a hit stop holds), so what is drawn is where it pushes. Heard by feel (`tides.gd`).
signal tide_moved(room: int, seconds: float)
## Sender: the tide area, each tick a body stands in a wave. `target` is carried along `way` (a unit
## step) at `speed` pixels a second, less for a heavier body. Heard by Combat, which raises its push that
## way to that speed and never past it, so a wave does not add up tick by tick.
signal body_washed(target: Node, way: Vector2, speed: float)
## Sender: core/loading. Work before playing has begun behind the loading screen (`Loading.run`;
## Flow runs `play_tasks` on Play). Heard by hud, which shows the screen until `loading_finished`.
signal loading_started()
## Sender: core/loading; flow, as a departure's world is made. `done` of the load's `total` units are done (the
## screen's bar). Heard by hud.
signal loading_progressed(done: int, total: int)
## Sender: core/loading. The load is over (done, or cancelled). Heard by hud.
signal loading_finished()
## Sender: feel (`world_settle.gd`). A new world was built and its looks near the picture are still
## being drawn (`settling` true: its pieces' ground, art and mists, its first draws), or are drawn
## (false). Heard by hud: the loading screen, if it is over the picture, stays until false.
## View only; the simulation never hears it.
signal view_settling_changed(settling: bool)
## Sender: feel (`world_settle.gd`). While a new world settles: `done` of the `total` looks that held
## it at the most are drawn (the loading screen's bar fills its last part from it). Heard by hud.
signal view_settle_progressed(done: int, total: int)
## Sender: flow. The room `room_id` (the world's room `room`) was cleared: every enemy the run stood in it is down (boss OB2a: no waves). In a biome each fight room's own (connected biomes CB3), sent once; the boss's room cleared opens the portal home (CB7).
signal room_cleared(room_id: StringName, room: int)
## Sender: flow (connected biomes CB11). The biome's room `room` was cleared and its kind rewards a
## clear: each player rolls a reward from the table `table` (`RoomKind.rewards`, content/rewards),
## however its foes left it (the owner, 2026-11-19: a possessed foe killed elsewhere too). Sent right
## after `room_cleared`, once a room. `spots`: where each seat's reward item lies (by seat, world
## pixels, on clear ground apart from the room's things; the owner's ask of 2026-11-19: a reward is
## an item in the room, opened with A at it). Heard by rewards.
signal room_rewards_due(room: int, table: StringName, spots: PackedVector2Array)
## Sender: flow, right after a boss room's `room_rewards_due` (`RoomKind.staff_pick`; the owner, 2026-12-29: "Everyone
## picks 1 of 3, empty"), but where the run ends in it: each player's own pick of staffs is due in room `room`, lying
## at each seat's spot of `spots` (by seat, world pixels). Heard by rewards (`BossStaffs`).
signal room_staffs_due(room: int, spots: PackedVector2Array)
## Sender: flow (meta progression MP5c, the Rune Hollow). The biome's room `room`, just cleared, is of
## a kind whose rune shrine offers each seat a pile of Runedust beside its power rewards: `dust` its
## kind's pile (`RoomKind.dust`), `deeper` how many biomes deeper in the world its biome is than the
## start biome (its world depth: 0 the first). Sent right before its `room_rewards_due`, once a room.
## Heard by rewards, which grows and scales the pile (`MetaRules`) and stands the shrine.
signal room_dust_due(room: int, dust: int, deeper: int)
## Sender: flow (connected biomes CB11, decisions 19 and 20). The biome's room `room` of a special
## fill (`RoomKind.FILL_SHOP`, `FILL_FOUNTAIN`, `FILL_MERGER`, `FILL_SENDOFF`), or whose kind holds one (`RoomKind.holds`:
## the rest room's campfire, open-world OW11), was entered for the first time: `fill` which, `table` the shop's
## shelf table (`RoomKind.shelf`; empty for a fountain), `area` the fountain's pool in world pixels
## (its template's zone `fountain`, else round the room's middle), `spots` where a shop's items lie
## (its zones `shelf`, in order, else spots round its middle), `board` where a shop's reroll sign
## stands (its zone `shelf_sign`, else under its shelf; the owner's ask of 2026-11-19), or where a
## Spellmerger's stone stands (its room's middle, on clear ground; run loop RL6b). Sent once a room
## and fill (each special fill of a kind once), never by a restore. Heard by rewards, which stocks the shelf, fills the pool or sets the stone.
signal special_room_opened(room: int, fill: StringName, table: StringName, area: Rect2, spots: PackedVector2Array, board: Vector2)
## Sender: flow (connected biomes CB9). The party's map of the biome: `seen[room]` for each room by
## its number (0 unseen, 1 shown on the map but never entered, 2 entered; `PartyMap`), a copy. Sent as
## a biome starts and whenever a room is seen; empty as the biome goes; `again` after a restore (what
## it says is drawn as it stands, not played in: a machine that joined mid-run learns the map so).
## For the view only. Heard by feel (the dark over the unvisited rooms, the held Y map).
signal rooms_seen(seen: PackedByteArray, again: bool)
## Sender: flow (the owner, 2026-11-20, #883). The biome's rooms cleared: `cleared[room]` 1 for each
## room by its number whose fight is over or that had none (`RoomLife.CLEARED`, Flow's state, read
## here and never kept again), a copy. Sent as a room is cleared; empty as the biome goes; `again`
## after a restore (drawn as it stands, not played in). For the view (feel: the
## doorway signs' and the held Y map's done look, `room_hearing.gd`), and `again` for run (the world's unlock).
signal rooms_cleared(cleared: PackedByteArray, again: bool)
## Sender: flow (the owner, 2026-11-20, after #884). The biome's locked rooms opened:
## `opened[room]` 1 for each room by its number whose key door or secret rock opened
## (`LockDoors.opened`, Flow's state, read here and never kept again), a copy. Sent as a room opens;
## empty as the biome goes; `again` after a restore (drawn as it stands). For the view only. Heard by
## feel (a secret room's icon, shown on its doorway signs and the held Y map only once it is
## found, the owner's answer on #888; `room_hearing.gd`).
signal rooms_opened(opened: PackedByteArray, again: bool)
## Sender: flow (open-world OW4, `Gates`). The biome's gates by rule: by room number, `gates[room]` the
## gate it stands behind (`GateRule.GATES`: `key`, `rock`; empty for none), `needs[room]` what passes
## it (`GateRule.NEED_KEY`, a rock's element card id) and `passed[room]` 1 once it was passed (copies).
## Sent as the biome begins; empty as it goes; `again` after a restore (drawn as it stands). For the
## view only. Heard by feel (the need marks, `gate_marks.gd`: on the Y map and over the doors in the world).
signal gates_shown(gates: Array[StringName], needs: Array[StringName], passed: PackedByteArray, again: bool)
## Sender: flow (open-world OW5b, `BuildGates`). A gate's band across a bridge into the room `room`
## it gates: band number `band` of the gate `gate` (one of `GateRule.BAND_GATES`), over the world
## rectangle `area` (the room's pixels), `way` the unit vector along the bridge toward its room,
## `state` as it stands (`BuildGates.states`: the vines burnt 1, the block's cells slid, the dark's
## lamps lit a bit each; a hole's 0). Sent as it is laid, after a restore and as its state changes;
## band -1 (the rest empty): every band of `gate` forgotten.
## For the view only. Heard by feel (the bands' looks, `gate_band_looks.gd`; the need marks in the
## world, `gate_world_marks.gd`).
signal gate_band_shown(band: int, gate: StringName, area: Rect2, way: Vector2, state: int, room: int)
## Sender: flow (open-world OW4, `Gates`). Room `room`'s gate `gate` (`GateRule.GATES`) was passed (its
## key door opened, its rock broken), once; it stays passed for the biome. Heard by feel (its need mark
## steps off the Y map).
signal gate_passed(room: int, gate: StringName)
## Sender: flow (open-world OW6, `PuzzleRooms`). Puzzle number `puzzle` of the biome, of `type`
## (`PuzzleLook.BEAM`, `RUNES`), in room `room`, as it stands: its board (`board`, world pixels) of
## `cols` columns of `PuzzleLook.CELL` cells, row by row; each cell's look in `cells` (a beam board's
## piece, its mirror's way and a target lit; a rune grid's lit bit: `PuzzleLook`'s bits), the beam's way in `path`
## (world pixels, from the crystal to where it ends; empty for runes), the lit targets as bits in `lit`,
## the rune grid's goal (the tablet's pattern, a byte a cell; empty for a beam), its `spots` (the
## tablet, the reset stone and the altar: world pixels, `Vector2.INF` for none), whether it is `solved`,
## and what changed it (`cause`: the cell turned or stepped on, `PuzzleLook.CAUSE_RESET` for a reset,
## `CAUSE_NONE` as it is laid or restored). Puzzle -1 (the rest empty): every puzzle forgotten. For
## the view only. Heard by feel (`puzzle_looks.gd`).
signal puzzle_shown(puzzle: int, type: StringName, room: int, board: Rect2, cols: int, cells: PackedByteArray, path: PackedVector2Array, lit: int, goal: PackedByteArray, spots: PackedVector2Array, solved: bool, cause: int)
## Sender: flow (the Magician, docs/milestones/magician.md; `TrickRooms`). The trick `trick` of room
## `room` as it stands: its zone's `middle` (world pixels; `TrickLook` says where the stage and the
## hats stand from it), its `phase` (`TrickLook.Phase`) and the `seconds` in it, its `round_number`, the
## place the `star` went under as the round began, the round's `moves`, by seat the place it stands at
## (`picks`, `TrickLook.NONE` for none), how many rounds it had `right` (or knots it opened) and whether it
## `played` (1). Of the scarf the round is the pulls made (`scarf_shown` has its knots). Sent as it is laid,
## restored, and as its phase or anything in it changes; room -1 (the rest empty): every trick forgotten. For the
## view only. Heard by feel (`trick_looks.gd`).
signal trick_shown(room: int, trick: StringName, middle: Vector2, phase: int, seconds: float, round_number: int, star: int, moves: PackedByteArray, picks: PackedInt32Array, right: PackedByteArray, played: PackedByteArray)
## Sender: flow (`TrickRooms`, `ScarfPlay`). The endless scarf of room `room` as it is now, after its
## `trick_shown`: each knot's place (`places`, world pixels) in the order they come along the cloth, what it is
## (`knots`, `TrickLook.Knot`) and the seat that opened it (`openers`; -1: nobody). Told as it is laid with its
## trick begun, and as a pull is made or a knot opened. For the view only. Heard by feel (`trick_looks.gd`).
signal scarf_shown(room: int, places: PackedVector2Array, knots: PackedByteArray, openers: PackedInt32Array)
## Sender: flow (`TrickRooms`). Room `room`'s trick is over, its room just cleared: each seat of `seats`
## (a bit each) picks a reward of its own from the table `table`, lying at its spot of `spots` (world
## pixels, by seat), and each seat is given its `coins` (by seat, 0 for none). Once a room. Heard by rewards.
signal trick_rewards_due(room: int, table: StringName, seats: int, coins: PackedInt32Array, spots: PackedVector2Array)
## Sender: flow (`CupLodger`, docs/milestones/wizards-castle.md, "Who lives in the cup"). The lodger `lodger`
## (content/lodgers) lives in room `room`, in the thing whose feet are at `at` (world pixels), `seconds` after its room
## was won; `talk` says which way its talk goes, the same on every machine. Told as the room is won and after a restore;
## room -1 (the rest empty): nobody is there to see. For the view only. Heard by feel (`lodger_looks.gd`).
signal lodger_shown(room: int, lodger: StringName, at: Vector2, seconds: float, talk: int)
## Sender: flow (`CupLodger`). The lodger `lodger` of room `room` gives seat `player` its gift (`LodgerBase.gift`), to
## lie at `at` (world pixels). Once a run for each seat, as its body comes near. Heard by rewards, and by feel.
signal lodger_gift_due(room: int, lodger: StringName, player: int, at: Vector2)
## Sender: flow (`CardPlay`; docs/milestones/magician.md, "A card in the hat"). The hat of the card trick in room
## `room`, its zone's middle at `middle` (world pixels; `TrickLook.at_hat`), takes a card from each seat of
## `seats` (a bit each; 0: shut). Sent as he begins, as a player has had their turn, at the end, and as
## the trick is laid or restored. Heard by rewards.
signal card_hat_told(room: int, middle: Vector2, seats: int)
## Sender: hud (the card trick's menu). `player` gives the Magician one copy of card `card` at `level` from the
## card bag of the body it drives. A command: heard by rewards at the next tick's start, which answers
## `card_given` or `card_give_refused`.
signal card_give_requested(player: int, card: StringName, level: int)
## Sender: rewards. `player` gave the hat of room `room` the card `card` at `level`, and `way` (`TrickLook.Way`)
## came of it: `count` copies of card `got` at `got_level`, already in its bag (an empty `got` and 0: nothing);
## `at` is where its body stands (world pixels).
## Heard by flow (the player's turn is had), feel (what comes out) and hud (the menu closes).
signal card_given(player: int, room: int, card: StringName, level: int, way: int, got: StringName, got_level: int, count: int, at: Vector2)
## Sender: rewards. `player`'s card was refused, nothing changed: `reason` one of the names in
## gameplay/rewards/card_hat.gd (`reach`, `no_card`). Heard by hud (the menu's title).
signal card_give_refused(player: int, reason: StringName)
## Sender: rewards. Seat `player`'s driven standing body is at the Magician's hat, `at` its place to stand (world
## pixels), with its turn still to have (`near`), and `cards` are those of its card bag it may give: a view
## each (as a reward choice's), with its `board`, a view of each thing that may come out by `TrickLook.Way` (an
## empty one: nothing), and whether it is of the highest rarity (`rarest`). Or it is not (`near` false, no cards). Sent when it changes, at a run's start and
## after a snapshot is restored. Heard by hud (A there opens the menu).
signal card_hat_near_changed(player: int, near: bool, at: Vector2, cards: Array[Dictionary])
## Sender: flow. In the hub (online-lobby L1): `standing` of the `wizards` there stand on the
## teleporter stone (a prop of the role `run_start`, where its area is; `HubRules`); `lit` while all of them do (and at least one is there),
## when any seat's A starts the run (`run_requested`). Sent as the hub starts and whenever it
## changes; (0, 0, false) when the hub is left. Heard by hud (A on the lit stone starts the run).
## The stone's look is the prop standing on it, which flow puts in its state `lit` or `unlit`
## (props W8, `prop_state_requested`), so feel needs no word of it.
signal start_stone_changed(standing: int, wizards: int, lit: bool)
## Sender: flow. The party is departing behind the HUD's cover (`departing` true): for a run from
## the hub's stone (A was pressed on it while lit; after the party's rise, `party_rising`, the run
## starts Departure.TICKS later), or for the hub at the run's end (lost or won; true until the hub
## stands); or no longer is (the next world stands, or will not, or the game left for the main
## menu). Sent when it changes. Heard by hud (the screen darkened to black, `departure_dark.gd`, and
## the loading screen over it while the next world is made) and feel (the beams go on under it); the simulation never reads it back.
signal run_departure_changed(departing: bool)
## Sender: flow. The party entered the hub (`in_hub` true: a run in the hub room began) or left it (a run from the stone, the game stopped). Sent when it changes. Heard by net (a machine may join a party only while it is in the hub); the simulation never reads it back.
signal hub_changed(in_hub: bool)
## Sender: flow. In the hub: whether a teleporter stone stands (`standing`, a prop of the role `run_start`), and `at`, the top middle of the first one's area in room pixels (where something drawn over it sits). Sent as it changes; (false, zero) when the hub is left. For the view only. Heard by hud (the "to begin" prompts over the lit stone, `hud/panels/stone_prompts.gd`).
signal start_stone_placed(standing: bool, at: Vector2)
## Sender: flow (chamber runs CH1c, `RunSwitch`; for the trial, deleted after it). In the hub: whether
## the run switch stands (`standing`), `at`, the top middle of its stone in room pixels, the run the
## circle starts now (`run`, a run definition's id) and the one the next hit on the stone gives
## (`next`). Sent as it changes; (false, zero, empty, empty) when the hub is left. For the view only.
## Heard by hud (its sign, `run_switch_sign.gd`).
signal run_switch_changed(standing: bool, at: Vector2, run: StringName, next: StringName)
## Sender: flow. In a biome (connected biomes CB7): gather door `door` (the doors of the biome's gated
## rooms, by number, then the portal home after them), its `rule` (`RoomKind.DOOR_GATHER`,
## `DOOR_GATE`, or `portal` for the portal home), its `area` in world pixels (a door's mouth, the
## portal's floor), how many standing wizards are `gathered` at it of the `standing` there are,
## `held` while a gate stays shut for a sealed fight that holds a wizard, and `open` once it opened.
## Sent as it changes; door -1 (the rest empty): every door forgotten (the biome left; a restore, with
## `open` true: what is told next is drawn as it stands, not played in).
## For the view only. Heard by feel (the door's bars, its lamps, the portal).
signal gather_door_shown(door: int, rule: StringName, area: Rect2, gathered: int, standing: int, held: bool, open: bool)
## Sender: flow. In a chamber run (docs/milestones/chamber-runs.md, CH1d): door `door` (the map's own
## number, `ChamberMap`) of the party's room: its `area` in world pixels (the floor a wizard votes on,
## just inside the lip), the `way` out through it, the `kind` of the room it leads to, whether it is
## `lit` (its room cleared), and the seats at it, a bit each. Sent as it changes; door -1 (the rest
## empty): every door forgotten (the party moved on, the run gone; a restore, with `lit` true: what is
## told next is drawn as it stands). For the view only. Heard by feel (the doors, their signs and lamps, the held map).
signal chamber_door_shown(door: int, area: Rect2, way: Vector2, kind: StringName, lit: bool, seats: int)
## Sender: flow. In a chamber run: the vote's count: the door most wizards are at (-1: no count runs),
## how much of the count is over (0 to 1; 1: the party goes), and whether a revive holds it. Sent as it
## changes, in steps of 1/32. For the view only. Heard by feel (the count round the door's sign and floor).
signal chamber_vote_shown(door: int, share: float, held: bool)
## Sender: flow. In a chamber run (docs/milestones/chamber-runs.md, CH1e): the party leaves room `room` for
## good, through a door, and nothing comes back to it. Once a room left, before its wizards are moved.
## Heard by rewards (an offer still lying there waits for its player instead, Runedust and blueprints are taken; an island's chest never bridged to is lost).
signal chamber_left(room: int)
## Sender: flow (docs/milestones/across-the-void.md, `Isles`). Island `isle` of room `room` (one across a
## gap no walk crosses) as it stands: `kind` what it holds (`IsleKind`), `stage` (`Isles.Stage`: WARDED till
## the room is cleared, OPEN, BRIDGED), its box `area`, the middle its things lie round, its plate and its
## bridge's rectangle over the gap (world pixels). Sent as it is laid, after a restore and as its stage
## changes; isle -1 (the rest empty): every island forgotten. For the view only. Heard by feel.
signal isle_shown(isle: int, room: int, kind: StringName, stage: int, area: Rect2, middle: Vector2, plate: Vector2, bridge: Rect2)
## Sender: flow (docs/milestones/across-the-void.md). The island of room `room` holds gifts to roll from
## the reward table `table`: `holds` what (`IsleKind.HOLDS_CHEST`: a chest each seat, by seat;
## `HOLDS_PEDESTAL`: a relic and a staff, shared), at `spots` (world pixels). Sent as the room is first
## entered, and again as it is cleared and the island opens (`open`). Never by a restore. Heard by rewards.
signal isle_gifts_due(room: int, holds: StringName, table: StringName, spots: PackedVector2Array, open: bool)
## Sender: flow (docs/milestones/across-the-void.md). The bridge to room `room`'s island rose: whatever is
## there is within anyone's walk from now on. Once a room. Heard by rewards.
signal isle_bridged(room: int)
## Sender: flow (connected biomes CB11; CB12 made its look). In a biome: key door
## `door` (by number), its `area` in world pixels (its mouth), `open` once a key opened it, and the
## `room` it shuts (the map's number, as `gates_shown`'s; -1 with door -1). Sent as
## it changes; door -1 (the rest empty): every key door forgotten (the biome left; a restore, with
## `open` true: what is told next is drawn as it stands, not played in). For the view only. Heard by
## feel (its padlock turning and falling, its bars sinking: `lock_looks.gd`; its need mark:
## `gate_world_marks.gd`).
signal key_door_shown(door: int, area: Rect2, open: bool, room: int)
## Sender: flow (connected biomes CB11; CB12 made its look). In a biome: secret rock
## `rock` (by number), its `area` in world pixels (the cracked rock), the `element` that breaks it (a
## card id, &"fire"; its crack's tint), `broken` once it broke, and the `room` behind it (the map's
## number, as `gates_shown`'s; -1 with rock -1). Sent as it changes; rock -1 (the rest
## empty): every secret rock forgotten (as `key_door_shown`'s -1). For the view only. Heard by feel
## (its crack's tint, brightening as its element touches near it, and its breaking in stages; its
## need mark: `gate_world_marks.gd`).
signal secret_rock_shown(rock: int, area: Rect2, element: StringName, broken: bool, room: int)
## Sender: flow (the owner, 2026-11-20: a secret room reached by a secret rune). In a biome: rune
## `rune` (by number), its hidden rune at `at` and the rune leading back in its secret room at
## `back_at` (world pixels, each its middle), the `element` that finds it (as a secret rock's), `found`
## once found (its room opened: it then teleports a wizard standing on it to the other). Sent as it
## changes; rune -1 (the rest empty): every rune forgotten (as `secret_rock_shown`'s -1). For the view
## only. Heard by feel (`rune_looks.gd`: a faint crack in its element's tint, drawn in as a rune once found).
signal secret_rune_shown(rune: int, at: Vector2, back_at: Vector2, element: StringName, found: bool)
## Sender: flow (connected biomes CB11, decision 21). In a biome: key `key` (by number, one a key
## door) lies on the floor at `at` (`lying`), or does no more (taken into the bag of the body that
## reached it; the biome left). After a snapshot is restored, said again for every key (key -1 first: every key
## forgotten). For the view only. Heard by feel (`special_room_looks.gd`).
signal key_shown(key: int, at: Vector2, lying: bool)
## Sender: flow (the owner, 2026-11-19: keys are each body's own). Seat `player`'s body stands at a
## shut key door, its mouth's middle at `at` (world pixels), with no key in its own bag (`needed`), or
## no more (`needed` false: it left, got a key, or the door opened). Sent as it changes; false for
## every seat as the biome is left and after a snapshot is restored. For the view only. Heard by hud
## (the hint over the door: "Needs a key").
signal key_needed_shown(player: int, at: Vector2, needed: bool)
## Sender: flow (the owner, 2026-11-19). The rooms seat `player`'s own wizard may teleport to from
## the Y map now (`rooms`, the biome's room numbers, every cleared room but the one it stands in; empty
## while it may not: in a fight, sealed in, down, driving another body, or out of a biome) and each
## one's middle (`at`, world pixels, the same order). Sent as it changes; empty for every seat as the
## biome is left and after a snapshot is restored, then told again. For the view only. Heard by hud
## (the map's picker).
signal teleport_rooms_shown(player: int, rooms: PackedInt32Array, at: PackedVector2Array)
## Sender: flow (the orchestrator's call on #1213, 2026-12-08). Why seat `player`'s wizard may not
## teleport from the map now (`why`: `MapTeleport.WHY_FIGHT` in a fight or sealed in, `WHY_DOWN` down or
## leaving, `WHY_DRIVING` driving another body, `WHY_DOORS` in a chamber run; `WHY_NONE` when nothing stops it, or with no room
## cleared to go to, or out of a biome). Sent as it changes; `WHY_NONE` for every seat as the biome is
## left and after a restore. For the view only. Heard by hud (the large map's line).
signal teleport_reason_shown(player: int, why: StringName)
## Sender: flow. Seat `player`'s wizard teleported from the Y map (`map_teleport_requested`): it left
## `from` and stands at `to` (world pixels), materializing there (`Actor.spawn`). Heard by feel (the
## stepped vanish where it left).
signal wizard_teleported(player: int, from: Vector2, to: Vector2)
## Sender: flow (the owner, 2026-12-13: "Short fade"). How dark seat `player`'s view is drawn now,
## `darkness` from 0 (clear) to 1 (dark): a far move's short fade (`MoveFade`: a map teleport, a secret
## rune, a gather door, a pocket's portal, the boss's invitation, the last gate), dark while its place is
## laid and it is moved. Sent as it changes, a step a tick; every seat's again after a restore. For the
## view only. Heard by feel (each view darkened by its own seats', `ViewFades`).
signal view_fade_told(player: int, darkness: float)
## Sender: flow (open-world OW12, decision 17). Whether seat `player` is offered to join the boss
## fight of `room` (a biome's boss room whose gate opened without its wizard; -1: not offered) and the
## seconds left then before the seal (`BossJoins.SEAL_SECONDS` at most; the prompt drains by itself on
## real time). Sent as it changes; -1 for every seat as the biome is left and after a restore, then told
## again. For the view only. Heard by hud (the boss's invitation prompt; its take sends
## `boss_join_requested`).
signal boss_join_offered(player: int, room: int, seconds: float)
## Sender: flow (the owner, 2026-12-30). Seat `player` joined a run that is going and chooses its wizard:
## `wizards`, by seat, those of the run that wait for a player, a copy (null: none waits there); empty: it does
## not choose, or no more. Sent for every seat as it changes (another player picked one, or left) and after a
## snapshot is restored. For the view only. Heard by hud (the selector in that seat's corner, whose pick is
## `wizard_pick_requested`).
signal wizard_choice_told(player: int, wizards: Array[KeptWizard])
## Sender: flow. `player` picked the wizard of seat `to` (`WizardJoins`): its device moves
## there, between two ticks; where a player who still chooses sits there, the two change places. Heard by the
## frames service, on the machine whose device it is.
signal seat_move_requested(player: int, to: int)
## Sender: flow. The room `room_id` a run is in was stood (items I6): the items its scene places
## (`ItemStandIn`'s data, each a `StaffItem` or anything `ItemKinds.stack_of` makes a stack of) and
## where each lies, in the scene's order. Sent for every room as a world is made, at the run's start.
## Heard by items, which lays them on the ground (or, the run taking along what lay on that room's
## ground, `Frames.next_run_ground`, that instead). `room`: the world's room (Events.FIRST_ROOM...);
## only FIRST_ROOM's clears what lay on the ground before (a new world): a biome's later rooms add
## theirs, at their places in the world (connected biomes CB3: what was left on a floor stays).
signal room_items_placed(room_id: StringName, room: int, items: Array[Resource], at: PackedVector2Array)
## Sender: an actor's Inventory (gameplay/actor). Lay `stack` (gone from the inventory already) on
## the ground beside the actor `actor` (items I6: a card given back to a full bag). Heard by items,
## which finds the spot; heard by nobody, the stack is lost.
signal item_drop_requested(actor: int, stack: ItemStack)
## Sender: ai (an actor's brain; items I9). The actor `actor` looks at what lies within `reach` of
## its feet at `feet`: the Items area fills `sight` at once (`GroundSight`: the nearest first, each
## with whether the pickup rule's reach takes it). Heard by items; heard by nobody, `sight` stays
## empty. An ask with its answer, so the AI never calls the Items area.
signal ground_looked(actor: int, feet: Vector2, reach: float, sight: GroundSight)
## Sender: ai (items I9). The actor `actor` takes the item `item` off the ground: heard by items,
## which gives it to the actor's Inventory at once as a seat's `item_take_requested` does (it must
## still lie in reach, and the pickup rule must find room); nothing is said when it cannot. Not a
## command: the simulation asks it of itself, during the tick.
signal actor_take_requested(actor: int, item: int)
## Sender: items. The item `item` (its number on the ground, never handed out again in a run) lies at
## `at` as `view` says, or (an empty `view`) is gone: taken, or the ground cleared at a run's start. `view` is plain
## values for the looks (`Items.view_of`): `kind`, `id`, `name`, `icon` (a Texture2D or null), `tier`
## (its rarity tier, `LootTier`), and
## for a staff `head` (its head sheet), `slots`, `cooldown`, `max_mana`, `mana_regen` and `cards`
## (card ids by slot). Sent as each one is laid and as it goes. Heard by feel (the look on the ground).
signal ground_item_changed(item: int, at: Vector2, view: Dictionary)
## Sender: items. The item in reach of the body `player` drives now is `item`, lying at `at` as
## `view` says (`ground_item_changed`'s), or none (-1, an empty view). Sent when it changes, and
## (-1) when the ground is cleared at a run's start. Heard by hud (the hint and its tooltip; A takes it,
## `item_take_requested`).
signal item_near_changed(player: int, item: int, at: Vector2, view: Dictionary)
## Sender: items. `player` asked for the item `item` and its bag has no room (items I6): nothing was
## taken. Heard by hud (the hint's red shake; it names no bag).
signal item_refused(player: int, item: int)
## Sender: flow. The result of a door vote: `player` voted for `door`.
signal door_voted(player: int, door: int)
## Sender: difficulty. The difficulty setting's level changed to `level` (M3; 1 at normal), which the
## enemies' skill follows (enemy AI AI10). Not the room's scale (`run_room_scaled`) either,
## which changes no aim: an enemy's aim follows the room's depth level (`run_room_leveled`). Not sent yet.
signal difficulty_changed(level: float)

# --- Rewards and progression ------------------------------------------------

## Sender: rewards (connected biomes CB10). Seat `player`'s own roll on a room's clear: the offer
## numbered `offer` (handed out once a run), its `choices` (the views of what each gives:
## `kind` (an item kind, `ItemKinds.RULES`: every reward is an inventory item), `id`, `count`, and the
## item's own `name`, `icon` and `description` (`ItemLooks`); as many as the player's
## `reward_choices`, fewer when the table runs out of different ones), and whether the player's wizard was in the room (`here`: the menu opens at
## once; a player who was not there finds it as an unspent reward, DESIGN rule 4). Heard by hud.
signal reward_rolled(player: int, offer: int, choices: Array[Dictionary], here: bool)
## Sender: rewards. The result of a pick (`reward_pick_requested`): `player` took choice `choice`
## of their offer `offer`, which gave what `reward` says (a view, as `reward_rolled`'s). Heard by
## nobody yet (tests; later Feel's sound).
signal reward_taken(player: int, offer: int, choice: int, reward: Dictionary)
## Sender: rewards. A pick of `player`'s offer `offer` could not be given (no room in its item's bag,
## no wizard): the offer stays unspent. Heard by hud (the reward
## menu opens on it again, saying why).
signal reward_refused(player: int, offer: int)
## Sender: rewards. `player`'s offer `offer` was rerolled (`reward_reroll_requested`): one reward
## reroll spent, its new `choices` (views, as `reward_rolled`'s). Heard by hud (the reward menu turns
## its cards over to the new ones).
signal reward_rerolled(player: int, offer: int, choices: Array[Dictionary])
## Sender: rewards. A reward reroll of `player`'s offer `offer` was refused (no reward reroll held, or
## nothing to roll): nothing spent, the offer as it was. Heard by hud (the menu's title says why).
signal reward_reroll_refused(player: int, offer: int)
## Sender: rewards. Seat `player`'s offers not yet picked, oldest first (`offers`: each a dictionary
## of `offer`, `here` and `choices`, as `reward_rolled` says), whenever they change, at a run's
## start (none) and after a snapshot is restored. Heard by hud (the unspent count on the corner
## panel; the reward menu shows the oldest).
signal rewards_waiting_changed(player: int, offers: Array[Dictionary])
## Sender: rewards (connected biomes CB10, decision 18). The coin numbered `coin` lies at `at`
## (`lying`), or is gone from there (taken, or the world went). After a snapshot is restored, said
## again for every coin (and gone for those no longer lying). Heard by feel (the coins' look).
signal coin_changed(coin: int, at: Vector2, lying: bool)
## Sender: rewards (a coin walked over, a shelf item bought, a reward taken), items (a ground item
## taken) and flow (a key taken; the owner's ask of 2026-11-19). The actor `actor` picked up an item
## of kind `kind` (an `ItemKinds` kind, or `PICKUP_REWARD` for a reward item's offer taken) and id
## `id` at `at` (world pixels). For the view only: heard by feel (each kind's pickup sound, from the
## rooms this machine's wizards are in, CB12's Ears).
signal item_picked_up(actor: int, kind: StringName, id: StringName, at: Vector2)
## Sender: rewards (connected biomes CB11, decision 19). Shop item `item` (numbered once a run) lies on
## its shelf at `at` (`lying`), `choice` what it is (an item, as a reward choice's view: `kind`, `id`,
## `count`, `name`, `icon`, `description`) and `price` its price in coins (the run's own `price_scale`; a buyer's relics may
## change theirs), or is gone (bought, or the world went). After a snapshot is restored, said again
## for every item (and gone for those no longer there). For the view only. Heard by feel.
signal shelf_changed(item: int, at: Vector2, choice: Dictionary, price: int, lying: bool)
## Sender: rewards. The shop item in reach of seat `player`'s own standing wizard now is `item`,
## lying at `at`, `view` what it is (`shelf_changed`'s choice, with its `price` for this player), or
## none (-1, an empty view). Sent when it changes, at a run's start (-1) and after a snapshot is
## restored. Heard by hud (the hint; A buys it, `shelf_buy_requested`). A shop's reroll sign is one
## of its shelf's things, numbered with its items (the owner's ask of 2026-11-19): its view's `kind`
## is `SHELF_SIGN`, its `price` the next reroll's, and A at it rerolls the shelf.
signal shelf_near_changed(player: int, item: int, at: Vector2, view: Dictionary)
## Sender: rewards (the owner's ask of 2026-11-19). Seat `player`'s reward offer `offer` lies as an
## item at `at` (world pixels) in the room whose clear rolled it (`lying`), or lies there no more
## (picked, or the world went: it waits on the player's corner panel then). After a snapshot is
## restored, said again for every one (and gone for those no longer lying). `tier` is its rarity tier
## (`LootTier`: its best choice's, `RewardOffer.tier`), said again when a reroll changes it; gone with
## the tier `GONE_QUIETLY`, it was not picked (lost with its world, or forgotten by a restore), so its
## look goes with no burst. `table` is the reward table it was rolled from (content/rewards; empty for
## one forgotten): what kind of chest it stands as. For the
## view only. Heard by feel (the chest's look by tier and kind, its edge marker and Y map icon).
signal reward_item_changed(player: int, offer: int, at: Vector2, lying: bool, tier: int, table: StringName)
## Sender: rewards. Seat `player`'s own reward item in reach of the standing body it drives is offer
## `offer`, lying at `at`, or none (-1). Sent when it changes, at a run's start (-1) and after a
## snapshot is restored. Heard by hud (the hint; A opens that offer's reward menu).
signal reward_near_changed(player: int, offer: int, at: Vector2)
## Sender: hud (the reward menu). Seat `player`'s reward menu opened (`open`) on its offer `offer`, or
## closed on it (picked, or left unspent). For the view only. Heard by feel (the chest opens, and shuts).
signal reward_menu_shown(player: int, offer: int, open: bool)
## Sender: rewards. `player` asked to buy shop item `item` and could not: too few coins in their own
## coin stack (their wizard's currency bag), or no room for it. Nothing changed. Heard by hud (the hint's red shake).
signal shelf_refused(player: int, item: int)
## Sender: rewards (connected biomes CB11, decision 20). The fountain of room `room`, its pool at
## `area` (world pixels), holds `left` of its `most` healing: as it is filled, as a hurt wizard draws
## on it, and after a snapshot is restored; room -1 (the rest empty): every fountain forgotten (the
## world went; a restore, before each is said again). For the view only. Heard by feel.
signal fountain_changed(room: int, area: Rect2, left: float, most: float)
## Sender: rewards (the owner, 2026-11-20, after #884). The rooms still holding a reward to take:
## `left[room]` 1 for each room by its number with a reward due to be rolled there or a player's
## reward item lying unopened in it (read from the offers, Rewards' state, never kept again), a copy
## (it may be shorter than the biome: a room past its end holds none). Sent as that changes (a clear
## due, its roll, a pick, the world gone); `again` after a restore (drawn as it stands). For the view
## only. Heard by feel (a reward, treasure or secret room's done look, once its rewards are taken,
## `room_hearing.gd`).
signal rooms_rewards_left(left: PackedByteArray, again: bool)
## Sender: rewards (connected biomes CB11's follow-up). Seat `player`'s run stats now (`stats`: every
## `RunStats` row by name, its value for this player: the base, the run's changes, its relics): at a
## run's start, as the run's changes come (`run_stats_ruled`), as the seat's wizard comes, and after a
## snapshot is restored. For the view only (a player's own map: `secret_sense`). Heard by feel.
signal run_stats_told(player: int, stats: Dictionary)
## Sender: run (open-world OW12, decision 18; the owner, 2026-12-11). The save flag `unlock_id` was
## earned in this run: every biome's boss of a world of more than one biome is down, win or not
## (`WorldRules.bosses_unlock`; no run has one today). Once a run, in the tick's steps.
## Heard by the HUD's save keeper, which writes it to the slot in play (never while a replay plays).
signal unlock_gained(unlock_id: StringName)
## Sender: progression (meta progression, docs/milestones/meta-progression.md, "One writer: the save
## keeper"). The hub's currency `currency_id` (`&"runedust"`) changed by `amount`: a change, never a
## total (a pile taken's plus, a payment's minus; MP5b on). Heard by the HUD's save keeper, which adds
## it to the slot in play after the steps (never while a replay plays).
signal currency_changed(currency_id: StringName, amount: int)
## Sender: progression. A pile of Runedust was taken in the run of seed `run_seed` (`Sim.run_seed`), which took
## `total` of it so far: a saved run started again from its room says the same total again, so nothing is paid
## twice (run saves RS5). In the tick's steps. Heard by the HUD's save keeper, which pays the slot in play what
## it was not paid yet (never while a replay plays).
signal run_runedust_taken(run_seed: int, total: int)
## Sender: progression (kept staffs KS5). The boss `boss` (an enemy id, a mini boss's too) fell for the first time in the
## run of seed `run_seed`, at `at` (world pixels). The save had beaten it `before` times as the run began, and it left
## `heartwood` (0: a first time, or a boss that leaves none). Once a boss a run, never in a dev run; told again in a saved
## run gone on with from before it, which the save pays once. In the tick's steps. Heard by the HUD (the save keeper, the
## codex's toast) and feel.
signal boss_beaten(run_seed: int, boss: StringName, before: int, heartwood: int, at: Vector2)
## Sender: progression (meta progression MP6, "The hub's places"). The hub entry `entry_id` (a
## `MetaEntry`) was built to `rank` at its place (a purchase applied, its Runedust told apart by
## `currency_changed`). In the tick's steps. Heard by the HUD's save keeper, which raises the slot's
## rank (never lowers it) after the steps, never while a replay plays.
signal meta_built(entry_id: StringName, rank: int)
## Sender: progression (meta progression MP7, "Hub folk and islets"). The islet `islet_id` (an
## `IsletBase`) was raised: a seat's act at its coast socket applied (its row's `apply`). In the tick's
## steps. Heard by flow (the hub's layout: the islet rises, its bridge lit, then walked) and by the
## HUD's save keeper, which adds it to the slot's `[meta]` islets after the steps (never while a replay
## plays), so every later landing has it raised.
signal islet_raised(islet_id: StringName)
## Sender: run (meta progression MP8, "Hub folk and islets"). A seat's spell broke the folk's cage: the
## seat `player` (the hitter's seat: its wizard, or a body it drives) freed the folk `folk_id` (a
## `FolkBase` id), its cage standing at `position` (world pixels). In the tick's steps, once a folk.
## Heard by progression (which keeps it: `folk_rescued`) and feel (the folk rising in its beam).
signal folk_freed(player: int, folk_id: StringName, position: Vector2)
## Sender: run (docs/milestones/rescue-room.md). The folk `folk_id` was just freed (`folk_freed`) from its cage in room `room`, standing
## at `position` (world pixels), and its gift (`FolkGift`) is the run's (`Sim.gifts`, its ruling made anew). In the tick's
## steps. Heard by player (a wizard's stats) and rewards (what each player picks or finds by the cage).
signal folk_gift_given(folk_id: StringName, room: int, position: Vector2)
## Sender: run (docs/milestones/rescue-room.md). The guards of the cage standing at `position` (world pixels) are down, and the folk
## `folk_id` in it calls to be let out. For the view only. Heard by feel.
signal folk_called(folk_id: StringName, position: Vector2)
## Sender: progression (meta progression MP8). The folk `folk_id` was rescued by the seat `player` (a
## `folk_freed` heard in a run of rooms that is no dev run), kept at once, whatever the run's end. In
## the tick's steps. Heard by the HUD's save keeper, which adds it to the slot's `[meta]` folk after the
## steps (never while a replay plays), so the next landing has its islet ready.
signal folk_rescued(player: int, folk_id: StringName)
## Sender: progression (meta progression MP5, "Deeds"). The run just ended did the deed `deed_id`
## (`DeedRule`, content/meta/deeds), one the run's meta had not done; at `run_ended`, never in a dev
## run, once a run each. Heard by the HUD's save keeper, which records it in the slot's `[meta]` after
## the steps (never while a replay plays), so every later run's meta carries it.
signal deed_done(deed_id: StringName)
## Sender: progression (meta progression MP5). The run's line for the run-end screen, told at
## `run_ended` right after its deeds and before `run_summary_told`: the Runedust the run took
## (`runedust`, MP5b), the deeds it did (`deeds`, ids) and what it found (`finds`, ids: the
## blueprints and folk of later steps; empty until then), and the Heartwood its bosses left (`heartwood`, kept staffs KS5). Also for a run left before its end (a quit
## to the main menu, MP5b: the owner's answer 17, a quit run pays what it earned): its Runedust, no
## deeds, as the next run's start renews it. For the view only. Heard by the HUD (the end panels' meta
## line).
signal meta_told(runedust: int, deeds: Array[StringName], finds: Array[StringName], heartwood: int)
## Sender: rewards (meta progression MP5b, "The currency: Runedust, a choice"). Seat `player` took a pile
## of `amount` Runedust in the run: a pile lying (a boss's, a mini boss's or an elite's drop: first come,
## the party's) or its own pick at a rune shrine (MP5c, the Rune Hollow). In the tick's steps. Heard by progression, which counts it for the run and tells the save
## keeper (`currency_changed`), unless the run is a dev run.
signal dust_taken(player: int, amount: int)
## Sender: progression (meta progression MP5b; the orchestrator's decision of 2026-12-16). The run of
## rooms is a dev run from now on (a dev command since the hub's landing: told as the run begins, or at
## the command's tick in the run): it offers no Runedust. In the tick's steps. Heard by rewards, which
## drops no more piles and takes up those lying.
signal dev_run_marked()
## Sender: rewards (meta progression MP5b). The pile of Runedust numbered `pile` (of `amount`) lies at
## `at` (`lying`), or is gone from there (taken, the world went, or the run turned a dev run). After a
## snapshot is restored, said again for every pile (and gone for those no longer lying). Heard by feel
## (the piles' look).
signal dust_pile_changed(pile: int, at: Vector2, amount: int, lying: bool)
## Sender: rewards (meta progression MP9, "Blueprints"). The blueprint numbered `sheet`, of the card,
## relic or sigil `item_id` whose tier is `tier` (`LootTier`: the drawn thing's, which its look is in),
## lies at `at` (`lying`), or is gone from there (taken, the world went, the run's outcome reached, or
## the run turned a dev run). After a snapshot is restored, said again for every sheet (and gone for
## those no longer lying). Heard by feel (the sheets' look).
signal blueprint_changed(sheet: int, at: Vector2, item_id: StringName, tier: int, lying: bool)
## Sender: rewards (meta progression MP9). Seat `player` took the blueprint of `item_id` lying on the
## floor (shared, first come: the first standing seat in order whose feet reach it). In the tick's
## steps. Heard by progression, which keeps it (`blueprint_kept`).
signal blueprint_taken(player: int, item_id: StringName)
## Sender: progression (meta progression MP9). The blueprint of `item_id` taken by seat `player` (a
## `blueprint_taken` heard in a run of rooms that is no dev run) is kept at once, whatever the run's
## end. In the tick's steps. Heard by the HUD's save keeper, which adds it to the slot's `[meta]`
## blueprints after the steps (never while a replay plays), so the blueprint table lists it.
signal blueprint_kept(player: int, item_id: StringName)
## Sender: rewards (docs/milestones/wizard-boss.md). The staff `staff_id`, behind a deed (`StaffBase.deed`), lies in a
## chest of this run. In the tick's steps. Heard by progression, which keeps it (`find_kept`).
signal find_laid(staff_id: StringName)
## Sender: progression. The find of a `find_laid` heard in a run of rooms that is no dev run: it lay once on this save,
## so its next is as rare as any fabled staff. In the tick's steps. Heard by the HUD's save keeper, which adds it to the
## slot's `[meta]` finds after the steps (never while a replay plays).
signal find_kept(staff_id: StringName)
## Sender: rewards (meta progression MP5c, the Rune Hollow). The rune shrine of the cleared room `room`
## stands at `at` (`shown`), `waiting` a bit for each seat whose own pick still lies at it (0: every
## pick there taken, a spent shrine), or is gone (`shown` false: its world went). Said again as a pick
## is taken and after a snapshot is restored (gone for every shrine no longer standing). For the view
## only. Heard by feel (the shrine's look).
signal rune_shrine_changed(room: int, at: Vector2, waiting: int, shown: bool)
## Sender: flow (docs/milestones/run-loop.md, RL3a). The biome's fight room `room` began its fight
## (it sealed and woke its foes; once a room), with the seats whose wizards stood or lay down in it
## then (`seats`, rising). Heard by rewards, which keeps the room's card budget from it, frozen then.
signal room_fight_begun(room: int, seats: PackedInt32Array)
## Sender: flow, just before `room_fight_begun`. Room `room` has `foes` foes in place of those it was filled with
## (`run_room_filled`): one that belongs to no place came, for some of them or on top (`WanderRule`). Heard by rewards (a foe's
## share of the room's cards).
signal room_foes_changed(room: int, foes: int)
## Sender: rewards (docs/milestones/run-loop.md, RL3a, "Drops"). A dying foe of the fight room
## `room` (its home room) drops `stack` (a card, one copy) where it fell, `place` (world pixels):
## the Items area lays it as it lays a dropped item, the first free way a step away, shared, first
## come; at most `LOOT_LYING_MOST` such drops lie in a biome. Heard by items.
signal loot_drop_requested(stack: ItemStack, place: Vector2, room: int)
## Sender: rewards (docs/milestones/across-the-void.md, an island's pedestals). `stack` is to lie right at
## `place` (world pixels), shared, first come, no foe's drop: it counts toward no cap. Heard by items.
signal item_place_requested(stack: ItemStack, place: Vector2)
## Sender: rewards (meta progression MP6b, the Runekeeper's Mending Drops). A dying foe of the room
## `room` (its home room) drops `stack` (one copy: a small healing potion) where it fell, `place`
## (world pixels), to be taken by walking over it: the Items area lays it as `loot_drop_requested`'s
## (the same spot, the same cap), and the first standing seat's body whose feet come within
## `PickupReach.WALK_OVER` and with room for it takes it into its bag, no A. Heard by items.
signal walk_over_drop_requested(stack: ItemStack, place: Vector2, room: int)
## Sender: hud (docs/milestones/run-loop.md, RL4; the owner's answer 7: any card sold at an altar "for
## a few coins"). `player` asked, at an altar (the shelf's hint), to sell one copy of card `card` at
## level `level` (1 until card levels) from the bag, else a staff of the body it drives. A command:
## heard by rewards at the next tick's start, which sells it (`card_sold`) or says `card_sell_refused`.
signal card_sell_requested(player: int, card: StringName, level: int)
## Sender: hud (docs/milestones/run-loop.md, RL4; the owner's answer N: a reward reroll "can also
## refresh an altar's items"). `player` asked to spend one reward reroll on altar `altar` (its number,
## or an item of it's: `shelf_near_changed`'s view `altar`). A command: heard by rewards at the next
## tick's start, the first seat in a tick (`altar_rerolled`), else `altar_reroll_refused`.
signal altar_reroll_requested(player: int, altar: int)
## Sender: rewards. Altar `altar` was stocked anew by a reward reroll (its items said by
## `shelf_changed`). Heard by nobody yet (tests; later Feel's look and sound).
signal altar_rerolled(altar: int)
## Sender: rewards. `player`'s altar reroll was refused, nothing spent: `reason` one of the names in
## gameplay/rewards/altars.gd (`reach`, `no_reroll`, `taken`: another seat rerolled it this tick,
## `nothing`). Heard by hud (the hint's red shake).
signal altar_reroll_refused(player: int, reason: StringName)
## Sender: rewards. `player` sold one copy of card `card` for `coins`, into the coin stack of the body
## it drives. Heard by nobody yet (tests; the run's tally, RL9, will count them as coins from sales).
signal card_sold(player: int, card: StringName, coins: int)
## Sender: rewards. `player`'s sale was refused, nothing changed: `reason` one of the names in
## gameplay/rewards/altars.gd (`reach`, `no_card`, `no_room`). Heard by hud (the hint's red shake).
signal card_sell_refused(player: int, reason: StringName)
## Sender: hud (docs/milestones/run-loop.md, RL6b, "The Spellmerger"). `player` asked, at a
## Spellmerger's stone (its merge menu), to merge two copies of card `card` at level `level` (among
## the bag and the staffs of the body it drives, never another seat's) into one copy at `level + 1`,
## for coins. A command: heard by rewards at the next tick's start, which merges them (`card_merged`)
## or says `card_merge_refused`.
signal card_merge_requested(player: int, card: StringName, level: int)
## Sender: rewards. `player` merged two copies of card `card` into one at `level` (the new level),
## for `coins`, at the stone standing at `at` (world pixels). Heard by feel (the merge look) and hud
## (the merge menu's title says it).
signal card_merged(player: int, card: StringName, level: int, coins: int, at: Vector2)
## Sender: rewards. `player`'s merge was refused, nothing changed: `reason` one of the names in
## gameplay/rewards/merger.gd (`reach`, `no_card`: two copies at that level not held, or the level is
## the top, `no_coins`, `no_room`: both copies on staffs and no room in the card bag for the one given
## back on the way). Heard by hud (the merge menu's title).
signal card_merge_refused(player: int, reason: StringName)
## Sender: rewards (RL6b). The Spellmerger's stone of room `room` stands at `at` (world pixels), as
## its room opens and after a snapshot is restored; room -1 (`shown` false): every stone forgotten (the
## world went; a restore, before each is said again). For the view only. Heard by feel.
signal merger_shown(room: int, at: Vector2, shown: bool)
## Sender: rewards (RL6b). Seat `player`'s driven standing body is in reach of a Spellmerger's stone
## standing at `at` (`near`), and `pairs` is what it may merge there: one view a card and level it
## holds two copies of below the top (as a reward choice's view, of the card at the merged level:
## `kind`, `id`, `level`, `name`, `icon`, `description`, `tier`; with `from`, the level merged, and
## `price`, its coins for this player), the staff's cards first; or it is in reach of none (`near`
## false, no pairs). Sent when it changes, at a run's start and after a snapshot is restored. Heard by
## hud (A at the stone opens the merge menu).
signal merger_near_changed(player: int, near: bool, at: Vector2, pairs: Array[Dictionary])
## Sender: hud (kept staffs KS3, docs/milestones/kept-staffs.md). `player` asked, at a Sendoff's slingshot, to send staff
## `number` of the body it drives home; `instead`: the peg (`sendoff_near_changed`) of the staff that comes down for it from a full rack (-1: none).
## A command: heard by rewards at the next tick's start, which sends it (`staff_sent_home`) or says `staff_send_refused`.
signal staff_send_requested(player: int, number: int, instead: int)
## Sender: rewards. `player`'s `staff` left the run for the rack from the slingshot standing at `at` (world pixels), in
## the place of `instead` there (null: none came down). Heard by hud (the save keeper hangs it, its menu says it) and feel.
signal staff_sent_home(player: int, staff: KeptStaff, instead: KeptStaff, at: Vector2)
## Sender: hud (its save keeper, `boss_gifts.gd`; told out of the steps, a look only). `staff` was hung on the save's rack by a
## boss's fall (`StaffBase.home_from`): the next hub has it. Heard by hud (the end panel's line) and feel (it arrives there).
signal staff_given(staff: KeptStaff)
## Sender: progression (kept staffs KS6). The staff on peg `peg` of the hub's rack is `staff` from now on: a number of it was
## grown with Heartwood, or all that was undone (`GrowRow`, `UngrowRow`). Heard by flow (the rack, and who takes it along)
## and hud (the save keeper).
signal staff_grown(peg: int, staff: KeptStaff)
## Sender: rewards. `player`'s staff was not sent, nothing changed: `reason` one of gameplay/rewards/sendoffs.gd's.
signal staff_send_refused(player: int, reason: StringName)
## Sender: rewards. Seat `player`'s driven standing body is in reach of the slingshot standing at `at` (`near`) or of none.
## `staffs`: what it may send there, a view each (`number`, `name`, `staff`, `numbers`), empty once it sent one
## there. `rack`: when it is full, the staffs one of which comes down (`peg`, `name`, `staff`, `numbers`), else
## empty. A staff lent from the rack has `home` true: it is refused (kept staffs KS4). Said again as it changes, at a run's start and after a snapshot is restored. Heard by hud.
signal sendoff_near_changed(player: int, near: bool, at: Vector2, staffs: Array[Dictionary], rack: Array[Dictionary])
## Sender: hud (kept staffs KS4). `player` asked, at the hub's rack, to take the staff of peg `peg` along into the next run
## (the one it has, or -1: to hang its own back). A command: heard by flow at the next tick's start, which tells the rack
## (`rack_told`) or says `rack_refused`.
signal rack_take_requested(player: int, peg: int)
## Sender: flow. The hub's rack stands at `at` (world pixels; `stands` false: there is none, as out of the hub), hung with
## `staffs` by peg, and by seat `takes` is the peg of the staff it took along (-1: none). Said as it changes, as a hub or
## a run begins and after a snapshot is restored. Heard by hud and feel.
signal rack_told(stands: bool, at: Vector2, staffs: Array[KeptStaff], takes: PackedInt32Array)
## Sender: hud, a look only (kept staffs KS6). `player` looks at the staff of peg `peg` in their rack menu (-1: at none).
## Heard by feel, which lifts it on its hook.
signal rack_looked(player: int, peg: int)
## Sender: flow. What `player` asked of the rack was not done, nothing changed: `reason` one of gameplay/flow/staff_rack.gd's.
signal rack_refused(player: int, reason: StringName)
## Sender: flow. The party rises (`rising` true: a departure for a run is under way and still in its
## Departure.RISE_TICKS, before the cover), or no longer does (the cover is wanted, or the departure
## was called off). Sent when it changes. Heard by feel (each wizard turned into a beam of light,
## `departure_rise.gd`) and hud (the screen darkening late in it, `departure_dark.gd`); the
## simulation never reads it back. Hub awakening HA3; beams of light since the owner, 2026-12-04.
signal party_rising(rising: bool)


## Where a command goes when it is sent, as `(name, args)` with the seat first in `args`: the frames
## service sets it. Unset, a command applies at once (`apply_command`).
var command_sink: Callable = Callable()
## The simulation's listeners per command, by name (`listen`).
var _listeners: Dictionary = {}


## The game's bus, from the autoload "Events" (`events_host.gd`) of the tree `node` is in; null
## outside a tree or with no such autoload. Call it on the main thread, in a `_ready`.
static func of(node: Node) -> EventBus:
	if node == null or not node.is_inside_tree():
		return null
	var host: Node = node.get_node_or_null(^"/root/Events")
	return null if host == null else host.get(&"bus") as EventBus


func _init() -> void:
	for command: StringName in InputFrame.COMMAND_NAMES:
		if has_signal(command):
			_listeners[command] = []
			connect(command, _on_command.bind(command))


## `callable` hears the command `command` (one of `InputFrame.COMMAND_NAMES` with a signal here) when
## it applies, with the signal's arguments: at the next tick's start, or at once with no sink.
func listen(command: StringName, callable: Callable) -> void:
	if not _listeners.has(command):
		push_error("Events: %s is not a command (InputFrame.COMMAND_NAMES)." % command)
		return
	var listeners: Array = _listeners[command]
	for at in range(listeners.size() - 1, -1, -1):
		if not (listeners[at] as Callable).is_valid():
			listeners.remove_at(at)
	listeners.append(callable)


## Apply the command `command` now: every listener hears `args` (the seat first), in the order
## they listened. A listener whose object is gone is skipped.
func apply_command(command: StringName, args: Array) -> void:
	assert(not SimDoors.watched or SimDoors.called(&"EventBus.apply_command"))
	for callable: Callable in _listeners.get(command, []):
		if callable.is_valid():
			callable.callv(args)


func _on_command(...args: Array) -> void:
	var command: StringName = args.pop_back()
	if command_sink.is_valid():
		command_sink.call(command, args)
	else:
		apply_command(command, args)


# --- The relics' effects (run loop RL7b, RL7c; sender: actor) ---------------

## Sender: actor (its Inventory). The relics the actor `actor` wears (its relic slots: only a worn relic
## does anything) or its relics bag changed, or it was asked for
## (`relics_asked`): `effects` is what its relics do, worked out once (`RelicEffects`, core/base: each
## copy counted; never changed by a listener). The one channel of every relic effect; each listener
## reads its own part (its own body's Caster is handed the same summary by the Inventory: `shaping`,
## `key`, the grafts and card changes its staffs compile with): combat (`wards`, and `passes`, which it hands the projectile manager), the HUD's corner panel
## (`sign_bits`). All of it is DERIVED from the bag.
signal relics_changed(actor: int, effects: RelicEffects)
## Sender: combat. Combat asks the actor `actor`'s Inventory (-1: every actor's) to tell its relics' effects
## again (`relics_changed`): as a body is registered and after a snapshot restored, what they do being DERIVED.
signal relics_asked(actor: int)
## `damage_number_shown`'s kind for a hit a ward took whole (RL7b): the ward's sign in its element's
## colour, in place of a number.
const NUMBER_WARDED: StringName = &"warded"
# --- The Armory (run loop RL8, docs/milestones/run-loop.md, "The start: the Armory") -------------

## Sender: hud. `player` asked, at one of the hub's Armory stands (the armory hint), to take the
## starter build `build` (its id) for the next run. A command: heard by flow at the next tick's start,
## which keeps the pick (`starter_picked`) while that seat's wizard stands at that build's stand.
signal starter_pick_requested(player: int, build: StringName)
## Sender: flow. Seat `player` picked the starter build `build` (`&""`: none, a seat gone or a hub
## begun with no pick), told as it changes and again as the hub begins and after a restore. Heard by
## hud (the armory hint) and feel (the stand's mark).
signal starter_picked(player: int, build: StringName)
## Sender: flow. The Armory's stands: by stand, where it stands (`places`, world pixels, its foot) and
## the build on it (`builds`, its id); both empty when there are none (out of the hub). Told as the hub
## is laid out and after a restore. For the view only. Heard by feel (the builds' staffs over the stands).
signal armory_shown(places: PackedVector2Array, builds: Array[StringName])
## Sender: flow. Seat `player`'s driven standing body is in reach of the Armory's stand of build
## `build` standing at `at` (world pixels; `&""`: of none). Sent when it changes, as the hub begins and
## after a restore. Heard by hud (the armory hint; A there sends `starter_pick_requested`).
signal armory_near_changed(player: int, build: StringName, at: Vector2)
# --- The run's end (run loop RL9, docs/milestones/run-loop.md, "The run's end") ------------------

## Sender: flow. The run reached its outcome: won (`victory`: the portal home taken) or lost (the last
## wizard down). Sent as the party's departure for the hub comes due, under the loading screen and
## Sender: flow. The run's outcome is decided (`victory` as `run_outcome_reached` will say): its
## departure for the hub begins, Departure.TICKS before that outcome is reached. Sent once a run, in the
## tick, on the tick the departure begins (never in the hub). Heard by rewards: from then on the run
## offers no Runedust, a pile not yet taken is lost (meta progression MP5d, the owner's answer of
## 2026-12-16, "No, they're lost").
signal run_outcome_decided(victory: bool)
## Sender: flow. The run reached its outcome: won (`victory`: the portal home taken) or lost (the last
## wizard down). Sent as the party's departure for the hub comes due, under the loading screen and
## before the hub's restart clears the run, so what clears on the run's end goes unseen. Heard by run,
## which ends its tally and sends `run_ended`, then `run_summary_told`.
signal run_outcome_reached(victory: bool)
## Sender: run, right after `run_ended`. The run's summary in plain values (`RunTally.rows`): a row for
## each seat that took part, in seat order, each with `seat`, `victory`, `ticks`, `seed`, `run`,
## `biome`, `players`, its `stats` (`RunTally.KEYS` to whole numbers) and the party's best of each
## (`best`, `best_seat`, `leads`). Sent before the restart to the hub clears the run. Heard by hud,
## which keeps it (the view's only) and, back in the hub, shows each player their end panel.
signal run_summary_told(rows: Array[Dictionary])
## Sender: rewards. `player` paid `coins` from the coin stack of the body it drives: a shelf item
## bought, a shop's reroll sign, a merge at the Spellmerger. Heard by run (the tally's coins spent).
signal coins_spent(player: int, coins: int)
# --- The guide's speech and the awakening (hub awakening HA-N, docs/milestones/hub-awakening.md) ---

## Sender: flow. In the hub (`HubRules`): the guide standing there (the first prop of the role `guide`,
## `PropBase.ROLE_GUIDE`: the Runekeeper), its actor id `actor` (`Actors.NONE`: none, or the hub left),
## `at` the top middle of its hurt box in world pixels (where a speech box sits over it) and what it
## says (`lines`; null: nothing). Sent as it changes, and again once a restore changes what was sent.
## For the view only. Heard by hud (the speech box).
signal guide_placed(actor: int, at: Vector2, lines: GuideLines)
## Sender: flow. In the hub: the seats whose wizards stand within the guide's talking reach
## (`GuideLines.reach`, from its feet), a bit each; 0 with no guide or out of the hub. Sent as it
## changes. For the view only. Heard by hud (a seat in reach is talked to).
signal guide_near_changed(seats: int)
## Sender: flow. In the hub: the guide entered its pulse `level` (1 to 3: its states `pulse_1`,
## `pulse_2`, `pulse_3`), its ring going out from `origin` (world pixels, its feet). Told once a pulse.
## For the view only. Heard by hud (the stir lines at 1 and 2, the intro after 3); Feel draws from it
## later (HA5).
signal awakening_pulsed(level: int, origin: Vector2)
## Sender: flow. In the hub: the awakening's level (0 asleep to 3 awake) with no ring to play: 0 as the
## hub starts, and the level reached when it was not reached by a pulse just told (a restore, a machine
## joining). For the view only. Heard by hud (awake at 3, so the intro is there to say); Feel later.
signal awakening_level(level: int)
## Sender: hud. The speech box (one for the party) shows `line`, said by the actor `actor` (an empty
## line: the box shut). The HUD's own, each machine's: nothing in the game hears it. Heard by the
## speaker's look (`PropLook`: its talking frames while the box is open on it, its talk cue as each
## line shows; `PropStateLook.talk`).
signal speech_changed(actor: int, line: String)
## Sender: flow. In the hub: whether its dark is shown (hub awakening HA5, "The dark, in Feel"): true
## while the guide has not reached its third pulse (`HubRules.PULSES`), false from the moment it does
## (told after that pulse's `awakening_pulsed`, so the view's reveal rides its ring), out of the hub
## and with no guide. Sent as it changes, and again once a restore changes what was sent. For the view
## only. Heard by feel (`hub_dark.gd`: the dark, and with pulse 3, the reveal).
signal hub_dark_shown(shown: bool)
