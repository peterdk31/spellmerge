# Style

The art rules for Spellmerge, written so a person, an agent or a script can check an asset against them. The vision is in [DESIGN.md](DESIGN.md) (pillar 4, "Readable chaos"); the plan is in [PLAN.md](PLAN.md) ("Art and music").

**Status: chosen.** Every character is a living staff ([milestones/M2-living-staffs.md](milestones/M2-living-staffs.md)): a player a floating staff with cartoon eyes and brows, an enemy (a stray) a meaner staff with glowing eyes; the robed wizard is the villain. Art is redrawn at **64×64 a 32-unit cell, the same size on screen, in a 1280×720 picture** (the owner's decision of 2026-11-21), in this order: players and enemies, spells and effects, rooms and props, HUD and font; until then old and redrawn art share the screen ("The picture and the art's detail"). These rules are the ones art is reviewed against. History and reasons: [docs/history/STYLE.md](history/STYLE.md).

## The short version

1. Everything sits on a **grid of 32 world units**. Redrawn art has **64 art pixels per 32 units** (2x detail, named `@2x`); art not yet redrawn has 32. The game draws a 1280×720 picture: at zoom 1 a redrawn art pixel is one picture pixel, an old one two.
2. **Light comes from the top-left.** Highlights go on the top and left edges, shadows on the bottom and right.
3. Every object has a **1 px dark outline**.
4. **At most 3 shades per material** (shadow, base, light).
5. **Only palette colours.** No gradients, no blur, no antialiasing, no partial transparency in the drawn art (an animation may fade the finished art, but never blur it; blur is for effects, "Smooth").
6. Four players on screen must stay readable: bold silhouettes, and the four player colours are never mistaken for each other.
7. **Nothing pops.** Animation may be smooth and continuous (sub-pixel, eased, scaled, faded; blur only in effects); nothing changes its look in one jump: a change animates between the two looks ("Smooth").
8. **Rooms go further:** a room's ground and light may use colours outside the palette, soft light, glow and gradients, drawn per pixel as PNGs (see "Rooms"). The characters, enemies, props, spells and UI keep rules 1 to 7.

## Rooms

A room drawn from a shape (the hub, the crypt) may go past the rules above:

- **May:** a ground drawn per pixel from a shape (`tools/ground_shape.py`: content/rooms/README.md, "A room's ground from a shape") as PNGs, not rect-only SVGs; colours and shades outside the palette in its ground, its walls' art, its void and its light; soft light and glow (a torch's pool, a shaft of light, an edge's glow); gradients in the void, a beam, a wall's top falling into the dark; organic lines, never a tile's straight edge where the eye goes.
- **May not:** pop what changes (rule 7: a change of look animates; fades and sub-pixel motion are fine in animation, blur in effects only, the owner, 2026-12-04); use a player's colours or Blight in the world; outshine the fight. A room's floor is one quiet value, quieter than every shot, enemy and wizard on it ("Readability"); its dark is at its walls and in its corners, never where the fight is.
- **Still:** the 32-unit grid for where things stand and how big they are, whole pixels (as the art is drawn; see "The default zoom 1 and whole pixels"), the pixel look, light from the top-left on what stands in the room (pillars, props), and the size and file rules (AGENTS.md).

The tile rules below ("Floor tiles are flat", the golden floor and wall) are for tiled rooms and the tests' own stages.

## The 32-unit grid

- A sprite or tile covers **32×32 world units**: 32×32 px for art not yet redrawn, **64×64 px for art drawn at 2x detail** ("The picture and the art's detail"). Bigger things are a whole multiple: 64×64 units, 96×64 and so on (128×128 px, 192×128 px at 2x).
- Characters stand on the lower half of the cell with their feet about 2–3 units above the bottom edge (4–6 px at 2x). Leave 1 px of empty border where you can; the outline needs it.
- Tiles fill the whole 32×32 cell and must repeat without a visible seam. **Floor tiles are flat**: Stone base with a few inner details (a crack, a joint) in Stone shadow or light, and nothing on the outer edge pixels. The top-left lit edge and bottom-right shaded edge apply only to **walls and raised props**.
- Pixel positions are whole numbers of the art's own pixels. No half-pixel offsets, no rotation by angles other than 90°, no scaling other than whole multiples (and the half of 2x art, below).
- Backgrounds are transparent (fully, never partly). Tiles are the exception: they are fully opaque.

## The picture and the art's detail

The game draws a **1280×720 picture** (project.godot) of the same world the 640×360 picture showed, twice as finely (the owner's decision of 2026-11-21, confirmed 2026-11-25). `PictureGrid` (core/display/picture_grid.gd: layout `SIZE` 640×360 times `PICTURE_SCALE`, k = 2) says the picture; `ArtDetail.DETAIL` (core/display/art_detail.gd, d = 2) the art's detail.

- **Stretched to the window** by a whole number (1, 2, 3) while it fills the screen, else by the largest fraction that fits, aspect kept and pixels nearest (1080p shows it 1.5 times): `Display.stretch_for` (core/display/display.gd). In a browser the page may do that in the engine's place, as large and as hard (`PictureEnlarging`, a setting, off by default).
- **The world is unchanged:** 32-unit tiles, rooms, bodies, hit circles and speeds; nothing in the simulation knows the picture's size. Zoom 1 shows 640×360 of the world.
- **Two details of art, one rule** (`ArtDetail`): a texture named **`<name>@2x.<ext>`** has **2 art pixels a world unit** and is drawn at half its size; any other has 1. No import option, no list. A texture made from art (a `TexturePage` region, a baked floor) carries its source's detail. Frames, offsets, origins and grips are in the sprite's own art pixels; strips and frame counts are the same (a 6-frame strip at 2x is 384×64).
- **The cameras rest at zoom 1:** every art pixel shows, today's art as a 2×2 block, art at 2x as one picture pixel. Zoomed out to hold a party (down to 0.5) the world is resampled and art at 2x loses some pixels, so a one-pixel line can break.
- **Whole pixels of the picture** (the owner, 2026-12-04: `snap_2d_transforms_to_pixel` stays on, so a sprite at rest is crisp; an animation that wants sub-pixel motion opts in itself): every sprite's place is snapped to the picture's pixels (`rendering/2d/snap/snap_2d_transforms_to_pixel`); `ArtDetail.snap` for a look that rounds its own places.
- **What takes it:** sprites and sheets (`ArtDetail.fit`), faces (`Face`, `FaceArt`, `StaffBase.face`), the staff's head (`StaffLook`), `TexturePage` regions, a MultiMesh batch's quad (`ArtDetail.quad_size`; the cover's shader takes `art_detail`), the floor states (`CoverFlat.DETAIL`), and the baked floors (`FloorBake.picture_scale`).
- **The light, the mist and the air keep their own resolution:** the light is a grid of world cells, the mist and tints a world pixel at a time ("Smooth").
- **The screen's layers** (HUD, menus, intro, markers, map, split dividers) are laid out in **layout pixels**, 640×360, and drawn at the picture's scale (`PictureGrid.fit_layer`); HUD art at 2x goes in them as sprites do. Text is drawn at its whole-number size and scaled with its layer.
- **The palette is unchanged.** Every rule of this guide holds at 2x: the outline is one art pixel, at most 3 shades a material, light from the top-left, no partial transparency.

How to redraw a sprite at 64×64: art/README.md, "Redrawing a sprite at 64x64".

## The view

The floor is seen **square**, straight down: floor tiles are square and never squashed, and walls and upright things are seen from the front, so a wall shows its face (the look the game has now, and it stays: the owner's decision of 2026-12-03).

- **Flat things on the floor are drawn round**, as the simulation's circles are: rings, glyphs, blasts, pulses, wells, rune rings. Never an ellipse for a tilt. A contact shadow under a body or an item is the one flat oval: it is a shadow, not a floor marking.
- **Depth comes from within the square view**, never from squashing the floor:
  - taller, clear **wall faces**;
  - **raised props** with a visible front side, darker along their bottom edge;
  - a soft **shadow under floating things** (staffs, shots), drawn by the game, never baked ("No baked drop shadow", "Light and shading");
  - **floor pieces with rims**;
  - **the void's layered depth**.
- **Why:** in a spell game with many shots a distance and a blast must read the same in every direction, a squashed floor breaks whole pixels, and the square view is the genre's common one. A squashed (isometric or tilted-camera) floor was considered and rejected.

## Palette

70 colours: one outline colour and twenty-three materials of three shades each. Write hex values in lower case. No other colour is allowed in a final or placeholder asset.

| Material | Shadow | Base | Light | Use |
| --- | --- | --- | --- | --- |
| **Outline** | `#14121f` | | | The outline of every object; also the deepest shadow |
| **Stone** | `#2b2840` | `#4a4663` | `#7a7694` | Floors, walls, props |
| **Bone** | `#a39fb8` | `#d4d0e0` | `#f4f1ea` | Skulls, text, pale highlights |
| **Fire** | `#8f2d2a` | `#e0592f` | `#ffa23c` | Fire spells, fire enemies, damage |
| **Spark** | `#b8801f` | `#f2c230` | `#fff3a6` | Hit sparks, gold, light sources |
| **Wood** | `#3d2a2e` | `#7a4a35` | `#b27a4a` | Staffs, doors, furniture |
| **Skin** | `#8a5a44` | `#d99a74` | `#f5cfa8` | Faces and hands |
| **Ice** | `#1f7080` | `#4fd6dc` | `#c4f6f2` | Frost spells, ice, cold effects |
| **Water** | `#0f4a44` | `#1e9c8c` | `#6fdcc0` | Water spells, the soaked status, fountains and puddles: a deep sea teal, greener and darker than Ice's cyan (frost), far from Mana's ultramarine and Player 1's blue, and bluer than Player 3's green |
| **Void** | `#4a1450` | `#a0309a` | `#e08ad8` | Void spells, void effects |
| **Mana** | `#161c55` | `#2c3aa8` | `#6f86f0` | Mana itself, seen moving (a siphon's mana knocked off a body and back into the staff; the owner, 2026-11-16: "mana should be dark blue"): a deep ultramarine, bluer and darker than Player 1's blue so it never reads as a player's |
| **Arc** | `#3f6b10` | `#b4e82a` | `#eeffa6` | Lightning spells and the static charge: an acid lime, apart from Spark's gold, the players' greens and Ice's cyan |
| **Leaf** | `#2f4022` | `#5b7233` | `#a0ad55` | Grass, moss and other growth on the floor (ground cover): a dull olive, darker and yellower than Player 3's green and far duller than Arc's lime |
| **Yew** | `#13242f` | `#1b3a41` | `#2f5d5c` | What the castle gardens clip: hedges, borders, bushes in pots, the thicket in their corners (the owner's pick, 2026-12-25, docs/milestones/castle-gardens.md). A blue-green near black, bluer and far darker than Player 3's green |
| **Moonlight** | `#5b8f88` | `#9cc7c2` | `#c4e2ec` | The moon on the gardens' leaves and stone: thin edges and single leaves, and the moon itself, in the pond and over the castle; never any other surface |
| **Slate** | `#2c3349` | `#4b556e` | `#8e9ab2` | The gardens' stone at night: kerbs, statues, lamps, the castle's own wall. Bluer and colder than Stone |
| **Tomb** | `#322b2a` | `#5a5049` | `#988c7e` | The crypt's own stone (the owner's pick, 2026-12-26, docs/milestones/crypt-looks.md): a dusty grey-bone, warmer than Stone and paler than Oil; never a body's |
| **Night** | `#1b162e` | `#2d2549` | `#514574` | The wizard's robe and hat, wherever he is drawn (docs/milestones/wizard-boss.md, "The look"): a night violet, bluer and far darker than Player 4's purple and greyer than Mana; never a player's, a spell's or anything else's |
| **Oil** | `#211a1e` | `#4a3729` | `#b88a3e` | Oil on the floor and the Oil card (docs/milestones/oil-spill.md): a dark umber slick with an amber sheen, the darkest base of the palette, browner than Stone and far darker than Wood's and Blight's |
| **Blight** (ochre) | `#4d3f12` | `#a68a2a` | `#e3cf6b` | Enemies' spells: where a player's colour shows in a shot, an enemy's shows this (the owner, 2026-10-27). A dull ochre, darker than Spark's gold and far from the four player hues |
| **Player 1** (blue) | `#1d3a6b` | `#3b73c9` | `#7fc0f0` | Player 1's robe, hat, panel and markers |
| **Player 2** (rose) | `#7a2347` | `#d9477a` | `#f59ab8` | Player 2 |
| **Player 3** (green) | `#1f4a3a` | `#3f8f4f` | `#8fd46a` | Player 3 |
| **Player 4** (purple) | `#4a2a6b` | `#8a4fc4` | `#c99af0` | Player 4 |

The player colours belong to the players: enemies, props and tiles don't use them, so a colour on screen always means a player. Blight is the enemies' counterpart: it marks an enemy's spell, and nothing else uses it. Everything else shares the other materials. New element colours (poison and so on) are added to this table when their spells are built; until then, don't invent one.

## Light and shading

- Light comes from the **top-left**. On a rounded shape the highlight sits at the upper left, the shadow at the lower right.
- Shade with the three shades of the material. The base shade covers most of the shape, the light shade the top-left edge and the shadow shade the bottom-right edge.
- **No gradients, no dithering for smooth fades, no glow halos.** A glow is one or two flat rings in the light shade.
- **The exception: spell shots glow.** The shot shaders (`core/projectiles/shot_*.gdshader`: core/README.md, "The shot shaders") add a soft light in the shot's colour round its core and tail. It is the shader's, never baked into an asset.
- **The world may take light from spells:** blasts, flashes, cues and torches light what is round them (`gameplay/feel/spell_light.gd`), in the light's colour and `bands`. Shots and beams light it too (the owner, 2026-12-26, in place of 2026-12-14's "no light"), but never as a disc of light (a burning pool alone lights the floor round it a little, as burning oil does: the owner, 2027-01-01): the floor's own drawing (joints, stones, tufts) and the sides of things and bodies that face the spell catch it (`gameplay/feel/world_glow.gd`), and each element its own way: fire flickers and leaves a warm wake that cools, frost is steady and shines on the edges that face it, lightning beats. Eyes, warnings, bars and shots stay out of it, and many spells together lay no haze. Drawn by the game over the art, never baked in; a room's `ambient` only darkens evenly, running softly into the next room's where the two differ. A dark room may let its light fall off with no `bands` (`RoomBase.soft_light`) and draw its bodies brighter than its floor (`RoomBase.body_lift`), so foes and players stand out of a night.
- **The exception: the floor mist is soft.** A room's low mist (`RoomBase.mist`, `gameplay/feel/mist.gd`) alone may be soft and see-through, a world pixel at a time; drawn over the floor and under every body, never baked into art; thin over a fight's middle ("Readability").
- **The exception: light from above and round a flame is soft** (the owner's picks of 2026-12-26). What moves slowly over a room and lets its light down (`RoomBase.slow_light`: branches' shade in the moon, clouds over a beach, an evening) has soft edges, is wider than any warning on the floor, never darker than `SlowLight.SHADE_LEAST` of the room's light, and moves slowly. A lamp, a candle, a torch or a brazier has a soft halo in its own colour (`gameplay/feel/lamp_halos.gd`) that breathes slowly and never flickers. Both are the game's, drawn over the art, never baked into it.
- **The exception: a body of light** (proposed with the Last Mourner, the owner's pick of 2026-12-22). A ghost, a flame or another body made of light may be see-through and glow. It is drawn by a shader (`SpiritBody`, gameplay/actor/README.md), never baked into a sprite, on the art's own pixels: its shape, edge and shades stay hard, with its outline; only its glow is soft. Everything solid about it (a ghost's staff) is drawn as any sprite. It never takes a player's colour, and what must be read in a fight (a cast's lane, a beam, a hit) is drawn as clearly over it as over any body. Its body may lie over beams that start inside it (the Mourner's staff under its cloak, the owner, 2026-12-22): they shine through it in its colour, clearly seen, and are at full strength from its edge out.
- **No baked drop shadow** under a sprite (it needs partial transparency). The game draws shadows.
- Never mix shades of different materials on one surface to fake a fourth shade.

## Outline

- **1 px**, colour `#14121f`, around the whole outside of every sprite and around the main inner parts that need to read (a hat against a face).
- Outlines are closed: no gaps, and no missing corner pixels. Diagonal runs step one pixel at a time.
- Visual effects (bolts, sparks) may use the shadow shade of their own material as the outline instead, so they glow rather than sit in a black box; a flying shot's core always has it, thin and deep (the owner, 2026-12-29: "Thin dark edge everywhere"). Tiles have no outline on their outer edge, so they join; their inner details (a crack, a brick joint) use the shadow shade.

## Readability

- A silhouette must read at 1× in solid black. Check it before adding detail.
- Enemy telegraphs use Fire colours and are subtle: a faint wash between dotted edges, fading in smoothly from the caster's end (the one gradient drawn into art), brightening only as the cast is about to leave.
- Colour is never the only signal for who a player is; the HUD adds a number or a shape next to the colour.
- Player sprites differ only in the player colour ramp, which covers the staff's head (and the panel and markers) and nothing else: the shaft is Wood with a Spark grip wrap for every player, the eyes are Bone. Each head sheet has one row per player ramp (`content/wizard/staffs/<head>/head@2x.png`).
- The four player base colours (`#3b73c9`, `#d9477a`, `#3f8f4f`, `#8a4fc4`) are the comparison set: any two must differ clearly in hue, and nothing else on screen may use a colour close to one of them.
- Floors use only Stone base and light, with Stone shadow only for small inner details. Players and enemies don't use Stone shadow for their own surfaces, so a silhouette doesn't melt into the floor.

## The living staffs

Every character is a body and a face (`gameplay/actor/face.gd`):

- **The face** is two floating eyes and two floating brows on their own layers (`art/faces/eyes@2x.svg`, `art/faces/brows@2x.svg`, 16×8 world units a frame; drawn by `tools/face_art.py`), drawn over the body. No mouth; the game moves them. Draw no face into a body sprite. A boss may wear its own eye and brow sheets in its folder, in the same layout (ten eye columns, nine looks and the blink; a brow a mood), eyes drawn pale for the game to tint.
- **Brows carry the mood**, five shapes: neutral, raised, angry, furious, worried, 4 px each, 3 to 5 rows above the eyes. **Eyes carry the personality and the look**: round (the Optimist), round with a sparkle (the Show-off), heavy-lidded (the Dozer), narrow (the Sergeant); the pupils look one of nine ways.
- **A player's body** is a head sheet: 48×48 frames, 16 columns of directions (clockwise from pointing right, 22.5° apart, each drawn; the game turns one by its motion alone, at most 0.6 rad while it stands (a fall, a dash and a won run's spin turn it more), never to point it: docs/milestones/player-looks.md), 4 rows of player ramps, the grip at (24, 27). The face sits 8 px above the grip ("Close"). It floats and bobs; it has no walk frames.
- **A stray's body** is one 32×32 frame with no player colour; its eyes are drawn white and tinted in its element's light shade, with slit pupils, and its brows rest angry and turn furious while it winds up. Strays hop; players float.
- **Silhouettes:** each head is its own shape family (spiral, spikes, solid curve, arrowhead), so four players read apart in black.

**Bosses and mini bosses** have a bar of their own, on top of this page: [BOSS-DESIGN.md](BOSS-DESIGN.md).

## Animation frame counts

One animation is one horizontal strip: frame 1 at the left, each frame 32 px wide (64 at 2x detail), so a 6-frame animation is 192×32 (384×64 at 2x). File names end with the animation: `idle.png`, `walk.png`. Playback speed is set in the scene, not in the art. A held pose needs no more frames, but a change of look is never a single frame, unless it is eased in code ("Smooth").

| Animation | Frames | Loops | Speed | Notes |
| --- | --- | --- | --- | --- |
| Idle | 4 | yes | 6 fps | Poses, not motion: eyes open, eyes closed (the blink), glance left, glance right. The game orders them (a blink every few seconds, a glance now and then) and adds the breathing bob itself: body and hat sit 1 px lower for part of each breath (`IDLE_SEQUENCE`, `BREATH_STEPS`) |
| Walk / move | 4 | yes | 8 fps | Same silhouette height in every frame; the game dips the body on alternate frames (`WALK_BOB`) |
| Dodge | 2 | no | 16 fps | A crouch, then lifted off the ground (`DASH_BOB`); the last frame holds, then idle returns |
| Cast | 4 | no | 16 fps | Frame 3 is the release; the game sends the spell then |
| Hurt | 2 | no | 12 fps | One frame of recoil, one of recovery |
| Downed | 2 | yes | 4 fps | The player lies down in their colour; the revive ring is drawn by the game |
| Death | 6 | no | 12 fps | Ends on an empty frame, never a partly transparent one |
| Enemy attack | 6 | no | 12 fps | Frames 1–3 show the telegraph (wind-up, hold); the hit pose is frame 4 |
| Projectile | 2–4 | yes | 12 fps | Loops while it flies |
| Impact / spark | 4 | no | 20 fps | Over in 0.2 s |
| Animated tile | 4 | yes | 4 fps | Optional (torches, water); still tiles are 1 frame |

The table is a guide; the living staffs need little of it (a player's body is a frame per direction, a stray one frame, the face's motion code). The real values are the constants in `gameplay/player/staff_look.gd`, `gameplay/actor/face.gd` and `gameplay/ai/creature_look.gd`. A single still image has 1 frame (32×32, or 64×64 at 2x, `<name>@2x`).

## Smooth

Animation may be smooth (the owner, 2026-12-04; it replaces the 2026-11-16 rule that allowed only frames and whole pixels). Nothing on screen changes its look in one jump:

- **A change animates between the two looks** (grass burning, a door opening, a prop breaking, any drawn state): by frames (at least 3, more when it takes longer than a quarter of a second, about one frame each 0.1 to 0.2 s) or by easing, scaling, fading or moving continuously; both are fine.
- **Stages hand over.** Each stage's last frame is the next stage's first look (or one step from it), so a chain of stages reads as one movement.
- **A thing keeps its own shape through a change.** A look drawn in variants has each variant's own strip for each stage, in the same order, so a tuft burns as itself.
- **Anything goes in motion** (the owner, 2026-12-04, replacing the 2026-11-16 rule of whole pixels and frames only): sub-pixel motion, continuous scaling, easing, fades, cross-fades and partial transparency are all allowed in what animates; blur and softness only in effects (glows, light, shockwaves, heat haze and the like), never on a sprite or art, which stay crisp. Rules 1 to 5 still say how art is *drawn* (palette, outline, no antialiasing in a sprite's own pixels); they do not limit how it is moved or faded: a fade is applied to the finished art, whose own pixels, palette, outline and shades stay hard. Today the spell light is read a whole cell at a time (8 px, gameplay/feel/light_grid.gd) and cut into bands; the mist a whole world pixel at a time; neither is blurred up (a description, not a ban). Accepted jumps: the split screen's cheaper light (`SplitBudget`, cells 8 to 16 px) and a change of the "Effects" row (gameplay/feel/effects_auto.gd), each in one frame.
- **The default zoom 1 and whole pixels:** at rest every art pixel is whole picture pixels; only while the camera zooms out for a spread party is the world resampled ("The picture and the art's detail"). "Whole pixels" in this guide holds for the art as drawn, the HUD and layout-pixel drawing, and the world at rest.
- **Code that swaps a look** (a state's frames, a texture, a node shown or hidden) plays a change's frames or eases it; a test or the reviewer names one that pops. Ground cover does it by data (`CoverState.animation_frames`, `animation_fps`, `animation_loops`: content/cover/README.md); a prop by its looks' layers (`PropLayer.loop_from`, content/props/README.md).

The art only shows timing; it doesn't set it. The telegraph's length and the moment damage lands are set by the AI and the scene, never by the animation.

## Liquids

What is worked out by a shader and not painted (the owner, 2026-12-26): water, live water, ice, oil, burning oil, soot, the Pool card's pools and the puddle under a soaked body are one family (`gameplay/feel/liquid.gdshaderinc`; gameplay/feel/README.md, "The liquids").

- **Round, like something spilt:** never the cells' squares, and at most a third of a cell from them, since the cells are what plays; two that touch only at a corner lie apart, for nothing runs across there.
- **Told apart without colour,** by shape and movement: clear ones have a thin crisp rim, brightest toward the light, and a soft darker middle; ice is a raised sheet with cracks and a long shine; oil is nearly black and thick, its round shoulder lit on one side, a slow film of colour on it; burning oil is black between low flames that stream up from it and tear (the ground's one fire, which flower beds, cobwebs, thickets and clippings burn in too: gameplay/feel/README.md, "The fire on the ground"); a burning pool burns in the same flames inside its dark red rim, which the oil has not, and lights the floor a little; soot crumbles at its edge and is cracked; what heals is lit from below and bubbles.
- **No net of light in small water:** one or two soft slow swells. Only the sea and what a tide leaves have the net.
- **It stands out from its ground:** on dark ground fuller, with a brighter rim; on bright ground thin (`LIQUID_CLEAR`).
- **Art's own pixels and the material's shades,** hard-edged; where water is thin it hides less of the floor.

The fountains' healing liquid (`gameplay/feel/fountain_pool.gdshader`) heals in the same way, only more so, in every place's light: dark at its edge, a slow light rising in its middle, broad soft rings and a few bubbles, never a thin light line ("no curly lines", the owner, 2026-12-26). The gardens' pond keeps the look of its own that it has; the statue beside it pours a thin dark stream, a few strands of it in the moon's light.

## Sound

The game's sound is made from code, with no recording and no outside service. **Effects are sharp and light** (the owner, 2026-12-22): one clean thing that happens at once, bright at its edge, and is gone. **Music is a dark orchestra**, and stays as it is. Nothing sounds like a synthesiser: no bare oscillator, no beep.

- **Format:** `.ogg` (Vorbis), 44.1 kHz, mono for effects and UI, mono or stereo for music, at most 5 MB.
- **No clicks:** every sound starts and ends at silence (a 2 ms ramp at least). A loop folds its tail over its start, and a duck ramps.
- **Pleasant on the hundredth listen.** A sound heard every few seconds is short and has its variants; four players doing the same thing never sound like one file four times.
- **Sharper and lighter: the rule every effect is held to** (the owner, 2026-12-22, of the heavy, dark effects before: "too crumbly", "very dark now", "They need to be sharper and lighter"; of the new ones: "Just right"; "Remake all the other effects this way"). The numbers are of the baked file; `tools/sound.py measure --sharp <id>` prints them and says what is outside.

  | | Any effect | A blow, a cast | Moving air | Small metal | Something that dies or breaks | Big things (`big`, `boss`) |
  | --- | --- | --- | --- | --- | --- | --- |
  | Heard after (within 6 dB of its loudest, as the ear hears it) | 10 ms at most | 2 ms a blow, 6 a cast | 6 ms | 2 ms | 4 ms | 10 ms at most |
  | Energy above 2 kHz | 12% at least | 14 to 45% | 40 to 75% | 60% and up | 15 to 40% | 10% at least |
  | Energy above 5 kHz | 20% at most: more is hiss | under 20% | under 5% | under 20% | under 10% | 20% at most |
  | Below 120 Hz | 5% at most | under 2% | none | none | under 5% | 25% at most |
  | 95% of it is in after | | 15 to 30 ms a hit, 25 to 60 a cast | 80 ms at most | 120 ms at most | 160 ms at most | |

  The owner's picks are its examples: `dash_cast` (a snap, then sliced air), `pickup_coin` (two coins chink), `cast` (a tight snap of air), `hit` (a slap), `bolt_cast` (a crack and rushing air), `bolt_hit` (a crack with a light body), `enemy_death` (a hard snap, a puff of air), `fire_hint`, `fire_hit` and `fire_hum` (air that catches softly, and a low flame burning on). A held loop has only the shares, and a room's own sounds (`ambience`) are not held to it.
- **One event a sound.** Two or three only when the thing itself bounces, answers or lands. Nothing swells into its blow, or it is heard late: the loud part comes first. Crumbs, grit and debris belong to what crumbles (stone, a dying staff) and to nothing else.
- **Never piercing.** Highs are the edge of an event and are gone at once; only small metal rings, briefly. A hit that comes again soon plays quieter.
- **Made of events, not of noise.** A steady noise is heard as wind or static whatever it was meant to be (the owner, 2026-12-22), so none runs under a sound, a player's bow and a singer's breath included. What burns laps and swells, what blows comes in gusts. Only fire burning on never falls silent between: its laps ride over a low floor, or it is a row of scratches.
- **Weight by size.** Small things have a light body, a few close notes from about 200 Hz up that die at once, and nothing below 100 Hz. Only what is large and seldom has a low end, and never without its bright edge.
- **Each element has a voice,** its own source or mix of sources (tools/README.md, "Sound"): Fire is air catching with a deep, soft whoomph that closes in one breath, no crackle in it; burning on, a low flame laps and never falls silent, a thin hiss over it swelling by itself (the owner, 2026-12-31, of the flame before: "They sound like scratching": all its colours opened and shut together). Frost is thin ice cracking, Lightning a snap and an arc that spits itself out, a storm a lash of wind, Water a slap and round drops, the Void air drawn down a narrow hole and shut off dead, Mend two small bars touched. A reaction mixes its two elements' voices.
- **Music is a dark fantasy orchestra:** low strings, a cello's line, low voices, low brass, deep drums, and a piano played sparely. The hub is calm, the crypt tense, a boss big. The melody sits below about C5. A piece develops before it comes round, and it leaves room for the fight: nothing in it is busy above 2 kHz.

| Family | Loudness (LUFS) | True peak | Variants | Pitch jitter | Volume jitter |
| --- | --- | --- | --- | --- | --- |
| `combat` (cast, hit, small effects) | -26 momentary | -3 dBTP | 4 | ±4% | ±1.5 dB |
| `big` (reactions, deaths, downed, revive) | -17 momentary | -2 dBTP | 3 | ±3% | ±1 dB |
| `boss` (the boss's moves, intro, slams) | -15 momentary | -1 dBTP | 3 | ±2% | ±1 dB |
| `held` (loops) | -24 integrated | -6 dBTP | 1 | none | none |
| `ambience` (a room's accents: drips, gusts, rumbles) | -21 momentary | -6 dBTP | 3 | none | none |
| `ui` | -24 momentary | -6 dBTP | 2 | ±2% | none |
| `music` (all layers together) | -23 integrated | -1 dBTP | 1 | none | none |

The table is read by `tools/sound.py` and is the one home of these numbers. Momentary is the loudest 400 ms window, integrated the whole file, gated (BS.1770). The bake places each sound on its family's target (a recipe's `gain`, with a note, places it off it) and fails a variant more than 1 LU from it. The owner tunes these by ear.

## File formats

- Art is `.png` or `.svg` (`AGENTS.md`, hard rule 2), at most 1 MB.
- PNGs are 8-bit with colours exactly as in the palette.
- Godot imports every sprite with **filtering off** (nearest neighbour) so pixel edges stay crisp; set this in the file's `.import`.
- Every asset has an entry in `art/manifest.json`, or in an `assets.json` in its content folder, with its origin and tier ([art/README.md](../art/README.md)).

## Placeholder SVGs

Sessions and anyone else without an image editor may write a pixel sprite as an SVG, listed in the manifest with tier `placeholder`. They follow every rule above and these:

- The root element is `<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32" shape-rendering="crispEdges">`. The size is exactly the grid (or a whole multiple), and `shape-rendering="crispEdges"` is always set. Art at 2x detail is `width="64" height="64" viewBox="0 0 64 64"` (or a whole multiple) in a file named `<name>@2x.svg`.
- **Only `<rect>` elements**, with whole-number `x`, `y`, `width` and `height`, one rect per run of pixels. No `<path>`, `<circle>`, `<ellipse>`, `<polygon>`, `<text>` or `<image>`.
- **Palette colours only.** Every `fill` is a lower-case `#rrggbb` from the table above. No named colours, no `rgb()`, no `currentColor`.
- **No antialiasing and no partial transparency:** no `opacity`, `fill-opacity`, `stroke`, `filter`, gradient, pattern, mask, clip path or blend mode, and no `transform` except a whole-number `translate`.
- A background is simply absent; tiles cover all 32×32 with rects.
- Rects don't overlap, so every pixel gets exactly one colour.

A minimal valid example, a stone **wall** tile with its lit top-left edge and shaded bottom-right edge (a floor tile is flat instead, see "The 32-unit grid"):

```svg
<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32" shape-rendering="crispEdges">
  <rect x="0" y="0" width="31" height="1" fill="#7a7694"/>
  <rect x="0" y="1" width="1" height="30" fill="#7a7694"/>
  <rect x="1" y="1" width="30" height="30" fill="#4a4663"/>
  <rect x="31" y="0" width="1" height="32" fill="#2b2840"/>
  <rect x="0" y="31" width="31" height="1" fill="#2b2840"/>
</svg>
```

## UI

The HUD and the Style Guide page build on these.

- **Font:** one pixel font, set in `hud/theme`, at whole-number sizes only, the HUD's thin face beside it (the owner's decision of 2026-12-07, HUD redesign: an original face with one-pixel strokes at the picture's own pixels, `ThinFont`; its text roles labels, body, numbers, sub-titles and titles, `UiText`, at caps of 6, 7, 8, 11 and 14 picture pixels, a face up each at the "Text size: Large" setting; each surface moves to it in its own change), and one title type beside it for the names of bosses (and later biomes) only: `TitleLabel` in `hud/theme/title_theme.tres`, a bitmap face drawn on the pixel grid (docs/milestones/boss-intro.md, rule 7). Body text is Bone light on Stone shadow; headings Bone base; warnings Fire light; gold and pickups Spark light. No other text colours.
- **Panels:** a 1 px Outline border, Stone shadow fill, a Stone light top and left inner edge (3 shades at most). Corners are cut by one pixel, not rounded. **The flat look** (the owner's decisions of 2026-12-07; hud/README.md, "The flat look"), which the HUD's surfaces move to one by one: a panel is dark glass (the Outline's ink, see-through: about 74% for a corner panel over play, 88% for a menu card) with a 1 px light edge brightest on top, corners cut where two closed sides meet, a two-step hard shadow, and no edge where it meets the screen's edge; a corner panel shows its player's colour along the screen's edge and its seat by a corner mark and 1–4 pips; the button glyphs are flat chips. Lines in it are 1 picture pixel.
- **Player panels:** the border and name tab use that player's ramp (base fill, light top-left edge, shadow bottom-right edge). Next to the colour sit the player's number (1–4) and a shape. Health is a thin line of `#e01a2b`, the one UI colour outside the palette (the owner's word); mana a thin line of Mana light under each staff's row; both on a dark trough, neither in a player colour (`hud/widgets/meter_line.gd`).
- **Words: never "hand"** (the owner, 2026-12-21): a wizard's four staff places are named by the staff, its button (RB, RT, LB, LT) or "staff slot" / "Empty slot", never "hand" or "hands" (hud/README.md, "Never "hand"").
- **Icons:** 16×16 for spells and relics in the overlay, 8×8 for status marks (32×32 and 16×16 at 2x detail, `@2x`), with the 1 px outline and at most 3 shades per material.
- The HUD is laid out at the **640×360 layout size** and drawn at the picture's scale ("The picture and the art's detail"). Everything snaps to whole layout pixels, art at 2x to whole picture pixels, and four panels stay readable there. Text is drawn at whole-number sizes; the HUD's thin face (the owner, 2026-12-07) places its glyphs on whole picture pixels, not whole layout pixels, so its one-pixel gaps stay one pixel, while its lines stay whole layout pixels.

## Golden examples

The pieces the Style Guide page shows as "this is the look", listed with what each one shows in [art/kit/golden.json](../art/kit/golden.json). The player and the stray are the living staffs (body and face as the game layers them); the others are the best placeholder art so far and are redrawn in that style over later milestones, when they move here. Copy their approach, not their pixels.

| Kind | File | What to learn from it |
| --- | --- | --- |
| Player character | `art/kit/golden_staff@2x.svg` (the curl's head sheet at 2x detail, player 1, pointing up and to the right, under the Optimist's eyes and neutral brows at 2x; the first art redrawn at 64×64) | A floating staff: a Wood shaft with a Spark grip wrap, a one-art-pixel outline, the player colour on the head only, the face 8 world units (16 art pixels) above the grip and drawn over the staff; the pupils look where it points |
| Enemy | `art/kit/golden_stray.svg` (the Cinder Rod, its 1x body as it was, with its face; the body itself is a torch in loose parts now, `content/enemies/ember_imp/`) | A stray: a charred rod with a burning crown, no player colour, eyes glowing in its element's light shade with slit pupils, angry brows |
| Raised tile | `art/tilesets/crypt/wall@2x.svg` | Lit top and left edge, shaded bottom and right edge |
| Flat tile | `art/tilesets/crypt/floor@2x.svg` | Stone base, a few inner details, nothing on the outer edge |
| Projectile | `art/vfx/bolt.svg` | Neutral Bone streak with a Spark core (the owner tints the Bone, the element colours the core), outlined in its own shadow shade |
| Impact | `art/vfx/hit_spark.svg` | A flat Spark burst, no glow halo |

## The starter kit

The source files are in [art/kit/](../art/kit/README.md): the palette (`spellmerge.gpl.txt` for GIMP-style editors, `palette.hex.txt`), a 32×32 grid, a 64×64 grid for art at 2x detail and an animation strip template as SVG, `golden.json` and the one-page checklist [art/kit/checklist.md](../art/kit/checklist.md). The palette files and the checklist copy this document; when you change the palette table, frame counts or the checklist below, change them too.

## Checklist

Before an art PR is opened, by the bot or a commissioned artist:

- [ ] 64×64 per frame at 2x detail, named `<name>@2x` (or 32×32 for art not yet redrawn; or a whole multiple); strips have the frame count from the table.
- [ ] Only palette colours; no gradients, no antialiasing, no partial transparency.
- [ ] 1 px outline, closed; light from the top-left; at most 3 shades per material.
- [ ] Reads as a silhouette at its size in the world, and next to four players; looked at at zoom 1 and zoomed out (0.8, 0.5), where a one-pixel line at 2x can break.
- [ ] No baked drop shadow, no glow halo; the background is fully transparent (tiles are fully opaque).
- [ ] Floors are flat; walls and raised props have the lit top-left edge. Tiles repeat without a seam.
- [ ] A flat thing on the floor is drawn round; depth from front faces, rims and shadows, never a squashed floor ("The view").
- [ ] Imports with filtering off.
- [ ] Manifest entry with the honest origin (and tool and prompt for AI).
- [ ] Smooth: a change of look animates between the two looks (frames or continuous), each stage ends where the next begins, and a variant keeps its own shape ("Smooth").
- [ ] A screenshot of it in the game in the PR.
