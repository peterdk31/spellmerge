extends Node2D
## The hub's Armory as the view draws it (run loop RL8, docs/milestones/run-loop.md, "The start: the
## Armory"): over each stand (a chest of drawers with an umbrella tub on
## it, the prop's own art, content/props/armory_stand) the staffs of the build on it standing in the tub,
## beside it the build's emblem (`StarterBuild.emblem`, a little scene of how it plays: still, and playing
## while a wizard stands within EMBLEM_NEAR; it always ends its loop) and under it the build's play word ("melee") in the game's font; a seat that picked the build is marked by a small
## pip in its player's colour on the chest's edge. It shows what the bus says (`armory_shown`,
## `starter_picked`) and nothing else; nothing in the game reads it.
##
## **Smooth** (docs/STYLE.md): the staffs rise into the tub by STAGES (a sliver, half, whole),
## STAGE_FRAMES frames each, as the stands are shown; a pip grows in by its own stages and shrinks
## away the same way when the pick moves on. Whole pixels, never a fade. A child of Feel, top level
## (world space); view only, on real time.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

## Over the floor, among the bodies' looks (the stands' own art is a prop's, y-sorted with the bodies).
const Z: int = 0
## The stages things come in by (the share of their height drawn), and frames each is held at 60 fps.
const STAGES: PackedFloat32Array = [0.34, 0.67, 1.0]
const STAGE_FRAMES: float = 3.0
## A staff's head sheet frame (world units, as the ground draws it: gameplay/feel/ground_items.gd).
const HEAD_FRAME: Vector2 = Vector2(48.0, 48.0)
## From a stand's foot: where its staffs' heads stand (their middles), how far apart side by side, and
## where their shafts end in the tub; the head sheet's frame of a staff held straight up.
const HEAD_LIFT: float = 47.0
const HEAD_GAP: float = 12.0
const SHAFT_FOOT: float = 31.0
const HEAD_UP: int = 12
## The emblem: where its foot stands from the stand's, how near a wizard makes it play, and its frames a
## second.
const EMBLEM_AT: Vector2 = Vector2(33.0, 5.0)
const EMBLEM_NEAR: float = 44.0
const EMBLEM_FPS: float = 9.0
## The play word: its font size and outline (a pair of GlyphWarmup.GAME_SIZES), how far under the foot.
const WORD_SIZE: int = 8
const WORD_OUTLINE: int = 2
const WORD_DROP: float = 11.0
## The seats' pips on the chest's top edge: their size, the gap between them, and how high over the foot.
const PIP: float = 4.0
const PIP_GAP: float = 1.0
const PIP_LIFT: float = 24.0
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
## By stand: its build's emblem (null: none) and how far it has played (frames; 0: at rest).
var _emblems: Array[Texture2D] = []
var _emblem_on: PackedFloat32Array = PackedFloat32Array()
## Frames the stands have been coming in.
var _come: float = 0.0
## By seat: the build it picked (`&""`: none), the build its pip is shown on (it goes before the new
## one comes), and how far that pip has come in (frames; going back to 0 when it goes).
var _picks: Array[StringName] = [&"", &"", &"", &""]
var _pip_on: Array[StringName] = [&"", &"", &"", &""]
var _pip_come: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
## Finds the builds' data by id (Feel's: the registry's `get_resource`); unset, no staffs are drawn.
var registry: Node = null
## The actor table, for the wizards near a stand (its view); unset, the emblems stay still.
var actor_table: ActorsScript = null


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
	var emblems: Array[Texture2D] = []
	_emblem_on.resize(builds.size())
	for build_id: StringName in builds:
		var build: StarterBuild = registry.call(&"get_resource", StarterBuild.FOLDER, build_id) as StarterBuild if registry != null else null
		var heads: Array = []
		if build != null:
			for item: StaffItem in build.staffs:
				heads.append(item.staff.still_head() if item != null and item.staff != null else null)
		_heads.append(heads)
		_words.append(build.play_word if build != null else "")
		emblems.append(build.emblem if build != null else null)
	# On one page (core/base/texture_page.gd), so the four are one call; the page keeps the list it hands back,
	# which is never changed here.
	_emblems = TexturePage.regions_of(emblems) if not emblems.is_empty() else emblems
	if not same:
		_come = 0.0
		_emblem_on.fill(0.0)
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
	if _step_emblems(delta) or changed:
		queue_redraw()


## The emblem's frame of stand `at` now (for tests).
func emblem_frame(at: int) -> int:
	return int(_emblem_on[at]) % StarterBuild.EMBLEM_FRAMES if at >= 0 and at < _emblem_on.size() else 0


## Each emblem a wizard stands near played on, and one left run to its loop's end: true when a frame changed.
func _step_emblems(delta: float) -> bool:
	var changed: bool = false
	for at in mini(_places.size(), _emblem_on.size()):
		var played: float = _emblem_on[at]
		if played <= 0.0 and not _wizard_near(_places[at]):
			continue
		var next: float = played + delta * EMBLEM_FPS
		if next >= float(StarterBuild.EMBLEM_FRAMES):
			next = 0.0
		changed = changed or int(next) != int(played)
		_emblem_on[at] = next
	return changed


func _wizard_near(at: Vector2) -> bool:
	var view: ActorsView = actor_table.view if actor_table != null else null
	if view == null:
		return false
	for seat in SEATS:
		var id: int = view.shown_of_seat(seat)
		var body := view.node_of(id) as Node2D if id != ActorsScript.NONE else null
		if body != null and view.place_of(body).distance_squared_to(at) < EMBLEM_NEAR * EMBLEM_NEAR:
			return true
	return false


## Drawn in passes over every stand (shafts, heads, emblems, words, pips), so each pass reads one
## texture and batches.
func _draw() -> void:
	var share: float = _share(_come)
	for at in _places.size():
		_draw_shafts(_places[at].round(), _heads[at].size() if at < _heads.size() else 0, share)
	if share >= 1.0:
		for at in mini(_places.size(), _heads.size()):
			_draw_heads(_places[at].round(), _heads[at])
	for at in mini(_places.size(), _emblems.size()):
		if _emblems[at] != null:
			_draw_emblem(_places[at].round(), _emblems[at], emblem_frame(at), share)
	if share >= 1.0:
		for outline: bool in [true, false]:
			for at in mini(_places.size(), _words.size()):
				if _words[at] != "":
					_draw_word(_places[at].round(), _words[at], outline)
	for at in mini(_places.size(), _builds.size()):
		_draw_pips(_places[at].round(), _builds[at])


## Where staff `index` of `count` stands from its stand's middle, whole pixels.
static func _staff_x(index: int, count: int) -> float:
	return roundf((float(index) - float(count - 1) * 0.5) * HEAD_GAP)


## The shafts of the `count` staffs of a stand at `foot`, side by side in its tub, risen `share` of the
## way in: a lit side and its shade, outlined.
func _draw_shafts(foot: Vector2, count: int, share: float) -> void:
	for index in count:
		var x: float = _staff_x(index, count)
		var top: float = foot.y - roundf(HEAD_LIFT * share)
		var bottom: float = foot.y - SHAFT_FOOT
		if top < bottom:
			draw_rect(Rect2(Vector2(foot.x + x - 2.0, top), Vector2(4.0, bottom - top)), OUTLINE)
			draw_rect(Rect2(Vector2(foot.x + x - 1.0, top), Vector2(1.0, bottom - top)), WOOD[2])
			draw_rect(Rect2(Vector2(foot.x + x, top), Vector2(1.0, bottom - top)), WOOD[1])


## The heads of a stand's staffs at `foot`, on their shafts' tops.
func _draw_heads(foot: Vector2, heads: Array) -> void:
	for index in heads.size():
		var head := heads[index] as Texture2D
		if head == null:
			continue
		var box := Rect2((Vector2(foot.x + _staff_x(index, heads.size()), foot.y - HEAD_LIFT) - HEAD_FRAME * 0.5).round(), HEAD_FRAME)
		var art: Vector2 = ArtDetail.to_art(head, HEAD_FRAME)
		draw_texture_rect_region(head, box, Rect2(Vector2(art.x * float(HEAD_UP), 0.0), art))


## A stand's emblem beside it, risen `share` of the way in as its staffs are.
func _draw_emblem(foot: Vector2, emblem: Texture2D, frame: int, share: float) -> void:
	if share <= 0.0:
		return
	var art := Vector2(float(emblem.get_width()) / float(StarterBuild.EMBLEM_FRAMES), emblem.get_height())
	var size: Vector2 = art * ArtDetail.draw_scale(emblem)
	var at: Vector2 = foot + EMBLEM_AT - Vector2(size.x * 0.5, size.y * share)
	draw_texture_rect_region(emblem, Rect2(at, Vector2(size.x, size.y * share)), Rect2(Vector2(art.x * float(frame), 0.0), Vector2(art.x, art.y * share)))


## The play word under a stand at `foot`: its `outline`, or the word itself.
func _draw_word(foot: Vector2, word: String, outline: bool) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width: float = font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE).x
	var at: Vector2 = Vector2(roundf(foot.x - width * 0.5), foot.y + WORD_DROP)
	if outline:
		draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, WORD_OUTLINE, OUTLINE)
	else:
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, WORD_SIZE, WORD)


## The pips of the seats whose pick is the build `build`, on the chest of the stand at `foot`.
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
