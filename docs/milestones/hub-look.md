# The hub's look: the Lost and Found

The owner, 2026-12-23: "Also rework the look of the hub. Props and all! The only good thing there currently is the rune keeper!" Of three directions the owner chose A, "The Lost and Found", with a paved square and light from above.

(The altar's rug, teapot and lamps went on 2026-12-30, with the altar itself: [online-runs.md](online-runs.md), step 1c. The heap of lost things stands there now.)

**The idea.** The staffs on the Landing were dropped down the shaft by the wizard. So was everything else he ever lost. The camp is what the staffs built out of it: a cracked cauldron for a fire, a rug and a teapot where a party forms, chests of drawers for the starter builds, a tray for a gong, and the wizard himself, stuffed with straw, with a target on his belly.

It replaces the bare black island of [hub-awakening.md](hub-awakening.md) (HA4) in looks only: the awakening, the magic field, the void, the coast's sockets and what each place does are as they were.

## The rules it is drawn by

- **The Runekeeper is the measure** and is not touched: weight, a slow life at rest, few bright spots, humour. It stands on a dais under the tower's broken window.
- **Ground one can see:** moss, clearly lighter than the void; a flagged square round the great circle, a hearth, and a path to every place. The circle is the one middle.
- **Warm against cold:** fire and lanterns are baked into the floor as smooth pools of light (`tools/ground_dressing.py`), so they cost a frame nothing. The void stays cold.
- **Each thing was something else once,** big, a little crooked, drawn by `tools/hub_art.py`.
- **Each thing rests slowly and answers:** the builds' emblems play when one comes near; the dummies jolt, lose their hats and peek; the gong turns; the lamps on the rug light with their seats.
- **Big wreckage stands on the coast's lip,** where nobody can walk behind it: scenery is never solid (content/rooms/README.md, "The hub").

- **One light, high up the shaft** (2026-12-29): every standing thing and body throws a short live shade the same way (`hub_shades.tres`). The Runekeeper throws none, and nor does the arch, whose shade would fall on it.

## Small life (`gameplay/feel/hub_life.gd`)

A mouse in a thimble hat that raids round the heap; now and then something new falling down the shaft, with a small "oops" from far above; washing that blows as one runs past; a wardrobe that opens as one comes near; moths round the lanterns.

## What bound the layout

- With four players the HUD's panels cover the picture's corners, so the stands moved south and the altar closer in.
- The Runekeeper's fire ring lights the fire and stops at the great circle: a fire straight south of the circle would never be lit. It stands where it stood, and the heap has the middle.
- The six coast sockets and their bridges stay free.
