extends Node
## The content registry (autoload `Registry`): finds content by folder and id,
## and sounds by id. It scans once at start, so adding content never means
## editing a list.
##
## Only this folder loads from a computed path (this script, and `GameFiles`, which loads a
## file by its number). Everyone else
## writes `load("res://...")` or `preload(...)` with a literal path.
##
##     var bolt := Registry.get_resource(&"spells", &"bolt") as CarrierCard
##     var sound: AudioStream = Registry.get_sound(&"fire_cast")
##     if sound != null:
##         ...  # plays nothing on null, so a missing sound is silent
##
## A "folder" is a direct child of the content root (`spells`, `enemies`,
## `rooms`, ...). Every `.tres` below it, at any depth, that has an `id` is
## registered under that id; a `.tres` without one (a sub-resource of an item)
## is skipped. The first file found wins a duplicate id (files are read in
## sorted path order) and a warning names both.
##
## Every build sees all of it: there is no demo subset (owner, 2026-11-05).
##
## A scan lists the files and loads none: a folder's files are loaded, all at once, the first time
## the folder is asked for (`get_resource`, `get_ids`, `get_all`, `add`, `remove`; `get_folders`
## loads every folder, since a folder is listed only when one of its files has an id). What a folder
## gives is the same either way, but the menu's start no longer waits for content it does not show,
## such as the rooms' scenes with their art (#972). Once the menu has been up for `WARM_AFTER_FRAMES`
## frames, the folders nobody asked for yet are loaded a few milliseconds a frame (`warm_step`; a big
## file can take longer than that alone), so none is first asked for in play. Nothing the simulation
## reads depends on when a folder loads, since content resources are never changed in place (a rule:
## shared, read only). The saving is a release build's (the web's): a debug build's validators, below,
## ask for most folders at the start.
##
## In a debug build the registry runs the spell validator at start (`validate_spells()`), and the
## runs' (`validate_runs()`) and the items' (`validate_items()`: each item's use),
## and pushes one warning per problem, so broken spell, run or item content shows up on the first run.
##
## Sounds (docs/milestones/sound.md, section 3) are `.ogg` files and `.tres` files (an
## `AudioStreamRandomizer` of a sound's baked variants: `<id>.tres` naming `variants/1.ogg` ...)
## anywhere under the audio root, and under any `sounds/` folder of a content item (a single item's
## sound lives in its own folder, `content/<...>/sounds/<id>/`); the id is the file name without
## extension. Nothing under a `variants/` folder is an id of its own. The content scan of `.tres`
## files skips `sounds/` folders, so a sound loads only when it is first asked for. An `.ogg` and a
## `.tres` of one id, or two files of one id anywhere, is a warning naming both (the audio root's
## first, then the content's, each in path order: the first is kept), listed by `sound_clashes()`, which a test fails on for the game's files. An
## unknown id returns `null`, never an error.

const DEFAULT_CONTENT_ROOT: String = "res://content"
const DEFAULT_AUDIO_ROOT: String = "res://audio"
## How long a frame may spend loading content nobody asked for yet (`warm_step`), in microseconds,
## and how many frames after the start it begins, so the menu's first frames are its own.
const WARM_USEC_PER_FRAME: int = 4000
const WARM_AFTER_FRAMES: int = 30

## The content root of the last scan, and the duplicate ids it found by folder (folder ->
## PackedStringArray, one line each naming both files), for the validators (spells, meta).
var _content_root: String = DEFAULT_CONTENT_ROOT
var _duplicates: Dictionary = {}
## folder -> { id -> Resource }, for each folder loaded so far (`_load_folder`)
var _resources: Dictionary = {}
## folder -> PackedStringArray of its `.tres` files, in sorted path order, for each folder the last
## scan found and nothing has asked for yet
var _unloaded: Dictionary = {}
## Every folder of the last scan, in scan order, and the index in it of the folder `warm_step` is
## loading (every folder before it is loaded).
var _order: Array[StringName] = []
var _order_at: int = 0
## The files of that folder that `warm_step` has loaded so far, held so they stay in the resource
## cache until the folder is registered.
var _warmed: Array[Resource] = []
## Frames to wait before warming (`WARM_AFTER_FRAMES`).
var _warm_wait: int = WARM_AFTER_FRAMES
## folder -> sorted Array[StringName] of every id
var _ids: Dictionary = {}
## sound id -> path
var _sound_paths: Dictionary = {}
## sound id -> AudioStream already loaded
var _sounds: Dictionary = {}
## One line for each sound id found twice (`sound_clashes`).
var _sound_clashes: PackedStringArray = PackedStringArray()
## path -> the parsed data of a content item's JSON file (`get_data`).
var _data: Dictionary = {}
## A plain name: what an id or a data file's name may be (`get_data`).
var _plain: RegEx = RegEx.create_from_string("^[a-z0-9_]+$")
## The templates' shapes by biome (`piece_shapes`), kept until the content changes.
var _piece_shapes: Dictionary = {}
## Each template's shape by its id, once read (`shape_of`).
var _shapes: Dictionary = {}
## Every combo of the cards' combo files (`combos`), read the first time asked, until the next scan.
var _combos: Array[ComboRecipe] = []
var _combos_read: bool = false

## Where the cards' combo files are (meta progression MP12b, `combos`): a `.json` in a folder of this
## name, at any depth below the spells' content folder.
const SPELLS_FOLDER: StringName = &"spells"
const COMBOS_FOLDER: String = "combos"

## The meta content's folder (hub entries and deeds, `content/meta/`) and the folk's, whose ids share
## its namespace and whose `place`s are the hub's places beside the first island's (`validate_meta`).
const META_FOLDER: StringName = &"meta"
const META_FOLK_FOLDER: StringName = &"folk"

## The folder a content item keeps its sounds in, and a sound's folder of baked variants: never ids.
const SOUNDS_FOLDER: String = "sounds"
const VARIANTS_FOLDER: String = "variants"
## What a sound file may be.
const SOUND_EXTENSIONS: PackedStringArray = ["ogg", "tres"]


## The files a scan finds: each content folder's `.tres`, in folder order, and every sound's.
class Listing:
	extends RefCounted
	var folders: Dictionary[StringName, PackedStringArray] = {}
	var sounds: PackedStringArray = PackedStringArray()



## True once this process has checked the content (`_ready`). The files do not change while it runs,
## so a game made again in the same process (tests/support/fresh_game.gd: every test file starts on
## one) does not check them again: the content checks were most of a fresh game's start, and of the unit
## suite's time (the owner, 2026-11-30).
static var _content_checked: bool = false
## The game's own folders' files, once walked (`_listing`).
static var _game_listing: Listing = null


func _ready() -> void:
	scan()
	if OS.is_debug_build() and not _content_checked:
		_content_checked = true
		warn_spell_problems()
		warn_story_problems()
		warn_run_problems()
		warn_item_problems()
		warn_meta_problems()


func _process(_delta: float) -> void:
	if _warm_wait > 0:
		_warm_wait -= 1
		return
	if warm_step(WARM_USEC_PER_FRAME):
		set_process(false)


## Loads content no one has asked for yet, file by file in folder order, until `budget_usec` has
## passed (at least one file a call), and registers each folder whose files are all loaded. True
## when every folder is loaded. Only when a folder loads changes: what each gives is the same.
func warm_step(budget_usec: int) -> bool:
	var start: int = Time.get_ticks_usec()
	while _order_at < _order.size():
		var folder: StringName = _order[_order_at]
		if not _unloaded.has(folder):
			_order_at += 1
			_warmed.clear()
			continue
		var paths: PackedStringArray = _unloaded[folder]
		if _warmed.size() >= paths.size():
			_load_folder(folder)
			continue
		_warmed.append(ResourceLoader.load(paths[_warmed.size()]))
		if Time.get_ticks_usec() - start >= budget_usec:
			break
	return _unloaded.is_empty()


## Reads the content and audio folders again. The roots can be changed so
## tests can scan a fixture folder; `sound_extensions` is for tests as well.
func scan(content_root: String = DEFAULT_CONTENT_ROOT, audio_root: String = DEFAULT_AUDIO_ROOT, sound_extensions: PackedStringArray = SOUND_EXTENSIONS) -> void:
	_content_root = content_root
	_duplicates.clear()
	_resources.clear()
	_unloaded.clear()
	_order.clear()
	_order_at = 0
	_warmed.clear()
	_piece_shapes.clear()
	_shapes.clear()
	_combos.clear()
	_combos_read = false
	_ids.clear()
	_sound_paths.clear()
	_sounds.clear()
	_sound_clashes.clear()
	_data.clear()
	var listing: Listing = _listing(content_root, audio_root, sound_extensions)
	for folder: StringName in listing.folders:
		_order.append(folder)
		_unloaded[folder] = listing.folders[folder].duplicate()
	for path: String in listing.sounds:
		var sound_id: StringName = StringName(path.get_file().get_basename())
		if _sound_paths.has(sound_id):
			push_warning("Registry: duplicate sound '%s' in %s (kept %s)" % [sound_id, path, _sound_paths[sound_id]])
			_sound_clashes.append("'%s' in %s and %s" % [sound_id, _sound_paths[sound_id], path])
			continue
		_sound_paths[sound_id] = path
	set_process(not _unloaded.is_empty())


## The files of the two roots. The game's own (the default roots) are walked once a process: `res://`
## does not change while the game runs, and the walk (29 ms) was most of a test world's making. Any other
## folder, and every one in the editor, where files come and go, is walked at each scan.
static func _listing(content_root: String, audio_root: String, sound_extensions: PackedStringArray) -> Listing:
	var kept: bool = content_root == DEFAULT_CONTENT_ROOT and audio_root == DEFAULT_AUDIO_ROOT \
			and sound_extensions == SOUND_EXTENSIONS and not Engine.is_editor_hint()
	if not kept:
		return _list(content_root, audio_root, sound_extensions)
	if _game_listing == null:
		_game_listing = _list(content_root, audio_root, sound_extensions)
	return _game_listing


static func _list(content_root: String, audio_root: String, sound_extensions: PackedStringArray) -> Listing:
	var listing := Listing.new()
	var content_sounds: PackedStringArray = PackedStringArray()
	for folder_name: String in _list_dir(content_root, true):
		var tres: PackedStringArray = PackedStringArray()
		var seek: bool = folder_name != VARIANTS_FOLDER
		_walk_content(content_root.path_join(folder_name), sound_extensions, true, seek, seek and folder_name == SOUNDS_FOLDER, tres, content_sounds)
		tres.sort()
		listing.folders[StringName(folder_name)] = tres
	_collect_sounds(audio_root, sound_extensions, true, listing.sounds)
	content_sounds.sort()
	listing.sounds.sort()
	listing.sounds.append_array(content_sounds)
	return listing


## The file of the sound `id` ("" for none).
func sound_path(id: StringName) -> String:
	return _sound_paths.get(id, "")


## Every sound id with a file, in id order (the sound room lists them, tests/sound_room).
func sound_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in _sound_paths:
		ids.append(id)
	ids.sort_custom(_name_less)
	return ids


## Every sound id found twice in the last scan, one line each naming both files (empty: none).
func sound_clashes() -> PackedStringArray:
	return _sound_clashes


## Every sound file below `root`: with `inside` (the audio root, or below a content item's
## `sounds/` folder) each file of one of `extensions`; never one below a `variants/` folder.
static func _collect_sounds(root: String, extensions: PackedStringArray, inside: bool, found: PackedStringArray) -> void:
	if inside:
		for file_name: String in _list_dir(root, false):
			if extensions.has(file_name.get_extension()):
				found.append(root.path_join(file_name))
	for sub: String in _list_dir(root, true):
		if sub == VARIANTS_FOLDER:
			continue
		_collect_sounds(root.path_join(sub), extensions, inside or sub == SOUNDS_FOLDER, found)


## One walk of a content folder for both lists the scan makes, each directory opened once (the
## scan's cost is the file system's): with `tres`, each `.tres` outside a `sounds/` folder
## (what `_find_files(root, ["tres"], SOUNDS_FOLDER)` finds), and each sound file `_collect_sounds`
## finds below the content root (with `seek`, not below a `variants/` folder; with `inside`, also
## below a `sounds/` folder). Neither list is sorted here.
static func _walk_content(root: String, extensions: PackedStringArray, tres: bool, seek: bool, inside: bool, tres_found: PackedStringArray, sounds_found: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(root)
	if dir == null:
		return
	for file_name: String in _visible(dir.get_files(), true):
		var extension: String = file_name.get_extension()
		if tres and extension == "tres":
			tres_found.append(root.path_join(file_name))
		if inside and extensions.has(extension):
			sounds_found.append(root.path_join(file_name))
	for sub: String in _visible(dir.get_directories(), false):
		var sub_tres: bool = tres and sub != SOUNDS_FOLDER
		# Below `variants/` no sound is an id of its own, and `_collect_sounds` looks no further.
		var sub_seek: bool = seek and sub != VARIANTS_FOLDER
		if sub_tres or sub_seek:
			_walk_content(root.path_join(sub), extensions, sub_tres, sub_seek, sub_seek and (inside or sub == SOUNDS_FOLDER), tres_found, sounds_found)


## Every resource of the content folder `folder` (`cover`) under `content_root`, in id order, read
## there and then: for the editor, where the `Registry` autoload does not run (ground cover GC2, rule
## 7: the editor's cover preview finds the cover kinds by it), and for tools. The game asks the
## autoload (`get_all`), which read the same files the same way at its start.
static func scan_folder(folder: StringName, content_root: String = DEFAULT_CONTENT_ROOT) -> Array[Resource]:
	var found: Dictionary = _read_folder(content_root.path_join(String(folder)), [] as Array[String])
	var ids: Array[StringName] = []
	for id: StringName in found:
		ids.append(id)
	ids.sort_custom(_name_less)
	var result: Array[Resource] = []
	for id in ids:
		result.append(found[id] as Resource)
	return result


## The folder `folder` of the last scan loaded, if it is not yet (its files listed in `_unloaded`):
## each of its resources with an id is registered, as the scan once did at the start. Called by
## everything that reads a folder, before it reads it.
func _load_folder(folder: StringName) -> void:
	if not _unloaded.has(folder):
		return
	var warmed: bool = _order_at < _order.size() and _order[_order_at] == folder
	var paths: PackedStringArray = _unloaded[folder]
	_unloaded.erase(folder)
	var duplicates: Array[String] = []
	var found: Dictionary = _load_files(paths, duplicates)
	if warmed:
		_warmed.clear()  # after the load, which found them in the cache
	if not duplicates.is_empty():
		_duplicates[folder] = PackedStringArray(duplicates)
	if found.is_empty():
		return
	_resources[folder] = found
	var ids: Array[StringName] = []
	for id: StringName in found:
		ids.append(id)
	ids.sort_custom(_name_less)
	_ids[folder] = ids


## Every folder of the last scan loaded (`_load_folder`).
func _load_all_folders() -> void:
	for folder: StringName in _unloaded.keys():
		_load_folder(folder)


## Every `.tres` with an `id` below `folder_path`, by id (the first in sorted path order wins a
## duplicate, with a warning, and a line in `duplicates`).
static func _read_folder(folder_path: String, duplicates: Array[String]) -> Dictionary:
	return _load_files(_find_files(folder_path, PackedStringArray(["tres"]), SOUNDS_FOLDER), duplicates)


## Each of `paths` (`.tres` files, in sorted path order) that loads as a resource with an `id`, by
## id (the first wins a duplicate, with a warning, and a line in `duplicates`).
static func _load_files(paths: PackedStringArray, duplicates: Array[String]) -> Dictionary:
	var found: Dictionary = {}
	for path: String in paths:
		var res: Resource = ResourceLoader.load(path)
		if res == null or not ("id" in res):
			continue
		var id: StringName = res.get("id")
		if id == &"":
			continue
		if found.has(id):
			push_warning("Registry: duplicate id '%s' in %s (kept %s)" % [id, path, (found[id] as Resource).resource_path])
			duplicates.append("'%s' in %s, kept %s" % [id, path, (found[id] as Resource).resource_path])
			continue
		found[id] = res
	return found


## Pushes one warning per problem `validate_spells()` finds, and returns how many.
func warn_spell_problems() -> int:
	var problems: Array[Dictionary] = validate_spells()
	for problem: Dictionary in problems:
		push_warning("Registry: " + SpellValidator.format(problem))
	return problems.size()


## Pushes one warning per problem `validate_story()` finds, and returns how many.
func warn_story_problems() -> int:
	var problems: Array[Dictionary] = validate_story()
	for problem: Dictionary in problems:
		push_warning("Registry: " + StoryValidator.format(problem))
	return problems.size()


## Runs the spell validator on everything found under `spells`, on the
## reaction table `<content root>/spells/reactions.tres`, which is skipped when there is
## none, and on every staff found under `wizard` (`SpellValidator.check_staff`). Returns the problems as `SpellValidator` describes them; empty when all is well.
func validate_spells() -> Array[Dictionary]:
	_load_folder(&"spells")
	_load_folder(&"wizard")
	var spells: Array[Resource] = []
	var found: Dictionary = _resources.get(&"spells", {})
	for id: StringName in found:
		spells.append(found[id] as Resource)
	var reactions: ReactionTable = null
	var table_path: String = _content_root.path_join("spells/reactions.tres")
	if ResourceLoader.exists(table_path):
		reactions = ResourceLoader.load(table_path) as ReactionTable
	var problems: Array[Dictionary] = SpellValidator.check_all(spells, reactions, SpellValidator.load_manifest(), _duplicates.get(&"spells", PackedStringArray()))
	problems = SpellValidator.without_lists(problems, FileAccess.file_exists(SpellValidator.MANIFEST_PATH))
	var kinds: Dictionary = {}
	for card: Resource in spells:
		if card is SpellComponent:
			kinds[(card as SpellComponent).id] = (card as SpellComponent).kind()
	# The staffs (staffs A3) live under `wizard` with the other wizard content.
	for res: Resource in _resources.get(&"wizard", {}).values():
		if res is StaffBase:
			problems.append_array(SpellValidator.check_staff(res as StaffBase, kinds))
	return problems


## The problems with the game's words: each spell card's description (`SpellComponent.description`,
## `SpellValidator.check_descriptions`), each enemy's and boss's lore (`EnemyBase.lore`,
## `StoryValidator.check_lore`; a missing one only warns) and what a boss says in its intro
## (`BossIntro.lines`, `StoryValidator.check_speech`; its `title`, `check_line`).
func validate_story() -> Array[Dictionary]:
	var cards: Array[SpellComponent] = []
	for res: Resource in get_all(&"spells"):
		if res is SpellComponent:
			cards.append(res as SpellComponent)
	var problems: Array[Dictionary] = SpellValidator.check_descriptions(cards)
	for folder: StringName in EnemyBase.FOLDERS:
		for res: Resource in get_all(folder):
			if res is EnemyBase:
				var enemy := res as EnemyBase
				problems.append_array(StoryValidator.check_lore(enemy.resource_path, enemy.lore, enemy.boss))
				if enemy.boss_intro != null:
					problems.append_array(StoryValidator.check_speech(enemy.resource_path, enemy.boss_intro.lines))
					if enemy.boss_intro.title != "":
						problems.append_array(StoryValidator.check_line(enemy.resource_path, "boss_intro.title", enemy.boss_intro.title, StoryValidator.MAX_SPEECH_CHARS))
	# What a guide says (hub awakening HA-N): a prop of the role `guide`, or any naming lines.
	for res: Resource in get_all(&"props"):
		var prop := res as PropBase
		if prop != null and (prop.role == PropBase.ROLE_GUIDE or prop.lines != null):
			var file: String = prop.lines.resource_path if prop.lines != null else prop.resource_path
			problems.append_array(StoryValidator.check_guide(file, prop.lines))
	return problems


## What a run can be made of (run generation RG1, `RunContent`): the room kinds (`room_kinds`), the
## rooms and the enemies and bosses (`EnemyBase.FOLDERS`) found in the last scan.
func run_content() -> RunContent:
	var enemies: Array[Resource] = []
	for folder: StringName in EnemyBase.FOLDERS:
		enemies.append_array(get_all(folder))
	return RunContent.gather(get_all(&"room_kinds"), get_all(&"rooms"), enemies, get_all(&"rewards"), get_all(ItemKinds.content_of(ItemKinds.CARD)[0]))


## The core set (meta progression, docs/milestones/meta-progression.md, "The pool filter"): the ids
## of every card, relic and sigil with no blueprint rule, unlocked on every save, in id order. Derived
## from the content's own rules (`ContentPool.core_of`), never a list: for tools and tests, never a roll (which reads the run's pool).
func core_set() -> Array[StringName]:
	return ContentPool.core_of(self)


## The shapes of biome `biome`'s templates as a biome's map lays them (connected biomes CB5:
## `PieceShape.of_room`, unmirrored), by id, in id order: what `BiomeGenerator` and
## `MapRules.biome_problems` read with `run_content()`. Each template with a scene is built once
## here, so ask once a run, never a frame.
func piece_shapes(biome: StringName) -> Dictionary:
	if _piece_shapes.has(biome):
		return _piece_shapes[biome]
	var found: Dictionary = {}
	for item: Resource in get_all(&"rooms"):
		var room := item as RoomBase
		if room == null or room.biome != biome or room.scene == null:
			continue
		var shape: PieceShape = shape_of(room)
		if shape != null:
			found[room.id] = shape
	_piece_shapes[biome] = found
	return found


## The shape of `room`, a template of the registry's (`PieceShape.of_room`, unmirrored), its scene built
## once a session; null without one.
func shape_of(room: RoomBase) -> PieceShape:
	if not _shapes.has(room.id):
		_shapes[room.id] = PieceShape.of_room(room)
	return _shapes[room.id] as PieceShape


## The templates `definition`'s maps may be made of whose shapes are not read yet, in id order (what the
## loading screen reads: core/loading/shapes_task.gd).
func rooms_unread(definition: RunDefinition) -> Array[RoomBase]:
	var found: Array[RoomBase] = []
	if definition == null:
		return found
	var biomes: Array[StringName] = definition.rooms_biomes()
	for item: Resource in get_all(&"rooms"):
		var room := item as RoomBase
		if room != null and room.scene != null and biomes.has(room.biome) and not _shapes.has(room.id):
			found.append(room)
	return found


## What keeps a map of the run `run_id` from being made from the content there is, one line each
## (empty when nothing does): no run of that id under `runs`, or its definition's problems
## (`RunDefinition.biome_problems` on `run_content()` and its `run_shapes`, as the
## generator checks them). Asked before a run's start frees anything (Flow). The templates' shapes
## can still leave a seed's map no room (gameplay/run/biome_generator.gd), which only the run's seed
## tells.
func run_problems(run_id: StringName) -> PackedStringArray:
	var definition := get_resource(&"runs", run_id) as RunDefinition
	if definition == null:
		return PackedStringArray(["No run '%s' in the registry." % run_id])
	return definition.biome_problems(run_content(), run_shapes(definition))


## The shapes of the templates `definition`'s maps may be made of (`piece_shapes` of every biome of
## `RunDefinition.rooms_biomes`: its biomes', their pockets' and those they borrow rooms from; empty
## with no biome).
func run_shapes(definition: RunDefinition) -> Dictionary:
	var found: Dictionary = {}
	if definition != null:
		for biome: StringName in definition.rooms_biomes():
			found.merge(piece_shapes(biome))
	return found


## The problems with the runs (`runs`: each `RunDefinition.biome_problems` on `run_content()` and
## its `run_shapes`, and its `last_foe_idle`), each room
## kind's (`RoomKind.problems`), each room's as a run's template (`RoomBase.template_problems`) and
## more save flags named by the runs' rule changes than a run's start carries, one line each; empty when every run can be made from the content there is.
func validate_runs() -> PackedStringArray:
	var content: RunContent = run_content()
	var found := PackedStringArray()
	for kind: StringName in content.kind_ids():
		found.append_array(content.kind(kind).problems())
	var known: Array[StringName] = content.kind_ids()
	for room: RoomBase in content.rooms:
		found.append_array(room.template_problems(known))
	var flags: Array[StringName] = []
	for res: Resource in get_all(&"runs"):
		if res is RunDefinition:
			found.append_array((res as RunDefinition).biome_problems(content, run_shapes(res as RunDefinition)))
			found.append_array((res as RunDefinition).last_foe_idle())
			for flag: StringName in (res as RunDefinition).flags():
				if not flags.has(flag):
					flags.append(flag)
	# A run's start carries the save flags every run's changes name (run generation RG6).
	if flags.size() > RunUnlocks.MAX_FLAGS:
		found.append("The runs' rule changes name %d save flags, more than the %d a run's start carries (RunUnlocks.MAX_FLAGS)." % [flags.size(), RunUnlocks.MAX_FLAGS])
	return found


## The problems with the items (`ItemContent.problems`, the potions, coins, keys, rerolls and
## relics, each kind's folders by `ItemKinds`): its use is checked (`ItemUse.problems`: it does
## something, its cooldown is 0 or more), named with its fix. Empty when all is well.
func validate_items() -> PackedStringArray:
	var found := PackedStringArray()
	var cards: Dictionary = {}
	for kind: StringName in ItemKinds.kinds():
		for folder: StringName in ItemKinds.content_of(kind):
			for res: Resource in get_all(folder):
				if res is ItemContent and ItemKinds.is_content(kind, res):
					found.append_array((res as ItemContent).problems())
				if res is RelicBase or res is SigilBase:
					# A relic's grafts name spell cards (run loop RL7a), and a sigil's, by id and kind.
					if cards.is_empty():
						for card: Resource in get_all(&"spells"):
							if card is SpellComponent:
								cards[(card as SpellComponent).id] = (card as SpellComponent).kind()
					found.append_array((res as RelicBase).graft_problems(cards) if res is RelicBase else (res as SigilBase).graft_problems(cards))
	found.append_array(validate_enemy_relics())
	found.append_array(validate_partners())
	return found


## The problems with the partners bosses name (`EnemyBase.partners`): each is a foe or a body in a boss's
## folder with a scene, no boss itself, with no partners and no coins of its own (the boss's pay for all).
func validate_partners() -> PackedStringArray:
	var found := PackedStringArray()
	for res: Resource in get_all(&"bosses"):
		var lead := res as EnemyBase
		if lead == null:
			continue
		for id: StringName in lead.partners:
			var partner: EnemyBase = null
			for folder: StringName in EnemyBase.FOLDERS:
				if partner == null:
					partner = get_resource(folder, id) as EnemyBase
			if partner == null or partner.scene == null:
				found.append("%s: its partner '%s' is no foe with a scene." % [lead.id, id])
			elif partner.boss or not partner.partners.is_empty() or partner.coins > 0:
				found.append("%s: its partner '%s' is no boss, with no partners and no coins of its own." % [lead.id, id])
	return found


## The problems with the relics the enemies and bosses wear (`EnemyBase.relic_problems`).
func validate_enemy_relics() -> PackedStringArray:
	var found := PackedStringArray()
	var known: Dictionary[StringName, RelicBase] = {}
	for folder: StringName in EnemyBase.FOLDERS:
		for res: Resource in get_all(folder):
			var enemy := res as EnemyBase
			if enemy == null or (enemy.relics.is_empty() and enemy.relic_drops.is_empty()):
				continue
			if known.is_empty():
				for relic: Resource in get_all(&"relics"):
					if relic is RelicBase:
						known[(relic as RelicBase).id] = relic as RelicBase
			found.append_array(enemy.relic_problems(known))
	return found


## The problems with the meta content (docs/milestones/meta-progression.md, MP2; `MetaValidator`):
## each entry and deed under `meta` (`MetaEntry`, `DeedRule`), their places known (the first
## island's and each folk's `place`, under `folk`), the deeds and needs they name there, no cycle of
## needs, one namespace of meta ids (`meta` and `folk`), no id found twice under `meta`, and the
## blueprint rule of every card and item (`ItemKinds`' folders). Empty when all is well.
func validate_meta() -> PackedStringArray:
	var places: Array[StringName] = MetaEntry.FIRST_ISLAND_PLACES.duplicate()
	var others: Array[StringName] = []
	for res: Resource in get_all(META_FOLK_FOLDER):
		others.append(res.get("id"))
		var place: StringName = res.get("place") if "place" in res else &""
		if place != &"" and not places.has(place):
			places.append(place)
	var holders: Array[Resource] = []
	var folders: Array[StringName] = []
	for kind: StringName in ItemKinds.kinds():
		for folder: StringName in ItemKinds.content_of(kind):
			if not folders.has(folder):
				folders.append(folder)
				holders.append_array(get_all(folder))
	var found: PackedStringArray = MetaValidator.problems(get_all(META_FOLDER), others, places, holders)
	for line: String in _duplicates.get(META_FOLDER, PackedStringArray()):
		found.append("The meta id %s: meta ids are unique, rename one." % line)
	return found


## Pushes one warning per problem `validate_meta()` finds, and returns how many.
func warn_meta_problems() -> int:
	var problems: PackedStringArray = validate_meta()
	for line: String in problems:
		push_warning("Registry: " + line)
	return problems.size()


## Pushes one warning per problem `validate_items()` finds, and returns how many.
func warn_item_problems() -> int:
	var problems: PackedStringArray = validate_items()
	for line: String in problems:
		push_warning("Registry: " + line)
	return problems.size()


## Pushes one warning per problem `validate_runs()` finds, and returns how many.
func warn_run_problems() -> int:
	var problems: PackedStringArray = validate_runs()
	for line: String in problems:
		push_warning("Registry: " + line)
	return problems.size()


## The resource with this id in this folder, or `null` when there is none.
func get_resource(folder: StringName, id: StringName) -> Resource:
	_load_folder(folder)
	var found: Dictionary = _resources.get(folder, {})
	return found.get(id) as Resource


## **Art loaded by path, on demand** (the near-only ground art, 2026-12-14; gameplay/feel/ground/
## ground_art.gd): a room's ground scene names its 2x floor, glow, rock face and walls' art by path
## (`res://art/...png`), so loading the rooms does not load every template's art (885 MB of video
## memory in a run). This is the one place such a path is loaded (AGENTS.md: dynamic loading is the
## registry's). `art_request` starts a load on the loader's threads where art loads on threads
## (`art_threads`), `art_status` says how it stands, and `art_load` hands it over, waiting for a load under way or loading it at once
## when none was asked for (`art_waited` counts those: a wait on the game's thread). The registry
## keeps none of it: whoever takes it holds it, and it goes when nobody does. Art imported as a texture
## is on the graphics card once loaded; art imported as an image (the grounds' 2x floors and rock faces,
## `importer="image"`) is not, so its taker sends it there when and in what parts it likes. `art_take`
## is `art_load` with an image made a texture at once.
enum ArtStatus { NONE, LOADING, LOADED, FAILED }

## How many `art_take` calls waited on the game's thread for art not loaded yet (a test's and the
## benchmarks' count of hitches).
var art_waited: int = 0
## Whether `art_request` loads on the loader's threads: this machine's `art_on_threads`. A headless
## test sets it for one load it takes at once (the game's thread waits meanwhile, so nothing races).
var art_threads: bool = art_on_threads()


## Whether art loads on the loader's threads here (`art_request`): where the build has threads
## (`OS.has_feature("threads")`, never the core count: the web reports 2) and the game draws. Never
## headless (the tests, the daily build's runs): there Godot's stand-in renderer keeps its textures
## in a table that is not thread-safe (servers/rendering/dummy/storage/texture_storage.h, a
## `RID_PtrOwner`; the Vulkan and OpenGL renderers' tables are thread-safe ones), so a texture a loader's thread made
## while the game's thread made one could lose either ("Parameter "t" is null", textures leaked at
## exit: the bot tests failed by the runner's ERROR rule, 2026-12-19). Its textures hold no pixels a
## frame could wait for, so loading them on the game's thread costs nothing there.
static func art_on_threads() -> bool:
	return art_on_threads_for(OS.has_feature("threads"), DisplayServer.get_name())


## `art_on_threads` for a build with threads or not, drawing with the display server `display`.
static func art_on_threads_for(threads: bool, display: String) -> bool:
	return threads and display != "headless"


## Whether `path` is art this may load: a PNG under `res://art/` or `res://content/`, one plain path.
static func is_art_path(path: String) -> bool:
	return (path.begins_with("res://art/") or path.begins_with("res://content/")) and path.ends_with(".png") and not path.contains("..")


## The art at `path` for a scene open in the editor, which has no registry (`NearPicture`).
static func art_in_editor(path: String) -> Texture2D:
	return ResourceLoader.load(path) as Texture2D if Engine.is_editor_hint() and is_art_path(path) else null


## Starts loading the art at `path` on the loader's threads (where art loads on none, `art_threads`,
## nothing: `art_take` loads it). False for a path that is no art.
func art_request(path: String) -> bool:
	if not is_art_path(path):
		return false
	if not art_threads:
		return true
	if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		return ResourceLoader.load_threaded_request(path) == OK
	return true


## How the load of `path` stands (`ArtStatus`). Loaded once it is held anywhere already.
func art_status(path: String) -> ArtStatus:
	if not is_art_path(path):
		return ArtStatus.FAILED
	# A request under way first (it must be taken, `art_take`, or it holds its texture for good).
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return ArtStatus.LOADING
		ResourceLoader.THREAD_LOAD_LOADED:
			return ArtStatus.LOADED
		ResourceLoader.THREAD_LOAD_FAILED:
			return ArtStatus.FAILED
	return ArtStatus.LOADED if ResourceLoader.has_cached(path) else ArtStatus.NONE


## The art at `path` as a texture (`art_load`'s; an image made one, marked at its detail).
func art_take(path: String) -> Texture2D:
	var art: Resource = art_load(path)
	if art is Image:
		return ArtDetail.mark(ImageTexture.create_from_image(art as Image), ArtDetail.DETAIL if path.get_basename().ends_with(ArtDetail.SUFFIX_2X) else 1)
	return art as Texture2D


## The art at `path`, a Texture2D or an Image as it was imported (null for no art, or one that does not
## load): a load under way is waited for and one never asked for is loaded now, both counted in
## `art_waited`.
func art_load(path: String) -> Resource:
	if not is_art_path(path):
		return null
	var status: int = ResourceLoader.load_threaded_get_status(path)
	if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_FAILED:
		# Taken, so the loader lets the request go (a failed one is null).
		return ResourceLoader.load_threaded_get(path)
	if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		art_waited += 1
		return ResourceLoader.load_threaded_get(path)
	if ResourceLoader.has_cached(path):
		return ResourceLoader.load(path)
	art_waited += 1
	return ResourceLoader.load(path)


## The data of a content item kept as JSON rather than a `.tres` (connected biomes CB4: an edge style,
## `content/edges/<id>/edge.json`; a ground material, `content/grounds/<id>/ground.json`): the file
## `file_name` in the folder `id` of `folder`, parsed, read once and kept. Empty, with a warning, when
## there is none, or for an id or file name that is not one plain name. Shared: read it, never change it.
func get_data(folder: StringName, id: StringName, file_name: String) -> Dictionary:
	if not _plain.search(String(id)) or not _plain.search(file_name.get_basename()) or file_name.get_extension() != "json":
		push_warning("Registry: '%s' / '%s' is not a content item's JSON file." % [id, file_name])
		return {}
	var path: String = _content_root.path_join(String(folder)).path_join(String(id)).path_join(file_name)
	if not _data.has(path):
		var found: JSON = ResourceLoader.load(path) as JSON if ResourceLoader.exists(path) else null
		if found == null or not (found.data is Dictionary):
			push_warning("Registry: no data at %s." % path)
			return {}
		_data[path] = found.data
	return _data[path]


## Every combo of the cards' combo files (meta progression MP12b; `content/spells/<kind>/<card>/combos/
## <id>.json`, each a card's test scenario), as `ComboRecipe`s, in file-name order: read the first time
## asked and kept until the next scan. A file that is no combo (no id, no cards) is left out with a
## warning. Shared: read them, never change them.
func combos() -> Array[ComboRecipe]:
	if not _combos_read:
		_combos_read = true
		var paths: Array[String] = []
		for path: String in _find_files(_content_root.path_join(String(SPELLS_FOLDER)), PackedStringArray(["json"]), SOUNDS_FOLDER):
			if path.get_base_dir().get_file() == COMBOS_FOLDER:
				paths.append(path)
		paths.sort_custom(func(a: String, b: String) -> bool: return a.get_file() < b.get_file())
		for path: String in paths:
			var file: JSON = ResourceLoader.load(path) as JSON
			var made: ComboRecipe = ComboRecipe.from_data(file.data) if file != null and file.data is Dictionary else null
			if made == null:
				push_warning("Registry: %s is no combo (no id, or no cards)." % path)
				continue
			_combos.append(made)
	return _combos.duplicate()


## Register `resource` under its `id` in `folder`, as a scan would have found it there (tests: a
## fixture beside the content, on a registry of their own). False, and nothing changes, when it has
## no id or the folder already holds that id.
func add(folder: StringName, resource: Resource) -> bool:
	var id: StringName = resource.get("id") if resource != null and "id" in resource else &""
	_load_folder(folder)
	var found: Dictionary = _resources.get(folder, {})
	if id == &"" or found.has(id):
		return false
	found[id] = resource
	_resources[folder] = found
	_piece_shapes.clear()
	_shapes.clear()
	var ids: Array[StringName] = get_ids(folder)
	ids.append(id)
	ids.sort_custom(_name_less)
	_ids[folder] = ids
	return true


## Take the resource of id `id` out of `folder` (tests: undo an `add` on the game's registry, so a
## fixture is not left for the next suite). False when the folder has no such id.
func remove(folder: StringName, id: StringName) -> bool:
	_load_folder(folder)
	var found: Dictionary = _resources.get(folder, {})
	if not found.has(id):
		return false
	found.erase(id)
	_piece_shapes.clear()
	_shapes.clear()
	var ids: Array[StringName] = get_ids(folder)
	ids.erase(id)
	_ids[folder] = ids
	return true


## Every id in the folder, sorted. Empty for an unknown folder.
func get_ids(folder: StringName) -> Array[StringName]:
	_load_folder(folder)
	var result: Array[StringName] = []
	result.assign(_ids.get(folder, []))
	return result


## Every resource in the folder, in id order: each through `get_resource`, so a registry that tells
## its own ids and resources (a test's) is read alike here.
func get_all(folder: StringName) -> Array[Resource]:
	var result: Array[Resource] = []
	for id: StringName in get_ids(folder):
		result.append(get_resource(folder, id))
	return result


## Folders that hold at least one resource, sorted.
func get_folders() -> Array[StringName]:
	_load_all_folders()
	var result: Array[StringName] = []
	for folder: StringName in _resources:
		result.append(folder)
	result.sort_custom(_name_less)
	return result


## StringName's own `<` compares addresses, not letters, so sort by the text.
static func _name_less(a: StringName, b: StringName) -> bool:
	return String(a) < String(b)


## The sound with this id, or `null` when there is none: no such file, or it
## does not load as a sound. Callers play nothing on `null`.
func get_sound(id: StringName) -> AudioStream:
	if _sounds.has(id):
		return _sounds[id] as AudioStream
	var path: String = _sound_paths.get(id, "")
	if path == "":
		return null
	var stream: AudioStream = ResourceLoader.load(path) as AudioStream
	_sounds[id] = stream  # a failed load is remembered too, so it is tried once
	return stream



## Names in one directory, sorted. Exported games list imported files with a
## `.remap` or `.import` suffix; it is removed, so the same name works in the
## editor and in an export.
static func _list_dir(path: String, directories: bool) -> PackedStringArray:
	var dir: DirAccess = DirAccess.open(path)
	if dir == null:
		return PackedStringArray()
	return _visible(dir.get_directories() if directories else dir.get_files(), not directories)


## `raw`'s names but the hidden ones, sorted and each once; with `files`, without an export's
## `.remap` or `.import` suffix.
static func _visible(raw: PackedStringArray, files: bool) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for entry: String in raw:
		if entry.begins_with("."):
			continue
		names.append(entry.trim_suffix(".remap").trim_suffix(".import") if files else entry)
	names.sort()
	var kept: PackedStringArray = PackedStringArray()
	for entry: String in names:
		if kept.is_empty() or kept[kept.size() - 1] != entry:
			kept.append(entry)
	return kept


## Every file with one of the extensions below `root`, in full-path sorted order.
## A folder named `skip` (a content item's `sounds/`) is not looked in.
static func _find_files(root: String, extensions: PackedStringArray, skip: String = "") -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	_collect_files(root, extensions, found, skip)
	found.sort()
	return found


static func _collect_files(root: String, extensions: PackedStringArray, found: PackedStringArray, skip: String = "") -> void:
	for file_name: String in _list_dir(root, false):
		if extensions.has(file_name.get_extension()):
			found.append(root.path_join(file_name))
	for sub: String in _list_dir(root, true):
		if skip != "" and sub == skip:
			continue
		_collect_files(root.path_join(sub), extensions, found, skip)
