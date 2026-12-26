shader_type canvas_item;
// A foe that got up again as a ghost (`ghost_look.gd`): what its body is drawn with, washed pale and see-through,
// its dark lines in its raiser's colour so it reads on a bright floor as on a dark one, thinning out toward its feet.
// Getting up it comes out of the ground at its feet, nothing of it seen below them. On every part of the
// body at once: the place is the world's, so parts, staff and eyes rise and thin as one.

#include "res://core/display/art_detail.gdshaderinc"

uniform vec2 feet = vec2(0.0);  // where the body stands, in the world
uniform float tall = 32.0;      // how far up from there it reaches
uniform float risen = 1.0;      // 0 still in the ground, 1 up
uniform float shown = 1.0;      // how much of it is there, 0 gone
uniform float clock = 0.0;
uniform float eyes = 0.0;       // 1 for its eyes: lit, not washed
uniform vec4 light : source_color = vec4(1.0); // its raiser's colour

const vec3 PALE = vec3(0.86, 0.94, 1.0);

varying vec2 at;

void vertex() {
	float sunk = (1.0 - risen) * (tall + 4.0);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(0.0, sunk, 0.0, 0.0)).xy;
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = art_centre(at - feet);
	float up = clamp(-p.y / tall, 0.0, 1.0);
	float bright = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	vec3 deep = light.rgb * 0.42;
	vec3 soft = mix(light.rgb, PALE, 0.55);
	vec3 washed = mix(deep, soft, smoothstep(0.06, 0.42, bright));
	washed = mix(washed, PALE, smoothstep(0.4, 0.85, bright));
	// A slow breath of light going up it.
	washed += light.rgb * 0.08 * sin(clock * 2.4 - up * 5.0);
	float thin = mix(0.3, 1.0, smoothstep(0.0, 0.45, up)) * mix(0.9, 0.66, smoothstep(0.1, 0.5, bright));
	COLOR.rgb = mix(washed, mix(COLOR.rgb, vec3(1.0), 0.35), eyes);
	COLOR.a *= mix(thin, 1.0, eyes) * shown;
	// Below its feet it is still in the ground while it gets up, coming clear as it is nearly out.
	COLOR.a *= max(smoothstep(0.8, 1.0, risen), 1.0 - smoothstep(0.0, 3.0, p.y));
}
