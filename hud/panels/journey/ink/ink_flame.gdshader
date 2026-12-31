shader_type canvas_item;
render_mode blend_premul_alpha;
// The candle's flame, and its glow on the paper round it. It is drawn on a square of `side` pixels, its wick's end the
// square's middle.

uniform float side = 440.0;
uniform float clock = 0.0;

const vec3 OUTER = vec3(0.93, 0.38, 0.13);
const vec3 INNER = vec3(1.0, 0.70, 0.20);
const vec3 CORE = vec3(1.0, 0.97, 0.76);

// How far inside a tongue `wide` pixels at its widest and three times as high the point is (above 0: inside).
float tongue(vec2 at, float wide, float high) {
	float up = -at.y / high;
	float held = sqrt(clamp(up + 0.12, 0.0, 1.0)) * (1.0 - clamp(up, 0.0, 1.0)) * 1.75 * wide;
	return step(-0.12, up) * step(up, 1.0) * (held - abs(at.x));
}

void fragment() {
	vec2 at = floor((UV - 0.5) * side) + 0.5;
	float up = clamp(-at.y / 26.0, 0.0, 1.0);
	float sway = (1.6 * sin(clock * 3.1) + 0.9 * sin(clock * 7.3 - up * 3.0)) * up * up;
	vec2 leaning = vec2(at.x - sway, at.y);
	float high = 25.0 + 1.8 * sin(clock * 4.7) + 1.0 * sin(clock * 11.0);
	vec4 seen = vec4(0.0);
	// Light added to what is under it, in rings.
	float near = clamp(1.0 - length(at) / (side * 0.5), 0.0, 1.0);
	near = near * near * (0.94 + 0.06 * sin(clock * 4.7));
	seen.rgb = vec3(0.34, 0.20, 0.07) * floor(near * 14.0) / 14.0;
	seen = mix(seen, vec4(OUTER, 1.0), step(0.0, tongue(leaning, 8.0, high) - 0.001));
	seen = mix(seen, vec4(INNER, 1.0), step(0.0, tongue(leaning, 5.4, high * 0.72) - 0.001));
	seen = mix(seen, vec4(CORE, 1.0), step(0.0, tongue(leaning, 3.0, high * 0.42) - 0.001));
	COLOR = seen;
}
