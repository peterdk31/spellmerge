shader_type canvas_item;
render_mode unshaded;
// The Favourite in the wizard's hand (gameplay/actor/staff_bearer.gd): a little darker than it was, so the eye finds
// him first, and lit where the light in it is: gathering in its curl, then a band that runs down its shaft to its foot.
uniform vec4 held : source_color = vec4(0.86, 0.82, 0.93, 1.0);
uniform vec4 glow : source_color = vec4(0.80, 0.62, 1.0, 1.0);
// x how strong it is (0 to 1), y where (0 its head, 1 its foot).
uniform vec2 light = vec2(0.0);
// Who is under it, one a seat: where in this picture (art px), and how far it lets them be seen (0 to 1).
uniform vec3 behind[4];
uniform float frames = 3.0;
// Its head has struck the floor: how deep it is in it (px, 0: not), and the height of the floor there (the world's px).
uniform vec2 sunk = vec2(0.0);
varying float world_y;
const float HEAD = 0.2;
const float FOOT = 0.95;
void vertex() { world_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y; }
void fragment() {
	vec4 art = texture(TEXTURE, UV);
	float off = abs(UV.y - mix(HEAD, FOOT, light.y)) / mix(0.24, 0.10, clamp(light.y * 3.0, 0.0, 1.0));
	// In steps, as all of him is.
	float lit = floor(clamp(1.0 - off, 0.0, 1.0) * light.x * 5.0 + 0.5) / 5.0;
	float lum = dot(art.rgb, vec3(0.3, 0.59, 0.11));
	COLOR = vec4(mix(art.rgb * held.rgb, glow.rgb * (0.55 + 0.75 * lum), lit * 0.75), art.a) * COLOR;
	vec2 at = vec2(fract(UV.x * frames) / frames, UV.y) / TEXTURE_PIXEL_SIZE;
	if (sunk.x > 0.0 && UV.y < 0.42 && world_y > sunk.y + 26.0 - sunk.x) { COLOR.a = 0.0; }
	for (int i = 0; i < 4; i++) { COLOR.a *= 1.0 - 0.72 * behind[i].z * smoothstep(80.0, 44.0, length(at - behind[i].xy)); }
}
