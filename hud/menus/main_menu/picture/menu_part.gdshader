shader_type canvas_item;
render_mode blend_mix;
// A part of the main menu's picture (the staffs, the wizard, what falls along): its colours from the atlas,
// lit as it turns by the hole and the spell, by the way each pixel faces (the second atlas, the same
// places; no third part: a pixel with a light of its own, or an outline).

#include "res://hud/menus/main_menu/picture/menu_part.gdshaderinc"

uniform sampler2D facing : filter_nearest, repeat_disable;
// The canvas place of the picture's top left, and its scale there.
uniform vec2 frame_origin = vec2(0.0);
uniform float frame_scale = 1.0;

varying vec2 at;
varying vec4 turn;
// The sprite's modulate alone (in the fragment stage COLOR is already the texture times it).
varying vec4 tint;

void vertex() {
	tint = COLOR;
	at = ((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - frame_origin) / frame_scale;
	turn = vec4(normalize(MODEL_MATRIX[0].xy), normalize(MODEL_MATRIX[1].xy));
}

void fragment() {
	vec4 own = texture(TEXTURE, UV);
	// Its colours deepened: down here everything is darker than in the light of a room.
	own.rgb *= own.rgb;
	vec3 way = texture(facing, UV).rgb;
	if (way.b > 0.02) {
		vec2 flat_way = way.rg * 2.0 - 1.0;
		vec3 normal = normalize(vec3(turn.xy * flat_way.x + turn.zw * flat_way.y, way.b));
		vec3 light = vec3(0.34, 0.31, 0.44) + light_at(at, normal, TIME);
		float level = bright(light);
		own.rgb *= (light / level * 0.75 + 0.25) * clamp(round(level * STEPS) / STEPS, 0.5 / STEPS, 1.7);
	}
	COLOR = own * tint;
}
