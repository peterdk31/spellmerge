extends RefCounted
## Runedust's look in the HUD (meta progression MP5c): the icon a rune shrine's pile of Runedust shows on
## the reward menu's card and the item card under it (a choice of kind `MetaRules.PILE_KIND`, which is no
## item, so `ItemLooks` has none). The pile's own art, on a square.

const ICON: Texture2D = preload("res://art/meta/dust_icon@2x.svg")


## The icon of a choice of `kind`: Runedust's for a pile, else null (the item's own).
static func icon_of(kind: StringName) -> Texture2D:
	return ICON if kind == MetaRules.PILE_KIND else null
