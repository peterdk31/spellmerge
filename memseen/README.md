# `Projectiles._mem_seen` differs after a snapshot is restored

Not for merging: only a way to make it happen.

## Make it happen

    git checkout 7f394f367a5d02cdd1c2e1d4d7516b913ebc2d7f
    git apply reproduce.patch
    godot --headless --fixed-fps 60 --path . --script res://tests/support/run.gd -- res://content/bosses/snuffer/test_snuffer_fight.gd

`test_restored_with_its_hood_off_it_plays_on_the_same` fails: "stage 1: the same each tick". It failed in all three runs.
(`test_in_the_first_dark_the_candles_throw_in_turn` fails too, "soon the hours strike": the patch moved that test's wizard.
That has nothing to do with this.)

The patch passes over a candle with a wizard beside it. It is not wanted in the game; it only makes the fight take another
course. With the old data (`snuffer.tres`) or the old test file and the rest of the patch, the test passes.

## What was seen

Compared with `Desync` (the first run's leaves kept, then the same ticks after `snapshot.restore`):

- The runs part at tick 118 after the snapshot, in `Projectiles`, in one leaf:
  `Projectiles._mem_seen: [1] 399 vs 0 (size 1024 vs 1024)` (the first run vs the restored one).
- At tick 239 it is still the only leaf that differs: `_mem_id`, `_mem_target`, `_mem_next`, `_mem_free` and everything
  else agree, so play was the same as far as was looked.
- Two restores of the same snapshot agree with each other. Only the first run differs from them.

The cause was not found. Places that write it: `core/projectiles/projectile_hits.gd` (`_remember`, and the hit test's
"a target already hit" line) and their mirrors in `native/src/shot_kernel.cpp`. The hit test's line goes by `_target_mark` and
`_target_entry`, which are derived; `projectile_manager.gd` clears the marks as it rebuilds (`_target_mark.fill(0)`). Whether
that is the way in was not checked, nor whether it happens with the GDScript loops alone.

## The lines that name the leaf

In `test_restored_with_its_hood_off_it_plays_on_the_same`, in place of `var before := _hashes()`:

    var kept := Desync.new(118)
    for i in 240:
        tick.run(STEP)
        kept.capture(tick.state_areas())

and after the restore:

    var again := Desync.new(118)
    for i in 240:
        tick.run(STEP)
        again.capture(tick.state_areas())
    print(Desync.compare(kept, again))
