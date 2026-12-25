// The menu picture's two lights and how a surface takes them, for the wall and every part of it
// (hud/menus/main_menu/README.md): the bright hole over the shaft and the merged spell, cut in flat
// steps as the game's art is shaded. Lengths are the picture's pixels (its 1280 x 720 frame).

uniform vec2 hole = vec2(892.0, 160.0);
uniform vec2 spell = vec2(872.0, 480.0);
// How bright each burns now (0 out).
uniform float hole_on = 1.0;
uniform float spell_on = 1.0;
// 1: the spell's light flickers; 0: it burns steadily ("Flashes" off).
uniform float flickers = 1.0;

const float STEPS = 6.0;

float flicker(float time) {
	return 1.0 + (0.07 * sin(time * 9.1) + 0.05 * sin(time * 14.7 + 1.3) + 0.04 * sin(time * 23.0 + 0.4)) * flickers;
}

vec3 light_at(vec2 at, vec3 normal, float time) {
	vec3 to_hole = vec3(hole - at, 190.0);
	vec3 to_spell = vec3(spell - at, 105.0);
	float far_hole = length(to_hole);
	float far_spell = length(to_spell);
	float a = max(dot(normal, to_hole) / far_hole, 0.0) * 1.45 / (1.0 + pow(far_hole / 400.0, 2.0));
	float b = max(dot(normal, to_spell) / far_spell, 0.0) * 2.5 * flicker(time) / (1.0 + pow(far_spell / 185.0, 2.0));
	return vec3(1.12, 0.93, 0.66) * a * hole_on + vec3(1.2, 0.72, 0.5) * b * spell_on;
}

float bright(vec3 light) {
	return dot(light, vec3(0.35, 0.45, 0.2));
}
