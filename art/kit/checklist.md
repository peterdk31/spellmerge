# Spellmerge art checklist

One page. Full rules: docs/STYLE.md (the Style Guide page on the website shows them with pictures).

## The seven rules

1. **32-unit grid, art at 2x detail.** A cell is 32 world units: redrawn art is 64×64 px for it (two art pixels a unit, named `<name>@2x.png` or `.svg`, drawn at half size; `grid_64.svg`), art not yet redrawn 32×32. Bigger things are whole multiples (64×64 units, 96×64).
2. **Light from the top-left.** Highlights on the top and left, shadows on the bottom and right.
3. **1 px dark outline** (`#14121f`) around every object, closed, no gaps.
4. **At most 3 shades per material:** shadow, base, light.
5. **Only the 43 palette colours.** No gradients, blur, antialiasing or partial transparency in the drawn art (an animation may fade it, never blur it; blur is for effects only).
6. **Four players stay readable:** bold silhouettes; the player colours belong to the players only.
7. **Nothing pops:** a change of look animates (frames or continuous; sub-pixel, easing and fades are fine), never one jump.

## Before you open the PR

- [ ] 64×64 per frame at 2x detail, named `<name>@2x` (32×32 for art not yet redrawn; or a whole multiple); an animation is one horizontal strip with the frame count from the table below (each frame twice as wide at 2x).
- [ ] Only palette colours (`palette.hex.txt`, or the `.gpl` palette in your editor).
- [ ] 1 px outline, closed; light from the top-left; at most 3 shades per material.
- [ ] No baked drop shadow, no glow halo; the background is fully transparent (tiles are fully opaque).
- [ ] Reads as a black silhouette at its size in the world, and next to four players; a one-pixel line still reads at the resting zoom 0.8.
- [ ] Floors are flat; walls and raised props have the lit top-left edge. Tiles repeat without a seam.
- [ ] A flat thing on the floor is drawn round; depth from front faces, rims and shadows, never a squashed floor (docs/STYLE.md, "The view").
- [ ] Imports with filtering off (nearest neighbour).
- [ ] Manifest entry in `art/manifest.json` with the honest origin (`human` or `ai`; for AI also tool and prompt).
- [ ] Smooth: a change of look animates between the two looks (frames or continuous), each stage ends where the next begins, and a variant keeps its own shape (docs/STYLE.md, "Smooth").
- [ ] A screenshot of it in the game in the PR.

## Frame counts

Strip sizes are for 32-unit art; at 2x detail each is twice as wide and tall (an idle 256×64).

| Animation | Frames | Strip size | Loops |
| --- | --- | --- | --- |
| Idle | 4 | 128×32 | yes |
| Walk / move | 6 | 192×32 | yes |
| Dodge | 4 | 128×32 | no |
| Cast | 4 | 128×32 | no |
| Hurt | 2 | 64×32 | no |
| Downed | 2 | 64×32 | yes |
| Death | 6 | 192×32 | no |
| Enemy attack | 6 | 192×32 | no |
| Projectile | 2–4 | 64–128×32 | yes |
| Impact / spark | 4 | 128×32 | no |
| Animated tile | 4 | 128×32 | yes |

## Palette

Outline `#14121f`. Shadow / base / light:

- Stone `#2b2840` `#4a4663` `#7a7694`
- Bone `#a39fb8` `#d4d0e0` `#f4f1ea`
- Fire `#8f2d2a` `#e0592f` `#ffa23c`
- Spark `#b8801f` `#f2c230` `#fff3a6`
- Wood `#3d2a2e` `#7a4a35` `#b27a4a`
- Skin `#8a5a44` `#d99a74` `#f5cfa8`
- Player 1 (blue) `#1d3a6b` `#3b73c9` `#7fc0f0`
- Player 2 (rose) `#7a2347` `#d9477a` `#f59ab8`
- Player 3 (green) `#1f4a3a` `#3f8f4f` `#8fd46a`
- Player 4 (purple) `#4a2a6b` `#8a4fc4` `#c99af0`

## Golden examples

Copy their approach, not their pixels. The list is `art/kit/golden.json`.

- Player character (a living staff, at 2x detail): `art/kit/golden_staff@2x.svg`
- Enemy (a stray): `art/kit/golden_stray.svg`
- Raised tile: `art/tilesets/crypt/wall@2x.svg`; flat tile: `art/tilesets/crypt/floor@2x.svg`
- Projectile: `art/vfx/bolt.svg`; impact: `art/vfx/hit_spark.svg`

Art is CC-BY-SA-4.0 by default. Only original work: no ripped assets, no fan art, no names from other works.
