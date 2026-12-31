extends "res://tests/support/suite.gd"
## There is one main menu, on the real game (Hud, Flow): giving up on the loading screen on the way into a friend's
## game, while the menu the player pressed Join in still stands, leaves that one, and the hub after it has none.

const IntoRun := preload("res://tests/support/into_run.gd")
const MenuScene: PackedScene = preload("res://hud/menus/main_menu/main_menu.tscn")

var _run: IntoRun
var _scene_before: Node


func before_each() -> void:
	_scene_before = current_scene
	_run = IntoRun.new(tree)
	await _run.fresh()


func after_each() -> void:
	await _run.fresh()
	for menu in _menus():
		menu.free()
	current_scene = _scene_before
	_run.node("Tick").set_physics_process(true)


func _menus() -> Array[Node]:
	return root.get_children().filter(func(node: Node) -> bool: return node.scene_file_path == MenuScene.resource_path)


func test_giving_up_on_the_way_in_leaves_one_menu_and_the_hub_none() -> void:
	var menu: Node = MenuScene.instantiate()
	root.add_child(menu)
	current_scene = menu
	var bus: EventBus = EventBus.of(root)
	bus.online_coming_in_changed.emit(true, 0.3)
	bus.main_menu_requested.emit(0)
	bus.online_coming_in_changed.emit(false, 0.0)
	await process_frame
	check_equal(_menus(), [menu] as Array[Node], "the menu that stood, and no other")
	_run.seat(1)
	bus.hub_requested.emit(0)
	_run.play(30)
	await process_frame
	check_equal(_menus(), [] as Array[Node], "in the hub no menu stands")
	bus.main_menu_requested.emit(0)
	await process_frame
	check_equal(_menus().size(), 1, "and leaving the hub makes one")
