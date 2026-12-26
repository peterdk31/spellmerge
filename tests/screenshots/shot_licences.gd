extends "res://tests/support/screenshot.gd"
## Screenshots of the licences page: the main menu with its button (`licences_button`), the page's top (`licences_top`), the
## libraries in the engine (`licences_libraries`) and its end (`licences_end`).


func take() -> void:
	change_scene_to_file("res://hud/menus/main_menu/main_menu.tscn")
	await settle(120)
	var button: Button = current_scene.get_node("%Licences") as Button
	button.grab_focus()
	await shot("licences_button")
	button.pressed.emit()
	await settle(60)
	await shot("licences_top")
	var page: Control = current_scene.get("licences") as Control
	for i in 2:
		page.call("jump", 1)
	await settle(90)
	# On to the first name with an accent.
	Input.action_press(&"ui_down")
	await settle(20)
	Input.action_release(&"ui_down")
	await settle(30)
	await shot("licences_libraries")
	for i in 40:
		page.call("jump", 1)
	await settle(90)
	await shot("licences_end")
