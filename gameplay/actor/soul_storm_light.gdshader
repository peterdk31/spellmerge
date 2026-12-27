shader_type canvas_item;
render_mode unshaded, blend_add;
// The light that breaks out of a body as a SoulStorm leaves it, and the two rings that run out from it over the floor.
// Drawn over a rectangle `size` px large round the body's heart, on the art's own pixels, in flat steps.
uniform vec2 size = vec2(1200.0, 760.0);
// How strong the light is (0 to 1), how far it reaches (px), the seconds since the burst (below 0: not yet), and the
// floor under the heart (px).
uniform float power = 0.0;
uniform float far = 100.0;
uniform float into = -1.0;
uniform float floor_under = 44.0;
uniform float clock = 0.0;
uniform vec3 violet : source_color = vec3(0.45, 0.36, 0.86);
uniform vec3 pale : source_color = vec3(0.804, 0.780, 0.910);

float roll(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

float ring(vec2 p, float r, float wide) {
	float off = abs(length(vec2(p.x, p.y / 0.56)) - r);
	return (off < 1.3 ? 0.85 : 0.0) + (off < wide ? 0.16 : 0.0);
}

void fragment() {
	vec2 p = (floor((UV - 0.5) * size * 2.0) + 0.5) * 0.5;
	float r = length(p * vec2(1.0, 1.2));
	float a = atan(p.y, p.x) / TAU + 0.5;
	// Beams: two rounds of them, each as wide, as long and as bright as its own number says, turning slowly.
	float lit = 0.0;
	for (int k = 0; k < 2; k++) {
		float many = k == 0 ? 23.0 : 14.0;
		float at = fract(a + clock * (k == 0 ? 0.010 : -0.007)) * many;
		float n = floor(at) + float(k) * 50.0;
		float wide = mix(0.12, 0.42, roll(n));
		float long = far * mix(0.45, 1.0, roll(n + 7.0)) * (0.92 + 0.08 * sin(clock * 3.0 + n));
		if (abs(fract(at) - 0.5) < wide && r < long) { lit += mix(0.10, 0.24, roll(n + 3.0)) * floor(4.0 * (1.0 - r / long) + 1.0) / 4.0; }
	}
	float core = clamp(1.0 - r / (far * 0.42), 0.0, 1.0);
	lit += floor(core * 6.0) / 6.0 * 0.42;
	vec3 c = mix(violet, pale, floor(core * 5.0) / 5.0) * min(lit, 0.72) * power;
	if (into > 0.0) {
		vec2 q = p - vec2(0.0, floor_under);
		float gone = 1.0 - smoothstep(0.7, 1.9, into);
		c += pale * ring(q, 560.0 * (1.0 - exp(-into * 1.5)), 9.0) * gone;
		float second = into - 0.38;
		if (second > 0.0) { c += pale * ring(q, 560.0 * (1.0 - exp(-second * 1.2)), 14.0) * 0.7 * (1.0 - smoothstep(0.9, 2.2, second)); }
	}
	// Nothing at its rectangle's edge.
	vec2 rim = abs(UV - 0.5) * 2.0;
	COLOR = vec4(c * (1.0 - smoothstep(0.82, 1.0, max(rim.x, rim.y))), 1.0);
}
