shader_type canvas_item;
render_mode unshaded;
#include "res://gameplay/actor/soul_storm.gdshaderinc"
// A pair of eyes in a SoulStorm, or (its colour's red 0) a rag of the robe they burst out of. Drawn on the art's own pixels.
uniform float into = 0.0;
uniform vec3 ink : source_color = vec3(0.060, 0.050, 0.105);
uniform vec3 cloth : source_color = vec3(0.106, 0.086, 0.180);
uniform vec3 edge : source_color = vec3(0.804, 0.780, 0.910);
uniform vec3 white : source_color = vec3(0.957, 0.945, 0.965);
varying vec4 own;
varying flat vec3 told;   // x its size (px), y how much of it is there, z 1 eyes, 0 a rag
varying vec2 spot;

void vertex() {
	own = INSTANCE_CUSTOM;
	bool eyes = COLOR.r > 0.5;
	float far = storm_far(own, into);
	float size = eyes ? mix(1.2, 2.7, fract(own.w * 7.3)) * (own.w > LAST_ONES ? 0.7 : smoothstep(6.0, 60.0, far) * 0.6 + 0.4) : mix(4.0, 12.0, fract(own.w * 5.1));
	float turn = eyes ? (fract(own.w * 13.7) - 0.5) * 0.8 : own.w * 40.0 + (into - own.y) * mix(-5.0, 5.0, fract(own.w * 3.7));
	float reach = eyes ? size * 2.6 + 1.5 : size + 1.5;
	float there = storm_there(own, far, into);
	spot = VERTEX * 2.0 * reach;
	vec2 at = floor(storm_at(own, far, into) * 2.0 + 0.5) * 0.5;
	VERTEX = there <= 0.0 ? vec2(0.0) : at + mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * spot;
	told = vec3(size, there, eyes ? 1.0 : 0.0);
}

void fragment() {
	vec2 p = (floor(spot * 2.0) + 0.5) * 0.5;
	vec4 c = vec4(0.0);
	if (told.z > 0.5) {
		vec2 e = vec2(abs(p.x) - told.x * 1.2, p.y);
		float shut = step(0.06, fract(into * (0.3 + 0.4 * own.w) + own.w * 9.0));
		if (length(e) < told.x + 0.8) { c = vec4(ink, 1.0); }
		if (length(e) < told.x && shut > 0.5) { c = vec4(white, 1.0); }
		// They look ahead of them, up.
		if (told.x > 1.4 && shut > 0.5 && length(e + vec2(0.0, told.x * 0.35)) < told.x * 0.45) { c = vec4(ink, 1.0); }
	} else {
		// A torn corner of cloth: inside three uneven edges.
		float d = 9.0;
		for (int k = 0; k < 3; k++) { float a = float(k) * 2.1 + own.w * 9.0 + 0.5 * sin(own.w * 50.0 + float(k) * 2.0); d = min(d, told.x * (0.30 + 0.25 * fract(own.w * 17.0 + float(k) * 0.37)) - dot(p, vec2(cos(a), sin(a)))); }
		if (d > 0.0) { c = vec4(d < 0.8 && p.x + p.y < 0.0 ? edge : cloth, 1.0); }
	}
	COLOR = vec4(c.rgb, c.a * told.y);
}
