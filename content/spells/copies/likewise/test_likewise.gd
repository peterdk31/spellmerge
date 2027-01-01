extends "res://tests/support/suite.gd"
## The Likewise card (content/spells/copies/likewise/, docs/milestones/copy-cards.md): a copy of the card before
## it, whatever its kind. How a row with it is read is tests/core/test_copy_cards.gd's.
const ComboPlay := preload("res://tests/support/combo_play.gd")
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")
const CARD: CopyBase = preload("res://content/spells/copies/likewise/likewise.tres")


func test_the_card_is_a_valid_copy() -> void:
	check_equal(CARD.id, &"likewise", "its id is its folder")
	check_equal([CARD.kind(), CARD.what], [&"copy", CopyBase.What.CARD_BEFORE], "a copy of the card before it")
	check(CARD.range_problems().is_empty(), "inside every range: %s" % [CARD.range_problems()])


func test_the_combos_do_more_with_the_card() -> void:
	for id: String in ["likewise_heavy_bolt", "likewise_two_hits"]:
		var with_card: ComboPlay.Played = ComboPlay.play(root, id)
		var without: ComboPlay.Played = ComboPlay.play(root, id, "likewise")
		check(with_card.found and with_card.total() > without.total(), "%s: %d lost, %d without Likewise" % [id, with_card.total(), without.total()])


func test_each_kind_of_card_is_copied() -> void:
	# The card twice and the card with Likewise after it do the same to two imps.
	for row: Array in [
		[[&"overcharge", &"overcharge", &"bolt"], [&"overcharge", &"likewise", &"bolt"]],
		[[&"double", &"double", &"bolt", &"bolt", &"bolt"], [&"double", &"likewise", &"bolt", &"bolt", &"bolt"]],
		[[&"on_hit", &"on_hit", &"bolt", &"pulse", &"pulse"], [&"on_hit", &"likewise", &"bolt", &"pulse", &"likewise"]],
		[[&"double", &"bolt", &"bolt"], [&"double", &"bolt", &"likewise"]],
	]:
		var lost: Array[int] = []
		for cards: Array in row:
			var arena := ArenaScript.new(root)
			for at: Vector2 in [Vector2(60.0, 0.0), Vector2(60.0, 28.0)]:
				arena.add_imp(at)
			check(arena.install_cards(0, 0, cards).wasted.is_empty(), "%s: no card is wasted" % [cards])
			arena.cast(0, 0)
			arena.run(2.0)
			lost.append(arena.lost(arena.imps[0]) + arena.lost(arena.imps[1]))
			arena.free_all()
		check(lost[0] > 0 and lost[0] == lost[1], "%s does as %s: %s" % [row[1], row[0], lost])
