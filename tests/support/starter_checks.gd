extends "res://tests/support/suite.gd"
## The checks every starter build's own test runs (run loop RL8, content/starter_builds): its data is
## sound and the registry finds it, every card it names is a card and no staff wastes one, it has a
## dash, its staffs are fair (a starter's pool and a cooldown, never the dev staff's), none of its casts
## can hit its own caster (`self_hits`, the builder's self-hit test: a blast on its caster, a return or
## an orbit), and its loadout is its staffs on their hands with its bag and its id as the pick.
## A build's test extends this file and names its build (`build()`).

const SpellsScript := preload("res://core/spells/spells.gd")
## The behaviours whose shots come back round their caster.
const SELF_HITTING: Array[StringName] = [&"return", &"orbit"]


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
	for id: StringName in cards:
		check(_registry().call("get_resource", &"spells", id) is SpellComponent, "%s is a card" % id)


func test_it_has_a_dash_and_fair_staffs() -> void:
	var made: StarterBuild = build()
	var dash: bool = false
	for item: StaffItem in made.staffs:
		dash = dash or item.cards.has(&"dash")
		var numbers: StaffNumbers = StaffNumbers.of_base(item.staff)
		check(item.staff.id != &"dev" and numbers.max_mana <= 150.0 and numbers.cooldown > 0.0, "%s has a starter's pool and a cooldown" % item.id)
		check(StarterBuild.content_staff(_registry(), item.staff.id) != null, "%s is drawn as a content staff" % item.id)
	check(dash, "it has Play's dash, so a player always has a move")


func test_none_of_its_casts_can_hit_its_caster() -> void:
	check_equal(self_hits(build(), _spells(), _registry()), PackedStringArray(), "no cast hits its own caster")


func test_its_loadout_is_its_staffs_hands_bag_and_pick() -> void:
	var made: StarterBuild = build()
	var loadout: PlayerLoadout = made.loadout(_registry())
	check_equal(loadout.starter(), made.id, "the pick is the build")
	check_equal(loadout.staff_numbers().size(), made.staffs.size(), "every staff")
	for at in made.staffs.size():
		check_equal(loadout.hand_of(at), at, "staff %d on hand %d" % [at, at])
		check_equal(loadout.staff_cards(at), made.staffs[at].cards, "staff %d's cards" % at)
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


## One line for each cast of `made`'s staffs that can hit its own caster (empty: none): a blast that
## goes off on its caster (`CastSense.blast_on_caster`), or a card that sends its shots back round it.
static func self_hits(made: StarterBuild, spells: SpellsScript, content_registry: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for item: StaffItem in made.staffs:
		var compiled: CompiledStaff = spells.compile_staff(item.cards, item.staff)
		for at in compiled.casts.size():
			var sense: CastSense = compiled.casts[at].sense
			if sense != null and sense.blast_on_caster:
				out.append("%s cast %d blasts on its caster" % [item.id, at])
		for card: StringName in item.cards:
			var modifier := content_registry.call("get_resource", &"spells", card) as ModifierBase
			if modifier != null and SELF_HITTING.has(modifier.behaviour_id):
				out.append("%s's %s sends its shots back round its caster" % [item.id, card])
	return out


func _registry() -> Node:
	return root.get_node("Registry")


func _spells() -> SpellsScript:
	var spells: SpellsScript = own(SpellsScript.new()) as SpellsScript
	spells.registry = _registry()
	return spells
