shader_type canvas_item;
// A body coming apart into light as it vanishes, and together again as it comes back (`body_dissolve.gd`):
// what the body is drawn with, eaten from its feet up to its head along a torn edge that glows, as the
// Last Mourner's shroud is (content/bosses/last_mourner/shroud.gdshader). On every part of the body at
// once: the place is the world's, so the edge runs through a staff and its face as one.

#include "res://core/display/art_detail.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"

uniform vec2 feet = vec2(0.0);  // where the body stands, in the world
uniform float tall = 32.0;      // how far up from there it reaches
uniform float gone = 0.0;       // 0 whole, 1 all of it gone
uniform float clock = 0.0;
uniform vec4 light : source_color = vec4(1.0); // the glow of its edge

varying vec2 lies_at;

void vertex() {
	BODY_SHADE_VERTEX(0)
	lies_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// A whole-number hash: the same speckle on every GPU, however long the clock has run.
float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell) + 32768) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = art_centre(lies_at - feet);
	float up = clamp(-p.y / tall, 0.0, 1.0);
	float torn = noise(vec2(p.x * 0.32, p.y * 0.22 + clock * 1.6)) * 0.6 + noise(p * 0.9) * 0.4;
	// The numbers of BodyDissolve.freed: a mote leaves as the edge passes where it was.
	float eaten = gone * 1.32 - up * 0.85 - torn * 0.45;
	float begun = smoothstep(0.0, 0.15, gone);
	float edge = smoothstep(-0.34, -0.06, eaten) * begun;
	COLOR.rgb *= body_shaded_at(shade_world, shade_stands);
	COLOR.rgb = mix(COLOR.rgb, mix(light.rgb, vec3(1.0), step(-0.1, eaten) * 0.6), floor(edge * 4.0 + 0.5) / 4.0);
	COLOR.a *= gone > 0.0 ? step(eaten, 0.0) : 1.0;
}
