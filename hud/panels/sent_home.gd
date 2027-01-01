extends RefCounted
## The staffs sent home that are not on the save's rack yet (kept staffs KS3, docs/milestones/kept-staffs.md, "When it
## counts"). A saved run goes on from its last new room: one sent home after that is in its player's hand again there. So
## the rack takes a staff only as the run's file holds the run without it, or the run is over; a run left and gone on with
## neither copies a staff nor loses one. The save keeper's.

## Each staff with the one it takes the place of (null: none), by the same index.
var _staffs: Array[KeptStaff] = []
var _instead: Array[KeptStaff] = []
## How many of them, the first ones, were gone already from the run as it is being written.
var _written: int = 0


func add(staff: KeptStaff, instead: KeptStaff) -> void:
	_staffs.append(staff)
	_instead.append(instead)


## The run is taken as it is now, to be written.
func mark() -> void:
	_written = _staffs.size()


func is_empty() -> bool:
	return _staffs.is_empty()


## Hang on `save`'s rack those the run's file does not hold any more; with `all`, every one. One that could not be written
## waits for the next time.
func hang_on(save: SaveFile, all: bool = false) -> void:
	var staffs: Array[KeptStaff] = _staffs
	var instead: Array[KeptStaff] = _instead
	var count: int = staffs.size() if all else _written
	clear()
	for at in staffs.size():
		if at < count and (save.hang_staff(staffs[at], instead[at]) or save.meta().rack.any(staffs[at].is_from)):
			continue
		add(staffs[at], instead[at])
		_written += 1 if at < count else 0


func clear() -> void:
	_staffs = []
	_instead = []
	_written = 0
