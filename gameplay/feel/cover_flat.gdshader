// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// A flat cover kind's look (gameplay/feel/cover_flat.gd; the floor's look, docs/milestones/floor-look.md):
// one sprite a room, its texture (and `cells`) the room's cover grid (a texel a cell,
// `CoverLayout.CELL` px of the world): red the state the cell shows (its index in its kind's states),
// green when it began to show it (Feel's clock, `cover_view_time`'s), blue the state it showed before, alpha
// which of its 8 neighbours are drawn (bits NB_*, kept by cover_flat.gd), so a pixel reads one texel but
// at an inner bend. The
// sprite is scaled by the cell's side, so UV * the grid's size * CELL * art_detail is the room's art
// pixel. The cells stay the game's grid; only the look is shaped.
//
// **Shapes.** The drawn cells (`fills` alpha above 0) are one smooth shape (`shape_at`): how much of the floor round a
// pixel is drawn, weighed over the 3 x 3 cells about it, and its edge where that is half. So a corner is cut and a bend
// filled by about a third of a cell and a straight side lies where the cells' side does, pushed in and out by a slow
// noise; a drawn cell's middle is always inside it and an undrawn one's outside, whatever lies round them, so nobody
// stands in drawn water that is not there. A pixel of an undrawn cell that lies in the shape draws its neighbour's look.
// Where two states meet inside the shape their border wanders a few pixels off the cells' (`warp`). The outer art pixel
// is the material's shadow (`edges`); all is whole art pixels (docs/STYLE.md, "Smooth").
//
// **Motion** (`motions` .x; CoverState.FlatMotion), played from when the cell began to show its state
// over .y frames at .z a second (.w above 0.5: looping), the puddle as one shape (the owner, 2026-11-26):
// a front moves through the puddle's distance from its edge (`depths`, `front`) by steps of its frames:
// STILL; GROW, spreading from the puddle's middle out; SHRINK, shrinking from its outer edge in, gone
// at its last frame (water the sea draws back from, whose `depths` green is below 0, breaks up in pools
// instead, `pools`: its rows go one after another as one sheet); CRACKLE, sparks and arcs of `sparks` a frame each; GROW_IN, creeping from its
// outer edge in.
// While a state grows or shrinks, `unders` (alpha above 0) is drawn joined where it is not: ice over
// the water it freezes.
//
// **Surface** (`surfaces` .x; CoverState.FlatSurface): PLAIN, its base and glints; WATER, the
// game's one water (liquid.gdshaderinc) as a sheet with the floor seen through it: a bright line along its
// bank, a bed that deepens in steps, slow swells, the light near it on its bank, and rings where something touched it (`rings`); ICE, a raised sheet lit along its upper left edge, cracks of its shadow, a shine of its
// light that widens where the spell light is on it (`view_light`, the light grid) and twinkles; STEAM,
// wisps of `sparks` rising, thinning over the state's frames; OIL, a thick
// black liquid with a round shining shoulder and a slow film on it, warmed by the light near it (`view_light`); FIRE,
// that oil black between rows of low flames, white-hot at the foot (every row: it is
// danger), the rest of the fire its state's motes (smoke, specks, cinders); SCORCH, soot
// speckled with its base, cracks of its shadow, and embers of `sparks` that wink out over the state's
// frames (docs/milestones/oil-spill.md). Under a state that grows or shrinks, `surfaces` .z is the
// surface drawn on `unders`: WATER, OIL or SCORCH. `shimmer` off (the effects' Low row)
// holds the ripples, the twinkles and the wisps still; a crackle plays at every row (it is the game's
// danger).
//
// **Trace** (`traces`, `surfaces` .y its seconds): a cell undrawn now whose last state leaves a mark
// (dried water's damp, steam's scorch) shows a sparse speckle of it, thinning away in 4 steps.

#include "res://gameplay/feel/light_views.gdshaderinc"
#include "res://gameplay/feel/spell_glow.gdshaderinc"
#include "res://gameplay/feel/liquid.gdshaderinc"

const float CELL = 16.0;
const int STATES = 20;
// The most seconds between two neighbouring cells the same wave lets go of.
const float SEA_APART = 0.5;
// Cells a texel of `open_water` (OpenWater.PITCH).
const float OPEN_PITCH = 3.0;
// A cell's drawn neighbours, by bit (CoverFlat.NEIGHBOURS).
const int NB_L = 1;
const int NB_R = 2;
const int NB_U = 4;
const int NB_D = 8;
const int NB_UL = 16;
const int NB_UR = 32;
const int NB_DL = 64;
const int NB_DR = 128;
// How far a front wobbles along its way, a height a run of this many world px.
const int WOBBLE_RUN = 4;
// How much of the floor round a pixel is drawn where the shape ends, and how far the noise moves that.
const float SHAPE_EDGE = 0.48;
const float SHAPE_WANDER = 0.3;
// How far (world px) the border between two states wanders off the cells'.
const float BORDER_WANDER = 4.0;
// The way to the light every bank is drawn by: up and left.
const vec2 TO_LIGHT = vec2(-0.6, -0.8);
// The shimmer's clock (frames a second) and the light's brightest channel from which ice's shine
// widens and turns white-hot (the apply rect's lit and bright steps, SpellLight.lit_steps .y, .w).
const float SHIMMER_FPS = 6.0;
const float WISP_FPS = 12.0;
// How far in from its bank a puddle still deepens (world px; at most a cell, all a pixel's neighbours can tell),
// and how much deeper open water is.
const float BED = 11.0;
const float OPEN_BED = 18.0;
const int SURFACE_WATER = 1;
const int SURFACE_OIL = 4;
const int SURFACE_FIRE = 5;
const int SURFACE_SCORCH = 6;
const float ICE_LIT = 0.16;
const float ICE_BRIGHT = 0.45;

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
// edge and a slow net of light in it. Alpha 0: the water every other place has.
uniform vec4 clear_water : source_color = vec4(0.0);
uniform vec4 clear_light : source_color = vec4(0.0);
// Ice's white-hot shine (Bone's light).
uniform vec4 white_hot = vec4(0.957, 0.945, 0.918, 1.0);
// The room's cover grid (the sprite's own texture, handed again whenever it is).
uniform sampler2D cells : filter_nearest;
// Each cell's distance from its puddle's edge (red, cells at its middle; -0.5 not drawn) and its
// puddle's most (green), worked out by cover_flat.gd as what is drawn changes.
uniform sampler2D depths : filter_nearest;
// How open the water is round each place (open_water.gd).
uniform sampler2D open_water : filter_linear, repeat_disable;
// Where something touched the water: its place (world px), when (Feel's clock) and how far its ring runs.
const int RINGS = 6;
uniform int ring_count = 0;
uniform vec4 rings[RINGS];
uniform vec4 fills[STATES];
uniform vec4 edges[STATES];
uniform vec4 glints[STATES];
uniform vec4 unders[STATES];
uniform vec4 under_edges[STATES];
uniform vec4 under_lights[STATES];
uniform vec4 sparks[STATES];
uniform vec4 motions[STATES];
uniform vec4 surfaces[STATES];
uniform vec4 traces[STATES];

varying flat vec4 glow_view;

void vertex() {
	LIGHT_VIEW_FIND;
	glow_view = glow_view_of(CANVAS_MATRIX, SCREEN_MATRIX);
}

vec4 cell_at(ivec2 cell, ivec2 size) {
	if (cell.x < 0 || cell.y < 0 || cell.x >= size.x || cell.y >= size.y) {
		return vec4(-1.0, 0.0, -1.0, 0.0);
	}
	return texelFetch(cells, cell, 0);
}

bool drawn(int state) {
	return state >= 0 && state < STATES && fills[state].a > 0.0;
}

int state_of(vec4 texel) {
	return texel.r < -0.5 ? -1 : int(texel.r + 0.5);
}

uint pixel_hash(ivec2 p, int salt) {
	uint h = uint(p.x) * 374761393u + uint(p.y) * 668265263u + uint(salt) * 2246822519u;
	h = (h ^ (h >> 13u)) * 1274126177u;
	return h ^ (h >> 16u);
}

// The frame of state `s`'s motion, `age` seconds after the cell began to show it.
int frame_of(int s, float age) {
	vec4 motion = motions[s];
	int frames = max(int(motion.y + 0.5), 1);
	int frame = int(floor(max(age, 0.0) * max(motion.z, 1.0)));
	return motion.w > 0.5 ? frame % frames : min(frame, frames - 1);
}

// How far in a closed side's edge lies at `along` art px along the world's line `line`: 0 to 2 world
// px, a height a run of WOBBLE_RUN world px, stepped by whole pixels from one run's height to the next.
int wobble(int along, int line, int salt, int d) {
	int run = WOBBLE_RUN * d;
	int k = along / run;
	int t = along - k * run;
	int a = int(pixel_hash(ivec2(k, line), salt) % uint(2 * d + 1));
	int b = int(pixel_hash(ivec2(k + 1, line), salt) % uint(2 * d + 1));
	return (a * (run - t) + b * t) / run;
}

// Whether state `s` grows or shrinks (GROW, SHRINK, GROW_IN): its front moves through the puddle.
bool moving(int s) {
	int kind = int(motions[s].x + 0.5);
	return kind == 1 || kind == 2 || kind == 4;
}

// Whether state `s` has finished growing in (GROW or GROW_IN at its last frame): its shape is whole.
bool settled(int s, float age) {
	int kind = int(motions[s].x + 0.5);
	if (kind != 1 && kind != 4) {
		return !moving(s);
	}
	return frame_of(s, age) >= max(int(motions[s].y + 0.5), 1) - 1;
}

// The distance from its motion's edge (cells) at the room's art pixel `px`, for a cell whose texel is
// `here`: the cells' distances (`depths` red, at each cell's middle) weighed between the four nearest
// middles, a cell not of the same motion (another state, another start or the sea's) or outside the grid -0.5;
// never below 0 inside the cell.
float depth_at(ivec2 px, int side, ivec2 size, vec4 here) {
	vec2 p = (vec2(px) + 0.5) / float(side) - 0.5;
	ivec2 c = ivec2(floor(p));
	vec2 t = p - floor(p);
	float v[4];
	for (int k = 0; k < 4; k++) {
		ivec2 at = c + ivec2(k % 2, k / 2);
		bool inside = at.x >= 0 && at.y >= 0 && at.x < size.x && at.y < size.y;
		ivec2 safe = clamp(at, ivec2(0), size - ivec2(1));
		vec4 other = texelFetch(cells, safe, 0);
		bool same = inside && abs(other.r - here.r) < 0.5 && other.g == here.g;
		vec2 depth = texelFetch(depths, safe, 0).rg;
		v[k] = same && depth.g >= 0.0 ? depth.r : -0.5;
	}
	return max(mix(mix(v[0], v[1], t.x), mix(v[2], v[3], t.x), t.y), 0.0);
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

// When the sea let go of art pixel `px` (Feel's clock): its cell's moment (`depths` red, where its green is
// below 0) at the cell's middle, and between two middles between theirs, so its rows have no seam; past
// the last cell let go, on at the pace of the two behind it.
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

// How far (art px; below 0: not yet or no longer there) pixel `px` lies inside the front of state
// `s`'s motion, `age` seconds after its cell (texel `here`) began to show it, its motion `most` cells
// deep at its deepest: GROW spreads from the middle out, SHRINK shrinks from the outer edge in,
// GROW_IN creeps from the outer edge in, all by steps of the state's frames and as one shape. The last
// frame is exact: GROW and GROW_IN whole (the next state's shape), SHRINK gone.
int front(int s, float age, ivec2 px, ivec2 cell, int side, ivec2 size, vec4 here, float most, int d) {
	int kind = int(motions[s].x + 0.5);
	int frames = max(int(motions[s].y + 0.5), 1);
	int frame = frame_of(s, age);
	if (kind == 2 && most < 0.0) {
		// The sea's water, let go row by row (cover_flat.gd, `drain`): one sheet that breaks up in pools,
		// by the seconds, not the frames, and whole at its first.
		float gone = clamp((cover_view_time - sea_start(px, cell, side, size)) * motions[s].z / float(max(frames - 1, 1)), 0.0, 1.0);
		int in_from = int(floor((pools(px, d) + 0.3 - gone * 1.4) * float(40 * d)));
		// Far from where it breaks up the sheet is as it was (`water`: its swells whole by then).
		return in_from >= 12 * d ? 9999 : in_from;
	}
	if (frame >= frames - 1) {
		return kind == 2 ? -1 : 9999;
	}
	// Past the deepest pixel, its wobble taken in.
	float deepest = most * float(side) + float(2 * d) + 1.0;
	float depth = depth_at(px, side, size, here) * float(side) + float(wobble(px.x + px.y, 7, 3, d));
	if (kind == 1) {
		return int(floor(depth - deepest * float(frames - 1 - frame) / float(frames)));
	}
	if (kind == 2) {
		return int(floor(depth - deepest * float(frame + 1) / float(frames)));
	}
	return int(floor(deepest * float(frame + 1) / float(frames) - depth));
}

// How far in (world px, below 0 outside) the place `f` of a cell (0 to 1) lies from the edge of the drawn cells' shape,
// `nb` the cell's drawn neighbours (NB_*), `own` whether it is drawn itself, `p` the place in the world. True at the
// edge, a little short of it deeper in; at its most (about 11) a cell in. `inward`: the way in from the edge.
float shape_at(vec2 f, int nb, bool own, vec2 p, out vec2 inward) {
	vec3 x = vec3(0.5 * (1.0 - f.x) * (1.0 - f.x), 0.75 - (f.x - 0.5) * (f.x - 0.5), 0.5 * f.x * f.x);
	vec3 y = vec3(0.5 * (1.0 - f.y) * (1.0 - f.y), 0.75 - (f.y - 0.5) * (f.y - 0.5), 0.5 * f.y * f.y);
	vec3 dx = vec3(f.x - 1.0, 1.0 - 2.0 * f.x, f.x);
	vec3 dy = vec3(f.y - 1.0, 1.0 - 2.0 * f.y, f.y);
	vec3 up = vec3(ivec3(nb & NB_UL, nb & NB_U, nb & NB_UR) / ivec3(NB_UL, NB_U, NB_UR));
	vec3 mid = vec3(ivec3(nb & NB_L, int(own), nb & NB_R) / ivec3(NB_L, 1, NB_R));
	vec3 down = vec3(ivec3(nb & NB_DL, nb & NB_D, nb & NB_DR) / ivec3(NB_DL, NB_D, NB_DR));
	vec3 rows = vec3(dot(up, x), dot(mid, x), dot(down, x));
	inward = vec2(dot(vec3(dot(up, dx), dot(mid, dx), dot(down, dx)), y), dot(rows, dy));
	float steep = dot(inward, inward);
	// The noise moves the edge only where the shape falls off: a cell's middle, where it is level, keeps what it is.
	float wander = 0.65 * water_noise(p * 0.075) + 0.35 * water_noise(p * 0.21 + 60.0) - 0.5;
	float over = dot(rows, y) - SHAPE_EDGE - SHAPE_WANDER * wander * min(steep, 1.0);
	return CELL * over / sqrt(max(steep + abs(over), 1.0e-4));
}

// Which cell's look a pixel at `f` of cell `cell` shows (its neighbours `nb`, whether it is drawn itself `own`): its own,
// or the neighbour's the border wanders into, or, off the drawn cells, the drawn neighbour beside it nearest.
ivec2 look_cell(ivec2 cell, vec2 f, int nb, bool own, vec2 p) {
	if (own) {
		vec2 warp = (vec2(water_noise(p * 0.16 + 11.0), water_noise(p * 0.16 + 77.0)) - 0.5) * 2.0 * BORDER_WANDER / CELL;
		vec2 to = f + warp;
		ivec2 off = ivec2(to.x < 0.0 ? -1 : (to.x >= 1.0 ? 1 : 0), to.y < 0.0 ? -1 : (to.y >= 1.0 ? 1 : 0));
		int bit = off.y < 0 ? (off.x < 0 ? NB_UL : (off.x > 0 ? NB_UR : NB_U)) : (off.y > 0 ? (off.x < 0 ? NB_DL : (off.x > 0 ? NB_DR : NB_D)) : (off.x < 0 ? NB_L : (off.x > 0 ? NB_R : 0)));
		return (nb & bit) != 0 ? cell + off : cell;
	}
	float best = 9.0;
	ivec2 to = cell;
	if ((nb & NB_L) != 0) { best = f.x; to = cell + ivec2(-1, 0); }
	if ((nb & NB_R) != 0 && 1.0 - f.x < best) { best = 1.0 - f.x; to = cell + ivec2(1, 0); }
	if ((nb & NB_U) != 0 && f.y < best) { best = f.y; to = cell + ivec2(0, -1); }
	if ((nb & NB_D) != 0 && 1.0 - f.y < best) { to = cell + ivec2(0, 1); }
	return to;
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

// The light near `world` (spell_glow.gdshaderinc: spells, lamps, windows): one read, none where nothing lights the view.
vec3 near_light(vec2 world) {
	vec2 cell = glow_cell(glow_view, world);
	return glow_inside(glow_view, cell) ? glow_light(glow_view, cell).rgb * GLOW_UNBEND : vec3(0.0);
}

// Water at interior pixel `px`, `deep` art px in from its bank, which faces `facing` there, its material's `base`, `shadow` and `light`:
// a full sheet that reads at once on a dark floor, or a room's own clear water, thin over bright sand.
vec4 water(vec4 base, vec4 shadow, vec4 light, ivec2 px, float deep, float facing, int d) {
	vec2 p = (vec2(px) + 0.5) / float(d);
	float t = shimmer ? cover_view_time : 0.0;
	Liquid w;
	w.shelf = 1.6;
	w.reach = 12.0;
	w.line = 1.9;
	w.thread = 0.0;
	w.mesh = 0.07;
	w.calm = 1.0;
	w.facing = facing;
	w.swell = 1.0;
	w.bubbles = 0.0;
	if (clear_water.a > 0.0) {
		w.rim = vec4(clear_light.rgb, 0.95);
		w.thin = vec4(clear_light.rgb, 0.42);
		w.shallow = vec4(clear_water.rgb, 0.5);
		w.deep = vec4(clear_water.rgb, 0.72);
		w.light = vec4(clear_light.rgb, 0.7);
	} else {
		w.rim = vec4(mix(light.rgb, white_hot.rgb, 0.6), 1.0);
		w.thin = vec4(mix(base.rgb, light.rgb, 0.72), 0.88);
		w.shallow = vec4(mix(base.rgb, light.rgb, 0.45), 0.9);
		w.deep = vec4(mix(base.rgb, light.rgb, 0.1), 0.92);
		w.light = vec4(mix(light.rgb, white_hot.rgb, 0.12), 0.95);
	}
	float down = min(deep / float(d), BED) + OPEN_BED * smoothstep(0.45, 0.95, openness(px, d));
	vec4 colour = still_liquid(p, down, w, t);
	// The place's light, most on the bank and the swells, and a breath of it in the rest.
	vec3 near = near_light(room_origin + p);
	float lit = max(near.r, max(near.g, near.b));
	if (lit > GLOW_LEAST) {
		float bright = dot(colour.rgb, vec3(0.35, 0.5, 0.15));
		colour.rgb += near * (0.12 + 1.1 * smoothstep(0.3, 0.85, bright)) / (1.0 + 1.5 * lit);
	}
	float ring = 0.0;
	for (int k = 0; k < ring_count; k++) {
		ring = max(ring, water_ring(room_origin + p - rings[k].xy, cover_view_time - rings[k].z, rings[k].w));
	}
	return ring > 0.0 ? vec4(mix(colour.rgb, w.rim.rgb, ring), max(colour.a, ring)) : colour;
}

// Oil's detail: a thick black liquid (liquid.gdshaderinc), its shine warmed by the light that falls on it, so a flame
// near a slick shows in it before it is lit.
vec4 oil(vec4 base, vec4 shadow, vec4 light, ivec2 px, float deep, float facing, int d, vec2 world) {
	vec3 near = max(view_light(world), near_light(world) * 1.5);
	float most = max(near.r, max(near.g, near.b));
	return thick_liquid((vec2(px) + 0.5) / float(d), deep / float(d), facing, shadow.rgb, base.rgb, light.rgb, smoothstep(0.03, 0.3, most), near / max(most, 0.001), shimmer ? cover_view_time : 0.0);
}

// Fire on the floor: the burning liquid (liquid.gdshaderinc), its oil black between low flames; the rest of the fire is
// motes, given off by the state (content/cover).
vec4 flames(vec4 base, vec4 shadow, vec4 light, ivec2 px, float deep, int d) {
	return burning_liquid((vec2(px) + 0.5) / float(d), deep / float(d), shadow.rgb * vec3(0.24, 0.3, 0.4), base.rgb, mix(base.rgb, light.rgb, 0.6), light.rgb, cover_view_time);
}

// Scorch's detail: soot (`shadow`) speckled with `base`, cracks, and embers of `ember` that wink out
// one by one over the state's frames (each its own last frame), `frame` of them.
vec4 scorch(vec4 base, vec4 shadow, vec4 ember, ivec2 px, int frame, int d) {
	uint h = pixel_hash(px, 37);
	if (h % uint(97 * d * d) == 0u && int((h >> 10u) % 4u) > frame) {
		return ember;
	}
	if (crack(px + ivec2(5 * d, 3 * d), d)) {
		return shadow;
	}
	return h % 5u == 0u ? base : shadow;
}

// The look under a state that grows or shrinks (`surfaces` .z: WATER, OIL or SCORCH).
vec4 under_look(int s, ivec2 px, float deep, float facing, int d, vec2 world) {
	int kind = int(surfaces[s].z + 0.5);
	if (kind == SURFACE_OIL) {
		return oil(unders[s], under_edges[s], under_lights[s], px, deep, facing, d, world);
	}
	if (kind == SURFACE_SCORCH) {
		return scorch(unders[s], under_edges[s], sparks[s], px, 0, d);
	}
	return water(unders[s], under_edges[s], under_lights[s], px, deep, facing, d);
}

// The colour of interior pixel `px` (`dist` in from its edge, `deep` from its bank, which faces `facing`) of state `s`, `frame`
// of its motion, `t` the shimmer's frame.
vec4 surface(int s, ivec2 px, int dist, float deep, float facing, int frame, int t, int d, vec2 world) {
	int kind = int(surfaces[s].x + 0.5);
	int motion = int(motions[s].x + 0.5);
	vec4 colour = fills[s];
	if (pixel_hash(px, 0) % uint(31 * d * d) == 0u && kind != 2 && kind < SURFACE_FIRE) {
		colour = glints[s];
	}
	if (kind == SURFACE_OIL) {
		colour = oil(fills[s], edges[s], glints[s], px, deep, facing, d, world);
	} else if (kind == SURFACE_FIRE) {
		colour = flames(fills[s], edges[s], glints[s], px, deep, d);
	} else if (kind == SURFACE_SCORCH) {
		colour = scorch(fills[s], edges[s], sparks[s], px, frame, d);
	} else if (kind == 1 || kind == 3) {
		colour = water(fills[s], edges[s], glints[s], px, deep, facing, d);
	} else if (kind == 2) {
		// Ice: a raised sheet, lit along its upper left edge.
		float lit = 0.0;
		vec3 light = view_light(world);
		lit = max(light.r, max(light.g, light.b));
		vec2 p = (vec2(px) + 0.5) / float(d);
		// Clouds frozen into it, and its rim milky: a solid sheet, nothing in it moves.
		float cloud = 0.6 * water_noise(p * 0.08) + 0.4 * water_noise(p * 0.23 + 40.0) + 0.05 * (water_hash(vec2(px)) - 0.5);
		cloud += 0.28 * (1.0 - smoothstep(1.0, 6.0, deep / float(d)));
		colour = cloud > 0.62 ? mix(fills[s], glints[s], 0.55) : (cloud > 0.5 ? mix(fills[s], glints[s], 0.25) : (cloud < 0.33 ? mix(fills[s], edges[s], 0.3) : fills[s]));
		if (facing > 0.0 && dist <= d) {
			colour = glints[s];
		} else if (crack(px, d)) {
			colour = edges[s];
		} else {
			int band = water_noise(p * 0.12 + 70.0) > 0.42 ? shine(px, d, lit >= ICE_LIT) : 0;
			if (band == 2 && lit >= ICE_BRIGHT) {
				colour = white_hot;
			} else if (band > 0) {
				colour = glints[s];
			} else if (twinkle(px, t, d) || (lit >= ICE_LIT && pixel_hash(px, 3) % uint(23 * d * d) == 0u)) {
				colour = lit >= ICE_BRIGHT ? white_hot : glints[s];
			}
		}
	}
	if (motion == 3) {
		if (pixel_hash(px, frame + 1) % uint(41 * d * d) == 0u || arc(px, frame, d)) {
			colour = sparks[s];
		}
	}
	return colour;
}

void fragment() {
	int d = max(art_detail, 1);
	ivec2 size = max(textureSize(cells, 0), ivec2(1));
	int side = 16 * d;
	int last = side - 1;
	ivec2 px = ivec2(floor(UV * vec2(size) * CELL * float(d)));
	ivec2 cell = clamp(px / ivec2(side), ivec2(0), size - ivec2(1));
	ivec2 f = px - cell * ivec2(side);
	vec2 world = room_origin + (vec2(px) + 0.5) / float(d);
	vec4 here = texelFetch(cells, cell, 0);
	int s = int(here.r + 0.5);
	int t = shimmer ? int(floor(cover_view_time * SHIMMER_FPS)) : 0;
	int nb = int(here.a + 0.5);
	bool own = drawn(s);
	vec2 inward;
	vec2 in_cell = (vec2(f) + 0.5) / float(side);
	float inside = shape_at(in_cell, nb, own, world, inward) * float(d);
	if (inside < 0.0) {
		// The mark the last state left, thinning away.
		int was = int(here.b + 0.5);
		if (own || here.b < -0.5 || was < 0 || was >= STATES || traces[was].a <= 0.0) {
			discard;
		}
		if (motions[was].x > 1.5 && motions[was].x < 2.5 && texelFetch(depths, cell, 0).g < 0.0) {
			// The sea's water leaves no speckle: the wet sand under it is its mark (wet_sand.gdshader).
			discard;
		}
		float gone = cover_view_time - here.g;
		float seconds = max(surfaces[was].y, 0.25);
		int step_of = int(floor(gone / seconds * 4.0));
		if (gone < 0.0 || step_of >= 4 || int(pixel_hash(px, 21) % 24u) >= 4 - step_of) {
			discard;
		}
		COLOR = traces[was];
	} else {
		ivec2 look = look_cell(cell, in_cell, nb, own, world);
		if (look != cell) {
			vec4 other = cell_at(look, size);
			if (drawn(state_of(other))) {
				here = other;
				cell = look;
				s = state_of(other);
			}
		}
		if (!drawn(s)) {
			discard;
		}
		float age = cover_view_time - here.g;
		int frame = frame_of(s, age);
		float facing = dot(inward, -TO_LIGHT) / max(length(inward), 0.001);
		// While it grows or shrinks, its front moves through the puddle as one shape (the owner,
		// 2026-11-26: a puddle shrinks as one puddle from its outer edge, never cell by cell).
		float deep = inside;
		if (moving(s)) {
			deep = min(inside, float(front(s, age, px, cell, side, size, here, texelFetch(depths, cell, 0).g, d)));
		}
		int dist = int(floor(deep));
		int kind = int(surfaces[s].x + 0.5);
		if (dist < 0) {
			if (unders[s].a > 0.0) {
				// The water under ice keeps its look while the ice grows over it or shrinks off it.
				COLOR = inside < 1.0 ? under_edges[s] : under_look(s, px, inside, facing, d, world);
			} else if (kind == 3) {
				// Steam rises off where the water was.
				int share = 3 - abs(frame - 1);
				if (share <= 0 || !wisp(px, shimmer ? int(floor(cover_view_time * WISP_FPS)) : 0, share, d)) {
					discard;
				}
				COLOR = sparks[s];
			} else {
				discard;
			}
		} else if (dist == 0) {
			COLOR = edges[s];
		} else {
			// Fire burns by the shape's own edge, whatever its front does.
			COLOR = surface(s, px, dist, kind == SURFACE_FIRE ? inside : deep, facing, frame, t, d, world);
			if (kind == 3 && wisp(px, shimmer ? int(floor(cover_view_time * WISP_FPS)) : 0, max(3 - abs(frame - 1), 0), d)) {
				COLOR = sparks[s];
			}
		}
	}
}
