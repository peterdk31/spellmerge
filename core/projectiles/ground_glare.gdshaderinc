// SPDX-License-Identifier: GPL-3.0-or-later
// How bright the ground is, by place (gameplay/feel/ground/ground_glare.gd; docs/milestones/third-place.md,
// "Bright sand"), for the marks that lie on the floor and must be read there: a warning's lane and ring, the
// pocket watch's face. Light added to pale sand is not seen, so there they are drawn in dark shades instead.
// A shot does not ask: it looks the same on every ground (the owner, 2026-12-29).
#ifndef GROUND_GLARE_INC
#define GROUND_GLARE_INC

// The world's glare by place, and its corner (xy) and one over its size (zw; 0: none).
global uniform sampler2D ground_glare : filter_linear, repeat_disable;
global uniform vec4 ground_glare_at;

// How much the ground at world point `at` glares: 0 (light shows on it) to 1.
float glare_at(vec2 at) {
	return ground_glare_at.z > 0.0 ? textureLod(ground_glare, (at - ground_glare_at.xy) * ground_glare_at.zw, 0.0).r : 0.0;
}

#endif
