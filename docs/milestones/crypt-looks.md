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
| Pillar (crypt pillar) | two, the second with roots grown up it; each with its own cracking, splitting and falling |
| Cracked pillar, crate | one, drawn again with its stages |
| Burial jar | two (a jar, a pot), each with its own shattering |
| Sarcophagus | three: closed, its lid pushed aside, with candles and things left on it |
| Candles | four: a cluster, a stand, on a skull, burnt to stubs |
| Skulls, rubble, bone piles | three of each |
| New | staff heap, staffs put away, books, papers, shards, a drain, claw marks |
| New, large, on the floor | a runner, a carved ring, a medallion, a nest (`art/grounds/crypt_floor/`) |

Which of its drawings a prop shows follows from where it stands (`PropLayer.others`, `drawing_at`), so it is the same for every player and after a rejoin. Two neighbouring pillars or jars differ about two times in three, not always. The art laid by hand in a room is chosen room by room.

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

## What holds

- **Drawing only.** Every prop keeps its size, place, health and states; replays and snapshots are the same. Everything laid is a decal: nothing new blocks.
- **The grounds stay as baked.** A ground's cracks keep clear of whatever stands under another node of its room's scene, so the small things laid here (`Look1`, `Look2`...) are nodes of the room itself, beside `Decor`: put under it, they would move the cracks and the ground would need baking again.
- **Older decisions changed by the new wish:** a crypt room's `ambient` was exactly 0.65 (crypt-rework.md, rule 6; atmosphere.md, A). It is now 0.55, and the test asks only that it is not brighter than 0.6: no least, since the owner may want rooms that are completely dark.
- **Not redrawn:** the rooms' grounds (`art/grounds/crypt_*`, so their size is unchanged), the walls of bones in three rooms, the puzzles' pieces, and the old wall, door and torch pieces of `art/tilesets/crypt/`, which no crypt room draws any more (its rooms float in the void, lit by candles). The chamber doors, the chests and the broom's hall are other sessions'.

## Texture pages

The new art takes about 187 rows of 2048 on the shared page (350 allowed). With the one page of today that is more than fits, so part of it goes to a second page. With a page a place (#1574) the crypt's page is 796 of 2048 rows and all is on one again.

## Measured

The benchmark's fight room (arena_19, `play_frames.gd`, one player, 1280x720, drawn in software on 4 cores), old and new by turns, two runs each. The first old run (164 and 135 ms a frame) is left out: its shaders were not cached yet and other work ran beside it. So there is one old run to compare with:

| | Before | After (two runs) | Draw calls |
|---|---|---|---|
| Standing in the room | 50.0 ms | 53.6, 48.4 ms | 41 to 49 |
| A fight with 12 foes | 59.4 ms | 62.4, 66.9 ms | 88 to 101 |

Standing still shows no difference beyond the runs' own spread. The fight measured 5% and 13% slower; in the slower run the parts this change does not touch were about a tenth slower too (the simulation 5.45 to 6.14 ms), so how much is the art's is not settled by two runs. Primitives are up by less than 1%. The draw calls are up by 8 and 13; how many of them come from the second texture page was not measured.

## Tests

`tools/test_crypt_art.py` (the files are what the tool draws; every strip starts as the look before it ends), `tests/gameplay/feel/test_flame_lean.gd`, `tests/gameplay/actor/test_prop_look.gd` (a prop's drawings, the hit cue), `tests/content/rooms/`.
