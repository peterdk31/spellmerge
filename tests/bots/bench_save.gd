extends RefCounted
## The save a bench of many runs plays on (tests/bots/playtest.gd `--runs`, tests/bots/first_playthrough.gd): a new one in
## a slot of its own, never a player's, chosen for the save keeper (the one writer) and Run (which reads it at each hub's
## start) as the save picker chooses one, and the hub's acts sent as the place menu sends them.
##
##     var why: String = save.open(tree.root, "user://bench_slot_")   # "" when done
##     var back: String = await save.act(next, func() -> void: await tree.process_frame)

## The seat whose place commands it sends (any seat may: answer 10), and the frames an act is waited for.
const SEAT: int = 0
const WAIT: int = 120
const SLOT: int = 0
## What `act` answers when the game said nothing.
const NO_ANSWER: String = "no answer"

var slots: SaveSlots = null
var _events: EventBus = null
var _told: RunMeta = null
## The last act sent, as it came back (`place_act_done`'s reason; null: not yet).
var _back: Variant = null


## Makes the save anew at `prefix` and chooses it. `prepare` (the SaveFile) fills it in first, when given. "" or why not.
func open(root: Node, prefix: String, prepare: Callable = Callable()) -> String:
	var keeper: Node = root.get_node("Hud").get("_save_keeper") as Node
	if keeper == null:
		return "the HUD has no save keeper"
	slots = SaveSlots.new(prefix)
	slots.delete(SLOT)
	var file: SaveFile = slots.create(SLOT)
	if prepare.is_valid():
		prepare.call(file)
	keeper.set("slots", slots)
	root.get_node("Run").set("slots", slots)
	_events = EventBus.of(root)
	_events.place_act_done.connect(_on_act_done)
	_events.hub_meta_told.connect(func(meta: RunMeta) -> void: _told = meta)
	_events.save_slot_chosen.emit(SLOT)
	return ""


func delete() -> void:
	slots.delete(SLOT)


## Sends the act `next` ({"place", "row", "arg"}) and waits until it came back and, done, the hub's meta was told anew;
## `frame` waits for a frame. "" when done, else why not.
func act(next: Dictionary, frame: Callable) -> String:
	_back = null
	_told = null
	_events.place_act_requested.emit(SEAT, next["place"], next["row"], int(next.get("arg", 0)))
	for waited in WAIT:
		if _back != null and (_back != "" or _told != null):
			break
		await frame.call()
	return String(_back) if _back != null else NO_ANSWER


func _on_act_done(seat: int, _place: StringName, _row: StringName, why: String) -> void:
	if seat == SEAT:
		_back = why
