extends RefCounted
## Feel's parts of the picture and its measure, named to the developer's view (`DevView`,
## core/display/dev_view.gd; the owner, 2026-12-14: "Is it the lighting pass? The motes?"): each part
## switched off hides its nodes (or, for a setting's look, switches the setting off as the pause menu
## would, and back), so the performance overlay (F3, hud/menus/dev/perf_overlay.gd) and the
## benchmark's `--off=` tell what each costs a frame. Made by Feel's `_ready` (`feel.gd`).
##
## View only: only Feel's own nodes and settings are touched, never a body, a room's node the
## simulation reads, or a rule. The parts, in the overlay's key order:
##  - `light`: the light pass (`SpellLight`'s LightApply rect, its one screen read);
##  - `light_half`: the light's factor at half size (`LightTargets.set_half_size`; the owner, 2026-12-14:
##    "switch the light between half and full size live"): off, it is worked out at the view's full
##    size, as before the half-size light, to compare the two on a real GPU;
##  - `shadows`: the "Shadows" setting (the bodies' shadows and the light's blockers);
##  - `dark`: the dark over unseen rooms, the void backdrop and its tiles, and the hub's darkness;
##  - `motes`: every mote pool of the spectacle (the air's, the void's, the standing ones);
##  - `mist`: every mist of the spectacle;
##  - `spectacle`: everything the spectacle draws (the five above but the dark, and its jets, glows);
##  - `cover`: the ground cover's views;
##  - `ground`: the laid pieces' floors near the views (their art, bake, holes and wall art);
##  - `bakes`: the floors' bakes alone (`FloorBake`'s shown sprite);
##  - `particles`: the hit and cast particles (`Feel.particles_enabled`);
##  - `marks`: the world's marks (the gates' marks, the mouths' signs and looks).

const SpectacleScript := preload("res://gameplay/feel/spectacle.gd")
const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const PlacedMotesScript := preload("res://gameplay/feel/placed_motes.gd")
const MistScript := preload("res://gameplay/feel/mist.gd")

## The parts' ids and labels, in order.
const PARTS: Array[StringName] = [&"light", &"light_half", &"shadows", &"dark", &"motes", &"mist", &"spectacle", &"cover", &"ground", &"bakes", &"particles", &"marks"]
const LABELS: Dictionary[StringName, String] = {
	&"light": "Light pass", &"light_half": "Half-size light", &"shadows": "Shadows", &"dark": "Dark, unseen, void", &"motes": "Motes",
	&"mist": "Mist", &"spectacle": "Spectacle (all)", &"cover": "Cover", &"ground": "Ground",
	&"bakes": "Floor bakes", &"particles": "Particles", &"marks": "World marks",
}
const MEASURE: StringName = &"feel"
const FLOOR_PATH: NodePath = ^"Floor"
const SHOWN_PATH: NodePath = ^"FloorBakeShown"

## The Feel whose parts these are (not kept alive by them).
var _feel: WeakRef = null
## Whether a setting this switched off was on (put back as the part comes back).
var _shadows_were: bool = false
var _particles_were: bool = false


func _init(feel: Node) -> void:
	_feel = weakref(feel)


## Name every part and the measure to `view`.
func name_to(view: DevView) -> void:
	for id in PARTS:
		view.add_part(id, LABELS[id], _apply.bind(id))
	view.add_measure(MEASURE, "Feel", _start, _read, _stop)


func _apply(on: bool, id: StringName) -> void:
	var feel: Node = _feel.get_ref() as Node
	if feel == null:
		return
	var spectacle: SpectacleScript = feel.call(&"spectacle") as SpectacleScript
	match id:
		&"shadows":
			_switch_shadows(spectacle, on)
		&"particles":
			_switch_particles(feel, on)
		&"light_half":
			if spectacle != null and spectacle.light != null:
				spectacle.light.targets.set_half_size(on)
		_:
			for item in items_of(feel, id):
				if on:
					DevView.show_again(item, id)
				else:
					DevView.hide(item, id)


## The canvas items part `id` hides in `feel` now (made afresh: a light, a mist or a bake made since
## is among them).
static func items_of(feel: Node, id: StringName) -> Array[CanvasItem]:
	var out: Array[CanvasItem] = []
	var spectacle: SpectacleScript = feel.call(&"spectacle") as SpectacleScript
	match id:
		&"light":
			if spectacle != null and spectacle.light != null and spectacle.light.apply != null:
				out.append(spectacle.light.apply)
		&"dark":
			for name: StringName in [&"_unseen", &"_void", &"_void_tiles", &"_hub_dark"]:
				_add(out, feel.get(name))
		&"motes":
			_add_children(out, spectacle, func(child: Node) -> bool: return child is MotesScript or child is PlacedMotesScript)
		&"mist":
			_add_children(out, spectacle, func(child: Node) -> bool: return child is MistScript)
		&"spectacle":
			_add_children(out, spectacle, func(_child: Node) -> bool: return true)
			if spectacle != null and spectacle.light != null:
				_add(out, spectacle.light.apply)
		&"cover":
			_add(out, feel.get(&"_cover_rooms"))
		&"ground", &"bakes":
			var ground: Object = feel.get(&"_ground_layout")
			if ground != null:
				for root: Node in ground.call(&"laid_roots"):
					var floor := root.get_node_or_null(FLOOR_PATH) as CanvasItem
					if floor == null:
						continue
					if id == &"ground":
						out.append(floor)
					else:
						_add(out, floor.get_node_or_null(SHOWN_PATH))
		&"marks":
			for name: StringName in [&"_gate_world_marks", &"_mouth_symbols", &"_mouths"]:
				_add(out, feel.get(name))
	return out


static func _add(out: Array[CanvasItem], node: Variant) -> void:
	var item := node as CanvasItem
	if item != null and is_instance_valid(item):
		out.append(item)


static func _add_children(out: Array[CanvasItem], parent: Node, wanted: Callable) -> void:
	if parent == null:
		return
	for child in parent.get_children():
		if child is CanvasItem and bool(wanted.call(child)):
			out.append(child as CanvasItem)


func _switch_shadows(spectacle: SpectacleScript, on: bool) -> void:
	if spectacle == null:
		return
	if not on and spectacle.shadows_on:
		_shadows_were = true
		spectacle.set_shadows(false)
	elif on and _shadows_were:
		_shadows_were = false
		spectacle.set_shadows(true)


func _switch_particles(feel: Node, on: bool) -> void:
	if not on and bool(feel.get(&"particles_enabled")):
		_particles_were = true
		feel.set(&"particles_enabled", false)
	elif on and _particles_were:
		_particles_were = false
		feel.set(&"particles_enabled", true)


## Feel's step timed by `clock` from now (`Feel.profile_parts`).
func _start(clock: Callable) -> void:
	var feel: Node = _feel.get_ref() as Node
	if feel != null:
		feel.call(&"profile_parts", clock)


## Feel's step no longer timed.
func _stop() -> void:
	var feel: Node = _feel.get_ref() as Node
	if feel != null:
		feel.set(&"step_profile", PackedInt64Array())
		feel.set(&"profile_clock", Callable())


## Feel's step's microseconds since `_start` (0 untimed).
func _read() -> int:
	var feel: Node = _feel.get_ref() as Node
	if feel == null:
		return 0
	var total: int = 0
	for usec: int in feel.get(&"step_profile") as PackedInt64Array:
		total += usec
	return total
