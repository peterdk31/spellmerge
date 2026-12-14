class_name SettingsFile
extends RefCounted
## The machine's settings (save slots, the owner's request of 2026-12-04: "settings are shared by all
## saves"): the pause menu's choices (volumes, effects, the screen's switches, the performance caps)
## and `SimThreadSetting`, in one ConfigFile under `user://` (`path`, by default DEFAULT_PATH), apart
## from every save slot (`SaveFile` holds progress only). `get_setting(key, fallback)` and
## `set_setting(key, value)`, each written at once. A missing or unreadable file has no settings.
##
## **The old save** (LEGACY_PATH, `user://save.cfg`, which held the settings and the progress before
## the slots): the first time the settings file is opened at the default path and there is none yet,
## the old file's settings are copied into it, so nobody loses their volume or effects. Its progress
## is not carried over (the owner: "start fresh"), and once the settings are written the old file
## is removed.

const DEFAULT_PATH: String = "user://settings.cfg"
const LEGACY_PATH: String = "user://save.cfg"
const SECTION: String = "settings"

## Where the settings live; under `user://` only (AGENTS.md, hard rules). Empty: a path elsewhere
## was refused, the settings kept in memory only.
var path: String = DEFAULT_PATH

var _config: ConfigFile = null


## `at`: the file (a test's own; the game's is DEFAULT_PATH). `legacy`: the old save whose settings
## are taken in when `at` does not exist yet (empty: none; by default only for the game's own file).
func _init(at: String = DEFAULT_PATH, legacy: String = "") -> void:
	if at.begins_with("user://"):
		path = at
	else:
		push_warning("SettingsFile: '%s' is not under user://; the settings are kept in memory only." % at)
		path = ""
	if legacy == "" and path == DEFAULT_PATH:
		legacy = LEGACY_PATH
	_config = ConfigFile.new()
	_reload()
	if path != "" and legacy.begins_with("user://") and legacy != path:
		_take_in(legacy)


## The saved value of setting `key`, or `fallback` when it was never saved.
func get_setting(key: StringName, fallback: Variant) -> Variant:
	return _config.get_value(SECTION, String(key), fallback)


## True when setting `key` was saved.
func has_setting(key: StringName) -> bool:
	return _config.has_section_key(SECTION, String(key))


## Save `value` as setting `key` and write it. Returns false if it could not be written (it is
## still set for this session).
func set_setting(key: StringName, value: Variant) -> bool:
	_reload()
	_config.set_value(SECTION, String(key), value)
	return path != "" and _config.save(path) == OK


## With no settings file yet, the settings of the old save at `legacy` are copied in and written,
## and then the old file is removed (only once the copy is on disk).
func _take_in(legacy: String) -> void:
	if FileAccess.file_exists(path) or not FileAccess.file_exists(legacy):
		return
	var old: ConfigFile = ConfigFile.new()
	if old.load(legacy) != OK:
		return
	if old.has_section(SECTION):
		for key: String in old.get_section_keys(SECTION):
			_config.set_value(SECTION, key, old.get_value(SECTION, key))
	if _config.save(path) == OK:
		DirAccess.remove_absolute(legacy)


## Read the file again, so a write keeps what another `SettingsFile` on the same path saved since. A
## missing or broken file changes nothing.
func _reload() -> void:
	var fresh: ConfigFile = ConfigFile.new()
	if path != "" and fresh.load(path) == OK:
		_config = fresh
	elif _config == null:
		_config = fresh
