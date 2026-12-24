# The players' looks: a staff with weight

**The owner, 2026-12-23:** "Can you also make better animations for the players animations / VFX?" Drawing only: no rule, timing, speed, size or reach changes, and nothing is shown later than it happens.

## What was wrong (strips of every moment, `tests/screenshots/shot_player_looks.gd`)

| Moment, most seen first | Before | Now |
| --- | --- | --- |
| Standing | a 1 px bob, nothing else moves | a slower, deeper bob (1.8 px) and a slight sway; the wrap's loose ends hang and stir; blinks close and open |
| Start, walk, stop | the sprite slides, rigid | leans well into the walk, the head left behind at a start and swinging far past a stop and back, the shaft giving, the wrap trailing; a hard stop or turn skids in a puff of dust |
| Turning the aim | the next frame of 16, at once | the same frame at once (the aim is never late), its head swinging the last few degrees into place |
| Casting | strong already in the wind-ups, the cues and the morphs | those as they were; the staff kicks back as the cast leaves, by the cast's damage; the eyes narrow in a wind-up; after it the head smokes (fire, a plain spell), drips (frost, water, oil) or crackles (lightning, storm) in the spell's tint |
| A press with no mana | nothing at all | a cough: the head shakes, three grey puffs, worried brows |
| Hit | a flash, the same from every side | thrown away from who dealt it, the head whipping after it, eyes wide and then narrow, and a small bow on that side |
| Dash | its stretch and its ghosts went on and off in one frame | ducks in its first two frames, already on its way (nothing is delayed), then stretches by 40%, eyes shut tight and trailing; three ghosts in the player's light that fall apart; it comes down in a ring of dust and springs back |
| Low health | nothing on the body | sags, wavers, heavy eyes, worried brows (under 30%) |
| Down, revived | on the floor in one frame, up in one frame | falls, bounces, goes dark, its light leaving the head; the light comes back as it gets up |
| Its player in another body | looks as if somebody were in it | dozes: sagging, eyes nearly shut, a little darker |
| Protected | opacity on and off in one frame | fades |
| A morph or a swing broken off | gone in one frame | the form falls back into the staff and the staff home to its hand over 0.1 s |
| Landing, a teleport's arrival, a pickup, a won run | nothing on the body | a squash, a stretch, a small squash with raised brows; a won run is hops, a spin and sparks, each staff its own (`PlayerMotion.CHEERS`, by its face's style) |
| Burning, frozen, swapping staffs | read well | as they were |

## How it is built

`StaffLook` stays the one look that reads the body; it hands the parts to three small pieces, each drawn only and with no game rule in it (gameplay/player/README.md):

- `PlayerMotion`: springs. It is told what happened (`turned`, `kicked`, `struck`, `bumped`, `lie`, `cough`, `cheer`), stepped once a frame, and answers where and how the staff is drawn.
- `StaffTassel`: the wrap's loose ends, a link and a fork on two springs, drawn once and only turned.
- `StaffMarks`: the short marks (the bow, the head's light, and one pool of 16 grains for dust, smoke, drips, crackles and sparks).

A staff at rest does only its hover: `StaffLook` steps the rest again as soon as anything changes.

The face took two general switches for it, `Face.lids` (how open the eyes are) and `Face.eased_blinks`; a face whose look sets neither is drawn as before. `BodyView.is_empty()` says a body's own player is in another.

## Control stays honest

- **A standing staff is drawn at most 4 px from its hand** (`PlayerMotion.PLACE_MOST`, half the hurt circle's radius of 8), however much happens at once: the middle is what a player dodges by. Its shape does more about that middle: it is turned at most 0.6 rad from the way it points (`TILT_MOST`) and stretched at most 25% (`LONG_MOST`), and springs back in a moment. The shot still leaves from the hand's own tip, not the drawn one: a walk's lean of 0.24 rad puts the drawn tip up to 4 px from it (the longest player staff's reach is 16 px), and the very worst of all three limits together 18 px, for a few frames.
- **Where an animation strikes a point or has the staff in a form, all of it is off** (its bob alone stays), so a hammer's end still lands on the point it strikes (`test_staff_alignment.gd`).
- Two things go further: a dash, whose look is its own, and the hops of a won run (7 to 18 px), when the fight is over.
- Nothing jumps: at rest and as states cross (hit in a dash, downed in a swing, revived in the fall, a swing broken off) a frame moves the staff at most 2.5 px and 0.3 rad.

`tests/gameplay/player/test_player_motion.gd` holds all of these.

## Readable with four

The marks take the player's own light shade or Stone's grey, a cast's grains the spell's own tint, are no bigger than the staff and are over within a second; the wrap's ends are the wrap's own Spark, never the player's colour, which stays the head's alone (docs/STYLE.md).

## Cost (four players, before and after)

The budget (the owner, 2026-12-23: "Performance is key"): four staffs at most 0.1 ms a frame more.

- The looks pass (`tests/benchmark/looks_cost.gd --enemies=0 --steps=3000`, headless): walking in circles, the dearest case, median 0.117 ms before, 0.208 ms after (+0.09 ms); standing (`--still`) 0.120 ms before, 0.092 ms after.
- Draw calls, four players at rest in a room: 63 before and after. In the filmed fight (`shot_player_looks.gd --moments=fight`) at most 158, 155 before: a mark beside a ring or a form is a call of its own while it shows. The wrap's ends, the dust and the sparks are plain rects in the reticle's own batch.
- No new texture, shader, mote or light; nothing allocates a frame.
