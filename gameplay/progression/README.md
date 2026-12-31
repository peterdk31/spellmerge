# Progression

## Purpose

Hub, unlocks, currency and the codex: meta progression's owner in the simulation (docs/milestones/meta-progression.md, phase MP; the area is born in MP5). It owns the hub's meta (its ledger) and what a run does for it (the run's facts and its deeds). It never writes the save: the HUD's save keeper (`hud/panels/save_keeper.gd`) is the one writer, from the events this area sends.

## Contract

- **Public entry script:** `gameplay/progression/progression.gd` (autoload `Progression`). Other code uses only this script and the events it sends and listens to; nothing else in the folder is public.
- **Dependency direction:** `core` ← `gameplay` ← `content`. This area may use `core/` and the registry. `core/` never depends on it, and content never reaches into it. It knows no other area: not Rewards, Run, Flow, the HUD or the save.
- **The tick:** it joins under `Tick.STEPS` "Progression" (after Coop) and is renewed at every run's start (`Tick.RUN_ORDER`). Its step holds a change of the hub's ledger made in the tick on the frames service (`Frames.hold_meta`), so a run from the circle takes it.
- **Two parts, two lifetimes, both state** (hashed, snapshotted with no code of their own, renewed at a run's start, the hub's too):
  - **The hub's ledger** (`meta_ledger.gd`, `MetaLedger`): the `RunMeta` the hub plays by (`now`): the run's start's (`Sim.meta`) until the first change copies it (`changing`), so a run's state does not depend on its meta until the hub changes it. Changed only in the steps by this area (from MP6: the places' rows), then held at the step (`hold_if_due`), and again after a restore (`rebuild_derived`: the frames service snapshots nothing it holds). Never changed: nothing held, the next run takes the header's meta. What a run did for the save (a deed, Runedust taken) never needs the ledger: a run's end goes back to the hub by a new recording (`Flow._return_to_hub`, `Frames.restart`), which drops what was held and reads the save again (`Run.meta_now`), after the save keeper wrote it.
  - **The run's facts** (`run_facts.gd`, `RunFacts`): what a run of rooms did, counted from its events from `run_begun` to `run_ended`. The facts a deed may name are `RunFacts.FACTS`: `won`, `players`, `rooms` (each room once), `bosses_down` (by the boss's enemy id), `reactions_found` (distinct, fired by a seat's own or driven body), `seats_downed` (distinct seats), `pacts_on` (the run's meta's pacts on at its start), `bosses_unhurt` (MP13b: by the boss's enemy id, a boss downed in a fight in which no seat's own wizard took a hit, from its room's `room_fight_begun` to its clear, `actor_hurt`); `RunFacts.BY_ID` are the ones a condition may narrow by `id`.
- **Deeds** (`DeedRule`, `content/meta/deeds/<id>.tres`; the registry's `meta` folder): at `run_ended`, once a run, every deed the run's meta has not done (`RunMeta.DEEDS`) whose every condition holds is told `deed_done(id)`, in id order; then the run's line, `meta_told(runedust, deeds, finds)`, for the run-end screen. A deed with a fact `RunFacts` does not count never holds, and is warned of as the deeds are read; `tests/gameplay/progression/test_progression.gd` fails on any in the content.
- **Runedust** (MP5b): a pile a seat took (`dust_taken`, Rewards') is the save's at once, told to the save keeper as the run's total so far (`run_runedust_taken(run_seed, total)`, so a room played again after a saved run goes on pays nothing twice), so a lost or quit run keeps it (the owner's answers 17 and 27); counted for the run's line (`RunFacts.runedust`). Never in a dev run, never out of a run of rooms.
- **A blueprint kept** (MP9; "Blueprints"): a blueprint a seat took off the floor in a run of rooms (`blueprint_taken`, Rewards') is told `blueprint_kept(seat, id)` at once, run won, lost or quit, for the save keeper, which adds it to the slot's `[meta]` blueprints (the blueprint table lists it from the next landing); counted on the run's line (`meta_told`'s finds). Never in a dev run, never out of a run of rooms. Building it is a place row's (`BlueprintRow`, the one place command).
- **The seats' builds** (MP9, the deed fact `distinct_builds`): each seat's starter pick heard in the hub (`starter_picked`, Flow's; `picks`, kept through the run's start from the circle, `RUN_KEEPS`), and at a run's first step the build each seat with a wizard began on (its pick, else the Armory's first) counted once (`RunFacts.builds_began`).
- **A folk rescued** (MP8; "Hub folk and islets"): a folk freed from its cage in a run of rooms (`folk_freed`, Run's: a seat's spell broke it) is told `folk_rescued(seat, id)` at once, run won, lost or quit, for the save keeper, which adds it to the slot's `[meta]` folk; the next landing has its islet ready. Never in a dev run, never out of a run of rooms.
- **A dev run** (the owner's answer 18; the orchestrator's decision of 2026-12-16): any dev command since the hub's landing (`DEV_COMMANDS`: `dev_give_requested`, `dev_spawn_requested`, `dev_run_requested`, the hub's cheat code `all_cards_requested`; heard as commands at their tick; never the Y map's `map_teleport_requested`, which is every player's) marks the next run of rooms a dev run, and one in a run marks that run (`RunFacts.dev`). The mark since the landing (`dev_landing`) is kept through a run's start from the circle (`RUN_KEEPS`) and ended by a run's start event (`hub_requested`, `play_requested`: a new recording, so a replay starts as its recording did). Progression alone owns it and tells the run (`dev_run_marked`, as the run begins or at the command), which Rewards hears and drops no more Runedust. A dev run does no deeds and counts no Runedust.
- **The hub's places** (MP6; docs/milestones/meta-progression.md, "The hub's places"): the one place command `place_act_requested(seat, place, row, arg)` (any seat's, a guest's online too: answer 10) is applied as it is heard, at its tick's start in seat order. The row is found among the registry's (`PlaceRow.find`, core/base: every resource that is a `PlaceRow` naming the place; a `MetaEntry` is one), its `apply` acts on a copy of the hub's meta now, and a done act's copy becomes the ledger's (`MetaLedger.take`), held at the step. What it changed is told from the meta before and after, so a row knows no event: each entry built higher `meta_built(id, rank)`, the Runedust spent `currency_changed(&"runedust", -cost)` and each islet raised `islet_raised(id)` (MP7: an `IsletBase`, a row at its own coast socket place, whose `apply` raises it once its folk is rescued; for the save keeper and Flow's hub layout), and the seat `place_act_done(seat, place, row, why)` (`why` empty: done; else why not, nothing changed: the lower seat's first, so a second seat buying the last rank in the same tick is refused). Never in a run of rooms ("Only in the hub"). The hub's meta is told to the view (`hub_meta_told`, a copy) at a run's first step, after each change and after a restore (`_meta_told`, DERIVED). A new verb at a place is a new `PlaceRow` class, never a new command or a line here.
- **Pacts** (MP13; docs/milestones/meta-progression.md, "Pacts"): a pact (`PactBase`, `content/pacts/<id>/`) is a row of the pact stone (the Binder's place), so buying one (built at rank 1, told `meta_built` for the save keeper, and on at once, MP13b) and turning one on or off (the hub's meta's `RunMeta.PACTS_ON`) are the one place command: the last change wins, two seats in one tick in seat order. The pacts on are told `pacts_changed(ids)` at a run's first step, when they change and after a restore, for the HUD's circle's line. The run from the circle takes them with the hub's meta held (`Frames.hold_meta`): stepping in is each player's consent (answer 12), and the run's ruling applies them (`MetaEffects.of`, `ContentPool.pacts_on`). Each pact turned on or off is told `pact_turned(id, on)` (MP13b, the owner's "Stay on"): the save keeper keeps the pacts on, so a landing's meta (the save's) has them on again; Player and Flow give the hub's wizards the pact's wizard shares (or take them back) at once.
- **Perks** (MP14; docs/milestones/meta-progression.md, "Perks: unlocks in groups"): a perk (`PerkBase`, `content/perks/<id>/`) is a row of the perk satchel (the Steward's place; `PerkRow`, made by `PerkSatchel` with its group's other perks), so buying one (built at rank 1, told `meta_built`, and set at once) and setting one or taking it off (the hub's meta's `RunMeta.PERKS_ON`, one a group: a set takes its rivals off) are the one place command: the last change wins, two seats in one tick in seat order. The perks set are told `perks_changed(ids)` as the pacts are, for the circle's line. The run from the circle takes them with the hub's meta, and its ruling applies them (`ContentPool.perks_on`, before the pacts). Each perk set or taken off is told `perk_turned(id, on)` for the save keeper (MP14b, as the pacts), so every landing has them set again.
- **The run's line** (`meta_told`): at `run_ended`, and for a run left before its end (a quit to the main menu: the next run's start renews the facts unended), its Runedust and no deeds.
- **Events** (`core/events/events.gd` owns the definitions; this list matches it and the table in [gameplay/README.md](../README.md)):
  - Sends: `deed_done`, `meta_told`, `currency_changed` (a change, never a total), `dev_run_marked`, `meta_built`, `islet_raised`, `folk_rescued`, `blueprint_kept`, `place_act_done`, `hub_meta_told`, `pacts_changed`, `pact_turned`, `perks_changed`, `perk_turned`.
  - Listens to: `run_checkpoint_asked`, `run_checkpoint_tried` and `run_checkpoint_given` (run saves: its record kept, tried and taken back), `run_begun`, `run_ended`, `room_cleared`, `room_fight_begun`, `actor_hurt`, `enemy_died`, `burst_paid`, `reaction_triggered`, `player_downed`, `dust_taken`, `folk_freed`; the run starts `hub_requested` and `play_requested`; the commands `dev_give_requested`, `dev_spawn_requested`, `all_cards_requested`, `dev_run_requested`, `place_act_requested`. The command `waking_told_requested` (a guest's own save has done a deed that `wakes` a run's last foe) and `seat_left` set and clear its seat's bit in the hub's meta (`RunMeta.waking`), never in a run.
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
