# Bench

## Purpose

The benchmark that ships in the game (D1; the owner's decision of 2026-11-22: the game is optimised for the Windows and Linux builds, measured on the owner's own PC), and the runners and bots it is made of, which the tests' benchmarks (`tests/benchmark/`) and the bot tests (`tests/bots/`) use too. `tests/` is never exported, so what a shipped build runs lives here.

**Running it** (any shipped build, Windows or Linux):

- Windows: in the game's folder, Shift + right-click, "Open in Terminal" (or a Command Prompt there), then `Spellmerge.exe -- --benchmark`. A shortcut works too: add ` -- --benchmark` after the target's quotes.
- Linux: `./Spellmerge.x86_64 -- --benchmark` in the game's folder.
- Options after it: `--picture=1280x720` draws the game's picture at that size (the default is the game's own 640×360, scaled up); `--only="1p near,4p apart equal"` runs those scenarios alone (the labels below, comma separated); `--quality=low` (or `medium`; `high` unless told) draws the effects at that row of the "Effects" setting (gameplay/feel/effects_quality.gd; never Auto, whose row would follow the run's own frames), and `--quality=each` runs every scenario at each row ("1p near low", ... "1p near high"). The table's Effects column says the row each ran at, and the game's own "Effects" setting is put back after.

It plays, on the fixed clock (one simulation tick a drawn frame, the fights from a fixed script, so every run plays the same: `fixed_steps.gd`), the play frames' scenarios at the desktop's settings in a generated crypt biome of seed 11: `1p start` (one wizard where the run puts it), `1p near` (one wizard in a fight room with no foe), `1p far` (one wizard among foes; until 2026-11-23 the camera zoomed out to hold them, now it stays at its own zoom, 0.8), `2p apart dynamic` and `4p apart equal` (each wizard in a fight room of its own, the split screen in each mode); each warms up 3 s and is measured for 10 s of game time. Then it shows a results screen to screenshot and writes the same table to `user://benchmark.txt` (Windows: `%APPDATA%\Godot\app_userdata\Spellmerge\benchmark.txt`; Linux: `~/.local/share/godot/app_userdata/Spellmerge/benchmark.txt`; the screen names the path): the build, renderer and driver, GPU and its driver, OS, CPU and cores, window and picture, then a row a scenario: the frame's mean, 95th percentile and worst ms, its Speed (the game's time a second of real time: on the fixed clock the frame rate over 60, so a row drawn at 30 fps plays its fights at 50%, and a note under the table says so; the game itself keeps real time down to 20 fps, `tests/benchmark/game_speed.gd`), the simulation's ms a frame (the Tick's steps), Feel's step, the GPU's and the renderer's CPU time where Godot reports them, and the draw calls and primitives a frame. Esc (or B) quits.

**The web build's budget** (the owner's 30s of 2026-12-23, "In a run, standing still"): `tools/web_budget.py build/web` plays eight of the web rows in a real Chrome (the hub, a run's first room, a large room with nobody to fight, the common fight, four players apart, four together at the Spade in its second half, four together on the beach, four on the castle's roof with the Lightning Rod and its storm), three times each, and says each one's main thread time a frame, that time over its worst second (a boss's blow, say; only the Spade's row has a budget for it), its simulation's time a tick and its draw calls beside what they may cost (`BUDGETS` there: the one list). It exits with 1 when a row is over or could not be measured. The WebGL draws are counted, not made, so a machine with no GPU tells the processor's side; a screen's fill is `--census`'s. The draw calls hold on any machine. The times are of the 4-core cloud machine the agents work on, whose own speed drifts by a third, so a time over its budget is a large slip; for a small one, or on another machine, play main and the branch in turn and compare those. Run it before and after a change to what a frame or a tick does, with nothing else running. It plays on the fixed clock, one tick a frame. The game itself, once a frame is late, carries two or three ticks in it, and the main thread waits for all but the last: there a tick's time counts in the frame's too.

## Contract

- `benchmark.gd`: the shipped mode, started by the main menu on the user argument `--benchmark` (hud/menus/main_menu). It is `play_frames_runner.gd` with the default scenarios, and its end (`_finished`) shows `results_screen.gd` and writes the file in place of quitting. `MachineInfo` (`core/base/machine_info.gd`, shared with the performance overlay's report) reads what it ran on.
- `stress_runner.gd` → `biome_frames_runner.gd` → `play_frames_runner.gd`: the runners (each file's header says what it measures and its `BENCH:` lines). `biome_frames_runner.gd` keeps a summary a scenario (`summaries`), which `benchmark.gd` shows. Their command lines are in `tests/benchmark/` (`stress.gd`, `biome_frames.gd`, `play_frames.gd`, SceneTree scripts) and the main menu's `--stress` and `--split-views`.
- `world_shown.gd` (whether a runner's new world is shown as a player sees it: loaded, gone on from its wait for the screens, its first looks drawn; the stress runner and those built on it start a scenario's warm-up only then, so the looks settled behind the loading screen are never in its measured frames), `fixed_steps.gd` (the fixed clock; a drawn frame is 1/60 s of game at any tick rate, so with `--sim-rate=30` it steps every second frame and a scenario plays the same seconds), `probe.gd` (a frame's parts), `draw_census.gd` (`--census`; the biome frames take `--place=graveyard` for another place's fight rooms and `--mixed` for a crowd of the foes that fight there; `--census-calls` hides each part in turn and says the draw calls and the ms it saves, `--census-hold=N` frames a part, `--census-live` without pausing), `gpu_census.gd` (`--census` too: the render targets drawn, the screen reads, the fill of shaded rects in screens, lights, the texture uploads a frame and the video memory by owner: the render targets the SubViewports hold, the textures the tree names and those loaded from files and still held; counts that hold on any GPU, the web's software WebGL included; `tests/benchmark/test_gpu_census.gd` holds a run's start to them), `cull_census.gd` (`--census` too: what is drawn or stepped outside the picture: the items culled and drawn, the big ones culling never skips, each batch's instances off the picture, the nodes processing off it), `tree_profile.gd`, `hash_label.gd`, `error_log.gd` (the errors logged while a runner runs), `pinned_run.gd` (a run on one room): the runners' tools.
- `bots/`: the bots that play a seat through its input frames (`bot.gd`, `bot_route.gd`, `bot_builds.gd`, `bot_hub.gd`, `bot_spend.gd` and its strategy `bot_spend.tres` (the playtest's long bench's spending at the hub, MP15), `staff_fuzzer.gd`, `bot_profile.tres`; tests/bots/README.md says how they play). Their tests stay in `tests/bots/`.
- Not game logic: nothing in the game reads this folder; it reads the game as a player and a profiler would (autoloads by name, events, input frames). File access only in `user://` (the results file, `--shots`' screens), no network, no programs started: the hard rules hold here as anywhere in the game.

## Allowed files

Claude only (it ships in every build and drives the game). Typed GDScript, `.tres`, and their `.uid` files.

## Steps

`play_frames_runner.gd`'s `--off=a,b` switches parts of the picture off (the developer's view's parts, `DevView`, core/display/dev_view.gd: the performance overlay's switches; since 2026-12-14 `light` is the light pass alone, and the whole spell light is `spell-light`), and its `1p hub web` row stands in the hub, so a run's rows can be told against it. Its `4p beach web` row plays four in the beach's trial room (`shore_trial`: the sea, the waves, wet sand). Its `4p hall` rows play four in the castle's dark hall: `--hall=lit` lights every candle, `--hall=plain` plays the same room as no dark hall. Its `4p castaway` rows play four against the Castaway in its hall (`boss_phase`: the phase of its data it is held in, awake at once, with health to last the row): `tools/web_budget.py build/web --only "4p castaway tide web"`.

A new scenario is a row in `play_frames_runner.gd`'s `play_rows()` (or `biome_frames_runner.gd`'s); to run it by default in the shipped benchmark, add its label to `benchmark.gd`'s `DEFAULT_LABELS`.

## Example to copy

`benchmark.gd`: a runner that changes which scenarios run and what happens at the end.

## Validate

```sh
tools/check.sh
tools/ptest.sh 4 'bench|benchmark|bots'
xvfb-run -a -s "-screen 0 1280x720x24" build/godot/Godot_v4.7.2-stable_linux.x86_64 --path . -- --benchmark --only="1p near"
```
