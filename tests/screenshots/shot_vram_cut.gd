extends "res://tests/support/screenshot.gd"
## The run's video memory cut of 2026-12-13 (the owner: "cut it"), held to the same pixels in one
## held frame:
##
## - **Floor bakes let go far off and baked again near** (`GroundLayout.keep_near`,
##   `FloorBake.release`): a run's start is drawn, then every piece's bake is let go (its drawn floor
##   with it) and the whole world is handed back as near, so every piece is drawn again and baked
##   again by the same path a view coming near takes, and the frame drawn again. Prints
##   `VRAM CUT: rebaked: <n> pieces, <d> px differ` and saves `vram_cut_floors_{first,again,diff}`.
## - **The corner panels' pictures let go while hidden** (`CachedView`): held by
##   `shot_panel_cache.gd`, whose every picture (four corners shown and hidden among them) is the same
##   as a checkout's from before the cut.
##
## `vram_cut_floors_first` is a run's start as the player sees it, the far bakes already let go: the
## same as a checkout's from before the cut (where the script stops after it).
##
## The game is held (paused, its time stopped) while each pair is taken, so the two differ only by
## what was changed. A difference fails the script.

const FloorBakeScript := preload("res://gameplay/feel/ground/floor_bake.gd")
const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")

## Far from any world (world px): every piece is past the release margin of it.
const NOWHERE := Rect2(Vector2(-1.0e6, -1.0e6), Vector2(640.0, 360.0))
## Round any world: every piece is within the return margin of it.
const EVERYWHERE := Rect2(Vector2(-1.0e5, -1.0e5), Vector2(2.0e5, 2.0e5))

## The most frames every piece's bake may take to be laid again.
const BAKE_FRAMES: int = 1200


func _init() -> void:
	# The run's own world (its pieces laid round the wizard), not one pinned room.
	pin_room = false


func take() -> void:
	if not need(["PlayerInput", "Flow", "Feel"]):
		return
	settle_frames = 30
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	if not root.get_node("Flow").call("start_run", 0):
		fail("the run did not start")
		return
	await settle(90)
	var feel: Node = root.get_node("Feel")
	var ground: Node = feel.get_node("Ground")
	var later := feel.get_node("LaidLooks") as LaidLooksScript
	later.finish()
	await settle(4)
	root.get_tree().paused = true
	Engine.time_scale = 0.0
	await settle(10)
	var first: Image = await grab()
	save(first, "vram_cut_floors_first")
	if not ground.has_method(&"keep_near"):
		return
	ground.call(&"keep_near", NOWHERE)
	var let_go: int = ground.call(&"let_go")
	if let_go == 0:
		fail("no bake was let go")
		return
	ground.call(&"keep_near", EVERYWHERE)
	later.finish()
	if int(ground.call(&"let_go")) != 0:
		fail("%d pieces were not baked again" % int(ground.call(&"let_go")))
		return
	# Paused, the ground part's own step does not run: the bakes are laid (a tile a frame) and shown by hand,
	# as it would, until all are.
	var bake := ground.get("bake") as FloorBakeScript
	for frame in BAKE_FRAMES:
		await frame_drawn()
		bake.step()
		if bake.pending_count() == 0:
			break
	if bake.pending_count() > 0:
		fail("%d bakes are not laid after %d frames" % [bake.pending_count(), BAKE_FRAMES])
		return
	await settle(4)
	var again: Image = await grab()
	if not _same("floors", first, again, "rebaked: %d pieces" % let_go):
		return
	root.get_tree().paused = false
	Engine.time_scale = 1.0


## Saves `a`, `b` and their difference (a pixel that differs at all in white) as
## `vram_cut_<what>_{first,again,diff}` and prints how many differ; false (failed) when any does.
func _same(what: String, a: Image, b: Image, said: String) -> bool:
	var diff := Image.create_empty(a.get_width(), a.get_height(), false, Image.FORMAT_RGBA8)
	diff.fill(Color.BLACK)
	var differ: int = 0
	for y in a.get_height():
		for x in a.get_width():
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				differ += 1
				diff.set_pixel(x, y, Color.WHITE)
	print("VRAM CUT: %s: %d px differ" % [said, differ])
	save(a, "vram_cut_%s_first" % what)
	save(b, "vram_cut_%s_again" % what)
	save(diff, "vram_cut_%s_diff" % what)
	if differ > 0:
		fail("%s: %d px differ" % [what, differ])
		return false
	return true
