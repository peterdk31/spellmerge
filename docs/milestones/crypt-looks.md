# The crypt's look

The owner, 2026-12-23: "Also redo the crypt props and in general just the look and feel. The reward chests are very bad looking" (the chests are a task of their own). The crypt is the first place every run starts in, and beside the Graveyard it was the plainer of the two.

## What made it plain

Eleven crypt rooms and four of the Graveyard, side by side at the game's zoom:

- **Light in flat discs.** Every candle stood in a hard-edged disc of even light. The Graveyard's light is soft, and its bodies are lifted off the floor; the crypt's were as dark as the stone.
- **One of everything.** The same candles, skull, rubble and pillar in every room, often three in one view. The jar was a plain white shape, the pillar straight and blocky.
- **Rooms without a purpose.** A treasure room, a shop, a challenge, a lair and the start were the same bare flagstones with four sets of candles.
- **No depth at the edge.** Pale mist lay over the rim and flattened it into the dark.
- **Nothing moved** but the flames, and they took no notice of anyone.

## What the crypt is

The place under the wizards' castle where worn-out staffs and forgotten things were put away (docs/STORY.md). Old, heavy, a little sad and a little funny, lit by candles somebody still changes. No gore: the bones are old and dry. Staffs are laid in rows with a tag on each, or in a heap where somebody gave up on the tags; books and papers lie where the keeper last sat.

## What was done

**The props and the room art** are drawn by `tools/crypt_art.py`, with more than one drawing of each thing:

| Thing | Drawings |
|---|---|
| Pillar (crypt pillar) | one shaft with a carved band, and the tower's roots over it as a layer of their own: three ways down, and none; they fall with it |
| Cracked pillar | two: square blocks, and a statue of the wizard with his face knocked off; each cracks and falls its own way |
| Crate | one, drawn again with its stages |
| Burial jar | two (a jar, a pot), each with its own shattering |
| Sarcophagus | three: closed, its lid pushed aside, with candles and things left on it. In three places a workbench or a rack of worn-out staffs stands instead, on the same 64 x 32 wall |
| Candles | four: a cluster, a stand, on a skull, burnt to stubs |
| Skulls, rubble, bone piles | three of each |
| New | staff heap, staffs put away, books, papers, shards, a drain, claw marks |
| New, along the rim | a broken wall, two low courses, a niche with old staffs, shelves, stairs up to nothing, steps down off the slab |
| New, large, on the floor | a runner, a carved ring, a medallion, a nest (`art/grounds/crypt_floor/`) |

Which of its drawings a prop shows follows from where it stands (`PropLayer.others`, `drawing_at`), so it is the same for every player and after a rejoin. Two neighbouring jars differ about two times in three, not always; the pillars' six (three with roots, three bare) are in the order that puts the fewest alike side by side over the crypt's rooms. The art laid by hand in a room is chosen room by room.

**The mood** is data in each crypt room's `.tres`: `soft_light` 1, `body_lift` 1.6 and `ambient` 0.55 (0.65 before), and the crypt's mist is thinner (0.32, from 0.5), so the rim shows. Warm pools of light, a cool dark between them, bodies clear of the floor.

**Small life**, view only:
- **Flames lean** as a body passes, with a shot that flies by and away from a blast, then stand up again (`gameplay/feel/flame_lean.gd`; off with the "Environment interaction" setting).
- **Cobwebs sway** (the cobweb's `sway`) and are drawn anew, hung from their corner.
- **Dust falls from a pillar that is hit** (`PropStateLook.hit_cue`, the cue `pillar_dust`), at most five times a second.

**Each kind of room is known by one thing:**

| Room | Known by |
|---|---|
| Start | the staffs put away: a heap, a row with tags, the keeper's books |
| Fight | its pillars and its shaft of light; small scenes at the edge, a medallion under the shaft in four of them |
| Treasure | the medallion, and staffs laid out with tags |
| Shop | the worn runners under the goods |
| Challenge | the ring carved in the floor |
| Lair | the nest, with claw marks round it |
| Fountain | the drains |
| Spellmerger, puzzles | the books and papers |
| Secret | the staff heap nobody was meant to find |
| The broom's hall | its swept ring (its own session's; only its light changed here) |

## The candle bank

**The owner, 2026-12-26:** "revisit the other biomes and see if you can increase their visual identity aswell". Shown three directions for the crypt they picked "A, with B and C as specials", and for shapes "Crypt: alcoves". How a room is dressed is in [content/rooms/README.md](../../content/rooms/README.md), "The crypt"; this is what was done and why.

- **A, most rooms: the candle bank.** Pale, dusty, bone-coloured stone (the palette's new row, Tomb) and one great bank of many small candles on green brass rails against what is left of the north wall, its light fanned over the floor. The rooms have a few big shapes, light and dark, in place of many small lights: the shafts of light and most candle decals and litter are gone.
- **B, the start, treasure and Spellmerger rooms: the staffs put away.** Bays of tagged old staffs lit from behind, their shades over the floor; full, robbed, barred, or one bay alone.
- **C, once: the strongroom** (`crypt_lair`). A round brass door standing open on sick yellow-green light, bars across it, eyes behind them.
- **Alcoves** in five fight rooms (01, 04, 09, 10 and 19, with the bank in them; the south lip has the same bay, for the mirrored room). Sockets, spawns, zones and cover are where they were.
- **The stone is a shade under the picture shown**, so `GroundGlare` leaves it alone and every element's shots glow; the pillars, tombs, jars and walls of bones were redrawn from cool violet to the stone's own warm grey.
- **Every pillar's shade runs from the bank** over the floor, live: it shrinks as the pillar breaks (`crypt_shades.tres`; content/rooms/README.md, "Long shades"). Two banks throw two, paler. The castle's trial has the same pillars, so it names a light of its own (`castle_shades.tres`, short and faint: it stands dark).
- **Six special rooms have no pillar, so each has a thing of its own to throw the long shade** (the owner, 2026-12-26: "Yes, but vary the ladders"): a statue of an old wizard (challenge), stacked urns (fountain), a frame of leaning staffs (magician), chains (beam puzzle), a coffin lid (rune puzzle), crates (shop).
- **The bank stays in the north** when a room is laid mirrored top to bottom, with its light and wall (the group `north_side`). A wall seen from the front would be wrong at a south lip.
- **The cobwebs** are the stone's grey and a third fewer beyond the corners (`fill_density` 0.012 to 0.008): each chills who walks through it, so play feels it. The alcoves' floor is the only other change of play: a bay a dozen steps wide at both lips of five rooms. Everywhere else the edge walls are the old ones, to the cell (`FloorKept`, content/rooms/README.md).
- **What stands on the rim** (this file's "The rim") was replaced: the ruins on the north lip are now each room's own `NorthWall`, and `crypt_rim.tres` hangs a row of vaults under the south lip, the broom's hall too.
- **What it costs.** The flames of a whole bank are a few animated strips; the wall, racks and vaults are plain sprites; the light and wax on the floor are baked into it. The big pictures are off the shared texture pages: the graveyard's page, which borrows crypt rooms, stops at 1700 rows.

## The rim

Replaced on 2026-12-26 by "The candle bank" above: the pieces named here are gone; how a rim is laid is the same.

The slabs had no edge but mist. Now what is left of the crypt's walls stands along them, where nobody walks: `RoomBase.rim` names a `RoomRim` (`content/rooms/crypt/crypt_rim.tres`, shared by every crypt room but the broom's hall; the bridges, corners and seams between rooms have none), and `gameplay/feel/rim_ruins.gd` lays its pieces as a room is laid.

- **On the room's own lip, any way up.** The lip is read from the laid piece's edge walls, so a room mirrored top to bottom has walls on its own top lip. Pieces saved in the rooms' scenes would have ended up hanging under it. A new room has a rim by naming the file.
- **Only where it fits:** over an even stretch of lip (8 px at most between its highest and lowest), clear of the sockets on that side, a picture seldom twice before the others have been, and one flight of steps down at most.
- **Quieter than a body:** the pieces are drawn at the floor's depth, under the mist and in the room's dark, with no light of their own and the staffs' gems dulled.
- **View only:** the same room always has the same rim, and nothing in the simulation reads it.

## What holds

- **Drawing only.** Every prop keeps its size, place, health and states; replays and snapshots are the same. Everything laid is a decal: nothing new blocks.
- **The grounds stay as baked.** A ground's cracks keep clear of whatever stands under another node of its room's scene, so the small things laid here (`Look1`, `Look2`...) are nodes of the room itself, beside `Decor`: put under it, they would move the cracks and the ground would need baking again.
- **Older decisions changed by the new wish:** a crypt room's `ambient` was exactly 0.65 (crypt-rework.md, rule 6; atmosphere.md, A). It is now 0.55, and the test asks only that it is not brighter than 0.6: no least, since the owner may want rooms that are completely dark.
- **Not redrawn:** the rooms' grounds (`art/grounds/crypt_*`, so their size is unchanged), the walls of bones in three rooms, the puzzles' pieces, and the old wall, door and torch pieces of `art/tilesets/crypt/`, which no crypt room draws any more (its rooms float in the void, lit by candles). The chamber doors, the chests and the broom's hall are other sessions'.

## Texture pages

The crypt's page is 842 of 2048 rows: about 187 for the first part and 38 more for the second (350 allowed for both). The roots as a layer take less than the second whole pillar they replace. The graveyard borrows crypt rooms, so the pillars are on its page too: 1528 rows, where `test_shared_pages.gd` stops at 1700.

## Measured

**Draw calls.** The first part raised them (41 to 49 standing in arena_19, 88 to 101 in a fight). The flames were why: a flame's frames are cuts of one strip, the shared page took whole pictures only, and so each of the four kinds of candle drew from a small page of its own, breaking the batch at every candle. The page now takes such frames too (`TexturePage.SharedBuild._take`), and `decal_pages.gd` no longer stops at a wax that is on the page already. Any prop or decal whose `SpriteFrames` cut a strip gains by it.

The benchmark (`play_frames.gd`, arena_19, one player, 1280x720, drawn in software on 4 cores), the update this was built on (two runs) and this change (three):

| | Draw calls before | after | Frame before (two runs) | after (three runs) |
|---|---|---|---|---|
| Standing in the room | 47, 46 | 42, 42, and 42 in the last version | 54.9, 63.6 ms | 59.1, 61.6, 54.6 ms |
| A fight with 12 foes | 93, 94 | 91, 90, and 87 in the last version | 106.0, 85.7 ms | 86.0, 87.9, 85.4 ms |

The frame times differ by no more than the runs of one version do. Rooms at rest, everything drawn: arena_02 26 calls (27 before any of this work), arena_06 27 (28), arena_19 29 (29), the rim included.

## Tests

`tools/test_crypt_art.py` (the files are what the tool draws; every strip starts as the look before it ends), `tests/gameplay/feel/test_flame_lean.gd`, `tests/gameplay/feel/test_rim_ruins.gd` (every room's rim, in all four mirrorings), `tests/gameplay/feel/test_decal_pages.gd` (every candle on the crypt's page), `tests/gameplay/actor/test_prop_look.gd` (a prop's drawings, a pillar's roots from whole to heap, the hit cue), `tests/content/rooms/`.
