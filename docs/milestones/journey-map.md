# The journey map: the way back up to him

**Status (2026-12-31): built, in two styles the owner tries before one is kept** ("I like 2 and 3. Can we try both out?", then: "Map and painting"). The layout is final: the loop round the shaft.

The owner, 2026-12-31: "We need a "world map" that should display how far along on a chambers run we are. So it should render each biome beautifully on a very good looking map screen that shows when starting the run and after each biome ends. It should have a cool little animation for walking the staffs along to the next biome. The layout should make sense."

In the code it is the **journey** (`hud/panels/journey/`, `art/journey/`, `tools/journey_art/`), never "map": that word is the Y map's.

## The picture

The owner, the same day: "And also the hole from the castle should probably connect the crypt and the castle in a meaningful way", and then: "Not the crypt. The hub!" So the picture is one loop. **The way down** is the shaft: straight and fast, from the hole in the wizard's carpet through crag and earth to the hub. **The way up** is the road: slow and long, round both sides of it.

One painted world of 1280 x 720 art pixels, a piece of land floating in the void and cut open at its front, so what is under the ground is seen. The shaft is its middle; the castle stands on it, the hub hangs under it.

| | Where | Known by | Light |
| --- | --- | --- | --- |
| The hub | the bottom, in the middle: the island of lost things afloat in a hollow under the land, right below the shaft | its gong, the Runekeeper, the fallen tower, its rune circle standing up as light | the circle, the cauldron |
| The Vaults | to the left, under the ground: the lower hall's open arch over the void, stairs, the upper hall | vaults, coffins, moonlight through an open grave | candles |
| The Graveyard | on the hill above it: the road goes left, round, and back along the crest | dead giant staffs before a huge moon, their long shades | the moon, blue lanterns |
| (the bridge) | the road crosses the shaft once, half way, on planks | the way they fell, seen from above | the swirl |
| The Lost Shore | to the right: sand and sea, the jungle behind; the sea falls over the land's edge | palms, a wreck, the jungle's dark | the last ember of the day on the water |
| The Castle Gardens | on the cliff over the jungle | clipped hedges, a glasshouse, a round pond, straight walks | rows of lamps |
| The Wizard's Castle | the top, in the middle, largest against the sky | its great tower wears his hat; the room at its foot is open, with the hole in its carpet | one lit window, his shadow going past it |

**The shaft** is a well of dressed stone, as in the main menu's picture. Warm light falls into it from the hole, four thin ribbons of the menu's swirl wind down it, and lost things have caught on its ledges (a slipper, a teacup, a book, a hat, a duck). Now and then something small falls all the way. It is always awake, whatever is asleep round it.

**From the hub into the Vaults** the party goes by the rune circle: it stands up as light, and lays stones of runes over the void to the lower hall's open arch, one lighting after the other under their hops.

**What the picture settles:** the hub is lowest, the Vaults lie over it, and every place after is higher. docs/STORY.md's canon 4 said the opposite of the Graveyard and the Shore and was turned round with it.

**One light:** the moon, at the top left. What burns (candles, lanterns, lamps, the window) adds to it and comes alight with its place.

**A place's three states.** Behind: awake, its lamps lit. Here: awake. Ahead: asleep, drawn from the same picture in one cold dark with mist lying in it, so its shape is a hint; the castle's one window is lit from the first moment: he is always there.

**On the road** stand the ten who wait on it, small: at each place's middle its mini boss's post, at its end its boss as drawn in the game. Ahead they are dark, only their eyes glow. Beaten, a boss lies knocked over with its eyes shut and a plaster on, a mini boss's post is broken off. Which mini boss a run rolls is not told ahead.

**Words:** the place's name as the party comes to it, and nothing else.

## Two styles, one journey

**One of everything but the look.** The road, the places, who waits and where names stand are `hud/panels/journey/road.json` (`JourneyRoad`), written by `python3 tools/journey_art` from `plan.py`. The party's walk (`JourneyWalk`) moves a plain `JourneyView`: where each staff's foot is, how far each place has woken, how far the road is walked, what of the picture is seen. A **style** (`JourneyStyle`) draws that view and names its sounds. It decides nothing, and neither style knows of the other.

- **The painting** (`painting/`): the world by moonlight, what the lamps add to it and whose each point is, as three pictures; one shader makes every state of every place out of them. The stones of the road turn gold under the staffs, moonlight turns to colour from the gate on, the lamps catch one after another. Alive in it: the sea, the falling things and ribbons in the shaft, his shadow going past the window, pennants, gulls, leaves, a moth.
- **The wizard's map** (`ink/`): his own map on old paper by a candle. Places ahead are pencilled; as the party comes the quill inks the lines and the colour spreads after it with a wet edge; a red dashed line inks itself behind them.

**Whose turn it is:** a new run takes the next style, a saved run gone on with keeps the last (`JourneyStyles.turn`). It is written in this machine's settings (`journey_style_last`), so two machines in one run may show two styles; nothing of the game reads it. The developer menu (Tools, "Journey") pins one, and shows any way of the run at once with one to four staffs.

**Only the style that shows is loaded** (`JourneyPictures`), on the loader's threads, and let go as the run ends.

**To drop one:** delete its line in `journey_styles.gd` (and its name there), then `hud/panels/journey/<id>/`, `art/journey/<id>/`, `audio/sfx/journey_<id>_*/` and `tools/journey_art/<id>/` with its name in `bake.py`'s STYLES. With one left the turn is always its.

## When it shows, and what waits for what

- **A run's start** and **a saved run continued:** it stands in the loading screen's place, over the same work. The loading screen keeps every rule it has (what it waits for, what it sends); the journey is only what is seen of it. The world is told shown once the view has settled and the walk is done, whichever is later.
- **After a place's boss, before the next place:** the move between the two rooms (`MoveFade`) is where it comes in. The next place's room is laid behind it. The game stands by a stop of its own, a small state of Flow's beside `BossIntroHold`: begun by the move, ended by the command any seat's screen sends when its walk is done, or a limit in ticks. So it is the same tick on every machine, nobody is held by another, and it can never hang.
- **Any player's A** hurries the walk; a second closes it as soon as what loads behind it is done.
- **Never** in a world run, for automation (tests, bots, the bench), under a replay's own rules, or in the hub. A friend coming in during it arrives after it.
- **After the castle** the ending comes as today, with no journey: the way is walked.

## The walk

Four to six seconds. The party's own staffs, head and colour as they look now, hop along the road from the place won to the next: each its own gait, one lags and hurries after, one looks round, they bump as they stop. As they come in the mist lifts, then the lamps light one after another along the road, then the name.

## What it costs

Measured on the web build in Chrome on a 4-core cloud machine without a GPU (2026-12-31, four staffs, the way from the shore to the gardens, two builds, two or three showings each after the first), the draws counted and not made, as `tools/web_budget.py` does:

| | The painting | The wizard's map |
| --- | --- | --- |
| The main thread a frame, the engine with it (median, 95th percentile) | 5 to 7 ms, 6 to 10 ms | 5 to 6 ms, 5 to 8 ms |
| Draw calls a frame | 36 | 45 |
| Video memory while a run holds it | 8 MB | 11 MB |
| Download: pictures, sounds | 0.5 MB, 0.13 MB | 0.75 MB, 0.13 MB |
| Until its pictures are there, from asking (the first one of a session, then) | 0.35 s | 0.47 s |

The game's picture is 1280 x 720 whatever the screen, so a 4K window costs these shaders no more. **Not measured:** the drawing itself on a real graphics card.

### At a run's start

The owner, 2026-12-31: "When the map zoomed out, the framerate dropped significantly. Also there was a loading bar for a second or so, before the map was shown." The whole world is made in the same frames, and at a loading screen's share of each. So:

- **The world gives way to the picture** (`TreeLater.Picture`, said by the journey's screen each frame, heard by the Tick between two slices): while the party walks a frame gives it 3 ms (`Tick.MOVING_SLICE_USEC`) and no part known to be long (`TreeLater.heavy`); while all of the picture moves (it draws back) nothing at all; standing, a loading screen's share as before. A piece's ground cover is a slice of its own now, so that none is as long. When the world is made, never what: the same start on every machine.
- **Its pictures are there before the press**: loaded on the loader's threads as the hub stands with a run of rooms chosen (`run_foreseen`), or as the party gathers for a saved one (`saved_run_foreseen`). That is 8 MB (the painting) or 11 MB (the wizard's map) of video memory in the hub. The style is the one whose turn comes; the turn is taken only as the run begins.
- **The run's map is made ahead** too, on the worker that makes a world (`WorldAhead`): it was most of the wait.
- **The loading screen says nothing before a journey** for its first second (`is_quiet`): only its colour.

The same machine and web build, one player, one start each (the drawing itself again counted, not made):

| | Painting, before | after | Wizard's map, before | after |
| --- | --- | --- | --- | --- |
| The picture drawing back: a frame's work, median, longest | 28.5 ms, 95 ms | 3.3 ms, 4.6 ms | 58.8 ms, 137 ms | 2.9 ms, 3.7 ms |
| Frames over 25 ms in it | 32 of 34 | 0 of 69 | 20 of 31 | 0 of 68 |
| The party walking: median, 95th percentile | 28.1 ms, 46 ms | 14.3 ms, 24 ms | 27.7 ms, 45 ms | 10.3 ms, 22 ms |
| From the press to the picture (1.2 s of it the party rising) | 2.5 s | 2.3 s | 2.7 s | 2.1 s |
| The loading bar before it | 0.36 s | none | 0.52 s | none |
| From the press to the run's first tick | 9.5 s | 12.6 s | 8.6 s | 10.8 s |

The last row is the price: what the walk no longer hides comes after it, under the picture standing whole, where single frames still take 100 to 350 ms. **Not measured:** a real graphics card. If the picture stutters on one as it draws back, the developer menu tells which it is (Tools, Journey, A run's start): that shows the same way with no world being made. **A saved run gone on with** is not in the table: its world is laid in one piece before the picture shows (as before), in the dark; its first looks wait until the picture has drawn back a little.

Whose staffs are drawn: Flow says them with `journey_opened` (each seat's first in hand), so the picture shows the party's own at a run's start too, where no wizard stands yet.
