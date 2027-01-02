extends "res://tests/support/screenshot.gd"
## Screenshots of the hub folk (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and
## islets"): the five folk's looks side by side at 3x (`folk_looks`); a folk's cage in a run's room
## (`folk_cage_run`), broken by a seat's bolt with the folk rising in its beam (`folk_cage_beam`) and
## open after (`folk_cage_broken`); the Wright waiting at the coast beside its dark rune
## (`folk_waiting`; `folk_hailing` before anybody comes up to it), walking its bridge once its islet is raised (`folk_walking`) and at its place on its
## raised islet at a later landing (`folk_at_place`). The hub's meta is held on the frames service, as
## the islets' screenshots do.

const WorldWalk := preload("res://tests/support/world_walk.gd")

var _input: Node = null
var _flow: Node = null
var _frames: Node = null
var _events: EventBus = null


func take() -> void:
	if not need(["PlayerInput", "Hud", "Flow", "Events", "Frames", "Run", "Registry"]):
		return
	_input = root.get_node("PlayerInput")
	_flow = root.get_node("Flow")
	_frames = root.get_node("Frames")
	_events = EventBus.of(root)
	_input.call("add_virtual_device", 0)
	_looks()
	await _cage()
	await _hub()
	_flow.call("stop_run")
	_frames.call(&"hold_meta", null)
	await settle(3)


## The five folk's looks, frame 0 of each, side by side on the void's dark at 3x.
func _looks() -> void:
	var folk: Array[FolkBase] = FolkBase.all_of(root.get_node("Registry"))
	var size := Vector2i(64, 96)
	var gap: int = 8
	var sheet := Image.create(gap + folk.size() * (size.x + gap), size.y + gap * 2, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.12, 0.10, 0.2))
	for i in folk.size():
		var look: Image = folk[i].look.get_image()
		look.convert(Image.FORMAT_RGBA8)
		var frame: Rect2i = Rect2i(folk[i].frame_rect(0))
		sheet.blend_rect(look, frame, Vector2i(gap + i * (size.x + gap), gap))
	sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
	save(sheet, "folk_looks")


## A cage in the first boss's room of a world (no fights), the wizard below it; broken by its bolt.
func _cage() -> void:
	var walk := WorldWalk.new(root)
	if not walk.begin(1):
		fail("the world did not start")
		return
	var boss: int = walk.boss_room(0)
	var props: RunProps = _flow.get(&"run_props") as RunProps
	props.add(boss, FolkBase.cage_of(&"wright"))
	var biome: BiomeWorld = _flow.get(&"biome") as BiomeWorld
	var wizard: Actor = _flow.call("get_wizard", 0) as Actor
	Actor.set_local_place_of(wizard, RunProps.spot_in(biome.room_rect(boss)) + Vector2(0.0, 56.0))
	# The wizard put in the boss's room: the room is entered (once), and its cage stands.
	var found: Array[Actor] = []
	var standing := func() -> bool:
		found.clear()
		for node: Node in _flow.call("room_props"):
			var prop := node as Actor
			if prop != null and FolkBase.is_cage(prop.prop.id):
				found.append(prop)
		return not found.is_empty()
	if not await wait_for(standing, 300):
		fail("the cage did not stand")
		return
	await settle(30)
	var cage: Actor = found[0]
	if found.size() != 1:
		fail("one cage, not %d" % found.size())
		return
	var at: Vector2 = cage.local_place() + Vector2(0.0, -16.0)
	await snap(at, "folk_cage_run", Vector2i(96, 64), 3)
	root.get_node("Run").set(&"cages", [CagedFolk.of(boss, &"wright", false)] as Array[CagedFolk])
	_events.hit_landed.emit(wizard.id, cage, 10.0, cage.local_place(), &"shot", -1, &"bolt")
	await settle(40)
	await snap(at + Vector2(0.0, -24.0), "folk_cage_beam", Vector2i(96, 80), 3)
	await settle(150)
	await snap(at, "folk_cage_broken", Vector2i(96, 64), 3)
	_flow.call("stop_run")
	await settle(5)


## The Wright waiting at the coast; its islet raised and its walk; at its place at a later landing.
func _hub() -> void:
	var wright: IsletBase = load("res://content/islets/wright/wright_islet.tres") as IsletBase
	var ready_meta := RunMeta.new()
	ready_meta.add(RunMeta.FOLK, wright.folk)
	if not await _land(ready_meta):
		return
	var islets: HubIslets = _flow.get(&"islets") as HubIslets
	var socket: Vector2 = islets.socket_at(wright)
	await settle(24)
	await snap(socket + Vector2(30.0, -20.0), "folk_hailing", Vector2i(220, 124), 2)
	Actor.set_local_place_of(_flow.call("get_wizard", 0) as Node2D, socket + Vector2(14.0, 6.0))
	await settle(20)
	_events.place_near_changed.emit(0, wright.id, socket)
	await settle(20)
	await snap(socket + Vector2(-10.0, -40.0), "folk_waiting", Vector2i(120, 68), 2)
	tap(0, &"take")
	await settle(12)
	tap(0, &"accept")
	var feel: Node = root.get_node_or_null("Feel")
	var walking := func() -> bool:
		var shown: Dictionary = feel.call("hub_folk").call("shown") if feel != null else {}
		return shown.has(&"wright") and int(shown[&"wright"][0]) == 1
	if not await wait_for(walking, 600):
		fail("the Wright did not walk")
		return
	await settle(40)
	await snap(islets.bridge_of(wright).get_center() + Vector2(-30.0, -20.0), "folk_walking", Vector2i(140, 80), 2)
	var up := RunMeta.new()
	up.add(RunMeta.FOLK, wright.folk)
	up.add(RunMeta.ISLETS, wright.id)
	if not await _land(up):
		return
	islets = _flow.get(&"islets") as HubIslets
	var place: Vector2 = islets.origin_of(wright) + wright.place_at
	Actor.set_local_place_of(_flow.call("get_wizard", 0) as Node2D, place + Vector2(36.0, 20.0))
	await settle(60)
	await snap(place + Vector2(0.0, -20.0), "folk_at_place", Vector2i(120, 68), 2)
	await _calling()


## The Scribe calling the party over, its islet raised and nothing bought at the tome: seen from where a wizard lands,
## and the place; then with a boon bought.
func _calling() -> void:
	var scribe: IsletBase = load("res://content/islets/scribe/scribe_islet.tres") as IsletBase
	var meta := RunMeta.new()
	meta.add(RunMeta.FOLK, scribe.folk)
	meta.add(RunMeta.ISLETS, scribe.id)
	if not await _land(meta):
		return
	var place: Vector2 = (_flow.get(&"islets") as HubIslets).origin_of(scribe) + scribe.place_at
	var wizard: Node2D = _flow.call("get_wizard", 0) as Node2D
	print("The Scribe's place is %s from where a wizard lands" % (place - (wizard as Actor).local_place()))
	await settle(60)
	await shot("scribe_calls_landed")
	Actor.set_local_place_of(wizard, place + Vector2(20.0, 44.0))
	await settle(90)
	await shot("scribe_calls_near")
	await snap(place + Vector2(0.0, -60.0), "scribe_calls", Vector2i(160, 120), 3)
	meta.set_rank(&"might", 1)
	if not await _land(meta):
		return
	Actor.set_local_place_of(_flow.call("get_wizard", 0) as Node2D, place + Vector2(20.0, 44.0))
	await settle(90)
	await snap(place + Vector2(0.0, -60.0), "scribe_bought", Vector2i(160, 120), 3)


## A landing in the hub with `meta` (held, as a circle run's), its first wizard stood.
func _land(meta: RunMeta) -> bool:
	_frames.call(&"hold_meta", meta)
	_events.emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return _flow.get("mode") == &"hub" and _flow.call("get_wizard", 0) != null, 240):
		fail("the hub did not start")
		return false
	await settle(20)
	return true
