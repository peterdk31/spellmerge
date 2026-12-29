# Difficulty

## Purpose

Scaling by player count, depth and setting.

Built early by run generation RG5 ([docs/milestones/run-generation.md](../../docs/milestones/run-generation.md), "Scaling"); the rest of it in M3 (see "Gameplay sub-areas" in docs/PLAN.md).

A run with 1 player and a run with 4 players should both feel fair.

## The area (run generation RG5)

- **One scale for each room**, from its depth and the number of players in the run: the run definition's `scaling` (`RunScaling`, core/base/run_scaling.gd: a curve per depth and one per extra player, each a start, an end and an easing, `ScaleCurve`), so the owner tunes it in data (content/runs). The run's area works it out once per room as it makes the biome's map (`BiomeMap.room_scales`, gameplay/run: its depth in bridges, to the rules' `scale_depth`), where it also grows the room's enemy budget, and tells it with the room's fight (`run_room_filled`); Flow names it before each enemy of that fight stands (`run_room_scaled`), so two fights at once each stand at their own.
- **`difficulty.gd`, the autoload `Difficulty`:** keeps the room's scale as the level (`level`), and sets every enemy and boss Flow is about to stand (`enemy_standing`, the body not yet in the tree) to it (`Actor.stat_scale`), so the body's data's health is multiplied by it when it applies its data; an elite's (`Actor.is_elite`, connected biomes CB11) is the level times `ELITE_HEALTH` (1.75). A body already standing keeps the numbers it stood with.
- **How hard a hit is** goes by the place (the owner, 2026-12-29: "bosses should hit harder"), apart from the scale above: `RunScaling.per_place`, a `PlaceHarm` for each place in the order the party enters them, with a factor for the bosses (mini bosses, partners, pieces and adds with them), the elites and the others (less than the bosses'; the elites' lower than the others', as their rolled staffs grow with the place by themselves, `StaffGrowth`, and both together come to the others'). The run area puts the table on the map (`BiomeMap.place_harm`), Flow names the place's row before each enemy stands (`run_place_harmed`), and this area sets its kind's factor on the body (`Actor.harm`); Flow gives an add, a piece or a partner its boss's, an elite's souls have their holder's, and a risen ghost keeps the fallen one's. Combat reads it at the hit, times `Stats.power` (`Actor.hits_with`), so a phase that sets the power anew keeps it. Touch damage is not scaled, as by power, nor a prop or a hazard of the place. What a foe's hits do they do to anybody: other foes, and with a player driving it (possession); a shot turned back keeps what it was thrown with. A body (`EnemyBase.own_harm`: the Wizard, the Favourite, the Blowpipe) or one staff (`StaffBase.own_harm`: the Lightning Rod's Call) whose numbers are already as hard as they may be says so in its data.
- **The players** are the seats joined at the run's start (Flow's, from the frames service: the same on every machine and in every replay). A wizard joining later plays the run as it was made: nothing standing changes.
- **State:** `level`, `depth_level` and `place_harm` are the run's state (hashed, saved in snapshots); a run's start renews them to 1 (`begin_run`, `Tick.RUN_ORDER`), so the hub scales nothing.
- **`enemy_standing` is the one way in:** an enemy or boss stood any other way than Flow's `_stand_enemy` stands unscaled, so a new way of standing one (a summon) sends it too. A boss's adds (boss plan OB13) stand through it, at the room's level as the boss does; how many stand is their entry's numbers by the wizards in play, not the level.
- **`difficulty_changed` is not the room's scale:** it is kept for a difficulty setting's level, which the enemies' skill follows (`TeamBoard.skill`, enemy AI AI10); they never telegraph less. The room's level does sharpen an enemy's aim (the owner, 2026-11-19): this area keeps the room's depth level (`depth_level`, `run_room_leveled`: the room's scale with one player, so by depth only; the owner, 2026-11-19) on each enemy it stands (`Actor.room_level`), and the AI's `AimTuning` reads it (gameplay/ai/README.md, "Aim"). More players never make enemies aim better.
- **Later:** spell size may join the same scale through the body's own stats (`Stats`, gameplay/actor, boss plan OB7: its copy of its data's, which a room's scale would change as it stands, as `stat_scale` changes its health; nothing does yet); a difficulty setting is one more factor of the level (a run's rule, `SessionRules`, so every machine agrees).
- **Tests:** `tests/gameplay/difficulty/test_difficulty.gd` (the level from the run, never `difficulty_changed`; an enemy standing scaled; the level as state, renewed at a run's start; the hub unscaled; in play, each room's enemies at its scale). The curves themselves: `tests/core/test_run_rules.gd`; the budget: `tests/gameplay/run/test_run_generator.gd`.

## Contract

- **Public entry script:** `gameplay/difficulty/difficulty.gd`, the autoload `Difficulty` (registered in `project.godot`). Other code uses only this script and the events it sends and listens to; nothing else in the folder is public.
- **Dependency direction:** `core` ← `gameplay` ← `content`. This area may use `core/`, the registry and the actor kit (`gameplay/actor`). `core/` never depends on it, and content never reaches into it.
- **Events** (`core/events/events.gd` owns the definitions; this list matches it and the table in [gameplay/README.md](../README.md)):
  - Sends: nothing yet; `difficulty_changed` with a difficulty setting (M3).
  - Listens to: `run_room_scaled`, `run_room_leveled`, `run_place_harmed` and `enemy_standing` (from flow); later `run_started`, `player_joined`, `player_left` and `room_entered` (M3).
- Areas never call each other directly; they talk through events. [gameplay/README.md](../README.md) has the rules every sub-area shares.

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md).

## Example to copy

The area's entry script `difficulty.gd` and its test `tests/gameplay/difficulty/test_difficulty.gd`.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
tools/ptest.sh 8 'test_difficulty|test_run_rules|test_run_generator|test_run\.gd'
```

## Review questions

A good PR here tunes how enemy count, health or rewards scale with players, depth or the chosen setting. Besides the general review:

- Does it feel fair from 1 to 4 players?
- Is every scale a pure function of the run's start and the map (the same on every machine and in every replay)?
- Does it keep to the dependency direction, without calling another area directly?
