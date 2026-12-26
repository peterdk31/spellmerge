extends RefCounted
## The slow light of each place (docs/milestones/atmosphere.md, G; `RoomBase.slow_light`): the moon through
## branches, a beach's clouds, the hub's evening, on the dark of the rooms that name one. It hands the looks a
## world's rooms name and where each is (`RoomLights.slows`, `slow_map`) to the light's pass
## (slow_lights.gdshaderinc in light_factor.gdshader), once a world laid; a frame only sets the clock there
## (Feel's, so it stands still while the game is paused). Everything else is the shader's.
##
## - **In the world:** the patches lie on the floor's own places, so each view of a split screen shows its part of
##   the same shade, and a mirrored room is shaded as the one beside it.
## - **Smooth:** a room's shade runs softly into the next one's, or into none (`NearestRooms.softened`).
##
## View only: nothing in the game reads it.

const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const PATTERN: Texture2D = preload("res://art/vfx/slow_light.png")
## The most looks in one world: a channel each of the map (slow_lights.gdshaderinc's MOST_SLOW).
const MOST: int = 4

## How many looks are handed to the light now (0: none, and a frame does nothing). Read only.
var count: int = 0


## The looks `slows` (at most MOST) onto `light`: `map` says which each place has, a channel each, over `rect` of
## the world (null: all of it the first). Empty: none.
func hand_to(light: SpellLightScript, slows: Array[SlowLight], map: Texture2D, rect: Rect2) -> void:
	count = mini(slows.size(), MOST)
	light.set_look(&"slow_count", count)
	var mapped: bool = count > 0 and map != null and rect.has_area()
	light.set_look(&"slow_mapped", mapped)
	light.set_look(&"slow_map", map if mapped else null)
	if mapped:
		light.set_look(&"slow_map_at", Vector4(rect.position.x, rect.position.y, 1.0 / rect.size.x, 1.0 / rect.size.y))
	if count == 0:
		return
	var shades := PackedVector4Array()
	var lights := PackedVector4Array()
	var sways := PackedVector4Array()
	var drifts := PackedVector4Array()
	for k in MOST:
		var look: SlowLight = slows[mini(k, count - 1)]
		shades.append(Vector4(look.shade.r, look.shade.g, look.shade.b, look.open_from))
		lights.append(Vector4(look.light.r, look.light.g, look.light.b, look.open_to))
		sways.append(Vector4(1.0 / look.size, look.second, look.sway, TAU / look.sway_seconds))
		drifts.append(Vector4(look.drift.x, look.drift.y, float(look.pattern), look.slant))
	light.set_look(&"slow_pattern", PATTERN)
	light.set_look(&"slow_shade", shades)
	light.set_look(&"slow_light", lights)
	light.set_look(&"slow_sway", sways)
	light.set_look(&"slow_drift", drifts)


## Once a frame, at Feel's clock `now`.
func step(light: SpellLightScript, now: float) -> void:
	if count > 0 and light != null:
		light.set_look(&"slow_now", now)
