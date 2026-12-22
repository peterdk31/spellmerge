# Bosses

## Purpose

Boss fights with several phases, fair and readable for 1 to 4 players. The example is **the Old Broom** (`old_broom/`, docs/milestones/boss-old-broom.md).

## What a boss is

A boss is an enemy (content/enemies/README.md) with `boss = true`: **data, with no script of its own**. A behaviour the AI lacks goes into `gameplay/ai/` for every enemy, never into one boss.

- **Data:** an `EnemyBase` (`core/base/enemy_base.gd`) `.tres`: `id` (the folder's name), `display_name`, `lore`, `max_health`, `health_per_player` (share added per player after the first, live), `move_speed`, `contact_damage`, `boss = true`, `size`, `hit_color`, `stats`, `stagger` (`boss`: its kind of stagger meter, which dazes it on a full meter; `mini_boss` for a mini boss, which fights only in a lair, content/room_kinds; gameplay/combat/README.md, "Stagger"), `biomes`, `min_depth`.
- **A mini boss** (the owner, 2026-12-08: the lair, content/room_kinds `lair`): the same data with `stagger = &"mini_boss"`, `boss = true` (it stands at once, its health bar with its name, it never falls), the `biomes` it fights in and its `min_depth`, `health_per_player` above 0 so more players face more of it, and no `boss_intro` (none is played for one). A mini boss is in no fight's budget and never at the way's end: a biome's lair picks one of its mini bosses by chance (`RunContent.mini_boss_pool`), and a biome with none has no lair. It ends when every foe of the room is down, its adds and pieces too. The example is **the Bound Three** (`bound_three/`: three staffs lashed at the hilt, a head each taking turns and setting the next up: the Rime head's frost bolt sticks to a foe and a frost pool falls on it, the Flare head's fan of embers hangs, then flies (thawing a chill), the Cairn head's slam throws heavy stones all round; at half health the binding snaps and the three fly apart, each with its own art, bar and role: the Flare Staff a chaser rushing in, the Rime Staff a lobber calling hail on whom it hits (and, when a foe closes in, a homing frost rune and an ice wall it walks clear of), the Cairn Staff a bruiser that leaps in and swats).
- **Stats:** `stats`, an `ActorStats` (core/base/actor_stats.gd): `power`, `mass`, `spell_scale` (size, never reach), `resist_*`. A phase may set its own (null keeps the last).
- **Lore:** one line, at most 60 characters; `Registry.validate_story` checks it. Add its name and story to docs/STORY.md in the same PR.
- **Staffs:** `StaffCards` sub-resources of its `.tres`, never files in `content/wizard/staffs/`. Each `StaffBase` has `slots`, `wind_up` (the telegraph), `cooldown` (up to 30 s), `first_wait`, its mana, and player card ids in slot order. Moment cues: `wind_cue`, `move_cue`, `cast_cue`, `wall_cue`.
- **Moves** are its cards': a dash's pass is its hurt shape × `radius_mult`, never × `spell_scale`; keep it inside the body's art.
- **Profile:** `profile`, an `AIProfile` sub-resource (never in `content/enemies/profiles/`): `aim_lock`, `turns`. Running up for a long move and walking round props are the AI's.
- **Hovering** (any enemy): by the relic that does it, `relics = [&"trailing_hem"]` (content/relics; the owner, 2026-12-22: "There should be no special boss handling for hover"). The body floats over props' ground and pits, never over a wall or the void; its shots, being hit and its touch are as any body's. Its AI knows, and it is drawn floating over what it passes, its shadow on the floor.
- **Relics** (any enemy): `relics`, ids of content/relics, worn in its own relic slots; what an enemy cannot wear is refused by the content check (content/relics/README.md, "Enemies wear relics too"). To let players win what it wears, give the chance in `relic_drops` (`{&"trailing_hem": 0.25}`: laid where it dies about one time in four, on top of its room's chest). Trailing Hem lies in no chest, so that is the only way to it; the other relics lie in the chests too (`content/rewards/boss.tres`).
- **Vanishing and appearing elsewhere** (any enemy): by the relic that does it: `&"glimmer_cape"` in `relics`, and in a `profile` a plan of how it uses it (`relic_plans`, a `RelicPlan`, core/base/relic_plan.gd; a phase's profile gives its own, or none): `relic`, `every` (the least time between two, and before the first; a relic that recharges longer sets the pace), `clearance` (the least pixels from every wizard where it appears), `most_below` (the most a wizard may be below there; 0: no limit), `quiet_seconds` (walking but casting nothing after). How long it takes, how far it goes and how long it recharges are the relic's. Its AI uses it between two casts, never in one, and stays put when no place is free. With `&"trailing_hem"` too it crosses props and pits.
- **Phases:** `phases`, `EnemyPhase`: a condition (`health_below` or `after_seconds`), once, in order; protected for `transition`; then its `staffs` (list all, including ones that stay), `stats`, `profile`, `look` (`PhaseLook`: texture, face style, `face_row`, size, `parts`, `motes`, `motes_on`, `sound`, `cue`), `intensity`.
- **Waiting:** the next phase waits, whatever its condition, while adds hold the boss and while the daze its phase asked for lasts, so a held phase between two others needs no time of its own: give the one after it the same `health_below`.
- **Clearing the air** (`EnemyPhase.clears_air`): as the phase starts every live spell of the boss ends quietly (bolts, beams, totems, a cast winding up; a beam hurts no more at once and its look dies out over a moment) and its earlier phases' adds crumble (but those that `stay`). A wizard's spells, and a bolt a wizard turned back, stay.
- **Bursting** (`EnemyPhase.bursts`, the last phase only): the body splits into separate enemies instead of sharing health: as the phase's `transition` ends Flow stands its adds (an entry with `stays` outlives it) and the body crumbles (its parts flying apart, its phase's `burst_sound`), so the fight goes on until every piece is down; if no piece can stand, it lives on and never bursts (the owner, 2026-12-09: never won for free). Its payoff (its coins, its death's stop, its `death_sound` and boss death cue) waits for the last of its pieces (`burst_paid`, the owner, 2026-12-09). Give the pieces `shows_bar` so each has a bar of its own. The pieces' data may live in the boss's folder, in a folder named by their id (`<id>/<piece_id>/<piece_id>.tres`, the Bound Three's `flare_staff/`, `rime_staff/` and `cairn_staff/`), so deleting the boss's folder deletes them too.
- **Adds:** `EnemyPhase.adds` (`EnemyAdds`, core/base/enemy_adds.gd: `enemy` (never a boss), counts per player, waves, caps, `at`, `stays`); they crumble when the boss dies, unless they `stay`. More an entry may say, each by itself, for any enemy (`tests/gameplay/flow/test_flow_adds_more.gd` plays each):
  - **Waking props:** `at = PROPS` with `prop_roles` (`PropBase.role`): each add takes the place of such a prop of the boss's room, the nearest to the boss first, and the prop goes; `every_prop` wakes them all, however few the call names (1 at least). With none left the rest stand on the ring, so a boss needs no props to be whole. `leaves_prop` puts the prop an add woke from back where the add falls, in its state `leaves_state` (a lying one), to be woken again (not while it still fades in, about a second). Give such a state no `blocks`. A prop somebody possesses does not wake.
  - **Their time:** `gap`: seconds between one add of a call and the next (all at once without). `after_last`: a wave comes that long after the last of the entry's adds fell, instead of `every`'s clock. Neither counts while the boss is possessed; a call still coming ends with its phase.
  - **Their own numbers:** `health`, `health_per_player` (the share more for each player after the first) and `staffs` (as a phase's `staffs`), in place of the enemy's own; so one enemy serves as several adds.
  - **An element lent:** `lends`, an element card the boss's staffs take on while an add of the entry lives. All that lend do so together (the owner, 2026-12-22), each its own element; one falling takes only its own away. Two lending the same count once, until both are down. Each takes an empty slot before each carrier, or, with no such slot, one free after the cards (they go in front). With too few the first raised go in and the others wait for a place, so **leave as many slots empty before the carrier as elements can be lent at once**. They stand on the staff in the order of the phase's entries, however they rose, so the same adds standing always make the same spell. **The entries' order matters:** the elements of one hit act in turn and react with each other (content/spells/README.md, "Reactions"); a beam of fire, frost and storm does a wizard held in it 24 a second, of frost, storm and fire 42 (measured 2026-12-22). The element's own mana counts. The staffs change between casts, never in one: a cast winding up, a burst still leaving and a carrier held on finish as they began, and a bolt in the air keeps the element it was cast with. **The beams that burn change at once**, as an element comes and as one goes (the owner, 2026-12-22), held ones too: each burns on where it is, with the new hits, colour and sound, the new look running down it from the staff. Any other carrier held on without end never changes.
  - **Circling:** `circle_radius` (px), `circle_speed` (degrees a second, below 0 the other way), `circle_slide` (px/s, faster than the circle turns): once risen the adds slide to their places, evenly round, and go along with them, past props and over holes but not through walls. A fallen one leaves its place empty for the next. A chill slows one, a freeze or daze holds it, and it catches up; one a wizard possesses is theirs to walk (let go over a hole or a prop, it first glides to the nearest clear ground). The circle follows the boss, possessed or not.
  - **A thread to each:** every add that lends or holds shows a thin slack thread to the boss (gameplay/feel/threads.gd), in its element's colour, or pale for one that only holds; it snaps as the add falls. Nothing to set.
  - **Holding it:** `holds`: the boss can't be hurt from the phase's start until the last of its holding adds falls (several entries may hold it together, each with staffs of its own). `EnemyPhase.held_most`: after so many seconds they crumble by themselves and it is free, so a hold is never a dead end. A hold with nobody standing is none.
  - **Dazing it:** `dazes`: as the last such add falls the boss is dazed for `EnemyPhase.daze_seconds` and takes `daze_takes` times a hit's damage meanwhile (burns too), also for adds that only surround it, and again for each wave broken (give the wave an `after_last` longer than the daze). Never when they crumbled by themselves. The stagger meter's daze stays as it is.
  - **How many are left:** `Phases.adds_left()` (`adds_left_of(entry)`): the adds of the phase in play alive or still to come.
- **Scene:** an actor like an enemy's (see the broom's); `Stats` is added by the body from its data.
- **Sounds:** its cues are `content/cues/` files with a prefix of its own (cues must sit in `content/cues`); each names a sound id whose recipe is `audio/sfx/<id>/`. A cue's `held` part lasts as long as its moment. `death_sound` replaces `boss_death`'s.
- **Intro:** `boss_intro`, a `BossIntro` sub-resource (core/base/boss_intro.gd; docs/milestones/boss-intro.md): `portrait` (three 96×96 frames, or 192×192 at `@2x`: rest, mean, eyes), `lines` (at most three, at most 60 characters, the boss alone speaking), `accent` (a docs/STYLE.md ramp), `dark_cue`, `reveal_cue`. Checked by `BossIntro.problems`.
- **Entrance** (optional): `entrance`, a `BossEntrance` sub-resource (core/base/boss_entrance.gd): the boss lies asleep where it stands, with no bar and no music, untouchable and touching nobody, until a standing player's body comes within `near` px; it then comes in over `seconds` whoever leaves, and its intro, its bar and its fight start as it stands. `stages` (`EntranceStage`: `id`, `from`, `to`, `cue`) say what comes when; the scene's parts name them (`BodyPart.comes`, with `buried` px out of the ground; `lights`; `SpiritBody.eyes_open`, `tear_falls`). `ground` is how far the earth breaks (px), `accent` its light, `wisps_in` the stage wisps are drawn in at, from `wisps_from` px, `breaks_in` the stage the earth breaks in, `lent_in` the stage light streams in from the props that lend it (`PropBase.lends_light`) within `lent_from` px, `dims_in` the stage the room's lights burn low in (by `dims`, `dims_from` px round); a stage's `shake` shakes the screen through it. With none a boss stands at once. Example: `last_mourner`. Look at it with `tests/screenshots/shot_boss_entrance.gd`.
- **Music:** `music`, a `MusicTrack` (core/base/music_track.gd); each phase raises the intensity. A boss that bursts shares its track with its pieces (one `MusicTrack` file in its folder), and they start it where the burst left it (`EnemyBase.music_from`), so the music goes on (the Bound Three's `music.tres`, its score `audio/music/boss_bound_three/`).
- **Room (optional):** a `boss` kind room in its biome, in a folder of its own (`content/rooms/<biome>/boss_<id>/`). The fight must work in any room.

### Its look

A **layered body**: its `Sprite` shows no art and holds `BodyPart` nodes (gameplay/actor/body_part.gd) in a tree (`position` is the pivot, `offset` places the art, `show_behind_parent`). Numbers (`lean`, `lag`, `swish`, `squash`, `sway`, `bob`, `phase`, `slump`, `shudder`, `tap`, `fling`, `carries_face`, ...); `pose_frames` per `BodyPose.Pose` (IDLE, WINDUP, MOVE, WALL, HURT, CAST, TRANSITION). Its face is its own: `Face` names a `FaceArt` (core/base/face_art.gd) with its own eye and brow sheets in the shared layout. A part `over_beams` (one the body's beams start behind) lies over beams, the rest under them. On death the parts fly apart (gameplay/feel/remnants.gd). All of it is drawn only. A one-sprite boss still works.

**A body of light** (a ghost, a flame): a `SpiritBody` part whose `material` is a `.gdshader` in the boss's own folder, which hears what the body does (hovering, winding up, a beam out, ghost form in a phase change, dazed, hurt, faded away, dying) by the uniforms of gameplay/actor/spirit_body.gd, all eased; its pieces are the `BodyPart`s under it, and a `BodyLamp` lights the ground. With `over_beams` what it is made of lies over beams, its glow under them, and its own beams shine through it by `lets_through`. Its shader is warmed by itself. docs/STYLE.md, "A body of light", says how it is drawn; the Last Mourner's is the example. `tests/screenshots/shot_spirit_bodies.gd` films every state of every such boss (`-- --clip`).

Reviewed in play: `tests/screenshots/shot_boss_looks.gd` films every boss's poses (`boss_<id>_<clip>`, `boss_<id>_sheet`): `ci/build/build.sh --quick --screenshots` with `SHOTS_ONLY=shot_boss_looks`.

### What is still engine work

A boss needing one of these needs the general piece built in the shared engine first, for every enemy: several bodies sharing health or a phase; attached parts with their own health; an arena that changes in play; a body bigger than the screen; invulnerability by a condition; reading another body's cards.

## Contract

- A boss is one folder, `content/bosses/<id>/`: its `.tres` (staffs, profiles, phase looks as sub-resources), `.tscn`, sprites, a body of light's `.gdshader`, `assets.json` and its own test `test_<id>.gd`. `EnemyBase.problems()` must be empty.
- Each phase changes behaviour clearly; every attack has a visible telegraph (`wind_up` and the cast's lane). Never hit without warning.
- Targeting considers every player (seats 0–3); a downed player can be revived; the fight never waits for anyone.
- Use pools and the projectile manager; respect the projectile cap. Communicate only through `core/` events. Original names and art only.
- **A boss can be deleted by deleting its files:** its folder, its room, its prefixed cues, its `audio/` sounds and music with their `audio/manifest.json` lines, its docs/STORY.md lines. No general code, test or default names a boss or is tuned to it. A boss-behaviour test builds its own small boss (`tests/gameplay/ai/test_ai_phases.gd`); content-walking tests find bosses through the registry and pass with none.

## Allowed files

`.tres`, `.gd` (its test only), `.tscn` (text), sprites (`.png` or `.svg`), `assets.json`, plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB otherwise. Boss audio goes through the Audio area. Typed GDScript only; no banned APIs.

## Steps

1. Copy `old_broom/` to `content/bosses/<id>/`, rename its files; set `id` (the boss's and each staff's) to the folder's name; point `scene` and sprites at the new folder.
2. Give it a name and a line of lore; add both to docs/STORY.md.
3. Write its staffs, profile and phases in the `.tres`; set `biomes`.
4. Replace the parts' art (`tools/enemy_art.py` or `tools/pixel_grid.py`), their numbers and the face sheets; list each sprite in `assets.json`; commit the `.uid` and `.import` files.
5. Rewrite its test for its own data; play it in a one-room run (`bench/pinned_run.gd`, `fill` boss).
6. Run the checks; open a PR with a GIF or video of the whole fight.

## Example to copy

`content/bosses/old_broom/`: `old_broom.tres` (Sweep, dust flick, swat, Big Sweep; phase 2 "Spring cleaning" under 55%), `old_broom.tscn` (`Head`, `Handle`, `Binding`), `@2x` art, `portrait@2x.svg`, `eyes@2x.svg`, `brows@2x.svg`, `assets.json`, `test_old_broom.gd`.

## Tests

- `content/bosses/<id>/test_<id>.gd`, `tests/content/bosses/test_boss_intros.gd`, `tests/gameplay/ai/test_ai_phases.gd` (a bursting phase too), `tests/gameplay/flow/test_flow_adds.gd` (adds that stay), `tests/screenshots/shot_boss_looks.gd` (a boss its biome's first room does not stand, a mini boss, is played as the one boss of a biome of its own).

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

## Review questions

- Is the fight fair: all attacks telegraphed and avoidable? Spectacle and distinct phases?
- Does it scale from 1 to 4 players?
- Can it be deleted by deleting its files, with nothing else naming it?

History and reasons: [docs/history/content-bosses-README.md](../../docs/history/content-bosses-README.md).
