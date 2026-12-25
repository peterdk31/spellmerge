extends "res://tests/support/suite.gd"
## The checks every starter build's own test runs (run loop RL8, content/starter_builds): its data is
## sound and the registry finds it, every card it names is a card and no staff wastes one (its rank
## staff with every rank card on neither, meta progression MP11), it has a
## dash, its staffs are fair (a starter's pool and a cooldown, never the dev staff's), and its loadout
## is its staffs on their hands with its bag and its id as the pick. (A build may hit its own caster:
## the owner dropped that rule on 2026-12-03.)
## A build's test extends this file and names its build (`build()`).

const SpellsScript := preload("res://core/spells/spells.gd")


## The build the test is about (each build's test returns its own).
func build() -> StarterBuild:
	return null


func test_it_is_sound_and_found() -> void:
	var made: StarterBuild = build()
	check_equal(made.problems(), PackedStringArray(), "its data")
	check_equal(made.id, StringName(made.resource_path.get_file().get_basename()), "its id is its file's")
	check(made.resource_path.get_base_dir().get_file() == String(made.id), "and its folder's")
	check(_registry().call("get_resource", StarterBuild.FOLDER, made.id) == made, "the registry finds it")


func test_every_card_is_a_card_and_none_is_wasted() -> void:
	var made: StarterBuild = build()
	var spells: SpellsScript = _spells()
	var cards: Array[StringName] = made.bag.duplicate()
	for item: StaffItem in made.staffs:
		cards.append_array(item.cards)
		var view: Dictionary = spells.staff_view(item.cards, item.staff)
		check(not bool(view.get("empty", true)), "%s casts" % item.id)
		check_equal(view.get("wasted"), {}, "%s wastes no card (slot: wasted)" % item.id)
	cards.append_array(made.rank_cards)
	for id: StringName in cards:
		check(_registry().call("get_resource", &"spells", id) is SpellComponent, "%s is a card" % id)
	# Meta progression MP11: with every rank card on its rank staff, as the balance test measures it,
	# the staff still casts and wastes none.
	var ranked: StarterBuild = made.ranked(made.rank_cards.size())
	if ranked != made:
		var item: StaffItem = ranked.staffs[made.rank_staff]
		var view: Dictionary = spells.staff_view(item.cards, item.staff)
		check(not bool(view.get("empty", true)), "%s casts with its rank cards" % item.id)
		check_equal(view.get("wasted"), {}, "%s wastes no rank card (slot: wasted)" % item.id)


func test_it_has_a_dash_and_fair_staffs() -> void:
	var made: StarterBuild = build()
	var dash: bool = false
	for item: StaffItem in made.staffs:
		dash = dash or item.cards.has(&"dash")
		var numbers: StaffNumbers = StaffNumbers.of_base(item.staff)
		check(item.staff.id != &"dev" and numbers.max_mana <= 150.0 and numbers.cooldown > 0.0, "%s has a starter's pool and a cooldown" % item.id)
		check(StarterBuild.content_staff(_registry(), item.staff.id) != null, "%s is drawn as a content staff" % item.id)
	check(dash, "it has Play's dash, so a player always has a move")



func test_its_loadout_is_its_staffs_hands_bag_and_pick() -> void:
	var made: StarterBuild = build()
	var loadout: PlayerLoadout = made.loadout(_registry())
	check_equal(loadout.starter(), made.id, "the pick is the build")
	check_equal(loadout.staff_numbers().size(), made.staffs.size(), "every staff")
	for at in made.staffs.size():
		check_equal(loadout.hand_of(at), at, "staff %d on hand %d" % [at, at])
		check_equal(loadout.staff_cards(at), made.staffs[at].cards, "staff %d's cards" % at)
		check_equal(loadout.staff_sigils(at), made.staffs[at].sigil_ids(), "staff %d's sigils" % at)
		var own: StaffNumbers = loadout.staff_rolled(at)
		var numbers: StaffNumbers = own if own != null else StaffNumbers.of_base(StarterBuild.content_staff(_registry(), loadout.staff_id(at)))
		for field: StringName in StaffNumbers.FIELDS:
			check_equal(numbers.value_of(field), float(made.staffs[at].staff.get(field)), "staff %d's %s is the build's" % [at, field])
	var bag: int = 0
	for count: int in loadout.stack_counts(StarterBuild.CARD_BAG):
		bag += count
	check_equal(bag, made.bag.size(), "its bag's cards")
	var back := PlayerLoadout.new()
	var bytes := PackedByteArray()
	loadout.encode_into(bytes)
	check_equal(back.decode_at(bytes, 0), "", "it travels as a loadout")
	for at in made.staffs.size():
		var sent: StaffNumbers = loadout.staff_rolled(at)
		var read: StaffNumbers = back.staff_rolled(at)
		check((sent == null and read == null) or (sent != null and read != null and read.same_as(sent)), "staff %d's numbers travel with it, its damage too" % at)



func _registry() -> Node:
	return root.get_node("Registry")


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = _registry()
	return spells
