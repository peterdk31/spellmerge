extends RefCounted
## What is wrong with the frame Feel just readied, if it shows a laid piece whose looks still wait ("": nothing). Such a
## look may wait only in the dark of a far move (gameplay/feel/view_fades.gd, "The arrival's looks behind the dark"):
## with every view fully dark, and held dark for it, so it is done before the picture lightens. For one picture (no split screen), of
## `seats` (a bit a seat).

const LaidLooksScript := preload("res://gameplay/feel/laid_looks.gd")
const ViewFadesScript := preload("res://gameplay/feel/view_fades.gd")


static func problem(looks: LaidLooksScript, fades: ViewFadesScript, picture: Rect2, seats: int = 1) -> String:
	var waiting: int = looks.waiting_in(picture)
	if waiting == 0:
		return ""
	if fades == null or not fades.hides(seats, false):
		return "%d looks the picture shows still wait as it is drawn" % waiting
	if not fades.looks_waiting:
		return "%d looks wait in the dark, which is not held for them" % waiting
	return ""
