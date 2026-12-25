extends RefCounted
## The native module's pool of threads, made before play (perf plan T4-11g).
##
## The module's wide loops (`jobs::for_spans`, native/src/jobs.cpp) share one pool, made the first
## time a loop is wide enough to ask for it, with no lock round its making (`run`: the test of the
## pool's pointer and the `new`). On one thread that is safe. With the tick on a thread of its own
## (perf plan T4-11) a step's loop and the frame's drawing could each be the first, at the same
## moment, and make two. Once the pool is there the two threads share it safely: a loop asked for
## while another runs is run by its caller alone (`busy`), and only the loop that holds the pool
## adds workers to it.
##
## So the main thread makes it, once, as the first projectile manager takes its kernel
## (`ProjectileManager.set_native`): one wide loop that does nothing to the game, the light kernel's
## clearing of a grid (`LightKernel.light_grid_clear`, which reads only its object's `rgb` and
## writes zeros into it) over a grid of this script's own, just wide enough to ask for threads. The
## module has no call that only makes the pool, and this step adds none (native/ was not to be
## changed here). Where the module is not loaded, or the machine has too few cores for a loop to be
## wide, there is no pool to make and nothing to race for.
##
## GDScript cannot see the pool: that the call makes it is read off jobs.cpp and light_grid.cpp
## (`GRID_THREADS_FROM`, `GRID_SPAN`), and tests/core/test_native_pool.gd checks only that the loop
## ran over the whole grid.

const NativeScript := preload("res://core/native/native.gd")
## Not state (core/sim/README.md): whether this process has made the pool.
const DERIVED: Array[StringName] = [&"pool_made"]
## The grid's cells: the fewest the light kernel runs wide (its GRID_THREADS_FROM), four spans of
## its GRID_SPAN, so the loop asks for the pool wherever a loop may have a second thread.
const CELLS: int = 16384

## The grid the loop clears (the light kernel asks its object for `rgb`, three floats a cell).
class Grid:
	extends RefCounted
	var rgb: PackedFloat32Array = PackedFloat32Array()

## True once `make` has run its loop in this process.
static var pool_made: bool = false


## Makes the pool, the first time it is called (see the class doc). The main thread's, before the
## tick's thread first steps. False where there is no native module.
static func make() -> bool:
	if pool_made:
		return true
	pool_made = run_wide_loop()
	return pool_made


## One wide loop of the module that changes nothing of the game: true when it ran over the whole
## grid (every float it was handed is 0 after).
static func run_wide_loop() -> bool:
	var kernel: Object = NativeScript.light_kernel()
	if kernel == null or not kernel.has_method(&"light_grid_clear"):
		return false
	var grid := Grid.new()
	grid.rgb.resize(CELLS * 3)
	grid.rgb.fill(1.0)
	kernel.call(&"light_grid_clear", grid)
	return grid.rgb[0] == 0.0 and grid.rgb[CELLS * 3 - 1] == 0.0 and grid.rgb.count(0.0) == CELLS * 3
