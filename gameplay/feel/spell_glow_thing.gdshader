// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_add, unshaded;

// A spell's light on a thing that stands (spell_glow.gd, a prototype): the lights summed at each corner of its
// sprite, none on the main thread. A light before it (nearer the picture's foot) lights its face, the side toward
// the light most; one behind it only its edge. Built for good this is part of the bodies' own shader.

#include "res://gameplay/feel/spell_glow.gdshaderinc"

uniform int count = 0;
uniform float strength = 1.0;
uniform float dark = 0.6;
// Where the thing stands on the floor (world y).
uniform float foot = 0.0;

varying vec3 face;
varying vec3 edge;
varying vec2 pull;
varying vec2 at_world;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	at_world = at;
	float stands = foot;
	face = vec3(0.0);
	edge = vec3(0.0);
	pull = vec2(0.0);
	for (int k = 0; k < count; k++) {
		vec4 l1 = texelFetch(lights, ivec2(1, k), 0);
		vec4 l0 = texelFetch(lights, ivec2(0, k), 0);
		vec4 l2 = texelFetch(lights, ivec2(2, k), 0);
		vec4 l3 = texelFetch(lights, ivec2(3, k), 0);
		float reach = l2.x * 1.9;
		float side = l0.x - at.x;
		float depth = l0.y - stands;
		float over = (l0.y - l3.w) - at.y - depth;
		float far = length(vec3(side, depth * 1.25, over * 0.7));
		float fall = max(1.0 - far / reach, 0.0);
		fall *= fall;
		float power = l1.a * fall * glow_beat(l2.y, l2.z);
		if (power <= 0.0) {
			continue;
		}
		vec3 tint = l1.rgb;
		if (way == 3 && l2.y >= 2.0) {
			tint = mix(tint, vec3(0.85, 0.96, 1.0), 0.35);
		}
		float before = smoothstep(-9.0, 13.0, depth);
		face += tint * power * before;
		edge += tint * power * mix(0.8, 1.0, before);
		// Toward the light as the picture shows it: its side, and over or under it.
		pull += normalize(vec2(side, depth * 0.55 + over * 0.45) + vec2(0.001)) * power;
	}
}

float art_at(sampler2D art, vec2 uv) {
	return textureLod(art, uv, 0.0).a;
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float most = max(edge.r, max(edge.g, edge.b));
	if (art.a < 0.5 || most < 0.004) {
		discard;
	}
	// A step of one art pixel toward the light, in the sprite's own texels, its flips and turns with it.
	vec2 wx = vec2(dFdx(at_world.x), dFdy(at_world.x));
	vec2 wy = vec2(dFdx(at_world.y), dFdy(at_world.y));
	float det = wx.x * wy.y - wx.y * wy.x;
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec2 d = normalize(pull + vec2(0.0001));
	vec2 toward = (ux * (d.x * wy.y - d.y * wx.y) + uy * (d.y * wx.x - d.x * wy.x)) / (abs(det) > 1.0e-6 ? det : 1.0) * 0.5;
	// How near the side that faces the light: open air one, three, six and ten art pixels on.
	float rim = 1.0 - step(0.5, art_at(TEXTURE, UV + toward * 2.0));
	float side = (1.0 - step(0.5, art_at(TEXTURE, UV + toward * 4.0))) * 0.4 + (1.0 - step(0.5, art_at(TEXTURE, UV + toward * 8.0))) * 0.3 + (1.0 - step(0.5, art_at(TEXTURE, UV + toward * 14.0))) * 0.3;
	// Its own drawing as a height: folds, letters and bark catch it on the side that faces it.
	vec3 grey = vec3(0.35, 0.5, 0.15);
	float here = dot(art.rgb, grey);
	vec4 next = textureLod(TEXTURE, UV + toward * 1.5, 0.0);
	float facing = clamp((here - dot(next.rgb, grey) * step(0.5, next.a)) / (here + 0.08), 0.0, 1.0);
	float crisp = way == 3 ? 1.0 : 0.8;
	vec3 lit = face * (0.14 + 0.8 * side + 0.8 * facing) * (art.rgb * 1.7 + 0.04);
	lit += edge * (rim * crisp + side * 0.3) * (art.rgb * 1.1 + 0.28);
	lit *= strength / max(dark, 0.22);
	COLOR = vec4(lit / (1.0 + 0.9 * max(lit.r, max(lit.g, lit.b))), 1.0);
}
