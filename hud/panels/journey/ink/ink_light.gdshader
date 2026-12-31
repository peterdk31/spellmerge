shader_type canvas_item;
render_mode blend_mul;
// The candle's light over the map and all that lies on it: warm by the candle, dusk at the far corner, in steps as the
// art's shades are. It breathes, never more than a little.

uniform float clock = 0.0;

const vec2 SIZE = vec2(1280.0, 720.0);
const vec2 CANDLE = vec2(70.0, 40.0);
const float STEPS = 26.0;

float tooth(vec2 at) {
	vec3 p = fract(vec3(at.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 at = floor(UV * SIZE) + 0.5;
	float breath = 0.012 * sin(clock * 2.3) + 0.008 * sin(clock * 5.9 + 1.0);
	float light = clamp(1.13 - length((at - CANDLE) / vec2(1330.0, 900.0)) * 0.47 + breath, 0.0, 1.0);
	light = min((floor(light * STEPS) + smoothstep(0.35, 0.65, fract(light * STEPS) + (tooth(at) - 0.5) * 0.9)) / STEPS, 1.0);
	COLOR = vec4(0.30 + 0.70 * light, 0.20 + 0.80 * light, 0.27 + 0.70 * light, 1.0);
}
