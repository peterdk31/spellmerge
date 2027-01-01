// SPDX-License-Identifier: GPL-3.0-or-later
// Smooth noise with no texture, for the looks worked out in a shader.
#ifndef VALUE_NOISE_INC
#define VALUE_NOISE_INC

float hash2(vec2 v) {
	return fract(sin(dot(v, vec2(12.9898, 78.233))) * 4375.5453);
}

float noise2(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

#endif
