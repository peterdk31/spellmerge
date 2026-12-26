# Rooms

## Purpose

Room templates, one folder per biome. A room is an arena where the enemies the run's map puts in it are fought, a reward is picked or a story event happens. Base class: `core/base/room_base.gd` (`RoomBase`).

## Contract

- A room is a `.tscn` scene plus a `.tres` on `RoomBase`: `id`, `scene`, `biome`, `kinds` (`fight`, `boss`, `start`, `spellmerger`, `shop`, `fountain`, `treasure`, `secret`, `challenge`, `lair`, `puzzle`; content/room_kinds), `stand_up_after`, `ambient`, `shade`, `soft_light` (light falls off with no steps), `dark_hall` (a hall so dark that a body in it may not be seen: "A dark hall", below), `body_lift` (bodies drawn brighter than the dark leaves them), `kind_tint` (how much of its kind's `light_tint` its light takes: 1 all, 0 none), `air` (a `MoteSource`), `music` (`MusicTrack`; `held_in_dark` waits while the room is dark), `ambience` (`Ambience`; its `dark` bed plays while the room is dark), `mist` (`RoomMist`), `slow_light` (`SlowLight`: what moves slowly over the room and lets its light down, branches, clouds or an evening; none by default, and none under a roof: the crypt, the castle, a cave; the rooms of a biome share one file beside them, `<biome>_slow_light.tres`), `rim` (`RoomRim`: what stands along a floating room's edge), `sea` (`RoomSea`: how the sea along its shore looks; none: the water every place has), `ground_shape`, `cover_fill`, `falls_free`, `seam`, `walkway`, `floor_mark_colors`, `debris_colors`, `surface_kinds`, `tide` (a `RoomTide`: waves from one side; gameplay/tide/README.md; `shore/shore_trial`). A file with no `id` is not a room.
- **A dark hall** (`dark_hall`; docs/milestones/wizards-castle.md; `castle/castle_trial`): `ambient` near nothing, light that comes from things lit in it (`hall_candle`), and Feel draws over the dark what a player must see: every body's eyes, each wizard's ring, every warning (gameplay/feel/README.md, "Dark halls"). Light falls twice as strong there (`light_fall`), as the dark adds nothing to it. No pits in one, and every foe has eyes. A player may have them dim (`DarkHallsSetting`). At most 12 candles a room.
- **The castle's halls** (docs/milestones/wizards-castle.md, CS2; `castle/castle_corridor`, `castle/castle_kitchen`, each a trial run). A plain rectangle of floor; all that is seen of it is laid in `Lying` from `castle/lying/` (marble, tiles, the red runner, dust, his things) and `castle/wall/` (the papered or glazed wall, arches, portraits, hearth, sink, the south board), drawn by `tools/castle_art`. `Lying` is in the group `draws_walls`: its wall is art, so no void shows over it.
  - **They stand upright** (`RoomBase.upright`): their north is drawn as a wall with things on it, so they are laid as drawn or mirrored across, never up and down. Each stands twice in a biome at most, not four times: a place of them needs more rooms.
  - **What stands stops, what lies does not:** the cup, slipper, books, plate towers and candlesticks are props (`content/props/castle_*`): they stop feet and shots and throw a shadow (`blocks_light`, `light_held` 0.65; a candlestick is the light and throws none; `statuses_small`, so a burning tower hides nothing). They name no `shade_light`: every flame here throws its own shadows, and a long shade over those was not seen (tried 2026-12-26). The key, glasses, letters, cutlery, crumbs and spills lie in `Lying`: walked over, shot over, no shadow. A new thing of his picks one of the two and nothing between.
  - **Candle gold and deep red on near-black** are the castle's alone; cold light only at a window slit and the tap. A trail (footprints, the runner, crumbs) leads through each room. Dust stays dull and flat, and what is spilt says what it is by what lies in it (peas and carrots in the soup): never the look of a pool or a warning.
  - **He walks past** behind pictures of the group `wizards_way` (`arch_way`, with `arch_frame` laid over it): `gameplay/feel/passers.gd`. One such wall in the castle is enough.
  - **Eyes that watch:** a node of the group `watching_eyes` in `Decor` with a `Pupils` child, and `Lids` to blink with (`gameplay/feel/watching_eyes.gd`). Sparingly: in these two rooms the portraits and the soup. `Decor` lies under the props, so eyes in a prop would be hidden by it.
  - **Drawn in parts:** a mirrored room moves each picture to its own mirror image's place, unflipped, which takes a thing's parts from each other. So a part names the thing it is moved with, `metadata/moves_with = NodePath("../../Lying/Portrait1")` (a portrait's eyes, a clock's pendulum), and a thing of many parts with an animation is moved as one: `NodePath(".")` (the flap with who stands in it, their shades and the light). `gameplay/feel/ground/mirrored_art.gd`; test `tests/content/rooms/test_castle_mirrored.gd`.
  - **The way in** (CS8a): `castle/castle_doorstep`, outdoors in the gardens' look and light (its `shade_light` is their sun), is the first room of the place; its north doorway names `castle/castle_flap_way`, the way through the cat flap, as long as the front is drawn high, and comes out in `castle/castle_hall`, the Crutch and the Cane's: fully lit, one `shade_light` between its candles, four chess men for the pillars their charge breaks on (`castle_man_*`, nothing breaks them). The front (`castle/door/`, `tools/castle_art/doorstep.py`) is baked but for its middle strip, which lies over who steps in at the flap. Both rooms are `upright`.
  - Alive but no part of the game: `castle/decals/soup_pot.tscn`, `castle/decals/dripping_tap.tscn` (its drop is drawn only and puts no candle out).
- **The castle's Wax Room and Post Room** (CS4a; `castle/castle_wax`, `castle/castle_post`, their own art in `castle/wax/`, `castle/post/`): laid as the two above. The heap of wax and the slide of letters each stand in a notch of the floor's outline, as part of the wall: their picture is in `Decor`, there is no body, so nothing can hit them. The old staff in the heap sleeps in the dark and opens its eyes as the candles round it are lit (`watching_eyes`, `metadata/wakes_by`; gameplay/feel/README.md). A letter comes down the slide now and then (`castle/decals/letter_comes.tscn`). The four places in the box of straw are the four heads a wizard's staff starts with, and the straw round one stirs in a player's colour as that player steps onto it with such a staff (`own_places`; gameplay/feel/README.md).
- **The castle's lit rooms** (docs/milestones/wizards-castle.md, CS4b; `castle/castle_table`, `castle_library`, `castle_cupboard`, `castle_stairs`, each a trial run) follow the halls' rules above, but for the dark: `ambient` 0.44 to 0.56, every flame lit from the start (at most twelve lights), and long shades thrown from what lights the room (`castle/castle_shade.tres`, `shade_light` markers at the hearth, the lamps, the lantern). All are `upright`, with doorways west, east and south, and the Stairs' to the roof north; the edge along the near side is laid open at its doorway.
  - **Alive but no part of the game:** what only loops is an `AnimationPlayer` of its scene (`decals/sitter_feet`, `cupboard_lantern`, `sleepy_clock`). What waits for its time or hears the fight is moved by Feel (`gameplay/feel/room_creatures.gd`): `decals/reaching_hand` (his hand, which feels for its spoon) `decals/sleeping_cat` (its ear flicks at a blast, one eye opens) and `decals/hanging_cloth` (the cloth's foot, all its lengths as one). The hand is the wizard's own, `tools/castle_art/hand.py`. They lie in `Decor`, under every body, shot and warning.
  - **The stairs:** a step is a wall 32 px high (`Walls`, with its art) but for one way up of 128 px, four abreast, filled by what one climbs: the scarf over the first flight, piles of books, by turns right and left, over the second. A shot does not pass a step's front.
  - **The rest room's pool** is the game's own (`fountain` zone), laid on his saucer.
- Rooms are discovered by folder through `core/registry`: no list to edit.
- **The scene is the one place a position is written.** The game builds the layout (`RoomBase.build()`) and reads it (`RoomPlaces.read`), at any depth, in tree order:
  - spawns and doors: `Marker2D`s under `PlayerSpawns` (by seat), `EnemySpawns`, `Doors`, `JoinerSpawns` (by seat);
  - what stands in it: a `RoomPlacement` (core/base), edited as `PropStandIn`, `EnemyStandIn` or `ItemStandIn` (editor scripts in tools/). A new kind of placed thing is a new placement class and data class, nothing in the reader;
  - zones: a `RoomZone` (`zone_name`), for a place that is no thing or a prop the room must not name (the game stands the registry's prop of that role there). A zone means what Flow makes of its name, never anything in `RoomBase`. A thing that means something is a self-contained prop (`PropBase.role`, `PropBase.area_size`) instead;
  - ground cover: a `CoverField` (`kind`, `density`) under a `Cover` node, plus one `CoverPreview` (tools/) to see it in the editor;
  - sockets: `RoomSocket`s (`SocketEast`, ...; on the 32 px grid, facing out, a 64 px mouth, `RoomSocket.MOUTH`), held open by a `pins` rectangle in the shape; a `SocketPreview` (tools/) draws them.
- Places are whole translations: never rotate, skew or scale a node on the way to a place (`RoomPlaces.problems()`).
- The game strips placements, zones and sockets (`RoomPlaces.strip`) and stands the real bodies (`RoomContents`, gameplay/flow). These editor scripts are the only scripts a room's scene holds; never game code.
- Rooms hold layout only. Enemies come from `content/enemies/` through the run's map; never reference other areas directly.
- A room may stand in another biome that borrows it (`MapRules.borrows`; gameplay/run/README.md, "Borrowed rooms"): it keeps its look, and its foes, music and ambience are that biome's.
- A template with `kinds` must name its `biome` (`RoomBase.template_problems`); a room with no kinds (the hub) is offered for no run.
- **How deep it stands** (`RoomBase.depth_from`, `depth_to`; docs/milestones/third-place.md): the share of the way from its level's first room (0) to its boss's (1) it may stand in, in bridges or in a chamber run's rows. The beach's rooms stand first and the jungle's last, with an overlap. The rooms hosting a fight must take all of the way between them, two at any depth (never two neighbours alike), and in a chamber level those with three doorways (a row's rooms have two doors on); a boss's hall stands at its end and a start room at its start. `biome_problems` names what is missing. Unset, a room stands anywhere. A fight room keeps a doorway west and one east: a chamber run's party comes in from the west, mirrored or not.
- Sockets: a fight room has two at least, a boss's hall three (the way in, and up to two onward joins into the next biomes of a world, each barred until the boss falls; the owner, 2026-12-15: the world's main joins leave the boss's room; an unused one stays lip), the start room four. Open floor on each socket's landing, every socket walkable to every other, in all four mirrorings (`PieceShape.problems`). A walkway is never turned, only mirrored.
- A puzzle room (`puzzle`; open-world OW6) marks its board as a `RoomZone` `puzzle_beam` (at least 8 by 6 cells of 32 px) or `puzzle_runes` (at least 5 by 5), on the 32 px grid, its cells' squares clear of walls; a rune grid also a `puzzle_tablet` (the wall tablet's feet) and a `puzzle_reset` (the reset stone), and a `reward` zone where its altar stands (the rewards lie in a row in front of it). Flow lays the puzzle there (gameplay/flow/README.md, "Puzzle rooms"). Examples: `crypt/crypt_puzzle_beam/`, `crypt/crypt_puzzle_runes/`.
- Every crypt room and graveyard room marks a 24 px `RoomZone` `rune` under `Zones`, clear of doorways, props and spawns. A zone `key` is where a dropped key lies.
- Seams (`content/rooms/crypt/seams/`) are laid only between a secret room and the room whose wall it stands against.
- Walkways (`content/rooms/crypt/walkways/`): a biome's generator lays only those walking no further than its `MapRules.longest_bridge` from socket to socket; the crypt's are the 64 px necks `crypt_bridge_64` (west to east) and `crypt_bridge_v64` (north to south), its rooms almost wall to wall (`room_gap` 0; the owner, 2026-12-08). The gardens' may be up to 128 px (`crypt_bridge`, `crypt_bridge_96`, `_v96`, `_v128`: their doorways lie deeper in). The longer straight and the corner walkways are laid as joins between two places alone, and the tests' hand-made maps and the ground drawing's tests use them (a corner is the one polygon outline).
- Space for four: playable and readable with 4 players, room to dodge, no spot to get stuck; every way at least 24 px wide.
- Tiles come from `art/tilesets/`, a shape's ground art from `art/grounds/<room>/`; no art here. The crypt's set pieces there are drawn at 2x detail by `tools/room_art.py` (`<name>@2x`), so a Sprite2D or AnimatedSprite2D showing one has `scale = Vector2(0.5, 0.5)` (`ArtDetail`; a region in its texture's pixels, twice its world size).
- The `Floor` sprite is at `RoomBase.FLOOR_Z` (-2). Walls inside the room block spell light; walls and light-blocking props fit `LightBlockers.MAX` (32) boxes. A crypt room's cobwebs stay at most 6% of its floor.
- Set `debris_colors` / `floor_mark_colors` only when the sample looks wrong, and always on a room whose ground is drawn from a large shape.

### Decoration

What only lies on the ground (dunes, pools, tracks, roots, a patch of sun: content/rooms/shore/lying) goes in a `Lying` node beside `Decor`, at `z_index` -2: plain `Sprite2D`s with no material, frames or flip, every one under all that stands. The floor's bake draws them into the floor (`gameplay/feel/ground/floor_bake.gd`), so they cost a frame nothing, and they do nothing in the game. A mirrored piece moves each by its picture's middle and never flips it, so a shade cast by a thing has that thing's foot in its picture's middle, and every piece is drawn to read right whichever way the room is laid: light from the upper left, and no side that must be the sea's.

Static art is the scene's sprites and tiles, with `mote_source` and `light_spot` nodes. Decor that only reacts to bodies is Feel's (a decor field node in a group, never simulation). Decor that changes the game is one simulation grid of cells placed as a `RoomZone` with data, never an actor per tuft. A torch is an instance of `content/rooms/crypt/decals/torch.tscn` (set only `speed_scale` and start `frame`); candles are `content/rooms/crypt/decals/candles.tscn`.

### Long shades

A room with a low light names it, and what stands there throws a long shade away from it, live: it ends at the floor's edge and at pits, never darkens twice where two meet, and shrinks, goes and comes back with its thing (`gameplay/feel/lit_shades.gd`). Fields only, no script:

- **The room's light**: `shade_light` in its `.tres`, a `ShadeLight` (core/base/shade_light.gd), one file a biome beside its rooms: `colour` (its alpha: how dark), `long` (px of shade for each px a thing is high), `fade` (the share gone at the far end), `soft` (how a box's sides blur along it), and the light's place: `way` (the way the shades fall; in a mirrored room only its sideways part is mirrored, so a light in the north stays there) with `away` (how far off it stands, so they fan out; 0: all one way).
- **Or a point light**: a `Marker2D` in the group `shade_light` in the room's scene, where it burns (a bank of candles), at most four; it is mirrored across with the room, never up and down (it stays in the north), and `way` and `away` are not used.
- **A prop** throws one by `casts` in each of its looks that stands (how high, px), its ground's box or, with `casts_shape`, its own shape (content/props/README.md). In every room it may stand in, so each of those names a light (`tests/gameplay/feel/test_lit_shades.gd`): a room that names none gives it the castle gardens' sun.
- **A plain sprite of the scene** (a great staff at the wall): the group `cast_shade` and `metadata/casts`, how high it stands; its own shape, from its bottom middle.
- A thing with a light of its own that moves (one who walks past a lamp): code sets `CastShade.light`, in a room with a `shade_light`.
- Bake no shade in `Lying` for a thing that casts one: the two would darken twice.

```
[node name="CandleBank" type="Marker2D" parent="Decor" groups=["shade_light"]]
position = Vector2(320, 40)
```

### How dark a room is

A design choice of each room, never a test's: its ground's colours, `ambient`, `shade` and `body_lift` (1: bodies as dark as the floor). The owner, 2026-12-22: "Don't add that darkness test. Later on we might have a completely dark room, where only enemies eyes can be seen. So a player will have to light up the room if he wants to see things".

## The hub

`content/rooms/hub/` (`hub.tscn`, `hub.tres`, `hub.shape.json`; docs/milestones/hub-awakening.md) is the Landing at the bottom of the shaft (docs/STORY.md, canon 4), drawn as **the Lost and Found** (docs/milestones/hub-look.md: a camp the dropped staffs built out of what fell after them): **a small island**, one rough outline of about 25 by 17 tiles in a room of 1600 by 1088, its floor moss (`landing_moss`) with a flagged square round the circle, a hearth and trodden paths to every place, its coast's magic seam round it (`content/edges/landing`), no rifts, no cover. What lies flat on it and the light of its lamps are baked into its floor (`dressing` in the shape file, `tools/ground_dressing.py`); what stands on it and is no prop is **`Scenery`**, plain sprites drawn among the bodies by their feet (the scene's root and `Scenery` sort by y): never solid, so a big one stands on the coast's lip, where nobody walks behind it. Feel brings some of it to life by its groups (gameplay/feel, `hub_life.gd`). Its places: **the Runekeeper** (`content/props/runekeeper`, the role `guide`) in the landing's middle, north of the circle, the four player spawns along the landing's south side; **the great rune circle** (`content/props/rune_circle`, the role `run_start`) in the middle, where the party stands to set off; **the Armory**, a 2 by 2 block of four stands to the west; the training ring's dummies to the east; the campfire (unlit) to the south-west, off the shadow the circle throws from the Runekeeper (its fire ring stops at the circle) and the altar to the south-east, the joiners' spawns between them. **The magic field** is the floor itself: tens of thousands of hidden motes, a faint shimmer at rest, woken by walking and spells, and a faint **ring of tiny runes** round each place, painted from a mask `tools/magic_field.py` writes from the shape's `places` and `field` (gameplay/feel's `hub_field.gd` draws it). **The rune rings are provisional** (the owner, 2026-12-03): they may be removed, which is the shape's `places` rings and one branch of the shader, never the motes. Round the island is **the deep void**: parallax layers of stars, two huge turning rune rings, drifting slabs and motes (`Void`, drawn by `tools/void_art.py`). **The awakening:** every landing is dark, only the staffs' eyes and the Runekeeper's showing; three hits on the Runekeeper send three pulses, the third lighting the whole island, the circle and the campfire (its states, `HubRules` in gameplay/flow; the dark, the rings and the reveal in gameplay/feel), and the game's intro ends in that same dark (`gameplay/flow/intro.gd`). Nothing waits for the dark: a party that never hits the Runekeeper starts a run from the asleep circle as fast as ever.

**The coast sockets** (meta progression MP7, docs/milestones/meta-progression.md, "Hub folk and islets"): the first island offers six (`CoastSocket`s `Coast1` to `Coast6` at the hub scene's top level, numbered 0 to 5, each a few pixels inside the coast and facing out: west, three north, east and south), where an islet's bridge of runes meets it. The islets themselves are content of their own, one folder each (content/islets/README.md).

## The castle gardens

`content/rooms/gardens/` (docs/milestones/castle-gardens.md; the look, CG3): eight fight rooms, each with one idea: `gardens_crossing` (two walks meeting at the wizard's statue, a bed on each way in), `gardens_long_walk` (two beds right across one lane), `gardens_maze` (tall hedges, one of them half clipped), `gardens_avenue` (a lane between four ranks of bushes to the statue), `gardens_kitchen` (eight beds in two rows), `gardens_knot` (low hedges only), `gardens_corner` (a walk that bends twice behind hedges), `gardens_pond` (feet go round the water, shots over it); a rest (`gardens_rest`, the Gardener's Bench) and a room of its own for each special kind (`gardens_fountain`, `gardens_shop`, `gardens_spellmerger`, `gardens_challenge`), three for treasure (`gardens_arbour`, `gardens_tools`, `gardens_terrace`) and two secret (`gardens_nook`, `gardens_hollow`), each with the size, sockets and zones of the graveyard's room of its kind. They are the fourth level of the chamber runs (`chambers`, `chambers_long`; `gardens_chambers` is that level alone) and the world run's fourth place. `gardens_trial` is the developer menu's. How a room of the gardens is dressed:

- **Everything is straight or a clean curve, and no two rooms have one outline** (decided 2026-12-25): a cut corner, a step, a round end, by the shape's `points`; only the crossing is a plain rectangle. Its areas are rectangles, but the pond's round place: `lawn` with a stripe of `lawn_light` every 64 units, 32 wide; the walks a `garden_kerb` area 3 units wider all round under a `raked_gravel` one; `edge` `garden_edge`, with 64 units round the floor for its glow (the trial, older, has 40).
- **What lies is baked** (`Lying`, above; `gardens/lying/`): `rake` tiles along the walks (64 units; `rake_short`, 8, for what is left, so none lies over another), `rake_square` where they meet, a bed's soil (`art/tilesets/gardens/bed_*`), a `lamp_light` and a shade under each thing but a hedge, a low wall, the pond and the bench. Shades, lights, dew and thickets are in the group `on_floor` (`FloorBake.ON_FLOOR`), so none lies on the void beside the floor. A shade's thing has its foot in the picture's middle, so it goes where the prop is, mirrored or not. Two baked shades never lie over each other (they would darken twice).
- **The castle's windows** (docs/milestones/castle-gardens.md, "He is watching"; decided 2026-12-25): `window_pair`, `window_pair_short`, `window_lancet`, `window_rose` (`gardens/night/`: wide pictures only a bake draws, kept off the shared texture pages), one to four in a room, over the walks' raked lines and under the beds and the shades, each with a `light_spot` of its own in `Decor`. A window's picture is whole, so it lies right however the room is mirrored (its middle moves; it is never flipped). Put the biggest where the eye should go, clear of statues.
- **The wizard's shadow** stands in a `window_great` or `window_great_short` in the group `wizards_window` (`gameplay/feel/window_watchers.gd` finds it): at most one a room, in a few rooms only, and nothing tall before it. In the group `wizard_comes` as well (the Rake's lawn, the Shears's hall) he is not there until a boss wakes in the room.
- **The Rake's lawn** (`rake_lawn`; the owner's picks, 2026-12-25): a hedge cut to an L in each corner, the wizard's statue between two lamps at the far (north) end, the beds where they were. The lanes behind the corners stay open at both ends and 28 units wide or more, for the Rake is 18; and 100 by 100 units in the middle stay flat and dark, with nothing on them (`content/bosses/rake/test_rake_fight.gd` checks that it finds its way round every corner in play, and that nothing stands or shines in the middle; it does not measure the lanes).
- **One neglected corner in each room**: a `thicket_deep` in the corner, then `thicket_along` (a north or south edge), `thicket_up` (a west or east one), `thicket_strays`, `thicket_ivy` (at a lamp's foot) and `thicket_thorns`, three pieces or more that touch, in an order no other room has; half over the edge is right (`on_floor` cuts them), and all keep off every bed and doorway; and often a `garden_lamp_dead` in place of the `garden_lamp` there (its `lamp_light` goes, its shade stays). A `dew` or two on the open lawn.
- **The light**: `ambient` 0.6, `body_lift` 1.55 so bodies stay clear of the dark ground, a `light_spot` in the middle of each bed in its element's colour. `rim` is `gardens_rim.tres`, the castle's wall on the north lip (`boss_shears` has none: `castle_view` comes up there).
- **Potted bushes stand in twos and threes**, 68 units or more apart so their shades lie clear: one of them may be a foe that waits (the Topiary). Closer ones, 44 apart in a rank, take one shade for the whole rank (`shade_bush_cone_2`, `shade_bush_cone_3`).
- **One small untidy thing in each room** (decided 2026-12-25: nobody has kept the garden since the Shears was thrown out): `fallen_pot`, `left_rake`, `weeds`, `weeds_b`, or a `hedge_ladder` in place of a `hedge_wide`.
- **A hedge's shade is live** (`PropStateLook.casts`, `gameplay/feel/cast_shades.gd`), so it shortens as the Shears cuts it. Place the hedge and nothing else; hedges in a row, at a corner or of any length share one shade with no darker seam. Keep it clear of the baked ones (`test_gardens_rooms.gd` checks, in all four mirrorings: a hedge's ground is mirrored with it, `PropBase.mirrors_ground`, so a corner stays closed).
- **A flower bed**: its soil, a `<element>_bed_rim` field over the whole of it and a `<element>_bed` one 16 units inside. No sign: the flowers say their element.

## The shore's special rooms

`content/rooms/shore/`, the Lost Shore's own (the owner, 2026-12-26), each with the size, doorways and zones of the graveyard's room of its kind, so it stands wherever that one does. The Magician's and the puzzle rooms, and the bridges, are still the crypt's (`MapRules.borrows`). Each tells one thing of the shore the wizards' cast-off staffs wash up on, by one big picture no other room has:

| Room | Kind | What it tells |
|---|---|---|
| `shore_shop` | shop | a rowing boat dragged up the sand, the goods on cloths over its benches |
| `shore_fountain` | fountain | an old basin the tide fills, shells laid round it one for each tide, its water running to the sea |
| `shore_challenge` | challenge | a ship's great blue sail down over the sand, a moon sewn on it |
| `shore_dig` | treasure | a pit dug where somebody's map said to, two steps down to a great old staff's head |
| `shore_cave` | treasure | a cave lit from under its water |
| `jungle_rooted` | treasure | a cast-off staff that took root in the one hole in the roof, and blossoms |
| `jungle_spellmerger` | Spellmerger | a ship far inland, the sun through its boards, the stone where its mast stood |
| `jungle_den` | secret | somebody lives here, and is out |
| `jungle_roots` | secret | the hollow under a great tree, lit by mushrooms |

- **The pictures** are `wrecks/` (`tools/shore_wreck_art.py`) and `places/` (`tools/shore_places_art.py`). Most lie (`Lying`, baked into the floor); what stands is on the north lip (`NorthWall`, in `north_side`). They are kept off the shared pages (`SharedPageTask.SKIP_DIRS`).
- **A mirrored room moves pieces and never turns them over,** so the big picture lies in the room's middle, the goods' cloths lie the same to both sides of it, and nothing that lies has to join another piece. What has a light of its own (the den's fire) is a piece of its own, so it moves with its light. Water that runs out of the room is ground (`areas`), which is mirrored whole.
- **`jungle_spellmerger` and `jungle_rooted` are `upright`:** laid up and down, their ferns would stand before the ship's side and the staff. The others are laid all four ways.
- **Nothing stands before what a room is for.** Palms and other tall props stay out; `tests/content/rooms/test_shore_special_rooms.gd` checks the goods, the pool, the chests, the portal and the rune in every mirroring.
- **Light:** the beach's has short hard shades (`noon_shades.tres`), the rooted staff's a soft one (`jungle_shades.tres`). The cave and the hollow have no slow light: no cloud and no branch is over them. The jungle's rooms and the cave have `rim/vines_rim.tres`, a rim with no leaves, which would stand before what is on their north lip.

## The crypt

`content/rooms/crypt/` (docs/milestones/crypt-looks.md, "The candle bank"): pale, bone-coloured stone (`tomb_*` grounds, `tomb_edge`, `tomb_pit`, the palette's Tomb), what is left of a tall wall on the north lip, vaults under the south lip (the shared `crypt_rim.tres`), and one great light. How a room is dressed, checked over every room by `tests/content/rooms/test_crypt_look.gd`:

- **One light on the north lip.** Most rooms: a **bank of candles** (`Bank`, `z_index` -2), pieces of `decals/bank_low`, `bank_mid`, `bank_high` (each with a `_b`) and `bank_out` (burnt out) side by side, 40 px each, their feet at y 45 (34 in an alcove). The start, treasure and Spellmerger rooms: **racks of old staffs** (`rack_*`) either side of the door. The **strongroom's** door: once, in `crypt_lair`, barred, so it is not taken for a way out.
- **The wall** (`NorthWall`, `z_index` -3, so the slab's lip covers its foot and a room to the north covers its top): pieces of `art/grounds/crypt_floor/` (`niche_*` behind a bank, `wall_*`), their middles at y -8 (-28 in an alcove). Between the pieces is dark: a few, not a row.
- **It stays in the north** in every mirroring: `NorthWall`, `Bank`, `Lying` (the bank's light and wax) and whatever small thing belongs to them are in the group `north_side` (`gameplay/feel/ground/mirrored_art.gd`: mirrored across only). So they stand on the south lip's outline when a room is laid mirrored top to bottom: a bank keeps 44 px and a wall 32 px from the middle of every north **and south** doorway, and floor lies before it at both lips.
- **It throws the long shades** ("Long shades" above): a `ShadeLight` marker (group `shade_light`) in the middle of each burning bank, and `shade_light = crypt_shades.tres` in the room's `.tres`; the pillars, broken pillars, jars and dust heaps say how high they stand. A room with no pillar has a thing of its own before its bank for it, no two alike (a statue, urns, a staff frame, chains, a coffin lid, crates; the group `cast_shade` and `metadata/casts`), at the lip, its shade off what the room is for (its puzzle, goods or pool).
- **An alcove** is a rough box in the shape's `outlines`, over the bank (12 px wider at each end) from y 72 up to y 12, and the same at the south lip, which is the bank's when the room is mirrored. Sockets, spawns, zones and cover do not move for it.
- **The light:** a `light_spot` at the bank's foot and its fan on the floor (`bank_light*`, under `Lying`, in the group `on_floor`, so it is baked into the floor and costs no frame).
- **Its own idea.** Where the bank stands, how long and high, what is dark, and one thing that tells of somebody (a snuffer dropped by dead candles, a ladder, a tally on the floor, a bucket of stubs). At most one small candle decal elsewhere, no shaft of light, and small things (bones, books, rubble) only in twos and threes; what is part of the floor (a drain, an inlay, a nest) may lie alone. No evenly spread litter.
- **`FloorKept`**: markers where decoration once stood by the lip. The frame's `clear` pushes the floor out round them (as round `Decor`), so dressing a room anew does not move its edge walls, which are play. Take out a piece of `Decor` near the lip and leave a marker for it.
- **Flames** are one strip a piece, on the place's shared page with its rails; the wall, the racks and other big pictures are kept off that page (`tests/core/test_shared_pages.gd`).

## The graveyard

`content/rooms/graveyard/` (docs/milestones/graveyard.md, GY8), the run's second level: a rest (`grave_rest`), a boss's hall (`boss_mourner`) and eight fight rooms, each playing another way: `grave_rows` (cover in rows by a path), `grave_plot` (a fenced plot with two gaps), `grave_open` (open ground round three graves), `grave_grove` (trees nothing breaks), `grave_lanes` (three lanes between fences), `grave_corner` (all the cover in one corner), `grave_neck` (two yards and a neck), `grave_ring` (a round clearing). The special rooms of its own, one of each kind, each with the size, sockets and zones of the crypt's room of that kind: `grave_shop`, `grave_spellmerger`, `grave_fountain`, `grave_challenge`; and treasure and secret rooms ("Its chest rooms" below). Every other kind of room is the crypt's, borrowed. It is the last light of an evening ("The last light" below), dark (the owner, 2026-12-22: "Darker and moodier"): `ambient` 0.55 with a violet `shade`, `soft_light`, bodies lifted by `body_lift` 1.7, and the lanterns' cold blue for its accent. All share one light, shade, mist, air and ambience; the fight rooms play the calm `graveyard_rooms`, the hall its boss's track.

- **The last light** (the owner's pick, 2026-12-26; docs/milestones/graveyard.md, "The last light"): the sun has just set behind a wood of giant dead staffs along the north edge. Pale violet light falls between them in long strips over the graves, and the great ones throw long shades. Each room says its own in `<room>.dusk.json` beside it (its keys: `tools/graveyard_dusk.py`), and `python3 tools/graveyard_dusk.py <room>` lays it in the scene: the wood and the sky under the node `Behind`, below the floor, and the strips and shades (`Dusk*`) in `Lying`, baked into the floor, so none of it costs a frame anything but the few sprites past the edge. All draw on shared pictures (`content/rooms/graveyard/dusk/`, `tools/graveyard_dusk_art.py`), so a room adds no picture of its own.
  - **Every room has one idea** (`about` in its file): which staffs stand behind it, where the strips fall, one landmark. Not two alike, and few big shapes rather than many small ones.
  - **Four rooms have a giant inside**, in a bay of the north edge: the prop `giant_<head>` as the node `Giant`, half as tall again as the wood (`grave_ring`, `grave_lanes`, `grave_neck`, `grave_plot`); it is solid, and stops shots at its foot. Only its foot is the prop (no taller than hides a body for a moment); the rest is `BehindGiant` (`giant` in the file), behind the floor with the wood. Laid upside down, the bay is in the south, where a whole giant would hide what passes behind it: there the rest lies under the floor and the foot stands alone, a broken stump. **One room alone faces a light:** the fountain's giant still holds a ghost light (`ghost`, `rays`), and the room has no sun.
  - **Small brown foes must stand out in the darkest middle** (the owner, 2026-12-26: "Yes, make small foes clearer"): a room whose middle no strip reaches has its floor a little paler there (`lifts`; the nodes `Lift*`), under the strips and the shades, which stay as strong. A matter for the eye, in a fight; no rule or test says how bright a room is.
  - **Its slow light** (`graveyard_slow_light.tres`, in every room: all lie under the open sky) is wide and faint, so it breaks up neither the strips nor the giants' shades.
  - **The sun stays in the north however a room is laid:** a mirrored room's other art moves, this does not (`tests/content/rooms/test_graveyard_dusk.gd`). So no near staff stands before a north or a south doorway, on either side (`tools/test_graveyard_dusk.py`). A bay and its giant do move with the room.
  - **What stands in a room throws its long shade live** ("Long shades" above; one look for the biome, `graveyard_shade.tres`), away from the marker `Sun` the tool puts under `Behind`, which stays with the strips in every mirroring (a `way` would swap sides with the room). So `casts` on a new prop is all it needs; the wood's shades alone are baked.
  - **No gold and no red on the floor** (the castle's, and the warnings' colours); the strips are dim enough for small shots to stand out on them.
  - Stones stand unevenly by their art (`tombstone_leaning`, `_tilted`: the same cover), but where a room's idea is its rows.
- **No crosses, no real religion.** An open grave is flat decor: nobody falls in one. The graveyard's one hole is the gap round an island ("An island across a gap").
- **A piece mirrored up and down keeps its feet's place,** its drawing and footprint still going up from there, so a side fence (`iron_fence_side`, 62 px up from its feet) no longer meets the fences it met: wall a place in with `iron_fence` rows from lip to lip, the lip pinned straight where they end (`grave_challenge`). Nothing tall stands just below what must be read, in any mirroring (`grave_shop`'s altars).
- **A room under a storm** names a `RoomWeather` (`RoomBase.weather`, a `storm.tres` beside it): rain, wet slates, puddles, and the clouds past its walls. The castle's roof is the example.
- **The hall's tombstones rise again** (`RoomBase.regrowth`, core/base/prop_regrowth.gd) 24 s after they break, one at a time, while its fight lasts. The other rooms' stay broken.
- **Its chest rooms**, with the sizes and doorways of the crypt's they stand for, so a map has the same shapes to lay: treasure (and a pocket's last room) `grave_tomb` (a family's stones, two graves dug open), `grave_sunken` (a plot behind an iron fence), `grave_hollow` (under a bare tree); secret `grave_walled` (an open grave hidden among other graves' stones), `grave_hut` (a gravedigger's hut's floor, the prop `hut_floor`). Nothing stands in front of a chest in any mirroring (they lie in a row under the room's middle or its `reward` zone, the row itself never mirrored: `SpecialPlaces.reward_spots`), and each room's `portal` zone (a rift in a secret room, the way out of a pocket's last one) keeps off them and off its props.
- **Its mini boss's lair** is `grave_dug`, the Spade's: a neat, open lawn with one grave dug as you come in (decor: the Spade digs its own). It is kept clear so there is ground to dig wherever the fight goes.
- **The hall's numbers are its boss's fight's** (`tests/content/rooms/test_graveyard_rooms.gd`): eight tombstones, twelve broken staffs by role (six to be raised at the sides, three to hold, three lying), and how far from the boss's heart the raised ones stand (`RAISED_LEAST` there).

## A room's ground from a shape

A room may draw its floor from `<room>.shape.json` beside its scene: `size`, `outlines` (or a `frame`, a hall inside walls: `inset`, `corner`, `rough`, `wander`, `pins`, `bays`, `clear`; or polygon `points`), `cracks`, `pits` (each may name what sticks out of its `shaft`: content/edges/README.md), `areas`, `marks` (paths, stains, odd slabs, inlays, roots: content/grounds/README.md), `edge` (content/edges), `pit_edge`, `ground` (content/grounds), `void`. `python3 tools/ground_shape.py <shape file>` writes `<room>_ground.tscn` (instanced as `Floor`, with its walls, holes, rock face, glow and `MoteSource` lines) and its art in `art/grounds/<room>/`. A new ground's `_ground_floor@2x.png` and `_ground_under@2x.png` are imported as images: copy another ground's `.import` of the same name without its `uid` line, or set "Import As: Image" in the editor.

- **Never edit a ground scene by hand:** edit the shape and draw it again. `python3 -m unittest discover -s tools` fails when a shape, the room's placements, edge style, ground or generator changed since.
- A room whose `.tres` names `ground_shape` is drawn again by the game as Flow lays it out, mirrored or not (gameplay/feel/README.md, "The ground, drawn as a room is laid out"); a new room drawn from a shape must name it.
- A floating room (edge style `tomb_edge` or `crypt_edge`, `void` a wall) hangs in the world's void; a biome's room, bridge or seam places no backdrop of its own.
- **Holes:** a `StaticBody2D` whose `collision_layer` is exactly `RoomBase.HOLE_LAYER` (2), with `RectangleShape2D`s over the cells (`RoomPlaces.hole_rects`); a wall wins over a hole. Outside a room with holes is a hole too. A spawn, door or placement over a hole is a problem. Falls: `Actor` (gameplay/actor/README.md), `HoleRules` (core/base).

## An island across a gap

A fight room may have an island no walk reaches, always extra, with something worth it on it (docs/milestones/across-the-void.md; the owner, 2026-12-23): `arena_07`, `arena_08`, `arena_09`, `arena_17`, `grave_corner`, `grave_neck`. What it holds is rolled from content/isles; Flow's `Isles` wards it till the room is cleared, then opens it, and its plate raises a bridge for everyone. To add one to a room:

- **Four zones** (`RoomZone`; `IsleKind.ZONES`): `isle` (the box round it on the 8 px grid, a cell past its lip each way: every floor cell in it is warded, so none may lie outside), `isle_gifts` (the square its things lie round), `isle_plate` and `isle_bridge` (over the gap, from floor to floor, 32 px wide). All four or none.
- **The gap** is the last of the shape's `pits` (`pit_edge` `tomb_pit` in the crypt), **56 px** wide (`tests/content/rooms/test_isles_drawn.gd` allows 48 to 64), rough as any edge. It names what sticks out of its shaft (`shaft`, with a `centre`: content/edges/README.md), and its room's mist has `pit_share` 0, or the gap greys over and reads as floor. Spawns, props, sockets and the `rune` zone stay on the room's side; no door needs the island. Never in a boss's hall.
- About one room in six of a run has one: count them before adding more.

### Ways across a gap

What carries a wizard over, from its lip (`tests/content/rooms/test_ways_across.gd` plays each with its real card, mover and falls, at 48, 56 and 64 px):

| Way | Reach | Over 56 px |
| --- | --- | --- |
| Hover (Trailing Hem always, Thistledown 4 s) | 90 px a second | yes; one that ends over the gap falls |
| Dash | 81 px | yes (not over 72) |
| Leap | 96 px | yes |
| Teleport | 96 px | yes |
| Swap | its charm flies 150 px | yes, with a foe or a friend across: the two trade places, so it takes nobody else over |
| Portal | its exit 160 px ahead | yes, opened a step back from the lip (from the lip itself its mouth opens over the gap) |
| Recoil | 24 px each | three of them do, one or two drop you in |
| A Heavy hit's shove (a foe's; none is left when an island opens) | about 100 px | yes |
| Any other hit's shove | 24 px at most, a javelin's 68 | no: it leaves you at the lip or drops you in |
| Lob | the shot's, not its caster's | no |
| Possess | the possessed body walks on its own feet, and yours stays | only a body that hovers or has a way of its own |
| Walking | | no: it stops at the lip |

A fall costs what any fall costs (`HoleRules`): a fifth of the most health, back on the last ground.

## Allowed files

`.tscn` (text), `.tres`, a room's `<room>.shape.json`, plus `.uid` and `.license` files. Limit: 1 MB per file. Rooms hold layout only and carry no game scripts (their placements and zones, editor scripts, aside); a ground's art is in `art/grounds/<room>/`.

## Steps

1. Copy the example room into the right biome folder (a folder of its own) and rename it.
2. Edit its shape and draw the ground; place spawns, doors, sockets, props, the `rune` zone and cover fields in the editor.
3. Edit the `.tres` values. Commit the `.uid` files Godot creates.
4. Run the checks below, then open a PR with a screenshot of the room.

## Example to copy

`content/rooms/crypt/arena_01.tscn`, `arena_01.tres` and `arena_01.shape.json` ("Crypt antechamber"): a floating room, 640×384 px, its ground drawn from the shape (`python3 tools/ground_shape.py content/rooms/crypt/arena_01.shape.json`, never `arena_01_ground.tscn`), pillars as `crypt_pillar` `PropStandIn`s under `Props`, sockets on all four lips, four player spawns, six enemy spawns, `Doors` entry and exit, candles and the shared light shaft (`content/rooms/decor/`), two cobweb fields. A boss's hall (`crypt/boss_broom/`) belongs to its boss and is deleted with it.

## Tests

Every template is checked by itself (`RoomScan.templates`, `tests/content/rooms/room_scan.gd`): `tests/content/rooms/test_template_layout.gd`, `test_template_art.gd`, `test_template_torches.gd`, `test_room_templates.gd`, `test_room_places.gd`, `test_room_sockets.gd`, `test_room_cover.gd`, `test_rune_zones.gd`, `test_crypt_fight_set.gd`, `test_hub_data.gd`, `test_<id>_data.gd`; `tests/content/runs/test_runs.gd`, `tests/gameplay/ai/test_ai_pit_rooms.gd`, `tests/gameplay/feel/test_shadows.gd`, `test_marks.gd`, `test_ground_drawing.gd`; screenshots `tests/screenshots/shot_rooms.gd`, `shot_cover.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

Besides the general review:

- Is there space for 4 players to move and dodge?
- Are doors and spawns valid and reachable?
- Is it interesting to fight in (cover, hazards, flow) without hiding enemies from view?

History and reasons: [docs/history/content-rooms-README.md](../../docs/history/content-rooms-README.md).
