# The players' looks: a staff with weight

**The owner, 2026-12-23:** "Can you also make better animations for the players animations / VFX?" Drawing only: no rule, timing, speed, size or reach changes, and nothing is shown later than it happens.

## What was wrong (strips of every moment, `tests/screenshots/shot_player_looks.gd`)

| Moment, most seen first | Before | Now |
| --- | --- | --- |
| Standing | a 1 px bob, nothing else moves | a slower, deeper bob (1.8 px) and a slight sway; the wrap's loose ends hang and stir; blinks close and open |
| Start, walk, stop | the sprite slides, rigid | leans into the walk, the head left behind at a start and swinging on past a stop, the wrap trailing |
| Turning the aim | the next frame of 16, at once | the same frame at once (the aim is never late), its head swinging the last few degrees into place |
| Casting | strong already in the wind-ups, the cues and the morphs | those as they were; the staff kicks back as the cast leaves, by the cast's damage; the eyes narrow in a wind-up |
| A press with no mana | nothing at all | a cough: the head shakes, three grey puffs, worried brows |
| Hit | a flash, the same from every side | thrown away from who dealt it, the head whipping after it, eyes wide and then narrow, and a small bow on that side |
| Dash | its stretch and its ghosts went on and off in one frame | both ease in and out; the ghosts fall apart |
| Low health | nothing on the body | sags, wavers, heavy eyes, worried brows (under 30%) |
| Down, revived | on the floor in one frame, up in one frame | falls, bounces, goes dark, its light leaving the head; the light comes back as it gets up |
| Its player in another body | looks as if somebody were in it | dozes: sagging, eyes nearly shut, a little darker |
| Protected | opacity on and off in one frame | fades |
| A morph or a swing broken off | gone in one frame | the form falls back into the staff and the staff home to its hand over 0.1 s |
| Landing, a teleport's arrival, a pickup, a won run | nothing on the body | a squash, a stretch, a small squash with raised brows, hops |
| Burning, frozen, swapping staffs | read well | as they were |

## How it is built

`StaffLook` stays the one look that reads the body; it hands the parts to three small pieces, each drawn only and with no game rule in it (gameplay/player/README.md):

- `StaffMotion`: springs. It is told what happened (`turned`, `kicked`, `struck`, `bumped`, `lie`, `cough`, `cheer`), stepped once a frame, and answers where and how the staff is drawn.
- `StaffTassel`: the wrap's two loose ends, chains of five joints.
- `StaffMarks`: the short marks (the bow, the puffs, the head's light).

The face took two general switches for it, `Face.lids` (how open the eyes are) and `Face.eased_blinks`; a face whose look sets neither is drawn as before. `BodyView.is_empty()` says a body's own player is in another.

## Control stays honest

- **A standing staff is drawn at most 4 px from its hand** (`StaffMotion.PLACE_MOST`, half the hurt circle's radius of 8), **turned at most 0.3 rad** from the way it points (`TILT_MOST`) and stretched at most 16% (`TALL_MOST`), however much happens at once. The shot still leaves from the hand's own tip, not the drawn one: a walk's lean puts the drawn tip up to 3 px from it, and the very worst of all three limits together 11 px (the longest player staff's 16 px reach), a blow's swing for a few frames.
- **Where an animation strikes a point or has the staff in a form, all of it is off** (its bob alone stays), so a hammer's end still lands on the point it strikes (`test_staff_alignment.gd`).
- The one thing further is the hop of a won run (7 px): the fight is over.
- Nothing jumps: at rest and as states cross (hit in a dash, downed in a swing, revived in the fall, a swing broken off) a frame moves the staff at most 2.5 px and 0.3 rad.

`tests/gameplay/player/test_staff_motion.gd` holds all of these.

## Readable with four

The marks take the player's own light shade or Stone's grey, are no bigger than the staff and are over in half a second; the wrap's ends are the wrap's own Spark, never the player's colour, which stays the head's alone (docs/STYLE.md).

## Cost (four players, before and after)

- The looks pass (`tests/benchmark/looks_cost.gd --enemies=0`, four wizards alone): median 0.14 ms before, 0.30 ms after, so 0.04 ms a staff more, spread over the springs, the wrap's ends, the eyes and the light. It is GDScript for at most four bodies: no kernel is worth it.
- A four-player fight (`play_frames.gd --only="4p together"`): at most 608 draw calls, 587 before. Its frame times on a machine with no GPU say nothing of this change.
- No new texture, shader, mote or light; nothing allocates a frame.
