extends "res://tests/support/suite.gd"
## The staffs on the hub's rack (kept staffs KS4; gameplay/feel/rack_looks.gd): there at once as the hub comes into view,
## then each comes and goes over a while; none out of the hub.
const EventsScript := preload("res://core/events/events.gd")
const DT: float = 1.0 / 60.0

var _bus: EventsScript
var _looks: RackLooks


func before_each() -> void:
	_bus = own(EventsScript.new()) as EventsScript
	_looks = own(RackLooks.new()) as RackLooks
	_looks.staff_of = func(id: StringName) -> StaffBase: return Inventory.staff_content(root.get_node("Registry"), id)
	root.add_child(_looks)
	_looks.bind(_bus)


## The rack with three staffs, `spent` in Heartwood on the second.
func _tell(stands: bool, takes: PackedInt32Array, spent: int = 0) -> void:
	var staffs: Array[KeptStaff] = []
	for id: StringName in [&"moon", &"star", &"curl"]:
		var kept := KeptStaff.new()
		kept.id = id
		kept.numbers = StaffNumbers.new()
		kept.spent = spent if id == &"star" else 0
		staffs.append(kept)
	_bus.rack_told.emit(stands, Vector2(100, 100), staffs, takes)
	ViewLater.run()


func test_a_staff_taken_along_goes_and_comes_back_smoothly() -> void:
	_tell(true, PackedInt32Array([-1, 2, -1, -1]))
	check_equal([_looks.hung(), _looks.on_hook(0), _looks.on_hook(2)], [2, 1.0, 0.0], "two hang there from the start, one is out")
	_tell(true, PackedInt32Array([0, -1, -1, -1]))
	check_equal([_looks.on_hook(0), _looks.on_hook(2)], [1.0, 0.0], "a change shows no jump")
	var least: float = 1.0
	for frame in ceili(RackLooks.MOVES / DT) + 1:
		var was: float = _looks.on_hook(0)
		_looks.step(DT)
		least = minf(least, 1.0 - (was - _looks.on_hook(0)))
	check(least > 0.9, "a small step a frame")
	check_equal([_looks.on_hook(0), _looks.on_hook(2)], [0.0, 1.0], "the one gone, the other back")
	await process_frame
	_tell(false, PackedInt32Array([-1, -1, -1, -1]))
	check_equal(_looks.hung(), 0, "none out of the hub")


func test_a_staff_of_no_known_look_is_not_drawn() -> void:
	var gone := KeptStaff.new()
	gone.id = &"no_such_staff"
	_bus.rack_told.emit(true, Vector2.ZERO, [gone] as Array[KeptStaff], PackedInt32Array([-1, -1, -1, -1]))
	ViewLater.run()
	_looks.step(DT)
	check_equal(_looks.hung(), 0, "nothing for it")


func test_one_grown_shows_it_once() -> void:
	var nobody := PackedInt32Array([-1, -1, -1, -1])
	_tell(true, nobody, 5)
	check_equal(_looks.growing(1), 0.0, "what was grown before is no news")
	_tell(true, nobody, 30)
	check_equal([_looks.growing(0), _looks.growing(1)], [0.0, 1.0], "the one grown now shows it")
	for frame in ceili(RackLooks.GROWS / DT) + 1:
		_looks.step(DT)
	await process_frame
	check_equal(_looks.growing(1), 0.0, "and is done")
	_tell(true, nobody, 0)
	check_equal(_looks.growing(1), 0.0, "an undoing is no growing")


func test_the_one_looked_at_is_lifted() -> void:
	_tell(true, PackedInt32Array([-1, -1, -1, -1]))
	_looks._on_rack_looked(2, 1)
	_looks.step(DT)
	check(_looks.lifted(1) > 0.0 and _looks.lifted(1) < 1.0, "it rises, never jumps")
	for frame in ceili(RackLooks.LIFTS / DT):
		_looks.step(DT)
	check_equal([_looks.lifted(0), _looks.lifted(1)], [0.0, 1.0], "that one alone")
	_looks._on_rack_looked(2, -1)
	for frame in ceili(RackLooks.LIFTS / DT) + 1:
		_looks.step(DT)
	check_equal(_looks.lifted(1), 0.0, "and is put back")


## Regression: with two players on one staff, the light kept the colour of the one who looked away.
func test_its_light_is_of_who_still_looks() -> void:
	_tell(true, PackedInt32Array([-1, -1, -1, -1]))
	_looks._on_rack_looked(0, 1)
	_looks._on_rack_looked(1, 1)
	_looks.step(DT)
	_looks._on_rack_looked(0, -1)
	for frame in 120:
		_looks.step(DT)
	check(_looks.light_of(1).is_equal_approx(RackLooks.ArmoryLooks.SEAT_LIGHTS[1]), "the other's now")


## Those that came home since the hub was last seen come down one after another; the others hang there from the start.
func test_what_came_home_arrives_one_after_another() -> void:
	var nobody := PackedInt32Array([-1, -1, -1, -1])
	var two: Array[KeptStaff] = []
	for id: StringName in [&"crown", &"old_hat"]:
		two.append(KeptStaff.given(Inventory.staff_content(root.get_node("Registry"), id)))
		_bus.staff_given.emit(two[-1])
	ViewLater.run()
	var hung: Array[KeptStaff] = [KeptStaff.given(Inventory.staff_content(root.get_node("Registry"), &"curl"))]
	hung.append_array(two)
	_bus.rack_told.emit(true, Vector2.ZERO, hung, nobody)
	ViewLater.run()
	check_equal([_looks.on_hook(0), _looks.on_hook(1), _looks.on_hook(2)], [1.0, 0.0, 0.0], "two are still to come")
	for frame in 120:
		_looks.step(DT)
	check_equal([_looks.on_hook(1), _looks.on_hook(2)], [0.0, 0.0], "while nobody is there to see it")
	_bus.place_near_changed.emit(1, RackLooks.PLACE, Vector2.ZERO)
	ViewLater.run()
	var landed: Array[float] = [0.0, 0.0]
	var time: float = 0.0
	while time < 4.0:
		_looks.step(DT)
		time += DT
		for at in 2:
			if landed[at] == 0.0 and _looks.on_hook(at + 1) >= 1.0:
				landed[at] = time
	check(landed[0] > 0.5 and landed[1] > landed[0] + 0.5, "the one, then the other (%s)" % [landed])
	await process_frame
	_bus.rack_told.emit(false, Vector2.ZERO, hung, nobody)
	_bus.rack_told.emit(true, Vector2.ZERO, hung, nobody)
	ViewLater.run()
	check_equal([_looks.on_hook(1), _looks.on_hook(2)], [1.0, 1.0], "once: the next time they hang there")


## Another save may be played next: what came home on this one is no news there.
func test_back_at_the_main_menu_nothing_is_to_come() -> void:
	var crown: KeptStaff = KeptStaff.given(Inventory.staff_content(root.get_node("Registry"), &"crown"))
	_bus.staff_given.emit(crown)
	_bus.main_menu_requested.emit(0)
	_bus.rack_told.emit(true, Vector2.ZERO, [crown] as Array[KeptStaff], PackedInt32Array([-1, -1, -1, -1]))
	ViewLater.run()
	check_equal(_looks.on_hook(0), 1.0, "it hangs there from the start")
