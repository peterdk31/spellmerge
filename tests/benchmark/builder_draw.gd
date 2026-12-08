extends "res://tests/screenshots/shot_radial_alone.gd"
## Times the radial builder's drawing (HUD redesign H5b): the builder alone over a plain floor, as its
## screenshots stage it (`shot_radial_alone.gd`), with cards put in and one pointed at, then a redraw
## asked every frame for FRAMES frames and each `_draw` timed (the CPU side: the canvas commands it
## records; what the GPU then does with them is the renderer's). Three states: the plain ring
## pointing at a card, the kinds ring opened on a kind, and the tree (the builder's own draw with
## the tree view's beside it). Prints `BENCH:` lines with the median, mean and p95 in microseconds.
## Gates nothing. Run it under the shared lock, on a virtual display, as the screenshots run:
##
## flock -w 1200 /tmp/spellmerge-bench.lock timeout -k 10 900 xvfb-run -a godot --path . --fixed-fps 60 --script res://tests/benchmark/builder_draw.gd

const FRAMES: int = 600


## The builder with its `_draw` timed.
class TimedRadial extends "res://hud/builder/radial_builder.gd":
	var costs: PackedFloat64Array = PackedFloat64Array()
	var timing: bool = false

	func _draw() -> void:
		var start: int = Time.get_ticks_usec()
		super()
		if timing:
			costs.append(float(Time.get_ticks_usec() - start))


func _make_radial() -> RadialScript:
	return TimedRadial.new()


func take() -> void:
	_stage()
	if not _radial.open_builder():
		fail("the radial builder did not open")
		return
	await settle()
	for card in [5, 7, 9, 11]:
		await _point(card)
		await _press(&"staff_2")
	await _point(3)
	await _measure("ring")
	await _let_go()
	_radial.ring_picker = RingKindsScript.new(RingKindsScript.Enter.HOLD)
	_input.send_virtual_aim(PLAYER, Vector2.RIGHT)
	await settle(30)
	await _measure("kinds_ring")
	await _let_go()
	_radial.ring_picker = null
	await _press(&"extra")
	await _measure("tree")
	for node in _made:
		node.free()
	_made.clear()
	await process_frame


func _measure(what: String) -> void:
	var timed: TimedRadial = _radial as TimedRadial
	timed.costs.clear()
	timed.timing = true
	for frame in FRAMES:
		timed.queue_redraw()
		await process_frame
	timed.timing = false
	var sorted: PackedFloat64Array = timed.costs.duplicate()
	sorted.sort()
	if sorted.is_empty():
		fail("nothing drawn while measuring %s" % what)
		return
	var total: float = 0.0
	for cost in sorted:
		total += cost
	print("BENCH: builder_draw %s frames=%d median_us=%.1f mean_us=%.1f p95_us=%.1f" % [
		what, sorted.size(), sorted[sorted.size() / 2], total / sorted.size(), sorted[int(sorted.size() * 0.95)]])
