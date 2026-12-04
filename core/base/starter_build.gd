class_name StarterBuild
extends Resource
## A starter build (run loop RL8, docs/milestones/run-loop.md, "The start: the Armory"): what a seat
## picks at the hub's Armory and starts a run with, hand-made and tuned with the others. One folder
## each under `content/starter_builds/<id>/` with its own test; the registry finds it under
## `starter_builds` (FOLDER). Nothing of it is rolled: the run's start takes it along as plain staffs
## and cards (`loadout`), so a recording carries the build itself, never its id alone.
##
## **Its staffs** are `StaffItem`s (core/base/staff_item.gd): a staff, its cards by slot and its
## sigils, staff `i` on hand `i` (RB, RT, LB, LT). A staff is a content staff of `content/wizard/staffs/` as it is, or
## one of its own numbers drawn as that staff (a `StaffBase` in the build's file whose `id` names the
## content staff it looks like, its name and numbers the build's): the loadout carries those numbers
## as a rolled staff's (`PlayerLoadout.set_staff_rolled`), exactly.
##
##     var build: StarterBuild = registry.get_resource(StarterBuild.FOLDER, &"brawler")
##     var loadout: PlayerLoadout = build.loadout(registry)   # its staffs, hands and bag

## The registry's folder of the builds.
const FOLDER: StringName = &"starter_builds"
## The hands a build fills (the wizard's: RB, RT, LB, LT).
const HANDS: int = 4
## The bag its cards go in (`ItemKinds.bag_of(ItemKinds.CARD)`).
const CARD_BAG: StringName = &"cards"

## Unique name, also the folder name.
@export var id: StringName = &""
## The name a player reads at its stand ("Brawler").
@export var display_name: String = ""
## One word for its play, shown under its name ("melee").
@export var play_word: String = ""
## A line on how it plays, for the hint and the docs.
@export_multiline var description: String = ""
## Where its stand comes in the Armory's row, and which build is the set's first (the default: the
## lowest; a tie by id).
@export var order: int = 0
## Its staffs, staff `i` on hand `i`: 1 to HANDS.
@export var staffs: Array[StaffItem] = []
## The cards in its bag beside the staffs, each entry a copy.
@export var bag: Array[StringName] = []
## Whether its damage a second is held to the set's median by the balance test (a build whose strength
## is not its damage, the Warden's summons and control, is measured on its clear time and damage taken).
@export var measured_damage: bool = true


## The name shown: its own, else its id.
func shown_name() -> String:
	return display_name if display_name != "" else String(id)


## Its player loadout (core/sim/player_loadout.gd): staff `i` numbered `i` on hand `i`, its cards, a
## staff of its own numbers with them (rolled numbers, named), its sigils (`StaffItem.sigils`, as the
## loadout carries a staff's: `set_staff_sigils`), its bag's cards counted, and its id as
## the pick (`set_starter`). `content_registry` gives the content staffs (`get_resource`); a staff it
## has not is left out.
func loadout(content_registry: Node) -> PlayerLoadout:
	var made := PlayerLoadout.new()
	var hands := PackedInt32Array()
	hands.resize(HANDS)
	hands.fill(PlayerLoadout.NO_STAFF)
	for at in mini(staffs.size(), HANDS):
		var item: StaffItem = staffs[at]
		if item == null or item.staff == null or not made.add_staff(at, item.staff.id, item.cards):
			continue
		var own: StaffNumbers = numbers_of(item, content_registry)
		if own != null:
			made.set_staff_rolled(at, own)
		if not item.sigils.is_empty():
			made.set_staff_sigils(at, item.sigil_ids())
		hands[at] = at
	made.set_hands(hands)
	var counts: Dictionary = {}
	var order_of: Array[StringName] = []
	for card: StringName in bag:
		if not counts.has(card):
			order_of.append(card)
		counts[card] = int(counts.get(card, 0)) + 1
	for card: StringName in order_of:
		made.add_stack(CARD_BAG, card, int(counts[card]))
	made.set_starter(id)
	return made


## The numbers `item`'s staff carries past its content staff's (named with its own name), or null
## when it is that staff as it is (or `content_registry` has none of its id).
static func numbers_of(item: StaffItem, content_registry: Node) -> StaffNumbers:
	var base: StaffBase = content_staff(content_registry, item.staff.id)
	if base == null or base == item.staff:
		return null
	var own: StaffNumbers = StaffNumbers.of_base(item.staff)
	own.name = item.staff.display_name if item.staff.display_name != base.display_name else ""
	return null if own.same_as(StaffNumbers.of_base(base)) else own


## The content staff of `staff_id` (`content/wizard/staffs/`), or null.
static func content_staff(content_registry: Node, staff_id: StringName) -> StaffBase:
	if content_registry == null or staff_id == &"":
		return null
	return content_registry.call(&"get_resource", &"wizard", staff_id) as StaffBase


## Every build of `content_registry` in the Armory's order: by `order`, a tie by id. The first is the
## default.
static func all_of(content_registry: Node) -> Array[StarterBuild]:
	var out: Array[StarterBuild] = []
	if content_registry == null:
		return out
	for found: Variant in content_registry.call(&"get_all", FOLDER):
		var build := found as StarterBuild
		if build != null and build.id != &"":
			out.append(build)
	out.sort_custom(func(a: StarterBuild, b: StarterBuild) -> bool: return a.order < b.order or (a.order == b.order and String(a.id) < String(b.id)))
	return out


## What is wrong with it, one line each (empty when it is fine): an id, a name and a play word, 1 to
## HANDS staffs each sound (`StaffItem.problems`, a staff of its own within a staff's ranges and named
## in letters and spaces), and a bag of card ids.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("It has no id.")
	if display_name == "" or play_word == "":
		found.append("It needs a name and a word for its play.")
	if staffs.is_empty() or staffs.size() > HANDS:
		found.append("It has %d staffs, not 1 to %d." % [staffs.size(), HANDS])
	for at in staffs.size():
		var item: StaffItem = staffs[at]
		if item == null:
			found.append("Staff %d is missing." % at)
			continue
		for problem in item.problems():
			found.append("Staff %d: %s" % [at, problem])
		if item.staff != null:
			for problem in item.staff.range_problems():
				found.append("Staff %d: %s" % [at, problem])
			if not StaffNumbers.is_name(item.staff.display_name):
				found.append("Staff %d: its name '%s' is not letters and spaces." % [at, item.staff.display_name])
	for card: StringName in bag:
		if card == &"" or not InputFrame.is_id(String(card)):
			found.append("The bag's card '%s' is not an id." % card)
	return found
