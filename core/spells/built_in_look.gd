class_name BuiltInLook
extends RefCounted
## What a staff has built in (`StaffBase.built_in`), as a player is shown it, by the cards' own names and icons: one
## place for the offer, the pop-up card, the builder, the Sendoff and the rack. Static only.

const RegistryScript := preload("res://core/registry/registry.gd")

const WORDS: String = "Built in: %s"
## A trigger that casts its own spell again (`CardGraft.again`), and one that fires others.
const AGAIN: String = "%s (the spell again)"
const FIRES: String = "%s (%s)"


## The cards built into `staff`, in order (none for a staff without, for null, or without a registry).
static func cards_of(staff: StaffBase, registry: RegistryScript) -> Array[SpellComponent]:
	var out: Array[SpellComponent] = []
	if staff == null or registry == null:
		return out
	for graft: CardGraft in staff.built_in:
		var card: SpellComponent = registry.get_resource(&"spells", graft.card) as SpellComponent if graft != null else null
		if card != null:
			out.append(card)
	return out


## Their icons for a cell `side` layout pixels across.
static func icons_of(staff: StaffBase, registry: RegistryScript, side: float) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for card: SpellComponent in cards_of(staff, registry):
		out.append(IconDetail.fitting(card.icon, card.icon_small, side))
	return out


## What they are, in a line, by the cards' own names; empty for a staff without.
static func words_of(staff: StaffBase, registry: RegistryScript) -> String:
	if staff == null or registry == null:
		return ""
	var names := PackedStringArray()
	for graft: CardGraft in staff.built_in:
		var said: String = _said(graft, registry)
		if said != "":
			names.append(said)
	return "" if names.is_empty() else WORDS % ", ".join(names)


## One of them by name, a trigger with what it fires.
static func _said(graft: CardGraft, registry: RegistryScript) -> String:
	var card: SpellComponent = registry.get_resource(&"spells", graft.card) as SpellComponent if graft != null else null
	if card == null:
		return ""
	if graft.again:
		return AGAIN % card.display_name
	var fired := PackedStringArray()
	for id: StringName in graft.payload:
		var one: SpellComponent = registry.get_resource(&"spells", id) as SpellComponent
		if one != null:
			fired.append(one.display_name)
	return card.display_name if fired.is_empty() else FIRES % [card.display_name, " + ".join(fired)]
