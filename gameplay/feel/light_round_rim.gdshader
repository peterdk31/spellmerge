// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_add, unshaded;

// A body's rim of light (light_round.gd, a prototype): the opaque pixels of a sprite with nothing beside them
// toward the light, an art pixel wide, a fainter one behind it. Whole texels: as crisp as the art.

uniform vec2 way = vec2(0.0);
uniform vec2 moon_way = vec2(0.0);
uniform vec4 lit = vec4(0.0);
uniform vec4 moon = vec4(0.0);

float edge(sampler2D art, vec2 uv, vec2 texel, vec2 to) {
	float first = 1.0 - step(0.5, texture(art, uv + round(to * 2.0) * texel).a);
	float second = 1.0 - step(0.5, texture(art, uv + round(to * 4.0) * texel).a);
	return max(first, second * 0.42);
}

void fragment() {
	vec4 art = texture(TEXTURE, UV);
	if (art.a < 0.5) {
		discard;
	}
	vec3 rim = vec3(0.0);
	if (lit.a > 0.01) {
		rim += lit.rgb * lit.a * edge(TEXTURE, UV, TEXTURE_PIXEL_SIZE, way);
	}
	if (moon.a > 0.01) {
		rim += moon.rgb * moon.a * edge(TEXTURE, UV, TEXTURE_PIXEL_SIZE, moon_way) * max(1.0 - 0.6 * lit.a, 0.0);
	}
	// The outline is dark: half what is lit is the art's own colour, so a leaf stays green.
	COLOR = vec4(rim * (0.7 + 1.0 * art.rgb), 1.0);
}
