# AI

## Purpose

Shared enemy behaviours: one AI that plays whatever staffs an actor holds, steering, targeting, the looks, the decoys of the staffs' cards and the souls of their sigils. Enemies in `content/enemies/` configure behaviours from here instead of writing their own. Targeting chooses among every actor of another team, never "the player".

## Contract

- **Public entry scripts:** `ai.gd` (`AIController`), `brain.gd` (`AIBrain`), `behaviour.gd` (`AIBehaviour`), `behaviours.gd` (`AIBehaviours`), `team_board.gd` (`TeamBoard`), `sight.gd` (`AISight`), `creature_look.gd` (`CreatureLook`), `dummy_look.gd` (`DummyLook`), `decoy_controller.gd` (`DecoyController`), `decoy_look.gd` (`DecoyLook`), `soul_look.gd` (`SoulLook`), and the autoload `Entities` (`entities.gd`). Nothing else in the folder is public.
- **Enemies are actors:** an `Actor` root with Health, Hurtbox, Contact, Mover and Caster, filled from its `data` (`EnemyBase`). The components walk, cast and get hurt; this area only decides and draws.
- **`AIController`** (an `ActorController`) writes the actor's intent and nothing else, through its `brain`; profile `profile` or `EnemyBase.profile_or_fallback()`. **Nothing listens on the bus per enemy:** it hears its own actor's `Actor.damaged` and Caster's `staff_built`. All timing runs in `think(actor, delta)` (from `Actor.step`). A minion is an `AIController` of the players' team (`Actor.drive`).
- **`AIBrain`**: the AI of every enemy, minion, boss and test bot. It reads **what each staff casts next as a `CastSense`** (`Caster.next_cast_sense`) and **never names a card id** (`tests/core/test_ai_names_no_card.gd`). It asks every behaviour's `want`, runs the winner's `act`, which writes the plan (`plan_staff`, `plan_move`, `plan_point`, `plan_target`, ...), and carries it out in `state` (CHASE, WINDUP, CHANNEL, RECOVER, REPOSITION, TRANSITION, CALL).
- **A ward** (the owner, 2026-12-04): a brain whose driver names a body to keep by (`AIBrain.ward`, a soul's holder) and whose profile has a `leash` (pixels) stays within it while the ward is in play (downed too): its walk never goes farther out (`_keep_leash`; harmful floor and wells are steered off after it, so they win), a move of its own (a dash, a jump) is pressed only when it ends within the leash or nearer its ward (`within_leash`, asked with the holes in `_lands_on_ground`), `keep by` walks back past the leash, back to its spot (`ward_spot`) when its target is out of its reach from anywhere within the leash, and to its spot with nothing else to do, and its ward hurt is a teammate to heal (`hurt_mate`, though no brain reports a wizard on the board). A profile with no leash, and a brain with no ward, play as before.
- **Enemies telegraph, allies don't:** a wind-up is the staff's data (`CastSense.wind_up`); only a brain that `warns()` (an actor not on the players' team) shows it. `aim_lock` stops the aim in the wind-up and sends `aim_locked`. A new driver cancels winding casts.
- **Black holes** (docs/milestones/black-hole-carrier.md, BH6): every AI reads the projectile manager's open wells (`well_position`, `well_core`, `well_reach`), never a carrier. A well's keep-out circle is its core plus `AISight.WELL_KEEP_SHARE` of the way to the edge of its pull: a line of fire through it is not clear (`fire_clear`: a flying shot there is bent in and eaten; conservative for the few shots a well leaves be, an orbiting or falling one), a body standing in it walks out of it every step (but in a phase's turn), and a move that would come into it turns off (`_steer_off_wells`, as off harmful floor). A well carries no team, so every AI keeps out of the same circle whoever cast it, though a hole pulls only its caster's foes: its own team keeps out of its pull too (an open question for the owner, BH6). A fight values a cast that pulls (`CastSense.pulls`) by the foes within its `pull_reach` of the target (`AIBrain.foes_round`): half as much at a lone foe, more for each other foe in reach, so an enemy casts it into a crowd.
- **No move of its own ends over a hole;** walking stops at a lip. Harmful floor is asked through the bus (`look_harm`, `cover_danger_looked`, `CoverSight`), never by calling the cover area. Items are seen through `ground_looked` (`GroundSight`) and taken by `actor_take_requested`, never by calling Items. Revive reads no coop rule.
- **No pathfinder:** steering plus `AISight.detour`. Every room template is played spawn by spawn by the crypt mite (crypt rework rules CR5, CR6): it must reach a wizard from each enemy spawn, never falling.
- **`AISight`** (static, allocates nothing): `line_clear`, `ground_clear`, `walk_clear`, `feet_clear`, `fire_clear`, `shot_clear`, `stand_clear`, `detour`, `cover`, `flank`, `run_along`, `run_up_spot`, `wells_clear`, `in_well`, `well_along`, `well_keep`. Walking treats holes and props' ground as blocked; fire and cover don't see holes; `fire_clear` minds a prop's tall body and every open well.
- **Behaviours** (`behaviours/`): each one stateless file (`name()`, `want(brain)`, `act(brain)`), one copy shared by every AI; per-AI memory goes in the brain's `picks` and `memo` at the behaviour's `index`. Now: chase, keep range (`position.gd`), fight, flank, close in, dodge, guard, evade, open, run up, heal ally, pick up, revive, hop, keep by.
- **`TeamBoard`**: one per team, stepped by `Entities`, cleared on a new room (reports, spreading slots, the call). Fixed packed arrays; nothing allocated after it is made.
- **`CreatureLook`** (an `ActorLook`): poses, flash, hop, layered bodies (`BodyPose`), phase looks. All of an enemy's drawing is here, none in the AI; a step sets nothing on nodes that did not change. The telegraph lane is the card's `wind_cue` (Feel).
- **`DummyLook`**: the training dummy's `dps()`, `status_text()`, `total_damage`.
- **`Entities`**: decoys and souls ("Souls" below) in a fixed pool (one more ends the oldest; enemies have rows of their own). A decoy is a regular actor aimed by `DecoyController`; no lure; it winds up nothing. A spawn belongs to its `caster` actor id; no group or player index is read. `enemy_gone` ends an enemy's entities. **Its step writes nothing of a node** (perf plan T4-11e, core/sim/README.md, "The tick's thread"): the souls' wisps are written at each tick's end (`hands_views`, `_write_views`; at once after a step by hand), a decoy's looks are left for the frame's looks pass while the Tick steps (`tick_step(delta, TreeLater.held())`), and a decoy's copied look (`DecoyLook.copy_look`) is taken after the steps (the caster's sprite is a node in the tree). The AI's start (`AIController.started`, also a possession's end in a step) asks its body's `face()`, never its children.
- **Everything hurts everything:** an enemy's spells hit other enemies and its blasts hurt it; teams only aim.
- **A body's place is its row of the body table** (perf plan C6b): the AI reads where a body stands with `Actor.place()` (its own, a mate's) or `Actor.place_of(node)` (a target that may be a plain Combat body), never a node's `global_position`. A test that moves a live body moves it with `set_place` / `set_local_place` (core/actors/README.md, "The body table").
- **Nothing allocates per step.** Timers slow by `Combat.pace`. Stay cheap with 100-200 enemies (`tests/benchmark/ai_step.gd`).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Areas never call each other directly; they talk through events ([gameplay/README.md](../README.md)).
- **Events** (defined in `core/events/events.gd`):
  - Sends: `cover_danger_looked`, `aim_locked`, `ground_looked`, `actor_take_requested`, `entity_ended`.
  - Listens to: `entity_spawn_requested`, `entity_end_requested`, `room_entered`, `run_ended` (Entities); `damage_dealt`, `reaction_triggered` (`DummyLook`).

## Aim

An attack leads a moving target by its profile's `lead` and errs by a seeded error drawn once a cast, up to `AIM_ERROR` × (1 − `accuracy`). An enemy's (a brain that `warns()`) is tuned by `AimTuning` (`content/enemies/profiles/aim_tuning.tres`, `AIBrain.AIM_TUNING`; a test sets `aim_tuning`): its sharpness (`aim_sharpness()`) follows the room's depth level (`Actor.room_level`), never the player count; elites are sharper (`elite_sharpness`); `start_lead`, `start_error`, `sharp_level`, and the global `lead_scale`, `error_scale`. It aims by `aim_lead()` and `aim_error_most()`. Test bots are not tuned. Test: `tests/gameplay/ai/test_ai_aim.gd`.

**An elite's rolled staffs** (docs/milestones/run-loop.md, RL5b; the owner, 2026-12-03): an elite holds one or more rolled staffs beside its own (`Actor.elite_staffs`, `EliteStaffs`: more and richer by depth, each a full build, wild ones included), and the brain plays them as any staff it holds: no logic of their own, nothing moved onto them, and they drop exactly as they were used. A later idea (the owner, not now): enemies are staffs themselves, so a staff wielding staffs (a boss) could show what it holds in its look.

## Souls

The owner, 2026-12-04: a sigil that summons (`SigilBase.summons`, content/sigils/README.md) makes its staff's holder unable to cast it; the staff calls souls that cast it instead.

- **Asked by the Caster** (gameplay/actor): `entity_spawn_requested` of kind `SigilBase.SOUL`, its tag the hand the staff is on, every sigil's `amount` seconds. `Entities` makes one while that staff has fewer than `SigilBase.MOST_SOULS` out (the owner, 2026-12-04, "4 per staff": each staff that summons calls its own, so two give up to eight; an unseated holder's staff, `PER_ENEMY`; a fallen soul counted; `souls_of_staff`); an ask past that is let go, nothing is sent away. The pool is fixed: each seat has rows for the souls of `SOUL_STAFFS` (every hand, 4) staffs beside its decoys (`PLAYER_ROWS`, 80 for 4 seats). `entity_end_requested` with the hand sends them away (the staff left the hand, lost the sigil or was built again); a soul is no card's, so Spells keeps no key for it and its `entity_ended` reaches no carrier.
- **A soul is an actor** as a decoy is, made fresh each time it is placed (`_make_body`, the decoy's builder: out of the tree, a body named `Soul<row>` that a snapshot makes again, `remake_body`): Health `SOUL_HEALTH`, a Hurtbox, a Mover of `SOUL_SPEED` (it walks, and its walk stops at a hole's lip), a Footprint, a Caster holding a copy of its holder's staff on its one hand with the cards and levels it held then (`hold_staffs`), a `SoulLook`, a `Face` and an `AIController` of `SOUL_PROFILE` (content/enemies/profiles/soul.tres) whose brain keeps by its holder (`ward`, at its spot `ward_spot`, one of `SOUL_SPOTS`). It is placed at its holder's feet, on its holder's team, belonging to it (`belongs_to`: its holder's shots pass it), and a wizards' side soul's spells pass every body of that side (`ProjectileManager.set_pass_allies`, state of the manager's, told before each of its steps from what its staff casts next and cleared by the soul's id as it falls or ends), so it never hurts its holder or their friends, but for a cast that only heals (a mend: it hurts nobody, and its friends are what it is for); a soul of any other side hurts all, as enemies do. Foes target it and hurt it as any body.
- **It plays by the brain** (the owner, 2026-12-04, "use the enemy brain"): it reads its staff through `CastSense` as any AI, so it leads its shots, judges a jump by its landing, goes in to strike with a melee staff, heals its holder with a support cast (and never casts one at a foe: a fight presses only casts that harm), keeps a range band and uses moves, all within its `leash` of its holder ("A ward" above); with nothing to do it rests at its spot (`SOUL_SPOTS`, the first no other soul of its holder takes). A wizards' side soul is an ally: its brain does not `warns()`, so nobody is warned of it, and its aim is not tuned (`AimTuning`); an enemy's soul (an elite's rolled staff may carry the sigil, content/staff_rolls; the owner, 2026-12-04: "Yes, staffs and elites too") warns as an enemy's attacks do and goes for the wizards, takes the unseated owners' rows (at most `PER_ENEMY` a staff) and ends with its holder (`enemy_gone`). The Caster casts at the staff's own cooldown and mana.
- **Falling and coming back:** at 0 health a soul's body leaves play (its row kept and still counted) and comes back at its holder's feet `SOUL_RETURN` seconds later, full of health. One left more than `SOUL_LEASH` px behind its holder is put back at its holder's feet. Its holder gone (no body in play), a standing soul ends, and a fallen one is not placed again and ends.
- **Drawn** (`SoulLook`, VIEW_ONLY; the owner, 2026-12-04, "more ghostly"): the staff's head sheet as a wizard's staff is drawn, washed a cool blue-white and well see-through (`PALE`, `ALPHA`), over a soft added glow that breathes (`GLOW`, a gradient resource loaded once, `soul_glow.tres` with its adding blend `soul_glow_blend.tres`: an effect's softness, the art stays crisp), hovering with a bob, wearing the staff's face; it comes into view over `APPEAR_TIME`, growing (and again after being put back). Its going is a wisp where it stood (`SoulWisps`, VIEW_ONLY, a child of Entities: `WISPS` sprites made once, fading, rising and growing over `WISP_TIME`; a step only asks, `SoulWisps.ask`, and they are drawn at the tick's end, `_write_views`).

Test: `tests/gameplay/ai/test_souls.gd`; the sigil's own `content/sigils/staff_souls/test_staff_souls.gd`.

## Moves

The owner, 2026-12-01 (docs/DECISIONS.md). A cast that moves its caster is read from its `CastSense`, never from a card.

- **A jump is judged by its landing.** A cast that jumps its whole way and strikes only where it lands (`CastSense.lands`: `land_reach`, `land_radius`, `land_time`) hurts a target near its landing, not one nearer than it is long. `AIBrain.landing(sense)` is where a press now would set the body down: its length along its aim, short of a wall and never out of a sealed fight (the Mover's own `jump_goal`). `AIBrain.lands_on(sense)` is true when that is within 0.95 of its strike, plus the target's body, of where the target will be: its place led by its walk over the wind-up and the flight, by `aim_lead()`. With homing (`home_reach`) it lands on a target within that reach, so the question is only how far the target is.
- **A fight presses it only then.** `reaches` asks `lands_on` for such a cast, and the brain asks again as it presses (`plan_strike`). The aim is feet to feet and leads by the time in the air. The aim follows the target through the wind-up as for any cast, and the telegraph's ring follows it.
- **A body that does not walk hops** (`AIBrain.hops()`: a Mover of speed 0, an enemy's `move_speed`, and a staff whose next cast moves it; `behaviours/hop.gd`). It presses a ready move to land where it wants to stand: the middle of its range band when its other staffs give one (so a shooter does not hop into melee), else where its strike staff would hurt (a jump's length from the target; inside the reach of one that homes). A move's length is fixed, so the hop is turned off the line to the target to land at that distance (`plan_hop`, `plan_turn`: the walk its press carries turns the move, and its ring). It hops only when that brings it 16 px nearer the distance it wants, and never over a hole. `keep range` and `close in` are not for it.
- **The strike staff** (`AIBrain.strike_staff`): of the staffs whose next cast moves it and hurts and that a fight may press, one its data lists uses for, else the one that costs most mana, then deals most, then reaches farthest. An enemy's data says which staff is which ("Uses" below: `fight` on the strike, `hop` on the staff to get about by). With no lists (a bot, an enemy that says nothing) the brain tells them apart by that pick: a body that hops presses only the strike staff's move as a strike, its other moves are hops, and it hops with the strike staff only when that is its one move. Every staff has its own mana, so hops never spend the strike's.
- **A body that walks plays as before:** it walks, and `close in` casts a move at a far target. In the air no staff is ready, so nothing is pressed until it lands.

Test: `tests/gameplay/ai/test_ai_hop.gd`; `tests/core/test_cast_sense.gd`.

## Uses

The owner, 2026-12-01: "A list of uses per staff". An enemy's data may list what each staff is for (`StaffCards.uses`). The names are declared once, in `StaffUses` (core/base/staff_uses.gd): `fight`, `hop`, `close_in`, `run_up`, `dodge`, `evade`, `guard`, `heal_ally`, `open`. Each behaviour that presses a staff says its own (`AIBehaviour.use()`), so no name is typed twice.

- **No list: the AI decides,** as before. A bot, a staff taken off the ground and every enemy that lists nothing play as they did.
- **A list only restricts.** A behaviour may press a staff when the staff's list is empty or names the behaviour's use, and the behaviour's own checks pass (reach, mana, a landing that hits).
- **One place asks:** `AIBrain.offered(at, use_bit)` gives a behaviour what staff `at` casts next, or null when the staff is kept for other uses. Every behaviour that presses a staff reads its staffs through it. The brain reads the lists at each decision (`uses`, a mask per staff, from `EnemyBase.entry_of`: the entry of the phase in play, or the data's own, when its staff is the one on that hand).
- **Who honours it:** fight, hop, close in, run up, guard, heal ally and open through `offered`; revive's fire from beside a teammate as `fight`; dodge and evade where the brain picks the move they press (`_ready_mover`). A staff a fight may not press gives no range band, no line of fire to flank for and no width to that line. Chase, keep range and pick up press no staff. Not asked: whether shots coming are worth looking for (`_can_block`: any staff that blocks). A body that does not walk and lists its one move for something other than `hop` does not hop.
- **Checked:** `EnemyBase.problems()` refuses a name that is no use, a use twice, and `hop` on a body that walks. `AIBehaviours.use_problems(uses, sense)` refuses a use the staff's first cast can never do (`AIBehaviours.fits`: `hop` on a staff that moves nobody); it needs the compiled cast, so `tests/content/enemies/test_enemy_data.gd` asks it for every enemy.

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. 1 MB per file. Typed GDScript only; no banned APIs.

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md). **A new behaviour is one file in `behaviours/` and one line in `behaviours.gd`.** A new enemy configures a profile (`AIProfile`) and its staff in its content folder; it writes no AI code.

## Example to copy

`ai.gd` and `creature_look.gd`, put together in `content/enemies/ember_imp/` (`ember_imp.tscn`, `ember_imp.tres`). Test it on `tests/gameplay/ai/ai_fixture.gd` (its own world, real cards, up to four players, stepped by hand with fixed deltas), as `test_ai.gd`, `test_ai_telegraph.gd` and `test_ai_actors.gd` do.

## Tests

`tests/gameplay/ai/`: `test_ai_brain.gd`, `test_ai_combos.gd` (every combo played by an enemy), `test_ai_team.gd`, `test_ai_staff.gd`, `test_ai_sight.gd`, `test_ai_run_up.gd`, `test_ai_holes.gd`, `test_ai_pit_rooms.gd`, `test_ai_prop_cover.gd`, `test_ai_cover.gd`, `test_ai_pick_up.gd`, `test_ai_revive.gd`, `test_ai_poses.gd`, `test_enemy_page.gd`, `test_ai_aim.gd`, `test_ai_hop.gd`, `test_souls.gd`; `tests/core/test_ai_names_no_card.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
```

## Review questions

- Is the behaviour reusable by several enemies, targeting any of 1–4 players? Do 100–200 enemies stay within the frame budget?
- Does it keep to the dependency direction, without calling another area directly?

History and reasons: [docs/history/gameplay-ai-README.md](../../docs/history/gameplay-ai-README.md).
