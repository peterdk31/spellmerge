// SPDX-License-Identifier: GPL-3.0-or-later
// The spells' light on a body's or a prop's own sprite (lit_body.gdshader), for every shader such a sprite is drawn
// with: `LIT_BODY_VERTEX(its body's number)` in vertex(), `LIT_BODY(how much a creature)` in fragment() once COLOR is the sprite's, before
// anything that takes its colour away. The rooms' long shades lie on it too (body_shade.gdshaderinc): a creature's
// part asks from the ground its body stands on, a prop's (`LIT_BODY_VERTEX(-1)`) from its own quad's lowest corner. Macros, for a function cannot be handed TEXTURE.
#ifndef LIT_BODY_INC
#define LIT_BODY_INC

#include "res://gameplay/feel/spell_glow.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"

const vec3 GREY = vec3(0.35, 0.5, 0.15);
// How high a spell flies (SpellGlow.HEIGHT), and how far above that its light still reaches.
const float FLIES = 12.0;
const float REACHES_UP = 84.0;
const float STRENGTH = 3.4;
const float LEANS = 0.75;

varying flat vec4 glow_view;

// How a picture on a shared page is lit, by where its region begins: 0 a thing, 1 a creature, 2 its own colours
// (core/base/texture_page.gd, `Lit` and MARK; a frame that begins elsewhere in a texel is a thing's).
const float MARK = 512.0;
float page_lit(vec4 part, vec2 texel) {
	float told = floor(fract(part.x / texel.x + 0.5 / MARK) * MARK);
	return told < 2.5 ? told : 0.0;
}

#define LIT_BODY_VERTEX(number) { \
	BODY_SHADE_VERTEX(number) \
	glow_view = glow_view_of(CANVAS_MATRIX, SCREEN_MATRIX); \
}

// 1 where `uv` lies in the sprite's own part of its page (its size below 0 where it is flipped), 0 past it (open air).
float within(vec2 uv, vec4 part) {
	vec2 inside = step(part.xy, uv) * step(uv, part.xy + abs(part.zw));
	return inside.x * inside.y;
}

// The sprite at `uv`. A macro: a function cannot be handed TEXTURE.
#define ART_AT(uv) (textureLod(TEXTURE, uv, 0.0) * within(uv, REGION_RECT))

#define LIT_BODY(body) { \
	vec3 bare = COLOR.rgb; \
	vec3 left = vec3(1.0); \
	if (glow_view.w > 0.5 || room_shade_on > 1.0) { \
		vec2 at_world = shade_world; \
		vec2 wx = vec2(dFdx(at_world.x), dFdy(at_world.x)); \
		vec2 wy = vec2(dFdx(at_world.y), dFdy(at_world.y)); \
		vec2 ux = dFdx(UV); \
		vec2 uy = dFdy(UV); \
		/* How the world's y falls along the page, and so the quad's lowest corner: where the sprite stands. */ \
		float turn = ux.x * uy.y - uy.x * ux.y; \
		vec2 falls = vec2(wy.x * uy.y - wy.y * ux.y, wy.y * ux.x - wy.x * uy.x) / (abs(turn) > 1.0e-14 ? turn : 1.0); \
		vec2 low = REGION_RECT.xy + step(vec2(0.0), falls) * abs(REGION_RECT.zw); \
		float foot = at_world.y + dot(falls, low - UV); \
		/* (A thing on a shared page stands where it is drawn, whatever body its vertices found.) */ \
		vec3 stands = body > 0.5 ? shade_stands : vec3(0.0); \
		left = body_shade_left(at_world, stands.z > 0.5 ? stands.y : foot, int(stands.z + 0.5)); \
		/* The floor a pixel is lit from: at its foot, and the higher up it is, the farther behind. */ \
		float up = foot - at_world.y; \
		vec2 cell = glow_cell(glow_view, vec2(at_world.x, foot - max(up, 0.0) * LEANS)); \
		if (COLOR.a > 0.3 && glow_inside(glow_view, cell)) { \
			vec4 light = glow_light(glow_view, cell); \
			float high = clamp(1.0 - max(up - FLIES, 0.0) / REACHES_UP, 0.0, 1.0); \
			float amount = max(light.r, max(light.g, light.b)) * high; \
			if (amount > GLOW_LEAST) { \
				vec4 way = glow_way(glow_view, cell); \
				/* What stands up catches more of a faint light than the floor does. */ \
				vec3 tint = light.rgb * GLOW_UNBEND * high / (0.4 + amount); \
				tint = mix(tint, vec3(dot(tint, vec3(0.34))), body * 0.35) * mix(1.45, 0.6, body); \
				/* Toward the light as the picture shows it: its side, and over or under it. */ \
				vec2 pull = vec2(way.x, way.y * 0.55 + clamp((up - FLIES) / 60.0, -0.2, 1.0) * 0.45); \
				vec2 d = pull / max(length(pull), 0.05); \
				/* Half a world pixel (an art pixel) that way, in the sprite's own texels, its flips and turns with it. */ \
				float det = wx.x * wy.y - wx.y * wy.x; \
				vec2 toward = (ux * (d.x * wy.y - d.y * wx.y) + uy * (d.y * wx.x - d.x * wy.x)) / (abs(det) > 1.0e-9 ? det : 1.0) * 0.5; \
				vec4 next = ART_AT(UV + toward * 1.6); \
				float deep = ART_AT(UV + toward * 7.0).a; \
				float rim = 1.0 - step(0.5, next.a); \
				float side = 1.0 - step(0.5, deep); \
				vec3 art = COLOR.rgb; \
				float here = dot(art, GREY); \
				float facing = clamp((here - dot(next.rgb, GREY) * step(0.5, next.a)) / (here + 0.08), 0.0, 1.0) * (1.0 - rim); \
				float before = smoothstep(-0.45, 0.6, way.y - max(up, 0.0) * LEANS / 70.0); \
				float edge = mix(0.8, 1.0, before); \
				float faced = mix(1.0, 0.45, light.a); \
				vec3 lit = tint * before * (0.14 * faced + 0.8 * side * faced + 0.8 * facing) * (art * 1.8 + 0.09); \
				lit += tint * edge * (rim * 1.8 + side * 0.3) * (art * 1.1 + 0.28); \
				/* Eyes, runes and lamps keep their own colour. */ \
				lit *= 1.0 - 0.9 * smoothstep(0.55, 0.85, max(art.r, max(art.g, art.b))); \
				lit *= way.w * STRENGTH; \
				COLOR.rgb += lit / (1.0 + 0.9 * max(lit.r, max(lit.g, lit.b))); \
			} \
		} \
	} \
	/* The shade falls on what it is; a spell's light on it goes into the shade. */ \
	COLOR.rgb = bare * left + (COLOR.rgb - bare); \
}

#endif
