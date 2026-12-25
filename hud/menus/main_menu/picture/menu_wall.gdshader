shader_type canvas_item;
render_mode blend_disabled;
// The shaft seen from below, sliding by: stones laid round the bright hole, smaller and lighter toward it.
// A tile of stones (R its shade, G how it faces along the shaft, B round it) is read by how far round and how
// far up a pixel looks, an art pixel at a time.

#include "res://hud/menus/main_menu/picture/menu_part.gdshaderinc"

uniform sampler2D stones : filter_nearest_mipmap, repeat_enable;
uniform sampler2D noise : filter_linear, repeat_enable;
// The rect's size and its top left, in the picture's pixels.
uniform vec2 size = vec2(1680.0, 960.0);
uniform vec2 corner = vec2(-200.0, -120.0);
uniform float hole_radius = 132.0;
// Courses of stone fallen past so far.
uniform float fallen = 0.0;

const float COURSES = 13.0;
const float TILE_COURSES = 8.0;
const float TILES_ROUND = 3.0;
const float TILE_PIXELS = 1024.0;

float bayer(vec2 p) {
	vec2 a = mod(floor(p), 2.0);
	vec2 b = mod(floor(p * 0.5), 2.0);
	float low = a.x * 2.0 + a.y * 3.0 - 4.0 * a.x * a.y;
	float high = b.x * 2.0 + b.y * 3.0 - 4.0 * b.x * b.y;
	return (low * 4.0 + high) / 16.0 - 0.47;
}

void fragment() {
	vec2 pixel = floor(UV * size) + 0.5 + corner;
	vec2 out_way = pixel - hole;
	float r = max(length(out_way), 1.0);
	vec2 radial = out_way / r;
	float turn = atan(out_way.y, out_way.x);
	float wobble = 1.0 + 0.045 * sin(turn * 3.0 + 1.0) + 0.025 * sin(turn * 7.0);
	float up = COURSES * hole_radius * wobble / r;
	float round_way = turn / TAU + 0.5;
	vec2 tile = vec2(round_way * TILES_ROUND, (up - fallen) / TILE_COURSES);
	// How many of the tile's pixels one of the picture's covers, worked out (never by neighbours: the seam).
	float dense = max(up / (r * TILE_COURSES), TILES_ROUND / (TAU * r)) * TILE_PIXELS;
	vec3 stone = textureLod(stones, tile, max(log2(dense), 0.0)).rgb;
	vec2 facing_way = stone.gb * 2.0 - 1.0;
	vec2 across = vec2(-radial.y, radial.x);
	vec3 normal = normalize(vec3(-radial * facing_way.x + across * facing_way.y, 0.62));
	// The hole's light down the shaft: warm near it, the deep's blue far below.
	float sky = pow(clamp((up - 1.0) / COURSES, 0.0, 1.0), 1.25);
	float near_hole = clamp(sky * 1.6 - 0.2, 0.0, 1.0);
	vec3 tint = mix(vec3(0.46, 0.56, 1.05), vec3(1.15, 0.86, 0.6), near_hole);
	vec3 light = vec3(0.095, 0.095, 0.21) + tint * sky * (0.5 + 1.25 * max(facing_way.x + 0.1, 0.0)) * 1.75 * hole_on;
	light += light_at(pixel, normal, TIME) * vec3(0.8, 0.8, 0.85) * mix(1.0, 0.45, near_hole);
	float level = bright(light);
	level = clamp(floor(level * 10.0 + 0.5 + bayer(pixel) * 0.8) / 10.0, 0.05, 1.5);
	vec3 colour = mix(vec3(0.27, 0.25, 0.37), vec3(0.36, 0.33, 0.44), stone.r) * stone.r * 1.35 * light / max(bright(light), 0.001) * level;
	// Blades of light out of the hole.
	float blades = texture(noise, vec2(round_way * 2.0, 0.13 + TIME * 0.004)).r * texture(noise, vec2(round_way * 5.0, 0.61 - TIME * 0.006)).g;
	float shaft_light = smoothstep(0.2, 0.55, blades) * clamp(1.0 - (r - hole_radius) / 760.0, 0.0, 1.0) * smoothstep(-0.5, 0.5, radial.y + 0.35);
	colour += vec3(1.0, 0.78, 0.48) * floor(shaft_light * 9.0 + 0.5 + bayer(pixel) * 0.9) / 9.0 * 0.4 * hole_on;
	// Streaks along the wall: it is they that fall upward past you.
	float lane = floor(round_way * 230.0);
	float chance = fract(sin(lane * 127.1) * 43758.5453);
	float along = fract(log(r) * 0.55 + TIME * (0.55 + 0.5 * chance) + chance * 7.0);
	float thin = step(abs(fract(round_way * 230.0) - 0.5) * r * TAU / 230.0, 0.6 + r / 700.0);
	float streak = step(0.72, chance) * thin * smoothstep(0.80, 0.97, along) * smoothstep(1.0, 0.985, along) * smoothstep(hole_radius * 1.25, hole_radius * 2.4, r);
	colour += vec3(0.72, 0.74, 1.0) * streak * 0.42 * hole_on;
	// A ring of glow about the hole and the spell, in flat steps.
	float ring = pow(clamp(1.0 - (r - hole_radius) / 240.0, 0.0, 1.0), 2.0);
	colour += vec3(1.0, 0.7, 0.36) * floor(ring * 8.0 + 0.5 + bayer(pixel) * 0.9) / 8.0 * 0.42 * hole_on;
	float round_spell = pow(clamp(1.0 - length(pixel - spell) / 330.0, 0.0, 1.0), 2.0);
	colour += vec3(1.0, 0.45, 0.34) * floor(round_spell * 9.0 + 0.5 + bayer(pixel) * 0.9) / 9.0 * 0.5 * spell_on * flicker(TIME);
	// Quiet and dark where the words are.
	float words = smoothstep(620.0, 40.0, pixel.x);
	colour *= 1.0 - 0.78 * floor(words * 10.0 + 0.5 + bayer(pixel) * 0.9) / 10.0;
	// COLOR comes in as the node's modulate: the drop ends in the dark by it.
	COLOR = vec4(colour * COLOR.rgb, 1.0);
}
