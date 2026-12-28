// SPDX-License-Identifier: GPL-3.0-or-later
// An enemy's shot over a player's biggest ones (`ShotGiants`): their brightness would swallow its light, so there it is
// drawn as on ground that glares (ground_glare.gdshaderinc), a comet in its own colours with a dark rim.
// Include `shot_look.gdshaderinc` first. In vertex(): `shot_glare` where `glare_at` was.
#ifndef SHOT_GIANTS_INC
#define SHOT_GIANTS_INC

// Each one's middle, hit radius and how bright it still is (0 to 1); and how many there are (a batch of players' shots: 0).
const int GIANTS_MOST = 16;
uniform vec4 giants[GIANTS_MOST];
uniform int giants_on = 0;

// How much what is under a shot at `at` glares, 0 to 1: the ground, or a giant.
float shot_glare(vec2 at) {
	float glare = glare_at(at);
	for (int i = 0; i < giants_on; i++) {
		vec4 giant = giants[i];
		glare = max(glare, giant.w * (1.0 - smoothstep(1.2, 1.6, distance(at, giant.xy) / giant.z)));
	}
	return glare;
}

#endif
