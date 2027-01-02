# Tools

## Purpose

Scripts that contributors and Claude run on their own checkout. **Not an area for content PRs:** scripts here run on contributors' machines, so they change only through Claude's PRs or the owner's.

## The tools

- `tools/check.sh`: the same hard rules as CI's `rules` check, on your changes (below).
- `tools/ptest.sh [jobs] [path-regex]`: the Godot unit tests in parallel (needs the pinned Godot from `ci/build/build.sh --quick`); failures explained by `ptest_failures.py`.
- `tools/atlas.py <out>`: the Spell atlas data (`atlas.json`; format in `ci/smbot/clips.py`). Standard library only.
- **Art from rules** (each with `--check`: writes nothing, fails when a file differs from what the rules draw): `staff_art.py` (the curl staff and `art/kit/golden_staff@2x.svg`), `favourite_staff_art.py` (the Favourite carried as a staff), `wellspring_art.py` (the Wellspring: its bowl, its store of mana by level and ripple, its still), `boss_staff_art.py` (the staffs bosses leave: the Broomstick, the Last Word and its face), `face_art.py` (`art/faces/eyes@2x.svg`, `brows@2x.svg`), `head_art.py` (other staff heads), `enemy_art.py` (enemies, on `sprite_rules.py`; an enemy in loose parts from its own file in `enemy_parts/`, with its `places.json`), `broom_art.py` (the Old Broom: his parts, face, strands' still and portrait), `roof_art.py` (the castle's roof: the copper rod, the chimney), `castaway_art.py` (the Castaway: its parts, face, towel, parasol's still and portrait; the parasol by `canopy_art.py`, the same rules as `gameplay/actor/canopy.gdshader`), `weathercock_art.py` (the Lightning Rod: its parts and face), and `redraw_2x.py IN.svg OUT@2x.(svg|png)` (a one-off 2x redraw; `--blocky`, `--detail`). Palette colours are read from docs/STYLE.md. See art/README.md, "Redrawing a sprite at 64x64".
- `tools/font_art.py`: the game's text font from glyph parts to `art/ui/fonts/text.png` (the glyph sheet: every face, its outline and its outline with a shadow) and `text.json` (its metrics), read by `core/display/pixel_font.gd`; `--check`, `--preview out.png`.
- `tools/pixel_grid.py <name>.grid.json...`: a grid of characters to `<name>.svg` (rects, one per run of a colour along a row) and `<name>_motes.svg` (mote points, `*`); `--check`.
- `tools/ground_shape.py <shape file>...`: a room's `<room>_ground.tscn` and its art in `art/grounds/<room>/` from its shape file (with `ground_materials.py`, `ground_walls.py`, `ground_marks.py` for the floor's marks, whose twin is `gameplay/feel/ground/ground_marks.gd`, and, for the pits, `ground_pits.py`, whose twin is `gameplay/feel/ground/ground_pits.gd`); `--check`. The scene holds its 1x floor as its texture and names its 2x floor, glow, rock face and walls' art by path (metadata `ground_art`), which the game loads only for a piece near a view (gameplay/feel/ground/ground_art.gd). **The game draws the same ground:** `gameplay/feel/ground/` (GDScript) and `native/src/ground_kernel.cpp` mirror it, so a change to the drawing is made in all three in the same PR (`tests/gameplay/feel/test_ground_drawing.gd`). A length is `length_of`, never `math.hypot` or `math.dist`. Keep its hot loops cheap (the CI job has 5 minutes). Then run `tools/near_pictures.py`, which names the floor by its path and writes its colours beside it.
- `tools/near_pictures.py [--check]`: the large pictures the rooms' scenes hold, named by path in a `NearPicture` instead, so they are loaded only near a view (content/rooms/README.md).
- `tools/magician_art.py` (`--check`): the Magician, his gloves, hats, stage, curtain, and the card trick's board and table (`art/magician/`), at 2x detail from their own shapes.
- `tools/last_gate_art.py` (`--check`): the way home (`art/last_gate/`): the hole torn in the wizard's floor as it opens, the far room in it, the players' candles and their flames, the planks thrown up. `gameplay/feel/torn_hole.gd` draws them; its frame counts are held to the sheets by `tests/gameplay/feel/test_gather_door_looks.gd`.
- `tools/slow_light_art.py` (`--check`; needs numpy): the slow light's patterns (`art/vfx/slow_light.png`, which repeats without a seam): the branches' shade in red, the clouds' in green. Read by `gameplay/feel/slow_lights.gdshaderinc`.
- `tools/heartwood_art.py` (`--check`): Heartwood's picture (`art/meta/heartwood@2x.png`, kept staffs KS5); `test_heartwood_art.py` fails when it differs.
- `tools/slingshot_art.py` (`--check`): the Sendoff's slingshot and its swinging pouch (`content/props/sendoff_sling/`, kept staffs KS2); `test_slingshot_art.py` fails when a file differs.
- `tools/rack_art.py` (`--check`): the hub's rack (`content/props/staff_rack/`, kept staffs KS4); `test_rack_art.py` fails when it differs, or its hooks are not where the game hangs the staffs.
- `tools/staffsmith_art.py` (`--check`): the Staffsmith's strips, his anvil and his hearth (`content/props/staffsmith/`, docs/milestones/staffsmith.md); `test_staffsmith_art.py` fails when one differs, a frame cuts him off, or the game (`smith_figure.gd`) has other measures.
- `tools/folk_art.py` (`--check`): the hub folk's looks (`content/folk/<id>/look@2x.png`) and what two of them give, each folk in its cage and the cage breaking (`content/props/folk_cage/`), and the rescue room's hung cages and round floor, drawn at 2x detail from their own shapes on `sprite_rules.py` as `prop_art.py` draws the props (meta progression MP8); `test_folk_art.py` fails when a file differs.
- `tools/graveyard_art.py` (`--check`, or names): the graveyard's props (`content/props/`: the tombstones and their stages, the broken staffs, fences, tree, lantern, open grave, the Spade's grave as it is dug, open and filled in) and the Grave Lantern's flame; it also describes the parts of the Fallen Staffs (the same drawing as the stuck staff each looks like) and the Grave Lantern, which `enemy_art.py` writes (`enemy_parts/`), at 2x detail on `sprite_rules.py`; `test_graveyard_art.py` fails when a file differs.
- `tools/graveyard_dusk_art.py` (`--check`, or names): the graveyard's last light (`content/rooms/graveyard/dusk/`: the wood of giant staffs and the sky on one sheet with its places in `wood.json`, their shades, the strips of light, the ghost light) and the giants that stand in a room (`content/props/giant_<head>/`); `test_graveyard_dusk_art.py` fails when they differ.
- `tools/graveyard_dusk.py` (`--check`, or rooms): lays a graveyard room's `<room>.dusk.json` in its scene: the wood and the sky behind it, the strips and shades on its floor (content/rooms/README.md, "The graveyard"); `test_graveyard_dusk.py` fails when a scene differs or a staff stands in a doorway.
- `tools/shore_art.py` (`--check`, or names): the beach's and the jungle's props (`content/props/`: palm, great trunk, rock, sandcastle, shells, fern, broad leaves), in the graveyard's drawing, in the shore's own shades of leaf, wood and stone (`SHORE`) (`test_shore_art.py`).
- `tools/gardens_art.py` (`--check`): the castle gardens' props (`content/props/`: the three hedges in each state, the statue, the lamp, the two bushes) (`test_gardens_art.py`).
- `tools/gardens_flowers_art.py` (`--check`): the flower beds' sheets (`content/cover/<element>_bed/`): every stage of a clump from one drawing (`test_gardens_flowers_art.py`).
- `tools/gardens_lying_art.py` (`--check`): what lies on the gardens' ground (`content/rooms/gardens/lying/`: raked lines, a lamp's light, petals; `content/rooms/gardens/night/`: the castle's windows, dew, the thickets) the shapes the gardens' things throw under the moon (`content/props/*/thrown@2x.png`), and the beds' soil (`art/tilesets/gardens/`) (`test_gardens_lying_art.py`).
- `tools/gardens_rim_art.py` (`--check`): the castle's wall on the gardens' north lip (`content/rooms/gardens/gardens_rim.tres`) (`test_gardens_rim_art.py`).
- `tools/garden_night.py`: what the gardens' tools share: clipped yew, leaves and the moon's light on them; draws no file of its own.
- `tools/shore_lying_art.py` (`--check`, or names): what lies on the beach's sand (`content/rooms/shore/lying/`: dunes, pools, wrack lines, tracks, and a landmark a room), which the floors' bake draws into the floor (`test_shore_lying_art.py`).
- `tools/jungle_lying_art.py` (`--check`, or names): what lies on the jungle's floor (roots, the stump, still water, moss, one shape of sun a room), the leaves, vines and dune grass on the place's rims (`content/rooms/shore/rim/`) and the sun's shafts (`shafts/`) (`test_jungle_lying_art.py`).
- `tools/shore_wreck_art.py`, `tools/shore_places_art.py` (`--check`, or names): the big pictures of the shore's special rooms, wrecks (`content/rooms/shore/wrecks/`: the boat, the ship) and the rest (`places/`: the sail, the dig, the sea cave, the rooted staff, the den, the hollow) (`test_shore_wreck_art.py`, `test_shore_places_art.py`). `tools/shore_pool_art.py` (`--check`): the shore's rock pool, its picture and where the liquid stands in it, a frame a mirroring (`test_shore_pool_art.py`).
- `tools/thicket_art.py` (`--check`, or names): the thicket in every state it has, from one list of leaves (`content/props/thicket/`; `test_thicket_art.py`).
- `tools/shore_paint.py`: the brush those three share (a sheet, noise, leaves, strokes), and their `--check`.
- `tools/crypt_art.py` (`--check`, or names): the crypt's props (the pillars, the burial jar, the crate, with their stages and other drawings, the pillar's roots and the statue), the things laid in its rooms and along their rim (`art/tilesets/crypt/`) and its large floor pieces (`art/grounds/crypt_floor/`), at 2x detail on `sprite_rules.py` (docs/milestones/crypt-looks.md); `test_crypt_art.py` fails when a file differs.
- `tools/crutch_art.py` (`--check`, `--places`): the Crutch and the Cane (`content/bosses/crutch/`), their loose parts, each lying across as the other holds it, their eyes and brows and their portrait, at 2x detail on `sprite_rules.py`; `test_crutch_art.py` fails when a file differs or a part stands elsewhere in its scene.
- `tools/boss_designs/` (`render.py <folder> <module>.<function>.<pose> ...`): the picked looks of the bosses (docs/BOSS-DESIGN.md), a file a boss (`wizard.py` a wizard holding each), a design a function that takes its pose and gives a `Staff` of `sprite_rules.py` parts; `--pieces` writes each loose piece alone and prints its points and hit boxes; `shapes.py` adds round masses, bent limbs and eyes under lids, `finish.py` the finish of wood, sawn wood and steel (grain round an eye, flat planes, no noise; `test_finish.py`), `planes.py` flat planes and placed marks for a mini boss's loose parts (`enemy_parts/`). It writes no game art. `test_boss_designs.py` draws every pose and fails for one that runs off its picture or leaves the palette.
- `tools/shears_art.py` (`--check`): the Shears (`content/bosses/shears/`), the picked design of `boss_designs/shears.py` taken apart into the pieces the game moves; `test_shears_art.py` fails when a file differs.
- `tools/clippings_art.py` (`--check`): the heaps of hedge clippings (`content/props/clippings/`); `test_clippings_art.py` fails when a file differs.
- `tools/ground_fire_art.py` (`--check`): the noises the fire on the ground is read from (`gameplay/feel/ground_fire_grain.png`, `ground_fire_hearths.png`); `test_ground_fire_art.py` fails when one differs.
- `tools/castle_view_art.py` (`--check`): the castle before a huge moon (`content/props/castle_view/`); `test_castle_view_art.py` fails when it differs.
- `tools/kind_icon_art.py` (`--check`): the icons of the kinds of room, `art/room_kinds/icons@2x.png` (every kind drawn at four sizes, the tick of a room done and the mark of a fight first), at 2x detail on `sprite_rules.py`; its test holds every two apart by outline alone.
- `tools/chest_art.py` (`--check`): the reward chests' sheet, `art/chests/chests@2x.png` (every kind at every opening in the four players' colours, the tiers' fittings, the seats' pips, the outlines' silhouettes), at 2x detail on `sprite_rules.py`; its lid is one profile turned about its hinge. `test_chest_art.py` fails when the file differs.
- `tools/first_playthrough.py` and `tools/first_playthrough_tables.py`: many saves played from nothing by the beginner bot, side by side, and their tables (tests/bots/README.md, "The beginner").
- `tools/menu_art` (`python3 tools/menu_art`; `--check`, `--out DIR`): the main menu picture's parts in `art/menu/` (the atlas of its moving things and of the way they face, with `parts.json`, the stones' and noise tiles and the logo; not `still.png`, a capture of the running menu), drawn from shapes with numpy, the watchers from `enemy_parts/` and the cards with the spells' own icons; `test_menu_art.py` fails when a file differs.
- `tools/journey_art` (`python3 tools/journey_art [painting|ink ...]`; `--check`; needs numpy): the journey map's pictures in `art/journey/<style>/`, a package a style, and the road the game walks (`hud/panels/journey/road.json`), both from the one plan, `plan.py`. `test_journey_art.py` fails when a file differs.
- `tools/castle_art` (`python3 tools/castle_art [part of a path]`; `--check`): the castle's floors, walls, things, the wizard walking past, and the run's ending (`art/ending`: his hand, sleeve and face, the shaft) (docs/milestones/wizards-castle.md, CS2, CS4a): `content/rooms/castle/lying`, `wall`, `wax`, `post`, `content/props/castle_*`, `art/castle`, each folder with its `assets.json`. Drawn from shapes with numpy and scipy; `test_castle_art.py` redraws and compares, and is skipped where either is missing.
- `tools/magic_field.py <shape file>...`: a room's magic field (hub awakening HA4, docs/milestones/hub-awakening.md, "The magic field"): for a shape file with a `field` and `places` (the hub), the places' rings of tiny runes painted into its floors at their dim colour and the field's masks (`<room>_ground_field.png`, `@2x`: grey the kind and family, alpha a mote's phase or a rune stroke's offset) written beside them. A pass outside the drawing the game mirrors: `ground_shape.py` calls it as it writes such a room's ground (so its `--check` holds the field too), and a room with a field is never drawn mirrored.
- `tools/ground_dressing.py <shape file>...`: what lies on a room's ground and the light of its lamps, painted into its baked floor (docs/milestones/hub-look.md): a shape file's `dressing` (`paths`, `things`, `lights`; the file's header). `magic_field.py` runs it as the ground is drawn; run by itself it writes the `paths` area's outline into the shape file, then draw the ground again. Tests: `test_ground_dressing.py`.
- `tools/hub_art.py`: the hub's things (props, scenery, starter builds' emblems, flat things), in parts; `prop_art.py` writes them. `tools/prop_shapes.py`: the shapes both draw with.
- `tools/intro_wizard_art.py`: the wizard of the intro, in five frames, and his fingers over what he holds (`art/story/wizard@2x.png`, `wizard_fingers@2x.png`); `--check` compares
- `tools/void_art.py`: the hub's deep void (hub awakening HA6, docs/milestones/hub-awakening.md, "The void"): its far layers' pictures in `art/tilesets/hub/` (the far stars' tile, a quarter of the colossal ring, the rings' glyphs, the far debris' slabs) and the near motes' mask (`void_motes_mask.png`, never drawn: the void off the island's baked floor and rock face, grown by a margin; drawn again after the hub's ground changes); `--check`.
- `tools/platform_hashes.py run | play NAME --build DIR | compare LOG...`: exports and plays recorded runs on Linux, Windows (WSL) and web, naming the first tick, area and members where a platform parts from Linux (`tests/platforms/replay_hashes_runner.gd`). Writes only under `build/`.
- Online: `tools/online_pair.sh [ticks]`, `tools/online_signal.sh`, `tools/online_room.sh [ticks] [runs] [rejoin] [picks] [late] [drop] [door]`, `tools/online_party.sh [ticks]` (Node 22+ for the last three): play the real game across processes and pass when every hash check agreed.
- **The sound tools** ("Sound" below): `tools/sound.py bake | sheet | measure | check`, and `tools/sound_compare.py <id ...> --out DIR` (a sound's files at a git ref, then as they are now, in one `.mp4`).
- `tools/sound_fixtures.py bake | check`: the sound room's fixtures in `tests/sound_room/fixtures/<id>/`.
- **Editor scripts** (`@tool`, allowed only here and in core/; AGENTS.md hard rule 4): `cover_preview.gd` (`CoverPreview`), `prop_stand_in.gd` (`PropStandIn`), `enemy_stand_in.gd` (`EnemyStandIn`), `item_stand_in.gd` (`ItemStandIn`), `socket_preview.gd` (`SocketPreview`). They never run in play: Flow takes them out of the room and reads only their `prop`, `enemy` or `item`.

## Sound

`tools/sound.py bake [recipe, score or id ...]` turns recipes into `.ogg`. A recipe is `<id>.sound.json` in a folder of its own named `<id>` (`audio/sfx/<id>/`, or a content item's `sounds/<id>/`), a track's score `<track>.score.json` under `audio/music/<track>/`, a shared instrument `audio/patches/<name>.patch.json`. It writes in the recipe's folder only: `variants/N.ogg` and `<id>.tres` (one-shot), `<id>.ogg` with a `loop=true` `.import` (held) or `<layer id>.ogg` (a score's layers), and `assets.json`; unchanged audio and existing `.import` files are never rewritten. It places each on its family's level and fails one over its peak (docs/STYLE.md, "Sound"). `check` reads no audio: recipes valid, outputs present with a current `recipe_hash`, no `.ogg` without a recipe unless `origin: human` (`UNRECIPED` stays empty).

**The engine** is `acoustic/`, which `sound.py` reaches through `sound_engine.py`; a recipe's, score's or patch's `version` is 2. Its checks (`sound_schema.py`) need only the standard library.

| In `acoustic/` | What it has |
| --- | --- |
| `recipe.py`, `score.py`, `lines.py` | what a recipe, a score and a written line of music may say (their heads show the format) |
| `materials.py`, `rooms.py`, `instruments.py` | the materials, the rooms, the instruments' keys: data |
| `struck.py`, `bounces.py`, `weather.py`, `paint.py` | the plain sources: a body, a skin, debris; one thing knocking again and again (a fall coming to rest, teeth going by); moving air, water; noise painted to a tone and a fall, a shock front, breaks, a push, chatter (sticking and slipping) |
| `dragged.py` | `dragged`: something heavy hauled over stone, catch by catch, all of it at the pace of its speed (its `stroke` begins at `begins`: 0.5 for a held sound, whose first half second is played before it starts) |
| `swings.py` | things swung and cloth beating: `swing` (an edge passing, its pitch and level from how fast (`speed`, m/s) and thick (`thick`, mm) it is; `edges` for talons), `flaps` (a cloak) |
| `blows.py` | whole blows, turned by `weight`, `sharp`, `dry` and `size`: `impact` (a hit), `shove` (a heave of air), `shot` (a cannon or a whip), `lightning` |
| `sharp.py` | **start an effect here** (docs/STYLE.md, "Sharper and lighter"): `sharp_crack` (one clean break), `sharp_tap` (a light body under it), `sharp_rush` (air going by along a `path` of Hz), `sharp_disc` (a coin), `sharp_flame` (a jet that spits; for fire use `burning.py`), `sharp_spark` (one, or `rate` a second) |
| `burning.py` | fire's voice: `burn_catch` (air taking fire at once, one breath whose highs go first) and, held, `burn_breath` (a low flame that laps about `rate` times a second and never shuts, the deeper the bigger its `depth`, its `hiss` swelling by itself). Never let all of a noise's colours open and shut together: that is a scratch |
| `elements.py` | the elements beside fire: `element_arc` (lightning: spits, `rate` a second; held in `bouts`), `element_gusts` (a storm's wind, its colour going with its strength), `element_drops` (water), `element_chime` (mending: a small bar touched, or `rate` a second) |
| `flying.py` | what flies and streams, as sharp: `fly_beats` (air in beats: wings, a turning blade, a beam held), `fly_snaps` (a run of clean snaps, quickening by `keep`: a spark jumping again, or a saw's teeth with `steel`), `fly_hoop` (a steel ring), `fly_drops` (water flung) |
| `trinkets.py` | small bright things: `chime` (a little bar with a clear note, so notes can climb), `plop` (a gulp or a drop, its note climbing), `passes` (air dragged round a rim, a hush each `turn`; for held sounds, `seconds` a whole number of turns) |
| `staged.py` | big things at work, a row of clean events with silence between: `knocks` (wood or stone, at `snaps` or some a second), `creaks` (timber or rope slipping catch by catch), `sweeps` (a broom's straw, stroke by stroke); a held one has a `round`, the sound's seconds: it comes round the same each time, its first event where the loop starts |
| `fire.py` | fire: `crackle` (wood breaking in runs, silence between) and a little `flame`; its head says how little |
| `wind.py` | `wind_gaps` (past posts, edges and gaps: rooms with walls, ruins) and `wind_open` (over open ground; keep its room dry); both blow `calm` between gusts `last` long, `rate` a second |
| `nature.py` | `splash` (something thrown in; `size`, `spray`), `surge` (waves) |
| `places.py` | what a place does by itself, for ambience: `drip` (one drop; `pitch` its bubble's note, `pool` how deep the water is) and `stirring` (something vast far off, turning: `rate`, `last`, quiet after each and at a loop's end) |
| `void.py` | `hollow`, the black hole's: breaths that swell out of nothing and stop dead; a blow belongs at the end of one |
| `forces.py` | `thrum`, a force held against something: soft low shoves, `rate` a second and never evenly, `bite` how much breaks away under them (a beam) |
| `creature.py` | `throat`, a growl, roar, groan or yelp: `pitch`, `size`, `rough`, `gape` (how wide the mouth opens) |
| `players.py`, `hands.py` | who plays a line and how a hand moves; brass, piano, harp, plucked strings (`pluck`), drums, hides, bells, cymbals |
| `blown.py` | `blown`: each player's own breath, brighter the harder it is; `pipe` a `trombone`, `horn`, `bassoon`, `clarinet` or `flute`. New music takes it before `brass`, whose section is one tone |
| `cello.py`, `strings.py`, `choir.py`, `crowd.py` | a solo cello, a bowed section (and its tremolo, `trembling`, the slowest to bake), single singers, strings or voices far off |
| `space.py`, `dsp.py`, `render.py` | the rooms, the filters and dynamics, and a recipe or score played |
| `pieces.py` | what of the engine a recipe is played by |
| `meter.py`, `samples.py`, `analyse.py` | loudness and peak (held to the plain `sound_meter.py` by a test); rendered samples as the bake handles them; a sound's measurements and spectrogram |

The same recipe gives the same samples (chance comes from `dsp.dice` with named keys, never the clock). **A sound is stale when a piece of the engine it is played by changes, and only then** (`pieces.py`): its hash has the checked recipe as the engine is handed it and the source of every function and value reached from it, the meters that set its level too, so a new source, instrument, room or effect, which is a new row in a table, makes nothing stale, and a change to a shared part names all that use it. A new table of kinds is listed in `pieces.TABLES`. **After changing `acoustic/`** run `python3 tools/test_acoustic_golden.py --write` (numpy; it says which reference sounds moved) and rebake what `sound.py check` names; a rebake that sounds the same rewrites only the hash. CI, which has no numpy, fails when either was forgotten.

### Making a good sound

1. **Say what it is, as a thing:** "a slab of ice cracks and its splinters settle", never "a bright sweep". Write that in `notes`.
2. **Start from its front:** a `sharp_crack` at the very start, a `sharp_tap` for its light body, a `sharp_rush` where air moves, and it may be done. `bolt_hit`, `bolt_cast`, `dash_cast` and `enemy_death` are the owner's picks: copy the nearest. Add what the thing is made of (a `body`, a voice of its element) only where it must be told from another, starting with the front or under it. Two to four layers; the whole blows (`impact`, `shove`, `shot`, `lightning`) are dark and long, for big things, and need a crack over them. Every layer at `gain` 0 is equally loud, so gains are the balance.
3. **Use events, never a steady noise:** a noise that runs on is heard as wind or static. A held sound is bouts with silence between (`chatter`, `breaks`); only a flame (`burn_breath`) laps over a floor that never shuts. A one-shot is one event: no layer swells into the blow or starts louder after it.
4. **Keep it light.** Little below 120 Hz, and as much above 2 kHz as docs/STYLE.md's table asks of its kind. A sound heard many a second also takes a `high` in `master.eq` at 70 to 100 Hz, so twenty of them are no mud.
5. **A little room** (`close` for the fight, `open`, `chamber` or `crypt` for something big; `mix` -14 to -20), and `limit` 13 to 15 so the blow stays a blow.
6. **Variants** come from `vary` (`pitch` 0.05, `time` 0.05); a sound heard all the time also takes `each`.
7. **Measure and compare:** `tools/sound.py measure <id> --pictures DIR` (numbers, and spectrograms), and `sound_compare.py` against main. Every effect passes `tools/sound.py measure --sharp <id>` and aims at its column of docs/STYLE.md's table. Then have someone listen: no number says whether it is good.

**Music:** write a few sections of 8 to 16 bars that differ in who plays, and a `form` that brings the first back changed. Give one line at a time the melody. Mark every line's loudness and move it (`p < f`): the tone opens as it gets louder, and that is most of what sounds alive. Slur by writing notes with no rest between them; put rests where a player would breathe. `breath` 0.02 to 0.05 lets the tempo lean into phrases. Basses and cellos an octave apart, chords spread wide and low, nothing below E1. Pan as an orchestra sits: basses and cellos right, violas and horns left, brass and drums at the back (`send` up).

**A new source** is a function `(layer, n, pitch, time, r) -> samples` in the module it belongs to, a row in `render.SOURCES`, its keys in `recipe.SOURCES`, a reference in `test_acoustic_golden.py` and a test of what it promises in `test_acoustic.py` (`BlockTest`). A new instrument is the same with a row in `instruments.DEFAULTS` and in `players.PLAYERS` (and `players.STRUCK` if it is struck). **Name it as no recipe key is named** (never `high`, `gain` or `seed`): a row is played by whoever says its key.

**How long it takes:** on four cores, everything made so far takes about five minutes; an effect a second or two, a 90-second track one and a half to two minutes.

## Contract

- Tools only read the repository and report, or write the files they are asked for (`atlas.py` its out file, `pixel_grid.py` a grid's SVGs, `font_art.py` the font's sheet and metrics, `ground_shape.py` and `magic_field.py` the named shapes' ground, `void_art.py` the hub's void, `folk_art.py` the folk's looks and their cage's, `graveyard_art.py` the graveyard's props and the Grave Lantern's flame, `crutch_art.py` the Crutch and the Cane, `sound.py bake` each recipe's own folder then Godot's import, `sheet` only outside the repository). They never change anything else, push or open PRs.
- They depend on git and Python 3.10 or newer, standard library only, nothing else (`ptest.sh` also needs bash and the pinned Godot). Drawing the menu's parts (`menu_art`) and rendering a version 2 sound also need numpy (`sound.py bake`, `sheet`, `measure`, `sound_compare.py`); checking one does not, so CI needs none. Only `sound.py bake`, `sheet` and `measure` and `sound_compare.py` need ffmpeg (libvorbis; the video libx264 and aac); a bake without it stops and says what to install; `sound.py check` and every test need only Python (the tests that render version 2 skip themselves without numpy: run them with it after changing `acoustic/`).
- Pipeline Python lives in `ci/smbot/` (owner-only); `check.sh` is a thin wrapper around it.
- They work in any clone with an `origin` remote, and still run on the local copy when they can't fetch.
- Generated art and ground are deterministic: the same inputs give the same bytes.

## Allowed files

`.sh` and `.py` scripts and the editor scripts (`.gd`, with their `.uid` files) (Claude's PRs only) and this README. No binaries, archives or downloaded tools.

## Steps

Run the check from the repository root before every PR:

```sh
tools/check.sh
```

It fetches `origin/main` and checks everything you changed (committed, uncommitted, new) with `python3 -m smbot.rules --base origin/main --worktree`; extra flags are passed on:

- `--author LOGIN`: decides the path rules (default: an outside contributor; `--author 'spellmerge-bot[bot]'` for Claude's wider rules).
- `--format text|github|json`.

Each problem is printed as rule, file and line, what is wrong and how to fix it. Exit 1 on an error, 0 on warnings only or nothing. Empty sandbox placeholders (`.bashrc`, `.gitconfig`, `.idea/`, ...) are skipped.

## Example to copy

`tools/check.sh`: a short POSIX `sh` script that changes to the repository root, fetches `origin/main` and runs the Python module with `PYTHONPATH=ci`.

## Tests

`python3 -m unittest discover -s tools`: `test_slingshot_art.py`, `test_rack_art.py`, `test_staffsmith_art.py`, `test_heartwood_art.py`, `test_near_pictures.py`, `test_atlas.py`, `test_staff_art.py`, `test_favourite_staff_art.py`, `test_wellspring_art.py`, `test_boss_staff_art.py`, `test_face_art.py`, `test_head_art.py`, `test_enemy_art.py`, `test_magician_art.py`, `test_last_gate_art.py`, `test_graveyard_dusk_art.py`, `test_journey_art.py`, `test_graveyard_dusk.py`, `test_broom_art.py`, `test_castaway_art.py`, `test_roof_art.py`, `test_crutch_art.py`, `test_weathercock_art.py`, `test_redraw_2x.py`, `test_pixel_grid.py` (every grid in the repository), `test_font_art.py` (the font's sheet up to date), `test_ground_shape.py` (every shape file up to date), `test_magic_field.py` (the hub's field), `test_ground_dressing.py` (what lies on it and its light), `test_void_art.py` (the hub's deep void), `test_folk_art.py` (the hub folk and their cage), `test_graveyard_art.py` (the graveyard's props and the Fallen Staffs), `test_chest_art.py` (the reward chests), `test_kind_icon_art.py` (the icons of the kinds of room), `test_menu_art.py` (the main menu picture's parts; drawing them needs numpy), `test_boss_designs.py` (the boss designs), `test_ptest_failures.py`, `test_platform_hashes.py`, `test_sound_meter.py`, `test_sound_bake.py`, `test_sound_hashes.py`, `test_sound_fixtures.py`, `test_acoustic.py`, `test_acoustic_golden.py`, `test_acoustic_pieces.py`, `test_sprite_rules.py`, `test_side_by_side.py`, `test_first_playthrough.py`. CI gives them ten minutes in all on two cores, so a slow file names `load_tests = side_by_side.load_tests` (`side_by_side.py`): each of its classes then runs in a process of its own, still told test by test; and a picture several tests look at is drawn once (`files()` in the art tools). Those that render sound need numpy and are skipped without it, in CI too: run them after changing `sound.py` or `acoustic/`.

```sh
tools/check.sh                              # your change, as an outside contributor
tools/check.sh --author 'spellmerge-bot[bot]'  # Claude's own PRs
PYTHONPATH=ci python3 -m unittest discover -s ci/tests -t ci   # the rules' own tests
```

## Rating questions

- Does it only read and report, with no side effects on the checkout or GitHub?
- Does it run with just git and Python 3.10+ (and ffmpeg and numpy, only to bake sound), and keep working offline?
- Does it give the same answer as the `rules` check in CI?

History and reasons: [docs/history/tools-README.md](../docs/history/tools-README.md).
