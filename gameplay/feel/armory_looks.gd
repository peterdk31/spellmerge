extends Node2D
## The hub's Armory as the view draws it (run loop RL8, docs/milestones/run-loop.md, "The start: the
## Armory"): over each stand (its plinth and rack are the prop's own art, content/props/armory_stand)
## the staffs of the build on it standing in its rack, their heads over the bar, and under it the
## build's play word ("melee") in the game's font; a seat that picked the build is marked by a small
## pip in its player's colour on the plinth. It shows what the bus says (`armory_shown`,
## `starter_picked`) and nothing else; nothing in the game reads it.
##
## **Smooth** (docs/STYLE.md): the staffs rise into the rack by STAGES (a sliver, half, whole),
## STAGE_FRAMES frames each, as the stands are shown; a pip grows in by its own stages and shrinks
## away the same way when the pick moves on. Whole pixels, never a fade. A child of Feel, top level
## (world space); view only, on real time.

const EventsScript := preload("res://core/events/events.gd")

## Over the floor, among the bodies' looks (the stands' own art is a prop's, y-sorted with the bodies).
const Z: int = 0
## The stages things come in by (the share of their height drawn), and frames each is held at 60 fps.
const STAGES: PackedFloat32Array = [0.34, 0.67, 1.0]
const STAGE_FRAMES: float = 3.0
## A staff's head sheet frame (world units, as the ground draws it: gameplay/feel/ground_items.gd).
const HEAD_FRAME: Vector2 = Vector2(48.0, 48.0)
## From a stand's foot: where its staffs' heads stand (their middles), how far apart side by side, and
## where their shafts end in the plinth.
const HEAD_LIFT: float = 34.0
const HEAD_GAP: float = 13.0
const SHAFT_FOOT: float = 15.0
## The play word: its font size and outline (a pair of GlyphWarmup.GAME_SIZES), how far under the foot.
const WORD_SIZE: int = 8
const WORD_OUTLINE: int = 2
const WORD_DROP: float = 11.0
## The seats' pips on the plinth's face: their size, the gap between them, and how high over the foot.
const PIP: float = 3.0
const PIP_GAP: float = 1.0
const PIP_LIFT: float = 4.0
const SEATS: int = 4
## The colours (docs/STYLE.md): a staff's shaft, the outline, the word's.
const WOOD: PackedColorArray = [Color("3d2a2e"), Color("7a4a35"), Color("b27a4a")]
const OUTLINE: Color = Color("14121f")
const WORD: Color = Color("e8e2d0")
## The players' colours (docs/STYLE.md: each seat's ramp's base and light, as the chests' marks).
const SEAT_COLOURS: PackedColorArray = [Color("3b73c9"), Color("d9477a"), Color("3f8f4f"), Color("8a4fc4")]
const SEAT_LIGHTS: PackedColorArray = [Color("7fc0f0"), Color("f59ab8"), Color("8fd46a"), Color("c99af0")]

## The stands as told: by stand, its foot, its build's staffs' heads (Texture2D, null for a staff with
## none) and its play word.
var _places: PackedVector2Array = PackedVector2Array()
var _heads: Array[Array] = []
var _words: PackedStringArray = PackedStringArray()
var _builds: Array[StringName] = []
## Frames the stands have been coming in.
var _come: float = 0.0
## By seat: the build it picked (`&""`: none), the build its pip is shown on (it goes before the new
## one comes), and how far that pip has come in (frames; going back to 0 when it goes).
var _picks: Array[StringName] = [&"", &"", &"", &""]
var _pip_on: Array[StringName] = [&"", &"", &"", &""]
var _pip_come: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Finds the builds' data by id (Feel's: the registry's `get_resource`); unset, no staffs are drawn.
var registry: Node = null


func _ready() -> void:
	z_index = Z
	top_level = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events == null:
		return
	ViewLater.hear(events.armory_shown, _on_armory_shown)
	ViewLater.hear(events.starter_picked, _on_starter_picked)


## How many stands it draws (for tests).
func stands() -> int:
	return _places.size()


## The build seat `seat`'s pip is on now (`&""`: none; for tests).
func pip_of(seat: int) -> StringName:
	return _pip_on[seat] if seat >= 0 and seat < SEATS else &""


func _on_armory_shown(places: PackedVector2Array, builds: Array[StringName]) -> void:
	var same: bool = places == _places and builds == _builds
	_places = places
	_builds = builds
	_heads.clear()
	_words.clear()
	for build_id: StringName in builds:
		var build: StarterBuild = registry.call(&"get_resource", StarterBuild.FOLDER, build_id) as StarterBuild if registry != null else null
		var heads: Array = []
		if build != null:
			for item: StaffItem in build.staffs:
				heads.append(item.staff.head if item != null and item.staff != null else null)
		_heads.append(heads)
		_words.append(build.play_word if build != null else "")
	if not same:
		_come = 0.0
	queue_redraw()


func _on_starter_picked(player: int, build: StringName) -> void:
	if player >= 0 and player < SEATS:
		_picks[player] = build
		queue_redraw()


func _process(delta: float) -> void:
	var frames: float = delta * 60.0
	var whole: float = STAGE_FRAMES * float(STAGES.size())
	var changed: bool = false
	if not _places.is_empty() and _come < whole:
		_come = minf(_come + frames, whole)
		changed = true
	for seat in SEATS:
		if _pip_on[seat] != _picks[seat]:
			# The old pip shrinks away first, then the new one grows in where the pick is now.
			if _pip_on[seat] == &"" or _pip_come[seat] <= 0.0:
				_pip_on[seat] = _picks[seat]
				_pip_come[seat] = 0.0
			else:
				_pip_come[seat] = maxf(_pip_come[seat] - frames, 0.0)
			changed = true
		elif _pip_on[seat] != &"" and _pip_come[seat] < whole:
			_pip_come[seat] = minf(_pip_come[seat] + frames, whole)
			changed = true
	if changed:
		queue_redraw()


func _draw() -> void:
	var share: float = _share(_come)
	for at in _places.size():
		var foot: Vector2 = _places[at].round()
		_draw_staffs(foot, _heads[at] if at < _heads.size() else [], share)
		if share >= 1.0 and at < _words.size() and _words[at] != "":
			_draw_word(foot, _words[at])
		_draw_pips(foot, _builds[at] if at < _builds.size() else &"")


## The staffs of a stand at `foot`, side by side in its rack, risen `share` of the way in.
func _draw_staffs(foot: Vector2, heads: Array, share: float) -> void:
	var count: int = heads.size()
	for index in count:
		var x: float = roundf((float(index) - float(count - 1) * 0.5) * HEAD_GAP)
		var top: float = foot.y - roundf(HEAD_LIFT * share)
		var bottom: float = foot.y - SHAFT_FOOT
		if top < bottom:
			# The shaft from the plinth up to the head: a lit side and its shade, outlined.
			draw_rect(Rect2(Vector2(foot.x + x - 2.0, top), Vector2(4.0, bottom - top)), OUTLINE)
			draw_rect(Rect2(Vector2(foot.x + x - 1.0, top), Vector2(1.0, bottom - top)), WOOD[2])
			draw_rect(Rect2(Vector2(foot.x + x, top), Vector2(1.0, bottom - top)), WOOD[1])
		var head := heads[index] as Texture2D
		if head == null or share < 1.0:
			continue
		var box := Rect2((Vector2(foot.x + x, top) - HEAD_FRAME * 0.5).round(), HEAD_FRAME)
		draw_texture_rect_region(head, box, Rect2(Vector2.ZERO, ArtDetail.to_art(head, HEAD_FRAME)))


## The play word under a stand at `foot`, in its outline.
func _draw_word(foot: Vector2, word: String) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x
	var at: Vector2 = Vector2(roundf(foot.x - width * 0.5), foot.y + WORD_DROP)
	draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, WORD_OUTLINE, OUTLINE)
	draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, WORD)


## The pips of the seats whose pick is the build `build`, on the plinth of the stand at `foot`.
func _draw_pips(foot: Vector2, build: StringName) -> void:
	if build == &"":
		return
	var shown: int = 0
	for seat in SEATS:
		if _pip_on[seat] == build and _pip_come[seat] > 0.0:
			shown += 1
	if shown == 0:
		return
	var left: float = roundf(foot.x - (float(shown) * (PIP + PIP_GAP) - PIP_GAP) * 0.5)
	var placed: int = 0
	for seat in SEATS:
		if _pip_on[seat] != build or _pip_come[seat] <= 0.0:
			continue
		var side: float = maxf(roundf(PIP * _share(_pip_come[seat])), 1.0)
		var middle := Vector2(left + float(placed) * (PIP + PIP_GAP) + PIP * 0.5, foot.y - PIP_LIFT)
		var box := Rect2((middle - Vector2(side, side) * 0.5).round(), Vector2(side, side))
		draw_rect(box.grow(1.0), OUTLINE)
		draw_rect(box, SEAT_COLOURS[seat])
		draw_rect(Rect2(box.position, Vector2(box.size.x, 1.0)), SEAT_LIGHTS[seat])
		placed += 1


## The share of a thing's height drawn after `frames` frames coming in: a stage of STAGES (0: none).
static func _share(frames: float) -> float:
	if frames <= 0.0:
		return 0.0
	# Frames 1 to STAGE_FRAMES the first stage, the next STAGE_FRAMES the second... (a frame's step of 1).
	var stage: int = clampi(ceili(frames / STAGE_FRAMES - 0.001) - 1, 0, STAGES.size() - 1)
	return STAGES[stage]
