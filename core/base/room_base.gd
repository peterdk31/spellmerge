class_name RoomBase
extends Resource
## What kind of room it is (props W8a, docs/milestones/props.md, "W8a: a room is its scene"): its
## id, its scene and the rules over the whole room. Where things are (spawns, doors, props,
## dummies, zones) is written in its scene only, edited by hand in the Godot editor, and read by
## `RoomPlaces` from the layout it builds (`build()`); nothing here is one room's own (the hub's stone
## is a self-contained prop placed in its scene). As a run's template (run generation RG1,
## docs/milestones/run-generation.md) it says its biome and the room kinds it can host; what fights
## in it is the run's map's (RG3: rooms hold layout only). M3 extends it with the door rules and with
## rooms built from pieces.

## The grounds (content/grounds/) laid in slabs (`floor_is_slabs`).
const SLABS: Array[StringName] = [&"flagstone", &"tomb_flagstone", &"tomb_flagstone_broad", &"tomb_setts", &"tomb_causeway", &"tomb_causeway_ns", &"landing_square"]

## Unique name of the room, also its file name; the registry finds it by this.
## The id of the hub, the one room that is no run's.
const HUB: StringName = &"hub"

@export var id: StringName = &""
## Its name for people (a menu lists it by this); empty: its id in words.
@export var display_name: String = ""
## The layout scene: its art and walls, and what is where (`RoomPlaces`). No scripts.
@export var scene: PackedScene
## The shape its ground is drawn from when it is laid out (connected biomes CB4: its `<room>.shape.json`,
## content/rooms/README.md, "A room's ground from a shape"): Feel draws its floor, rock face, glow,
## wall art and edge motes again from it as placed, mirrored or not, over its `Floor`'s baked art
## (gameplay/feel/ground/). Null (the hub): the baked art stays. Drawn only.
@export var ground_shape: JSON = null
## The biome it is a room of (run generation RG1): a run's map of that biome may use it
## (`MapRules.biome`), and so may a biome that borrows from it (`MapRules.borrows`): there it keeps its
## own look, and the biome it stands in gives its foes, its music and its ambience (`BIOME_META`).
## Empty: no biome's.
@export var biome: StringName = &""
## The room kinds it can host (`RoomKind` ids: `fight`, `boss`), as a template a run's map picks for
## a room of that kind. Empty: it is offered for no run (the hub).
@export var kinds: Array[StringName] = []
## How deep in its level it stands (docs/milestones/third-place.md, "Rooms that know how deep they
## stand"): from and to which share of the way from the level's first room (0) to its deepest, the
## boss's (1), counted in bridges, or in rows in a chamber run. So a place can change as it is walked: a
## beach first, a jungle last. The rooms that host a fight must share out the whole way between them
## (`depth_gap`), and so must every kind a chamber row may hold.
@export_range(0.0, 1.0, 0.01) var depth_from: float = 0.0
@export_range(0.0, 1.0, 0.01) var depth_to: float = 1.0
## True for a walkway (connected biomes CB2, docs/milestones/connected-biomes.md, decision 2): a
## template that spans the dark between two rooms' sockets in a biome (a bridge), its own sockets
## (`RoomSocket`) on its edge at its ends. It hosts no room kind and is no room of a run's map.
@export var walkway: bool = false
## True for a seam (the owner, 2026-11-20: a secret room may stand "wall to wall" with another room,
## no bridge): a walkway only as long as the two rooms' dark margins, laid only where a secret room
## stands against another room's wall, the short doorway breaking the cracked wall opens. Never a
## bridge across the void (`MapRules.biome_walkways` leaves it out; `biome_seams` lists it).
@export var seam: bool = false
## True for a walkway laid only from a doorway that names it (`RoomSocket.walkway`), however far it walks
## (`MapRules.longest_bridge`): `MapRules.biome_walkways` leaves it out.
@export var own_way: bool = false
## True for a room laid as its scene has it or mirrored across, never up and down: one whose north is drawn as a wall
## with things on it (a castle's hall). It stands twice in a biome at most, not four times (`PieceShape.mirrorings`).
@export var upright: bool = false
## Seconds after which a downed wizard stands up by itself at full health (the hub: hits hurt there,
## but a fall costs nothing; owner, 2026-11-13). Below 0 (the default): never by itself, only by a
## teammate's revive or the restart. In such a room everyone down starts no restart.
@export var stand_up_after: float = -1.0
## True where a fall into a hole costs a wizard nothing (hub rework HR-H2, question 10: the hub);
## elsewhere it costs `HoleRules.FALL_COST` of its most health (Combat, as the room is entered).
@export var falls_free: bool = false
## The colours of what its walls shed when struck (Feel's surface motes: chips), lightest first:
## light, base, shadow. Empty (the default): sampled from the room's own art (`surface_colors`),
## so new tiles change the chips with no edit here; set it only when the sample looks wrong.
@export var debris_colors: PackedColorArray = PackedColorArray()
## The mote kinds its walls shed when struck (`MoteKind` ids, content/motes; spell-spectacle-2.md,
## S2): a wooden room's splinters where the crypt's walls shed chips. Empty (the default): every
## `surface` kind. In the walls' colours either way.
@export var surface_kinds: Array[StringName] = []
## The colours of its floor, for the floor marks drawn in the floor's own shades (Feel's mark
## layer: a scorch, a crack), lightest first: light, base, shadow. Empty (the default): sampled
## from the room's `Floor` sprite (`floor_colors`); set it only when the sample looks wrong.
@export var floor_mark_colors: PackedColorArray = PackedColorArray()
## The room's light where no spell or torch lights it (Feel's spell light, docs/milestones/
## spell-spectacle.md, P3b): 1.0 (the default) is the room as its art is drawn, below it darker,
## so spells and torches read as the light in it. Only drawn while the "Dynamic lighting" setting is
## on; at most 1.0 (light only brightens past it). Its own part of a world: where the next room's
## differs, the one runs softly into the other (gameplay/feel/room_lights.gd; so `shade`; `air` mixes
## there). Not read of a walkway, which is lit as the room it is nearest.
@export_range(0.0, 1.0, 0.002) var ambient: float = 1.0
## A hall so dark that only what is in light shows (docs/milestones/wizards-castle.md, "Your light"), its
## `ambient` near 0: eyes, the players' rings and warnings are drawn over its dark, small foes' lanes show
## whatever the "Enemy attack warnings" setting (gameplay/feel/dark_halls.gd, lanes.gd), and "Brighter dark halls"
## lightens it (`DarkHallsSetting`). Drawn only: no rule reads it, so nothing in such a room may do harm
## without a warning (no pits). Light falls twice as strong there (`light_fall`), as the dark adds nothing
## to it: a lit candle's floor is as light as another room's. Off (the default): a room as any other.
@export var dark_hall: bool = false
## The colour of the room's dark (docs/milestones/atmosphere.md, A): where no spell or torch lights
## it, a pixel is its art times `ambient` times this, channel by channel, so warm light falls on a
## cool dark. White (the default) is an even dark, as `ambient` alone. Drawn only with spell light.
@export var shade: Color = Color.WHITE
## How softly light falls off in the room: 0 (the default) in the light's hard bands, 1 smoothly to
## nothing at its reach (a lantern in a graveyard's night), between them a mix. The most light and where
## it is reached are the same. Its own part of a world, as `ambient` is. Drawn only with spell light.
@export_range(0.0, 1.0, 0.05) var soft_light: float = 0.0
## How much brighter bodies are drawn than the room's dark leaves them (gameplay/feel/body_lift.gd), so
## foes and players stand out of a night: 1 (the default) as dark as the floor. One over `ambient` is as
## much as it can be worth. Its own part of a world, as `ambient` is. Drawn only with spell light.
@export_range(1.0, 3.0, 0.05) var body_lift: float = 1.0
## How strongly the spells' light shows on its floor, its things and its bodies (gameplay/feel/spell_glow.gd): 1
## (the default) as elsewhere, already evened out for `ambient`; less where the stone is pale, more where it is
## dull, 0 none. Its own part of a world, as `ambient` is. Drawn only with spell light.
@export_range(0.0, 2.0, 0.05) var spell_glow: float = 1.0
## What stands high over it and lets its light down in patches that move slowly (`SlowLight`; atmosphere.md,
## G): branches in the moon, clouds, a low sun. Rooms of one biome share a file beside them. Its own part of a
## world, as `ambient` is. Null (the default): none, its light is even. Drawn only, with spell light.
@export var slow_light: SlowLight = null
## How much of its kind's tint (`RoomKind.light_tint`: a boss's red, a rest's yellow) the room's light
## takes: 1 (the default) all of it, 0 none, for a place whose own colour is its look. Drawn only with
## spell light.
@export_range(0.0, 1.0, 0.05) var kind_tint: float = 1.0
## What drifts in the room's air (docs/milestones/atmosphere.md, B): a `MoteSource` given off over
## the whole room by Feel (gameplay/feel/air_motes.gd), its `rate` the motes a second for every
## AIR_AREA square pixels of the room in view, from anywhere in it, each shown `height` px over a
## point of the floor, thrown its `way` within its `spread`, in its `colours`; its `from`, `at`,
## `size` and the rest of where a source leaves from are neither read nor checked
## (`problems_of_air`). Its kind is usually lit only (`MoteKind.lit_only`: the crypt's dust, seen
## only in a candle's pool, a wizard's light or a passing spell's). Null (the default): nothing
## drifts, the room is as it was. Drawn only.
@export var air: MoteSource = null
## Whether its biome's cover kinds fill its open floor by themselves (ground cover GC2,
## `CoverLayout.of`: each `CoverKind` whose `biomes` names its `biome`). Off: only its fields
## (`CoverField`) put cover in it.
@export var cover_fill: bool = true
## Its music (boss plan OB15, `MusicTrack`; null: silence), played while the room is the one in play
## unless an enemy with music of its own lives (`EnemyBase.music`). Rooms of one biome may share a
## track's file (a `.tres` beside them) or each hold their own.
@export var music: MusicTrack = null
## Its sound under the music (docs/milestones/atmosphere.md, D; `Ambience`): looping layers and
## sounds heard now and then (the crypt's drips and a far rumble, the hub's wind), played quietly
## while the room is in play and faded in and out with it by Feel (gameplay/feel/room_ambience.gd).
## Rooms of one biome share a file beside them. Null (the default): silent, as before. Heard only.
@export var ambience: Ambience = null
## Its low floor mist (docs/milestones/atmosphere.md, F; `RoomMist`): soft and see-through, thin over
## the middle and thicker toward its edges and pits, drifting, parted by bodies and pushed by shots and
## blasts, lit by the spell light (drawn only while the "Dynamic lighting" setting is on: Feel's
## gameplay/feel/mist.gd). Rooms of one biome share a file beside them. Null (the default): no mist,
## the room is as it was. Drawn only.
@export var mist: RoomMist = null
## What stands along its rim, where nobody walks (docs/milestones/crypt-looks.md; `RoomRim`): the broken
## walls and niches of a floating room, laid along its lip by Feel's gameplay/feel/rim_ruins.gd. Rooms of
## one biome share a file beside them. Null (the default): a bare lip. Drawn only.
@export var rim: RoomRim = null
## The low light its standing things throw long shades away from, live (`ShadeLight`; content/rooms/README.md,
## "Long shades"). Rooms of one biome share a file beside them. Null: nothing here throws one, and
## `no_shade_light_because` says why. Drawn only.
@export var shade_light: ShadeLight = null
## Why it names no `shade_light`: every room names one or says this (tests/gameplay/feel/test_lit_shades.gd), so none is
## left out unseen.
@export var no_shade_light_because: String = ""
## The storm over it (docs/milestones/boss-lightning-rod.md; `RoomWeather`): rain, wet slates, and clouds past its
## walls, by Feel's gameplay/feel/storm_weather.gd. Null (the default): none. Drawn only.
@export var weather: RoomWeather = null
## Its props that rise again after they broke, while its fight lasts (`PropRegrowth`; graveyard GY10).
## Null (the default): what breaks stays broken.
@export var regrowth: PropRegrowth = null
## Its tide (`RoomTide`; the beach, BJ1): waves that run in over its floor from one side every so often.
## Null (the default): none.
@export var tide: RoomTide = null
## How its sea looks where its ground is water (`RoomSea`): the surf, its tide's waves and the clear water
## they leave. Null: no surf, and the water every place has.
@export var sea: RoomSea = null
## What its fountain's pool lies in (`RoomBasin`). Null (the default): the cut-stone basin. Drawn only.
@export var basin: RoomBasin = null

## The layout metadata a biome's laid room carries the biome it stands in under (`room_built`'s layout;
## `BiomeMap.biome_id_of`): not its template's `biome` where the room is borrowed.
const BIOME_META: StringName = &"stands_in_biome"
## The share of the most common colour a floor's colour needs to count (a wall's is the art rule's,
## `ArtPixels.MIN_SHARE`): a floor is mostly one colour, its seams and highlights a few pixels in a
## hundred (the crypt's shadow is 7 %, its light 1.4 %).
const FLOOR_MIN_SHARE: float = 0.01
## A `Floor` sprite's metadata: its commonest colours (tools/near_pictures.py writes them; `floor_shades`).
const FLOOR_COLOURS_META: StringName = &"floor_colours"
## The layer of the walls' bodies (as Flow tells the projectile manager).
const WALL_LAYER: int = 1
## The layer of the holes' bodies (hub rework HR-H1, docs/milestones/hub-rework.md, "Holes"): a
## `StaticBody2D` whose `collision_layer` is exactly this, its `RectangleShape2D`s over the cells a
## walking body cannot step into and nothing else minds (shots, sight and gates pass over a hole).
## A body that is also on the wall layer is a wall; where a wall and a hole cover one cell, the wall
## wins (`RoomPlaces.hole_rects`, `RoomGrid.set_holes`).
const HOLE_LAYER: int = 2
## The z of a layout's `Floor` sprite: under Feel's floor marks (one above it) and under the
## bodies (0), so a mark lies on the floor and never over anyone.
const FLOOR_Z: int = -2
## The z of what gives light itself (a body of light, a fire, embers): over the room's dark, under the shots.
const LIT_Z: int = 15
## A biome template's void frame: the dark border round its slab inside its rectangle, in pixels
## (the crypt's rooms: 32; a room's sockets stand on the slab's lip, the frame's inner edge). The
## rooms stand almost wall to wall (the owner, 2026-12-08), so what goes by how far apart two rooms
## are reads their slabs, the rectangles less this.
const VOID_FRAME: float = 32.0
## The floor `air`'s rate is for: a second's motes for every 100 x 100 px of the room in view.
const AIR_AREA: float = 10000.0

## `surface_colors()`, `floor_colors()` and `places()` once worked out (empty until then).
var _surface: PackedColorArray = PackedColorArray()
## Whether `_surface` was sampled (an empty sample too, so a room with no wall art samples once).
var _surface_sampled: bool = false
var _floor: PackedColorArray = PackedColorArray()
var _places: RoomPlaces = null


## How light falls in it, for the light's pass (gameplay/feel/light_apply.gdshaderinc): `soft_light`, and in a
## dark hall 1 more, which is no softer but twice as strong.
func light_fall() -> float:
	return soft_light + (1.0 if dark_hall else 0.0)


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## True when it can host a room of kind `kind_id` in a run (`kinds`).
func hosts(kind_id: StringName) -> bool:
	return kinds.has(kind_id)


## True when it may stand `depth` bridges (or rows) deep in a level whose deepest room stands `end` deep.
func stands_at(depth: int, end: int) -> bool:
	var share: float = float(depth) / float(maxi(end, 1))
	return share >= depth_from and share <= depth_to


## Those of `rooms` that may stand `depth` deep of `end` (`stands_at`), in their order.
static func standing_at(rooms: Array[RoomBase], depth: int, end: int) -> Array[RoomBase]:
	return rooms.filter(func(room: RoomBase) -> bool: return room.stands_at(depth, end))


## The first share of the way fewer than `least` of `rooms` take (-1: all of it is taken by as many).
static func depth_gap(rooms: Array[RoomBase], least: int = 1) -> float:
	# Fewer take it only at the start and just past where one ends.
	var ends: Array[float] = [0.0]
	for room: RoomBase in rooms:
		if room.depth_to < 1.0:
			ends.append(room.depth_to)
	ends.sort()
	for at: float in ends:
		var taking: int = 0
		for room: RoomBase in rooms:
			if room.depth_from <= at and (room.depth_to > at or room.depth_to >= 1.0):
				taking += 1
		if taking < least:
			return at
	return -1.0


## What is wrong with it as a run's template, one line each (empty when it is fine): kinds with no
## biome, a kind twice, a kind not in `known` (the room kinds there are).
func template_problems(known: Array[StringName]) -> PackedStringArray:
	var found := PackedStringArray()
	if not kinds.is_empty() and biome == &"":
		found.append("%s hosts %s but names no biome." % [id, kinds])
	for at in kinds.size():
		if kinds.find(kinds[at]) != at:
			found.append("%s: kind '%s' twice." % [id, kinds[at]])
		elif not known.has(kinds[at]):
			found.append("%s: kind '%s' is no room kind." % [id, kinds[at]])
	if upright and walkway:
		found.append("%s is a walkway and upright: only a room is (RoomBase.upright); a walkway is laid as the doorways it joins stand." % id)
	if depth_from > depth_to:
		found.append("%s stands from %.2f to %.2f of the way (depth_from, depth_to): the first is the lesser." % [id, depth_from, depth_to])
	if music != null:
		found.append_array(music.problems(String(id)))
	if ambience != null:
		found.append_array(ambience.problems(String(id)))
	found.append_array(air_problems())
	if mist != null:
		found.append_array(mist.problems(String(id)))
	if slow_light != null:
		found.append_array(slow_light.problems(String(id)))
	if rim != null:
		found.append_array(rim.problems(String(id)))
	if shade_light != null:
		found.append_array(shade_light.problems(String(id)))
	if weather != null:
		for line: String in weather.problems():
			found.append("%s: %s" % [id, line])
	if regrowth != null:
		found.append_array(regrowth.problems(String(id)))
	if tide != null:
		found.append_array(tide.problems(String(id)))
	if sea != null:
		found.append_array(sea.problems(String(id)))
	if basin != null:
		found.append_array(basin.problems(String(id)))
	return found


## What is wrong with its `air`, one line each (empty when it is fine or there is none).
func air_problems() -> PackedStringArray:
	var found := PackedStringArray()
	for problem in problems_of_air(air):
		found.append("%s's air: %s" % [id, problem])
	return found


## What is wrong with `source` as a room's air (empty when it is fine or null): what it gives off
## (`MoteSource.stream_problems`, with no art to take colours from), never where a source leaves
## from, which the air does not read; and its motes are given off, never standing.
static func problems_of_air(source: MoteSource) -> PackedStringArray:
	var found := PackedStringArray()
	if source == null:
		return found
	found.append_array(source.stream_problems(false))
	if source.stand:
		found.append("the air's motes are given off, never standing")
	return found


## A new instance of its layout (props W8c): its scene, its placements, zones and spawns in it.
## The game builds it once a run and reads what is where from that instance (`RoomPlaces.read`), the
## one it shows. A generated room (M3) overrides it to put pieces together by the run's chance
## (`sim.chance`, the run's seed among its rules, so a joining machine builds the same); with no
## `sim` (tests, tools, a colour sample) it builds its default layout. A fixed room is its scene
## either way. Null with no scene.
func build(_sim: Sim = null) -> Node:
	return scene.instantiate() if scene != null else null


## What is where in it (`RoomPlaces`: spawns, doors, placements, zones, its size), read once from
## its default layout (`build()` with no sim), for tests and tools; the game reads the layout it
## shows.
func places() -> RoomPlaces:
	if _places == null:
		var layout: Node = build()
		_places = RoomPlaces.read(layout)
		if layout != null:
			layout.free()
	return _places


## The colours its walls shed, lightest first (light, base, shadow; always three, a colour
## repeated when the art has fewer): `debris_colors` when set, else sampled once from the art of
## its scene. The sample is the colours of the sprites on its wall bodies (static bodies on the
## wall layer), most common first, leaving out the floor's own colour (the `Floor` sprite's most
## common one), so debris lying on the floor always shows. Empty when there is no art to read.
## `dress` (a Callable of the layout) puts on the art its scene names by path (the near-only ground
## art: a wall's rock face and art are loaded only near a view; Feel's `GroundArt.wear_now`), so the
## sample reads the art as shown.
func surface_colors(dress: Callable = Callable()) -> PackedColorArray:
	if not debris_colors.is_empty():
		return ArtPixels.three(debris_colors)
	if not _surface_sampled and scene != null:
		# Sampled once, an empty sample too (a room with no art on its walls).
		_surface_sampled = true
		var layout: Node = build()
		if dress.is_valid() and layout != null:
			dress.call(layout)
		_surface = ArtPixels.three(sample_surface(layout))
	return _surface


## Whether its floor is laid in slabs, which lift where something goes under them, or is loose and heaps up.
func floor_is_slabs() -> bool:
	return ground_shape != null and ground_shape.data is Dictionary and SLABS.has(StringName(String((ground_shape.data as Dictionary).get("ground", ""))))


## The colours of its floor, lightest first (light, base, shadow; always three, a colour repeated
## when the art has fewer): `floor_mark_colors` when set, else sampled once from the `Floor`
## sprite of its scene, its most common colours as it shows them (times its modulate). Empty
## when there is no art to read.
func floor_colors() -> PackedColorArray:
	if not floor_mark_colors.is_empty():
		return ArtPixels.three(floor_mark_colors)
	if _floor.is_empty() and scene != null:
		_floor = ArtPixels.three(sample_floor(build()))
	return _floor


## The floor colours of the layout `layout` (its `Floor` sprite's, most common first: `floor_shades`); frees it.
static func sample_floor(layout: Node) -> PackedColorArray:
	var found := PackedColorArray()
	if layout == null:
		return found
	var floor_sprite := layout.get_node_or_null("Floor") as Sprite2D
	# As it is shown: a tinted floor's marks are tinted the same.
	var tint: Color = floor_sprite.modulate * floor_sprite.self_modulate if floor_sprite != null else Color.WHITE
	for rgba: int in floor_shades(floor_sprite):
		var colour: Color = Color.hex(rgba) * tint
		colour.a = 1.0
		found.append(colour)
	layout.free()
	return found


## The commonest colours of the picture `floor_sprite` shows (RGBA32), most common first: ArtPixels.SHADES at most, none on
## fewer than FLOOR_MIN_SHARE of the most common's pixels. As its scene says them (FLOOR_COLOURS_META), where the picture is
## loaded only near a view (`NearPicture`); else counted.
static func floor_shades(floor_sprite: Sprite2D) -> PackedInt64Array:
	if floor_sprite == null:
		return PackedInt64Array()
	if floor_sprite.has_meta(FLOOR_COLOURS_META):
		return PackedInt64Array(floor_sprite.get_meta(FLOOR_COLOURS_META) as Array)
	return shades_in(floor_sprite.texture)


## `floor_shades` counted from the pixels of `texture`.
static func shades_in(texture: Texture2D) -> PackedInt64Array:
	var found := PackedInt64Array()
	var counts: Dictionary = ArtPixels.count_colours(texture, {})
	var most: int = 0
	for rgba: int in counts:
		most = maxi(most, int(counts[rgba]))
	while found.size() < ArtPixels.SHADES and not counts.is_empty():
		var top: int = ArtPixels.most_common(counts)
		if float(counts[top]) < float(most) * FLOOR_MIN_SHARE:
			break
		found.append(top)
		counts.erase(top)
	return found


## The wall colours of the layout `layout` (see `surface_colors`), most common first; frees it.
static func sample_surface(layout: Node) -> PackedColorArray:
	var found := PackedColorArray()
	if layout == null:
		return found
	var floor_colours: PackedInt64Array = floor_shades(layout.get_node_or_null("Floor") as Sprite2D)
	var floor_main: int = floor_colours[0] if not floor_colours.is_empty() else -1
	var counts: Dictionary = {}
	for node: Node in layout.find_children("*", "StaticBody2D", true, false):
		if ((node as StaticBody2D).collision_layer & WALL_LAYER) == 0:
			continue
		for child: Node in node.get_children():
			if child is Sprite2D:
				ArtPixels.count_colours((child as Sprite2D).texture, counts)
	layout.free()
	counts.erase(floor_main)
	return ArtPixels.top_colours(counts)

## The world rectangles of a room's static body's enabled rectangle shapes (each turned one as its
## bounding box), read from its nodes: what the projectile manager lays as walls and holes
## (`ProjectileManager.add_wall_body`, `add_hole_body`). The room's own description, read as Flow
## builds its world (perf plan change 4: the world is built outside the tick's steps, T4-8). Made each
## call (a room's walls and holes are laid once a room). The body must be in the tree.
static func shape_rects(body: CollisionObject2D) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for child in body.get_children():
		var shape_node := child as CollisionShape2D
		if shape_node == null or shape_node.disabled:
			continue
		var rectangle := shape_node.shape as RectangleShape2D
		if rectangle == null:
			continue
		var xf: Transform2D = shape_node.global_transform
		var half: Vector2 = rectangle.size * 0.5
		var low: Vector2 = xf * -half
		var high: Vector2 = low
		for corner: Vector2 in [Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]:
			var point: Vector2 = xf * corner
			low = low.min(point)
			high = high.max(point)
		rects.append(Rect2(low, high - low))
	return rects
