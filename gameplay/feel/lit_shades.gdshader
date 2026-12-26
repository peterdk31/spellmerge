shader_type canvas_item;
render_mode blend_mix, unshaded;
// The long shades of the rooms that name a low light (gameplay/feel/lit_shades.gd): a quad a shade, all in one
// draw call. Each is worked out from its row of `rows` (lit_shades.gd, "A row"): a ground box's from the two lines
// from the light past its sides, a thing's own shape from its picture laid over from its foot.
//
// Never darker where two lie over each other: a quad knows the shades that may meet it (its row's list, itself
// among them, in order), and draws a pixel only where its own is the darkest there, the first of equals. Every
// quad works a pixel out from the same numbers in the same order, so they agree which one that is.

uniform sampler2D rows : filter_nearest, repeat_disable;
uniform sampler2D pictures : filter_nearest, repeat_disable;
uniform sampler2D floors : filter_linear, repeat_disable;

// The texel of a row where its list begins, and an art pixel's side (world px).
const int LIST = 7;
const float ART = 0.5;
const float CELL = 8.0;

varying vec2 place;
varying float row_at;

void vertex() {
	place = VERTEX;
	row_at = UV.x;
}

// How dark the shade of `row` is at `at` (0: it does not lie there).
float dark_at(int row, vec2 at) {
	vec4 one = texelFetch(rows, ivec2(0, row), 0);
	vec4 two = texelFetch(rows, ivec2(1, row), 0);
	vec4 three = texelFetch(rows, ivec2(2, row), 0);
	vec4 four = texelFetch(rows, ivec2(3, row), 0);
	float along = 0.0;
	float lies = 0.0;
	if (four.z < 0.5) {
		// A box: `one` its two sides' corners, `two` the ways in from each side, `three` the light and the length.
		vec2 ray = at - three.xy;
		vec2 across = one.zw - one.xy;
		vec2 out_of = vec2(-across.y, across.x);
		float past = dot(out_of, ray) / dot(out_of, one.xy - three.xy);
		float gone = length(ray) * (1.0 - 1.0 / max(past, 1.0));
		float in_by = min(dot(two.xy, at - one.xy), dot(two.zw, at - one.zw));
		along = gone / three.z;
		lies = past >= 1.0 && in_by > 0.0 && along < 1.0 ? min(in_by / max(three.w * gone, 0.001), 1.0) : 0.0;
	} else {
		// A shape: `one` its foot and the way it falls, `two` its picture's place on the page, `three` its left
		// side from the foot, its width, its length and how far its light is.
		vec2 from = at - one.xy;
		float down = dot(from, one.zw);
		vec2 side = one.w > 0.0 ? vec2(one.w, -one.z) : vec2(-one.w, one.z);
		float over = (dot(from, side) / max(1.0 + down / three.w, 0.01) - three.x) / three.y;
		along = down / three.z;
		if (along >= 0.0 && along < 1.0 && over >= 0.0 && over < 1.0) {
			ivec2 texel = ivec2(two.xy + min(floor(vec2(over, 1.0 - along) * two.zw), two.zw - 1.0));
			lies = texelFetch(pictures, texel, 0).a >= 0.5 ? 1.0 : 0.0;
		}
	}
	return lies * four.x * (1.0 - four.y * clamp(along, 0.0, 1.0));
}

void fragment() {
	int row = int(row_at);
	vec2 at = (floor(place / ART) + 0.5) * ART;
	int count = int(texelFetch(rows, ivec2(3, row), 0).w);
	float darkest = 0.0;
	int whose = -1;
	for (int i = 0; i < count; i++) {
		int other = int(texelFetch(rows, ivec2(LIST + i / 4, row), 0)[i % 4]);
		float dark = dark_at(other, at);
		if (dark > darkest) {
			darkest = dark;
			whose = other;
		}
	}
	vec4 colour = texelFetch(rows, ivec2(4, row), 0);
	// The floor under it: none past its edge nor over a pit, let out over the half cell before them.
	vec4 floor_box = texelFetch(rows, ivec2(5, row), 0);
	vec2 cells = texelFetch(rows, ivec2(6, row), 0).xy;
	float ground = 1.0;
	if (cells.x > 0.0) {
		vec2 cell = clamp((at - floor_box.xy) / CELL, vec2(-0.5), cells + 0.5);
		ground = clamp(textureLod(floors, (floor_box.zw + cell) / vec2(textureSize(floors, 0)), 0.0).r * 2.0 - 1.0, 0.0, 1.0);
	}
	COLOR = whose == row ? vec4(colour.rgb, colour.a * darkest * ground) : vec4(0.0);
}
