shader_type canvas_item;
render_mode unshaded;
#include "res://gameplay/feel/storm_ring.gdshaderinc"
// The rain of a room (`StormWeather`): one batch of quads that never moves on the processor. Each falls slanting
// onto a place of its own, leaves a small ring there, and falls again elsewhere.

uniform vec4 box = vec4(0.0);
uniform float t = 0.0;
// A strike near: the drops flash with it.
uniform float lit = 0.0;
// How hard the wind drives it (0 to 1).
uniform float wind = 0.0;
uniform vec4 drop : source_color = vec4(0.50, 0.62, 0.84, 1.0);
uniform vec4 bright : source_color = vec4(0.94, 0.97, 1.0, 1.0);

const float LANDS = 0.86;
const float FALLS = 200.0;
const float SLANT = 0.16;
const float GUST = 0.3;

varying float gone;
varying flat float pressed;

float dice(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

void vertex() {
	float i = float(INSTANCE_ID);
	float turn = t * (1.5 + 0.5 * dice(i + 3.0)) + dice(i);
	gone = fract(turn);
	float again = mod(floor(turn), 97.0);
	vec2 land = box.xy + vec2(dice(i * 1.7 + again * 3.1), dice(i * 2.3 + again * 5.7)) * box.zw;
	// A ring presses it outward.
	pressed = rings > 0.0 ? ring_lift(land) : 0.0;
	land += normalize(land - ring_at + vec2(0.01)) * pressed * 30.0;
	vec2 p = VERTEX;
	float tall = 9.0 + 6.0 * wind;
	if (gone < LANDS) {
		float up = (1.0 - gone / LANDS) * FALLS;
		p = vec2(p.x * 0.5 + (p.y * tall + up) * (SLANT + GUST * wind + 0.9 * pressed), p.y * tall - tall - up);
	} else {
		p *= vec2(5.0, 2.5);
	}
	VERTEX = floor((land + p) * 2.0) * 0.5;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float seen;
	if (gone < LANDS) {
		seen = (0.36 + 0.14 * wind + 0.5 * pressed) * smoothstep(-1.0, 1.0, c.y) * (1.0 + lit);
	} else {
		float after = (gone - LANDS) / (1.0 - LANDS);
		seen = step(abs(length(c) - 0.2 - 0.6 * after), 0.16) * (1.0 - after) * 0.4;
	}
	COLOR = vec4(mix(drop.rgb, bright.rgb, max(lit, 0.7 * pressed)), min(seen, 1.0));
}
