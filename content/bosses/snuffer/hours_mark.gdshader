shader_type canvas_item;
render_mode unshaded;
// Where the light the Snuffer took comes back out of the floor (gameplay/actor/stand_marks.gd), seen from above: the face
// of a clock, twelve short strokes in a ring that turns by jerks as a hand does, a flame's light in its middle.
uniform vec4 light : source_color = vec4(1.0, 0.898, 0.588, 1.0);
uniform vec4 gold : source_color = vec4(0.949, 0.690, 0.251, 1.0);
uniform vec4 violet : source_color = vec4(0.616, 0.380, 0.784, 1.0);
uniform vec4 dark : source_color = vec4(0.102, 0.063, 0.125, 1.0);
uniform vec2 size = vec2(72.0);
// How far it has come (0 to 1), and how far it has turned (radians).
uniform float shown = 0.0;
uniform float turned = 0.0;

const float HOURS = 12.0;
const float FAR = 25.0;
// How many hours it goes on a radian of `turned`, and the share of each spent going.
const float GOES_ON = 3.0;
const float JERK = 0.22;

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	float r = length(p);
	float far = FAR * shown * (1.0 + 0.8 * (1.0 - shown) * shown);
	float hour = turned * GOES_ON;
	float hand = (floor(hour) + smoothstep(1.0 - JERK, 1.0, fract(hour))) * TAU / HOURS;
	float at = atan(p.y, p.x) - hand;
	float slot = floor(at * HOURS / TAU + 0.5);
	// How far off the stroke's middle line it is (px): every third is a long one, gold; the others violet.
	float off = abs(at - slot * TAU / HOURS) * r;
	bool quarter = mod(slot, 3.0) < 0.5;
	float inner = far * (quarter ? 0.62 : 0.76);
	vec4 c = vec4(gold.rgb, 0.42 * shown * pow(clamp(1.0 - r / max(far, 0.01), 0.0, 1.0), 1.5));
	if (r > inner - 1.0 && r < far + 1.0 && off < (quarter ? 2.5 : 2.0)) {
		bool inside = r > inner && r < far && off < (quarter ? 1.5 : 1.0);
		c = inside ? (quarter ? (off < 0.75 ? light : gold) : violet) : dark;
	}
	COLOR = vec4(c.rgb, c.a * step(0.02, shown));
}
