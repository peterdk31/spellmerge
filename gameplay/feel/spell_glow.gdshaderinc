// SPDX-License-Identifier: GPL-3.0-or-later
// The spell lights of the film round (spell_glow.gd, a prototype): one small texture, a row a light.
// Texel 0: the light's foot on the floor (xy), its wake's end (zw); 1: colour, strength;
// 2: reach, kind (0 plain, 1 fire, 2 frost, 3 lightning), seed, burst (0 to 1); 3: way (xy), wake's heat, height.
uniform sampler2D lights : filter_nearest, repeat_disable;
uniform float now = 0.0;
// Which way of lighting: 1 things, 2 the ground, 3 each element its own.
uniform int way = 1;

float glow_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float glow_noise(vec2 p) {
	vec2 c = floor(p);
	vec2 t = p - c;
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(glow_hash(c), glow_hash(c + vec2(1.0, 0.0)), t.x), mix(glow_hash(c + vec2(0.0, 1.0)), glow_hash(c + vec2(1.0, 1.0)), t.x), t.y);
}

// How bright the light is now, by its kind: fire breathes, lightning beats, the rest hold still.
float glow_beat(float kind, float seed) {
	if (way != 3) {
		return 1.0;
	}
	if (kind == 1.0) {
		return 0.72 + 0.5 * glow_noise(vec2(now * 9.0, seed * 91.0)) * (0.6 + 0.8 * glow_noise(vec2(now * 3.1, seed * 37.0)));
	}
	if (kind == 3.0) {
		// Beats of uneven strength some eleven a second, each up at once (two frames) and dying away.
		float t = now * 9.0 + seed * 17.0;
		float beat = glow_hash(vec2(floor(t), seed * 53.0));
		float before = glow_hash(vec2(floor(t) - 1.0, seed * 53.0));
		float f = fract(t);
		float up = smoothstep(0.0, 0.3, f);
		float tail = exp(-2.6 * f);
		return 0.16 + 1.5 * (beat * beat * up * tail + before * before * exp(-2.6 * (1.0 + f)));
	}
	return 1.0;
}
