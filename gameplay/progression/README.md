# Progression

## Purpose

Hub, unlocks, currency and the codex: meta progression's owner in the simulation (docs/milestones/meta-progression.md, phase MP; the area is born in MP5). It owns the hub's meta (its ledger) and what a run does for it (the run's facts and its deeds). It never writes the save: the HUD's save keeper (`hud/panels/save_keeper.gd`) is the one writer, from the events this area sends.

## Contract

- **Public entry script:** `gameplay/progression/progression.gd` (autoload `Progression`). Other code uses only this script and the events it sends and listens to; nothing else in the folder is public.
- **Dependency direction:** `core` ← `gameplay` ← `content`. This area may use `core/` and the registry. `core/` never depends on it, and content never reaches into it. It knows no other area: not Rewards, Run, Flow, the HUD or the save.
- **The tick:** it joins under `Tick.STEPS` "Progression" (after Coop) and is renewed at every run's start (`Tick.RUN_ORDER`). Its step holds a change of the hub's ledger made in the tick on the frames service (`Frames.hold_meta`), so a run from the circle takes it.
- **Two parts, two lifetimes, both state** (hashed, snapshotted with no code of their own, renewed at a run's start, the hub's too):
  - **The hub's ledger** (`meta_ledger.gd`, `MetaLedger`): the `RunMeta` the hub plays by (`now`): the run's start's (`Sim.meta`) until the first change copies it (`changing`), so a run's state does not depend on its meta until the hub changes it. Changed only in the steps by this area (from MP6: the places' rows), then held at the step (`hold_if_due`), and again after a restore (`rebuild_derived`: the frames service snapshots nothing it holds). Never changed: nothing held, the next run takes the header's meta. What a run did for the save (a deed, MP5b's Runedust) never needs the ledger: a run's end goes back to the hub by a new recording (`Flow._return_to_hub`, `Frames.restart`), which drops what was held and reads the save again (`Run.meta_now`), after the save keeper wrote it.
  - **The run's facts** (`run_facts.gd`, `RunFacts`): what a run of rooms did, counted from its events from `run_begun` to `run_ended`. The facts a deed may name are `RunFacts.FACTS`: `won`, `players`, `rooms` (each room once), `bosses_down` (by the boss's enemy id), `reactions_found` (distinct, fired by a seat's own or driven body), `seats_downed` (distinct seats), `pacts_on` (the run's meta's pacts on at its start); `RunFacts.BY_ID` are the ones a condition may narrow by `id`.
- **Deeds** (`DeedRule`, `content/meta/deeds/<id>.tres`; the registry's `meta` folder): at `run_ended`, once a run, every deed the run's meta has not done (`RunMeta.DEEDS`) whose every condition holds is told `deed_done(id)`, in id order; then the run's line, `meta_told(runedust, deeds, finds)`, for the run-end screen. A deed with a fact `RunFacts` does not count never holds, and is warned of as the deeds are read; `tests/gameplay/progression/test_progression.gd` fails on any in the content.
- **A dev run** (the owner's answer 18): a dev command applied in a run (`dev_give_requested`, `dev_spawn_requested`, heard as commands at the command's tick) marks it (`RunFacts.dev`, state, until the next run's start). It does no deeds; from MP5b, it takes no Runedust.
- **Events** (`core/events/events.gd` owns the definitions; this list matches it and the table in [gameplay/README.md](../README.md)):
  - Sends: `deed_done`, `meta_told`, `currency_changed` (a change, never a total; from MP5b).
  - Listens to: `run_begun`, `run_ended`, `room_cleared`, `enemy_died`, `reaction_triggered`, `player_downed`; the commands `dev_give_requested`, `dev_spawn_requested`.
- Areas never call each other directly; they talk through events. [gameplay/README.md](../README.md) has the rules every sub-area shares.

## Adding

- **A deed over the facts there are:** a `content/meta/deeds/<id>.tres` file (content/meta/README.md). Nothing here changes.
- **A new fact:** a counter in `run_facts.gd` (its name in `FACTS`, and in `BY_ID` if it counts by id, a line in `value`), and the event it is counted from heard in `progression.gd`. Facts are reductions over events; a data language for them would cost more than it saves (the plan's "Trade-offs kept").

## Allowed files

`.gd` and `.tres`, plus `.uid`, `.import` and `.license` files. Limit: 1 MB per file. Typed GDScript only; no banned APIs. The text shared by all sub-areas is in [gameplay/README.md](../README.md).

## Steps

Follow the steps and test layout in [gameplay/README.md](../README.md). Tests: `tests/gameplay/progression/`.

## Example to copy

`run_facts.gd` for a counter; `content/meta/deeds/old_broom_downed.tres` for a deed.

## Validate

```sh
tools/check.sh
ci/build/build.sh --quick
godot --headless --fixed-fps 60 --path . --script res://tests/support/run.gd -- res://tests/gameplay/progression/test_progression.gd
```

## Review questions

A good PR here changes the hub, an unlock rule, currency or the codex, keeps saves under `user://` and does not break older saves. Besides the general review:

- Does it keep older saves working?
- Does it keep to the dependency direction, without calling another area directly?
- Is everything it holds state (or listed in `DERIVED`), and does nothing in it write the save?
