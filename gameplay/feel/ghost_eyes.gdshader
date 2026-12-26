shader_type canvas_item;
// A ghost's eyes as its body is laid together (`ghost_look.gd`): marked, so `ghost.gdshader`, which draws the
// whole of it, knows them. The mark is a purple with no green in it, which no art has; how bright it is says how
// bright the eye was there.

void fragment() {
	float bright = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float marked = 0.5 + 0.5 * bright;
	COLOR.rgb = vec3(marked, 0.0, marked);
}
