// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// The sand a wave has run over (gameplay/feel/tides.gd): dark and gleaming, under what is left of the
// water, which runs back to the sea in tongues and small channels with foam at their ends, drying from
// the wave's farthest line back to the sea. The sprite's place, size and texture are the wave's (tide.gdshader): x in from the sea's edge, y along the shore, a texel a lane.

uniform float clock = 0.0;
uniform float warn = 2.0;
uniform float speed = 260.0;
// When the wave is past its farthest lane, and how long the sand takes to dry then.
uniform float past = 4.0;
uniform float dry = 12.0;
uniform vec2 area = vec2(256.0, 256.0);

const float DETAIL = 2.0;
// The wet sand, and the sky that lies in it.
const vec4 WET = vec4(0.30, 0.20, 0.12, 0.46);
const vec4 FOAM = vec4(1.0, 0.99, 0.95, 0.9);
const vec4 GLEAM = vec4(1.0, 0.97, 0.88, 0.42);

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

// `share` (0 to 1) in `steps` whole steps, a pixel's step dealt by a 4 x 4 dither, so what fades does it
// in crisp pixels and never blurs.
float stepped(float share, float steps, vec2 pixel) {
	ivec2 b = ivec2(mod(pixel, 4.0));
	int x = b.x ^ b.y;
	int order = ((x & 1) << 3) | ((b.y & 1) << 2) | ((x & 2)) | ((b.y & 2) >> 1);
	return clamp(floor(share * steps + (float(order) + 0.5) / 16.0) / steps, 0.0, 1.0);
}

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 p = (floor(at * DETAIL) + 0.5) / DETAIL;
	float end = textureLod(TEXTURE, vec2(p.y / area.y, 0.5), 0.0).r - 5.0 * noise(vec2(p.y * 0.09, 3.0));
	float front = (clock - warn) * speed;
	// Wet as the front passes, and whole until the water over it has drained (most of `dry`); then dry
	// from the far line back, the ground's lumps first.
	float dried = (clock - past) / dry + 0.08 * p.x / max(area.x, 1.0) + 0.08 * (noise(p * 0.05) - 0.5);
	vec2 pixel = floor(at * DETAIL);
	float wet = p.x < front && p.x < end ? stepped(1.0 - smoothstep(0.78, 0.98, dried), 3.0, pixel) : 0.0;
	if (wet <= 0.0) {
		discard;
	}
	// What water is left runs back to the sea: a sheet that draws in, in tongues, and behind it small
	// channels it drains by. All of it is bright only where the sky lies in it. Every edge is a pixel's.
	float going = clamp((clock - past) / dry, 0.0, 1.0);
	float back = smoothstep(0.4, 1.0, going);
	float tongue = end;
	if (back > 0.0) {
		float lobes = noise(vec2(p.y * 0.024, 5.0)) * 0.7 + noise(vec2(p.y * 0.075, 8.0)) * 0.3;
		tongue = end * (1.0 - back) - 90.0 * (1.0 - lobes) * sin(3.14159 * sqrt(back)) - 6.0 * noise(vec2(p.y * 0.3, 2.0)) * back;
	}
	float off = p.x - tongue;
	vec4 sand = WET;
	if (off < 0.0) {
		// The sheet: broad slow patches of sky in it, and a band of it along its edge.
		float sky = noise(vec2(p.x * 0.035 + clock * 0.5, p.y * 0.05)) * 0.7 + noise(p * 0.13 + vec2(clock * 0.3, 0.0)) * 0.3;
		bool band = off > -16.0 && off + 16.0 * noise(vec2(p.y * 0.06, clock * 0.25)) > 0.0;
		sand = mix(WET, GLEAM, sky > 0.6 ? 0.34 : (sky > 0.52 || band ? 0.2 : 0.0));
	} else {
		// The channels: the lines where a noise crosses its middle, long down the slope, joining as they go,
		// each narrowing to its end.
		float near = 1.0 - smoothstep(20.0, 150.0, off);
		if (near > 0.0) {
			float bent = p.y + 9.0 * (noise(vec2(p.x * 0.035, p.y * 0.02)) - 0.5);
			float across = abs(noise(vec2(p.x * 0.014 + 20.0, bent * 0.085)) - 0.5);
			sand = across < 0.045 * near ? mix(WET, GLEAM, across < 0.02 * near ? 0.75 : 0.45) : WET;
			// Foam where a channel runs into the sheet.
			if (across < 0.075 && off < 6.0 + 9.0 * noise(vec2(p.y * 0.4, 6.0)) && noise(p * 0.5 + vec2(clock, 0.0)) > 0.36) {
				sand = FOAM;
			}
		}
	}
	// The tongues' own thin line of foam, broken here and there.
	// It comes out from where it is thickest, as the sheet begins to draw in.
	if (abs(off) < 1.5 && noise(vec2(p.y * 0.12, clock * 0.4)) > 1.0 - 0.69 * smoothstep(0.0, 0.06, back)) {
		sand = FOAM;
	}
	// Sharp glints that wink in it, and a thin bright line at its edge, where the water has just left.
	vec2 spot = floor(p * 0.5);
	if (hash(spot) > 0.99) {
		sand = mix(sand, vec4(1.0, 1.0, 0.94, 0.95), smoothstep(0.3, 1.0, sin(clock * 2.5 + 6.28 * hash(spot + 31.0))));
	}
	float edge = end - p.x;
	sand = edge > 1.0 && edge < 2.6 ? vec4(1.0, 0.99, 0.93, 0.85) : sand;
	COLOR = vec4(sand.rgb, sand.a * wet);
}
