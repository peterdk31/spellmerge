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


## Hang on `save`'s rack those the run's file does not hold any more; with `all`, every one.
func hang_on(save: SaveFile, all: bool = false) -> void:
	var count: int = _staffs.size() if all else _written
	for at in count:
		save.hang_staff(_staffs[at], _instead[at])
	_staffs = _staffs.slice(count)
	_instead = _instead.slice(count)
	_written = 0


func clear() -> void:
	_staffs.clear()
	_instead.clear()
	_written = 0
