// SPDX-License-Identifier: GPL-3.0-or-later
// Light on bright ground (gameplay/feel/ground/ground_glare.gd; docs/milestones/third-place.md, "Bright
// sand"). A shot's light is added to what is under it, and added to pale sand it is not seen. So where
// the ground glares, `shed_light` lays the same light down as a deep shade of its own colour, darkest
// near its source: a dark halo that lifts the shot off the sand, a strong light's heart still bright in it. Where nothing glares
// (`ground_glare_at` 0, every place but the beach) the light is added as it always was.
#ifndef GROUND_GLARE_INC
#define GROUND_GLARE_INC

// The world's glare by place, and its corner (xy) and one over its size (zw; 0: none).
global uniform sampler2D ground_glare : filter_linear, repeat_disable;
global uniform vec4 ground_glare_at;

// How much of the ground is covered where the light is whole, how much more than the light itself, and
// how deep its colour is laid.
const float GLARE_COVER = 0.9;
const float GLARE_GAIN = 2.6;
const float GLARE_DEEP = 0.34;
// The strength of light from which its heart stays bright in its own colour, and from which it is whole
// (a bolt's middle; its rim is the dark), and that heart's brightness.
const float HEART_FROM = 0.5;
const float HEART_WHOLE = 0.72;
const float HEART_BRIGHT = 0.96;

// How much the ground at world point `at` glares: 0 (light shows on it) to 1. Once a vertex where it can be.
float glare_at(vec2 at) {
	return ground_glare_at.z > 0.0 ? textureLod(ground_glare, (at - ground_glare_at.xy) * ground_glare_at.zw, 0.0).r : 0.0;
}

// The light `light` over a ground that glares `glare`, premultiplied, as every shot shader blends;
// `held` the dark it casts anyhow (void's).
vec4 shed_light(vec3 light, float held, float glare) {
	if (glare <= 0.0) {
		return vec4(light, held);
	}
	float most = max(light.r, max(light.g, light.b));
	float full = min(most * GLARE_GAIN, 1.0);
	float cover = full * (2.0 - full) * GLARE_COVER;
	// Its own hue, purer (squared) and deep.
	vec3 hue = light / max(most, 0.0001);
	vec3 deep = hue * hue * mix(GLARE_DEEP, HEART_BRIGHT, smoothstep(HEART_FROM, HEART_WHOLE, most)) * cover;
	return mix(vec4(light, held), vec4(deep, max(cover, held)), glare);
}

// What a beam's outermost band is times on a ground that glares `glare`: a rim dark enough for its pale
// bands to stand inside.
float glare_rim(float glare) {
	return mix(1.0, 0.45, glare);
}

#endif
