// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// The light of a wisp is added over what is below it as one premultiplied colour.
render_mode blend_premul_alpha;

// The wisps (gameplay/feel/wisp_looks.gd, the Wisp Swarm card): every wisp one row of one batch, a
// square `quad` world pixels wide round it, drawn as its four discs were drawn one after another,
// each over the last: its glow and its halo (an effect's softness, docs/STYLE.md, "Smooth") in its
// colour, its white-hot body, and its spark circling it. Each disc's edge is smoothed over one
// pixel of the screen, as an antialiased circle's.
//
// A row: COLOR its colour (rgb) and its light (a: its strength times its flicker),
// INSTANCE_CUSTOM.x how far it has swelled (0 to 1, its fade out), .y its spark's turn (0 to 1).

#include "res://core/projectiles/prop_tops.gdshaderinc"

uniform float quad = 18.0;
uniform vec3 white_hot = vec3(1.0);
uniform float glow = 5.0;
uniform float glow_alpha = 0.22;
uniform float halo = 2.6;
uniform float halo_alpha = 0.55;
uniform float body = 1.3;
uniform float swell = 0.6;
uniform float spark_ring = 3.2;
uniform float spark = 0.6;
uniform float spark_alpha = 0.8;

varying vec4 tint;
varying vec2 extra;

void vertex() {
	tint = COLOR;
	extra = INSTANCE_CUSTOM.xy;
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

// How much of a disc of `radius` round the middle covers the pixel at `p` (0 to 1).
float disc(vec2 p, float radius) {
	float d = length(p);
	float w = max(fwidth(d), 0.0001);
	return clamp((radius - d) / w + 0.5, 0.0, 1.0);
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * quad;
	float power = tint.a;
	float size = 1.0 + swell * extra.x;
	float turn = extra.y * 6.28318530718;
	vec2 spark_at = vec2(cos(turn), sin(turn)) * spark_ring * size;
	// Each disc over the ones before it, premultiplied.
	float a = glow_alpha * power * disc(p, glow * size);
	vec3 c = tint.rgb * a;
	float k = halo_alpha * power * disc(p, halo * size);
	c = tint.rgb * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = power * disc(p, body);
	c = white_hot * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = spark_alpha * power * disc(p - spark_at, spark);
	c = tint.rgb * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	COLOR = vec4(c, a);
	COLOR *= tops_shown();
}
