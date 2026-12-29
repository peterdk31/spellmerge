// SPDX-License-Identifier: GPL-3.0-or-later
// An enemy's shot over a player's biggest ones (`ShotGiants`): their brightness would swallow its light, so there it is
// drawn by shape and colour instead: `glare_ball` a comet in its own colours with a dark rim, `glare_stain` a clear
// stain of its light's full colour. In vertex() `giant_glare(head)`, handed to one of the two in fragment(); each is
// the light added where no giant is (0). Premultiplied, as every shot shader blends.
#include "res://core/projectiles/full_hue.gdshaderinc"
#ifndef SHOT_GIANTS_INC
#define SHOT_GIANTS_INC

// Each one's middle, hit radius and how bright it still is (0 to 1); and how many there are (a batch of players' shots: 0).
const int GIANTS_MOST = 16;
uniform vec4 giants[GIANTS_MOST];
uniform int giants_on = 0;

// A stain: how much of what is below is covered at most, and how much more than the light itself.
const float STAIN_COVER = 0.6;
const float STAIN_GAIN = 1.5;
// A rim: how deep a shade of the ramp's shadow, and how wide (world units: a pixel and a half of art).
const float RIM_DEEP = 0.5;
const float RIM_WIDE = 0.8;

// How brightly a giant shines under a shot at `at`, 0 (none there) to 1.
float giant_glare(vec2 at) {
	float glare = 0.0;
	for (int i = 0; i < giants_on; i++) {
		vec4 giant = giants[i];
		glare = max(glare, giant.w * (1.0 - smoothstep(1.2, 1.6, distance(at, giant.xy) / giant.z)));
	}
	return glare;
}

// The light `light` (`held` the dark it casts anyhow, void's) over what glares `glare`.
vec4 glare_stain(vec3 light, float held, float glare) {
	if (glare <= 0.0) {
		return vec4(light, held);
	}
	float most = max(light.r, max(light.g, light.b));
	float cover = min(most * STAIN_GAIN, 1.0) * STAIN_COVER;
	return mix(vec4(light, held), vec4(full_hue(light) * 0.92 * cover, max(cover, held)), glare);
}

// A round light's body, `size` world units round, at `r` from its middle: `inner`, `outer` and `edge`
// its ramp, light to shadow. `light` and `held` are what it is where nothing glares.
vec4 glare_ball(float r, float size, vec3 inner, vec3 outer, vec3 edge, vec3 light, float held, float glare) {
	if (glare <= 0.0) {
		return vec4(light, held);
	}
	vec4 body = vec4(0.0);
	if (r <= size) {
		body = vec4(r > size - RIM_WIDE ? edge * RIM_DEEP : (r > size * 0.5 ? outer : inner), 1.0);
	}
	return mix(vec4(light, held), body, glare);
}

#endif
