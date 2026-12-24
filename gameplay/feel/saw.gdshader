// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// A disc's layers are laid over what is below it as one premultiplied colour.
render_mode blend_premul_alpha;

// The saw discs (gameplay/feel/saw_looks.gd, the Saw Disc card): every disc one row of one batch, a
// square round it `2 * (size + pad)` world pixels wide, drawn as its layers were drawn one after
// another, each over the last: its teeth in outline (each tip a pixel further), its outline, its
// teeth in its colour, its steel face, the groove ring, its hub's outline and its hub, and the
// white-hot glint. A tooth is a raked triangle; the point is turned into the sector of the tooth
// nearest it, so it is tested against that one tooth alone. Edges are crisp, as the shapes were
// drawn without antialiasing: a pixel is in a shape where its middle is.
//
// A row: COLOR its colour (rgb) and its strength (a), INSTANCE_CUSTOM.x its size (world pixels),
// .y how far it has turned (0 to 1 of a turn), .z how many times its spell grew it (its teeth as
// many times as long, and its square's pad: `SawView.grown`).

#include "res://core/projectiles/prop_tops.gdshaderinc"

uniform float pad = 4.5;
uniform float teeth = 8.0;
uniform float tooth = 2.5;
uniform float rake = 0.3;
uniform float groove = 0.6;
uniform float hub = 0.32;
uniform vec3 outline = vec3(0.0);
uniform vec3 face = vec3(0.5);
uniform vec3 shadow = vec3(0.3);
uniform vec3 white_hot = vec3(1.0);

varying vec4 tint;
varying vec3 extra;

void vertex() {
	tint = COLOR;
	extra = INSTANCE_CUSTOM.xyz;
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

// Whether the pixel's middle is in a shape whose signed distance from it (world pixels, inside
// positive) is `inside` (1) or not (0).
float cover(float inside) {
	return step(0.0, inside);
}

// The signed distance of `q` from the edge `a` to `b` of a triangle wound `s` (inside positive).
float edge(vec2 q, vec2 a, vec2 b, float s) {
	vec2 e = b - a;
	vec2 d = q - a;
	return s * (e.x * d.y - e.y * d.x) / max(length(e), 0.0001);
}

// The signed distance of `q` (the tooth's own frame: its middle along +x) from a tooth on a rim
// `size` round, its tip `reach` past it.
float tooth_at(vec2 q, float size, float reach) {
	float half_a = 3.14159265359 / teeth;
	vec2 a = vec2(cos(-half_a), sin(-half_a)) * (size - 0.5);
	vec2 b = vec2(cos(rake), sin(rake)) * (size + reach);
	vec2 c = vec2(cos(half_a), sin(half_a)) * (size - 0.5);
	vec2 ab = b - a;
	vec2 ac = c - a;
	float s = sign(ab.x * ac.y - ab.y * ac.x);
	return min(min(edge(q, a, b, s), edge(q, b, c, s)), edge(q, c, a, s));
}

void fragment() {
	float size = extra.x;
	float big = extra.z;
	float side = 2.0 * (size + pad * big);
	// World pixels from the disc's middle, y down as the world's.
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y) * side;
	float strength = tint.a;
	float r = length(p);
	// Into the nearest tooth's own frame.
	float sector = 6.28318530718 / teeth;
	float angle = atan(p.y, p.x) - extra.y * 6.28318530718;
	float turned = angle - round(angle / sector) * sector;
	vec2 q = vec2(cos(turned), sin(turned)) * r;
	// Each layer over the ones before it, premultiplied.
	float a = strength * cover(tooth_at(q, size, tooth * big + 1.0));
	vec3 c = outline * a;
	float k = strength * cover(size + 0.5 - r);
	c = outline * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(tooth_at(q, size, tooth * big));
	c = tint.rgb * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(size - 0.5 - r);
	c = face * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(0.5 - abs(r - size * groove));
	c = shadow * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(size * hub + 0.5 - r);
	c = outline * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(size * hub - r);
	c = tint.rgb * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	k = strength * cover(1.0 - length(p + vec2(0.5) * size * 0.4));
	c = white_hot * k + c * (1.0 - k);
	a = k + a * (1.0 - k);
	COLOR = vec4(c, a);
	COLOR *= tops_shown();
}
