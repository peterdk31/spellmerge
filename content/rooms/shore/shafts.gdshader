// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_add;

// Light that comes in between leaves (a prototype of the shore's look round, tools/shore_look.py): slanting blades with
// soft sides, wide and thin, that fade out along their way and drift as the crowns above them move. No ends to see.

uniform vec2 room = vec2(800.0, 512.0);
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.6, 1.0);
uniform float strength = 0.25;
// How far a blade leans: across for every pixel down.
uniform float slant = 0.5;
uniform float wide = 34.0;
// Round where they fall, and how far out from there there are any (world pixels).
uniform vec2 middle = vec2(400.0, 264.0);
uniform float reach = 250.0;

varying vec2 at;

float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float noise(float x) {
	float i = floor(x);
	float f = x - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(hash(i), hash(i + 1.0), f);
}

void fragment() {
	vec2 p = floor(UV * room * 2.0) * 0.5;
	float across = p.x + p.y * slant;
	float blade = noise(across / wide + 0.05 * TIME) * 0.65 + noise(across / (wide * 0.31) - 0.07 * TIME + 40.0) * 0.35;
	blade = smoothstep(0.52, 0.80, blade);
	vec2 off = (p - middle) / vec2(reach, reach * 0.8);
	float near = 1.0 - smoothstep(0.25, 1.0, length(off));
	float along = 1.0 - smoothstep(-0.2, 1.1, off.y + 0.25);
	COLOR = vec4(tint.rgb * blade * near * (0.35 + 0.65 * along) * strength, 1.0);
}
