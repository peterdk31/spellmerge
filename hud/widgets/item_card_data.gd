extends RefCounted
## What the popover shows of an item offered to a seat, and what it is compared with (the owner,
## 2026-12-07: stats and comparisons for every item, also before it is taken; 2026-12-21: base stats
## only). One for the HUD, made by `panels.gd` and handed to everything that shows an item (the item
## hint over a ground item or a shop's or altar's item, the reward menu, Equipment and the
## Inventory); the popover draws what `item_popover_data.gd` makes of it (`popover.gd`) and knows
## nothing of where. It reads only what the HUD may: the item's view (`ground_item_changed`'s, a
## reward choice, a shelf's choice), Spells' `staff_view` for a staff's preview and
## `component_icon_for` for its cards' icons, `ItemLooks` for any other item, and each seat's staffs
## and hands as its events tell them (`inventory_announced`, `owned_staff_changed`, `hands_changed`,
## kept in an `InventoryMirror` a seat, through `ViewLater`). Nothing is asked of gameplay.
##
## **A staff is compared with the hand it would go on**, by its base stats (`StaffBaseStats`): the
## first free hand (compared with nothing), else the hand of the staff most like it (the same staff),
## else RB; `next_hand` steps through the four (X wherever it shows: the hint's row shows X, the
## switch icon and the hand's glyph). **A relic** is compared with the relics worn
## (`relics_worn_changed`, the mirror's `worn_relics`): "slot free" while a relic slot is free, else
## "replaces Ember Ward?" (each worn one named; nothing chosen for the player). Cards, potions and the
## rest are not compared.
##
##     var subject: Dictionary = data.subject_of(seat, view)
##     var hand: int = data.default_hand(seat, subject)
##     popover.show_popover(ItemPopoverData.of_item(subject, data.against_of(seat, subject, hand), data.against_words(seat, subject, hand)))

const RunedustLook := preload("res://hud/widgets/runedust_look.gd")
const EventsScript := preload("res://core/events/events.gd")
const InputManagerScript := preload("res://core/input/input_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const InventoryMirrorScript := preload("res://hud/widgets/inventory_mirror.gd")
const StatsScript := preload("res://hud/widgets/staff_base_stats.gd")

const SEATS: int = 4
const HANDS: int = 4
## The hands by button, as the corner panel names them.
const HAND_NAMES: PackedStringArray = ["RB", "RT", "LB", "LT"]
## A card's icon on the card's strip, in layout pixels.
const CARD_ICON: float = 8.0
## The words over the rows, by what it is compared with.
## A relic's words: a relic slot free, else the worn relics it would replace one of.
const RELIC_SLOT_FREE: String = "slot free"
const RELIC_REPLACES: String = "replaces %s?"
const RELIC_OR: String = " or "

## Spells (a staff's preview, its cards' icons) and the registry (a staff's content, an item's look);
## either may be null (tests): what it needs of them is then left out.
var spells: SpellsScript = null
var registry: Node = null

var _mirrors: Array[InventoryMirrorScript] = []
## By seat: counted up each time what it mirrors changes (`version_of`: a shown card asks again).
var _versions: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])


func _init() -> void:
	for seat in SEATS:
		_mirrors.append(InventoryMirrorScript.new())


## Hear the seats' staffs and hands on `events` (once).
func bind(events: EventsScript) -> void:
	if events == null:
		return
	ViewLater.hear(events.inventory_announced, _on_inventory_announced)
	ViewLater.hear(events.owned_staff_changed, _on_owned_staff_changed)
	ViewLater.hear(events.hands_changed, _on_hands_changed)
	ViewLater.hear(events.relics_worn_changed, _on_relics_worn_changed)


## Seat `seat`'s mirror (its staffs and hands; tests fill one by hand).
func mirror_of(seat: int) -> InventoryMirrorScript:
	return _mirrors[clampi(seat, 0, SEATS - 1)]


## Counted up each time seat `seat`'s staffs or hands change.
func version_of(seat: int) -> int:
	return _versions[seat] if seat >= 0 and seat < SEATS else 0


## Seat `seat` was told something new by hand (tests filling the mirror): its shown cards ask again.
func touch(seat: int) -> void:
	if seat >= 0 and seat < SEATS:
		_versions[seat] += 1


## What the card shows of the item `view` (a ground item's, a reward choice, a shelf's choice) for
## seat `seat`: `kind`, `id`, `name`, `tier`, `icon`, `head`, `description`, `count` and `level`, and
## for a staff its preview `plan` (`Spells.staff_view` of its cards on its numbers, with the seat's
## relics, as its own staffs are told), its base `stats` (`StaffBaseStats.of_plan`), its `cards`, their
## `levels`, the cards' `card_icons` and its `sigil_icons`. Empty for an empty view.
func subject_of(seat: int, view: Dictionary) -> Dictionary:
	if view.is_empty():
		return {}
	var kind: StringName = StringName(view.get("kind", &""))
	var id: StringName = StringName(view.get("id", &""))
	var subject: Dictionary = {
		"kind": kind, "id": id, "name": String(view.get("name", "")), "tier": int(view.get("tier", LootTier.COMMON)),
		"icon": view.get("icon") as Texture2D, "head": view.get("head") as Texture2D, "description": String(view.get("description", "")),
		"count": int(view.get("count", 1)), "level": int(view.get("level", CardLevels.FIRST)),
	}
	if kind == ItemKinds.STAFF:
		_fill_staff(seat, subject, view)
		return subject
	if kind == MetaRules.PILE_KIND:
		# A rune shrine's pile of Runedust (MP5c): no item, its look the HUD's own.
		subject["icon"] = RunedustLook.icon_of(kind)
		return subject
	if subject["icon"] == null or String(subject["description"]) == "":
		var look: Dictionary = ItemLooks.of(kind, id, registry as RegistryScript, spells)
		if subject["icon"] == null:
			subject["icon"] = look["icon"] as Texture2D
		if String(subject["description"]) == "":
			subject["description"] = String(look["description"])
		if String(subject["name"]) == "":
			subject["name"] = String(look["name"])
	return subject


## What the card shows of seat `seat`'s own staff `number` (the Equipment screen's rows; a staff on a
## hand compared with another): as `subject_of`'s, from its plan.
func subject_of_staff(seat: int, number: int) -> Dictionary:
	var plan: Dictionary = mirror_of(seat).plan_of(number)
	var base: StaffBase = plan.get("staff") as StaffBase
	if plan.is_empty() or base == null:
		return {}
	# Its tier as when it lay on the ground: the plan's staff has its numbers, and its sigils step it up.
	var stack := ItemStack.of_staff(base)
	stack.sigils.assign(plan.get("sigils", []) as Array)
	var subject: Dictionary = {"kind": ItemKinds.STAFF, "id": base.id, "name": _plan_name(plan), "tier": LootTier.of(stack, registry as RegistryScript, spells), "icon": null, "head": base.still_head(), "description": "", "count": 1, "level": CardLevels.FIRST}
	_fill_plan(subject, plan, plan.get("sigils", []))
	return subject


## Whether `subject` is compared with a hand (a staff), so X may step the hand.
static func compares_hands(subject: Dictionary) -> bool:
	return StringName(subject.get("kind", &"")) == ItemKinds.STAFF


## The hand a staff `subject` is first compared with for seat `seat`: the first free hand, else the
## hand of the staff most like it (the same staff), else RB (0). -1 for anything but a staff.
func default_hand(seat: int, subject: Dictionary) -> int:
	if not compares_hands(subject):
		return -1
	var mirror: InventoryMirrorScript = mirror_of(seat)
	for hand in HANDS:
		# A hand with no staff told on it (none, or its plan not yet heard) is free, as `against_of` reads it.
		if mirror.plan_of(mirror.on_hand(hand)).is_empty():
			return hand
	for hand in HANDS:
		var base: StaffBase = mirror.base_of(mirror.on_hand(hand))
		if base != null and base.id == StringName(subject.get("id", &"")):
			return hand
	return 0


## A relic's words for seat `seat`: "slot free" while a relic slot is free (or none told yet), else
## "replaces A or B?" naming each relic worn.
func relic_words(seat: int) -> String:
	var worn: Array[StringName] = mirror_of(seat).worn_relics()
	if worn.is_empty() or worn.has(&""):
		return RELIC_SLOT_FREE
	var names := PackedStringArray()
	for id: StringName in worn:
		var shown: String = String(ItemLooks.of(ItemKinds.RELIC, id, registry as RegistryScript, spells)["name"])
		names.append(shown if shown != "" else String(id))
	return RELIC_REPLACES % RELIC_OR.join(names)


## The button of hand `hand` (its staff's cast: RB, RT, LB, LT on a pad), for its glyph; `&""` for none.
static func hand_action(hand: int) -> StringName:
	var casts: Array[StringName] = InputManagerScript.CAST_ACTIONS
	return casts[hand] if hand >= 0 and hand < casts.size() else &""


## The hand after `hand` (back to RB after LT).
static func next_hand(hand: int) -> int:
	return (maxi(hand, -1) + 1) % HANDS


## What `subject` is compared with on hand `hand` of seat `seat`: the base stats of the staff on it
## (`StaffBaseStats.of_plan`: never its cards), empty for an empty hand, a relic (its words say what it replaces) or anything else.
func against_of(seat: int, subject: Dictionary, hand: int) -> Dictionary:
	if not compares_hands(subject) or hand < 0 or hand >= HANDS:
		return {}
	var mirror: InventoryMirrorScript = mirror_of(seat)
	return StatsScript.of_plan(mirror.plan_of(mirror.on_hand(hand)))


## The words under the name: for a relic "slot free" or "replaces Ember Ward?" (`relic_words`); none
## for a staff (the owner, 2026-12-21: "Don't write text in the comparison"; the hand it is compared
## with is told by its host's row, the hand's glyph) or anything else.
func against_words(seat: int, subject: Dictionary, _hand: int) -> String:
	if StringName(subject.get("kind", &"")) == ItemKinds.RELIC:
		return relic_words(seat)
	return ""


## A staff's preview: its content's numbers with the view's own (a rolled staff's), its cards
## compiled with the seat's relics.
func _fill_staff(seat: int, subject: Dictionary, view: Dictionary) -> void:
	var base: StaffBase = ItemKinds.content(ItemKinds.STAFF, StringName(subject["id"]), registry as RegistryScript) as StaffBase
	if base == null:
		# No content to read its numbers by (an unknown staff, no registry): its name and look alone.
		return
	var numbers: StaffNumbers = StaffNumbers.of_base(base)
	for field: StringName in StaffNumbers.FIELDS:
		if view.has(String(field)):
			numbers.set(field, view[String(field)])
	var preview: StaffBase = numbers.applied_to(base)
	if subject["head"] == null:
		subject["head"] = preview.still_head()
	if String(subject["name"]) == "":
		subject["name"] = preview.shown_name()
	var cards: Array[StringName] = []
	for id: Variant in view.get("cards", []):
		cards.append(StringName(id))
	var levels: PackedInt32Array = PackedInt32Array(view.get("levels", PackedInt32Array()))
	var plan: Dictionary = {}
	if spells != null:
		var on: Array[SigilBase] = []
		for id: Variant in view.get("sigils", []):
			on.append(ItemKinds.content(ItemKinds.SIGIL, StringName(id), registry as RegistryScript) as SigilBase)
		plan = spells.staff_view(cards, preview, levels, _relics_of(seat), -1, StaffShaping.of(on))
	else:
		plan = {"staff": preview, "cards": cards, "levels": levels, "casts": []}
	_fill_plan(subject, plan, view.get("sigils", []))


## `subject`'s staff parts from `plan`: its base stats, cards, their levels and icons, the icons of what it has
## built in, and those of `sigils`.
func _fill_plan(subject: Dictionary, plan: Dictionary, sigils: Variant) -> void:
	subject["plan"] = plan
	subject["stats"] = StatsScript.of_plan(plan)
	var cards: Array[StringName] = []
	for id: Variant in plan.get("cards", []):
		cards.append(StringName(id))
	subject["cards"] = cards
	subject["levels"] = PackedInt32Array(plan.get("levels", PackedInt32Array()))
	var icons: Array[Texture2D] = []
	for id: StringName in cards:
		icons.append(spells.component_icon_for(id, CARD_ICON) if spells != null and id != &"" else null)
	subject["card_icons"] = icons
	subject["built_in_icons"] = BuiltInLook.icons_of(plan.get("staff") as StaffBase, registry as RegistryScript, CARD_ICON)
	var sigil_icons: Array[Texture2D] = []
	if sigils is Array:
		for id: Variant in sigils:
			var sigil: ItemContent = ItemKinds.content(ItemKinds.SIGIL, StringName(id), registry as RegistryScript) as ItemContent
			if sigil != null:
				sigil_icons.append(IconDetail.fitting(sigil.icon, sigil.icon_small, CARD_ICON))
	subject["sigil_icons"] = sigil_icons


## Seat `seat`'s relics, as its staffs' plans carry them (`Spells.staff_view`'s `relics`), so a
## preview reads as its own staffs do.
func _relics_of(seat: int) -> Array[RelicBase]:
	var relics: Array[RelicBase] = []
	var mirror: InventoryMirrorScript = mirror_of(seat)
	# Every plan carries the holder's relics (`Inventory.plan_of`): the first plan's are the seat's.
	var staffs: PackedInt32Array = mirror.staffs()
	if staffs.is_empty():
		return relics
	for relic: Variant in mirror.plan_of(staffs[0]).get("relics", []):
		if relic is RelicBase:
			relics.append(relic as RelicBase)
	return relics


static func _plan_name(plan: Dictionary) -> String:
	var named: String = String(plan.get("name", ""))
	var base: StaffBase = plan.get("staff") as StaffBase
	if named == "" and base != null:
		named = base.shown_name()
	return named


func _on_inventory_announced(player: int, body: int) -> void:
	if player >= 0 and player < SEATS:
		_mirrors[player].clear(body)
		_versions[player] += 1


func _on_owned_staff_changed(player: int, staff: int, plan: Dictionary) -> void:
	if player >= 0 and player < SEATS:
		_mirrors[player].hear_staff(staff, plan)
		_versions[player] += 1


func _on_hands_changed(player: int, hands: PackedInt32Array) -> void:
	if player >= 0 and player < SEATS:
		_mirrors[player].hear_hands(hands)
		_versions[player] += 1


func _on_relics_worn_changed(player: int, worn: Array[StringName]) -> void:
	if player >= 0 and player < SEATS:
		_mirrors[player].hear_worn(worn)
		_versions[player] += 1
