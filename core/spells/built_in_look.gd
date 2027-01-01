class_name BuiltInLook
extends RefCounted
## What a staff has built in (`StaffBase.built_in`), as a player is shown it, by the cards' own names and icons, and the
## sigils on it where there is room for a line: one place for the offer, the pop-up card, the builder, the Sendoff and the
## rack. Static only.

const RegistryScript := preload("res://core/registry/registry.gd")

const WORDS: String = "Built in: %s"
## A trigger with what it fires.
const FIRES: String = "%s (%s)"
## A card's own words are of the next spell in its row; built in, it is on every spell (`about_of`). Each pair in turn:
## what the words say, and what they say of it then.
const EVERY: Array[Array] = [
	["When the next spell", "When a spell"], ["hit of the next spell", "hit of a spell"],
	["The next spell", "Every spell"], ["The next shot", "Every shot"],
	["the next shots", "your shots"], ["the next spell", "each spell"], ["the next shot", "each shot"],
]
## The sigils on a staff: one, and more.
const SIGIL: String = "With the sigil %s"
const SIGILS: String = "With the sigils %s"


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
		out.append(icon_of(card, side))
	return out


## `card`'s icon for a cell `side` layout pixels across (null for none).
static func icon_of(card: SpellComponent, side: float) -> Texture2D:
	return IconDetail.fitting(card.icon, card.icon_small, side) if card != null else null


## `card`'s own name (empty for none).
static func name_of(card: SpellComponent) -> String:
	return card.display_name if card != null else ""


## The icons of `cards` that are open to `meta`, in a mixed order that is always the same.
static func open_icons(cards: Array[SpellComponent], meta: RunMeta, side: float) -> Array[Texture2D]:
	var open: Array[SpellComponent] = cards.filter(func(card: SpellComponent) -> bool: return ContentPool.is_unlocked(card.id, card.blueprint, meta))
	open.sort_custom(func(a: SpellComponent, b: SpellComponent) -> bool: return hash(String(a.id)) < hash(String(b.id)))
	var out: Array[Texture2D] = []
	for card: SpellComponent in open:
		out.append(icon_of(card, side))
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


## What `card` does built into a staff, in its own words.
static func about_of(card: SpellComponent) -> String:
	var said: String = card.description
	for pair: Array in EVERY:
		said = said.replace(pair[0], pair[1])
	return said


## What they do, each in its own words; empty for a staff without.
static func lines_of(staff: StaffBase, registry: RegistryScript) -> String:
	var lines := PackedStringArray()
	for card: SpellComponent in cards_of(staff, registry):
		lines.append(about_of(card).trim_suffix("."))
	return ". ".join(lines)


## One of them by name, a trigger with what it fires.
static func _said(graft: CardGraft, registry: RegistryScript) -> String:
	var card: SpellComponent = registry.get_resource(&"spells", graft.card) as SpellComponent if graft != null else null
	if card == null:
		return ""
	var fired := PackedStringArray()
	for id: StringName in graft.payload:
		var one: SpellComponent = registry.get_resource(&"spells", id) as SpellComponent
		if one != null:
			fired.append(one.display_name)
	return card.display_name if fired.is_empty() else FIRES % [card.display_name, " + ".join(fired)]


## The sigils `ids` of a staff in a line, by their names; empty for none.
static func sigil_words_of(ids: Array[StringName], registry: RegistryScript) -> String:
	var names := PackedStringArray()
	for sigil: SigilBase in _sigils_of(ids, registry):
		names.append(sigil.display_name)
	return "" if names.is_empty() else (SIGIL if names.size() == 1 else SIGILS) % ", ".join(names)


## What they do, each in its own words (`SigilBase.shown_words`).
static func sigil_lines_of(ids: Array[StringName], registry: RegistryScript) -> String:
	var lines := PackedStringArray()
	for sigil: SigilBase in _sigils_of(ids, registry):
		lines.append(sigil.shown_words())
	return ". ".join(lines)


## Their icons for a cell `side` layout pixels across.
static func sigil_icons_of(ids: Array[StringName], registry: RegistryScript, side: float) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for sigil: SigilBase in _sigils_of(ids, registry):
		out.append(IconDetail.fitting(sigil.icon, sigil.icon_small, side))
	return out


static func _sigils_of(ids: Array[StringName], registry: RegistryScript) -> Array[SigilBase]:
	var out: Array[SigilBase] = []
	for id: StringName in ids:
		var sigil: SigilBase = ItemKinds.content(ItemKinds.SIGIL, id, registry) as SigilBase if registry != null else null
		if sigil != null:
			out.append(sigil)
	return out
