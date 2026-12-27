shader_type canvas_item;
render_mode unshaded;
// What a heavy blow of his leaves in the floor (gameplay/actor/strike_scar.gd): a crater, wide jagged cracks out of it,
// hot at first and then dark with a lit lip, and the thick ring of its shock running out.
uniform vec4 gold : source_color = vec4(1.0, 0.78, 0.30, 1.0);
uniform vec4 hot : source_color = vec4(1.0, 0.97, 0.82, 1.0);
uniform vec4 deep : source_color = vec4(0.05, 0.035, 0.08, 1.0);
uniform vec4 lip : source_color = vec4(0.50, 0.34, 0.32, 1.0);
// The square's side, how far the cracks reach and the ring runs (px), and the way the first crack goes (radians).
uniform float size = 200.0;
uniform float wide = 90.0;
uniform float ring_to = 82.0;
uniform float turn = 0.0;
// Seconds since the blow, how far the cracks stand open (0 to 1), how far the ring has run (0 to 1).
uniform float age = 0.0;
uniform float open = 1.0;
uniform float ran = 0.0;
// Where there is floor in the square.
uniform sampler2D floor_here : filter_nearest, repeat_disable;
const int CRACKS = 8;

float roll(float n) { return fract(sin(n * 12.9898 + turn * 7.1) * 43758.5453); }

// How far inside a crack `p` is (px, below 0: outside).
float crack(vec2 p) {
	float best = -99.0;
	for (int i = 0; i < CRACKS; i++) {
		float n = float(i);
		float way = turn + (n + 0.6 * roll(n)) / float(CRACKS) * TAU;
		vec2 u = vec2(cos(way), sin(way));
		float along = dot(p, u);
		float reach = wide * mix(0.62, 1.0, roll(n + 20.0));
		if (along > 0.0 && along < reach) {
			// Jagged across itself, at knots of its own.
			float knot = along / 11.0;
			float a = roll(floor(knot) + n * 31.0) - 0.5;
			float b = roll(floor(knot) + 1.0 + n * 31.0) - 0.5;
			float bend = mix(a, b, fract(knot)) * 13.0 * smoothstep(0.0, 20.0, along);
			float across = dot(p, vec2(-u.y, u.x)) - bend;
			float half_wide = 5.5 * (1.0 - along / reach) + 0.6;
			best = max(best, half_wide * open - abs(across));
			// A branch off it, half as wide.
			float from = reach * 0.42;
			float side = roll(n + 50.0) < 0.5 ? -1.0 : 1.0;
			float more = along - from;
			if (more > 0.0) { best = max(best, (2.6 * (1.0 - more / (reach - from)) + 0.4) * open - abs(across - side * more * 0.75)); }
		}
	}
	return best;
}

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	float r = length(p);
	float ragged = 15.0 + 5.0 * (roll(floor((atan(p.y, p.x) + PI) * 2.6)) - 0.5);
	float inside = max(crack(p), (ragged * open - r) * 0.8);
	float heat = 1.0 - smoothstep(0.12, 1.3, age);
	vec4 colour = vec4(0.0);
	if (inside > 0.0 && open > 0.0) {
		colour = deep;
		colour.rgb = mix(colour.rgb, gold.rgb, heat * smoothstep(0.0, 3.0, inside));
		colour.rgb = mix(colour.rgb, hot.rgb, heat * heat * smoothstep(1.5, 5.0, inside));
	} else if (inside > -1.0 && open > 0.3) {
		// Its lit lip.
		colour = vec4(mix(lip.rgb, gold.rgb, heat), 0.9);
	} else {
		// The heat round it.
		colour = vec4(gold.rgb, 0.30 * heat * smoothstep(-9.0, 0.0, inside));
	}
	if (ran < 1.0) {
		float at = ring_to * (1.0 - (1.0 - ran) * (1.0 - ran));
		float thick = mix(13.0, 5.0, ran);
		float band = r - at + thick;
		float there = 1.0 - smoothstep(0.75, 1.0, ran);
		if (band > 0.0 && band < thick) {
			colour = mix(colour, vec4(band > thick - 2.5 ? hot.rgb : gold.rgb, 1.0), there * mix(0.35, 1.0, band / thick));
		}
	}
	COLOR = texture(floor_here, UV).r > 0.0 ? colour : vec4(0.0);
}
