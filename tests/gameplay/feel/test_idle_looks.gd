extends "res://tests/support/suite.gd"
## A look with nothing to show costs no drawing: stepped with nothing, it asks for no redraw, and the step
## its last thing left is the one that draws it away (gameplay/feel: `thunderbolt_looks.gd`, `lob_looks.gd`,
## `loot_markers.gd`, `stagger_bars.gd`; the dark halls' rings: tests/gameplay/flow/test_dark_hall.gd; the
## wind-ups: test_wind_gathers.gd).
const BoltsScript := preload("res://gameplay/feel/thunderbolt_looks.gd")
const LobsScript := preload("res://gameplay/feel/lob_looks.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const LootMarkersScript := preload("res://gameplay/feel/loot_markers.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const ScreenViewsScript := preload("res://core/display/screen_views.gd")
const StaggerBarsScript := preload("res://gameplay/feel/stagger_bars.gd")
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const EventsScript := preload("res://core/events/events.gd")

## How often each item of the look watched was drawn.
var _drawn: int = 0


## `look`, in the tree, every item of it counted in `_drawn` as it draws.
func _watch(look: CanvasItem) -> void:
	root.add_child(look)
	look.draw.connect(func() -> void: _drawn += 1)
	for child: Node in look.get_children():
		if child is CanvasItem:
			(child as CanvasItem).draw.connect(func() -> void: _drawn += 1)
	# The first drawing of a node new in the tree.
	await process_frame
	await process_frame
	_drawn = 0


## `step` called `frames` times, a frame drawn after each: how many items were drawn in all.
func _draws(step: Callable, frames: int = 3) -> int:
	_drawn = 0
	for _n in frames:
		step.call()
		await process_frame
	await process_frame
	return _drawn


## Nothing is drawn while `step` has nothing; with something (`begin`) each frame is; after `end` once more.
func _check_rests(what: String, step: Callable, begin: Callable, end: Callable) -> void:
	check_equal(await _draws(step), 0, "%s: nothing to show, nothing drawn" % what)
	begin.call()
	check(await _draws(step) >= 3, "%s: something shown is drawn every frame (%d)" % [what, _drawn])
	end.call()
	check(await _draws(step, 1) >= 1, "%s: the last one is drawn away" % what)
	check_equal(await _draws(step), 0, "%s: then nothing again" % what)


func test_the_thunderbolts_look_rests() -> void:
	var look: BoltsScript = own(BoltsScript.new()) as BoltsScript
	await _watch(look)
	var view := ThunderboltView.new()
	view.hold(1)
	var begin: Callable = func() -> void:
		view.bolts = 1
		view.life[0] = 0.3
		view.radius[0] = 20.0
		view.grown[0] = 1.0
	await _check_rests("bolts", func() -> void: look.step(view, func(_caster: int) -> int: return 0), begin, func() -> void: view.bolts = 0)


func test_the_lobs_look_rests() -> void:
	var look: LobsScript = own(LobsScript.new()) as LobsScript
	await _watch(look)
	var births := BirthsScript.new()
	var view := LobView.new()
	view.hold(1)
	var begin: Callable = func() -> void:
		view.lobs = 1
		view.to[0] = Vector2(50.0, 0.0)
		view.seconds[0] = 1.0
		view.share[0] = 0.5
		view.grown[0] = 1.0
		view.radius[0] = 12.0
	await _check_rests("lobs", func() -> void: look.step(view, func(_caster: int) -> int: return 0, births), begin, func() -> void: view.lobs = 0)


func test_the_loot_markers_rest() -> void:
	var markers: LootMarkersScript = own(LootMarkersScript.new()) as LootMarkersScript
	await _watch(markers)
	var views := ScreenViewsScript.new()
	views.screen = Vector2(640.0, 360.0)
	views.count = 1
	views.set_view(0, 1, Transform2D.IDENTITY, Vector2(320.0, 180.0))
	var corners := PackedVector2Array([Vector2.ZERO, Vector2(640.0, 0.0), Vector2(640.0, 360.0), Vector2(0.0, 360.0)])
	for at in 4:
		views.set_corner(0, at, corners[at])
	views.set_corners(0, 4)
	var step: Callable = func() -> void: markers.step(0.01, null, 1, views, null, null)
	# A flash lasts its levels, then ends by itself.
	await _check_rests("loot", step, func() -> void: check(markers.flash(Vector2(300.0, 100.0), LootLooksScript.FLASH_FROM, true), "the view flashes"), func() -> void: markers.step(LootMarkersScript.STAGE_SECONDS * LootMarkersScript.FLASH_LEVELS.size(), null, 1, views, null, null))


func test_the_stagger_bars_rest() -> void:
	var world := Fixture.new(root)
	var bars: StaggerBarsScript = own(StaggerBarsScript.new()) as StaggerBarsScript
	bars.combat = world.combat
	await _watch(bars)
	var imp: Actor = world.actor(Vector2(50.0, 50.0), [&"health", &"hurtbox"], Fixture.Scripted.new())
	var begin: Callable = func() -> void: world.combat.hit(EventsScript.NO_PLAYER, imp, 6.0)
	# Its body gone, its bar goes with it in the next step.
	await _check_rests("stagger", func() -> void: bars.step(1.0 / 60.0), begin, func() -> void: imp.free())
	world.free_all()
