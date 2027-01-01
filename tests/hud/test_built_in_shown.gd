extends "res://tests/support/suite.gd"
## Where a player reads what a staff has built in (`BuiltInLook`, hud/widgets/built_in_tiles.gd; docs/milestones/
## kept-staffs.md, "Unique staffs"): by its cards' names, that fit, and icons, on every staff that has any; and the sigils
## on one in a line.

const RegistryScript := preload("res://core/registry/registry.gd")
const PopoverData := preload("res://hud/widgets/item_popover_data.gd")
const CardData := preload("res://hud/widgets/item_card_data.gd")
const BuilderScript := preload("res://hud/builder/radial_builder.gd")
const RewardMenuScript := preload("res://hud/menus/reward/reward_menu.gd")
const RewardsScript := preload("res://gameplay/rewards/rewards.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const RackMenuScript := preload("res://hud/menus/rack/rack_menu.gd")
const Tiles := preload("res://hud/widgets/built_in_tiles.gd")


func _registry() -> RegistryScript:
	return root.get_node("Registry") as RegistryScript


func _staff(id: StringName) -> StaffBase:
	return _registry().get_resource(&"wizard", id) as StaffBase


## Every staff there is that has cards built in.
func _uniques() -> Array[StaffBase]:
	var out: Array[StaffBase] = []
	for res: Resource in _registry().get_all(&"wizard"):
		var staff := res as StaffBase
		if staff != null and not staff.built_in.is_empty():
			out.append(staff)
	return out


func test_its_words_are_its_cards_names() -> void:
	check_equal(BuiltInLook.words_of(_staff(&"broomstick"), _registry()), "Built in: +2, Broadside", "the cards by name")
	var hit := CardGraft.new()
	hit.card = &"on_hit"
	hit.payload = [&"bolt"] as Array[StringName]
	var staff := StaffBase.new()
	staff.built_in = [hit] as Array[CardGraft]
	check_equal(BuiltInLook.words_of(staff, _registry()), "Built in: On Hit (Bolt)", "its payload by name")
	check_equal(BuiltInLook.words_of(_staff(&"wellspring"), _registry()), "", "none built in, nothing said")
	check_equal(BuiltInLook.words_of(null, _registry()), "", "nor for no staff")


## Built in, a card is on every spell, and no card's words may say "the next" one then.
func test_a_built_in_card_is_told_of_every_spell() -> void:
	check_equal(BuiltInLook.about_of(_registry().get_resource(&"spells", &"fire") as SpellComponent), "Every spell burns what it hits, dealing damage for a few seconds.", "Fire")
	check_equal(BuiltInLook.about_of(_registry().get_resource(&"spells", &"plus_two") as SpellComponent), "Adds two more shots to each spell, each at full damage.", "+2")
	check_equal(BuiltInLook.about_of(_registry().get_resource(&"spells", &"chain") as SpellComponent), "When a spell hits, it jumps to another enemy, up to twice.", "Chain")
	var cards: Array[SpellComponent] = Staffsmith.of(_registry()).cards_of(_registry())
	for staff: StaffBase in _uniques():
		cards.append_array(BuiltInLook.cards_of(staff, _registry()))
	for card: SpellComponent in cards:
		var said: String = BuiltInLook.about_of(card)
		check(not said.contains("next spell") and not said.contains("next shot"), "%s: %s" % [card.id, said])


func test_what_a_unique_staff_does_fits_the_rack_s_head() -> void:
	var menu := own(RackMenuScript.new()) as RackMenuScript
	var font: Font = UiText.font()
	for staff: StaffBase in _uniques():
		var lines: Array[String] = menu._wrapped(BuiltInLook.lines_of(staff, _registry()))
		for line: String in lines:
			var wide: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(menu.HEAD_ROLE)).x
			check(wide <= menu._row_width(), "%s: '%s' is %d wide in %d" % [staff.id, line, wide, menu._row_width()])


func test_the_sigils_on_a_staff_are_named() -> void:
	check_equal(BuiltInLook.sigil_words_of([&"last_word"] as Array[StringName], _registry()), "With the sigil Last Word", "one")
	check_equal(BuiltInLook.sigil_words_of([&"last_word", &"gone", &"travel_light"] as Array[StringName], _registry()), "With the sigils Last Word, Travel Light", "more, an unknown one left out")
	check_equal(BuiltInLook.sigil_words_of([] as Array[StringName], _registry()), "", "none")
	check_equal(BuiltInLook.sigil_icons_of([&"last_word"] as Array[StringName], _registry(), 8.0).size(), 1, "with its icon")


func test_every_one_s_words_fit_the_builder_s_row() -> void:
	check(_uniques().size() >= 2, "there are some")
	var font: Font = UiText.font()
	for staff: StaffBase in _uniques():
		var icons: int = BuiltInLook.icons_of(staff, _registry(), BuilderScript.BUILT_IN_ICON).size()
		check_equal(icons, staff.built_in.size(), "%s: an icon a card" % staff.id)
		var wide: float = font.get_string_size(BuiltInLook.words_of(staff, _registry()), HORIZONTAL_ALIGNMENT_LEFT, -1, UiText.size_of(UiText.Role.LABEL)).x
		var room: float = BuilderScript.COLUMN_WIDTH - BuilderScript.PAD * 2.0 - Tiles.width(icons, BuilderScript.BUILT_IN_ICON) - 3.0
		check(wide <= room, "%s: '%s' is %s wide in %s" % [staff.id, BuiltInLook.words_of(staff, _registry()), wide, room])


func test_the_pop_up_card_has_them_in_a_row_of_their_own_and_an_offer_keeps_it() -> void:
	var data := own(CardData.new()) as CardData
	data.registry = _registry()
	data.spells = root.get_node("Spells") as SpellsScript
	var subject: Dictionary = data.subject_of(0, {"kind": ItemKinds.STAFF, "id": &"broomstick", "cards": [&"bolt"] as Array[StringName]})
	var strips: Array = PopoverData.of_item(subject)["strips"]
	check_equal(strips.size(), 2, "theirs and its cards'")
	check(bool(strips[0].get("fixed", false)) and (strips[0]["icons"] as Array).size() == 2, "theirs first, fixed")
	check_equal((strips[1]["icons"] as Array).size(), 1, "its slots hold the bolt alone")
	var menu := own(RewardMenuScript.new()) as RewardMenuScript
	check_equal((menu._detail_data(subject, -1)["strips"] as Array).size(), 1, "an offer's shows only what is built in")


func _offered(head: StaffBase, sigils: Array[StringName]) -> Dictionary:
	var rewards := own(RewardsScript.new()) as RewardsScript
	rewards.registry = _registry()
	rewards.spells = root.get_node("Spells") as SpellsScript
	var stack: ItemStack = ItemStack.of_rolled(head, StaffNumbers.of_base(head), [] as Array[StringName])
	stack.sigils = sigils
	return rewards._staff_view(stack)


func test_an_offer_leads_with_what_it_has_built_in() -> void:
	var head: StaffBase = _staff(&"broomstick")
	var view: Dictionary = _offered(head, [] as Array[StringName])
	check_equal(view["strong"], BuiltInLook.words_of(head, _registry()), "it leads with it")
	check(String(view["rest"]).contains("7 slots") and String(view["rest"]).contains("250 mana"), "then all its numbers (%s)" % view["rest"])
	check(String(view["description"]).begins_with(BuiltInLook.words_of(head, _registry())), "said first in the words too")
	check(String(view["comes_with"]).begins_with("Adds two more shots to each spell"), "then what they do (%s)" % view["comes_with"])


func test_a_staff_with_many_cards_built_in_only_names_them() -> void:
	var head: StaffBase = _staff(&"moon").duplicate() as StaffBase
	for id: StringName in [&"homing", &"fire", &"bigger"]:
		var graft := CardGraft.new()
		graft.card = id
		head.built_in.append(graft)
	var view: Dictionary = _offered(head, [] as Array[StringName])
	check(String(view["strong"]).contains("Homing, Fire"), "named (%s)" % view["strong"])
	check(not String(view["description"]).contains("burns"), "not told one by one (%s)" % view["description"])


func test_an_offer_of_a_unique_staff_leads_with_its_sigil() -> void:
	var view: Dictionary = _offered(_staff(&"last_word"), [&"last_word"] as Array[StringName])
	check_equal(view["strong"], "With the sigil Last Word", "it leads with it")
	check_equal(view["comes_with"], "Each kill casts the spell again on the spot", "then what that does, on a small card too")
	check(String(view["rest"]).begins_with(view["comes_with"]) and not String(view["rest"]).contains("Comes with"), "said once (%s)" % view["rest"])
	check(String(view["rest"]).contains("8 slots") and String(view["rest"]).contains("300 mana"), "then all its numbers (%s)" % view["rest"])
	check_equal(view["tier"], LootTier.FABLED, "fabled, as it was")
	check(String(_offered(_staff(&"broomstick"), [&"last_word"] as Array[StringName])["comes_with"]).contains("Last Word"), "beside built-in cards it is named after them")
