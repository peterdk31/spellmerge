# Combat

## Purpose

Damage pipeline, hit and hurt boxes, knockback, status effects, and applying element reactions. Projectiles come from `core/projectiles`; this area decides what a hit does. Reactions are content data (`content/spells/reactions.tres`).

## Contract

- **Public entry script:** `gameplay/combat/combat.gd`, the autoload `Combat`. Nothing else in the folder is public. Every shot's hit is described by `Spells.hit_profile(tag)` (no profile: no effect). `Combat.hit(caster, target, amount, direction, strength, kind)` is the pipeline for hits not from a spell.
- **One body model by actor id:** every hurtable body is one row of packed arrays sized `Actors.ACTORS`, indexed by its actor id; a body with no id gets one Combat opens in the actor table (enemies' team) and closes again.
- **Dormant rows** (dormant pieces, gameplay/flow/README.md): the rows in use (`_live`, state) hold the rows in play first (`_in_play` of them, state) and the dormant bodies' after them; every loop of a step (the statuses' count, contact) and the view's (`CombatView.staggered`) walks the rows in play alone. A dormant body's row is kept as it is, and it is no projectile target. The rows follow the actor table's dormancy at the step after it changed (`_follow_dormancy`, by `Actors.dormancy_changes`; after a restore always): a row gone dormant moves after them, its target dropped; one back in play moves among them, a target again unless down or in the air.
  - *The actor API:* `register_actor(node, health, radius, contact_damage, offset, half) -> id`, `unregister_actor(actor)`; `actor_of(node)`, `is_registered`, `actor_count`, `health_of`, `knockback_of`; `apply_status(caster, actor, id, duration, strength)`, `status_left`, `has_status`, `chill_stacks`; `give_shield(actor, charges, seconds, tag)`, `give_barrier(actor, charges, seconds, tag)`, `shield`; `pull(caster, position, radius, strength, foes_only, to)`; `downed_note_of(actor)`; `home_actor_of(seat)`; `pace(node)`/`pace_of(actor)`, `consume_knockback(node, delta)`, `own_pace(node, id)`, `own_knockback(node, id, delta)`; `step(delta)`.
  - A parameter named `actor` takes the id or the node; attackers (`caster`) are actor ids, `NO_PLAYER` for none. Never assume an actor id is a seat.
  - *Health:* a kit Actor's is its Health component; a `gameplay/player` player keeps its own; other bodies' is in their row.
  - *Deaths:* a body at 0 sends `kill_landed` (a spell's own hit only) and `enemy_died` (every foe of the players, `Actors.is_foe`), and is freed. A boss bursting into pieces (`Actor.bursting`) stops nothing as it crumbles; its boss stop comes with `burst_paid`, as the last piece falls.
- **Combat never moves a body:** whoever moves it adds `consume_knockback` to its own velocity.
- **A body that faded out** (`FadeAway`, graveyard GY13; `_air` is `AIR_GONE`) is out of reach as one in the air is, and its row stands still until it is back: no status, stagger or barrier clock runs and no burn ticks.
- **A body in the air is out of reach** (a Leap's jump; `reach_changed`, told by `Actor.air_changed`; `_air`): its target is removed, so shots, strikes, pulls and homing pass it; no hit or new status lands on it (a burn already on it ticks on, and its chill slows its jump), and it neither touches nor is touched; what it takes itself still lands (`health_gift_requested`: a potion). Its row stays, with its statuses, barrier and push, and it is a target again the tick it lands (before its move's end is answered, so its own blast there hits it).
- **The one rules, the same on every actor:** gust (harder shove, an armed slam), static (any hit but a burn tick discharges to other teams within `STATIC_RANGE`; always spent; starts nothing more), hex (extra damage and a pull), pull (every actor in the circle; replaces the push), barriers (any actor; a Barrier card's never stops the spell that gave it and sets off no `on block`; burn ticks pass), several elements act in turn, burn ticks are quiet (no event unless it kills; not a hit: no hex bonus, barrier, static or `actor_hurt`), contact (once per `CONTACT_COOLDOWN` per victim), soak (no burn, puts burn out, boosts heals), mend/heals (heal whatever is hit, any team, and do nothing else). Self-harm is always on, but for what a caster's relics pass its spells through (run loop RL7c: a self ward, its own wizard; a team ward, the other seats'; `ProjectileManager.passed_by`): nothing of that caster's lands there, no damage, status, push or hit (`_passes`: on every hit, status, floor strike, reaction and discharge Combat applies, and its own circles ask the manager's mask, `hits_of`). Who cast is kept for each: a hit's caster, a status's, the floor's lighter, a reaction's `by`, and who put a static charge on (`_static_by`, state: its discharge passes through what that caster's spells pass through). A down actor takes no status and loses what it had.
- **Actor stats** (the body's `Stats`, gameplay/actor): a spell hit's damage, slam and burn are × the caster's `power` only while `Spells.cast_by_open` holds (`_power_of`); contact, plain hits, reactions and heals are not scaled. Shoves ÷ `mass`; statuses last × (1 − resist) (`_resist`). **A caster of power 0 only touches** (`_powerless_touch`, hub awakening HA2: the Runekeeper's rings): its spell's hit does no damage, push, status nor reaction, sends nothing on the bus and spends no barrier charge; only the struck body's own listeners hear it, as a hit of 0 of its element (`Actor.damaged`), so a prop's `element_hit` fires and a wizard feels nothing (an AI takes a hit of 0 for no grudge). What its cards give rather than strike (a heal, a barrier) still comes, as from any caster; the Runekeeper's cards give none.
- **Plow's carries:** a hit on a carried body arms a pin (`HitProfile.pin`) and keeps its push until `carry_ended`; a barrier that takes a carried hit whole lets go (`Plow.drop`).
- **Hit-stop is a rule of the game** (`hit_stop.gd`, `HitStop`): hits, kills, reactions, downs, parries, impacts, ends and `cue_shown` hold bodies (`Actors.hold`) and shots (`Projectiles.freeze_shot`) as their cue says; `stop_game` uses `Sim.hold`. The same with or without Feel. Cast, shown and wind cues hold nothing. The run's rule `SessionRules.hit_stop` (the pause menu's "Hit stop", `HitStopSetting`; the owner, 2026-12-14) turns it off: no body or shot held and no game stop (`HitStop.on`; flipped in a run, from the next tick: the command `hit_stop_requested`); Feel's flash, shake and sound still play.
- **The stagger meter** (the owner's decision of 2026-12-07; "Stagger" below): `stagger` (`CombatStagger`, `stagger.gd`) is its one owner; `own_dazed(node, id)`, `dazed_left`, `stagger_of`, `daze(actor, seconds, takes)` (a phase's daze, GY12: whatever the meter holds, and each hit takes `takes` times its damage until the body is dazed no more; the meter's own takes no more); a dazed body's pace is 0.
- **A slowed actor winds up slower:** after statuses count down, `Spells.hold_winds(actor id, delta × (1 − pace))`, here, not in the body's step.
- **Hit kinds:** `KIND_SHOT`, `KIND_RAY`, `KIND_BURST`, `KIND_REACTION`, `KIND_STATUS`, `KIND_HEAL`, `KIND_FLOOR`; `HitProfile.kind`. `hit_landed` comes just before `damage_dealt`. Area hits are `projectile_hit`s of their carrier, one per body; Combat has no area hit of its own. Which shots can reach a body is `core/projectiles`' rule.
- **The shot:** combat names the `shot` of the hit it deals (-1 for none) in `hit_landed`, `kill_landed`, `reaction_landed`, `reaction_triggered`, `enemy_died`.
- **No per-hit allocation:** reaction lookup is allocation-free (`ReactionTable.in_order`, `_status_bits`).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Uses `core/`, the registry and the actor kit's public components (Health, Stats). Areas never call each other directly; they talk through events. [gameplay/README.md](../README.md) has the rules every sub-area shares.

### Statuses

**The views ask Combat's view** (perf plan T4-10f): `Combat.view` (`CombatView`, `combat_view.gd`) answers `status_left`, `has_status` and `health_of` for the drawn frame (Feel's poll of the shown statuses, the dummy's look), never Combat. Attached (today) it asks Combat as it is asked; detached (`detach_view`, for a tick on a thread of its own; nothing in the game detaches yet) it holds a copy of the statuses' seconds, the plain bodies' health and the rows by node, filled by `hand_view` at each tick's end (`SimArea.hands_views`), at a run's start and after a snapshot restored; a kit body's health is its view row's (`Actor.seen`). A moment (`ViewLater.hear_at`) and the simulation ask Combat. `tests/gameplay/combat/test_combat_view.gd`; the guard is `tests/core/test_view_reads_sim.gd` (the frame asks the views: a frame's read of Combat is an error but for the moments it names, perf plan T4-10g).

burn, chill, gust, hex, static, soak (three chills make `freeze`); `pace` is 0 when frozen. **Every status is a row of one table:** two packed arrays, `_status_left` and `_status_power`, `STATUS_COUNT` entries a body at `row * STATUS_COUNT + ST_*`; apply, extend, spread, remove, count down, carry and clear are written once. A new plain status: its `StringName`, `ST_*`, entries in `STATUSES` and `STATUS_AT`, its row in each table (`STATUS_APPLIED`, `STATUS_STRENGTH_PER_POWER`), what it does in `_hit`/`_apply_spell`, and its name in `REACTING_STATUSES` and the validator's `KNOWN_STATUSES`.

### Stagger

The owner's decision of 2026-12-07 ("We need a way for enemies (and players) to be interrupted in a cast"; docs/DECISIONS.md), replacing 2026-10-18's "A hit does not cancel the windup". `CombatStagger` (`stagger.gd`, Combat's `stagger`, as `HitStop` is its) is the meter's one owner: the only code that breaks a cast for it or dazes a body. State, in snapshots; allocation-free; no clock of its own (Combat's step).

- **A meter a body**, a row by actor id, of the body's **kind**: a row of `stagger_rules.tres` (`StaggerRules`, one `StaggerKind` a kind: `mark_share`, `dazes`, `drain_share`, `told`), copied as the body registers (`Actor.stagger_kind`: its enemy data's `EnemyBase.stagger`, `enemy` by default, `boss`, `mini_boss`; an elite's `enemy` is `elite`; `wizard` for a seat's home body; `soul` for any other body; none for a prop or a body of the world's team, and none for a plain body without the kit). **The marks scale with the body** (the owner, 2026-12-07: "Early on, enemies should be easy to interrupt. For example with the melee build."): its interrupt mark is its kind's share of its most health after its scaling (depth, players, elite; worked out again before each fill, `rescale`): an enemy, a wizard and a soul 25%, an elite 35%, a boss 10%; a dazing body's whole meter is `daze_scale` (2.5) marks; its drain a second is `drain_share` of its mark. Meter points are health points. A designer tunes the numbers there and nowhere else, with the shared `shove_share`, `freeze_share`, `daze_scale` and `daze_seconds`. One Brawler swing breaks a first-room Ember Imp's wind-up (a test).
- **What fills it**, at any time: a hit's damage as it lands (what a ward left; not a burn's tick, not a hit a barrier took, not the killing hit), plus `shove_share` of its push after the body's mass (`_hit`'s `strength`: a heavy's, a slam's, a storm hit's, a swing's), one call (`CombatStagger.hit`) made before anyone hears the hit, a Plow's shove as its carry ends, and `freeze_share` of the mark as a freeze lands (three chills, a FREEZE reaction). It drains, counted with the statuses in `_tick` (a sleeping place's rows are not counted).
- **Two parts:** the whole and the interrupt part (up to the `mark`). When the interrupt part is at its mark while the body winds up a cast, the cast breaks (`Spells.interrupt_winds`: each winding staff's cast fizzles, `cast_interrupted`; its mana is paid, `mana_spend_requested`; no cooldown starts; its staff's pose eases back to rest, `StaffPoses.settle`; the staff stays on that cast, free at once; the fizzle and a daze have sounds of their own, `fizzle` and `daze`, each at most once a frame, `Audio.ONCE_A_FRAME`) and the interrupt part empties: the next wind-up needs the whole mark again. No timed immunity. A part already at its mark when a wind-up begins breaks it at the next thing that fills the meter.
- **A full meter dazes** a body whose kind `dazes` (bosses, mini bosses): its winding casts break, `actor_dazed` is sent, it acts no more for `daze_seconds` (its pace is 0: `pace`, `own_pace`; the actor kit drops its driver's intent while `own_dazed`), its meter is held full meanwhile, and then it empties. A kind that does not daze has its whole at its mark: it is only interrupted.
- **Told:** a kind with `told` (a wizard's, a boss's) sends `stagger_changed` as its meter moves by `TOLD_STEP` of it, empties, fills, dazes or wakes (the HUD's lines); the others are drawn by Feel from Combat's view (`CombatView.staggered`, `stagger_row`, `node_of_row`, `stagger_told`; `gameplay/feel/stagger_bars.gd`).
- **Extra stagger on a shot** (Jolt, the owner's 2026-12-07): `CombatStagger.hit(row, damage, push, factor)` is a hit's one entry; `factor` is its profile's `HitProfile.stagger` (the cards' `ModifierBase.stagger_mult`, multiplied; 1 for a hit with no profile), on the damage only, never on the push (`fill(row, amount)` takes any amount).
- **Known follow-up:** a broken wind-up's staff pose (`StaffPoses`) plays out as a cancelled one's always did; a pose that turns back to rest on a break is a later change.
- A body that goes down, is registered again or leaves has its meter emptied (`_clear_state`), and a row freed forgets its kind.

Tests: `tests/gameplay/combat/test_combat_stagger.gd`; the looks, `tests/gameplay/feel/test_stagger_bars.gd`, `tests/gameplay/ai/test_ai_telegraph.gd` (a broken lane), `tests/hud/test_boss_bar.gd`, `tests/hud/test_panels.gd`.

### Reactions

A spell hit of element B on a body with status A runs the row (A, B) of `content/spells/reactions.tres` instead of B's status, after the damage and only if the body lived. Effects, each implemented once: `BURST`, `CONSUME`, `EXTEND` (no cap), `SPREAD`, `REMOVE`, `FREEZE`, `CONDUCT`. `reaction_triggered` is sent first. Reaction damage sets off no more reactions; a body reacts at most once per `REACTION_WAIT`; players react from the same table (`_react_wizard`). A new element is new rows; `combat.gd` changes only for a new effect kind.

### Events

`core/events/events.gd` owns the definitions; this list matches it and the table in [gameplay/README.md](../README.md).

- Sends: `actor_dazed`, `stagger_changed` (the stagger meter's, "Stagger" above), `enemy_died`, `damage_dealt`, `status_applied`, `reaction_triggered`, `discharge_arc`, `hit_landed`, `heal_dealt`, `kill_landed`, `reaction_landed`, `reaction_struck`, `actor_hurt`, `shield_blocked`, `barrier_changed(actor, charges, seconds, tag, way, radius)`, `cue_shown` (`SHIELD_BLOCK_CUE`, `PULL_CUE`).
- Applies every hit the projectile manager sends as a row of its hit table (`apply_hit_row`, the table's applier: perf plan H1), once the row's `projectile_hit` listeners have heard it, Spells' first; a `projectile_hit` sent by hand (a test's) is applied by its listener.
- Writes each damage it deals and each death of a foe as a row of that same table (perf plan H2, `HitTable.write_damage`, `write_death`), and each reaction and discharge arc (perf plan H3d, `write_reaction`, `write_arc`), just before its events, named `told` while they are sent, so the drawing (Feel) reads them after the tick, in send order, between the hits that dealt them. A death's row carries its killing shot's look and spell tag, read as it is written (perf plan T4-10b: the drawing reads no slot after the tick). Only for a manager on Combat's own bus.
- Listens to: `run_stats_ruled` (meta progression MP14b, the perk Warded Start: the run stat `start_barrier`, the meta ruling's and the run's own changes; as each world of a run begins, `room_entered` of its first room, every seat's wizard gets that many barrier charges once it stands, `START_BARRIER_SECONDS`; test `tests/gameplay/combat/test_start_barrier.gd`), `projectile_hit` (hits sent by hand), `wizard_shield_requested`, `pull_requested`, `carry_ended`, `health_gift_requested`, `crumble_requested`, `floor_strike_requested`, `player_downed`, `player_revived`.

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md).

## Example to copy

`gameplay/combat/combat.gd`; `tests/gameplay/combat/test_combat.gd` shows how to test it (hits as `projectile_hit` on a test bus, time with `Combat.step(delta)`), `test_combat_actors.gd` the actor API on kit actors.

Tests (`tests/gameplay/combat/`): `test_combat.gd`, `test_combat_actors.gd`, `test_combat_kit.gd`, `test_combat_statuses.gd` (every table has a row for every status), `test_combat_reactions.gd` (every mix of statuses), `test_combat_crowd.gd`, `test_combat_crumble.gd`, `test_combat_enemy_spells.gd`, `test_hit_stop.gd` (every card), `test_hit_room_oracle.gd`, `test_combat_stagger.gd`; `tests/gameplay/actor/test_actor_stats.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
```

## Review questions

One step of the damage pipeline per PR, reactions read from data, no allocation per hit. Same for any player index and any enemy? Within the frame budget with 1,000+ projectiles? Keeps the dependency direction?

History and reasons: [docs/history/gameplay-combat-README.md](../../docs/history/gameplay-combat-README.md).
