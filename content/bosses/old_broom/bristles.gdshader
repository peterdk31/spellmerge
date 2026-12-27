shader_type canvas_item;
render_mode unshaded;
#include "res://core/display/time_drain.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"
// The Old Broom's bristles (docs/milestones/boss-old-broom-2.md, "How it looks"): three layers of
// straw, each strand drawn, bound under its block by two rows of stitches, worn down to one side. They
// bend against the way it goes, splay on the floor and burn strand by strand.
//
// Drawn on the grid of its texture's own pixels (two a world pixel) in the palette's flat shades, so it
// is pixel art that moves (docs/STYLE.md); only its flames' glow is soft. The texture itself is not
// read: it is the still the game reads a body's colours from, and its size is the room here. What the
// strands do comes from `BrushBody` (gameplay/actor/brush_body.gd), already on springs.

uniform float clock = 0.0;
uniform vec4 bend = vec4(0.0);   // the tips from their rest (world px): xy the front ones, zw the back
uniform float press = 0.18;      // below 0 lifted, 1 splayed on the floor
uniform vec4 state = vec4(0.0);  // x wind-up, y going, z dazed, w hurt
uniform float shiver = 0.0;      // px
uniform float alight = 0.0;      // how far the fire has taken it
uniform float floor_y = 1000000000.0; // nothing under it is drawn (the world's y)
uniform float wide_end = 41.0;   // half how wide they are on the floor (world px)
uniform int layer = 0;           // 0 the strands, 1 their flames

uniform vec3 outline : source_color = vec3(0.078, 0.071, 0.122);
uniform vec3 wood_low : source_color = vec3(0.239, 0.165, 0.18);
uniform vec3 wood_mid : source_color = vec3(0.478, 0.29, 0.208);
uniform vec3 wood_high : source_color = vec3(0.698, 0.478, 0.29);
uniform vec3 straw_low : source_color = vec3(0.722, 0.502, 0.122);
uniform vec3 straw_mid : source_color = vec3(0.949, 0.761, 0.188);
uniform vec3 straw_high : source_color = vec3(1.0, 0.953, 0.651);
uniform vec3 fire_low : source_color = vec3(0.561, 0.176, 0.165);
uniform vec3 fire_mid : source_color = vec3(0.878, 0.349, 0.184);
uniform vec3 fire_high : source_color = vec3(1.0, 0.635, 0.235);
uniform vec3 cord : source_color = vec3(0.831, 0.816, 0.878);
uniform vec3 cord_low : source_color = vec3(0.639, 0.624, 0.722);

// Where they are bound, how long they are and half how wide, there and on the floor (world px from the
// texture's middle, y down); the floor is FLOOR_Y.
const float TOP_Y = -13.0;
const float LONG = 30.0;
const float FLOOR_Y = 17.0;
const float WIDE_TOP = 23.0;

varying vec4 tint;
varying float at_y;

void vertex() {
	BODY_SHADE_VERTEX(0)
	tint = COLOR;
	at_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

// A whole-number hash: the same strand on every GPU, however long the clock has run.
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

// The strand of layer `at` (0 the front, 2 the back) a point is on: x its number, y where across it
// (0 to 1), z how far down it (1 its tip), w where across the whole brush (-1 to 1). x below 0: none.
vec4 strand(vec2 p, int at) {
	float back = float(at);
	vec2 hang = mix(bend.xy, bend.zw, back * 0.5);
	float held = clamp(press, -1.0, 1.4);
	// Swept toward the eye they are foreshortened, away from it drawn out; pressed they are lower.
	float along = LONG * (1.0 + 0.017 * clamp(hang.y, -12.0, 12.0)) * (1.0 - 0.1 * max(held, 0.0));
	float v = (p.y - TOP_Y) / along;
	if (v < 0.0 || v > 1.25) {
		return vec4(-1.0);
	}
	float curl = v * v;
	// The end that lies on the floor is dragged: it bends more than what stands over it.
	float x = p.x - hang.x * (0.55 * curl + 0.45 * curl * curl * v);
	x -= sin(clock * 1.3 + v * 2.6 + back * 1.4) * (0.7 + 2.6 * state.z) * curl;
	x -= sin(clock * 71.0 + p.y * 0.9 + back * 2.0) * shiver * curl;
	float wide = mix(WIDE_TOP, wide_end - 1.5 * back, pow(v, 0.8));
	wide += held * 5.0 * smoothstep(0.35, 1.0, v) * (0.6 + 0.4 * v);
	wide -= back * 0.6;
	float u = x / wide;
	if (abs(u) > 1.12) {
		return vec4(-1.0);
	}
	float many = at == 0 ? 30.0 : (at == 1 ? 37.0 : 43.0);
	float seed = 11.0 + back * 23.0;
	float s = (u * 0.5 + 0.5) * many + 4.0;
	s += (noise(vec2(u * 7.0 + seed, v * 2.6 + seed)) - 0.5) * 1.8 * v;
	float number = floor(s);
	float across = s - number;
	float own = hash(vec2(number, seed));
	float tuft = hash(vec2(floor(number / 4.0), seed + 3.0));
	// How far out it reaches: worn down to the right, tuft by tuft, the back ones a little longer.
	float reach = 1.0 - 0.17 * own - 0.12 * tuft - 0.1 * smoothstep(-0.2, 1.0, u) + 0.035 * back;
	// The stray ones at its sides.
	if (abs(u) > 0.97) {
		reach *= own > 0.55 ? 0.86 : 0.35;
	}
	float down = v / reach;
	if (down > 1.0) {
		return vec4(-1.0);
	}
	// Each ends in a point, and the tufts part toward their ends.
	float slim = 0.5 - 0.34 * smoothstep(0.62, 1.0, down) * (0.4 + own);
	float in_tuft = fract(number / 4.0);
	float parted = (in_tuft < 0.1 ? 1.0 : 0.0) * smoothstep(0.45, 0.95, down) * step(0.35, tuft);
	if (abs(across - 0.5) > slim || (parted > 0.3 && across < parted * 0.9)) {
		return vec4(-1.0);
	}
	return vec4(number, across, down, u);
}

// How much of the strand across at `u` burns: it starts at the brush's left end and runs along it.
float taken(float u, float own) {
	float start = 0.62 * clamp(u * 0.5 + 0.5, 0.0, 1.0) + 0.14 * own;
	return smoothstep(start, start + 0.24, alight);
}

vec3 colour(vec4 at, int back, vec2 p) {
	float seed = 11.0 + float(back) * 23.0;
	float own = hash(vec2(at.x, seed));
	float tuft = hash(vec2(floor(at.x / 4.0), seed + 3.0));
	// Old straw: gold where it catches the light, brown where it is worn.
	vec3 low = back == 0 ? wood_mid : (back == 1 ? wood_mid : wood_low);
	vec3 mid = back == 0 ? (tuft > 0.45 ? wood_high : straw_low) : (back == 1 ? wood_mid : wood_low);
	vec3 high = back == 0 ? straw_mid : (back == 1 ? wood_high : wood_mid);
	// Lit from the top left: a strand's left side and the brush's left, its lower end darker.
	float light = 0.5 + 0.28 * (0.5 - at.y) + 0.3 * (own - 0.5) + 0.28 * (tuft - 0.5) - 0.2 * at.w;
	light -= 0.3 * smoothstep(0.55, 1.0, at.z) + 0.45 * smoothstep(0.16, 0.0, at.z);
	light += 0.16 * smoothstep(0.1, 0.35, at.z) * (1.0 - smoothstep(0.35, 0.6, at.z));
	vec3 c = light > 0.74 ? high : (light > 0.42 ? mid : low);
	float fire = taken(at.w, own);
	if (fire > 0.0) {
		// It burns from its tip up: glowing at the end, charred where the fire stands.
		float line = 1.0 - fire * (0.62 + 0.2 * own) - 0.08 * noise(vec2(at.x * 0.7, clock * 5.0));
		float hot = at.z - line;
		if (hot > 0.0) {
			float beat = noise(vec2(at.x * 1.3, clock * 4.0 - at.z * 3.0));
			float heat = hot * 1.5 + 0.5 * beat - 0.12 * float(back);
			c = heat > 0.85 ? straw_high : (heat > 0.55 ? fire_high : (heat > 0.25 ? fire_mid : fire_low));
		} else if (hot > -0.12) {
			c = back == 0 ? wood_mid : wood_low;
		}
	}
	return c;
}

// The strands at a point: their colour, alpha 0 where there is none.
vec4 straw(vec2 p) {
	vec4 shown = vec4(0.0);
	for (int at = 0; at < 3; at++) {
		vec4 found = strand(p, at);
		if (found.x >= 0.0) {
			vec3 c = colour(found, at, p);
			if (at == 0) {
				// Two rows of stitches hold the front ones, bending with them.
				float row = p.y - TOP_Y;
				float dip = 1.6 * found.w * found.w;
				bool first = abs(row + dip - 6.5) < 0.9;
				bool second = abs(row + dip - 10.5) < 0.9;
				if ((first || second) && fract(found.x * 0.5 + (first ? 0.0 : 0.5)) < 0.5 + 0.3 * press) {
					c = found.y < 0.6 ? cord : cord_low;
				}
			}
			shown = vec4(c, 1.0);
			break;
		}
	}
	return shown;
}

bool holds(vec2 p) {
	return strand(p, 0).x >= 0.0 || strand(p, 1).x >= 0.0 || strand(p, 2).x >= 0.0;
}

void fragment() {
	vec2 texels = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = (floor(UV * texels) + 0.5 - texels * 0.5) / 2.0;
	vec4 c = vec4(0.0);
	if (layer == 0) {
		c = straw(p);
		if (c.a <= 0.0 && p.y > TOP_Y - 1.0 && p.y < FLOOR_Y + 6.0) {
			if (holds(p - vec2(0.5, 0.0)) || holds(p + vec2(0.5, 0.0)) || holds(p - vec2(0.0, 0.5)) || holds(p + vec2(0.0, 0.5))) {
				c = vec4(outline, 1.0);
			}
		}
		if (state.w > 0.0 && c.a > 0.0) {
			// Struck: it goes pale, its lit side first.
			c.rgb = mix(c.rgb, vec3(1.0), state.w * 0.75);
		}
	} else if (alight > 0.0) {
		// Its flames: tongues that lick up off the burning ends and lean after the way it goes.
		float up = FLOOR_Y - p.y;
		float lean = p.x - bend.x * (0.62 - up * 0.012) - sin(clock * 3.0 + up * 0.2) * 1.5;
		float u = lean / (wide_end - 1.0 + 5.0 * press);
		if (abs(u) < 1.15 && up > 0.0 && up < 40.0) {
			float fire = taken(clamp(u, -1.0, 1.0), 0.5);
			float tongue = noise(vec2(lean * 0.17, up * 0.075 - clock * 2.6)) * 0.65 + noise(vec2(lean * 0.4 + 9.0, up * 0.16 - clock * 4.2)) * 0.35;
			// High at its sides, low before its face; it starts over the straw's ragged ends.
			float tall = mix(15.0, 31.0, smoothstep(0.45, 0.9, abs(u))) * (0.75 + 0.5 * state.x + 0.3 * state.y);
			float from = 3.0 + 5.0 * noise(vec2(lean * 0.35, clock * 3.0));
			float body = tongue * 1.45 - up / tall - 0.2 - 2.5 * max(abs(u) - 0.9, 0.0) - 0.22 * max(from - up, 0.0);
			body = body * fire - (1.0 - fire);
			if (body > 0.0) {
				c = vec4(body > 0.46 ? straw_high : (body > 0.28 ? fire_high : (body > 0.12 ? fire_mid : fire_low)), body > 0.12 ? 0.85 : 0.6);
			} else if (body > -0.3) {
				float glow = 1.0 + body / 0.3;
				c = vec4(fire_mid, 0.2 * glow * glow * fire);
			}
		}
	}
	c.a *= step(at_y, floor_y);
	COLOR = c * tint;
	if (layer == 0) {
		COLOR.rgb *= body_shaded_but_light(shade_world, shade_stands, COLOR.rgb * alight);
	}
	COLOR.rgb = drained(COLOR.rgb);
}
