extends "res://tests/support/suite.gd"
## Where bodies part the mist, worked out by the GPU (gameplay/feel/mist_parting_gpu.gd; the owner's
## decisions of 2026-11-22 and 2026-12-14) against the CPU's (MistParting's GDScript, MoteKernel's to
## the bit) over the same walks: every cell within a byte, frame after frame. It needs a renderer with
## compute (the Mobile renderer, `GpuCompute.available`): headless, as the unit tests run, it checks
## only that the parting stays on the CPU there. Under the Mobile renderer:
##
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method mobile --script res://tests/support/run.gd -- res://tests/gameplay/feel/test_mist_parting_gpu.gd

const MistPartingScript := preload("res://gameplay/feel/mist_parting.gd")
const MistPartingGpuScript := preload("res://gameplay/feel/mist_parting_gpu.gd")

## How far a cell may lie from the CPU's (bytes): the shader works in floats where the CPU eases in
## doubles, so a cell may round to the next byte.
const BYTES_APART_MOST: int = 1
## A room (px), where it stands, and a frame (s).
const ROOM := Vector2(328.0, 200.0)
const AT := Vector2(-96.0, 64.0)
const FRAME: float = 1.0 / 60.0


func before_each() -> void:
	# This container's Vulkan is llvmpipe, a software device: let the GPU path run on it here.
	GpuCompute.on_software = true


func after_each() -> void:
	GpuCompute.allowed = true
	GpuCompute.on_software = false


func test_with_no_compute_the_parting_stays_on_the_cpu() -> void:
	GpuCompute.allowed = false
	var gpu := MistPartingGpuScript.new()
	check(not gpu.ready, "no pipeline when GPU effects are not allowed")
	var parting := MistPartingScript.new()
	parting.lay(ROOM, AT)
	check(not parting.use_gpu(gpu), "a pipeline that is not ready is not used")
	check(parting.texture is ImageTexture, "its texture the CPU's")
	parting.step(FRAME, PackedVector2Array([AT + Vector2(40, 40)]), 1)
	check(parting.live_cells() > 0, "parted on the CPU")


func test_the_gpu_parts_the_mist_as_the_cpu_within_a_byte() -> void:
	if not GpuCompute.available():
		check(not MistPartingGpuScript.new().ready, "no compute here (headless or Compatibility): the CPU's parting")
		return
	var gpu := MistPartingGpuScript.new()
	check(gpu.ready, "the pipeline made")
	var cpu := MistPartingScript.new()
	cpu.set_native(false)
	cpu.lay(ROOM, AT)
	var native := MistPartingScript.new()
	native.lay(ROOM, AT)
	var on_gpu := MistPartingScript.new()
	on_gpu.lay(ROOM, AT)
	check(on_gpu.use_gpu(gpu), "on the GPU")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1301
	var feet := PackedVector2Array()
	feet.resize(4)
	var worst: int = 0
	var differ: int = 0
	var frames: int = 0
	var parted: int = 0
	# Bodies walking through, some off the room's edges, then all gone (the mist closes again), a frame
	# of an uneven length now and then, and the room cleared midway.
	for frame in 200:
		var count: int = 0 if frame >= 100 else 1 + frame % 4
		for k in count:
			var t: float = float(frame) * 0.04 + float(k) * 1.7
			feet[k] = AT + Vector2(ROOM.x * (0.5 + 0.55 * sin(t)), ROOM.y * (0.5 + 0.55 * cos(t * 1.3)))
		var delta: float = FRAME * (3.0 if frame % 17 == 0 else 1.0) + rng.randf() * 0.002
		if frame == 60:
			cpu.clear()
			native.clear()
			on_gpu.clear()
		cpu.step(delta, feet, count)
		native.step(delta, feet, count)
		on_gpu.step(delta, feet, count)
		gpu.flush()
		if frame % 10 != 9:
			continue
		frames += 1
		check(cpu.picture_data() == native.picture_data(), "the native kernel the GDScript's to the bit, frame %d" % frame)
		var want: PackedByteArray = cpu.picture_data()
		var got: PackedByteArray = gpu.read_back(on_gpu.gpu_grid())
		check_equal(got.size(), want.size(), "a byte a cell, frame %d" % frame)
		if got.size() != want.size():
			return
		for c in want.size():
			var apart: int = absi(int(got[c]) - int(want[c]))
			worst = maxi(worst, apart)
			if apart > 0:
				differ += 1
			if got[c] > 0:
				parted += 1
	check(frames == 20, "every tenth frame compared")
	check(parted > 100, "cells parted on the GPU (%d over the frames compared)" % parted)
	check(worst <= BYTES_APART_MOST, "every cell within %d byte of the CPU's (worst %d, %d cells differ)" % [BYTES_APART_MOST, worst, differ])
	check_equal(cpu.live_cells(), 0, "closed again on the CPU")
	var closed: PackedByteArray = gpu.read_back(on_gpu.gpu_grid())
	var open: int = 0
	for c in closed.size():
		if closed[c] > 0:
			open += 1
	check_equal(open, 0, "and on the GPU")
	on_gpu.use_gpu(null)
	gpu.release()


func test_a_room_nobody_comes_near_makes_and_works_out_nothing() -> void:
	if not GpuCompute.available():
		return
	var gpu := MistPartingGpuScript.new()
	var parting := MistPartingScript.new()
	parting.lay(ROOM, AT)
	check(parting.use_gpu(gpu), "on the GPU")
	parting.step(FRAME, PackedVector2Array([AT + Vector2(-200, -200)]), 1)
	gpu.flush()
	check(parting.gpu_grid() == null, "no grid made")
	check_equal(gpu.grids_last, 0, "nothing worked out")
	check(parting.texture is ImageTexture, "the CPU's closed picture shown")
	parting.step(FRAME, PackedVector2Array([AT + Vector2(20, 20)]), 1)
	gpu.flush()
	check(parting.gpu_grid() != null, "a grid made as a body comes near")
	check(parting.texture is Texture2DRD, "the GPU's image shown")
	check_equal(gpu.grids_last, 1, "worked out")
	# Long gone: it closes, then is worked out no more.
	for frame in 120:
		parting.step(FRAME, PackedVector2Array(), 0)
		gpu.flush()
	check_equal(gpu.grids_last, 0, "closed: nothing worked out")
	parting.use_gpu(null)
	check(parting.texture is ImageTexture, "back on the CPU")
	gpu.release()


func test_laid_anew_the_gpu_grid_is_let_go() -> void:
	if not GpuCompute.available():
		return
	var gpu := MistPartingGpuScript.new()
	var parting := MistPartingScript.new()
	parting.lay(ROOM, AT)
	parting.use_gpu(gpu)
	parting.step(FRAME, PackedVector2Array([AT + Vector2(20, 20)]), 1)
	gpu.flush()
	var first: MistPartingGpuScript.Grid = parting.gpu_grid()
	check(first != null and first.alive, "a grid")
	parting.lay(Vector2(100, 60), AT)
	check(not first.alive, "the old grid let go")
	check(parting.gpu_grid() == null, "none until a body comes near")
	parting.step(FRAME, PackedVector2Array([AT + Vector2(20, 20)]), 1)
	gpu.flush()
	check_equal(parting.gpu_grid().width, parting.width, "the new grid the new room's size")
	var bytes: PackedByteArray = gpu.read_back(parting.gpu_grid())
	check_equal(bytes.size(), parting.width * parting.height, "read back whole")
	parting.use_gpu(null)
	gpu.release()


func test_a_switch_carries_the_cells_over_both_ways() -> void:
	if not GpuCompute.available():
		return
	var gpu := MistPartingGpuScript.new()
	var cpu := MistPartingScript.new()
	cpu.set_native(false)
	cpu.lay(ROOM, AT)
	var parting := MistPartingScript.new()
	parting.set_native(false)
	parting.lay(ROOM, AT)
	var feet := PackedVector2Array([AT + Vector2(60, 50), AT + Vector2(200, 120)])
	for frame in 4:
		cpu.step(FRAME, feet, 2)
		parting.step(FRAME, feet, 2)
	# Half open on the CPU, put on the GPU: it goes on from there.
	check(parting.use_gpu(gpu), "on the GPU")
	check(parting.gpu_grid() != null, "a grid made at once from the open cells")
	check(_within_a_byte(gpu.read_back(parting.gpu_grid()), cpu.picture_data()), "the GPU starts where the CPU stood")
	for frame in 4:
		cpu.step(FRAME, feet, 2)
		parting.step(FRAME, feet, 2)
		gpu.flush()
	check(_within_a_byte(gpu.read_back(parting.gpu_grid()), cpu.picture_data()), "and steps on as the CPU does")
	# Back on the CPU, held still (no step): its picture is where the GPU's stood.
	parting.use_gpu(null)
	check(parting.texture is ImageTexture, "the CPU's texture")
	check(parting.live_cells() > 0, "its cells open")
	check(_within_a_byte(parting.picture_data(), cpu.picture_data()), "the CPU's picture where the GPU's stood")
	for frame in 4:
		cpu.step(FRAME, PackedVector2Array(), 0)
		parting.step(FRAME, PackedVector2Array(), 0)
	check(_within_a_byte(parting.picture_data(), cpu.picture_data()), "and closes on from there")
	gpu.release()


static func _within_a_byte(got: PackedByteArray, want: PackedByteArray) -> bool:
	if got.size() != want.size() or got.is_empty():
		return false
	var parted: int = 0
	for c in want.size():
		if absi(int(got[c]) - int(want[c])) > BYTES_APART_MOST:
			return false
		if want[c] > 0:
			parted += 1
	return parted > 0


func test_long_frames_as_it_closes_still_close_every_cell() -> void:
	# Regression (the review): the frame that ran the closing time out was not handed over, so a long
	# last frame (a hitch, up to the 0.25 s clamp) left cells part open on the GPU, worked out no more.
	if not GpuCompute.available():
		return
	var gpu := MistPartingGpuScript.new()
	var parting := MistPartingScript.new()
	parting.lay(ROOM, AT)
	parting.use_gpu(gpu)
	var foot := PackedVector2Array([AT + Vector2(80, 60)])
	for frame in 30:
		parting.step(FRAME, foot, 1)
		gpu.flush()
	check(gpu.read_back(parting.gpu_grid()).has(255), "a cell all the way open")
	for frame in 12:
		parting.step(0.25, PackedVector2Array(), 0)
		gpu.flush()
	check(not _any_open(gpu.read_back(parting.gpu_grid())), "every cell closed after long frames")
	check_equal(gpu.grids_last, 0, "then worked out no more")
	parting.use_gpu(null)
	gpu.release()


func test_a_clear_not_handed_over_yet_is_carried_as_closed() -> void:
	# Regression (the review): cleared, then put back on the CPU before the GPU's reset ran, the cells
	# read back were the ones before the clear.
	if not GpuCompute.available():
		return
	var gpu := MistPartingGpuScript.new()
	var parting := MistPartingScript.new()
	parting.lay(ROOM, AT)
	parting.use_gpu(gpu)
	for frame in 10:
		parting.step(FRAME, PackedVector2Array([AT + Vector2(80, 60)]), 1)
		gpu.flush()
	parting.clear()
	parting.use_gpu(null)
	check_equal(parting.live_cells(), 0, "closed on the CPU")
	check(not _any_open(parting.picture_data()), "its picture closed")
	gpu.release()


static func _any_open(bytes: PackedByteArray) -> bool:
	for b in bytes:
		if b > 0:
			return true
	return false
