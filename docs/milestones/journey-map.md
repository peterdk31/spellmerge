# The journey map: the way back up to him

**Status (2026-12-31): planned; its first picture goes to the owner before the screen is built.**

The owner, 2026-12-31: "We need a "world map" that should display how far along on a chambers run we are. So it should render each biome beautifully on a very good looking map screen that shows when starting the run and after each biome ends. It should have a cool little animation for walking the staffs along to the next biome. The layout should make sense."

In the code it is the **journey** (`hud/panels/journey/`, `art/journey/`, `tools/journey_art/`), never "map": that word is the Y map's.

## The picture

One painted world of 1280 x 720 art pixels, a piece of land broken off and floating in the void, as every room of the game does. It is cut open at its front, so what is under the ground is seen. One road goes through all of it, from the bottom left to the top, in one long S:

| | Where | Known by | Light |
| --- | --- | --- | --- |
| The hub | a small islet in the void at the bottom left | its gong and its rune circle; a bridge of glyphs leads from it | its own fire |
| The Vaults | under the ground, in the cut: a low hall, stairs, a hall over it | pillars, coffins, a shaft of light from above | candles |
| The Graveyard | on the hill straight above | dead giant staffs before a huge moon, their long shades | the moon, blue lanterns |
| The Lost Shore | down the hill: sand and sea, the jungle behind it; the sea falls over the land's edge | palms, a wreck, the jungle's dark | the last ember of the day on the water |
| The Castle Gardens | on the cliff over the jungle | clipped hedges, a round pond, statues, straight walks | rows of lamps |
| The Wizard's Castle | on its crag, highest and largest against the sky | its great tower wears his hat | one lit window, his shadow going past it |

**One light:** the moon, at the top left. What burns (candles, lanterns, lamps, the window) adds to it and comes alight with its place.

**A place's three states.** Behind: awake, its lamps lit. Here: awake. Ahead: asleep, drawn from the same picture in one cold dark with mist lying in it, so its shape is a hint; the castle's one window is lit from the first moment: he is always there.

**On the road** stand the ten who wait on it, small: at each place's middle its mini boss's post, at its end its boss as drawn in the game. Ahead they are dark, only their eyes glow. Beaten, a boss lies knocked over with its eyes shut and a plaster on, a mini boss's post is broken off. Which mini boss a run rolls is not told ahead.

**Words:** the place's name as the party comes to it, and nothing else.

## How it is drawn

- `tools/journey_art/` (numpy, as `tools/menu_art/`) paints it, with the game's own things redrawn small from their parts (`tools/sprite_rules.py`), so they are this game's.
- Two pictures of the whole world: `world.png` as the moon has it, `lamps.png` what the lamps add; and `places.png`, quarter size, saying how much of each pixel is which place's, where water is and where mist lies. One shader over one rectangle makes every state of every place out of these three: no layers, no redraw.
- What lives: the shader's (water, falls, flames' breath, mist, stars) and few sprites of one atlas (flag, gulls, his shadow, those who wait, the staffs).
- The camera is the picture's place and size: it follows close at twice the size (whole art pixels) and draws back to the whole.

## When it shows, and what waits for what

- **A run's start** and **a saved run continued:** it stands in the loading screen's place, over the same work. The loading screen keeps every rule it has (what it waits for, what it sends); the journey is only what is seen of it. The world is told shown once the view has settled and the walk is done, whichever is later.
- **After a place's boss, before the next place:** the move between the two rooms (`MoveFade`) is where it comes in. The next place's room is laid behind it. The game stands by a stop of its own, a small state of Flow's beside `BossIntroHold`: begun by the move, ended by the command any seat's screen sends when its walk is done, or a limit in ticks. So it is the same tick on every machine, nobody is held by another, and it can never hang.
- **Any player's A** hurries the walk; a second closes it as soon as what loads behind it is done.
- **Never** in a world run, for automation (tests, bots, the bench), under a replay's own rules, or in the hub. A friend coming in during it arrives after it.
- **After the castle** the ending comes as today, with no journey: the way is walked.

## The walk

Four to six seconds. The party's own staffs, head and colour as they look now, hop along the road from the place won to the next: each its own gait, one lags and hurries after, one looks round, they bump as they stop. As they come in the mist lifts, then the lamps light one after another along the road, then the name.

## Steps

1. This plan. 2. The picture, two states, to the owner. 3. The shader, the living parts and the still. 4. The walk and its sound. 5. When it shows: the loading screen's place, Flow's stop, the command. 6. Tests, measures (the web at 4K), docs, review, one PR.
