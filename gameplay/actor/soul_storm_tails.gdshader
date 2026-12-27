shader_type canvas_item;
render_mode unshaded;
#include "res://gameplay/actor/soul_storm.gdshaderinc"
// The light behind each of them in a SoulStorm: a ribbon back along the way it came (its mesh's x: 0 at its head).
uniform float into = 0.0;
uniform vec4 near : source_color = vec4(0.70, 0.62, 0.95, 0.55);
varying float left;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;
	float far = storm_far(own, into);
	float back = max(far - VERTEX.x * (26.0 + far * 0.20), 8.0);
	vec2 at = storm_at(own, back, into);
	vec2 ahead = storm_at(own, back + 2.0, into);
	vec2 way = normalize(ahead - at);
	float wide = mix(0.6, 1.4, fract(own.w * 7.3)) * (1.0 - 0.7 * VERTEX.x);
	left = (1.0 - VERTEX.x) * storm_there(own, far, into) * (own.w > LAST_ONES ? 0.25 : 1.0);
	VERTEX = at + vec2(-way.y, way.x) * VERTEX.y * wide;
}

void fragment() {
	COLOR = vec4(near.rgb, near.a * left);
}
