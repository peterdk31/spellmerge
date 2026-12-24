// SPDX-License-Identifier: GPL-3.0-or-later
// Light on bright ground (gameplay/feel/ground/ground_glare.gd; docs/milestones/third-place.md, "Bright
// sand"). A shot's light is added to what is under it, and added to pale sand it is not seen. So where
// the ground glares, shape and colour carry it instead of light (the owner's orchestrator, 2026-12-24:
// "bright, full of its element's colour, with a thin, hard, dark rim"):
//
// - `glare_ball`: a round light's body, a solid ball in its ramp with a crisp dark rim (a shot's);
// - `glare_burst`: a flash's or a blast's, solid from white-hot to its rim, shrinking as it fades;
// - `shed_light`: any other light, a clear stain of its own full colour.
//
// Each returns the light added, as it always was, where nothing glares (`ground_glare_at` 0, every
// place but the beach). Premultiplied, as every shot shader blends.
#ifndef GROUND_GLARE_INC
#define GROUND_GLARE_INC

// The world's glare by place, and its corner (xy) and one over its size (zw; 0: none).
global uniform sampler2D ground_glare : filter_linear, repeat_disable;
global uniform vec4 ground_glare_at;

// A stain: how much of the ground is covered at most, and how much more than the light itself.
const float STAIN_COVER = 0.6;
const float STAIN_GAIN = 1.5;
// A rim: how deep a shade of the ramp's shadow, and how wide (world units: a pixel and a half of art).
const float RIM_DEEP = 0.5;
const float RIM_WIDE = 0.8;

// How much the ground at world point `at` glares: 0 (light shows on it) to 1. Once a vertex where it can be.
float glare_at(vec2 at) {
	return ground_glare_at.z > 0.0 ? textureLod(ground_glare, (at - ground_glare_at.xy) * ground_glare_at.zw, 0.0).r : 0.0;
}

// The colour `c` with its lightness taken out: the full hue a light is of.
vec3 full_hue(vec3 c) {
	vec3 hue = c / max(max(c.r, max(c.g, c.b)), 0.0001);
	return hue * hue;
}

// The light `light` (`held` the dark it casts anyhow, void's) over a ground that glares `glare`.
vec4 shed_light(vec3 light, float held, float glare) {
	if (glare <= 0.0) {
		return vec4(light, held);
	}
	float most = max(light.r, max(light.g, light.b));
	float cover = min(most * STAIN_GAIN, 1.0) * STAIN_COVER;
	return mix(vec4(light, held), vec4(full_hue(light) * 0.92 * cover, max(cover, held)), glare);
}

// A round light's body, `size` world units round, at `r` from its middle: `hi`, `mid` and `lo` its
// ramp. `light` and `held` are what it is where nothing glares.
vec4 glare_ball(float r, float size, vec3 hi, vec3 mid, vec3 lo, vec3 light, float held, float glare) {
	if (glare <= 0.0) {
		return vec4(light, held);
	}
	vec4 body = vec4(0.0);
	if (r <= size) {
		body = vec4(r > size - RIM_WIDE ? lo * RIM_DEEP : (r > size * 0.5 ? mid : hi), 1.0);
	}
	return mix(vec4(light, held), body, glare);
}

// A burst whose light is `lit` strong here: white-hot in the middle, down its ramp to a dark rim.
vec4 glare_burst(float lit, vec3 hot, vec3 hi, vec3 mid, vec3 lo, vec3 light, float glare) {
	if (glare <= 0.0) {
		return vec4(light, 0.0);
	}
	vec4 body = vec4(0.0);
	if (lit > 0.16) {
		body = vec4(lit > 0.55 ? hot : (lit > 0.36 ? hi : (lit > 0.21 ? mid : lo * RIM_DEEP)), 1.0);
	}
	return mix(vec4(light, 0.0), body, glare);
}

// What a beam's outermost band is times on a ground that glares `glare`: a rim dark enough for its pale
// bands to stand inside.
float glare_rim(float glare) {
	return mix(1.0, 0.45, glare);
}

#endif
