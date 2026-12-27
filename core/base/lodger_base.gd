class_name LodgerBase
extends Resource
## Somebody small who lives in a thing of a room (docs/milestones/wizards-castle.md, "Who lives in the cup"; the owner,
## 2026-12-26: "A small character", "A different one each time"): a thing the wizard threw away, living in the big teacup
## of one of the castle's halls. **One folder is one lodger** (`content/lodgers/<id>/`: this resource, its art, its voice
## and `assets.json`); nothing else names it. What every lodger does alike is written once: where one lives and whom it
## gives to in Flow (`CupLodger`), its gift in Rewards, how it peeks, ducks, climbs out and talks in Feel
## (`lodger_show.gd`).
##
## Pure data with pure questions: it knows no area and no event.

## The registry folder of the lodgers.
const FOLDER: StringName = &"lodgers"
## The role of a prop one may live in (`PropBase.role`).
const HOME_ROLE: StringName = &"lodging"
## What the id of a lodger's gift starts with; the rest is the lodger's (`gift_id`).
const GIFT: String = "gift_"
## The fewest lines of each kind, so nobody hears the same ones in a few runs.
const FEWEST_GREETINGS: int = 5
const FEWEST_TALK: int = 8
const FEWEST_OTHERS: int = 3

## Its id: its folder's name.
@export var id: StringName = &""
## Its name for people.
@export var shown_name: String = ""
@export_group("Look")
## Its body, upright, its foot at the picture's bottom middle, at 2x detail; what hangs on it; and where on its body's
## picture its eyes are (art pixels, the middle between them), half the way between them, and their size.
@export var body: Texture2D = null
@export var parts: Array[LodgerPart] = []
@export var face: Vector2 = Vector2.ZERO
@export var eyes_apart: float = 7.0
@export var eye_size: Vector2 = Vector2(5.2, 6.6)
## Its brows' colour, and how cross they are (-1 worried to 1 cross).
@export var brows: Color = Color.WHITE
@export_range(-1.0, 1.0) var temper: float = 0.0
## Where on its body's picture smoke rises from, and its colour (clear: none does).
@export var smokes_at: Vector2 = Vector2.ZERO
@export var smoke: Color = Color(1, 1, 1, 0)
## How much it sways, how fast, and how quick it is to move (1: as most).
@export_range(0.0, 3.0) var sways: float = 1.0
@export_range(0.2, 3.0) var sway_speed: float = 1.0
@export_range(0.3, 3.0) var quick: float = 1.0
@export_group("Voice")
## The sound of a line said, and of itself against the china as it climbs or ducks (its folder's `sounds/`).
@export var voice: StringName = &""
@export var clink: StringName = &""
@export_group("What it says")
## As somebody first comes near; while they stay; as it gives; as they go. Each a line of at most
## `StoryValidator.MAX_SPEECH_CHARS`.
@export var greeting: Array[String] = []
@export var talk: Array[String] = []
@export var giving: Array[String] = []
@export var parting: Array[String] = []
## Said once in about one castle of three: a word about who waits upstairs.
@export var hint: Array[String] = []
@export_group("What it gives")
## What each player picks from, rolled for each: a reward table of its own, its id `gift_id()`.
@export var gift: RewardTable = null


## Its name, or its id's.
func named() -> String:
	return shown_name if shown_name != "" else String(id).capitalize()


## The id its gift's table has.
func gift_id() -> StringName:
	return StringName(GIFT + String(id))


## Whether `table` is the id of a lodger's gift.
static func is_gift(table: StringName) -> bool:
	return String(table).begins_with(GIFT)


## The gift's table named `table` among the lodgers of `registry` (anything that answers `get_resource`; null: none).
static func gift_of(registry: Object, table: StringName) -> RewardTable:
	if registry == null or not is_gift(table):
		return null
	var lodger := registry.call(&"get_resource", FOLDER, StringName(String(table).trim_prefix(GIFT))) as LodgerBase
	return lodger.gift if lodger != null else null


## The ids of every lodger of `registry` (anything that answers `get_all`), in order.
static func ids_of(registry: Object) -> Array[StringName]:
	var found: Array[StringName] = []
	if registry == null:
		return found
	for resource: Resource in registry.call(&"get_all", FOLDER):
		var lodger := resource as LodgerBase
		if lodger != null and lodger.id != &"":
			found.append(lodger.id)
	found.sort_custom(func(a: StringName, b: StringName) -> bool: return String(a) < String(b))
	return found


## What is wrong with it, one line each (empty when nothing is).
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var what: String = String(id) if id != &"" else resource_path
	if id == &"":
		found.append("%s: a lodger with no id: set `id` to its folder's name." % resource_path)
	if body == null:
		found.append("%s: no picture (`body`)." % what)
	elif not Rect2(Vector2.ZERO, body.get_size()).has_point(face):
		found.append("%s: its face is outside its picture." % what)
	for part: LodgerPart in parts:
		found.append_array(part.problems(what) if part != null else PackedStringArray(["%s: an empty part." % what]))
	if voice == &"" or clink == &"":
		found.append("%s: name its sounds (`voice`, `clink`)." % what)
	_check_lines(found, what, "greeting", greeting, FEWEST_GREETINGS)
	_check_lines(found, what, "talk", talk, FEWEST_TALK)
	_check_lines(found, what, "giving", giving, FEWEST_OTHERS)
	_check_lines(found, what, "parting", parting, FEWEST_OTHERS)
	_check_lines(found, what, "hint", hint, FEWEST_OTHERS)
	if gift == null:
		found.append("%s: gives nothing (`gift`)." % what)
	else:
		if gift.id != gift_id():
			found.append("%s: its gift's id is '%s'; it must be '%s'." % [what, gift.id, gift_id()])
		found.append_array(gift.problems())
	return found


static func _check_lines(found: PackedStringArray, what: String, field: String, lines: Array[String], fewest: int) -> void:
	if lines.size() < fewest:
		found.append("%s: %d `%s` lines; at least %d." % [what, lines.size(), field, fewest])
	for at in lines.size():
		if lines.find(lines[at]) != at:
			found.append("%s: it says '%s' twice in `%s`." % [what, lines[at], field])
		for problem: Dictionary in StoryValidator.check_line(what, "%s[%d]" % [field, at], lines[at], StoryValidator.MAX_SPEECH_CHARS):
			found.append(StoryValidator.format(problem))
