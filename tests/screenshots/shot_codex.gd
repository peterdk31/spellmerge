extends "res://tests/support/screenshot.gd"
## Screenshots of the codex (meta progression MP12, docs/milestones/meta-progression.md, "The codex"):
## a save in play that has found four reactions and three foes (a slot of the shot's own). The party
## lands in the hub with the Archivist's islet raised; seat 0's wizard walks to the codex place, its A
## opens the place's pages (the generic place menu, `codex_pages`), and A on Reactions opens its reader:
## four of the page found, the rest as "???" (`codex_menu`, `codex_menu_3x`); the foes' page, three
## found and the rest as their silhouettes (`codex_foes_3x`). Then in a run a fifth
## reaction is found: its toast at the picture's top (`codex_toast`), then the page's first milestone,
## 10 Runedust (`codex_milestone`), written to the save.

const WorldWalk := preload("res://tests/support/world_walk.gd")
const PREFIX: String = "user://shot_codex_slot_"
const SLOT: int = 0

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
	var reactions := registry.call(&"get_resource", CodexPage.FOLDER, &"reactions") as CodexPage
	var foes := registry.call(&"get_resource", CodexPage.FOLDER, &"foes") as CodexPage
	var reaction_ids: Array[CodexEntry] = reactions.entries(registry)
	for at in 4:
		slots.open(SLOT).add_meta_id(SaveMeta.CODEX_SEEN, CodexPage.seen_id(CodexSource.REACTION, reaction_ids[at].id))
	var foe_ids: Array[CodexEntry] = foes.entries(registry)
	for at in 3:
		slots.open(SLOT).add_meta_id(SaveMeta.CODEX_SEEN, CodexPage.seen_id(CodexSource.FOE, foe_ids[at].id))
	saver.set("slots", slots)
	root.get_node("Run").set("slots", slots)
	_events.emit_signal("save_slot_chosen", SLOT)
	input.call("add_virtual_device", 0)
	var codex: Node = saver.get("codex") as Node
	# The hub with the Archivist rescued and its islet raised.
	var islet: IsletBase = load("res://content/islets/archivist/archivist_islet.tres") as IsletBase
	var meta := RunMeta.new()
	meta.add(RunMeta.FOLK, islet.folk)
	meta.add(RunMeta.ISLETS, islet.id)
	_frames.call(&"hold_meta", meta)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null, 240):
		fail("the hub did not start")
		return
	await settle(30)
	var islets: HubIslets = _flow.get(&"islets") as HubIslets
	var place: Vector2 = islets.origin_of(islet) + islet.place_at
	Actor.set_local_place_of(_flow.call("get_wizard", 0) as Node2D, place + Vector2(-12.0, 22.0))
	await settle(40)
	var pages: Control = hud.call("get_place", 0) as Control
	tap(0, &"take")
	if not await wait_for(func() -> bool: return bool(pages.call("is_open")) and not bool(pages.call("is_moving")), 90):
		fail("A at the codex did not open its pages")
		return
	await settle(10)
	await shot("codex_pages")
	tap(0, &"accept")
	var reader: Control = codex.call("menu", 0) as Control
	if not await wait_for(func() -> bool: return bool(reader.call("is_open")) and not bool(reader.call("is_moving")), 90):
		fail("A on Reactions did not open its reader")
		return
	if int(reader.call("found")) != 4:
		fail("the reader shows %d found, not 4" % int(reader.call("found")))
		return
	await settle(10)
	var image: Image = await grab()
	save(image, "codex_menu")
	save_crop(image, (reader.get_global_rect().get_center() * 2.0).round(), "codex_menu_3x", Vector2i(110, 90), 3)
	_focus_back(0)
	await settle(20)
	# The foes' page, three found: the rest as their silhouettes.
	codex.call("read", 0, foes)
	if not await wait_for(func() -> bool: return bool(reader.call("is_open")) and not bool(reader.call("is_moving")), 90):
		fail("the foes' reader did not open")
		return
	await settle(10)
	image = await grab()
	save_crop(image, (reader.get_global_rect().get_center() * 2.0).round(), "codex_foes_3x", Vector2i(110, 90), 3)
	_focus_back(0)
	await settle(20)
	# A run: a fifth reaction found, its toast, then the page's first milestone. The hub is left first
	# (`stop_run`), so its bodies have gone before the run's world begins.
	_flow.call("stop_run")
	await settle(3)
	var walk := WorldWalk.new(root)
	if not walk.begin(1):
		fail("the world did not start")
		return
	await settle(30)
	codex.set("in_run", true)
	codex.set("dev", false)
	if not bool(codex.call("find", CodexSource.REACTION, reaction_ids[4].id)):
		fail("the fifth reaction was not recorded")
		return
	var toast: Control = codex.call("toast") as Control
	if not await wait_for(func() -> bool: return not bool(toast.call("is_moving")), 60):
		fail("the toast did not land")
		return
	await settle(6)
	image = await grab()
	save_crop(image, (toast.get_global_rect().get_center() * 2.0).round(), "codex_toast", Vector2i(220, 40), 2)
	if not await wait_for(func() -> bool: return String(toast.call("showing")).begins_with("Codex:") and not bool(toast.call("is_moving")), 400):
		fail("the milestone's toast did not show")
		return
	await settle(6)
	image = await grab()
	save_crop(image, (toast.get_global_rect().get_center() * 2.0).round(), "codex_milestone", Vector2i(220, 40), 2)
	save(image, "codex_milestone_whole")
	var kept: SaveMeta = slots.open(SLOT).meta()
	if not kept.has(SaveMeta.MILESTONES, &"codex_reactions_5") or kept.runedust != 10:
		fail("the milestone was not written (%d Runedust)" % kept.runedust)
		return
	_flow.call("stop_run")
	_frames.call(&"hold_meta", null)
	slots.delete(SLOT)
	await settle(3)


## Seat `seat`'s open panel closed (its B).
func _focus_back(seat: int) -> void:
	tap(seat, &"back")
