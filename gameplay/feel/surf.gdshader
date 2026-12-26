// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// The sea at rest along a room's shore (gameplay/feel/surf.gd): damp sand with the sky in it, a thin sheet that
// breathes up and down it behind a line of foam, then clear water that deepens in steps with nets of light and small
// breakers. The texture is the coast: how far out to sea a place is (RANGE px each way round 0.5). `land` is where the
// room has floor. Worked out on the art's own pixels (two a world pixel, docs/STYLE.md).

uniform sampler2D land : filter_linear, repeat_disable;
// The picture's size in world px, and how far the coast's texture reaches each way.
uniform vec2 size = vec2(256.0);
uniform float range = 128.0;
uniform float damp_reach = 84.0;
uniform float clock = 0.0;
uniform vec4 thin : source_color = vec4(0.75, 0.96, 0.9, 1.0);
uniform vec4 shallow : source_color = vec4(0.2, 0.77, 0.74, 1.0);
uniform vec4 deep : source_color = vec4(0.08, 0.5, 0.62, 1.0);
uniform vec4 foam : source_color = vec4(1.0);
uniform vec4 rim : source_color = vec4(0.29, 0.21, 0.15, 1.0);
uniform vec4 damp : source_color = vec4(0.66, 0.5, 0.3, 1.0);
uniform vec4 sky : source_color = vec4(1.0, 0.97, 0.9, 1.0);

const float DETAIL = 2.0;
// How far out from the ground's own edge the resting line lies at least, so the ground's hard edge is never seen.
const float OUT = 3.0;
// Breakers on the way in at once, and how far out they rise.
const int BREAKERS = 2;
const float RISE = 74.0;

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
	at = UV * size;
}

void fragment() {
	vec2 pixel = floor(at * DETAIL);
	vec2 p = (pixel + 0.5) / DETAIL;
	float grain = hash(pixel);
	// How far out to sea, the coast's own small lobes laid on the shape's line.
	float lobes = noise(p * 0.021) * 0.65 + noise(p * 0.067 + 9.0) * 0.35;
	float d = (textureLod(TEXTURE, p / size, 0.0).r - 0.5) * 2.0 * range + OUT + 15.0 * (lobes - 0.5) + 7.0;
	float lace = noise(p * 0.2 + vec2(clock * 0.16, -clock * 0.13)) * 0.6 + noise(p * 0.47) * 0.4;
	// The swash: the line runs up and back slowly, another stretch of the shore at another time.
	float turn = clock * 0.55 + 7.0 * noise(p * 0.006 + 3.0);
	float line = -8.0 - 6.0 * sin(turn);
	float in_water = d - line;
	vec4 colour = vec4(0.0);
	if (in_water < 0.0) {
		// The sand it left: darker toward the water, the shade's step dealt by the grain.
		float far = clamp(-in_water / damp_reach + 0.22 * (noise(p * 0.03 + 5.0) - 0.5), 0.0, 1.0);
		float wet = floor((1.0 - far) * 5.0 + 0.35 * grain) / 5.0;
		colour = vec4(damp.rgb, 0.78 * wet * wet);
		// The sky in the last of it, in long sheets that lie along the shore.
		float sheet = noise(p * 0.014 + vec2(d * 0.055, -d * 0.045));
		float near = smoothstep(-46.0, -6.0, in_water);
		if (sheet > 0.86 - 0.42 * near) {
			colour = vec4(mix(damp.rgb, sky.rgb, 0.8), 0.34 + 0.34 * near);
		}
		// The lines two older swashes left.
		float old = min(abs(d + 25.0 + 9.0 * (noise(p * 0.031 + 20.0) - 0.5)), abs(d + 43.0 + 14.0 * (noise(p * 0.024 + 40.0) - 0.5)));
		if (old < 0.6 && lace > 0.38) {
			colour = vec4(sky.rgb, 0.62);
		}
		// The dark line the foam carries before it.
		if (in_water > -2.6) {
			colour = vec4(rim.rgb, 0.62);
		}
	} else {
		// Clear water in steps, each one's edge its own slow line.
		float down = d + 16.0 * (noise(p * 0.028 + vec2(clock * 0.05, 0.0)) - 0.5);
		vec3 water = mix(thin.rgb, shallow.rgb, clamp(floor(down / 7.0 + 0.4 * grain) / 4.0, 0.25, 1.0));
		water = mix(water, deep.rgb, clamp(floor((down - 34.0) / 11.0 + 0.4 * grain) / 5.0, 0.0, 1.0));
		// A net of light on its bed, drifting.
		vec2 q = p + 8.0 * vec2(noise(p * 0.05 + clock * 0.10), noise(p * 0.05 + 40.0 - clock * 0.08));
		float net = min(abs(noise(q * 0.062) - 0.5), abs(noise(q * 0.083 + 90.0) - 0.5));
		water = mix(water, thin.rgb, net < 0.022 ? 0.55 : 0.0);
		colour = vec4(water, smoothstep(0.0, 9.0, in_water) * 0.18 + 0.82);
		for (int k = 0; k < BREAKERS; k++) {
			float run = clock * 0.06 + float(k) / float(BREAKERS) + 0.16 * noise(p * 0.008 + float(k) * 7.0);
			float phase = fract(run);
			float crest = mix(RISE, 4.0, phase) + 14.0 * (noise(p * 0.026 + 19.0 * float(k)) - 0.5);
			float tall = smoothstep(0.0, 0.3, phase) * (1.0 - smoothstep(0.86, 1.0, phase));
			float back = d - crest;
			if (back < 0.0 && back > -7.0) {
				// Its dark face, before its crest.
				colour.rgb = mix(colour.rgb, deep.rgb * 0.62, 0.7 * tall * (1.0 + back / 7.0));
			} else if (back >= 0.0 && back < 26.0) {
				float veil = exp(-back / 9.0);
				colour.rgb = mix(colour.rgb, thin.rgb, 0.5 * tall * veil);
				if (lace > 1.02 - 0.72 * veil * tall || back < 2.6 * tall) {
					colour = vec4(foam.rgb, 1.0);
				}
			}
		}
		// The swash's own line, and the lace it draws after it.
		if (in_water < 2.4 + 2.0 * lace || (in_water < 26.0 && lace > 0.5 + in_water * 0.013)) {
			colour = vec4(foam.rgb, 1.0);
		}
	}
	// It ends with the floor: thinning to the ground's own water before the lip.
	colour.a *= smoothstep(0.55, 0.95, textureLod(land, p / size, 0.0).r);
	COLOR = colour;
}
