extends "res://hud/widgets/runedust_count.gd"
## The hub's Heartwood counter (kept staffs KS5, docs/milestones/kept-staffs.md, "Heartwood, the currency"): the Runedust's
## chip with Heartwood's icon, beside it, from the first splinter on.

const ICON: Texture2D = preload("res://art/meta/heartwood@2x.png")
## Fire's light, as the splinter's heart (docs/STYLE.md).
const WARM: Color = Color("ffa23c")


func _init() -> void:
	super()
	icon = ICON
	icon_region = Rect2(Vector2.ZERO, ICON.get_size())
	number = WARM
