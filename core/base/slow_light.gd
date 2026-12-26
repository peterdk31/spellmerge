class_name SlowLight
extends Resource
## A room's slow light (docs/milestones/atmosphere.md, G; `RoomBase.slow_light`): what stands high over the
## room and lets its light down in patches that move slowly: the moon through swaying branches, clouds that
## cross a beach, a low evening sun. Drawn by Feel (gameplay/feel/slow_lights.gd) in the light's pass, on
## the room's dark alone, so a lamp or a blast lights a shaded place as any other. Always softer and wider
## than a warning on the floor, and never darker than SHADE_LEAST. Rooms of one biome share one file.
## Drawn only, and only while the "Dynamic lighting" setting is on: nothing in the game reads it.

## What lets the light down: a channel of the pattern picture (tools/slow_light_art.py).
enum Pattern { BRANCHES, CLOUDS }

## The darkest a shade may be and the brightest an opening, a share of the room's dark each channel.
const SHADE_LEAST: float = 0.55
const LIGHT_MOST: float = 2.0
## How big a repeat of the pattern may be (px): smaller, its patches would be a warning's size.
const SIZE_LEAST: float = 320.0
const SIZE_MOST: float = 4096.0
## The furthest it sways (px) and the fastest it drifts (px/s) and sways (seconds there and back): slowly,
## under a fight.
const SWAY_MOST: float = 24.0
const DRIFT_MOST: float = 32.0
const SWAY_SECONDS_LEAST: float = 3.0
## The least from `open_from` to `open_to`: an edge is never hard.
const EDGE_LEAST: float = 0.15

@export var pattern: Pattern = Pattern.BRANCHES
## What the room's dark is multiplied by in the shade, and where the light comes through (over 1: brighter
## than the room's `ambient`; what is lit is never drawn brighter than its art).
@export var shade: Color = Color(0.75, 0.78, 0.86)
@export var light: Color = Color(1.2, 1.25, 1.3)
## From how open the sky is (0 shut to 1) the light begins to come through, and from where all of it does.
@export_range(0.0, 1.0, 0.01) var open_from: float = 0.0
@export_range(0.0, 1.0, 0.01) var open_to: float = 1.0
## How big one repeat of the pattern is (px).
@export_range(320.0, 4096.0, 1.0) var size: float = 512.0
## How much a second layer of the pattern, a little smaller and moving another way, shades besides (0: one layer).
@export_range(0.0, 1.0, 0.01) var second: float = 0.5
## How far down the floor the shade is slanted (px along x for each px of y): a low light's.
@export_range(-1.0, 1.0, 0.01) var slant: float = 0.0
## How far it sways, there and back in `sway_seconds` (branches in the wind), and which way and how fast it
## drifts (px/s: clouds).
@export_range(0.0, 24.0, 0.5) var sway: float = 0.0
@export_range(3.0, 30.0, 0.1) var sway_seconds: float = 8.0
@export var drift: Vector2 = Vector2.ZERO


## What is wrong with it, one line each (empty when it is fine).
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "%s's slow light" % owner
	if minf(shade.r, minf(shade.g, shade.b)) < SHADE_LEAST or maxf(shade.r, maxf(shade.g, shade.b)) > 1.0:
		found.append("%s: its shade is not within %s to 1 each channel" % [name, SHADE_LEAST])
	if light.r < shade.r or light.g < shade.g or light.b < shade.b or maxf(light.r, maxf(light.g, light.b)) > LIGHT_MOST:
		found.append("%s: its light is darker than its shade, or over %s" % [name, LIGHT_MOST])
	if not (open_from >= 0.0 and open_to <= 1.0 and open_to - open_from >= EDGE_LEAST):
		found.append("%s: open_from and open_to are not within 0 to 1 and at least %s apart" % [name, EDGE_LEAST])
	if not (size >= SIZE_LEAST and size <= SIZE_MOST):
		found.append("%s: its size is not within %s to %s px" % [name, SIZE_LEAST, SIZE_MOST])
	if not (second >= 0.0 and second <= 1.0) or not (absf(slant) <= 1.0):
		found.append("%s: its second layer is not a share, or its slant is over 1" % name)
	if not (sway >= 0.0 and sway <= SWAY_MOST) or not (sway_seconds >= SWAY_SECONDS_LEAST):
		found.append("%s: it sways over %s px or faster than in %s s" % [name, SWAY_MOST, SWAY_SECONDS_LEAST])
	if not drift.is_finite() or drift.length() > DRIFT_MOST:
		found.append("%s: it drifts faster than %s px/s" % [name, DRIFT_MOST])
	return found
