# Enemies

## Purpose

Regular enemies: a body, its staffs and how it plays them, with clear telegraphs, distinct roles, fair at any player count. An enemy is data (`EnemyBase`, `core/base/enemy_base.gd`) and a scene. The example to copy is the Cinder Rod, `content/enemies/ember_imp/`.

## Contract

- **One folder per enemy:** a `.tres` on `EnemyBase` (`id`, `display_name`, `max_health`, `move_speed`, `contact_damage`, `scene`, `elite_scene` (its scene as an elite, where that has a look of its own: the same body but for its look), `size`, `hit_color`, `staffs` (each a `StaffCards`: `staff`, `cards`, `sigils`, `uses`), `relics` (ids of content/relics it wears, content/relics/README.md, "Enemies wear relics too"), `relic_drops` (a relic it wears to the chance, above 0 and at most 1, that it is laid where the foe dies, on top of all else it gives, a boss's too: `{&"trailing_hem": 0.25}`), `profile`, `phases`, `lore`, `stats` (an `ActorStats`, null for the defaults), `stagger` (its kind of stagger meter, a row of `gameplay/combat/stagger_rules.tres`: `enemy` by default, an elite's taking `elite`; `mini_boss` for a mini boss, which dazes on a full meter and fights only in a mini boss's room, never in a fight's budget, content/room_kinds; gameplay/combat/README.md, "Stagger")), a `.tscn` scene (an actor) and sprites.
- **No `.gd` per enemy, a boss included:** how it fights comes from its staffs and profile; a kind of behaviour the AI lacks goes into `gameplay/ai/behaviours/` for every enemy.
- **Every enemy plays by the enemy AI** (dummies and swarmers included): its scene has an `AIController`, its data a `profile`.
- **Staffs:** 1–4 `staffs`, each a `StaffCards` (a `StaffBase` with `max_mana`, `mana_regen` and `cards`, player card ids by slot, no more than its slots). No staff = it only chases and hurts by `contact_damage`; but no enemy or boss hurts by touch (the owner, 2026-12-14: `contact_damage = 0` for all, checked by `tests/content/enemies/test_enemy_data.gd`): each fights only by its staffs, a close-in one by a melee staff such as a Katana. The enemy pays mana like a player; range comes from its staffs' reach, its telegraph from the staff's `wind_up`, its lane from the cast card's `wind_cue`. `orbit_turns_back` on it turns every second cast's circling spells (Orbit) the other way; off by default. `ring_turn` is how far each cast's ring (Nova) stands turned on from the last one's, as a share of the gap between two of its ways (the default never lines two up; a small one makes a turning wheel, below 0 the other way). `pours` makes a staff held on wind up only once. `StaffCards.levels` gives its cards levels by slot.
- **What a staff is for** (optional): a staff's entry may list `uses`, the AI's behaviours that may press it: `fight`, `hop`, `close_in`, `run_up`, `dodge`, `evade`, `guard`, `heal_ally`, `open`, `tend` (`StaffUses`). No list: the AI decides, as for every enemy before this. A list only restricts: the staff is pressed for those uses alone, and only when its cast can do the job from where the enemy stands. `problems()` refuses a name that is no use, a use twice and `hop` on an enemy that walks; the enemies' test refuses a use the staff's first cast can never do (gameplay/ai/README.md, "Uses").
- **An enemy that does not walk** has `move_speed = 0` and keeps its `Mover` (a jump needs one). With a staff whose cast moves it (a Leap, a Dash, a Teleport) it gets about by that staff, hop by hop, to where its other staffs can hurt. Say which is which: `uses = [&"hop"]` on the staff to get about by, `uses = [&"fight"]` on the one that strikes. With no lists the AI takes the move that costs most mana for the strike (gameplay/ai/README.md, "Moves").
- **Profiles** (`AIProfile`) are shared presets in `profiles/`: `shooter`, `rusher`, `zoner`, `dummy`, `post`, `swarmer`, `sprayer`, `bearer` (walks straight on, dodges nothing), and `soul` (no enemy's: the Staff Souls sigil's souls, an ally kept on a `leash` by its holder, gameplay/ai/README.md, "Souls"). `profiles/aim_tuning.tres` is the enemies' `AimTuning`, not a profile (gameplay/ai/README.md, "Aim").
- **`weak_to`, `weak_takes`:** a spell's hit with that element does it that many times the harm (the Topiary's fire, double).
- **`shows_lanes`:** its wind-ups' lines on the floor always show, whatever the telegraph settings say. Only for a foe whose whole choice is that line (the Blowpipe).
- `EnemyBase.problems()` must be empty. A boss adds `phases` (`EnemyPhase`) and a `size`.
- The AI targets every actor of another team, never "the player".
- Every attack has a visible telegraph before it deals damage.
- Health and count scale with player count through the base class's scaling, never your own.
- Enemies come from pools; no per-frame allocations. 1 MB per sprite sheet.
- Talk only through `core/` events (`enemy_died`, ...). Original names and art only.
- **Every enemy is a stray**, but the Fallen Staffs below (docs/milestones/M2-living-staffs.md, "The strays"): a staff first: a slim shaft at least about half its height, ferrule at the bottom, its head at the top about as wide as it is hit (docs/milestones/enemy-looks.md, "Loose parts"); a 32-unit body, or a taller one in parts; one sprite or loose parts (`StaffPart`), a `manner` on its `CreatureLook` (how it moves: a preset in `manners/`), the shared `Face` (`gameplay/actor/face.gd`: style `STRAY` or `STRAY_ONE`; `resting_mood` angry; `glow` its element's light shade; `anchor` the left eye's top-left pixel) after its `CreatureLook`. Swarmers (`swarmer` profile) have one short melee staff, a Katana with a wind-up (the owner, 2026-12-14), so a `Caster` and no `Telegraph`.
- **The Fallen Staffs** (`fallen_fire`, `fallen_frost`, `fallen_storm`; docs/milestones/graveyard.md, GY7): broken staffs stuck in the ground that wake. Each body, in parts, is at rest the very picture of an ordinary stuck prop (`broken_crook_stuck`, `broken_claw_stuck`, `broken_ring_stuck`), both drawn by `tools/graveyard_art.py`, half a cell taller than a stray, its live eyes where the prop's are shut. `move_speed` 0, a mass of 20, no staff that moves it, and `CreatureLook.planted` (no hop, no bob, no push or stretch as it casts, no shadow under its own earth): its upper half gets up over its break, slumps dazed and strains off it winding up (a `MendedPart`), its earth stays, but for the little the whole body bends. Its pool holds one cast and fills in 2 s, then it winds up for 0.5 s: a cast about every two and a half seconds. They live in the graveyard alone.
- **The Grave Lantern** (`grave_lantern`): a crook with a lantern that hovers (it wears Trailing Hem, never dropped), stands behind the others and mends them, and hurts nobody (an elite one also fights, with its rolled staffs, and then keeps its range instead). Its lantern swings on its crook, its flame and the light it throws on it (`StaffFlame`, `BodyLamp`), which burn low while its staff recharges. The graveyard alone; no data caps a kind in a room, so its cost (5) keeps it to two at most in nearly every one.
- **The Pallbearer** (`pallbearer`, graveyard.md): a slow one behind a slab, a `FrontGuard` in its scene (gameplay/actor/README.md): shots from its front stop there, it turns slowly, and the slab is down from its hammer's wind-up until a second after. Its slab is a `TurnedPart` that is drawn where it blocks and never moves with the body: only its `Trunk` (`CreatureLook.carried`) and what hangs on that is thrown about by its manner. Both are drawn by `tools/pallbearer_art.py`. It lives in the graveyard alone.
- **The beach's three** (`paddle`, `blowpipe`, `rain_stick`; docs/milestones/third-place.md, BJ3): each poses one choice, played by its own test. The Paddle's spray soaks the floor, which then carries lightning to whoever stands in it; the Blowpipe takes aim along a line that always shows (`shows_lanes`), then blows one fast dart that a standing thicket stops; the Rain Stick throws a shot that rains where it lands, and what its water touches of a burnt or cut thicket grows back at once. Pale bone, teal, green and blue: what wood each shows is dyed or sits between pale parts, so none is a brown foe on brown sand. Each is drawn in 4 or 5 loose parts and tells its wind-up by its outline: a wave crests over the Paddle's hauled-back blade, the Blowpipe swells with breath and its dart slides out, a drop gathers on the Rain Stick's tipping cap (`tests/content/enemies/test_shore_strays.gd`).
- **The gardens' four** (`dibber`, `hoe`, `watering_can`, `topiary`; docs/milestones/castle-gardens.md, CG4): the Dibber walks until a flower bed is between it and its target (`AIProfile.seeks_beds`), so its three plain shots arrive in that bed's element; the Hoe is the melee one; the Watering Can waters a burnt bed back (`StaffUses` `tend`), or an open one a throw away; the Topiary lies in wait as one of the place's bushes (`wakes_within`) and turns shots back with its ring, and its elite has a look of its own (`elite_scene`). Played by `tests/content/enemies/test_gardens_strays.gd`; `tests/screenshots/shot_garden_foes.gd` shows them.
- **The two that fly lying down** (`moth_rod`, graveyard; `parasol`, beach; the owner, 2026-12-24): each wears Trailing Hem, so it hovers over pits (never over the sea or the room's edge), and flies level, head first, as a witch's broom does (`StaffManner.lies`, docs/milestones/enemy-looks.md). What is hit of it is where its head is drawn, not its trailing shaft. The Moth Rod's slow frost hangs still halfway, turns to whoever is nearest and comes on (`slow second_look frost bolt`): step aside twice, the second time after it has turned. The Parasol flies at you shut, stands up and shakes for 0.9 s, then bursts open and lets a ring of storm go that shoves (`storm pulse`): get out of its ring while it shakes, above all with a wall or a pit behind you.
- **Where it fights:** `biomes` (`&"crypt"`; `&"shore"`, the beach of docs/milestones/third-place.md, is in the chamber runs), `cost` in a room's enemy budget (at least 1) and `min_depth` (first map row it may stand in, 0 the first room). A biome's pool is every enemy naming it; no biome (the dummies) = in no run.
- **Coins and keys:** `coins` (to `coins_most`, rolled once a body by the run's chance) go into its bag; dropped on death by `coin_drop_chance`; a boss's go to every player. Coins are the run's main reward (docs/milestones/run-loop.md, RL4, priced against the altars): a cheap foe (cost 1) carries 1 to 2, the others 2 to 3, the tomb cudgel 4 to 6, the boss 25. Keys it carries drop by `key_drop_chance`. An add carries none.
- **Spawning in:** `spawn_style`, a style id from content/spawn_styles, wins over its biome's (`SpawnStyle.pick`); empty takes the biome's, or `rise`.
- **Standing in a room:** a room places an enemy with an `EnemyStandIn` (tools/enemy_stand_in.gd) under `Dummies`; Flow stands the real enemy (content/rooms/README.md).

## Allowed files

`.tres`, `.gd`, `.tscn` (saved as text), sprites (`.png` or `.svg`), plus `.uid`, `.import` and `.license` files. Limits: 1 MB per image, 1 MB for anything else. Typed GDScript only; no banned APIs; load only with literal `res://` paths.

## Steps

1. Copy the example folder and rename it.
2. Edit the `.tres` values and the scene; replace the sprites (see `docs/STYLE.md`).
3. Give it `staffs` and a `profile`; set `biomes`, `cost`, `min_depth`; try it in a run of one room (`bench/pinned_run.gd`).
4. List its art in an `assets.json` in its folder (like `splinter/`); commit the `.uid` files Godot creates.
5. Run the checks below, then open a PR with a short GIF of the enemy in action.

## Example to copy

`content/enemies/ember_imp/` (the Cinder Rod): `ember_imp.tres` (its numbers, one `StaffCards`, its `profile`), `ember_imp.tscn` and its body in loose parts (`<part>@2x.png`, drawn by `tools/enemy_art.py` from `tools/enemy_parts/ember_imp.py`; docs/milestones/enemy-looks.md, "Loose parts"). A new enemy is that folder copied with a new body, face anchor, glow, manner and numbers: no code.

The scene is an **actor**: root a `CharacterBody2D` with `gameplay/actor/actor.gd` (`hand_offset` and `body_offset` (0, -12), `staff_reach` 0; every cast, a circling beam's too, starts at the body's staff tip, `staff_reach` from its hand along its aim, so a tall body whose tip is at its top puts its `hand_offset` there; a living staff keeps it low, so its shots fly where they hit, and from `CreatureLook.TALL` px up its wind-up alone is drawn at its head), children the actor kit's components filled from the `.tres`: `Health`, `Hurtbox`, `Contact`, `Mover`, `Caster`, the `AIController` (`gameplay/ai/ai.gd`; the scene holds no AI numbers), the `CreatureLook` (`gameplay/ai/creature_look.gd`; its `manner` moves the body; loose parts hang under the `Sprite`; a boss's body: content/bosses/README.md, "Its look"), the `Face` (after the look), the `Sprite` (named so: Feel and the totems find it by name) and a `CollisionShape2D`. Leave out what it does not need.

The dummies are actors staked in the floor: `training_dummy/` (the wizard stuffed with straw, a target on his belly; huge health, no Mover, no staff, `post` profile, a `DummyLook` from `gameplay/ai/dummy_look.gd`, which jolts him at a hit and lets him peek when left alone) and `shooting_dummy/`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick --tests
```

Tests: `tests/content/enemies/test_enemy_data.gd` (every enemy's data and scene), `tests/content/enemies/test_strays.gd`, `tests/content/enemies/test_loose_parts.gd`, `tests/content/enemies/test_shore_strays.gd`, `tests/content/enemies/test_gardens_strays.gd`, `tests/content/enemies/test_fallen_staffs.gd`, `tests/content/enemies/test_swarmers.gd`, `tests/content/enemies/test_dummies.gd`, `tests/gameplay/ai/test_ai.gd`, and an enemy's own test in its folder (`spitter/test_spitter.gd`, `grave_lantern/test_grave_lantern.gd`, `pallbearer/test_pallbearer.gd`, `paddle/test_paddle.gd`, `blowpipe/test_blowpipe.gd`, `rain_stick/test_rain_stick.gd`, `moth_rod/test_moth_rod.gd`, `parasol/test_parasol.gd`).

What a new enemy is worth beside the others of its cost: add it to `KINDS` in `tests/bots/enemy_duels_runner.gd` and run `godot --headless --fixed-fps 60 --path . --script res://tests/bots/enemy_duels.gd -- --only=<id>,spitter` (a fighter bot against three of it, twelve times; not in the build). What a crowd of the beach's costs beside the crypt's: `tests/benchmark/foe_cost.gd`.

## Review questions

Besides the general review:

- Are the telegraphs readable at 1× with 4 players and many projectiles on screen?
- Does it scale sensibly from 1 to 4 players?
- Is it a distinct role, not a re-skin of an existing enemy?

History and reasons: [docs/history/content-enemies-README.md](../../docs/history/content-enemies-README.md).
