extends RefCounted
## The ground crack's seed (core/projectiles/crack_tree.gdshaderinc, `crack_seed_at`), here for the
## crack marks (gameplay/feel/marks.gd): a crack's pattern is its place's, so the quake flash of an
## impact and the crack mark it leaves draw the same lines and the glow cools into its mark (the
## owner's orchestrator, 2026-12-18, under docs/STYLE.md "Smooth": nothing changes its look in one jump).
## The seed is one of SEED_STEPS whole steps, worked out in whole numbers on both sides, so the CPU and
## every GPU agree to the bit (the include takes it back to its step, `crack_step`).

## Steps of a crack's seed, and what a whole world pixel's x and y count in it (the include's own).
const SEED_STEPS: int = 1009
const SEED_X: int = 37
const SEED_Y: int = 101


## The seed (0-1) of a crack at `at` (world pixels; its whole pixel, as a flash and a mark are placed).
static func seed_at(at: Vector2) -> float:
	var whole: Vector2i = Vector2i(at.round())
	return float(posmod(whole.x * SEED_X + whole.y * SEED_Y, SEED_STEPS)) / float(SEED_STEPS)
