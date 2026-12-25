extends "res://tests/support/suite.gd"
## Which of the guide's live rings is which pulse's (gameplay/feel/guide_rings.gd; hub awakening, the
## owner's decision of 2026-12-04: no cooldown, so the rings may overlap): by the order they were cast
## since the landing, rings 1 and 2 and every later one pulse 3's; four on one frame; a restore counting
## from the level told; another caster's rings never the guide's.

const GuideRingsScript := preload("res://gameplay/feel/guide_rings.gd")

const GUIDE: int = 5


## A view of rings: each [id, caster, radius].
func _view(rows: Array) -> PulseView:
	var view := PulseView.new()
	view.hold(rows.size())
	for r in rows.size():
		view.id[r] = rows[r][0]
		view.caster[r] = rows[r][1]
		view.radius[r] = rows[r][2]
		view.centre[r] = Vector2.ZERO
	view.rings = rows.size()
	return view


func _levels(which: GuideRingsScript, view: PulseView) -> Array[int]:
	var out: Array[int] = []
	for r in view.rings:
		out.append(which.level_of[r])
	return out


func _fresh() -> GuideRingsScript:
	var which := GuideRingsScript.new()
	which.guide = GUIDE
	which.reset(0)
	which.read(_view([]))
	return which


func test_rings_take_their_pulses_in_the_order_they_were_cast() -> void:
	var which: GuideRingsScript = _fresh()
	var view: PulseView = _view([[10, GUIDE, 40.0]])
	which.read(view)
	check_equal(_levels(which, view), [1] as Array[int], "the first ring: pulse 1's")
	view = _view([[10, GUIDE, 60.0], [11, GUIDE, 5.0]])
	which.read(view)
	check_equal(_levels(which, view), [1, 2] as Array[int], "the second: pulse 2's, ring 1 still its own")
	view = _view([[10, GUIDE, 80.0], [11, GUIDE, 20.0], [12, GUIDE, 2.0], [13, GUIDE, 2.0]])
	which.read(view)
	check_equal(_levels(which, view), [1, 2, 3, 3] as Array[int], "rings 3 and 4: pulse 3's")
	check_equal(which.strongest(view), 2, "the strongest is ring 3 (ring 4 ties it, no wider)")
	check_equal(which.widest_of(view, 1), 0, "ring 1, the widest, kept as ring 1")


func test_four_rings_on_one_frame_and_in_any_slot_order() -> void:
	var which: GuideRingsScript = _fresh()
	# The view's slots need not follow the cast order: the ids do.
	var view: PulseView = _view([[23, GUIDE, 1.0], [21, GUIDE, 1.0], [7, 99, 50.0], [20, GUIDE, 1.0], [22, GUIDE, 1.0]])
	which.read(view)
	check_equal(_levels(which, view), [3, 2, 0, 1, 3] as Array[int], "by id: 20, 21, 22 and 23; another caster's ring none")


func test_a_restore_counts_from_the_level_told() -> void:
	var which: GuideRingsScript = _fresh()
	which.reset(1)
	var view: PulseView = _view([[30, GUIDE, 50.0]])
	which.read(view)
	check_equal(_levels(which, view), [1] as Array[int], "a ring live at the restore: the level told's")
	view = _view([[30, GUIDE, 60.0], [31, GUIDE, 1.0]])
	which.read(view)
	check_equal(_levels(which, view), [1, 2] as Array[int], "the next cast: pulse 2's")
	which.reset(0)
	view = _view([[40, GUIDE, 1.0]])
	which.read(_view([]))
	which.read(view)
	check_equal(_levels(which, view), [1] as Array[int], "a new landing counts from 1 again")
