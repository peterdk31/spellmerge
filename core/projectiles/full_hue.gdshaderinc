// SPDX-License-Identifier: GPL-3.0-or-later
// A colour at its fullest, for what is drawn by its colour where light added would not be seen.
#ifndef FULL_HUE_INC
#define FULL_HUE_INC

// The colour `c` with its lightness taken out: the full hue a light is of.
vec3 full_hue(vec3 c) {
	vec3 hue = c / max(max(c.r, max(c.g, c.b)), 0.0001);
	return hue * hue;
}

#endif
