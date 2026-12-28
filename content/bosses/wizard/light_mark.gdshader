shader_type canvas_item;
render_mode unshaded;
// The light his staff leaves standing where he planted it (gameplay/actor/stand_marks.gd): a wheel of light on the
// floor, two rings and eight spokes that turn against each other, for as long as it casts.
uniform vec4 gold : source_color = vec4(1.0, 0.80, 0.38, 1.0);
uniform vec4 violet : source_color = vec4(0.72, 0.34, 0.95, 1.0);
uniform vec2 size = vec2(72.0);
// How far it has come (0 to 1), and how far it has turned (radians).
uniform float shown = 0.0;
uniform float turned = 0.0;

float ring(float r, float at, float wide) {
	return step(abs(r - at), wide * 0.5);
}

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	float r = length(p);
	float grown = shown * (2.0 - shown);
	float far = 27.0 * grown;
	float at = atan(p.y, p.x);
	// Spokes between the rings, thin at their ends.
	float spoke = abs(mod(at - turned, TAU / 8.0) - TAU / 16.0) * r;
	float between = step(far * 0.42, r) * step(r, far * 0.86);
	float teeth = step(0.5, fract((at + turned * 0.7) * 16.0 / TAU));
	float gilt = max(ring(r, far, 1.5), ring(r, far * 0.42, 1.0));
	gilt = max(gilt, step(spoke, 1.7 * (1.0 - r / max(far, 1.0)) + 0.3) * between);
	float dark = ring(r, far * 0.9, 2.0) * teeth;
	float glow = (1.0 - smoothstep(0.0, far + 6.0, r)) * 0.42;
	vec3 colour = mix(violet.rgb, gold.rgb, gilt);
	COLOR = vec4(colour, max(max(gilt * 0.95, dark * 0.8), glow) * smoothstep(0.0, 0.25, shown));
}
