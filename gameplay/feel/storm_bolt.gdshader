shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://core/projectiles/prop_tops.gdshaderinc"
// A bolt from the sky (`StormStrike`): ribbons whose cross-section is drawn here, so one mesh and one draw call
// hold the channel, its branches, its glow and its after-image, and only two numbers change over its life.
// UV: x its kind (0 the channel, 1 a branch, 2 the soft glow, 3 an arc along the floor), y how far across (world
// px). COLOR: red half its width there, of WIDEST for the glow and of FINEST for the rest; green when the bolt
// reaches it and blue when it dies (seconds, of LAST): a branch starts and ends with what it hangs from.

const float WIDEST = 80.0;
const float FINEST = 14.0;
const float LAST = 0.7;
const float DYING = 0.07;

uniform float age = 0.0;
// The ground it strikes (the world's y): it passes behind a tall prop nearer than that.
uniform float line = 0.0;
// How much of a flash there may be (the "Flashes" setting): 1 whole, 0 it only glows, slowly.
uniform float flash = 1.0;
// How much brighter the floor's arcs are drawn, for the room's dark over them.
uniform float on_floor = 1.5;
uniform vec4 edge : source_color = vec4(0.706, 0.910, 0.165, 1.0);
uniform vec4 pale : source_color = vec4(0.933, 1.0, 0.651, 1.0);
uniform vec4 after : source_color = vec4(0.435, 0.525, 0.941, 1.0);

varying flat float kind;
varying float thick;
varying float comes;
varying float goes;

void vertex() {
	kind = floor(UV.x + 0.5);
	comes = COLOR.g * LAST;
	goes = COLOR.b * LAST;
	thick = COLOR.r * (kind > 1.5 && kind < 2.5 ? WIDEST : FINEST);
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, line);
}

// The channel's strength at `t`: whole, a dip, one return stroke, gone.
float stroke(float t) {
	float quick = t < 0.14 ? 1.0 : mix(1.0, 0.25, smoothstep(0.14, 0.18, t));
	quick = max(quick, 0.75 * smoothstep(0.19, 0.22, t));
	quick *= 1.0 - smoothstep(0.26, 0.5, t);
	float slow = smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.3, 0.7, t));
	return mix(slow, quick, flash);
}

void fragment() {
	float across = abs(UV.y);
	vec4 drawn = vec4(0.0);
	float power = stroke(age);
	if (kind > 1.5 && kind < 2.5) {
		float soft = 1.0 - clamp(across / thick, 0.0, 1.0);
		float glow = soft * soft * 0.5 * power * step(comes, age);
		drawn = vec4(edge.rgb * glow, glow * 0.25);
	} else {
		if (kind > 2.5) {
			power = mix(power, 1.0, flash);
		}
		if (kind > 0.5) {
			// Without flashes it goes as slowly as the channel does.
			float ends = mix(LAST + DYING, goes, flash);
			power *= 1.0 - smoothstep(ends - DYING, ends, age);
		}
		float core = thick * power;
		if (age >= comes && core > 0.1) {
			if (across < core) {
				drawn = vec4(1.0);
			} else if (across < core + 0.4 + 0.12 * core) {
				drawn = vec4(pale.rgb, 1.0);
			} else if (across < core + 1.0 + 0.32 * core) {
				drawn = vec4(edge.rgb, 1.0);
			}
		}
		if (drawn.a < 0.5 && kind < 0.5) {
			// What the eye keeps of it.
			float kept = smoothstep(0.16, 0.3, age) * (1.0 - smoothstep(0.35, 0.85, age));
			float seen = step(across, 0.4 + 0.14 * thick) * kept * 0.55;
			drawn = vec4(after.rgb * seen, seen);
		}
	}
	// The floor is drawn under the room's dark; what lies on it and shines makes up for it.
	COLOR = vec4(drawn.rgb * (kind > 2.5 ? on_floor : 1.0), drawn.a);
	COLOR *= tops_shown();
}
