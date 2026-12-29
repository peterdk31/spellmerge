shader_type canvas_item;
render_mode unshaded;
#include "res://core/display/time_drain.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"
// A canopy on ribs round a pole (`CanopyBody`, gameplay/actor/canopy_body.gd): a parasol's cloth, an
// umbrella's, a mushroom's cap. It is a real surface of revolution, seen from before and a little above:
// each pixel looks for the cloth nearest the eye, so it opens, shuts, turns, tips, tears and blows inside
// out in one shape, with no frames.
//
// Drawn on the grid of its texture's own pixels (two a world pixel) in the palette's flat shades, so it is
// pixel art that moves (docs/STYLE.md). The texture itself is not read: it is the still the game reads a
// body's colours from (tools/canopy_art.py draws it by these same rules), and its size is the room here.
//
// A rib runs out from the pole's top. It turns from `shape.x` (radians off the pole's own way down) at the
// top to `shape.y` at its end: shut (0.42, -0.1), open (1.5, 0.55), flat (1.5, 1.3), inside out (1.75, 2.5).

uniform vec4 shape = vec4(1.5, 0.55, 0.42, 0.0); // xy its ribs, z how far it is seen from above, w its furl
uniform vec4 sway = vec4(0.0, 0.0, 0.35, 0.0);   // xy the creepers' tips from their rest (world px), z its turn, w how far it is tipped off its pole
uniform vec4 look = vec4(0.35, 0.3, 0.0, 0.0);   // x how far it is grown over, y torn, z soaked, w what lies in its bowl
uniform vec4 state = vec4(0.0);                  // x hurt, y how far shots have worn it (0 to 1), z the pale of one just stopped, w how far it is levelled at whom it stops
uniform vec4 dents[3];                           // a ripple each: xy where (world px from the pole's top), z how far out, w how strong
uniform float floor_y = 1000000000.0;            // nothing under it is drawn (the world's y)
uniform float rib_long = 70.0;                   // world px
uniform vec2 top = vec2(72.0, 52.0);             // the pole's top in its picture (world px)
// What its inside is seen behind (the pole it stands on), and the pole's top in that picture (its own pixels).
uniform sampler2D pole_art : filter_nearest, repeat_disable;
uniform vec2 pole_top = vec2(0.0);

// Every other panel's cloth, the ones between, where the sun has bleached the first, a mended patch, what
// grows on it, its ribs: shadow, base and light.
uniform vec3 cloth_low : source_color = vec3(0.561, 0.176, 0.165);
uniform vec3 cloth_mid : source_color = vec3(0.878, 0.349, 0.184);
uniform vec3 cloth_high : source_color = vec3(1.0, 0.635, 0.235);
uniform vec3 pale_low : source_color = vec3(0.639, 0.624, 0.722);
uniform vec3 pale_mid : source_color = vec3(0.831, 0.816, 0.878);
uniform vec3 pale_high : source_color = vec3(0.957, 0.945, 0.918);
uniform vec3 worn_low : source_color = vec3(0.541, 0.353, 0.267);
uniform vec3 worn_mid : source_color = vec3(0.851, 0.604, 0.455);
uniform vec3 worn_high : source_color = vec3(0.961, 0.812, 0.659);
uniform vec3 patch_low : source_color = vec3(0.722, 0.502, 0.122);
uniform vec3 patch_mid : source_color = vec3(0.949, 0.761, 0.188);
uniform vec3 patch_high : source_color = vec3(1.0, 0.953, 0.651);
uniform vec3 leaf_low : source_color = vec3(0.184, 0.251, 0.133);
uniform vec3 leaf_mid : source_color = vec3(0.357, 0.447, 0.2);
uniform vec3 leaf_high : source_color = vec3(0.627, 0.678, 0.333);
uniform vec3 rib_low : source_color = vec3(0.239, 0.165, 0.18);
uniform vec3 rib_mid : source_color = vec3(0.478, 0.29, 0.208);
uniform vec3 rib_high : source_color = vec3(0.698, 0.478, 0.29);
uniform vec3 under_mid : source_color = vec3(0.29, 0.275, 0.388);
uniform vec3 under_high : source_color = vec3(0.478, 0.463, 0.58);
uniform vec3 outline : source_color = vec3(0.078, 0.071, 0.122);

const float PANELS = 8.0;
const int STEPS = 14;
// The leaves of its hem hang over it, so far (a share of a rib).
const float REACH = 1.07;
const float PATCHED = 6.0;
// How many leaves grow round it (a panel) and down it, and the panel the jungle has it from.
const float LEAF_LANES = 2.0;
const float LEAF_ROWS = 9.0;
const float GROWS_AT = 1.6;
const int CREEPERS = 5;
// Each creeper's panel and how long it is.
const vec2 CREEPER[5] = vec2[5](vec2(0.35, 25.0), vec2(1.0, 17.0), vec2(1.75, 29.0), vec2(2.5, 21.0), vec2(5.2, 14.0));
// Where each coconut lies in its bowl, the farthest first.
const int NUTS = 4;
const vec2 NUT[4] = vec2[4](vec2(-9.0, -34.0), vec2(10.0, -36.0), vec2(-22.0, -23.0), vec2(24.0, -25.0));
const vec3 LIT_FROM = vec3(-0.55, -0.62, 0.56);

varying vec4 tint;

// How bright its body's glow makes it at most, and how pale a blow does.
const float GLOW_MOST = 1.12;
const float PALE = 0.35;
varying float at_y;
varying flat vec4 turned; // the picture's own right and down, in the world
varying flat vec4 eyed; // xy `seen`, zw how it is tipped off its pole (its cosine and sine)
varying flat vec4 walk; // the first step down a rib and the turn from each to the next (cosine, sine)
varying flat vec4 hung[5]; // each creeper: xy its root, z how long it is (0: none), w above 0 before the cloth

// A whole-number hash: the same cell on every GPU.
float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(floor(cell)) + 32768) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float span() {
	float wide = shape.y - shape.x;
	return abs(wide) < 0.02 ? 0.02 : wide;
}

// How far out from the pole and down along it a rib is at `s` (0 the top, 1 its end).
vec2 rib(float s) {
	float at = shape.x + span() * s;
	return rib_long * vec2(cos(shape.x) - cos(at), sin(at) - sin(shape.x)) / span();
}

// The sine and cosine of how far it is seen from above.
vec2 seen() {
	float sn = sin(shape.z);
	return vec2(abs(sn) < 0.06 ? (sn >= 0.0 ? 0.06 : -0.06) : sn, cos(shape.z));
}

// How far along its ribs the cloth reaches at the panel coordinate `a`: it hangs in arcs between them.
float reaches(float a) {
	return 1.0 - 0.075 * sin(fract(a) * PI);
}

// Whether the cloth is torn away there: from its hem up, more in some panels than in others.
bool hole(float s, float a) {
	float panel = floor(a);
	float own = hash(vec2(panel, 91.0));
	// Shot at: every panel tears up from its hem, one after another, and into holes, till ribs and shreds are left.
	float shot = clamp(state.y * 1.12 - 0.42 * hash(vec2(panel, 53.0)), 0.0, 1.0);
	if (shot > 0.0) {
		float ragged = 0.14 * (noise(vec2(a * 9.0, s * 5.0 + 3.0)) - 0.5);
		float gap = abs(fract(a) - 0.5 + ragged) * 2.0;
		float from = 1.0 - 0.72 * shot;
		if (s > from && gap < (0.35 + 0.45 * shot) * smoothstep(from - 0.02, from + 0.28, s) + 0.1 * shot) {
			return true;
		}
		vec2 spot = vec2((fract(a) - 0.3 - 0.4 * own) * 0.8, s - 0.45);
		if (shot > 0.25 && length(spot) < 0.13 * shot + 0.05 * ragged) {
			return true;
		}
	}
	float deep = own > 0.42 ? look.y * (0.75 * own + 0.12) : max(0.0, look.y - 0.6) * 0.8;
	float start = 1.0 - deep;
	float middle = 0.35 + 0.3 * hash(vec2(panel, 17.0));
	float wide = (0.1 + 0.32 * look.y) * (s - start) / max(deep, 0.03);
	return s >= start && deep >= 0.03 && abs(fract(a) - middle + 0.1 * (noise(vec2(s * 22.0, panel * 7.0)) - 0.5)) < wide;
}

// Where the shots have torn the cloth off it, a rib is seen by itself.
bool bare_rib(float s, float a) {
	return state.y > 0.0 && s < 1.0 && min(fract(a), 1.0 - fract(a)) * TAU / PANELS * max(rib(s).x, 0.5) < 0.9;
}

// How soon a leaf is at its broadest: the lower, the longer its point.
const float LEAF_POINT = 0.55;

float leaf_edge(float down) {
	return sin(pow(min(1.0, down), LEAF_POINT) * PI);
}

// How far down a leaf the line round its tip starts (broader on its shaded side), and how many leaves lie in the shade
// of others. No rib runs down a leaf and no line round its stalk, or a canopy grown over reads as stripes.
const float LEAF_TIP = 0.45;
const float LEAF_SHADED = 0.2;
// How far across a leaf that line lies on its shaded side, and how much of that is asked on its lit side.
const float LEAF_LINE = 0.7;
const float LEAF_LIT_SIDE = 0.8;

// The leaf there, each row's tips over the next row's stalks: x its own number (below 0: none), y how far across it (-1
// to 1), z how far down it.
vec3 leaf(float s, float a) {
	vec3 found = vec3(-1.0);
	if (s >= 0.12 && look.x > 0.0) {
		for (int back = 0; back < 2; back++) {
			float row = floor(s * LEAF_ROWS + 0.55) - float(1 - back);
			if (row > LEAF_ROWS - 1.0 || found.x >= 0.0) {
				continue;
			}
			float down = (s * LEAF_ROWS + 0.55 - row) / 1.75;
			float odd = 0.5 * mod(row, 2.0);
			float lane = a * LEAF_LANES + odd;
			float cell = floor(lane);
			float own = hash(vec2(mod(cell, PANELS * LEAF_LANES), row + 40.0));
			float across = (lane - cell - 0.5) * 2.0 + 0.9 * (own - 0.5) * down;
			if (down >= 1.0 || abs(across) >= 0.95 * leaf_edge(down)) {
				continue;
			}
			float middle = (cell + 0.5 - odd) / LEAF_LANES;
			float away = abs(mod(middle - GROWS_AT + PANELS * 1.5, PANELS) - PANELS * 0.5) / (PANELS * 0.5);
			float bare = 0.2 + 1.35 * away - 1.15 * (look.x - 0.35) - 0.3 * (row / LEAF_ROWS - 0.5);
			if (noise(vec2(middle * 0.8 + 7.0, row * 0.45)) * 0.7 + own * 0.3 < bare || hole((row + 0.2) / LEAF_ROWS, mod(middle, PANELS))) {
				continue;
			}
			found = vec3(own, across, down);
		}
	}
	return found;
}

float ring(vec2 p, vec2 at, vec2 eye) {
	float front = (p.y - at.y * eye.y) / eye.x;
	return front * front + p.x * p.x - at.x * at.x;
}

// Whether `p` may lie within a pixel of the cloth: each ring's oval, let out by a step down the ribs. A walk
// far cheaper than the cloth's own.
bool near_cloth(vec2 p) {
	bool near = false;
	vec2 way = walk.xy;
	float wide = span();
	for (int i = 1; i <= STEPS; i++) {
		way = vec2(way.x * walk.z - way.y * walk.w, way.y * walk.z + way.x * walk.w);
		vec2 here = rib_long * vec2(walk.x - way.x, way.y - walk.y) / wide;
		vec2 off = (p - vec2(0.0, here.y * eyed.y)) / (abs(here.x) * vec2(1.0, abs(eyed.x)) + 7.0);
		near = near || dot(off, off) < 1.0;
	}
	return near;
}

// The cloth nearest the eye at `p` from the pole's top: x how far along its rib (below 0: none), y its panel
// coordinate, z its angle round the pole, w above 0 where its outside is seen.
vec4 cloth(vec2 p) {
	vec4 best = vec4(-1.0);
	float near = -1e9;
	vec2 eye = eyed.xy;
	float wide = span();
	// Each step's angle turned from the last one's: no sine or cosine in the walk.
	vec2 first = walk.xy;
	vec2 by = walk.zw;
	vec2 way = first;
	vec2 last = vec2(0.0);
	float f0 = ring(p, last, eye);
	for (int i = 1; i <= STEPS; i++) {
		way = vec2(way.x * by.x - way.y * by.y, way.y * by.x + way.x * by.y);
		vec2 here = rib_long * vec2(first.x - way.x, way.y - first.y) / wide;
		float f1 = ring(p, here, eye);
		vec2 share = vec2(0.0, 1.0);
		vec2 f = vec2(f0, f1);
		float from_y = last.y * eye.y;
		float to_y = here.y * eye.y;
		if (f0 > 0.0 && f1 > 0.0 && (p.y - from_y) * (p.y - to_y) < 0.0 && abs(p.x) < max(last.x, here.x) + 2.0) {
			// Between two rings of a narrow one: through its side, whose near half is the one seen.
			float middle = (p.y - from_y) / (to_y - from_y);
			float through = ring(p, rib((float(i - 1) + middle) * REACH / float(STEPS)), eye);
			if ((here.y > last.y) == (eye.x > 0.0)) {
				share.y = middle;
				f.y = through;
			} else {
				share.x = middle;
				f.x = through;
			}
		}
		if ((f.x > 0.0) != (f.y > 0.0)) {
			for (int again = 0; again < 2; again++) {
				float t = mix(share.x, share.y, f.x / (f.x - f.y));
				float g = ring(p, rib((float(i - 1) + t) * REACH / float(STEPS)), eye);
				if ((g > 0.0) == (f.x > 0.0)) {
					share.x = t;
					f.x = g;
				} else {
					share.y = t;
					f.y = g;
				}
			}
			float s = (float(i - 1) + mix(share.x, share.y, f.x / (f.x - f.y))) * REACH / float(STEPS);
			vec2 at = rib(s);
			float front = (p.y - at.y * eye.y) / eye.x;
			float angle = atan(p.x, front);
			float height = front * eye.y - at.y * eye.x;
			float a = mod((angle - sway.z - shape.w * s) / TAU * PANELS, PANELS);
			if (height > near && ((s < reaches(a) && !hole(s, a)) || leaf(s, a).x >= 0.0 || bare_rib(s, a))) {
				near = height;
				float turn = shape.x + wide * s;
				best = vec4(s, a, angle, cos(turn) * cos(angle) * eye.y + sin(turn) * eye.x > 0.0 ? 1.0 : 0.0);
			}
		}
		last = here;
		f0 = f1;
	}
	return best;
}

void vertex() {
	tint = COLOR;
	turned = vec4(normalize(MODEL_MATRIX[0].xy), normalize(MODEL_MATRIX[1].xy));
	vec2 eye = seen();
	eyed = vec4(eye, cos(sway.w), sin(sway.w));
	float by = span() * REACH / float(STEPS);
	walk = vec4(cos(shape.x), sin(shape.x), cos(by), sin(by));
	// The box its rings, its creepers and what lies in it fill: only that is drawn.
	vec4 box = vec4(-2.0, -2.0, 2.0, 2.0);
	for (int i = 1; i <= STEPS; i++) {
		vec2 at = rib(float(i) * REACH / float(STEPS));
		vec2 most = vec2(abs(at.x), abs(at.x * eye.x));
		box = vec4(min(box.xy, vec2(0.0, at.y * eye.y) - most), max(box.zw, vec2(0.0, at.y * eye.y) + most));
	}
	vec2 hem = rib(0.92);
	for (int n = 0; n < CREEPERS; n++) {
		float grown = CREEPER[n].y * clamp(look.x * 1.7 - 0.3 * hash(vec2(float(n), 5.0)), 0.0, 1.4);
		float angle = CREEPER[n].x / PANELS * TAU + sway.z + shape.w * 0.92;
		hung[n] = vec4(hem.x * sin(angle), hem.y * eye.y + hem.x * cos(angle) * eye.x, grown < 2.0 ? 0.0 : grown, cos(angle) * eye.x > -0.05 ? 1.0 : 0.0);
		if (grown >= 2.0) {
			// It hangs down in the world, so out to any side of the picture.
			vec2 down = vec2(turned.y, turned.w) * grown;
			vec2 aside = vec2(abs(sway.x) + 7.0);
			box = vec4(min(box.xy, hung[n].xy + min(down, vec2(0.0)) - aside), max(box.zw, hung[n].xy + max(down, vec2(0.0)) + aside));
		}
	}
	if (look.w > 0.0) {
		for (int n = 0; n < NUTS; n++) {
			box = vec4(min(box.xy, NUT[n] - 9.0), max(box.zw, NUT[n] + vec2(9.0, 23.0)));
		}
	}
	vec2 corner = UV / TEXTURE_PIXEL_SIZE * 0.5 - top;
	vec2 moved = clamp(corner, floor(box.xy) - 1.0, ceil(box.zw) + 1.0) - corner;
	VERTEX += moved * 2.0;
	UV += moved * 2.0 * TEXTURE_PIXEL_SIZE;
	BODY_SHADE_VERTEX(0)
	at_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

vec3 pick(vec3 low, vec3 mid, vec3 high, int shade) {
	return shade >= 2 ? high : (shade == 1 ? mid : low);
}

// How much lighter or darker the ripples of what drums on it make the cloth at `p`.
float rippled(vec2 p) {
	float all = 0.0;
	for (int i = 0; i < 3; i++) {
		if (dents[i].w > 0.0) {
			float off = distance(p, dents[i].xy) - dents[i].z;
			all += dents[i].w * cos(off * 0.55) * exp(-off * off * 0.018);
		}
	}
	return 0.95 * all;
}

vec3 colour(vec4 at, vec2 p) {
	float s = at.x;
	float a = at.y;
	vec2 eye = eyed.xy;
	float panel = floor(a);
	float across = fract(a);
	bool striped = mod(panel, 2.0) < 0.5;
	float wide = TAU * max(rib(s).x, 0.5) / PANELS;
	float edge = min(across, 1.0 - across) * wide;
	float turn = shape.x + span() * s;
	float hem = reaches(a);
	if (bare_rib(s, a) && hole(s, a + (across < 0.5 ? 0.14 : -0.14))) {
		return s < 0.96 ? rib_high : rib_mid;
	}
	if (at.w <= 0.0) {
		// Under it, in its own shade: only its ribs and its hem catch any light.
		if (edge < 0.55) {
			return s < 0.96 ? rib_high : rib_mid;
		}
		if (s > hem - 0.05) {
			return striped ? cloth_low : under_high;
		}
		return striped ? rib_low : under_mid;
	}
	float ct = cos(at.z);
	float st = sin(at.z);
	vec3 n = vec3(cos(turn) * st, cos(turn) * ct * eye.x - sin(turn) * eye.y, cos(turn) * ct * eye.y + sin(turn) * eye.x);
	// Shut, the cloth between two ribs folds out.
	float fold = 1.0 - smoothstep(0.42, 1.2, shape.x);
	n += vec3(ct, -st * eye.x, -st * eye.y) * (across - 0.5) * (0.7 + 1.9 * fold);
	// The light stays at the world's top left, however it is turned.
	vec3 light = normalize(vec3(dot(turned.xy, LIT_FROM.xy), dot(turned.zw, LIT_FROM.xy), LIT_FROM.z));
	float level = dot(normalize(n), light);
	vec3 grows = leaf(s, a);
	if (grows.x >= 0.0) {
		if (grows.x < LEAF_SHADED || (grows.z > LEAF_TIP && max(grows.y, -LEAF_LIT_SIDE * grows.y) > LEAF_LINE * leaf_edge(grows.z))) {
			return leaf_low;
		}
		float shown = level + 0.35 * (grows.x - 0.5) - 0.25 * grows.y;
		return shown > 0.72 ? leaf_high : (shown > 0.2 ? leaf_mid : leaf_low);
	}
	// Soaked, it is dark and has no shine.
	// Levelled, it is held out of its own shade.
	level += rippled(p) - 0.3 * look.z + 0.4 * state.w;
	int shade = level > 0.88 - (striped ? 0.0 : 0.14) ? 2 : (level > 0.12 ? 1 : 0);
	if (edge < 0.45 || abs(s - hem + 0.1) * rib_long < 0.4) {
		shade = max(0, shade - 1);
	}
	if (panel == PATCHED && s > 0.5 && s < 0.8 && across > 0.22 && across < 0.82) {
		float side = min(across - 0.22, 0.82 - across) * wide;
		float end = min(s - 0.5, 0.8 - s) * rib_long;
		if (min(side, end) < 1.1 && mod(floor(side < 1.1 ? s * 31.0 : across * 13.0), 2.0) < 0.5) {
			return rib_low;
		}
		return pick(patch_low, patch_mid, patch_high, shade);
	}
	if (!striped) {
		return pick(pale_low, pale_mid, pale_high, shade);
	}
	// Bleached where the sun stood longest: round its top, in worn patches.
	if (noise(vec2(a * 2.6 + 3.0, s * 5.0)) + 0.55 * (0.62 - s) > 0.62) {
		return pick(worn_low, worn_mid, worn_high, shade);
	}
	return pick(cloth_low, cloth_mid, cloth_high, shade);
}

// The creeper hanging from its hem at `p`: x its shade (below 0: none), y above 0 where it hangs before the
// cloth. It hangs down in the world, however the canopy is tipped.
vec2 creeper(vec2 p) {
	vec2 found = vec2(-1.0);
	for (int n = 0; n < CREEPERS; n++) {
		vec2 off = p - hung[n].xy;
		float grown = hung[n].z;
		if (grown <= 0.0 || dot(off, off) > (grown + 22.0) * (grown + 22.0)) {
			continue;
		}
		off = turned.xy * off.x + turned.zw * off.y;
		float v = off.y / grown;
		if (v < 0.0 || v > 1.0) {
			continue;
		}
		float aside = off.x - sway.x * v * v - 1.6 * sin(v * 4.0 + float(n));
		float before = hung[n].w;
		float beat = off.y / 4.6 + 0.5 * float(n);
		float side = mod(floor(beat), 2.0) < 0.5 ? 1.0 : -1.0;
		if (abs(aside) < 0.55) {
			found = vec2(0.0, before);
		} else if (aside * side > 0.0 && aside * side < 4.2 * sin(fract(beat) * PI) * (1.0 - 0.45 * v) && found.x < 0.0) {
			found = vec2(side < 0.0 && fract(beat) < 0.5 ? 2.0 : 1.0, before);
		}
	}
	return found;
}

// The coconuts lying in its bowl once it is blown inside out: their shade (3 the line round one), below 0
// where there is none.
float load_at(vec2 p) {
	float shade = -1.0;
	for (int n = 0; n < NUTS; n++) {
		vec2 off = p - NUT[n] - vec2(0.0, 14.0 * (1.0 - look.w));
		float far = dot(off, off);
		if (look.w > 0.05 && far < 72.0) {
			if (far > 60.0) {
				shade = 3.0;
				continue;
			}
			float lit = dot(off, vec2(dot(turned.xy, LIT_FROM.xy), dot(turned.zw, LIT_FROM.xy))) / 7.5;
			vec2 eyes = off - vec2(1.6, 0.4);
			shade = min(dot(eyes, eyes), dot(eyes + vec2(2.6, 0.6), eyes + vec2(2.6, 0.6))) < 0.7 ? 0.0 : (lit > 0.42 ? 2.0 : (lit > -0.42 ? 1.0 : 0.0));
		}
	}
	return shade;
}

bool behind_pole(vec2 p) {
	vec2 on = vec2(p.x * eyed.z - p.y * eyed.w, p.x * eyed.w + p.y * eyed.z) * 2.0 + pole_top;
	vec2 size = vec2(textureSize(pole_art, 0));
	return on.x > 0.0 && on.y > 0.0 && on.x < size.x && on.y < size.y && texture(pole_art, on / size).a > 0.5;
}

vec4 drawn(vec2 p, bool near) {
	vec4 found = near ? cloth(p) : vec4(-1.0);
	vec2 hangs = creeper(p);
	float nut = load_at(p);
	vec4 c = vec4(0.0);
	if (hangs.x >= 0.0 && (hangs.y > 0.0 || found.x < 0.0)) {
		c = vec4(pick(leaf_low, leaf_mid, leaf_high, int(hangs.x)), 1.0);
	} else if (nut >= 0.0 && (found.x < 0.0 || found.w > 0.0)) {
		c = vec4(nut > 2.5 ? outline : pick(rib_low, rib_mid, rib_high, int(nut)), 1.0);
	} else if (found.x >= 0.0) {
		c = vec4(colour(found, p), 1.0);
	}
	if (c.a > 0.0 && found.w <= 0.0 && !(hangs.x >= 0.0 && hangs.y > 0.0) && behind_pole(p)) {
		c.a = 0.0;
	}
	return c;
}

bool holds(vec2 p, bool near) {
	return creeper(p).x >= 0.0 || load_at(p) >= 0.0 || (near && cloth(p).x >= 0.0);
}

void fragment() {
	vec2 p = (floor(UV / TEXTURE_PIXEL_SIZE) + 0.5) * 0.5 - top;
	bool near = near_cloth(p);
	vec4 c = drawn(p, near);
	if (c.a <= 0.0 && !behind_pole(p)) {
		if (holds(p + vec2(0.5, 0.0), near) || holds(p - vec2(0.5, 0.0), near) || holds(p + vec2(0.0, 0.5), near) || holds(p - vec2(0.0, 0.5), near)) {
			c = vec4(outline, 1.0);
		}
	}
	// Its body's glow, held low: the cloth is nearly white as it is, and its pattern is to be read. Struck,
	// it goes pale.
	c.rgb = min(c.rgb * min(tint.rgb, vec3(GLOW_MOST)), vec3(1.0));
	c.rgb = mix(c.rgb, vec3(1.0), state.x * PALE);
	// A shot stopped: pale round the very spot, dying away outward.
	if (state.z > 0.0) {
		for (int i = 0; i < 3; i++) {
			c.rgb = mix(c.rgb, vec3(1.0, 0.98, 0.86), state.z * smoothstep(0.35, 1.0, dents[i].w) * (1.0 - smoothstep(4.0, 17.0, distance(p, dents[i].xy))));
		}
	}
	c.a *= step(at_y, floor_y);
	COLOR = vec4(drained(c.rgb * body_shaded_at(shade_world, shade_stands)), c.a * tint.a);
}
