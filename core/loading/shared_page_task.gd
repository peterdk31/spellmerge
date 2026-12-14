extends "res://core/loading/load_task.gd"
## The shared texture pages built behind the loading screen before the first play (the drawing
## audit's follow-up, 2026-12-14; core/base/texture_page.gd, "The shared pages"): the small art of
## every foe kind (`enemies`), prop (`props`) and room (`rooms`: its decals) packed onto a few big pages,
## so the y-sorted bodies, props and decals of any kind read one texture and batch into one draw call.
## Its steps, one a frame: the gathering, the pixels read READ_A_UNIT textures a step, then the packing. Built once
## a session (`built`): the pages are kept, as the textures they copy are. View only: nothing of the
## game reads the pages.

## The content folders whose art goes on the shared pages.
const FOLDERS: Array[StringName] = [&"enemies", &"props", &"rooms"]
## The ground art, baked into the floors and never drawn among the bodies: left off.
const SKIP_DIRS: PackedStringArray = ["res://art/grounds/"]
## Textures read a unit (a frame of the loading screen).
const READ_A_UNIT: int = 16

## True once the pages are built this session.
static var built: bool = false

## The units the loading bar counts it as (fixed before it starts, as `Loading.run` adds them up then):
## the gathering, the reading, the packing.
const UNITS: int = 8

var _registry: Node = null
var _build: TexturePage.SharedBuild = null
## Steps taken, and the steps it will take (known once gathered).
var _steps: int = 0
var _units: int = 2
## The microseconds its units took, all together (told once as it ends: the web's load time).
var _usec: int = 0


func units() -> int:
	return UNITS


## Its steps so far as a share of UNITS, the last only once it is built.
func units_done() -> int:
	if built:
		return UNITS
	return mini(UNITS - 1, _steps * UNITS / maxi(_units, 1))


func begin(host: Node) -> void:
	_registry = host.get_node_or_null(^"/root/Registry")
	_build = TexturePage.SharedBuild.new()
	_build.skip_dirs = SKIP_DIRS


func step() -> void:
	if is_done():
		return
	var began: int = Time.get_ticks_usec()
	_step()
	_steps += 1
	_usec += Time.get_ticks_usec() - began
	if built:
		print("Shared texture pages: %d textures on %d pages in %.1f ms (%d steps)" % [TexturePage.shared_count(), TexturePage.shared_pages.size(), _usec / 1000.0, _steps])


func _step() -> void:
	if _steps == 0:
		if _registry != null:
			for folder: StringName in FOLDERS:
				_build.gather(_registry.call(&"get_all", folder))
		_units = 2 + ceili(float(_build.count()) / float(READ_A_UNIT))
	elif _build.read(READ_A_UNIT):
		_build.seal()
		built = true


func is_done() -> bool:
	return built


func end() -> void:
	_build = null


## Builds the pages at once, unless built (what a scripted run, which has no loading screen, calls to
## draw as a player's game does: the benchmarks, a screenshot).
static func build_now(host: Node) -> void:
	if built:
		return
	var task := new()
	task.begin(host)
	var guard: int = 0
	while not task.is_done() and guard < 100000:
		task.step()
		guard += 1
	task.end()
