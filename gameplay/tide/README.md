# Tide

## Purpose

The waves that run in over a shore ([docs/milestones/third-place.md](../../docs/milestones/third-place.md), BJ1): foam shows how far, a wave follows, carries whoever it meets inland, takes the shots off the floor and leaves it wet. Which rooms have one, from which side, how far and how often is data: a room's `RoomBase.tide`, a `RoomTide` (core/base/room_tide.gd documents every field). Its look is Feel's (`gameplay/feel/tides.gd`).

## Contract

- **Public entry script:** `gameplay/tide/tide.gd` (autoload `Tide`, after `Cover`). Other code uses only its events; tests read `run_of(room)`, `shore_of(room)`, `count()`.
- **A tide a room:** each piece laid (`room_built`, `piece_laid`) whose room has a `tide` gets a `TideShore` (derived: where the sea's edge is, which way is inland, mirrored with the piece) and a `TideRun` (state: its phase, clock, wait, waves so far, its lanes' reaches, the tide its wave is of and who calls it). A tide counts only while its room is awake.
- **Lanes:** a wave is cut into lanes `RoomTide.CELL` (16 px) wide, each running straight in to its own reach: `reach` less up to `wobble`, bent slowly along the shore by two rolls a wave (`Sim.chance_range`), further or less far by the coast's own line (`RoomTide.coast`: a cove), and never past the first wall. Props do not stop it: the thicket is watered by it.
- **Called waves** (BJ7): a body may call its room's waves (`tides_called`, a boss's phase: `EnemyPhase.tides`): a list of `RoomTide` taken in turn, each from any side, the first as soon as the sea is still, in place of the room's own until the caller dies. A wave coming in as they are called runs out first. Only in a room that has a tide.
- **Flattening** (`RoomTide.flattens`): the wave puts each prop it comes over into the state of that name, if it has one (`prop_state_requested`): the Castaway's High Tide lays the thickets flat.
- **Looking out** (`tide_looked`, a `TideLook`): when the next wave is over a place and which way it runs, for an attack that rides it (gameplay/ai/README.md, `on_wave`).
- **It harms nobody.** Element and push are all it has.
- **Nobody is carried where they cannot leave:** the push is Combat's knock, so walls and props stop it, and none is given to a body that would come over a hole before it could stop. Bodies in the air, down, asleep, or that nothing moves are let be. A push raises a body's knock to the wave's speed, never adds to it, so waves and hits do not stack.
- **Shots:** those that fly straight, whoever's, go with no last blast (`ProjectileManager.swallow`). Beams, runes, totems, orbits and lobs stay.
- **The wet floor** is the cover area's own (`floor_passed` with the tide's `element`), so lightning, frost and fire do to it what they do to any water, and the sea draws back from it from `stands` seconds after the wave broke (`floor_drained`, a row at a time, the farthest in first): a cell a spell has wetted since stays, and one that is live or ice by now goes once it is water again. With `stands` 0 it dries as any water does.
- **The AI** sees the lanes of a wave on its way as harmful floor (`cover_danger_looked`), from the foam's start until the wave is past, but for what lies `WAY_OUT` further inland, so it walks out inland as from burning grass.
- **At rest it costs an addition a room**, and nothing in a world with none; a wave in makes nothing anew each tick (its reaches are laid once a wave; its row of wet cells is made again only where a row is longer or shorter than the last).
- **Dependency direction:** `core` ← `gameplay` ← `content`. Uses `core/` only.
- **Events** (`core/events/events.gd` owns the definitions; the table is in [gameplay/README.md](../README.md)):
  - Sends: `tide_told` (after a restore, and as a boss stands up, a sea at rest too, with no lanes), `tide_moved`, `body_washed`, `floor_passed`, `floor_drained`, `prop_state_requested`.
  - Listens to: `room_built`, `piece_laid`, `room_entered` (flow), `boss_shown` (actor), `cover_danger_looked`, `tide_looked` (ai), `tides_called` (actor), `enemy_died` (combat).

## The step

`Tick.STEPS` "Tide", after the cover's: rest (count to `wait`), foam (`warn` seconds), wave (bodies, shots, wet rows, until its back is past the farthest lane), rest again. A restore keeps the state and tells the view again (`rebuild_derived`).

## Allowed files

`.gd`, plus `.uid` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

- **A boss that calls the tide:** give a phase its `tides`; nothing here. Example: `content/bosses/castaway/castaway.tres`.
- **A room with a tide:** give its `.tres` a `RoomTide` (`side`, `edge`, `reach`, `every`...); nothing here. Example: `content/rooms/shore/shore_trial/shore_trial.tres`.

## Validate

```sh
tools/ptest.sh 4 'test_tide|test_trial_runs|test_growing_props|test_snapshot_game'
```

Cost, not in the build: `godot --headless --path . --script res://tests/benchmark/tide_cost.gd`. Pictures: `tests/screenshots/shot_shore.gd`.
