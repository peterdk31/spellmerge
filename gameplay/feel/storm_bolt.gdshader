shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// A bolt from the sky (`StormStrike`): ribbons whose cross-section is drawn here, so one mesh and one draw call
// hold the channel, its branches, its glow and its after-image, and only two numbers change over its life.
// UV: x its kind (0 the channel, 1 a branch, 2 the soft glow, 3 an arc along the floor) twice over, and how far
// along its line (0 to 1); y how far across (world px). COLOR's red: half its width there, of WIDEST for
// the glow and of FINEST for the rest.

const float WIDEST = 40.0;
const float FINEST = 4.0;

uniform float age = 0.0;
// How much of a flash there may be (the "Flashes" setting): 1 whole, 0 it only glows, slowly.
uniform float flash = 1.0;
// How much brighter the floor's arcs are drawn, for the room's dark over them.
uniform float on_floor = 1.5;
uniform vec4 edge : source_color = vec4(0.706, 0.910, 0.165, 1.0);
uniform vec4 pale : source_color = vec4(0.933, 1.0, 0.651, 1.0);
uniform vec4 after : source_color = vec4(0.435, 0.525, 0.941, 1.0);

varying flat float kind;
varying float thick;

void vertex() {
	kind = floor(UV.x * 0.5);
	thick = COLOR.r * (kind > 1.5 && kind < 2.5 ? WIDEST : FINEST);
}

// The channel's strength at `t`: whole, a dip, one return stroke, gone.
float stroke(float t) {
	float quick = t < 0.09 ? 1.0 : mix(1.0, 0.3, smoothstep(0.09, 0.13, t));
	quick = max(quick, 0.85 * smoothstep(0.14, 0.17, t));
	quick *= 1.0 - smoothstep(0.2, 0.42, t);
	float slow = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.3, 0.7, t));
	return mix(slow, quick, flash);
}

void fragment() {
	float across = abs(UV.y);
	float at = UV.x - 2.0 * kind;
	vec4 drawn = vec4(0.0);
	float power = stroke(age);
	if (kind > 1.5 && kind < 2.5) {
		float soft = 1.0 - clamp(across / thick, 0.0, 1.0);
		float glow = soft * soft * 0.5 * power * step(at, age / 0.045);
		drawn = vec4(edge.rgb * glow, glow * 0.25);
	} else {
		float down = 0.045;
		if (kind > 2.5) {
			// It runs out along the floor, and its tail goes after it.
			power = (1.0 - smoothstep(0.3, 0.62, age + 0.2 * at)) * step(0.03, age);
			down = 0.16;
		} else if (kind > 0.5) {
			// Branches die from their ends back.
			power *= 1.0 - smoothstep(0.05, 0.2, age + 0.12 * at);
		}
		float come = step(at, age / down);
		float core = thick * power;
		if (come > 0.5 && core > 0.1) {
			if (across < core) {
				drawn = vec4(1.0);
			} else if (across < core + 0.25 + 0.15 * core) {
				drawn = vec4(pale.rgb, 1.0);
			} else if (across < core + 0.6 + 0.45 * core) {
				drawn = vec4(edge.rgb, 1.0);
			}
		}
		if (drawn.a < 0.5 && kind < 0.5) {
			// What the eye keeps of it.
			float kept = smoothstep(0.1, 0.24, age) * (1.0 - smoothstep(0.35, 0.85, age));
			float line = step(across, 0.35 + 0.35 * thick) * kept * 0.55;
			drawn = vec4(after.rgb * line, line);
		}
	}
	// The floor is drawn under the room's dark; what lies on it and shines makes up for it.
	COLOR = vec4(drawn.rgb * (kind > 2.5 ? on_floor : 1.0), drawn.a);
}
