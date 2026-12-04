extends "res://tests/support/suite.gd"
## `core/save` (save slots, the owner's request of 2026-12-04): SaveSlots.COUNT slots under `user://`,
## created, listed (with their stats) and deleted; and the machine's settings (`SettingsFile`), shared
## by every slot and taken in once from the old save (`user://save.cfg`), whose progress is not.
const PREFIX: String = "user://test_save_slots_"
const SETTINGS_PATH: String = "user://test_save_slots_settings.cfg"
const LEGACY_PATH: String = "user://test_save_slots_legacy.cfg"

var slots: SaveSlots


func before_each() -> void:
	slots = SaveSlots.new(PREFIX)
	_clean()


func after_each() -> void:
	_clean()


func _clean() -> void:
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	DirAccess.remove_absolute(SETTINGS_PATH)
	DirAccess.remove_absolute(LEGACY_PATH)


func test_slots_are_created_listed_and_deleted() -> void:
	check_equal(SaveSlots.COUNT, 3, "three slots")
	var listed: Array[SaveSlotSummary] = slots.list()
	check_equal(listed.size(), 3, "every slot is listed")
	for summary: SaveSlotSummary in listed:
		check(not summary.used, "slot %d starts empty" % summary.slot)
	check(slots.path_of(1).begins_with("user://"), "a slot's file is under user://")
	check_equal(slots.path_of(SaveSlots.NONE), "", "no slot has no file")
	check(slots.open(SaveSlots.NONE) == null and slots.create(3) == null, "no save outside the slots")
	var made: SaveFile = slots.create(1)
	check(made != null and slots.is_used(1), "slot 2 is made")
	check(made.is_new(), "a new game")
	check(made.played_at() > 0 and made.made_at() > 0, "marked made and played")
	check(not slots.is_used(0) and not slots.is_used(2), "the others stay empty")
	slots.open(1).record_run("The Crypt", 3, true)
	var summary: SaveSlotSummary = slots.summary(1)
	check(summary.used, "its summary says used")
	check_equal([summary.slot, summary.runs, summary.wins, summary.best_rooms, summary.best_place], [1, 1, 1, 3, "The Crypt"], "with its stats")
	check(slots.delete(1), "deleted")
	check(not slots.is_used(1) and not slots.summary(1).used, "it is empty again")
	check(slots.delete(1), "deleting an empty slot leaves it empty")


func test_creating_a_used_slot_starts_it_again() -> void:
	slots.create(0).set_flag(&"intro_seen")
	check(slots.open(0).has_flag(&"intro_seen"), "the save holds the flag")
	slots.create(0)
	check(not slots.open(0).has_flag(&"intro_seen"), "a new game on it starts fresh")


func test_settings_are_shared_by_every_slot() -> void:
	SettingsFile.new(SETTINGS_PATH).set_setting(&"screen_shake", false)
	slots.create(0)
	slots.create(2)
	check_equal(SettingsFile.new(SETTINGS_PATH).get_setting(&"screen_shake", true), false, "the setting is the machine's")
	for slot: int in [0, 2]:
		var text: String = FileAccess.get_file_as_string(slots.path_of(slot))
		check(not text.contains("screen_shake") and not text.contains("[settings]"), "slot %d holds no settings" % slot)


func test_the_old_saves_settings_are_taken_in_once_and_its_progress_is_not() -> void:
	var old: ConfigFile = ConfigFile.new()
	old.set_value("settings", "music_volume", 40)
	old.set_value("settings", "screen_flash", false)
	old.set_value("flags", "intro_seen", true)
	old.save(LEGACY_PATH)
	var settings: SettingsFile = SettingsFile.new(SETTINGS_PATH, LEGACY_PATH)
	check_equal(int(settings.get_setting(&"music_volume", 100)), 40, "the volume is carried over")
	check_equal(settings.get_setting(&"screen_flash", true), false, "and the effects")
	check(FileAccess.file_exists(SETTINGS_PATH), "into the settings file")
	check(not FileAccess.file_exists(LEGACY_PATH), "and the old save is removed")
	check(not FileAccess.get_file_as_string(SETTINGS_PATH).contains("intro_seen"), "its progress is not carried")
	settings.set_setting(&"music_volume", 70)
	old.set_value("settings", "music_volume", 10)
	old.save(LEGACY_PATH)
	check_equal(int(SettingsFile.new(SETTINGS_PATH, LEGACY_PATH).get_setting(&"music_volume", 100)), 70, "once there is a settings file, an old save is never read again")


func test_with_no_old_save_the_settings_start_empty() -> void:
	var settings: SettingsFile = SettingsFile.new(SETTINGS_PATH, LEGACY_PATH)
	check_equal(int(settings.get_setting(&"music_volume", 100)), 100, "nothing saved")
	check(not FileAccess.file_exists(SETTINGS_PATH), "and nothing written until a setting is")


func test_a_save_held_over_a_delete_does_not_bring_it_back() -> void:
	var held: SaveFile = slots.create(0)
	held.record_run("The Crypt", 4, true)
	slots.delete(0)
	held.set_flag(&"intro_seen")
	var again: SaveFile = slots.open(0)
	check_equal(again.runs(), 0, "the deleted save's runs stay gone")
	check_equal(again.best_rooms(), 0, "and its best")


func test_paths_outside_user_are_refused() -> void:
	var elsewhere: SaveSlots = SaveSlots.new("res://not_here_")
	check_equal(elsewhere.path_of(0), "", "no slot has a file")
	check(elsewhere.create(0) == null and not elsewhere.is_used(0), "none is made")
	var settings: SettingsFile = SettingsFile.new("res://not_here.cfg")
	check_equal(settings.path, "", "settings elsewhere are kept in memory only")
	check(not settings.set_setting(&"screen_shake", false), "and never written")
