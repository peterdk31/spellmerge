// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// The sea at rest along a beach (a prototype of the shore's look round, tools/shore_look.py): small breakers that rise,
// whiten and run out on the sand, and the sea falling off the room's lip. The texture is a texel a world pixel: red how
// far out to sea (64 is the water's edge), green the floor, blue how far under the lip (0: none).

uniform vec2 room = vec2(896.0, 512.0);
uniform vec4 foam : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.2, 0.8, 0.8, 1.0);
uniform vec4 face : source_color = vec4(0.1, 0.2, 0.4, 1.0);
uniform float glow_share = 0.5;
uniform float strength = 1.0;
uniform float pace = 1.0;

varying vec2 at;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x), mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	at = VERTEX + 0.5 / TEXTURE_PIXEL_SIZE;
}

void fragment() {
	vec2 p = (floor(at * 2.0) + 0.5) * 0.5;
	vec4 map = textureLod(TEXTURE, p * TEXTURE_PIXEL_SIZE, 0.0);
	float t = TIME * pace;
	vec4 colour = vec4(0.0);
	float d = map.r * 255.0 - 64.0;
	float lace = noise(p * vec2(0.17, 0.30) + vec2(t * 0.15, -t * 0.3)) * 0.6 + noise(p * vec2(0.42, 0.62)) * 0.4;
	if (map.g > 0.5) {
		for (int k = 0; k < 3; k++) {
			float phase = fract(t * 0.075 + float(k) / 3.0 + 0.10 * noise(vec2(p.x * 0.007, float(k) * 7.0)));
			float bend = 15.0 * (noise(vec2(p.x * 0.017 + float(k) * 19.0, floor(t * 0.075 + float(k) / 3.0))) - 0.5) + 4.0 * noise(vec2(p.x * 0.09, float(k)));
			float line = mix(66.0, -9.0, phase) + bend * (0.4 + 0.6 * phase);
			float tall = smoothstep(0.0, 0.35, phase) * (1.0 - smoothstep(0.82, 1.0, phase));
			float back = d - line;
			// The dark face of the wave before its crest, on the water alone.
			if (back < 0.0 && back > -8.0 && d > 0.0) {
				colour = mix(colour, vec4(face.rgb, 0.62), tall * (1.0 + back / 8.0));
			}
			if (back >= 0.0 && back < 30.0) {
				float veil = exp(-back / 11.0);
				colour = mix(colour, vec4(glow.rgb, 0.85), glow_share * tall * veil * 0.8);
				float torn = step(1.0 - 0.72 * veil * tall, lace + 0.10);
				colour = mix(colour, vec4(foam.rgb, 0.92), torn * strength);
				float crest = 1.0 - step(2.6 * tall + 1.4 * noise(vec2(p.x * 0.2, t)), back);
				colour = mix(colour, vec4(foam.rgb, 1.0), crest * step(0.15, tall));
			}
		}
	} else if (map.b > 0.004) {
		// Over the lip: long torn threads, thinning into the dark.
		float down = map.b * 255.0;
		float threads = noise(vec2(p.x * 0.34, down * 0.035 - t * 1.6)) * 0.55 + noise(vec2(p.x * 0.09, down * 0.02 - t * 1.1)) * 0.45;
		float left = 1.0 - smoothstep(6.0, 74.0, down + 26.0 * noise(vec2(p.x * 0.05, 3.0)));
		float body = step(0.36, threads + left * 0.25 - 0.1) * left;
		colour = vec4(mix(face.rgb, glow.rgb, step(0.52, threads)), body * 0.85);
		colour = mix(colour, vec4(foam.rgb, 0.95), step(0.60, threads) * left);
		colour = mix(colour, vec4(foam.rgb, 1.0), 1.0 - step(2.5 + 2.0 * noise(vec2(p.x * 0.3, t)), down));
	}
	COLOR = colour;
}
