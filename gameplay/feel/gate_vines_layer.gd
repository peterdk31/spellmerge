extends Node2D
## One band's thorn vines on a canvas item of their own (`gate_band_looks.gd` makes one a vines band; the
## web's frame of 2026-12-13). Its look (`gate_vines_look.gd`) is drawn again only when the band
## tells it to: when its burn moves, or at rest on the sway's own steps (SWAY_FPS). Between those the
## canvas item keeps what it drew, so the other gates' redraws (the hole's motes, the lamps' flicker at
## `IDLE_FPS`) never draw the vines again, nor the vines' sway the others. View only.

const VinesLook := preload("res://gameplay/feel/gate_vines_look.gd")

var look: VinesLook = VinesLook.new()
## The burn and the seconds it was last told to draw at.
var _burn: float = 0.0
var _time: float = 0.0
## How many times it was told to draw again (tests).
var shown: int = 0


## Draws the vines again at `burn` (0 standing ... 1 gone) and `time` (their sway).
func show_at(burn: float, time: float) -> void:
	_burn = burn
	_time = time
	shown += 1
	queue_redraw()


func _draw() -> void:
	look.draw(self, _burn, _time)
