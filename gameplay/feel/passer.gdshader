shader_type canvas_item;
// The wizard going by, seen through one arch of a hall (gameplay/feel/passer.gd). Drawn with the arch's own picture (the
// dark passage behind it), so he is there where that is and nowhere else. His sheet (art/castle/walker@2x.png,
// tools/castle_art/walker.py): his body's cell, then a slipper's. All in the arch picture's own pixels, nearest, so he
// stays crisp however slowly he goes.
// Compiles on both renderers: two varyings, no return inside a loop, no texelFetch.

uniform sampler2D walker : filter_nearest, repeat_disable;
uniform sampler2D flames : filter_nearest, repeat_disable;
// The arch picture's size and his sheet's (pixels), and his body's cell's width.
uniform vec2 picture = vec2(304.0, 384.0);
uniform vec2 sheet = vec2(490.0, 384.0);
uniform float body_wide = 380.0;
// Where he is from the arch's middle (pixels), and which way he goes (-1 west, as he is drawn; 1 east).
uniform float aside = 0.0;
uniform float way = -1.0;
// Each foot from under him (x ahead of him, y up), and how far he sinks (pixels).
uniform vec2 foot_a = vec2(0.0);
uniform vec2 foot_b = vec2(0.0);
uniform float sinks = 0.0;
// His candle's flame now, and how much of its light is in the arch (0 to 1).
uniform float flame = 0.0;
uniform float glow = 0.0;

// In his body's cell: the middle under him, his candle's wick. In his slipper's: its sole's middle.
const float MIDDLE = 220.0;
const vec2 WICK = vec2(74.0, 102.0);
const float SOLE = 60.0;
const float FLAMES = 8.0;
const vec2 FLAME = vec2(32.0, 60.0);
const vec3 WARM = vec3(0.62, 0.27, 0.10);

varying vec2 at;
// What the hall is drawn with (it fades in and out as one).
varying vec4 shown;

void vertex() {
	shown = COLOR;
	// By the sprite's own corners (it is centred): its picture may lie on a shared page, where UV is the page's.
	at = VERTEX + picture * 0.5;
}

vec4 part(sampler2D from, vec2 place, vec2 low, vec2 high, vec2 size) {
	vec4 found = textureLod(from, place / size, 0.0);
	float inside = step(low.x, place.x) * step(place.x, high.x - 0.01) * step(low.y, place.y) * step(place.y, high.y - 0.01);
	found.a = step(0.5, found.a) * inside;
	return found;
}

void fragment() {
	vec4 passage = texture(TEXTURE, UV);
	vec2 here = floor(at);
	// His own place: he is drawn going west.
	vec2 his = vec2((here.x + 0.5 - picture.x * 0.5 - aside) * -way + MIDDLE, here.y + 0.5);
	vec2 body_place = his - vec2(0.0, sinks);
	// The passage's wall in his candle's light, in flat steps.
	float far = length((body_place - WICK) / vec2(1.0, 0.86));
	float light = floor(clamp(1.0 - far / 230.0, 0.0, 1.0) * 5.0 + 0.5) / 5.0;
	vec3 colour = passage.rgb + (WARM * 0.75 + passage.rgb * 1.6) * light * glow;
	// Behind to before: a slipper, the other, his body, the flame.
	vec2 slipper = vec2(body_wide - MIDDLE + SOLE, 0.0);
	vec4 far_foot = part(walker, his + slipper + vec2(foot_b.x + 40.0, foot_b.y + 6.0), vec2(body_wide, 0.0), sheet, sheet);
	colour = mix(colour, far_foot.rgb * 0.7, far_foot.a);
	vec4 near_foot = part(walker, his + slipper + vec2(foot_a.x + 40.0, foot_a.y), vec2(body_wide, 0.0), sheet, sheet);
	colour = mix(colour, near_foot.rgb, near_foot.a);
	vec4 body = part(walker, body_place, vec2(0.0), vec2(body_wide, sheet.y), sheet);
	colour = mix(colour, body.rgb, body.a);
	vec2 burning = body_place - WICK + vec2(FLAME.x * 0.5, FLAME.y - 6.0);
	vec2 cell = vec2(floor(flame) * FLAME.x, 0.0);
	vec4 fire = part(flames, burning + cell, cell, cell + FLAME, vec2(FLAME.x * FLAMES, FLAME.y));
	colour = mix(colour, fire.rgb, fire.a);
	COLOR = vec4(colour, passage.a) * shown;
}
