extends "res://tests/support/screenshot.gd"
## Screenshots of the codex's combos (meta progression MP12b, docs/milestones/meta-progression.md,
## "The codex"): a save in play that has found nine combos (a slot of the shot's own). The party lands
## in the hub, and seat 0 reads the combos page: nine found, each drawn as its cards' icons with its
## cards' names, the rest as "???" and their cards' silhouettes (`codex_combos`, `codex_combos_3x`).
## Then in a run seat 0's wizard puts fire and a bolt on its first staff: Spells tells the combo as the
## staff is built (`combo_cast`), and the codex keeper's toast says it is new (`codex_combo_toast`),
## written to the save.

const WorldWalk := preload("res://tests/support/world_walk.gd")
const PREFIX: String = "user://shot_codex_combos_slot_"
const SLOT: int = 0
## The combo the run's staff makes (not among those found before).
const MADE: StringName = &"burning_bolt"

var _flow: Node = null
var _frames: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Frames", "Run", "Registry"]):
		return
	var input: Node = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_frames = root.get_node("Frames")
	_events = EventBus.of(root)
	var hud: Node = root.get_node("Hud")
	var saver: Node = hud.get("_save_keeper") as Node
	if saver == null:
		fail("the HUD has no save keeper")
		return
	var slots := SaveSlots.new(PREFIX)
	slots.delete(SLOT)
	slots.create(SLOT)
	var registry: Node = root.get_node("Registry")
	var combos := registry.call(&"get_resource", CodexPage.FOLDER, &"combos") as CodexPage
	if combos == null:
		fail("no combos page")
		return
	var entries: Array[CodexEntry] = combos.entries(registry)
	# Every other of the first eighteen found, so the page shows found and unknown rows together.
	var found: int = 0
	for at in range(0, 18, 2):
		if entries[at].id == MADE:
			continue
		slots.open(SLOT).add_meta_id(SaveMeta.CODEX_SEEN, CodexPage.seen_id(CodexSource.COMBO, entries[at].id))
		found += 1
	saver.set("slots", slots)
	root.get_node("Run").set("slots", slots)
	_events.emit_signal("save_slot_chosen", SLOT)
	input.call("add_virtual_device", 0)
	var codex: Node = saver.get("codex") as Node
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null, 240):
		fail("the hub did not start")
		return
	await settle(30)
	var reader: Control = codex.call("menu", 0) as Control
	if not bool(codex.call("read", 0, combos)):
		fail("the combos page did not open")
		return
	if not await wait_for(func() -> bool: return bool(reader.call("is_open")) and not bool(reader.call("is_moving")), 90):
		fail("the combos' reader did not open")
		return
	if int(reader.call("found")) != found:
		fail("the reader shows %d found, not %d" % [int(reader.call("found")), found])
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "codex_combos")
	save_crop(image, (reader.get_global_rect().get_center() * 2.0).round(), "codex_combos_3x", Vector2i(110, 90), 3)
	tap(0, &"back")
	await settle(20)
	# A run: fire and a bolt on seat 0's first staff make a combo, told as the staff is built.
	_flow.call("stop_run")
	await settle(3)
	var walk := WorldWalk.new(root)
	if not walk.begin(1):
		fail("the world did not start")
		return
	await settle(30)
	codex.set("in_run", true)
	codex.set("dev", false)
	var wizard: Actor = _flow.call("get_wizard", 0) as Actor
	if wizard == null or wizard.inventory == null:
		fail("no wizard for seat 0")
		return
	wizard.inventory.give_cards({&"fire": 1, &"bolt": 1})
	if wizard.inventory.set_cards(0, [&"fire", &"bolt"] as Array[StringName]) != Inventory.Refusal.NONE:
		fail("no fire and bolt on P1's staff")
		return
	var toast: Control = codex.call("toast") as Control
	if not await wait_for(func() -> bool: return String(toast.call("showing")) == "New in the codex: Burning bolt" and not bool(toast.call("is_moving")), 120):
		fail("the combo's toast did not show (%s)" % String(toast.call("showing")))
		return
	await settle(6)
	image = await grab()
	save_crop(image, (toast.get_global_rect().get_center() * 2.0).round(), "codex_combo_toast", Vector2i(220, 40), 2)
	save(image, "codex_combo_toast_whole")
	if not slots.open(SLOT).meta().has(SaveMeta.CODEX_SEEN, CodexPage.seen_id(CodexSource.COMBO, MADE)):
		fail("the combo was not written to the save")
		return
	_flow.call("stop_run")
	slots.delete(SLOT)
	await settle(3)
