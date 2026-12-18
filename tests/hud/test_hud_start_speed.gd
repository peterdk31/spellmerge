extends "res://tests/support/suite.gd"
## The HUD starts quickly (#972: its start, `Hud._ready`, took about 0.4 s on desktop and 0.18 s of
## the web's boot; tests/hud/test_pause_menu.gd starts one for each of its tests, 255 s on CI). Most
## of it was the action glyphs of the builders and the inventories (hud/widgets/action_glyph.gd), each
## baking its body twice; a body is now baked once for its shape and size and shared. A fresh HUD,
## added to the tree with its services, is ready within `USUAL` times `SLACK` interpreted-GDScript
## references (tests/support/wall_clock.gd); baking each glyph's body afresh, as before, measured
## 76 to 95. The flat look's surfaces (HUD redesign, 2026-12-07) took it back to 8.5 to 10.8 (more
## nodes, each action glyph measured some three times as it started); since then the builders, the
## Equipment and Inventory screens build their parts when first opened, the stone's prompts when first
## wanted, a glyph measures again only when its font or size changed and a pause menu's row only once
## it is ready: 5.6 to 5.8 on a quiet 4-core container (2026-12-08). By 2026-12-18 it had grown to
## 6.5 to 9.9 for a cause not found; the owner accepted the slower start that day ("Raise the limit")
## instead of hunting the cause, and `USUAL` was raised to match.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy
# unit-test-alone
const WallClock := preload("res://tests/support/wall_clock.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const SAVE_PATH: String = "user://test_hud_start_speed_save.cfg"

## A HUD's start in GDScript references (measured on a 4-core container, 2026-12-18: 6.5 to 8.8 in
## ten runs, the slower start the owner accepted that day; 2026-11-27: 5.3 to 5.5; before #972, 76 to
## 95), and the slack.
const USUAL: float = 8.8
const SLACK: float = 1.5
const RUNS: int = 3


func after_each() -> void:
	DirAccess.remove_absolute(SAVE_PATH)


## A HUD made and started on services of its own (as tests/hud/test_pause_menu.gd makes one), then freed;
## `look`, if valid, is handed the started HUD before it is freed.
func _start_one(look: Callable = Callable()) -> void:
	var bus := EventsScript.new()
	var input := InputManagerScript.new()
	input.events = bus
	var focus := UIFocusScript.new()
	focus.input = input
	focus.events = bus
	focus._ready()
	input.add_virtual_device(0)
	var hud: Node = (load(HUD_SCENE_PATH) as PackedScene).instantiate()
	hud.set(&"events", bus)
	hud.set(&"ui_focus", focus)
	hud.set(&"input", input)
	hud.set(&"settings", SettingsFile.new(SAVE_PATH))
	root.add_child(hud)
	check(hud.is_node_ready(), "the HUD is ready")
	if look.is_valid():
		look.call(hud)
	root.remove_child(hud)
	for node: Node in [hud, focus, input]:
		node.free()
	bus = null


func test_a_hud_starts_quickly() -> void:
	# The first start loads the scene and bakes the glyphs once: the ones after are the ones timed.
	_start_one()
	var timed: WallClock.Timed = WallClock.against(_start_one, WallClock.gdscript_reference, RUNS)
	print("BENCH: a HUD's start: %.1f GDScript references (%d us; a reference %d us)" % [timed.multiple, timed.work_usec, timed.reference_usec])
	check(timed.multiple <= USUAL * SLACK, "a HUD started in %.1f GDScript references, within %.1f" % [timed.multiple, USUAL * SLACK])


## The menus not yet opened make nothing as the HUD starts: their parts come the first time each opens
## (the builders, the Equipment and Inventory screens), the stone's prompts the first time one is wanted.
func test_menus_not_yet_opened_make_nothing() -> void:
	_start_one(func(hud: Node) -> void:
		for seat in 4:
			for menu in ["Radial", "Equipment", "Inventory"]:
				var node: Node = hud.get_node("Root/%s%d" % [menu, seat + 1])
				check_equal(node.get_child_count(), 0, "%s%d has no parts before it opens" % [menu, seat + 1])
		check_equal(hud.get_node("Root/StonePrompts").get_child_count(), 0, "no stone prompt before one is wanted"))
