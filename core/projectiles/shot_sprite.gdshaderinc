// SPDX-License-Identifier: GPL-3.0-or-later
// A sprite in the shots' style: `shot_sprite.gdshader`'s and the stand-ins' ghost batch's
// (`staff_ghost.gdshader`) one drawing, so a copy looks the same wherever it is drawn. A neutral
// bone sprite whose Spark-coloured (warm) pixels take a core colour, that can fall apart pixel by
// pixel and glow round its own pixels. Included after `shot_palette.gdshaderinc`. A fragment:
//
//	vec4 t = texture(TEXTURE, UV);
//	vec4 pixel = shot_sprite_pixel(t, floor(UV / TEXTURE_PIXEL_SIZE), ...);
//	COLOR = pixel.a < 0.5 && glow > 0.0 ? shot_sprite_glow(SHOT_SPRITE_NEAR(TEXTURE, UV, TEXTURE_PIXEL_SIZE), ...) : pixel;
//
// (the sprite's texture is the stage's TEXTURE, which a function cannot be handed, so its glow's
// reads are a macro).

// How much of the sprite is near the pixel at `UV` of `TEX` (its texels `TEXEL` big): 2 and 4
// pixels away in eight directions.
#define SHOT_SPRITE_NEAR_AT(TEX, UV, D) (texture(TEX, UV + (D) * 2.0).a * 0.09 + texture(TEX, UV + (D) * 4.0).a * 0.035)
#define SHOT_SPRITE_NEAR(TEX, UV, TEXEL) (SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(0.0 * 0.7854), sin(0.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(1.0 * 0.7854), sin(1.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(2.0 * 0.7854), sin(2.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(3.0 * 0.7854), sin(3.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(4.0 * 0.7854), sin(4.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(5.0 * 0.7854), sin(5.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(6.0 * 0.7854), sin(6.0 * 0.7854)) * (TEXEL)) + SHOT_SPRITE_NEAR_AT(TEX, UV, vec2(cos(7.0 * 0.7854), sin(7.0 * 0.7854)) * (TEXEL)))

// The sprite's own pixel `t` (at texel `s_px`), tinted and faded by `s_body`: with `s_warm`, its warm
// pixels take `s_core`; `s_dissolve` of the way fallen apart (0 whole, 1 gone), its pixels turning
// `s_dissolve_color`. Its colour, premultiplied (opaque where the sprite is).
vec4 shot_sprite_pixel(vec4 t, vec2 s_px, vec4 s_body, bool s_warm, vec3 s_core, float s_dissolve, vec3 s_dissolve_color) {
	vec3 rgb = t.rgb * s_body.rgb;
	float warm = s_warm ? smoothstep(0.1, 0.25, t.r - t.b) : 0.0;
	float lum = dot(t.rgb, vec3(0.3, 0.59, 0.11));
	float shade = clamp((lum - 0.5) / 0.45, 0.0, 1.0);
	vec3 lit = mix(s_core * 0.55, mix(s_core, vec3(1.0), 0.55), shade);
	float alpha = t.a * s_body.a;
	vec3 shown = mix(rgb, lit, warm);
	if (s_dissolve > 0.0) {
		if (t.a > 0.5 && hash_seeded(s_px.x, s_px.y, 81.0, 0.0) < s_dissolve * 1.2 - 0.1) {
			alpha = 0.0;
		} else if (t.a > 0.5) {
			shown = mix(shown, s_dissolve_color, min(s_dissolve * 3.0, 1.0));
			alpha = 1.0;
		}
	}
	// Premultiplied, as the blend mode wants.
	return vec4(shown * alpha, alpha);
}

// The glow round the sprite's pixels where it has none (`near`: SHOT_SPRITE_NEAR), as bright as
// `s_glow` times `s_strength`, in `s_glow_color` when that has alpha above 0, else the dissolve's
// colour (fallen apart) or the body's: light added.
vec4 shot_sprite_glow(float near, vec4 s_body, float s_dissolve, vec3 s_dissolve_color, float s_glow, vec4 s_glow_color, float s_strength) {
	vec3 hue = s_glow_color.a > 0.0 ? s_glow_color.rgb : (s_dissolve > 0.0 ? s_dissolve_color : s_body.rgb);
	return vec4(hue * near * s_glow * (1.0 - s_dissolve) * s_strength, 0.0);
}
