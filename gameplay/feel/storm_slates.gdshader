shader_type canvas_item;
render_mode unshaded;
#include "res://core/projectiles/prop_tops.gdshaderinc"
// The slates a bolt throws up (`StormStrike`): one mesh made once, moved here by `age`. UV: which way each flies
// (px a second over the floor). COLOR: how fast it goes up, how it turns, its shade and when it goes.

uniform float age = 0.0;
const float UP_MOST = 260.0;
const float FALLS = 620.0;

uniform vec4 dark : source_color = vec4(0.137, 0.165, 0.255, 1.0);
uniform vec4 lip : source_color = vec4(0.52, 0.62, 0.86, 1.0);
// How bright the strike still is.
uniform float lit = 0.0;

varying vec3 shade;

void vertex() {
	float t = max(age - COLOR.a * 0.05, 0.0);
	float up = COLOR.r * UP_MOST;
	float lasts = 2.0 * up / FALLS;
	float turn = (COLOR.g - 0.5) * 26.0 * min(t, lasts);
	// It grows as it comes loose and goes to nothing as it lands.
	vec2 corner = VERTEX * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(lasts - 0.12, lasts, t));
	// It tumbles: it is seen from its edge and from its face.
	corner.y *= 0.35 + 0.65 * abs(cos(turn * 1.3));
	corner = vec2(corner.x * cos(turn) - corner.y * sin(turn), corner.x * sin(turn) + corner.y * cos(turn));
	float there = t > 0.0 && t < lasts ? 1.0 : 0.0;
	VERTEX = (corner + UV * (t + 0.09) - vec2(0.0, up * t - 0.5 * FALLS * t * t)) * there;
	shade = mix(dark.rgb, lip.rgb, clamp(COLOR.b * 0.4 + lit * 0.3, 0.0, 1.0));
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

void fragment() {
	COLOR = vec4(shade, 1.0);
	COLOR.a *= tops_shown();
}
