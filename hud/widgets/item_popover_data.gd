extends RefCounted
## What the popover (`popover.gd`) shows of an item (the owner's answers of 2026-12-21): made from the
## item's subject as `item_card_data.gd` makes it (a ground item, a shop's or an altar's, a reward
## choice, one of the seat's own staffs) and what it is compared with. Pure and static: the popover
## draws what it says and knows nothing of items; its host adds the actions.
##
## A staff: its name in its tier's colour with the tier's word, its base stats compared with the
## staff it would replace (`StaffBaseStats`: no words, the signs, arrows and colours say it), and a
## strip of its cards with their level pips and its sigils. Anything else: its name and tier, its icon
## and description. `note` (a relic's "slot free") is a quiet line under the name.
##
##     var data: Dictionary = ItemPopoverData.of_item(subject, card_data.against_of(seat, subject, hand))
##     data["actions"] = [ActionRow.entry(&"accept", "Equip")]
##     popover.show_popover(data, anchor, room)

const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")
const HudArt := preload("res://hud/widgets/hud_art.gd")

## Over the cards a staff has built in.
const BUILT_IN_LABEL: String = "Built in"


## The popover's data for `subject` (empty: {}), against the base stats `against` (empty: nothing
## compared), `note` under its name, for seat `seat`.
static func of_item(subject: Dictionary, against: Dictionary = {}, note: String = "", seat: int = -1) -> Dictionary:
	if subject.is_empty():
		return {}
	var tier: int = int(subject.get("tier", LootTier.COMMON))
	var made: Dictionary = {
		"title": String(subject.get("name", "")),
		"title_colour": LootTier.colour_of(tier) if tier > LootTier.COMMON else HudArt.TEXT,
		"tag": LootTier.name_of(tier).to_upper(),
		"note": note,
		"seat": seat,
	}
	if StringName(subject.get("kind", &"")) == ItemKinds.STAFF and subject.has("stats"):
		made["rows"] = StatsScript.compare(subject["stats"] as Dictionary, against)
		var icons: Array = subject.get("card_icons", []) as Array
		var sigils: Array = subject.get("sigil_icons", []) as Array
		var built_in: Array = subject.get("built_in_icons", []) as Array
		var strips: Array[Dictionary] = []
		if not built_in.is_empty():
			strips.append({"label": BUILT_IN_LABEL, "icons": built_in, "fixed": true})
		if not icons.is_empty() or not sigils.is_empty():
			strips.append({"label": "", "icons": icons, "levels": PackedInt32Array(subject.get("levels", PackedInt32Array())), "right": sigils})
		if not strips.is_empty():
			made["strips"] = strips
		return made
	made["icon"] = subject.get("icon") as Texture2D
	made["description"] = String(subject.get("description", ""))
	return made
