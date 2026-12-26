// SPDX-License-Identifier: GPL-3.0-or-later
// The slow light (gameplay/feel/slow_lights.gd; `SlowLight`, core/base/slow_light.gd): what a room's dark is
// multiplied by at each place, the shade and the light of what moves slowly high over it. In the light's
// pass (light_apply.gdshaderinc), at half the picture's resolution: two reads of the pattern for each look
// in reach, no pass and no draw of its own.

// SlowLights.MOST.
#define MOST_SLOW 4

// How many looks the world's rooms name (0: none anywhere), and which of them each place has, a channel each
// (`slow_map_at`: the world's corner of the map, xy, and one over its size, zw); not mapped, all of it the first.
uniform int slow_count = 0;
uniform bool slow_mapped = false;
uniform sampler2D slow_map : filter_linear, repeat_disable;
uniform vec4 slow_map_at = vec4(0.0);
// The patterns (tools/slow_light_art.py): red the branches, green the clouds.
uniform sampler2D slow_pattern : filter_linear, repeat_enable;
// Feel's clock.
uniform float slow_now = 0.0;
// Each look's: its shade (rgb) and `open_from` (a); its light (rgb) and `open_to` (a); one over its size, its
// second layer's share, how far it sways (px) and how fast (radians a second); its drift (px/s, xy), its
// pattern's channel (z) and its slant (w).
uniform vec4 slow_shade[MOST_SLOW];
uniform vec4 slow_light[MOST_SLOW];
uniform vec4 slow_sway[MOST_SLOW];
uniform vec4 slow_drift[MOST_SLOW];

// How open the sky is over `at` in look `k`, 0 to 1.
float slow_open(int k, vec2 at) {
	vec4 sway = slow_sway[k];
	vec4 drift = slow_drift[k];
	float turn = slow_now * sway.w;
	// Two swings of other lengths, so it never comes back the same way.
	vec2 swung = vec2(0.75 * sin(turn) + 0.25 * sin(turn * 2.37), 0.4 * cos(turn * 0.81)) * sway.z;
	vec2 slanted = at + vec2(at.y * drift.w, 0.0) - drift.xy * slow_now;
	vec2 near = textureLod(slow_pattern, (slanted + swung) * sway.x, 0.0).rg;
	vec2 far = textureLod(slow_pattern, (slanted * 1.27 - swung * 0.6 - drift.xy * slow_now * 0.4 + vec2(170.0, 90.0)) * sway.x, 0.0).rg;
	vec2 both = near * mix(vec2(1.0 - sway.y), vec2(1.0), far);
	return drift.z < 0.5 ? both.r : both.g;
}

// What the dark at world point `at` is multiplied by; `share` how much of a slow light there is there (0: none,
// and the factor is 1).
vec3 slow_factor(vec2 at, out float share) {
	vec3 factor = vec3(0.0);
	share = 0.0;
	if (slow_count > 0) {
		vec4 weights = slow_mapped ? textureLod(slow_map, (at - slow_map_at.xy) * slow_map_at.zw, 0.0) : vec4(1.0, 0.0, 0.0, 0.0);
		for (int k = 0; k < MOST_SLOW; k++) {
			if (k < slow_count && weights[k] > 0.002) {
				float open = smoothstep(slow_shade[k].a, slow_light[k].a, slow_open(k, at));
				factor += mix(slow_shade[k].rgb, slow_light[k].rgb, open) * weights[k];
				share += weights[k];
			}
		}
	}
	share = min(share, 1.0);
	return factor + vec3(1.0 - share);
}
