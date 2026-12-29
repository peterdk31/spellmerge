shader_type canvas_item;
render_mode unshaded;
// The little parasol the Castaway leaves stuck in the sand (gameplay/actor/stand_marks.gd), seen from above: it pops
// open, spins for as long as its staff casts from there, and shuts again.
uniform vec4 bright : source_color = vec4(0.957, 0.945, 0.918, 1.0);
uniform vec4 bright_low : source_color = vec4(0.761, 0.765, 0.839, 1.0);
uniform vec4 stripe : source_color = vec4(0.878, 0.349, 0.184, 1.0);
uniform vec4 stripe_low : source_color = vec4(0.647, 0.220, 0.169, 1.0);
uniform vec4 line : source_color = vec4(0.122, 0.086, 0.122, 1.0);
uniform vec4 knob : source_color = vec4(0.949, 0.761, 0.188, 1.0);
uniform vec2 size = vec2(72.0);
// How far it has come (0 to 1), and how far it has turned (radians).
uniform float shown = 0.0;
uniform float turned = 0.0;

const float PANELS = 8.0;
const float FAR = 23.0;
const float SPINS = 4.0;

// How far out its hem is along the angle `at`: it hangs in between its ribs.
float hem(float at, float open) {
	float along = fract(at * PANELS / TAU);
	return FAR * open * (0.9 + 0.1 * pow(abs(along * 2.0 - 1.0), 2.0));
}

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	// Open with a pop past its rest.
	float open = shown * (1.0 + 1.1 * (1.0 - shown) * shown * 2.0);
	float r = length(p);
	float at = atan(p.y, p.x) - turned * SPINS;
	float edge = hem(at, open);
	vec2 under = p - vec2(4.0, 7.0);
	float shade = step(length(under), hem(atan(under.y, under.x) - turned * SPINS, open)) * 0.34;
	vec4 c = vec4(line.rgb, shade);
	if (r < edge + 1.0) {
		float along = fract(at * PANELS / TAU);
		bool striped = mod(floor(at * PANELS / TAU), 2.0) < 0.5;
		// Lit from the upper left: the far side is in its own shade.
		bool low = dot(p, vec2(0.6, 0.8)) > 3.0 + r * 0.25;
		vec3 cloth = striped ? (low ? stripe_low.rgb : stripe.rgb) : (low ? bright_low.rgb : bright.rgb);
		float rib = min(along, 1.0 - along) * r * TAU / PANELS;
		c = vec4(rib < 0.4 ? cloth * 0.72 : cloth, 1.0);
		if (r > edge) {
			c.rgb = line.rgb;
		} else if (r < 2.5) {
			c.rgb = knob.rgb;
		} else if (r < 3.5) {
			c.rgb = line.rgb;
		}
	}
	COLOR = vec4(c.rgb, c.a * step(0.02, shown));
}
