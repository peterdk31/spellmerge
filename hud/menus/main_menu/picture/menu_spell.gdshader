shader_type canvas_item;
render_mode blend_premul_alpha;
// The merged spell: four arms, one of each element (fire, frost, lightning, void), turning into one
// white heart, each in its material's flat shades. Drawn an art pixel at a time on a square of `size` px.

uniform sampler2D noise : filter_linear, repeat_enable;
uniform float size = 640.0;
uniform float on = 1.0;

const vec3 SHADES[12] = vec3[](
	vec3(0.561, 0.176, 0.165), vec3(0.878, 0.349, 0.184), vec3(1.0, 0.635, 0.235),
	vec3(0.122, 0.439, 0.502), vec3(0.310, 0.839, 0.863), vec3(0.769, 0.965, 0.949),
	vec3(0.247, 0.420, 0.063), vec3(0.706, 0.910, 0.165), vec3(0.933, 1.0, 0.651),
	vec3(0.290, 0.078, 0.314), vec3(0.627, 0.188, 0.604), vec3(0.878, 0.541, 0.847));

void fragment() {
	vec2 at = floor((UV - 0.5) * size) + 0.5;
	float r = length(at) / (size * 0.5);
	float turn = atan(at.y, at.x) / TAU;
	// The arms wind tighter toward the heart and turn as one.
	float wound = turn + 0.72 * log(r + 0.12) - TIME * 0.16;
	float rough = texture(noise, vec2(turn * 2.0 - TIME * 0.05, r * 0.9 - TIME * 0.22)).r;
	float fine = texture(noise, vec2(turn * 5.0 + r * 0.6, r * 1.9 - TIME * 0.35)).g;
	float arm = fract(wound) * 4.0 + (rough - 0.5) * 0.55;
	float which = mod(floor(arm), 4.0);
	float across = abs(fract(arm) - 0.5) * 2.0;
	// How hot it is here: the arms' middles reach out, their edges and the gaps between fall away.
	float reach = min(1.04 - r * (1.28 + 0.22 * sin(TIME * 2.1 + which * 1.7)), 0.56);
	float heat = reach + (fine - 0.5) * 0.62 + (rough - 0.5) * 0.35 - across * across * mix(0.05, 0.75, smoothstep(0.05, 0.45, r));
	int first = int(which) * 3;
	vec4 drawn = vec4(0.0);
	if (heat > 0.14) {
		drawn = vec4(SHADES[first] * 0.8, 1.0);
	}
	if (heat > 0.25) {
		drawn = vec4(SHADES[first + 1], 1.0);
	}
	if (heat > 0.5) {
		drawn = vec4(SHADES[first + 2], 1.0);
	}
	// The heart: where the four are one, small and hard.
	float heart = 1.0 - r * 9.0 + (fine - 0.5) * 0.25 + 0.05 * sin(TIME * 7.0);
	if (heart > 0.0) {
		drawn = vec4(1.0, 0.953, 0.651, 1.0);
	}
	if (heart > 0.18) {
		drawn = vec4(1.0, 1.0, 0.96, 1.0);
	}
	// Its light over what is behind it.
	float shine = floor(pow(clamp(1.0 - r, 0.0, 1.0), 2.2) * 8.0 + 0.5) / 8.0;
	drawn.rgb += vec3(1.0, 0.62, 0.42) * shine * 0.34 * (1.0 - drawn.a);
	COLOR = drawn * on;
}
