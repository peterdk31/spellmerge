extends "res://tests/support/suite.gd"
## A host's start screen as bytes (core/sim/party_told.gd): it comes back as it was, another version's is known by its
## first part alone, and everything else is refused.

const BUILD: String = "test 0123"
const CONTENT: int = -77


func _told() -> PartyTold:
	var told := PartyTold.new()
	told.build = BUILD
	told.content = CONTENT
	told.has_run = true
	told.picked = PackedInt32Array([2, PartyTold.CHOOSING, PartyTold.AWAY, PartyTold.CHOOSING])
	told.shown = PackedInt32Array([2, 0, -1, 0])
	told.machines = PackedInt32Array([0, 1, 0, 1])
	told.locals = PackedInt32Array([0, 0, 0, 2])
	told.hold_for(1)
	for seat: int in [0, 2]:
		var wizard := KeptWizard.new()
		wizard.health = 12.5
		wizard.max_health = 90.0
		wizard.down = seat == 2
		for id: StringName in [&"curl", &"fork"]:
			var staff := ItemStack.new()
			staff.kind = ItemKinds.STAFF
			staff.id = id
			wizard.staffs.append(staff)
		told.wizards[seat] = wizard
	return told


func _read(bytes: PackedByteArray) -> String:
	return PartyTold.new().decode(bytes, BUILD, CONTENT)


func test_it_comes_back_as_it_was() -> void:
	var bytes: PackedByteArray = _told().encode()
	var here := PartyTold.new()
	check_equal(here.decode(bytes, BUILD, CONTENT), "", "read")
	check(here.is_of(BUILD, CONTENT), "this version's")
	check_equal([here.has_run, here.starting], [true, false], "the run")
	check_equal(here.picked, _told().picked, "who picked what")
	check_equal(here.shown, _told().shown, "who looks at which")
	check_equal(here.holders, PackedByteArray([PartyTold.NOBODY, 0, PartyTold.NOBODY, 2]), "that machine's own players alone")
	check_equal([here.wizards[1], here.wizards[0].health, here.wizards[2].down], [null, 12.5, true], "the wizards")
	check_equal(here.wizards[0].staffs_in_order().map(func(staff: ItemStack) -> StringName: return staff.id), [&"curl", &"fork"], "their staffs")
	check_equal(here.encode(), bytes, "and the same bytes again")
	check_equal(NetMessage.new().decode(NetMessage.of_party(bytes)), "", "it fits a message")


func test_another_version_s_is_known_and_no_more_of_it_is_read() -> void:
	var bytes: PackedByteArray = _told().encode()
	bytes.resize(1 + BUILD.length() + 8)
	bytes.append_array(PackedByteArray([200, 200, 200]))
	var here := PartyTold.new()
	check_equal(here.decode(bytes, "other", CONTENT), "", "no problem")
	check(not here.is_of("other", CONTENT), "but not this version")
	check_equal(here.picked, PartyTold.new().picked, "nothing taken")


func test_what_is_no_start_screen_is_refused() -> void:
	var good: PackedByteArray = _told().encode()
	for size in good.size():
		check(_read(good.slice(0, size)) != "", "cut to %d bytes" % size)
	var more: PackedByteArray = good.duplicate()
	more.append(0)
	check(_read(more) != "", "a byte left over")
	var spots: int = 1 + BUILD.length() + 8 + 1
	for change: Array in [
			[spots, 3 + 1, "a wizard picked that is not there"], [spots + 3, 3 + 2, "a wizard picked twice"], [spots, 7, "a wizard past the last"],
			[spots + 1, 5, "one shown past the last"], [spots + 5, 2, "one player on two spots"], [spots + 8, 1, "a player on an empty spot"],
			[spots + 5, 4, "a player past the last"], [spots + 12, 2, "a wizard down that is not there"]]:
		var bytes: PackedByteArray = good.duplicate()
		bytes[change[0]] = change[1]
		check(_read(bytes) != "", change[2])
	var bytes: PackedByteArray = good.duplicate()
	bytes.encode_float(spots + 13, NAN)
	check(_read(bytes) != "", "a health that is no number")
	bytes = good.duplicate()
	bytes[spots + 13 + 8 + 2] = 47
	check(_read(bytes) != "", "a staff's name with a slash")


func test_changed_bytes_never_break_the_reader() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var good: PackedByteArray = _told().encode()
	for i in 3000:
		var bytes: PackedByteArray = good.duplicate()
		for change in rng.randi_range(1, 4):
			bytes[rng.randi_range(0, bytes.size() - 1)] = rng.randi_range(0, 255)
		var here := PartyTold.new()
		if here.decode(bytes, BUILD, CONTENT) == "" and here.is_of(BUILD, CONTENT):
			for spot in PartyTold.SPOTS:
				check(here.picked[spot] < 0 or here.wizards[here.picked[spot]] != null, "who is picked is there")
