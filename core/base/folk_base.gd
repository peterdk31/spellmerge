class_name FolkBase
extends Resource
## A hub folk (meta progression MP8, docs/milestones/meta-progression.md, "Hub folk and islets"; the
## owner, 2026-12-15: "Rescued hub folk: characters found in runs (a lost merchant, a smith) move into
## the hub, each opening a place on a new islet"): a living staff found caged in a run, who moves into
## the hub once freed and keeps a place there on its own islet. **One folder is one folk**
## (`content/folk/<id>/`: this resource, its look and `assets.json`); nothing else names it.
##
## - **Who it is:** `id` (its folder's name and its meta id), `shown_name` ("the Wright"), its look
##   (`look`: a strip of `frames` idle frames, each `frame_size` art pixels at 2x detail, its feet at
##   the bottom middle) and its lines (`rescued`, `waiting`, `at_place`, `caged`: speech, at most
##   `StoryValidator.MAX_SPEECH_CHARS` each).
## - **Where it lives:** its islet (`islet`, an `IsletBase` id, whose `folk` names it back) and the place
##   it keeps there (`place`, the islet's `place`: its menu's rows come in later steps, MP9 to MP14).
## - **Where it is found:** its cage (`cage_of`, content/props/folk_cage: a prop a folk, who is seen in it) stands in one room of a run
##   holding the first folk by `order` the run's meta has not rescued (`next_caged`): in a room of one
##   of its `cage_kinds` (room kind ids), of the run's first biome only when `first_biome` (the Wright,
##   in the first boss's room, so the first boss down brings the first islet); in a chamber run it
##   waits in the rescue room, the `first_biome` one with the first boss (`FolkCages`). Gameplay/run picks it.
## - **What it gives:** its `gift`, for the rest of the run that freed it (`FolkGift`).
## - **Meta content** (`MetaContent`: `meta_id`, `top_rank`, `meta_sets`): held in the meta's FOLK set
##   once rescued; the Unlocked save holds every folk rescued (`SaveMeta.everything`).
##
## Pure data with pure questions: it knows no area, no save and no event.

## The registry folder of the folk (content/folk).
const FOLDER: StringName = &"folk"
## What the id of every folk's cage starts with (a `PropBase`, content/props/folk_cage), its folk's id after it, and a
## cage's state once a seat's spell has broken it (`PropState.state_id`).
const CAGE_PROP: String = "folk_cage_"
const CAGE_OPEN: StringName = &"open"
## The cage's state once its guards are down and it waits for that spell (a chamber run's).
const CAGE_LOOSE: StringName = &"loose"

## Its id: its folder's name and its meta id.
@export var id: StringName = &""
## Its name as the game says it ("the Wright").
@export var shown_name: String = ""
## Its place among the folk to rescue, lowest first (the Wright first).
@export var order: int = 0
## The islet it moves to (an `IsletBase` id) and the place it keeps there (the islet's `place`).
@export var islet: StringName = &""
@export var place: StringName = &""
## The registry folders what its place sells is found in (none: it sells nothing), so asking what is for sale does not load
## the whole content: those, and what their rows are made from (the blueprints: the cards, relics and sigils).
@export var sells: Array[StringName] = []
## The room kinds its cage may stand in (`RoomKind` ids: `boss`, `treasure`, `secret`, `challenge`),
## and whether only in the run's first biome.
@export var cage_kinds: Array[StringName] = []
@export var first_biome: bool = false
## Its look: a strip of `frames` idle frames played at `fps`, each `frame_size` art pixels (2x detail:
## drawn at half size in the world), its feet at each frame's bottom middle.
@export var look: Texture2D = null
@export_range(1, 32) var frames: int = 1
@export var fps: float = 6.0
@export var frame_size: Vector2i = Vector2i(64, 96)
## Its waving: a strip of frames as big as its look's, `WAVE_RISE` its hand comes up in and `WAVE_LOOP` it is waved in
## (`wave_rect`; null: it can't wave).
@export var wave: Texture2D = null
## What it gives the party for the rest of the run as it is freed (null: nothing).
@export var gift: FolkGift = null
## What it calls from its cage once its guards are down (a chamber run's: break it out).
@export var caged: Array[String] = []
## What it says: as its cage breaks (with a `gift`, the gift's own line is said instead), while it waits at the coast (a seat beside its dark rune) and
## once it keeps its place.
@export var rescued: Array[String] = []
@export var waiting: Array[String] = []
@export var at_place: Array[String] = []


## Its name, or its id's.
func named() -> String:
	return shown_name if shown_name != "" else String(id).capitalize()


## The prop that is the cage of the folk `folk_id`, that folk in it (a `PropBase` id).
static func cage_of(folk_id: StringName) -> StringName:
	return StringName(CAGE_PROP + String(folk_id))


## Whether the prop `prop_id` is a folk's cage.
static func is_cage(prop_id: StringName) -> bool:
	return String(prop_id).begins_with(CAGE_PROP)


## The frames of its `wave`: those its hand comes up in, and then those it is waved in.
const WAVE_RISE: int = 3
const WAVE_LOOP: int = 4


## The rectangle of `wave` seen `beat` beats into a wave of `loops` loops: up, to and fro, and down again the way it
## came; an empty one once it is over.
func wave_rect(beat: int, loops: int) -> Rect2:
	var over: int = WAVE_RISE * 2 + WAVE_LOOP * loops
	if wave == null or beat < 0 or beat >= over:
		return Rect2()
	var frame: int = beat
	if beat >= over - WAVE_RISE:
		frame = over - 1 - beat
	elif beat >= WAVE_RISE:
		frame = WAVE_RISE + (beat - WAVE_RISE) % WAVE_LOOP
	return Rect2(Vector2(frame_size.x * frame, 0), Vector2(frame_size))


## The rectangle of `look` frame `frame` shows (wrapping round its frames).
func frame_rect(frame: int) -> Rect2:
	var at: int = posmod(frame, maxi(frames, 1))
	return Rect2(Vector2(at * frame_size.x, 0), Vector2(frame_size))


## Whether `meta` has it rescued.
func is_rescued(meta: RunMeta) -> bool:
	return meta != null and meta.has(RunMeta.FOLK, id)


func meta_id() -> StringName:
	return id


func top_rank() -> int:
	return 0


func meta_sets() -> Array[StringName]:
	return [RunMeta.FOLK]


## Every folk of `registry` (anything that answers `get_all(folder)`), by order, then id.
static func all_of(registry: Object) -> Array[FolkBase]:
	var found: Array[FolkBase] = []
	if registry == null:
		return found
	for resource: Resource in registry.call(&"get_all", FOLDER):
		var folk := resource as FolkBase
		if folk != null and folk.id != &"":
			found.append(folk)
	found.sort_custom(_before)
	return found


## The folk of `folk` whose islet is `islet_id` (null: none).
static func of_islet(folk: Array[FolkBase], islet_id: StringName) -> FolkBase:
	for one: FolkBase in folk:
		if one.islet == islet_id:
			return one
	return null


## The folk a run's cage holds with the run's meta `meta`: the first of `folk` (in order) not rescued;
## null when every one is (or there are none).
static func next_caged(folk: Array[FolkBase], meta: RunMeta) -> FolkBase:
	for one: FolkBase in folk:
		if not one.is_rescued(meta):
			return one
	return null


## What it says as its cage breaks.
func freed_line() -> String:
	if gift != null and gift.line != "":
		return gift.line
	return rescued[0] if not rescued.is_empty() else ""


static func _before(a: FolkBase, b: FolkBase) -> bool:
	if a.order != b.order:
		return a.order < b.order
	return String(a.id) < String(b.id)


## What is wrong with it, one line each (empty when nothing is): no id, no islet or place, no cage
## kind, no look, a frame that does not fit its look, a line that is not speech.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	var named_as: String = String(id) if id != &"" else resource_path
	if id == &"":
		found.append("%s: a folk with no id: set `id` to its folder's name." % resource_path)
	if islet == &"" or place == &"":
		found.append("%s: name its islet and the place it keeps there (`islet`, `place`)." % named_as)
	if cage_kinds.is_empty():
		found.append("%s: name the room kinds its cage may stand in (`cage_kinds`)." % named_as)
	if look == null:
		found.append("%s: no look: draw its strip and set `look`." % named_as)
	elif look.get_width() < frame_size.x * frames or look.get_height() < frame_size.y:
		found.append("%s: its look is %dx%d, too small for %d frames of %dx%d." % [named_as, look.get_width(), look.get_height(), frames, frame_size.x, frame_size.y])
	if fps <= 0.0:
		found.append("%s: its look's fps must be above 0." % named_as)
	if gift != null:
		found.append_array(gift.problems(named_as))
	for field: String in ["caged", "rescued", "waiting", "at_place"]:
		var lines: Array[String] = []
		lines.assign(get(field))
		if lines.is_empty():
			found.append("%s: give it at least one `%s` line." % [named_as, field])
		for problem: Dictionary in StoryValidator.check_speech("%s (%s)" % [resource_path, field], lines):
			found.append(StoryValidator.format(problem))
	return found
