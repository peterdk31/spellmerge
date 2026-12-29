shader_type canvas_item;
render_mode unshaded;
// The pool the Fishing Rod's shoal leaps out of (gameplay/actor/stand_marks.gd), seen from above: it opens in the sand or
// the sea, foam goes round in it, and it closes again.
uniform vec4 deep : source_color = vec4(0.055, 0.290, 0.361, 1.0);
uniform vec4 water : source_color = vec4(0.118, 0.612, 0.549, 1.0);
uniform vec4 foam : source_color = vec4(0.957, 0.992, 0.965, 1.0);
uniform vec4 line : source_color = vec4(0.043, 0.067, 0.129, 1.0);
uniform vec2 size = vec2(72.0);
// How far it has come (0 to 1), and how far it has turned (radians).
uniform float shown = 0.0;
uniform float turned = 0.0;

const float FAR = 27.0;
const float SPINS = 3.0;
// It lies on the floor, so it is less high than wide.
const float LIES = 1.6;

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	p.y *= LIES;
	float r = length(p);
	float at = atan(p.y, p.x);
	float edge = FAR * smoothstep(0.0, 1.0, shown) * (1.0 + 0.05 * sin(at * 5.0 + turned * 4.0) + 0.03 * sin(at * 3.0 - turned * 6.0));
	float into = r / max(edge, 0.01);
	vec4 c = vec4(0.0);
	if (into < 1.0) {
		// Two arms of foam wind in to a dark middle.
		float arm = fract((at + turned * SPINS + into * 5.0) / TAU * 2.0);
		float wide = 0.2 * smoothstep(0.15, 0.6, into);
		c = vec4(into < 0.34 ? line.rgb : into < 0.62 ? deep.rgb : water.rgb, 1.0);
		if (arm < wide || into > 0.9) {
			c.rgb = foam.rgb;
		}
	} else if (r < edge + 1.5) {
		c = vec4(line.rgb, 0.9);
	}
	COLOR = vec4(c.rgb, c.a * step(0.02, shown));
}
