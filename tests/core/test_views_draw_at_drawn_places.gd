extends "res://tests/support/suite.gd"
## A view draws a body where the body is drawn (core/actors/drawn_places.gd; the owner, 2026-12-14,
## on frame pacing): between its last two ticks, never at its node's `global_position`, the last
## tick's row, or what it draws (a bar, a marker, a light, a shadow, motes, a face's trail) runs up
## to one tick's walk ahead of the body on every frame between ticks. A view asks
## `BodyView.drawn_of(node)`, a body's row (`body.seen.place_seen()`) or the table's view
## (`ActorsView.place_of`).
##
## A static scan of the view's scripts (gameplay/feel and hud whole; in gameplay/actor and
## gameplay/ai, the scripts that are view only, by their own `VIEW_ONLY` or their base's) for a read of a node's
## global place (`.global_position`, `.global_transform.origin`, `.get_global_transform().origin`,
## `.to_global(`) (a comment and a write are not reads), counted by line. What may stay is named
## in ALLOWED: its file, the exact count of lines and why it is no drawing at a body (a node that is no body, a room looked up,
## a test of reach, a sound, a body that stands). A new read fails with its file and line; an
## allowance with fewer reads than named fails too, so the table stays the code's.

const ViewReads := preload("res://tests/support/view_reads.gd")
const VIEW_FOLDERS: PackedStringArray = ["res://gameplay/feel", "res://hud"]
const LOOK_FOLDERS: PackedStringArray = ["res://gameplay/actor", "res://gameplay/ai"]
const FIX: String = "draw it at `BodyView.drawn_of(node)` (a body's drawn place, core/actors/drawn_places.gd), or name the read in ALLOWED with why it draws nothing at a body"
## By file: the reads left, and why.
const ALLOWED: Dictionary[String, Array] = {
	"res://gameplay/actor/body_view.gd": [2, "the row's own fallbacks: no table, and a node that is no body"],
	"res://gameplay/actor/body_pose.gd": [2, "a wall met: the body's move over its own steps against its velocity, both the ticks'"],
	"res://gameplay/actor/body_part.gd": [1, "which side of its own parent part a part lies on as it is brought: a part's sprite, no body"],
	"res://gameplay/ai/creature_look.gd": [3, "a part against its own body, both as their nodes stand (a head that casts, a bowed one), and the part a hit throws its bits from: parts' sprites, no body"],
	"res://gameplay/ai/line_look.gd": [1, "where its reel spins, for the sparks: a part's sprite, no body"],
	"res://gameplay/actor/part_self_struck.gd": [1, "a dead body's own piece as it comes off: a sprite, no body"],
	"res://gameplay/actor/cap_part.gd": [1, "a light spot of the room's art near a flame, no body"],
	"res://gameplay/actor/going_out.gd": [3, "a dead body's own cap as it falls: a sprite, no body"],
	"res://gameplay/actor/floating_off.gd": [2, "a dying body's parts against each other, once, as its copies are made: sprites, no body"],
	"res://gameplay/actor/spirit_leaving.gd": [1, "an afterimage of a dead body, where it stood"],
	"res://gameplay/feel/mouth_symbols.gd": [2, "which wizard is near a mouth and the place it stands on: a test of reach, worked only on change"],
	"res://gameplay/feel/feel_hits.gd": [3, "a body part's sprite (no body), a moment's place against the node's, a dead body's feet (it stands)"],
	"res://gameplay/feel/mouth_looks.gd": [1, "the place a room keeps for the last door's skulls, a marker and no body"],
	"res://gameplay/feel/last_door.gd": [4, "the last door's own foot, a part of its room and no body: whether a picture shows it, where its lamps stand, and where its two sounds come from"],
	"res://gameplay/feel/passers.gd": [1, "a hall's own place, no body: whether it is on screen"],
	"res://gameplay/feel/watching_eyes.gd": [3, "a pair of painted eyes' place in the room's art, no body: whether it is on screen, where it looks from, and how near a flame is"],
	"res://gameplay/feel/own_places.gd": [1, "a place painted in the room's art, no body: whether one stands on it"],
	"res://gameplay/feel/room_creature.gd": [1, "a room's own art, no body: where its sound comes from"],
	"res://gameplay/feel/room_noises.gd": [2, "a room's own art, no body: whether it is near the picture, and where its sound comes from"],
	"res://gameplay/feel/room_creatures.gd": [2, "a room's own art, no body: whether it is on screen, and where it hears from"],
	"res://gameplay/feel/window_watchers.gd": [2, "a window's picture on the ground and its room's place, no body: whether it is on screen, and which room a boss stands in"],
	"res://gameplay/feel/spell_light.gd": [1, "a light spot's node, no body"],
	"res://gameplay/feel/sky_strikes.gd": [2, "a caller's crown (a node of its drawn look) and a strike's own node, no body"],
	"res://gameplay/feel/spawn_look.gd": [1, "a spawning body's cue: a sound"],
	"res://gameplay/feel/feel.gd": [1, "`_place_seen`'s fallback with no table"],
	"res://gameplay/feel/swallowed_props.gd": [1, "a prop's art node as it is swallowed, no body"],
	"res://gameplay/feel/ground/ground_glare.gd": [1, "a laid piece's own place, once as it is laid, for the brightness map: a room's piece, no body"],
	"res://gameplay/feel/ending/ending_show.gd": [1, "where his room is laid: a piece of the world, no body"],
	"res://gameplay/feel/ending/ending_room.gd": [2, "a wizard's own sprite: the game stands while the ending plays, so its place is where it is drawn"],
	"res://gameplay/feel/ending/ending_leaps.gd": [1, "a wizard's own sprite: the game stands while the farewell plays, so its place is where it is drawn"],
	"res://gameplay/feel/ending/fallen_favourite.gd": [1, "the dead Favourite's own piece as it lies: a remnant, no body"],
	"res://gameplay/feel/islet_rise.gd": [1, "an islet's laid ground's place, once, for its field: a room's piece, no body"],
	"res://gameplay/feel/gather_door_looks.gd": [1, "how far each wizard stands from a door's area: a test of reach"],
	"res://gameplay/feel/dark_halls.gd": [1, "where a body's eyes are drawn, to see what stands before them: a face's own node, no body"],
	"res://gameplay/feel/barriers.gd": [1, "a node that is no body"],
	"res://gameplay/feel/unseen_standing.gd": [1, "whether the dark hides a body: a test, no drawing"],
	"res://gameplay/feel/foe_markers.gd": [1, "the room a foe stands in (`place_at`)"],
	"res://gameplay/feel/room_hearing.gd": [1, "the room a body stands in (`place_at`)"],
	"res://gameplay/feel/hub_dark.gd": [1, "its face node's reach to the front (a face, no body)"],
	"res://gameplay/feel/hub_life.gd": [4, "the hub's scenery (the heap, lanterns, the washing, the wardrobe): plain sprites that stand, no bodies"],
	"res://gameplay/feel/body_sounds.gd": [1, "whether a body's music is heard: a sound"],
	"res://gameplay/feel/source_motes.gd": [1, "a source that is no body"],
	"res://gameplay/feel/near_bodies.gd": [1, "which bodies are near the views: a cull, with a margin"],
	"res://gameplay/feel/carried_lights.gd": [3, "the row's staff tip and a body's lamp, each moved by the body's drawn place less its row, and the ground as an offset from the tip (the same either way)"],
	"res://hud/panels/player_panel/cast_strip.gd": [1, "a panel's controls, no body"],
	"res://hud/panels/player_panel/player_panel.gd": [3, "a panel's controls, no body"],
	"res://gameplay/feel/cast_shades.gd": [1, "which room a prop's or a room sprite's shade stands in: a prop has no Mover, so no body that walks"],
	"res://gameplay/feel/lit_shades.gd": [3, "a prop's or a room sprite's foot, its room and its lights, worked out only on change: a prop has no Mover, so no body that walks"],
	"res://gameplay/feel/shade_rows.gd": [2, "a body's sprites as offsets from its node's own place (the same either way); it stands at its drawn place"],
	"res://gameplay/feel/prop_tops.gd": [1, "a tall prop's drawing, where it stands: a prop's sprite, no body that walks"],
	"res://gameplay/feel/loot_markers.gd": [1, "whether a body is within reach of a mark: a test of reach"],
}

var _read := RegEx.create_from_string("\\.(global_position\\b(?!\\s*[-+*/]?=[^=])|global_transform\\.origin\\b|get_global_transform\\(\\)\\.origin\\b|to_global\\()")
## A comment: a `#` outside a string, to the line's end.
var _comment := RegEx.create_from_string("^((?:[^\"'#]|\"(?:[^\"\\\\]|\\\\.)*\"|'(?:[^'\\\\]|\\\\.)*')*)#")
## The scripts that are view only as a whole (`ViewReads.looks`).
var _looks: Dictionary[String, bool] = ViewReads.looks()


func test_views_draw_bodies_at_their_drawn_places() -> void:
	var found: Dictionary[String, Array] = {}
	for path in _view_scripts():
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for at in lines.size():
			var code: String = _code_of(lines[at])
			if _read.search(code) == null:
				continue
			if not found.has(path):
				found[path] = []
			found[path].append("%s:%d %s" % [path, at + 1, code.strip_edges()])
	for path: String in found:
		var allowed: int = int(ALLOWED[path][0]) if ALLOWED.has(path) else 0
		var reads: Array = found[path]
		if reads.size() > allowed:
			for read: String in reads:
				check(false, "%s: reads a body's node place in a view (%d read, %d allowed); %s" % [read, reads.size(), allowed, FIX])
	for path: String in ALLOWED:
		var reads: int = (found[path] as Array).size() if found.has(path) else 0
		check(reads >= int(ALLOWED[path][0]), "%s: ALLOWED names %d reads, the file has %d: lower its count" % [path, int(ALLOWED[path][0]), reads])


func test_it_finds_a_read_and_skips_writes_and_comments() -> void:
	check(_read.search("\tvar at: Vector2 = body.global_position") != null, "a read")
	check(_read.search("\tif body.global_position == at:") != null, "a comparison")
	check(_read.search("\tbody.global_position = at") == null, "a write")
	check(_read.search("\tbody.global_position += at") == null, "a write by a step")
	check(_read.search(_code_of("\t## its node's `global_position`")) == null, "a comment")
	check(_read.search(_code_of("\tvar c := Color(\"#fff\"); var at: Vector2 = body.global_position")) != null, "a read after a # in a string")
	check(_read.search("\tvar at: Vector2 = body.global_transform.origin") != null, "the transform's origin")
	check(_read.search("\tvar at: Vector2 = body.to_global(Vector2.ZERO)") != null, "a point made global")


## The line without its comment (a `#` in a string is no comment).
func _code_of(line: String) -> String:
	var found: RegExMatch = _comment.search(line)
	return found.get_string(1) if found != null else line


## Every view script: gameplay/feel and hud whole (tests left out), and the looks of the actor and
## AI folders.
func _view_scripts() -> PackedStringArray:
	var out := PackedStringArray()
	for folder in VIEW_FOLDERS:
		_gather(folder, out, false)
	for folder in LOOK_FOLDERS:
		_gather(folder, out, true)
	return out


func _gather(folder: String, out: PackedStringArray, looks_only: bool) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for sub in dir.get_directories():
		_gather(folder + "/" + sub, out, looks_only)
	for file in dir.get_files():
		if not file.ends_with(".gd") or file.begins_with("test_"):
			continue
		var path: String = folder + "/" + file
		if looks_only and not _looks.has(path):
			continue
		out.append(path)
