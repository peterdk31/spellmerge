// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// A flat cover kind's look (gameplay/feel/cover_flat.gd; the floor's look, docs/milestones/floor-look.md):
// one sprite a room, its texture (and `cells`) the room's cover grid (a texel a cell,
// `CoverLayout.CELL` px of the world): red the state the cell shows (its index in its kind's states),
// green when it began to show it (Feel's clock, `cover_view_time`'s), blue the state it showed before, alpha
// what is round it, packed by cover_flat.gd (`NB_*`, `MIXED`, `FLAMES`, `LEND`), so a pixel reads one texel
// but where looks meet or move. The sprite is scaled by the cell's side, so UV * the grid's size * CELL *
// art_detail is the room's art pixel. The cells stay the game's grid; only the look is shaped.
//
// **Shape.** What lies on the cells is drawn as one round, joined shape, like something spilt, never as the cells: each
// cell spreads over its neighbours by a quadratic B-spline (three cells wide, so a cell's own 3 x 3 is all a pixel
// needs), and the liquid lies where the sum is over LEVEL. A straight edge lies about on its cells' own, a corner is round,
// a bend is filled, and nowhere is the drawn edge farther than a third of a cell from the cells'
// (tests/gameplay/feel/test_liquid_edge.gd checks every neighbourhood). The sum and its slope also say how
// far in from the bank a pixel lies and which way the bank faces. Whole art pixels: no blur (docs/STYLE.md).
//
// **Looks** (`look_*`): a state's look is a material's shades in the way of its surface (CoverState.FlatSurface, the
// liquids of liquid.gdshaderinc): WATER clear, with rings where something touched it (`rings`); ICE a raised
// sheet, cracks and a shine that widens where the spell light is on it; STEAM water with wisps rising as it goes;
// OIL heavy and black, its shine in the light near it; FIRE that oil between flames that stand up from it;
// SCORCH soot, its edge crumbling, with embers that wink out; PLAIN its base and glints. A look whose spark has the
// alpha 1 crackles with it (live water).
//
// **Motion** (`states`: its look, the look under it, CoverState.FlatMotion, its seconds): a moving state's look
// covers its cell from 0 to 1 as its front passes the cell (`depths`: how deep in its puddle the cell lies), and
// what it leaves is the look under it, or none. The amounts are spread as the cells are, so a front runs along the
// same round shape, from cell to cell without a seam: GROW from the puddle's middle out, SHRINK from its
// edge in, GROW_IN from its edge in. Water the sea draws back from (`depths` green below 0) breaks up in
// pools instead (`pools`): its rows go one after another as one sheet.
//
// `shimmer` off (the effects' Low row) holds everything still but what is dangerous (`danger_time`). **Trace** (`traces`, its alpha the seconds): a cell
// undrawn now whose last state leaves a mark (dried water's damp, steam's scorch) shows a sparse speckle of
// it in the round shape of what lay there, thinning away in 4 steps.

#include "res://gameplay/feel/light_views.gdshaderinc"
#include "res://gameplay/feel/liquid.gdshaderinc"

const float CELL = 16.0;
const int STATES = 20;
const int LOOKS = 10;
const int RINGS = 12;
// The most seconds between two neighbouring cells the same wave lets go of.
const float SEA_APART = 0.5;
// Cells a texel of `open_water` (OpenWater.PITCH).
const float OPEN_PITCH = 3.0;
// A cell's drawn neighbours, by bit (CoverFlat.NEIGHBOURS): left, right, up, down, then up-left, up-right, down-left,
// down-right; then whether looks meet or move among it and them, whether one of them burns, and (from LEND up) the
// state of a drawn one, which an undrawn cell's rounded bends are drawn in.
const int MIXED = 256;
const int FLAMES = 512;
const int LEND = 1024;
// How much must lie at a place for it to be drawn, how much the edge wanders round that, and how far round the
// middle of a cell that is not drawn stays bare whatever lies round it (cells).
const float LEVEL = 0.44;
const float WANDER = 0.05;
const float BARE = 0.24;
// Two cells that touch only at a corner lie apart, since nothing runs from one to the other there (a cell spreads to the
// four beside it, gameplay/cover/cover.gd): how much is taken off at that corner, and how far round it (cells).
const float PARTED = 0.2;
const float PARTED_REACH = 0.3;
// The clocks of what plays in frames (frames a second), and the light's brightest channel from which ice's shine
// widens and turns white-hot (the apply rect's lit and bright steps, SpellLight.lit_steps .y, .w).
const float SHIMMER_FPS = 6.0;
const float WISP_FPS = 12.0;
const float CRACKLE_FPS = 12.0;
// The frames a second of what is dangerous at the effects' Low row.
const float DANGER_LOW_FPS = 8.0;
// A flame is its own light: what it holds up against a dark room's shade.
const float FLAME_LIT = 1.3;
const float ICE_LIT = 0.16;
const float ICE_BRIGHT = 0.45;
// How long a ring runs (s; cover_rings.gd, SECONDS).
const float RING_SECONDS = 1.1;
// CoverState.FlatMotion.
const int GROW = 1;
const int SHRINK = 2;
const int CRACKLE = 3;

// Feel's clock, one global uniform for every view (gameplay/feel/cover_clock.gd).
global uniform float cover_view_time;
// Art pixels a world pixel (ArtDetail, core/display/art_detail.gd: CoverFlat.DETAIL, 2): a cell is
// 16 world px, 16 * art_detail art px; every shape, detail and step is whole art pixels.
uniform int art_detail = 1;
// The room's top-left corner in the world (the sprite's place), for the light grid's world point.
uniform vec2 room_origin = vec2(0.0);
// The effects' row's animated detail (EffectsQuality.floor_shimmer).
uniform bool shimmer = true;
// Clear water, a room's to choose (`RoomSea`): the floor seen through a thin sheet of this, a bright line along its
// edge and a slow net of light where it lies wide. Alpha 0: the water every other place has.
uniform vec4 clear_water : source_color = vec4(0.0);
uniform vec4 clear_light : source_color = vec4(0.0);
// White heat (Bone's light).
uniform vec4 white_hot = vec4(0.957, 0.945, 0.918, 1.0);
// The room's cover grid (the sprite's own texture, handed again whenever it is).
uniform sampler2D cells : filter_nearest;
// Each moving cell's distance from its motion's edge (red, cells at its middle) and its motion's most (green), worked
// out by cover_flat.gd as the motion begins.
uniform sampler2D depths : filter_nearest;
// How open the water is round each place (open_water.gd).
uniform sampler2D open_water : filter_linear, repeat_disable;
// Where something touched the water: its place (world px), when (Feel's clock) and how far its ring runs (px).
uniform int ring_count = 0;
uniform vec4 rings[RINGS];
// A state's look and the look under it (-1: none), its motion and how long that takes (s); the mark it leaves (alpha:
// its seconds).
uniform vec4 states[STATES];
uniform vec4 traces[STATES];
// A look's shades (the shadow's alpha its CoverState.FlatSurface) and its spark's light (alpha 1: it crackles; 0.5: it gives it off, STEAM, FIRE and SCORCH).
uniform vec4 look_shade[LOOKS];
uniform vec4 look_base[LOOKS];
uniform vec4 look_light[LOOKS];
uniform vec4 look_spark[LOOKS];

void vertex() {
	LIGHT_VIEW_FIND;
}

uint pixel_hash(ivec2 p, int salt) {
	uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + uint(salt) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return h ^ (h >> 16u);
}

// Where the water the sea draws back from stands longest at art pixel `px` (0 to 1): pools and the necks between them, each cell
// alike whatever row it is of, so the rows go as one sheet that breaks up.
float pools(ivec2 px, int d) {
	float deep = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 p = vec2(px) / (float(d) * (k == 0 ? 26.0 : 9.0));
		ivec2 c = ivec2(floor(p));
		vec2 f = fract(p);
		f = f * f * (3.0 - 2.0 * f);
		vec4 at = vec4(uvec4(pixel_hash(c, 31), pixel_hash(c + ivec2(1, 0), 31), pixel_hash(c + ivec2(0, 1), 31), pixel_hash(c + ivec2(1, 1), 31)) % 256u) / 255.0;
		deep += mix(mix(at.x, at.y, f.x), mix(at.z, at.w, f.x), f.y) * (k == 0 ? 0.72 : 0.28);
	}
	return deep;
}

// How much later than `own` the sea let go of cell `cell`; SEA_APART or more: not in this wave, or not yet.
float sea_step(ivec2 cell, ivec2 size, float own) {
	if (cell.x < 0 || cell.y < 0 || cell.x >= size.x || cell.y >= size.y) {
		return SEA_APART;
	}
	vec2 texel = texelFetch(depths, cell, 0).rg;
	return texel.g < 0.0 && abs(texel.r - own) < SEA_APART ? texel.r - own : SEA_APART;
}

// When the sea let go of art pixel `px` (Feel's clock), by cell `cell` (the one it lies in, or the one that lends it its
// look): the cell's moment (`depths` red, where its green is below 0) at the cell's middle, and between two middles
// between theirs, so its rows have no seam; past the last cell let go, on at the pace of the two behind it.
float sea_start(ivec2 px, ivec2 cell, int side, ivec2 size) {
	vec2 off = (vec2(px - cell * side) + 0.5) / float(side) - 0.5;
	float own = texelFetch(depths, cell, 0).r;
	float at = own;
	for (int k = 0; k < 2; k++) {
		ivec2 to = k == 0 ? ivec2(1, 0) : ivec2(0, 1);
		float along = k == 0 ? off.x : off.y;
		float ahead = sea_step(cell + (along < 0.0 ? -to : to), size, own);
		float behind = sea_step(cell + (along < 0.0 ? to : -to), size, own);
		at += abs(along) * (ahead < SEA_APART ? ahead : (behind < SEA_APART ? -behind : 0.0));
	}
	return at;
}

// Ice's cracks: thin lines of its shadow, one or none a block of 10 world px, a hash of the block.
bool crack(ivec2 px, int d) {
	int b = 10 * d;
	ivec2 block = px / b;
	ivec2 l = px - block * b;
	uint h = pixel_hash(block, 7);
	int kind = int(h % 5u);
	int a = int((h >> 4u) % uint(b));
	int from = int((h >> 9u) % uint(b / 2));
	int len = b / 2 + int((h >> 13u) % uint(b / 2));
	if (kind == 1) {
		return l.x - l.y == a - b / 2 && l.y >= from && l.y < from + len;
	}
	if (kind == 2) {
		return l.x + l.y == a + b / 4 && l.y >= from && l.y < from + len;
	}
	if (kind == 3) {
		// A short run that steps down a pixel halfway along.
		return l.y == a / 2 + (l.x > from + len / 2 ? 1 : 0) && l.x >= from && l.x < from + len;
	}
	return false;
}

// Ice's shine: diagonal bands of its light (`wide` adds a pixel each side); 2: the band's middle.
int shine(ivec2 px, int d, bool wide) {
	int period = 23 * d;
	int k = (px.x + px.y) / period;
	if (pixel_hash(ivec2(k, 0), 9) % 3u == 0u) {
		return 0;
	}
	int at = (px.x + px.y) - k * period;
	int half_width = d + (wide ? d : 0);
	if (at < half_width * 2) {
		return at >= half_width - d / 2 && at < half_width + d / 2 + 1 ? 2 : 1;
	}
	return 0;
}

// A twinkle: a + of light, an art pixel each arm, round a few art pixels picked by a hash, played over
// 3 frames of an 8-frame cycle.
bool twinkle(ivec2 px, int t, int d) {
	bool lit = false;
	for (int k = 0; k < 5; k++) {
		ivec2 o = k == 0 ? ivec2(0) : (k == 1 ? ivec2(1, 0) : (k == 2 ? ivec2(-1, 0) : (k == 3 ? ivec2(0, 1) : ivec2(0, -1))));
		uint h = pixel_hash(px + o, 11);
		int phase = (t + int((h >> 8u) % 8u)) % 8;
		lit = lit || (h % uint(53 * d * d) == 0u && (phase == 2 || (k == 0 && (phase == 1 || phase == 3))));
	}
	return lit;
}

// Live water's arcs: a zig-zag of the spark's light an art pixel thick (it steps a pixel up or down
// each pixel along), across a block of 12 world px, a new one each frame.
bool arc(ivec2 px, int frame, int d) {
	int size = 12 * d;
	ivec2 block = px / size;
	ivec2 l = px - block * size;
	uint h = pixel_hash(block + ivec2(frame * 17, frame * 31), 13);
	if (h % 2u != 0u || l.x < d || l.x >= size - d) {
		return false;
	}
	int y0 = 3 * d + int((h >> 4u) % uint(6 * d));
	int run = 3 + int((h >> 8u) % 3u);
	int at = (l.x + int((h >> 12u) % 8u)) % (run * 2);
	return l.y == y0 + (at < run ? at : run * 2 - at) - run / 2;
}

// Steam's wisps: rising strokes an art pixel wide, curling a pixel aside every few, a block of
// 6 x 10 world px each, `share` of 8 of the blocks drawn, risen `rise` art px.
bool wisp(ivec2 px, int rise, int share, int d) {
	int w = 6 * d;
	int tall = 10 * d;
	int bx = px.x / w;
	int ly = (px.y + rise) % tall;
	uint h = pixel_hash(ivec2(bx, (px.y + rise) / tall), 17);
	if (int(h % 8u) >= share) {
		return false;
	}
	int y0 = int((h >> 4u) % uint(tall / 2));
	int len = 3 * d + int((h >> 7u) % uint(3 * d));
	int x = d + int((h >> 10u) % uint(w - 3 * d)) + ((ly / 3) % 3 == 1 ? 1 : 0);
	return px.x - bx * w == x && ly >= y0 && ly < y0 + len;
}

// How open the water is round art pixel `px`, 0 to 1: one read (open_water.gd).
float openness(ivec2 px, int d) {
	vec2 at = (vec2(px) + 0.5) / (CELL * float(d) * OPEN_PITCH) + 0.5;
	return textureLod(open_water, at / vec2(textureSize(open_water, 0)), 0.0).r;
}

// The look under state `s`'s while it moves (-1: none): its own, or what lay there before it grew over it.
int look_under(int s, float was) {
	int under = int(floor(states[s].y + 0.5));
	int before = int(was + 0.5);
	return under < 0 && int(states[s].z + 0.5) == GROW && was > -0.5 && before < STATES ? int(floor(states[before].x + 0.5)) : under;
}

// How much of the cell `at`, whose texel is `texel` and whose state is `s`, its state's look covers (0 to 1): all of it,
// or as far as its motion's front has passed it (.x); and as much of a cell just past the motion's edge (.y).
vec2 amount_of(ivec2 at, vec4 texel, int s) {
	int motion = int(states[s].z + 0.5);
	if (motion == 0 || motion == CRACKLE) {
		return vec2(1.0);
	}
	vec2 depth = texelFetch(depths, at, 0).rg;
	if (depth.g < 0.0) {
		// The sea's water: its own way of going (`sea_left`).
		return vec2(1.0);
	}
	// The front starts and ends where the drawn edge does (LEVEL, or half against another look), so it moves
	// from the state's first moment to its last however small the puddle is.
	float along = clamp((cover_view_time - texel.g) / states[s].w, 0.0, 1.0);
	vec2 lies = vec2(depth.r, -0.5);
	if (motion == SHRINK) {
		return clamp(lies + 0.5 - along * (depth.g + 0.2), 0.0, 1.0);
	}
	if (motion == GROW) {
		return clamp(lies - 0.5 - depth.g + mix(0.9, depth.g + (look_under(s, texel.b) >= 0 ? 1.8 : 1.0), along), 0.0, 1.0);
	}
	return clamp(along * (depth.g + 0.5) - lies + 0.5, 0.0, 1.0);
}

// What the bits `bits` (NB_*; `own`: the cell itself too) spread to a place whose weights are `wx`, `wy` and their slopes
// `dx`, `dy`: how much (.x), and its slope (.yz).
vec3 spread(int bits, float own, vec3 wx, vec3 wy, vec3 dx, vec3 dy) {
	vec3 up = vec3(ivec3(bits >> 4, bits >> 2, bits >> 5) & ivec3(1));
	vec3 mid = vec3(float(bits & 1), own, float((bits >> 1) & 1));
	vec3 low = vec3(ivec3(bits >> 6, bits >> 3, bits >> 7) & ivec3(1));
	vec3 rows = vec3(dot(up, wx), dot(mid, wx), dot(low, wx));
	return vec3(dot(rows, wy), dot(vec3(dot(up, dx), dot(mid, dx), dot(low, dx)), wy), dot(rows, dy));
}

// What is taken off `spread` at `c` (-0.5 to 0.5 round its cell's middle) where two cells touch only at the nearest
// corner, and its slope: `own`, the cell itself, `beside` and `over` the ones sharing a side at that corner, `across` the
// fourth (0 to 1 drawn, so it comes and goes as they do).
vec3 parted(vec2 c, float own, float beside, float over, float across) {
	vec2 from = c - 0.5 * sign(c);
	float left = 1.0 - dot(from, from) / (PARTED_REACH * PARTED_REACH);
	float much = max(min(own, across) - max(beside, over), min(beside, over) - max(own, across));
	if (left <= 0.0 || much <= 0.0) {
		return vec3(0.0);
	}
	return PARTED * much * vec3(left * left, -4.0 * left * from / (PARTED_REACH * PARTED_REACH));
}

// `parted` for a cell `own` whose neighbours are the bits `bits` (NB_*).
vec3 parted_bits(vec2 c, int bits, float own) {
	int beside = c.x < 0.0 ? 0 : 1;
	int over = c.y < 0.0 ? 2 : 3;
	int across = 4 + beside + 2 * (over - 2);
	ivec3 round_it = (ivec3(bits) >> ivec3(beside, over, across)) & ivec3(1);
	return parted(c, own, float(round_it.x), float(round_it.y), float(round_it.z));
}

// How far in (world px) from where `lies` (`spread`'s) is `level` a place is: exact along a straight edge, and never
// more than about a cell.
float bank(vec3 lies, float level) {
	float slope = dot(lies.yz, lies.yz);
	return CELL * (sqrt(slope + 2.0 * max(lies.x - level, 0.0)) - sqrt(slope));
}

// The weights of a cell and its two neighbours at `at` (-0.5 to 0.5 round its middle) along one side, and their slopes.
vec3 weights(float at) {
	return vec3(0.5 * (0.5 - at) * (0.5 - at), 0.75 - at * at, 0.5 * (0.5 + at) * (0.5 + at));
}

vec3 slopes(float at) {
	return vec3(at - 0.5, -2.0 * at, at + 0.5);
}

// The clock of what is dangerous, flames and live water's crackle: it runs at every effects' row, in slower frames at Low.
float danger_time() {
	return shimmer ? cover_view_time : floor(cover_view_time * DANGER_LOW_FPS) / DANGER_LOW_FPS;
}

vec4 water(vec4 shade, vec4 base, vec4 light, vec4 spark, vec2 p, ivec2 px, float down, float faces, float t, int d) {
	bool clear = clear_water.a > 0.0;
	Liquid w = liquid_set(clear ? LIQUID_CLEAR : LIQUID_WATER, shade.rgb, clear ? clear_water.rgb : base.rgb, clear ? clear_light.rgb : light.rgb, white_hot.rgb);
	vec4 colour = clear_liquid(p, down, faces, w, t);
	if (clear && down > 6.0) {
		// Where a tide has left it wide, the net of light the sea it came from has.
		float open = smoothstep(0.6, 0.9, openness(px, d));
		if (open > 0.0 && water_threads(p, t, 7.0, vec2(0.045, 0.085), vec2(0.060, 0.11)) < 0.02 * open) {
			colour = w.thin;
		}
	}
	for (int k = 0; k < ring_count; k++) {
		vec2 off = room_origin + p - rings[k].xy;
		float along = (cover_view_time - rings[k].z) / RING_SECONDS;
		if (max(abs(off.x), abs(off.y)) < rings[k].w + 2.0 && along >= 0.0 && along < 1.0) {
			colour = liquid_lay(colour, w.rim, 0.75 * water_ring(off, along, rings[k].w));
		}
	}
	if (spark.a > 0.75) {
		int frame = int(floor(danger_time() * CRACKLE_FPS));
		if (pixel_hash(px, frame + 1) % uint(41 * d * d) == 0u || arc(px, frame, d)) {
			return spark;
		}
	}
	return colour;
}

// Ice: a raised sheet, lit along the side toward the light, clouds frozen into it; nothing in it moves but its twinkles.
vec4 ice(vec4 shade, vec4 base, vec4 light, vec2 p, ivec2 px, float down, float faces, vec2 world, int d) {
	if (down < 1.7) {
		return faces > 0.0 ? mix(light, white_hot, 0.45) : (down < 1.1 ? shade : mix(base, light, 0.3));
	}
	if (crack(px, d)) {
		return shade;
	}
	float cloud = water_noise(p * 0.09) + 0.22 * (1.0 - smoothstep(1.0, 7.0, down));
	int band = shine(px, d, true);
	int t = shimmer ? int(floor(cover_view_time * SHIMMER_FPS)) : 0;
	bool grain = pixel_hash(px, 3) % uint(23 * d * d) == 0u;
	if (band > 0 || grain) {
		vec3 near = view_light(world);
		float lit = max(near.r, max(near.g, near.b));
		if (lit >= ICE_LIT || (band > 0 && shine(px, d, false) > 0)) {
			return lit >= ICE_BRIGHT && band != 1 ? white_hot : light;
		}
	}
	if (twinkle(px, t, d)) {
		return light;
	}
	return cloud > 0.66 ? mix(base, light, 0.55) : (cloud > 0.5 ? mix(base, light, 0.27) : (cloud < 0.28 ? mix(base, shade, 0.3) : base));
}

// A heavy liquid in the light near it, so a flame by a slick shows in it before it is lit: one read, only where it
// shines.
vec4 oil(vec4 shade, vec4 base, vec4 light, vec2 p, float down, float faces, float t, vec2 world) {
	Skin skin = thick_skin(p, down, faces, shade.rgb, base.rgb, t);
	float lit = 0.0;
	vec3 warm = light.rgb;
	if (skin.shine + skin.in_light > 0.0) {
		vec3 near = view_light(world);
		float most = max(near.r, max(near.g, near.b));
		lit = smoothstep(0.03, 0.35, most);
		warm = near / max(most, 0.001);
	}
	return vec4(thick_liquid(skin, light.rgb, lit, warm), 1.0);
}

// Scorch: soot in crusts, dull cracks between them that glow and cool for its first seconds, and embers of `ember` that
// wink out one by one, `age` seconds since it burned. It cools from its edge in (`inside`: 0 by the edge to 1), so a bare
// cell's bends, which know no time of their own, are cold like the rest of the edge.
vec4 scorch(vec4 shade, vec4 base, vec4 ember, vec2 p, ivec2 px, float age, float inside, int d) {
	uint h = pixel_hash(px, 37);
	float crust = water_noise(p * 0.13 + 60.0);
	if (h % uint(97 * d * d) == 0u && float((h >> 10u) % 4u) > age * 2.0) {
		return ember;
	}
	if (crack(px + ivec2(5 * d, 3 * d), d) || abs(crust - 0.5) < 0.012) {
		return mix(vec4(shade.rgb * 0.55, 1.0), ember, 0.6 * inside * clamp(1.2 - age / (1.0 + 3.0 * crust), 0.0, 1.0));
	}
	return h % (crust > 0.62 ? 3u : 7u) == 0u ? base : shade;
}

// The seconds since what lies in look `look` on a cell whose texel is `texel` burned: still hot under the last of its
// fire, and long cold where it crumbles away (another state, whose own time is younger) or belongs to a neighbour.
float cooled(int look, vec4 texel) {
	vec4 state = states[int(texel.r + 0.5)];
	int own = int(floor(state.x + 0.5));
	if (own == look) {
		return int(state.z + 0.5) == SHRINK ? 99.0 : cover_view_time - texel.g;
	}
	return own >= 0 && int(look_shade[own].a + 0.5) == LIQUID_FIRE ? 0.0 : 99.0;
}

// Look `look` at a place `down` px in from its bank, which `faces` there; `age` since it burned (`cooled`; soot alone
// asks).
// Alpha 0: nothing of it there.
vec4 surface(int look, vec2 p, ivec2 px, float down, float faces, float age, vec2 world, int d) {
	int kind = int(look_shade[look].a + 0.5);
	vec4 shade = vec4(look_shade[look].rgb, 1.0);
	vec4 base = look_base[look];
	vec4 light = look_light[look];
	float t = shimmer ? cover_view_time : 0.0;
	if (kind == LIQUID_SCORCH) {
		// Its edge crumbles.
		if (down < 2.5 && float(pixel_hash(px, 43) % 256u) / 256.0 > 0.25 + down * 0.35) {
			return vec4(0.0);
		}
		return scorch(shade, base, vec4(look_spark[look].rgb, 1.0), p, px, age, smoothstep(5.0, 11.0, down), d);
	}
	if (down < 0.5 && kind != LIQUID_FIRE) {
		return shade;
	}
	if (kind == LIQUID_WATER || kind == LIQUID_STEAM) {
		return water(shade, base, light, kind == LIQUID_WATER ? look_spark[look] : vec4(0.0), p, px, down, faces, t, d);
	}
	if (kind == LIQUID_ICE) {
		return ice(shade, base, light, p, px, down, faces, world, d);
	}
	if (kind == LIQUID_OIL) {
		return oil(shade, base, light, p, down, faces, t, world);
	}
	if (kind == LIQUID_FIRE) {
		return vec4(burning_oil(down, faces, shade.rgb, base.rgb), 1.0);
	}
	return pixel_hash(px, 0) % uint(31 * d * d) == 0u ? light : base;
}

// The flame at `p` (world px in the room), standing on a burning cell: alpha 0 for none. Seen by how bright its foot is,
// not by its red alone (`flame_shade`).
vec4 flames(vec2 p, ivec2 size) {
	vec4 foot = liquid_flame_foot(p);
	ivec2 cell = ivec2(floor(foot.xy / CELL));
	if (cell.x < 0 || cell.y < 0 || cell.x >= size.x || cell.y >= size.y) {
		return vec4(0.0);
	}
	// What burns under its foot, and how much, says how high it stands.
	vec4 texel = texelFetch(cells, cell, 0);
	int s = int(texel.r + 0.5);
	int look = int(floor(states[s].x + 0.5));
	if (look < 0 || int(look_shade[look].a + 0.5) != LIQUID_FIRE) {
		return vec4(0.0);
	}
	vec2 c = foot.xy / CELL - vec2(cell) - 0.5;
	int bits = int(texel.a + 0.5) & 255;
	float lies = spread(bits, 1.0, weights(c.x), weights(c.y), slopes(c.x), slopes(c.y)).x - parted_bits(c, bits, 1.0).x;
	// Its foot is on the liquid; the tallest stand near the bank.
	float tall = smoothstep(LEVEL + 0.03, LEVEL + 0.2, lies) * mix(1.0, 0.72, smoothstep(0.7, 0.97, lies)) * smoothstep(0.1, 0.9, amount_of(cell, texel, s).x);
	float heat = liquid_flame(p, foot, tall, danger_time());
	return heat < 0.5 ? vec4(0.0) : vec4(FLAME_LIT * flame_shade(heat, look_base[look].rgb, look_light[look].rgb, look_spark[look].rgb), 1.0);
}

// The seconds the mark on a cell whose texel is `texel` has of its whole life left, 0 to 1 (0: none there).
float marked(vec4 texel) {
	int was = int(texel.b + 0.5);
	if (texel.b < -0.5 || was >= STATES || int(floor(states[int(texel.r + 0.5)].x + 0.5)) >= 0 || traces[was].a <= 0.0) {
		return 0.0;
	}
	return clamp(1.0 - (cover_view_time - texel.g) / traces[was].a, 0.0, 1.0);
}

// The mark the last state left on a bare cell (texel `here`), thinning away in the round shape of what lay there: alpha
// 0 for none. `wx` and `wy`: its place's weights.
vec4 trace(vec4 here, ivec2 px, ivec2 cell, ivec2 size, vec3 wx, vec3 wy) {
	float left = marked(here);
	if (left <= 0.0) {
		return vec4(0.0);
	}
	if (int(states[int(here.b + 0.5)].z + 0.5) == SHRINK && texelFetch(depths, cell, 0).g < 0.0) {
		// The sea's water leaves no speckle: the wet sand under it is its mark (wet_sand.gdshader).
		return vec4(0.0);
	}
	if (int(pixel_hash(px, 21) % 24u) >= int(ceil(left * 4.0))) {
		return vec4(0.0);
	}
	float lies = 0.3 * (water_noise(vec2(px) * 0.055) - 0.5);
	for (int k = 0; k < 9; k++) {
		ivec2 step_to = ivec2(k % 3, k / 3);
		ivec2 at = clamp(cell + step_to - ivec2(1), ivec2(0), size - ivec2(1));
		lies += marked(texelFetch(cells, at, 0)) > 0.0 ? wx[step_to.x] * wy[step_to.y] : 0.0;
	}
	return lies > LEVEL + 0.1 ? vec4(traces[int(here.b + 0.5)].rgb, 1.0) : vec4(0.0);
}

// How far in (world px; below 0: gone) art pixel `px` lies in the sheet the sea draws back from, by cell `cell`, whose
// state's motion takes `seconds`: it breaks up in pools, whole at its first moment.
float sea_left(ivec2 px, ivec2 cell, int side, ivec2 size, float seconds, int d) {
	float gone = clamp((cover_view_time - sea_start(px, cell, side, size)) / seconds, 0.0, 1.0);
	return (pools(px, d) + 0.3 - gone * 1.4) * 40.0;
}

void fragment() {
	int d = max(art_detail, 1);
	ivec2 size = max(textureSize(cells, 0), ivec2(1));
	int side = 16 * d;
	ivec2 px = ivec2(floor(UV * vec2(size) * CELL * float(d)));
	ivec2 cell = clamp(px / ivec2(side), ivec2(0), size - ivec2(1));
	vec4 here = texelFetch(cells, cell, 0);
	vec2 c = (vec2(px - cell * ivec2(side)) + 0.5) / float(side) - 0.5;
	vec2 p = (vec2(px) + 0.5) / float(d);
	int s = int(here.r + 0.5);
	int packed = int(here.a + 0.5);
	int look = int(floor(states[s].x + 0.5));
	bool drawn = look >= 0;
	// A flame hides what is under it, so the liquid is worked out only where none stands.
	vec4 colour = (packed & FLAMES) != 0 ? flames(p, size) : vec4(0.0);
	if (colour.a <= 0.0 && (drawn || (packed & 255) != 0)) {
		vec3 wx = weights(c.x);
		vec3 wy = weights(c.y);
		vec3 dx = slopes(c.x);
		vec3 dy = slopes(c.y);
		// The cell whose state this pixel shows: its own, or the one that lends a bare cell's bends its look.
		vec4 shown = here;
		vec3 lies;
		float front = 99.0;
		// How much of it is steam's, and that steam's wisps and how far it has gone.
		float steaming = 0.0;
		vec3 wisps = vec3(0.0);
		float steam_along = 1.0;
		float sea = 99.0;
		float own = drawn ? 1.0 : 0.0;
		if ((packed & MIXED) == 0) {
			lies = spread(packed & 255, own, wx, wy, dx, dy) - parted_bits(c, packed & 255, own);
			if (!drawn) {
				shown.r = float(packed / LEND);
				look = int(floor(states[int(shown.r + 0.5)].x + 0.5));
			}
		} else {
			// Looks meet here, or one moves: each cell round spreads its own, and the one that lies thickest shows.
			vec3 of[LOOKS];
			for (int k = 0; k < LOOKS; k++) {
				of[k] = vec3(0.0);
			}
			lies = vec3(0.0);
			float lent = 0.0;
			// The bare floor round it, and how a front between two looks stands there.
			vec3 open = vec3(0.0);
			float moving = 0.0;
			float beyond = 0.0;
			ivec2 fronts = ivec2(0);
			// How much lies on the three cells round the nearest corner.
			vec3 corner = vec3(0.0);
			ivec2 turn = ivec2(c.x < 0.0 ? 0 : 2, c.y < 0.0 ? 0 : 2);
			for (int k = 0; k < 9; k++) {
				ivec2 step_to = ivec2(k % 3, k / 3);
				ivec2 at = cell + step_to - ivec2(1);
				vec3 weight = vec3(wx[step_to.x] * wy[step_to.y], dx[step_to.x] * wy[step_to.y], wx[step_to.x] * dy[step_to.y]);
				if (at.x < 0 || at.y < 0 || at.x >= size.x || at.y >= size.y) {
					open += weight;
					continue;
				}
				vec4 texel = k == 4 ? here : texelFetch(cells, at, 0);
				int other = int(texel.r + 0.5);
				int over = int(floor(states[other].x + 0.5));
				if (over < 0) {
					open += weight;
					continue;
				}
				vec2 amounts = amount_of(at, texel, other);
				float amount = amounts.x;
				int under = min(amounts.x, amounts.y) < 1.0 ? look_under(other, texel.b) : -1;
				of[over] += weight * amount;
				if (under >= 0) {
					of[under] += weight * (1.0 - amount);
					if (weight.x > moving) {
						moving = weight.x;
						beyond = amounts.y;
						fronts = ivec2(over, under);
					}
				}
				float covers = under >= 0 ? 1.0 : amount;
				lies += weight * covers;
				corner += covers * vec3(equal(ivec3(k), ivec3(turn.x + 3, 1 + 3 * turn.y, turn.x + 3 * turn.y)));
				if (k == 4) {
					own = covers;
				}
				if (int(look_shade[over].a + 0.5) == LIQUID_STEAM) {
					steaming += weight.x;
					wisps = look_spark[over].rgb;
					steam_along = (cover_view_time - texel.g) / states[other].w;
				}
				if (!drawn && weight.x > lent) {
					lent = weight.x;
					shown = texel;
				}
				if (int(states[other].z + 0.5) == SHRINK && (k == 4 || !drawn) && texelFetch(depths, at, 0).g < 0.0) {
					sea = min(sea, sea_left(px, at, side, size, states[other].w, d));
				}
			}
			lies -= parted(c, own, corner.x, corner.y, corner.z);
			if (moving > 0.0) {
				// As if the puddle went on there, or the front would run along the cells' sides.
				of[fronts.x] += open * beyond;
				of[fronts.y] += open * (1.0 - beyond);
			}
			int second = -1;
			look = 0;
			for (int k = 1; k < LOOKS; k++) {
				if (of[k].x > of[look].x) {
					second = look;
					look = k;
				} else if (second < 0 || of[k].x > of[second].x) {
					second = k;
				}
			}
			if (of[second].x > 0.0) {
				vec3 lead = of[look] - of[second];
				front = CELL * lead.x / max(length(lead.yz), 0.5);
			}
		}
		// The bank wanders a little, slowly along it.
		lies.x += lies.x < 0.8 ? WANDER * (2.0 * water_noise(p * 0.17) - 1.0) * clamp((0.8 - lies.x) * 5.0, 0.0, 1.0) : 0.0;
		bool bare = own < 0.25 && dot(c, c) < BARE * BARE * (1.0 - own * 4.0) && (!drawn || int(states[s].z + 0.5) == GROW);
		if (lies.x > LEVEL && sea >= 0.0 && !bare) {
			// Along a ridge between two banks it faces neither, with no line between them.
			float faces = dot(-lies.yz, LIQUID_LIGHT) / max(length(lies.yz), 0.5);
			float down = min(bank(lies, LEVEL), sea);
			// Ice lies on its water with an edge of its own.
			if (int(look_shade[look].a + 0.5) == LIQUID_ICE) {
				down = min(down, front);
			}
			colour = surface(look, p, px, down, faces, cooled(look, shown), room_origin + p, d);
		}
		if (steaming > 0.5) {
			// Steam rises off where the water is and was.
			float along = steam_along;
			int share = 3 - int(abs(floor(along * 4.0) - 1.0));
			if (share > 0 && wisp(px, shimmer ? int(floor(cover_view_time * WISP_FPS)) : 0, share, d)) {
				colour = vec4(wisps, 1.0);
			}
		}
	}
	if (colour.a <= 0.0 && !drawn) {
		colour = trace(here, px, cell, size, weights(c.x), weights(c.y));
	}
	if (colour.a <= 0.0) {
		discard;
	}
	COLOR = colour;
}
