extends "res://tests/support/suite.gd"
## Rectangles by square of the world (core/base/rect_buckets.gd): a question gives every rectangle whose squares it
## meets, each once, lowest first, the same however often it is asked, and anew once the rectangles change.

const RectBuckets := preload("res://core/base/rect_buckets.gd")


func _rects(count: int, dice: RandomNumberGenerator) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n in count:
		var size := Vector2(dice.randf_range(100.0, 2600.0), dice.randf_range(100.0, 2600.0)) if n % 7 != 3 else Vector2.ZERO
		out.append(Rect2(Vector2(dice.randf_range(-9000.0, 9000.0), dice.randf_range(-6000.0, 6000.0)), size))
	return out


## The numbers `asked` gives for `reach`; `out` is longer than they are and holds others' leavings.
func _found(asked: RectBuckets, reach: Rect2, out: PackedInt32Array) -> Array[int]:
	var found: Array[int] = []
	for n in asked.find(reach, out):
		found.append(out[n])
	return found


func test_a_question_gives_each_rectangle_it_meets_once_lowest_first_however_often_asked() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var buckets := RectBuckets.new()
	var out := PackedInt32Array()
	for world in 2:
		var rects: Array[Rect2] = _rects(90, dice)
		buckets.build(rects)
		var many: int = 0
		for turn in RectBuckets.SPANS_MOST * 2:
			var reach := Rect2(Vector2(dice.randf_range(-9000.0, 9000.0), dice.randf_range(-6000.0, 6000.0)), Vector2(dice.randf_range(10.0, 4000.0), dice.randf_range(10.0, 3000.0)))
			var fresh := RectBuckets.new()
			fresh.build(rects)
			var first: Array[int] = _found(buckets, reach, out)
			if first != _found(fresh, reach, PackedInt32Array()) or first != _found(buckets, reach, out):
				check(false, "world %d, question %d: %s" % [world, turn, first])
				return
			var sorted: Array[int] = first.duplicate()
			sorted.sort()
			if first != sorted:
				check(false, "not lowest first: %s" % str(first))
				return
			for number in rects.size():
				if rects[number].has_area() and rects[number].intersects(reach) and not first.has(number):
					check(false, "world %d: rectangle %d met and not given" % [world, number])
					return
			many = maxi(many, first.size())
		check(many > 5, "questions that meet many: %d" % many)


func test_none_before_it_is_built_or_without_a_rectangle() -> void:
	var buckets := RectBuckets.new()
	check_equal(buckets.find(Rect2(0, 0, 10, 10), PackedInt32Array()), 0, "nothing built")
	buckets.build([Rect2(0, 0, 10, 10)] as Array[Rect2])
	check_equal(buckets.find(Rect2(0, 0, 10, 10), PackedInt32Array()), 1, "one")
	buckets.build([] as Array[Rect2])
	check_equal(buckets.find(Rect2(0, 0, 10, 10), PackedInt32Array()), 0, "none left of an earlier world")
