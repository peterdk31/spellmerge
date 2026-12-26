// SPDX-License-Identifier: GPL-3.0-or-later
// The spell light's factor on the world (gameplay/feel/spell_light.gd): what the apply rect multiplies
// the picture by (light_apply.gdshader, where it is drawn, a pixel at a time). See light_apply.gdshader for the steps, the
// ambient and the rooms' tints.

#include "res://core/display/art_detail.gdshaderinc"

// The room's light where no spell lights it (1.0: as it is), and the colour of its dark
// (`RoomBase.shade`; white: an even dark), multiplied together.
uniform float ambient = 1.0;
uniform vec3 shade = vec3(1.0);
// How softly the light falls off there (`RoomBase.soft_light`): 0 in `bands`, 1 with no steps. Past 1 it is
// a dark hall's (`RoomBase.light_fall`): no steps, and what is over 1 is how much stronger light falls there.
uniform float soft_light = 0.0;
// Where a world's rooms are lit apart (SpellLight.set_dark_map; gameplay/feel/room_lights.gd): the dark by
// place, ambient times shade already, and its softness (a), in place of the three above; `dark_map_at` the world's corner of the
// map (xy) and one over its size (zw).
uniform bool dark_mapped = false;
uniform sampler2D dark_map : filter_linear, repeat_disable;
uniform vec4 dark_map_at = vec4(0.0);
// From how bright a light the world is lit, and bright (set from SpellLight.LIT_FROM and
// BRIGHT_FROM, which the lit-only motes' steps come from too); and how much each step adds.
uniform float lit_from = 0.16;
uniform float bright_from = 0.45;
uniform float lit_gain = 0.22;
uniform float bright_gain = 0.45;
// The steps the light comes in (light_apply.gdshader): 0 smooth, else that many (dim counted), at least 2.
uniform int bands = 3;
// Each room's own light tinted by its kind (connected biomes CB12b, gameplay/feel/room_tints.gd):
// `tint_count` world rectangles (x0, y0, x1, y1) and, for each, the hue its dark and its light lean
// toward (rgb) and how far (a). Past a room's edge its tint steps down in EDGE_BANDS whole-pixel
// bands EDGE_BAND px wide onto its bridges (two thirds, a third, then none: RoomTints.EDGE_BAND and
// EDGE_BANDS); a pixel farther from every tinted room is untinted. MAX_TINTS is SpellLight.MAX_TINTS.
#define MAX_TINTS 40
#define EDGE_BAND 6.0
#define EDGE_BANDS 2.0
uniform vec4 tint_rects[MAX_TINTS];
uniform vec4 tint_hues[MAX_TINTS];
uniform int tint_count = 0;

// The tint at world point `at`: the room's it is in, else the strongest edge band of a room it is
// near (a: 0 for none). Worked out an art pixel at a time (whole-pixel bands; ART3).
vec4 room_tint(vec2 at) {
	vec2 p = art_centre(at);
	vec4 edge = vec4(1.0, 1.0, 1.0, 0.0);
	vec4 inside = vec4(0.0);
	bool found = false;
	for (int k = 0; k < MAX_TINTS; k++) {
		if (k >= tint_count) {
			break;
		}
		vec4 r = tint_rects[k];
		if (at.x >= r.x && at.y >= r.y && at.x < r.z && at.y < r.w) {
			// Found (a flag and a break, not a return from inside the loop: lavapipe, D1's note).
			inside = tint_hues[k];
			found = true;
			break;
		}
		vec2 out_by = max(max(r.xy - p, p - r.zw), vec2(0.0));
		float band = floor(max(out_by.x, out_by.y) / EDGE_BAND);
		if (band < EDGE_BANDS) {
			float a = tint_hues[k].a * (EDGE_BANDS - band) / (EDGE_BANDS + 1.0);
			if (a > edge.a) {
				edge = vec4(tint_hues[k].rgb, a);
			}
		}
	}
	return found ? inside : edge;
}

// The same light with no steps: a line through the steps' corners (none to lit at lit_from, to
// bright at bright_from), then flat.
float smooth_gain_of(float most) {
	return most < lit_from ? most / lit_from * lit_gain : mix(lit_gain, bright_gain, clamp((most - lit_from) / (bright_from - lit_from), 0.0, 1.0));
}

// The light a pixel adds for a light of brightest channel `most`, in its steps.
float gain_of(float most) {
	if (bands <= 0) {
		return smooth_gain_of(most);
	}
	// Steps at lit_from .. bright_from, their gains lit_gain .. bright_gain, evenly between.
	int steps = max(bands - 1, 1);
	float gain = 0.0;
	for (int k = 0; k < steps; k++) {
		float share = steps > 1 ? float(k) / float(steps - 1) : 0.0;
		if (most >= mix(lit_from, bright_from, share)) {
			gain = mix(lit_gain, bright_gain, share);
		}
	}
	return gain;
}

// The lighting round's prototypes (light_round.gd): the slow light over the dark, and the room's mood.
uniform sampler2D round_map : filter_linear, repeat_enable;
uniform int round_kind = 0;
uniform float round_now = 0.0;
uniform vec4 round_mood = vec4(0.0);
uniform float round_boss = 0.0;

vec3 round_dark(vec3 dark, vec2 at) {
	if (round_kind == 1 || round_kind == 3) {
		// Clouds: two reads of one soft map drifting apart, so no cloud keeps its shape.
		vec2 drift = vec2(round_now * 13.0, round_now * 4.0);
		float a = texture(round_map, (at + drift) / 900.0).r;
		float b = texture(round_map, (at * 1.7 + drift * 1.25 + 311.0) / 900.0).r;
		float cloud = smoothstep(0.44, 0.64, a * 0.72 + b * 0.28);
		if (round_kind == 1) {
			dark *= mix(vec3(1.0), vec3(0.62, 0.72, 0.86), cloud);
		} else {
			dark *= mix(vec3(1.0, 0.92, 0.74), vec3(0.62, 0.64, 0.84), cloud);
		}
	} else if (round_kind == 2) {
		// The moon through branches: two layers of them, each swaying on its own.
		vec2 sway = vec2(sin(round_now * 0.8) * 10.0 + sin(round_now * 1.9) * 3.5, cos(round_now * 0.65) * 4.5);
		float near = texture(round_map, (at + sway + vec2(at.y * 0.35, 0.0)) / 512.0).r;
		float far = texture(round_map, (at * 0.8 - sway * 0.6 + vec2(170.0 + at.y * 0.3, 90.0)) / 512.0).r;
		float open = near * mix(0.45, 1.0, far);
		dark *= mix(vec3(0.62, 0.66, 0.8), vec3(1.5, 1.62, 1.72), open);
	}
	if (round_mood.w > 0.0) {
		// None where it is day already (it would only stain the sand), nor in a dark hall, whose black is its game.
		float day = max(dark.r, max(dark.g, dark.b));
		float warmed = (1.0 - smoothstep(0.6, 0.9, day)) * smoothstep(0.08, 0.2, day) * round_mood.w * (1.0 - smoothstep(round_mood.z - 150.0, round_mood.z, distance(at, round_mood.xy)));
		dark = mix(dark, dark * vec3(2.1, 1.6, 1.08) + vec3(0.07, 0.035, 0.0), warmed);
	}
	return dark * mix(vec3(1.0), vec3(0.42, 0.36, 0.52), round_boss);
}

// The factor a world pixel at `world_at` under the light `shine` is multiplied by: the room's dark
// plus the light in its hue; `unchanged` where nothing lights it and there is no dark (the picture as
// it is).
vec3 light_factor(vec3 shine, vec2 world_at, out bool unchanged) {
	float most = max(shine.r, max(shine.g, shine.b));
	vec4 place = dark_mapped ? textureLod(dark_map, (world_at - dark_map_at.xy) * dark_map_at.zw, 0.0) : vec4(vec3(ambient) * shade, soft_light);
	float gain = mix(gain_of(most), smooth_gain_of(most), min(place.a, 1.0)) * max(place.a, 1.0);
	vec4 tint = tint_count > 0 ? room_tint(world_at) : vec4(1.0, 1.0, 1.0, 0.0);
	vec3 dark = place.rgb * mix(vec3(1.0), tint.rgb, tint.a);
	dark = round_dark(dark, world_at);
	unchanged = gain < 0.004 && min(dark.r, min(dark.g, dark.b)) >= 1.0;
	vec3 hue = gain > 0.0 && most > 0.0 ? mix(shine / most, tint.rgb, tint.a) : vec3(0.0);
	vec3 lit = dark + hue * gain;
	// The moon through branches may go over the art's own light: held under it by its brightest channel, so a
	// clamp never turns its blue to green.
	return lit / mix(1.0, max(max(lit.r, max(lit.g, lit.b)), 1.0), round_kind == 0 ? round_mood.w : 1.0);
}
