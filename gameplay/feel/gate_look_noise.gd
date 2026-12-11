extends RefCounted
## Fixed noise for the gates' looks (`gate_*_look.gd`): a number from three whole numbers, the same
## every time and on every machine, so a look laid again (a restore) is laid as it was. View only.


## A number in 0 ... 1 from `a`, `b` and `c`.
static func unit(a: int, b: int, c: int) -> float:
	var h: int = (a * 73856093) ^ (b * 19349663) ^ (c * 83492791)
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return float(h & 0xFFFF) / 65535.0
