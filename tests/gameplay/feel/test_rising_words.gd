extends "res://tests/support/suite.gd"
## The words that rise over a fight (gameplay/feel/rising_words.gd): where one begins, how it rises and fades, when
## another of the same id stays away, and that a new one past the slots takes the oldest's.
const RisingWordsScript := preload("res://gameplay/feel/rising_words.gd")

const PLACE: Vector2 = Vector2(100.0, 50.0)

var _words: RisingWordsScript


func before_each() -> void:
	_words = own(RisingWordsScript.new()) as RisingWordsScript
	root.add_child(_words)


func test_a_word_rises_from_over_its_place_and_fades_in_its_last_half() -> void:
	_words.rise("Steam", &"steam", PLACE, 18.0, Color.RED, 1.0)
	var width: float = ThemeDB.fallback_font.get_string_size("Steam", HORIZONTAL_ALIGNMENT_LEFT, -1, RisingWordsScript.FONT_SIZE).x
	var start: Vector2 = PLACE - Vector2(width * 0.5, 18.0)
	check_equal(_words.shown(), [[0, "Steam", start, Color.RED, 1.0]] as Array[Array], "its middle over the place, whole")
	_words.step(0.5)
	check_equal(_words.shown(), [[0, "Steam", start - Vector2(0.0, RisingWordsScript.RISE * 0.5), Color.RED, 0.5]] as Array[Array], "half way up, still whole")
	_words.step(0.25)
	check_equal((_words.shown()[0][3] as Color).a, 0.5, "half faded in the middle of its last half")
	_words.step(0.25)
	check_equal([_words.live(), _words.shown().size()], [0, 0], "and gone")


func test_one_of_an_id_keeps_the_next_near_it_away_while_it_rises() -> void:
	check(not _words.is_near(&"steam", PLACE), "none yet")
	_words.rise("Steam", &"steam", PLACE, 18.0, Color.WHITE, 1.0)
	check(_words.is_near(&"steam", PLACE), "one there")
	check(not _words.is_near(&"shatter", PLACE), "another id is not kept away")
	check(not _words.is_near(&"steam", PLACE + Vector2(200.0, 0.0)), "nor one far off")
	_words.step(1.0)
	check(not _words.is_near(&"steam", PLACE), "nor once it is gone")


func test_past_the_slots_a_new_word_takes_the_oldests() -> void:
	for n in RisingWordsScript.SLOTS + 1:
		_words.rise("Word %d" % n, StringName(str(n)), PLACE, 0.0, Color.WHITE, 1.0)
	var texts: Array = _words.shown().map(func(word: Array) -> String: return word[1])
	check_equal(texts, ["Word 4", "Word 1", "Word 2", "Word 3"], "the first gave way")
