// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// The sand a wave has run over (gameplay/feel/tides.gd): dark and gleaming, under what is left of the
// water, drying from the wave's farthest line back to the sea. The sprite's place, size and texture are
// the wave's (tide.gdshader): x in from the sea's edge, y along the shore, a texel a lane.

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
	float wet = (1.0 - smoothstep(0.76, 0.96, dried)) * smoothstep(0.0, 24.0, front - p.x) * smoothstep(0.0, 1.5, end - p.x);
	// The sky in it: thin streaks along the shore that slide as it drains.
	float streak = noise(vec2(p.x * 0.3 + clock * 0.4, p.y * 0.05)) * 0.65 + noise(vec2(p.x * 0.7, p.y * 0.13 + clock * 0.25)) * 0.35;
	vec4 sand = mix(WET, GLEAM, smoothstep(0.7, 0.76, streak));
	// Sharp glints that wink in it, and a thin bright line at its edge, where the water has just left.
	vec2 spot = floor(p * 0.5);
	float glint = step(0.99, hash(spot)) * smoothstep(0.3, 1.0, sin(clock * 2.5 + 6.28 * hash(spot + 31.0)));
	sand = mix(sand, vec4(1.0, 1.0, 0.94, 0.95), glint);
	float edge = end - p.x;
	sand = edge > 1.0 && edge < 2.6 ? vec4(1.0, 0.99, 0.93, 0.85) : sand;
	COLOR = vec4(sand.rgb, sand.a * wet);
}
