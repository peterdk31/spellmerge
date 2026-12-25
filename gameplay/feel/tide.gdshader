// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// A wave running in over a shore (gameplay/feel/tides.gd; BJ1). The sprite's x is how far in from the
// sea's edge, its y the way along the shore, both in world pixels; its texture has a texel a lane: how
// far that lane runs. Worked out on the art's own pixels (two a world pixel, docs/STYLE.md).

uniform float clock = 0.0;
uniform float warn = 2.0;
uniform float speed = 260.0;
uniform float depth = 48.0;
// When the wave is past its farthest lane, and how long its last water takes to go.
uniform float past = 4.0;
uniform float leave = 1.4;
uniform vec2 area = vec2(256.0, 256.0);
uniform vec4 deep : source_color = vec4(0.06, 0.29, 0.27, 1.0);
uniform vec4 water : source_color = vec4(0.12, 0.61, 0.55, 1.0);
uniform vec4 light : source_color = vec4(0.44, 0.86, 0.75, 1.0);
uniform vec4 foam : source_color = vec4(0.96, 0.95, 0.92, 1.0);
// The warning's line and the wave's crest alone, drawn over the room's dark so they are read in any light.
uniform bool glow_only = false;

const float DETAIL = 2.0;
// The share of the warning the foam takes to run up, and its line's width.
const float RUN_UP = 0.55;
const float LINE = 4.5;
// The wave's crest, and how far behind the wave the thin water it leaves reaches.
const float CREST = 11.0;
const float TRAIL = 150.0;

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
	float reach = textureLod(TEXTURE, vec2(p.y / area.y, 0.5), 0.0).r;
	// The line's own small scallops, in short of the reach: the foam never shows more than the wave takes.
	float scallop = 5.0 * noise(vec2(p.y * 0.09, 3.0)) + 3.0 * noise(vec2(p.y * 0.31, 9.0));
	float end = reach - scallop;
	float up = clamp(clock / (warn * RUN_UP), 0.0, 1.0);
	float edge = end * (1.0 - (1.0 - up) * (1.0 - up));
	float front = (clock - warn) * speed;
	float lace = noise(vec2(p.x * 0.16 - clock * 0.8, p.y * 0.13)) * 0.65 + noise(p * 0.41) * 0.35;
	// How much of all of it is left once the wave is past.
	float left = 1.0 - clamp((clock - past) / leave, 0.0, 1.0);
	vec4 colour = vec4(0.0);
	float shine = 0.0;

	// The line's own dark rim, ahead of it.
	if (p.x >= edge && p.x < edge + 2.5 && up > 0.0 && front < 0.0) {
		colour = vec4(deep.rgb * 0.5, 0.7);
	}
	// The foam's sheet: thin water behind its line, laced, thicker toward the line.
	if (p.x < edge) {
		float back = edge - p.x;
		float sheet = 0.16 + 0.2 * exp(-back / 26.0);
		colour = vec4(light.rgb, sheet);
		float holes = step(0.62, lace) * exp(-back / 60.0);
		colour = mix(colour, vec4(foam.rgb, 0.75), holes);
		float line = 1.0 - smoothstep(LINE - 1.0, LINE + 1.0, back);
		float breath = 0.85 + 0.15 * sin(clock * 6.0);
		colour = mix(colour, vec4(foam.rgb, 1.0), line * breath);
		shine = line * breath;
	}

	// The wave: a crest of foam at its front, deep water behind it, thinning out.
	if (front > 0.0 && p.x < end) {
		float ragged = front + 9.0 * noise(vec2(p.y * 0.05, clock * 2.0)) - 4.5;
		float behind = ragged - p.x;
		if (behind >= 0.0) {
			// Past the wave itself its water is a sheet, less of it the longer it has lain.
			float body = 1.0 - smoothstep(depth * 0.75, depth * 1.25, behind);
			// As full as the wave until the soaked floor's own water has grown under it, so no edge shows.
			float thin = 0.86 * (1.0 - smoothstep(depth * 1.6, depth + TRAIL, behind));
			vec3 shade = mix(water.rgb, deep.rgb, step(0.52, lace) * 0.7);
			shade = mix(shade, light.rgb, step(0.7, noise(vec2(p.x * 0.3 - clock * 5.0, p.y * 0.08))) * 0.6);
			vec4 wave = vec4(mix(water.rgb, shade, body), max(0.86 * body, thin));
			float streak = step(0.6, lace) * (1.0 - body) * (1.0 - smoothstep(depth, depth + TRAIL * 0.7, behind));
			wave = mix(wave, vec4(foam.rgb, 0.6), streak);
			float crest = 1.0 - smoothstep(CREST - 4.0, CREST + 4.0, behind + 6.0 * (lace - 0.5));
			wave = mix(wave, vec4(foam.rgb, 1.0), crest);
			colour = wave;
			shine = crest;
		}
	}
	if (glow_only) {
		colour = vec4(foam.rgb, shine * 0.85);
	}
	colour.a *= left;
	COLOR = colour;
}
