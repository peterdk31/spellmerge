extends "res://tests/support/suite.gd"
## A prop an add woke from fades out where it stood (graveyard GY11, gameplay/feel/woken_props.gd).
const WokenProps := preload("res://gameplay/feel/woken_props.gd")
const CRATE: PropBase = preload("res://content/props/crate/crate.tres")


func test_a_woken_prop_s_art_stays_and_fades_out_smoothly() -> void:
	var look := own(WokenProps.new()) as WokenProps
	root.add_child(look)
	var prop := own(PropBody.make(CRATE)) as Actor
	root.add_child(prop)
	prop.position = Vector2(40.0, 60.0)
	var art := prop.get_node("Sprite") as Sprite2D
	look.on_woken(0, prop)
	check_equal(look.count(), 1, "one fades")
	var copy := look.get_child(0) as Sprite2D
	check(copy.texture == art.texture and copy.global_position.is_equal_approx(art.global_position), "its art, where it stood")
	var last: float = copy.modulate.a
	check(is_equal_approx(last, art.modulate.a), "whole at first")
	while look.count() > 0:
		look.step(1.0 / 60.0)
		check(copy.modulate.a <= last and last - copy.modulate.a < 0.15, "a little fainter each frame")
		last = copy.modulate.a
	check(last < 0.001 and not copy.visible, "gone at the end")
	look.on_woken(0, prop)
	look.clear()
	check_equal(look.count(), 0, "a new room has none")


func test_a_body_with_no_art_leaves_nothing() -> void:
	var look := own(WokenProps.new()) as WokenProps
	root.add_child(look)
	look.on_woken(0, own(Node2D.new()) as Node)
	check_equal(look.count(), 0, "nothing")
