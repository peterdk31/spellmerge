shader_type canvas_item;
// A ghost's eyes as its body is laid together (`ghost_look.gd`): marked, so `ghost.gdshader`, which draws the
// whole of it, knows them. The mark is a purple with no green in it, which no art has; how bright it is says how
// bright the eye was there. As its body vanishes they go pixel by pixel (`shown`).

uniform float shown = 1.0;

float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell) + 32768) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 8u) / 16777215.0;
}

void fragment() {
	float bright = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float marked = 0.5 + 0.5 * bright;
	COLOR.rgb = vec3(marked, 0.0, marked);
	COLOR.a *= shown >= 1.0 || hash(floor(UV / TEXTURE_PIXEL_SIZE)) < shown ? 1.0 : 0.0;
}
