shader_type canvas_item;
// The wizard's shadow in a lit window's light on the castle gardens' lawn (gameplay/feel/window_watcher.gd):
// a tall hat, a beard and shoulders and his staff, dark where the window's light lies and nowhere else, so he
// is cut off by the arch, dimmed by the leads and gone past the frame. Drawn with the window's own picture,
// its sill at the top: he stands on the sill, his hat's tip towards the arch.
//
// A shadow thrown this far has a soft edge, SOFT wide, so his slow moves glide over the art's pixels.
// Compiles on both renderers: two varyings, no return inside a loop, no texelFetch.

// The window picture's size (its own pixels).
uniform vec2 picture = vec2(300.0, 500.0);
// How far his head is turned (-1 west, 0 to the glass, 1 east), how close he leans (0 to 1), how far aside he
// has walked (the great window's units), and his breath (the same units).
uniform float turn = 0.0;
uniform float lean = 0.0;
uniform float aside = 0.0;
uniform float breath = 0.0;

// He is drawn in the great window's units, whatever window he stands in.
const vec2 GREAT = vec2(150.0, 250.0);
// The grass in his shadow.
const vec3 DARK = vec3(0.0706, 0.1490, 0.1804);
const float DEPTH = 0.66;
const float SOFT = 1.6;
// How much bigger his shadow is as he leans to the glass.
const float LOOM = 0.15;

varying vec2 at;
// The node's own fade: in fragment(), COLOR holds the picture's alpha too.
varying float fade;

void vertex() {
	at = VERTEX;
	fade = COLOR.a;
}

// Each part of him as how far inside it `p` lies (below 0: outside), about in units.
float ball(vec2 p, vec2 middle, vec2 radius) {
	return (1.0 - length((p - middle) / radius)) * min(radius.x, radius.y);
}

float figure(vec2 p) {
	float side = abs(turn);
	// The head and all on it go a little the way he looks.
	vec2 h = p - vec2(turn * 3.0, 0.0);
	float up = clamp((h.y - 150.0) / 67.0, 0.0, 1.0);
	float tip = -8.0 * up * up * (1.0 + 0.6 * side) * (turn > 0.0 ? mix(1.0, 1.5, side) : mix(1.0, -1.5, side));
	float hat = min(min(h.y - 150.0, 217.0 - h.y), 14.5 * (1.0 - up) + 1.0 - abs(h.x - tip));
	float brim = ball(h, vec2(0.0, 150.0 + turn * h.x * 0.05), vec2(29.0 - 3.0 * side, 5.0));
	float head = ball(h, vec2(0.0, 136.0), vec2(11.0, 17.0));
	// Seen from the side, a long nose and the beard's point before him.
	float nose = ball(h, vec2(turn * 14.0, 139.0), vec2(1.0 + 7.0 * side, 1.0 + 1.8 * side));
	float beard = ball(h, vec2(turn * 9.0, 121.0), vec2(8.0, 14.0));
	float slope = sqrt(clamp((125.0 - p.y) / 22.0, 0.0, 1.0));
	float body = min(125.0 - p.y, 9.0 + 14.0 * slope + 0.05 * max(100.0 - p.y, 0.0) - abs(p.x));
	float staff = min(1.9 - abs(p.x - 35.0), 170.0 - p.y);
	float knob = ball(p, vec2(35.0, 175.0), vec2(6.4));
	float arm = min(5.0 - abs(p.y - 100.0 - (p.x - 20.0) * 0.25), min(p.x - 10.0, 37.0 - p.x));
	return max(max(max(hat, brim), max(head, nose)), max(max(beard, body), max(staff, max(knob, arm))));
}

void fragment() {
	// The art pixel this is, by its middle, from the picture's top-left (0 to 1).
	vec2 share = (floor(at + picture * 0.5) + 0.5) / picture;
	// The light leans a little east as it falls, and he with it.
	float middle = 0.465 + 0.06 * share.y;
	vec2 p = vec2(share.x - middle, share.y) * GREAT;
	p /= 1.0 + LOOM * lean;
	p -= vec2(aside + breath, 0.0);
	float him = smoothstep(-SOFT, SOFT, figure(p));
	float light = smoothstep(0.10, 0.32, texture(TEXTURE, UV).a);
	COLOR = vec4(DARK, him * light * DEPTH * fade);
}
