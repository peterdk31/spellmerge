shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://core/projectiles/prop_tops.gdshaderinc"
// Ball lightning (`OrbLooks`): a white core, a halo that breathes, a jagged rim at the radius it hits with, and a
// tail; or, `on_floor`, the light it throws under it. A row's custom data: its radius (world px), how near its end it
// is (0 to 1), its seed and how far it has grown; its colour's red and green, the way it flies.

uniform float on_floor = 0.0;
uniform float t = 0.0;
uniform float flicker = 1.0;
uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 pale : source_color = vec4(0.93, 1.0, 0.70, 1.0);
uniform vec4 lime : source_color = vec4(0.72, 0.95, 0.20, 1.0);
uniform vec4 deep : source_color = vec4(0.20, 0.42, 0.10, 1.0);

// Half the quad, in radii (`OrbLooks.ROOM`).
const float ROOM = 4.0;

varying flat vec4 ball;
varying flat vec2 way;

void vertex() {
	ball = INSTANCE_CUSTOM;
	way = COLOR.xy * 2.0 - 1.0;
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

float dice(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// A wobble round the ball, -1 to 1, rolled anew at each `roll`.
float jag(float angle, float roll) {
	float at = angle / 6.28318 * 14.0;
	float i = floor(at);
	return mix(dice(mod(i, 14.0) + roll * 17.0), dice(mod(i + 1.0, 14.0) + roll * 17.0), at - i) * 2.0 - 1.0;
}

void fragment() {
	float r = max(ball.x, 1.0);
	float ends = ball.y;
	// On whole art pixels (a quad's UV runs up, the picture down).
	vec2 p = (floor(vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0 * ROOM * r * 2.0) + 0.5) * 0.5;
	// It breathes, quicker and quicker as its end nears.
	float turns = t * 1.4 + ball.z + ends * ends * 6.0;
	float breath = 0.5 + 0.5 * sin(turns * 6.28318);
	float beat = mix(1.0, 0.7 + 0.3 * step(0.4, fract(t * 3.0 + 4.8 * ends * ends + ball.z)), flicker * step(0.01, ends));
	float far = length(p);
	vec4 drawn = vec4(0.0);
	if (on_floor > 0.5) {
		float lit = max(1.0 - length(p * vec2(1.0, 1.3)) / (r * ROOM), 0.0);
		lit = floor(lit * lit * (0.75 + 0.25 * breath) * beat * 5.0 + 0.4) / 5.0;
		drawn = vec4(mix(deep.rgb, lime.rgb, lit) * lit * 0.55, 0.0);
	} else {
		float angle = atan(p.y, p.x) + 3.14159;
		float roll = floor(t * mix(4.0, 12.0, flicker) + ball.z);
		float white = r * (0.50 + 0.05 * breath + 0.22 * ends);
		float halo = r * (1.55 + 0.25 * breath + 0.3 * ends);
		// The halo, in hard steps.
		float glow = floor(clamp(1.0 - (far - white) / (halo - white), 0.0, 1.0) * 4.0 + 0.2) / 4.0;
		drawn = vec4(lime.rgb * glow * 0.55 * beat, glow * 0.25);
		// The tail: smaller and smaller behind it.
		float back = dot(p, -way);
		float side = abs(dot(p, vec2(-way.y, way.x)) + 2.0 * jag(back / r, roll) * step(white, back));
		float thick = white * 0.8 * (1.0 - back / (r * 3.2));
		if (back > 0.0 && side < thick) {
			drawn = side < thick * 0.45 ? vec4(pale.rgb, 1.0) * 0.85 : max(drawn, vec4(lime.rgb, 1.0) * 0.6);
		}
		// Where it hurts: a rim of small lightning.
		float rim = r * (0.98 + 0.10 * jag(angle, roll));
		if (abs(far - rim) < 0.8 && dice(floor(angle * 3.0) + roll) > 0.25) {
			drawn = vec4(pale.rgb, 1.0);
		}
		// Lightning from the core out to it.
		float spoke = floor(angle / 6.28318 * 5.0);
		float middle = (spoke + 0.5 + 0.6 * (dice(spoke + roll * 3.0) - 0.5)) / 5.0 * 6.28318 + 0.22 * jag(far / r * 4.0, roll + spoke);
		if (far > white && far < rim && abs(angle - middle) * far < 0.8) {
			drawn = vec4(pale.rgb, 1.0);
		}
		if (far < white + 1.0) {
			drawn = vec4(far < white - 1.0 ? core.rgb : pale.rgb, 1.0);
		}
	}
	COLOR = drawn * ball.w;
	// Its light lies under the props; the ball passes behind a tall one's top.
	if (on_floor < 0.5) {
		COLOR *= tops_shown();
	}
}
