extends RefCounted
## A bot's errand in the hub (the owner, 2026-11-20, after #886: the bots' runs start in the hub,
## where each bot sets up its build as a player would, and the run starts through the hub's own run
## start, so what it carries in is its loadout). Bot code, never the game's: it reads what a person
## reads off the screen (its own staffs and bags, the inventory menu; where the teleporter stone
## stands, the room's props by role, and whether it is lit, `Flow.is_stone_lit`), and the bot
## (bench/bots/bot.gd) plays it through its seat's input and the requests a person's HUD sends: the
## walk, A as the gamepad's (`take`, the pickup key, on the lit stone, which the HUD's panels turn into the command
## `run_requested`), and the requests `ask` names.
##
## The stages, in order (`stage`):
## - ARMORY (run loop RL9b): with a build named for it (`pick`, a starter build's id, `plan_hub`'s), walk
##   to that build's stand (where the Armory shows it, `armory_shown`: `stands`) and press A there
##   (`starter_pick_requested`, the command the armory hint's A sends: `command`) once the stand in
##   reach is that build's (`armory_near_changed`: `near_stand`), again every RETRY ticks until the pick
##   is told back (`starter_picked`: `picked`), at most PICK_TRIES times and ARMORY_TICKS in all. With
##   none named the run takes the default (the set's first; nothing to press): on to STONE, past CODE
##   and BUILD (the owner, 2026-12-04: the hub's wizard wears its build and takes into the run all it
##   holds there, and a drawn build fits no starter build's staffs; so the bots go in with the build
##   they wear, as since run loop RL8, until the owner says how a bot's hub build is to be carried).
## - CODE: with a premade staff in its build (`BuildsScript.premade_of`) that no hand of it holds,
##   the bot asks for it as the owner would since the hub shows none (hub awakening HA-C, the owner's
##   answer 5; until the Armory, run loop RL8, gives builds): the cheat code once (Ask.CODE, the
##   command `all_cards_requested` the HUD's CheatCode sends: every card, relic and premade staff),
##   then that staff, found in its staff bag, onto its free hand (Ask.HAND, `staff_hand_requested`,
##   as the inventory menu). The relics and cards the code gives too stay in the hub: a run takes
##   each seat's Armory build (run loop RL8), and bots fight nothing in the hub. One request every
##   RETRY ticks, at most REQUESTS in all. Done, or out of requests: on to BUILD.
## - BUILD: the bot sets its build (`bot.gd`, `send_build`: each staff as one `staff_cards_requested`,
##   as the builder does), then STONE. A bot with no build (an idler, a playtest's `--plain`) has
##   nothing to set.
## - STONE: walk onto the stone, to its own spot there (`spot_on`: the four seats' spots apart, so
##   nobody shoves another off), then WAIT.
## - WAIT: stand there (shoved off the stone, back to STONE). The starter (one bot of the party,
##   `starter`) presses `take` (A) while the stone is lit (every wizard of the hub on it), again every
##   RETRY ticks until the party departs.
## - DONE: the party left the hub (a run started; `left_hub`, from any stage). A later hub (the
##   run's end) is played as a bot plays a room with no fight: the runners are over by then.
##
## Bot code: it allocates only while it asks (its staffs' numbers).

enum Stage { ARMORY, CODE, BUILD, STONE, WAIT, DONE }
## A request of the HUD's the bot sends this step (`ask`; bot.gd sends it): none, the cheat code, a
## staff of its bag (`ask_staff`) onto its free hand.
enum Ask { NONE, CODE, HAND }

const RouteScript := preload("res://bench/bots/bot_route.gd")
const BuildsScript := preload("res://bench/bots/bot_builds.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")

## How near its spot on the stone a bot stops (pixels; the stone's area is 96 px across).
const SPOT_REACH: float = 6.0
## How far apart the seats' spots on the stone are from its middle (pixels, each axis).
const SPOT_APART: float = 18.0
## Ticks between two presses of one button, or two requests, that changed nothing yet (a request, a
## start).
const RETRY: int = 30
## Requests it sends for its premade staff before it goes on without it (the code and the hand, and a
## few more for a request refused).
const REQUESTS: int = 6
## The route's name for its walk to the stone (`bot_route.gd`, `aim`'s `key`).
const KEY_STONE: int = -3
## The route's name for its walk to its pick's stand at the Armory.
const KEY_ARMORY: int = -4
## How near its pick's stand it walks before it presses A (pixels; inside the stand's area).
const STAND_REACH: float = 10.0
## Presses of A at its pick's stand before it goes on without the pick.
const PICK_TRIES: int = 5
## Ticks it gives the Armory (no stand shown for its pick, a stand it cannot reach) before the run
## takes the default.
const ARMORY_TICKS: int = 1200
## How far a detour round a wall looks where the route has no way (`AISight.detour`).
const DETOUR_PROBE: float = 32.0

var stage: Stage = Stage.ARMORY
## The button to tap this step (`&""`: none), as the bot's gamepad would: `take`.
var tap: StringName = &""
## The request to send this step (Ask.NONE: none), with the staff number it puts on its free hand
## (Ask.HAND).
var ask: Ask = Ask.NONE
var ask_staff: int = Inventory.NO_STAFF
## The starter build it picks at the Armory (`&""`: none, the default), and the command to send this
## step for it (`&""`: none; `starter_pick_requested`, as the armory hint's A).
var pick: StringName = &""
var command: StringName = &""
## What it sees of the Armory: each build's stand (by id, where it stands), the stand in reach of its
## wizard (`&""`: none) and its seat's pick as told.
var stands: Dictionary = {}
var near_stand: StringName = &""
var picked: StringName = &""
var _picks_sent: int = 0
var _armory_ticks: int = 0
var _route: RouteScript = RouteScript.new()
var _since_tap: int = RETRY
var _requests: int = 0


## Start the errand afresh (a new hub, a new wizard).
func reset() -> void:
	stage = Stage.ARMORY
	tap = &""
	ask = Ask.NONE
	command = &""
	near_stand = &""
	_picks_sent = 0
	_armory_ticks = 0
	_route.reset()
	_since_tap = RETRY
	_requests = 0


## One step of the errand for the wizard of `seat` with `build` (empty: none): the way to walk (unit
## length, or ZERO), with `tap` set to the button to tap now and `ask` to the request to send now.
## `flow` is the Flow autoload; `starter` true for the bot that starts the run. BUILD is left to the
## bot (`built` moves it on).
func step(seat: int, wizard: Actor, build: Dictionary, starter: bool, flow: Node) -> Vector2:
	tap = &""
	ask = Ask.NONE
	command = &""
	_since_tap += 1
	match stage:
		Stage.ARMORY:
			return _to_armory(wizard)
		Stage.CODE:
			_ask_for_premade(wizard, build)
		Stage.STONE:
			var stone: Rect2 = stone_area(flow)
			if not stone.has_area():
				return Vector2.ZERO
			var way: Vector2 = _walk(wizard, spot_on(stone, seat), SPOT_REACH, KEY_STONE)
			if way == Vector2.ZERO:
				stage = Stage.WAIT
			return way
		Stage.WAIT:
			var stone: Rect2 = stone_area(flow)
			if not stone.grow(-SPOT_REACH).has_point(wizard.global_position):
				# Shoved off the stone (a teammate walking to its corner): back to its spot.
				stage = Stage.STONE
				return Vector2.ZERO
			if starter and bool(flow.call("is_stone_lit")) and _since_tap >= RETRY:
				_press(&"take")
	return Vector2.ZERO


## Out of the hub once its errand began: the party departed (the stone lights as every wizard is in
## its area, so a bot still walking to its corner departs too) and the errand is done.
func left_hub() -> void:
	stage = Stage.DONE


## The bot set its build (or had none to set): on to the stone.
func built() -> void:
	if stage == Stage.BUILD:
		stage = Stage.STONE


## The walk to the stand of the build it picks, and its pick (ARMORY).
func _to_armory(wizard: Actor) -> Vector2:
	_armory_ticks += 1
	if pick == &"" or picked == pick or _picks_sent >= PICK_TRIES or _armory_ticks > ARMORY_TICKS:
		# Past CODE and BUILD (the class doc): what a bot holds in the hub now goes into the run.
		stage = Stage.STONE
		return Vector2.ZERO
	if not stands.has(pick):
		# The stands are not shown yet (the hub's first tick), or no stand holds it.
		return Vector2.ZERO
	if near_stand == pick:
		if _since_tap >= RETRY:
			_picks_sent += 1
			command = &"starter_pick_requested"
			_since_tap = 0
		return Vector2.ZERO
	return _walk(wizard, stands[pick], STAND_REACH, KEY_ARMORY)


## The requests for the premade staff of `build` (CODE): the code, then the staff on a hand, one at a
## time, each once its step's RETRY ticks are up; on to BUILD once done.
func _ask_for_premade(wizard: Actor, build: Dictionary) -> void:
	var wanted: StaffItem = BuildsScript.premade_of(build)
	if wanted == null or wizard.inventory == null or _requests >= REQUESTS:
		stage = Stage.BUILD
		return
	if _since_tap < RETRY:
		return
	if holds_premade(wizard, wanted):
		stage = Stage.BUILD
		return
	var bagged: int = bagged_premade(wizard, wanted)
	if bagged != Inventory.NO_STAFF:
		ask_staff = bagged
		_send(Ask.HAND)
		return
	_send(Ask.CODE)


func _send(request: Ask) -> void:
	ask = request
	_requests += 1
	_since_tap = 0


func _press(button: StringName) -> void:
	tap = button
	_since_tap = 0


## The way for `wizard` to walk to within `reach` of `point` over the room's walls (the route's
## field over the whole room, `bot_route.gd`; round a wall toward it where the field has no way: a
## prop's ground, as the stone's, is no cell to stand in for the field), ZERO once there.
func _walk(wizard: Actor, point: Vector2, reach: float, key: int) -> Vector2:
	var feet: Vector2 = wizard.global_position
	if feet.distance_to(point) <= reach:
		return Vector2.ZERO
	var projectiles: ProjectilesScript = wizard.projectiles
	if projectiles == null:
		return Vector2.ZERO
	var way: Vector2 = _route.aim(projectiles, feet, projectiles.bounds(), RoomGrid.NO_PLACE, point, reach, wizard.wall_radius(), key)
	if way != Vector2.ZERO:
		return way
	return AISight.detour(projectiles, feet, point, DETOUR_PROBE)


## Where standing on the room's first teleporter stone counts (`HubRules.area_at`), empty with none.
static func stone_area(flow: Node) -> Rect2:
	var contents: RoomContents = flow.get(&"contents") as RoomContents
	if contents == null:
		return Rect2()
	for body: Node2D in contents.with_role(HubRules.ROLE_RUN_START):
		var stone := body as Actor
		return HubRules.area_at(stone.prop, stone.position)
	return Rect2()


## Seat `seat`'s spot on the stone's area `stone`: one corner of a square round its middle each.
static func spot_on(stone: Rect2, seat: int) -> Vector2:
	var side: Vector2 = Vector2(-1.0 if seat % 2 == 0 else 1.0, -1.0 if seat < 2 else 1.0)
	return stone.get_center() + side * SPOT_APART


## True when `stack` is the premade staff `wanted` (its staff and its cards), as a person knows it by
## its look and its name.
static func is_premade(stack: ItemStack, wanted: StaffItem) -> bool:
	return stack != null and wanted != null and stack.staff == wanted.staff and stack.cards == stack.fit(wanted.cards)


## The number of a staff of `wizard`'s staff bag (on no hand) that is the premade staff `wanted`,
## Inventory.NO_STAFF for none.
static func bagged_premade(wizard: Actor, wanted: StaffItem) -> int:
	if wizard == null or wizard.inventory == null:
		return Inventory.NO_STAFF
	for number in wizard.inventory.numbers():
		if wizard.inventory.hand_of(number) < 0 and is_premade(wizard.inventory.staff(number), wanted):
			return number
	return Inventory.NO_STAFF


## True when a hand of `wizard` holds a staff of `wanted`'s staff past the start hands (the premade
## staff, put there; its cards may be rebuilt since).
static func holds_premade(wizard: Actor, wanted: StaffItem) -> bool:
	if wizard == null or wizard.inventory == null or wanted == null:
		return false
	var hands: PackedInt32Array = wizard.inventory.hands()
	for hand in hands.size():
		if hand < BuildsScript.START_HANDS or hands[hand] == Inventory.NO_STAFF:
			continue
		var stack: ItemStack = wizard.inventory.staff(hands[hand])
		if stack != null and stack.staff == wanted.staff:
			return true
	return false
