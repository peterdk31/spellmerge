shader_type canvas_item;
render_mode unshaded, blend_add;
// Dust in the hole's light, falling away toward it: each mote's way and pace is in its instance's custom
// data (angle, start, pace, brightness), so nothing moves them but the graphics card.

uniform vec2 hole = vec2(892.0, 160.0);
uniform float on = 1.0;

varying float shown;

void vertex() {
	float along = fract(INSTANCE_CUSTOM.y - TIME * INSTANCE_CUSTOM.z);
	float r = mix(130.0, 760.0, along * along);
	float turn = INSTANCE_CUSTOM.x * TAU + sin(TIME * 0.4 + INSTANCE_CUSTOM.y * 40.0) * 0.05;
	VERTEX = VERTEX * floor(1.5 + along * 2.5) + floor(hole + vec2(cos(turn), sin(turn)) * r);
	shown = INSTANCE_CUSTOM.w * smoothstep(0.0, 0.12, along) * smoothstep(1.0, 0.7, along) * (0.6 + 0.4 * sin(TIME * 2.0 + INSTANCE_CUSTOM.x * 60.0));
}

void fragment() {
	COLOR = vec4(vec3(1.0, 0.85, 0.55) * shown * on, 1.0);
}
