shader_type canvas_item;
render_mode blend_premul_alpha;
// A fountain's pool (gameplay/feel/fountain_pool.gd): a sunken stone basin set into the floor, an
// octagon with a carved rim, holding a glowing teal-green healing liquid level with the floor. Soft
// rings ripple out over it, a few pixels glint, motes rise off it and a soft glow lies round it. As it
// is drunk dry (`fill` from 1 to 0) its surface sinks smoothly from the rim (the basin's north wall
// shows more, its floor wet and dark), its light steps down a shade and the glow and motes fade, until
// a dim puddle lies in the bottom. A room may bring a basin of its own (`own_basin`): the liquid is the same.
//
// Two layers of one sprite each, stretched over the pool and its margin: the basin (`glow_layer`
// off), drawn on the floor under the bodies and lit by the room, each art pixel (half a world unit,
// 2x detail) one flat colour of the palette (docs/STYLE.md: crisp art); and its light (`glow_layer`
// on), added over the room's light (an effect: soft, partly clear): the glow round it and over the
// liquid, its crests' and glints' shine, the rising motes. Premultiplied, so the basin covers and the
// light adds. Compiles on both renderers: no varyings of its own, no return inside a loop.

#include "res://gameplay/feel/liquid.gdshaderinc"

// The sprite's size, and where the pool's area lies in it (world units).
uniform vec2 box_size = vec2(112.0, 106.0);
uniform vec2 pool_at = vec2(16.0, 26.0);
uniform vec2 pool_size = vec2(80.0, 64.0);
// How full it looks (0 dry, 1 full) and how far it has come in (0 to 1, a fade).
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float come : hint_range(0.0, 1.0) = 1.0;
// Its own clock (seconds, the view's).
uniform float clock = 0.0;
// Which layer this sprite draws: the basin, or its light.
uniform bool glow_layer = false;
// A basin of the room's own in place of the cut stone (core/base/room_basin.gd): its picture and where the liquid stands in
// it (`bed`: red how deep, green how much the liquid covers, blue how far from the pool, alpha where it foams), a frame's size (world units), which
// frame, how deep red's 1 is and how far it sinks to dry.
uniform bool own_basin = false;
uniform sampler2D basin_art : filter_nearest, repeat_disable;
uniform sampler2D basin_bed : filter_nearest, repeat_disable;
uniform vec2 basin_size = vec2(124.0, 108.0);
uniform float basin_turn = 0.0;
uniform float basin_deep = 30.0;
uniform float basin_sinks = 20.0;

// Its shapes (world units): the corners cut off the area, the rim's width round it, how far the glow
// reaches past the rim, and how far the motes rise.
const float CUT = 12.0;
const float RIM = 6.0;
const float GLOW = 14.0;
const float RISE = 22.0;
const int MOTES = 12;
// How far out `bed`'s blue tells (RoomBasin.REACH).
const float REACH = 24.0;

// The palette (docs/STYLE.md): Outline, Stone, Water, and Ice's light for the brightest glints.
const vec3 OUTLINE = vec3(0.0784, 0.0706, 0.1216);
const vec3 STONE_0 = vec3(0.1686, 0.1569, 0.2510);
const vec3 STONE_1 = vec3(0.2902, 0.2745, 0.3882);
const vec3 STONE_2 = vec3(0.4784, 0.4627, 0.5804);
const vec3 WATER_0 = vec3(0.0588, 0.2902, 0.2667);
const vec3 WATER_1 = vec3(0.1176, 0.6118, 0.5490);
const vec3 WATER_2 = vec3(0.4353, 0.8627, 0.7529);
const vec3 SHINE = vec3(0.7686, 0.9647, 0.9490);

// How far `q` lies outside the octagon of `half_size` round `centre` with corners cut by `cut`
// (negative inside): the box's distance and the cut corner's.
float octagon(vec2 q, vec2 centre, vec2 half_size, float cut) {
	vec2 a = abs(q - centre) - half_size;
	return max(max(a.x, a.y), (a.x + a.y + cut) * 0.70710678);
}

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// The rings' height at `q` round `centre` (about -1 to 1): two sources, slow, one drifting.
float crest_at(vec2 q, vec2 centre, float t) {
	float ring = sin(length((q - centre) * vec2(1.0, 1.35)) * 0.55 - t * 1.6);
	vec2 off = q - centre - vec2(sin(t * 0.31) * 14.0, cos(t * 0.23) * 8.0);
	float ring2 = sin(length(off * vec2(1.0, 1.35)) * 0.8 - t * 2.3);
	return ring * 0.6 + ring2 * 0.4;
}

// A slow patchiness (0 to 1), so the crests show as broken arcs, not whole rings.
float blotches(vec2 q, float t) {
	return 0.5 + 0.25 * sin(q.x * 0.21 + t * 0.7) + 0.25 * sin(q.y * 0.27 - q.x * 0.09 - t * 0.5);
}

// Where the place `q` lies in the basin's pictures (outside them: x under 0).
vec2 basin_uv(vec2 q) {
	vec2 at = q - pool_size * 0.5 + basin_size * 0.5;
	if (at.x < 0.0 || at.y < 0.0 || at.x >= basin_size.x || at.y >= basin_size.y) {
		return vec2(-1.0);
	}
	float wide = float(textureSize(basin_bed, 0).x) * 0.5;
	return vec2((at.x + basin_turn * basin_size.x) / wide, at.y / basin_size.y);
}

// What `bed` says at `q`: how deep, how much it covers, how far from the pool (world units), and in alpha where it foams (1: nowhere).
vec4 basin_at(vec2 q) {
	vec2 uv = basin_uv(q);
	return uv.x < 0.0 ? vec4(0.0, 0.0, REACH, 1.0) : textureLod(basin_bed, uv, 0.0) * vec4(basin_deep, 1.0, REACH, 1.0);
}

// Whether the water spilling out of a basin foams at `q`, as much as `bed` says (`foam`, 0 to 1): it comes and goes along
// the line, and thins to nothing as the pool sinks under its lip.
bool foams(vec2 q, float foam, float f) {
	float runs = smoothstep(0.78, 0.98, f);
	float lap = 0.5 + 0.25 * sin(q.x * 0.9 + clock * 3.1) + 0.25 * sin(q.y * 1.1 - clock * 2.3);
	return foam > 0.0 && foam * runs > 0.28 + 0.34 * lap;
}

// The liquid at `q`, `depth` in from its edge (`north`: under its north rim), its middle and half size `s_centre` and
// `s_half`: in shadow under the north rim, a light line along its south edge, its body bright with soft crests in broken
// arcs, glints winking; a shade dimmer as it drains.
vec3 liquid(vec2 q, float depth, bool north, vec2 s_centre, vec2 s_half, float crest, float blotch, float f) {
	if (north && depth < 2.0) {
		return depth < 1.0 ? OUTLINE : WATER_0;
	}
	float lit = smoothstep(0.0, 0.6, f);
	Liquid w;
	w.rim = vec4(mix(WATER_1, SHINE, 0.15 + 0.85 * lit), 1.0);
	w.thin = vec4(mix(WATER_0, WATER_1, 0.1 + 0.55 * lit), 1.0);
	w.shallow = vec4(mix(WATER_0, WATER_1, 0.06 + 0.94 * lit), 1.0);
	w.deep = vec4(mix(WATER_0, mix(WATER_1, WATER_2, 0.5), 0.03 + 0.97 * lit), 1.0);
	w.light = vec4(0.0);
	w.shelf = 4.0;
	w.reach = 24.0;
	w.line = 0.9;
	w.thread = 0.0;
	w.mesh = 0.06;
	w.calm = 0.8;
	w.facing = 0.0;
	w.swell = 0.0;
	w.bubbles = 0.5 * lit;
	vec3 c = still_liquid(q, depth, w, clock).rgb;
	// The rings run out over it in soft broken arcs, brightest in their middle.
	float ring = max(crest - 1.0 + 0.55 * f, 0.0) * smoothstep(0.3, 0.6, blotch) * smoothstep(1.0, 4.0, depth);
	return mix(c, WATER_2, (ring > 0.28 ? 0.75 : (ring > 0.12 ? 0.4 : 0.0)) * lit);
}

void fragment() {
	// The art pixel this is, by its middle, in the pool's own units (its area's top-left at 0).
	vec2 local = (floor(UV * box_size * 2.0) + 0.5) * 0.5;
	vec2 q = local - pool_at;
	vec2 half_size = pool_size * 0.5;
	vec2 centre = half_size;
	float f = clamp(fill, 0.0, 1.0);
	float d = octagon(q, centre, half_size, CUT);

	// The surface: its top sinks from the rim, its sides and foot draw in, to a puddle at f = 0.
	float empty = 1.0 - f;
	float drop = 1.0 + empty * pool_size.y * 0.36;
	float side = empty * pool_size.x * 0.28;
	float foot = 0.5 + empty * 5.0;
	vec2 s_min = vec2(side, drop);
	vec2 s_max = vec2(pool_size.x - side, pool_size.y - foot);
	vec2 s_half = max((s_max - s_min) * 0.5, vec2(0.5));
	vec2 s_centre = (s_min + s_max) * 0.5;
	// An octagon while full, rounding to a puddle as it drains.
	float edge = octagon(q, s_centre, s_half, min(CUT, min(s_half.x, s_half.y)));
	float round_edge = (length((q - s_centre) / s_half) - 1.0) * min(s_half.x, s_half.y);
	float ds = mix(round_edge, edge, smoothstep(0.0, 0.6, f));
	// A room's own basin says itself how deep it is, and so where the surface ends as it sinks.
	float cover = 1.0;
	float from_pool = d;
	bool north = q.y < s_min.y + 2.5;
	float foam = 0.0;
	if (own_basin) {
		vec4 bed = basin_at(q);
		float sunk = empty * basin_sinks;
		from_pool = bed.b;
		d = bed.r > 0.0 ? -bed.r : max(bed.b, 0.01);
		ds = sunk - bed.r;
		cover = bed.g;
		foam = (1.0 - bed.a) * 1.275;
		north = basin_at(q - vec2(0.0, 2.0)).r <= sunk;
	}
	float crest = crest_at(q, s_centre, clock);
	if (own_basin && from_pool > 0.0) {
		// No rings past the lip: the water runs there.
		crest = 0.0;
	}
	float blotch = blotches(q, clock);
	bool in_liquid = d <= 0.0 && ds <= 0.0;

	vec4 colour = vec4(0.0);
	if (glow_layer) {
		// Its light, added: soft round the rim, a wash over the liquid, the crests and glints shining.
		float strength = f * f;
		vec3 light = vec3(0.0);
		if (d > 0.0 || cover < 1.0) {
			float g = clamp(1.0 - (from_pool - RIM * 0.5) / (GLOW + RIM * 0.5), 0.0, 1.0);
			light = WATER_2 * g * g * 0.22 * strength * (d > 0.0 ? 1.0 : 1.0 - cover);
		}
		if (in_liquid) {
			// It is lit from below: a slow light rises in its middle, spreads and sinks back.
			float beat = 0.5 + 0.5 * sin(clock * 0.9);
			float inner = 1.0 - smoothstep(0.05, 0.75 + 0.25 * beat, length((q - s_centre) / s_half));
			light += mix(WATER_1, WATER_2, 0.35 * inner) * (0.08 + (own_basin ? 0.22 : 0.42) * (0.7 + 0.3 * beat) * inner) * strength * cover;
		}
		// Motes rising off it, fewer and fainter as it drains, gone when dry.
		for (int i = 0; i < MOTES; i++) {
			float n = float(i);
			float shown = clamp(f * float(MOTES) - n, 0.0, 1.0);
			float period = 2.2 + hash(n + 1.0) * 1.8;
			float t = fract(clock / period + hash(n + 7.0));
			vec2 start = s_centre + vec2((hash(n + 3.0) - 0.5) * s_half.x * 1.6, (hash(n + 5.0) - 0.35) * s_half.y * 1.1);
			vec2 at = start + vec2(sin(t * 6.2832 + n) * 1.5, -t * RISE);
			vec2 cell = floor(at * 2.0) * 0.5;
			float size = hash(n + 9.0) > 0.35 ? 1.0 : 0.5;
			if (q.x >= cell.x && q.x < cell.x + size && q.y >= cell.y && q.y < cell.y + size) {
				light += (size > 0.75 ? WATER_2 : SHINE) * sin(t * 3.14159) * shown * 0.9;
			}
		}
		colour = vec4(light, 0.0);
	} else if (own_basin) {
		// Its picture, wet and dark just over the surface; the liquid over it as much as it covers.
		vec2 uv = basin_uv(q);
		vec4 bare = uv.x < 0.0 ? vec4(0.0) : textureLod(basin_art, uv, 0.0);
		if (d <= 0.0 && ds > 0.0) {
			bare.rgb *= ds < 0.75 ? 0.5 : (ds < 2.5 + 2.0 * blotches(q * 1.7, 0.0) ? 0.78 : 1.0);
		}
		float over = in_liquid ? cover : 0.0;
		vec3 wet = over > 0.0 ? liquid(q, -ds, north, s_centre, s_half, crest, blotch, f) : vec3(0.0);
		float under = bare.a * (1.0 - over);
		float whole = over + under;
		colour = whole > 0.0 ? vec4((wet * over + bare.rgb * under) / whole, whole) : vec4(0.0);
		if (in_liquid && foams(q, foam, f)) {
			colour = vec4(SHINE, 1.0);
		}
	} else if (d > RIM) {
		colour = vec4(0.0);
	} else if (d > 0.0) {
		// The carved rim: a ring of dressed stones with a joint every so often, bevelled and lit from
		// the top-left, a dark outline outside and a dark seam against the basin.
		vec2 a = abs(q - centre) - half_size;
		bool corner = (a.x + a.y + CUT) * 0.70710678 > max(a.x, a.y) - 0.01;
		float along = a.x > a.y ? q.y : q.x;
		bool joint = !corner && mod(along + 4.0, 16.0) < 0.75;
		vec2 out_dir = q - centre;
		bool lit_outer = out_dir.y < -half_size.y * 0.3 || (out_dir.x < 0.0 && out_dir.y < half_size.y * 0.6);
		vec3 c = STONE_1;
		if (d > RIM - 0.5 || d < 0.5) {
			c = OUTLINE;
		} else if (joint) {
			c = OUTLINE;
		} else if (d > RIM - 1.5) {
			c = lit_outer ? STONE_2 : STONE_0;
		} else if (d < 1.5) {
			c = lit_outer ? STONE_0 : STONE_2;
		} else if (joint == false && mod(along + 4.0, 16.0) < 1.25) {
			c = STONE_2;
		} else {
			c = hash2(floor(q * 2.0)) > 0.92 ? STONE_0 : STONE_1;
		}
		colour = vec4(c, 1.0);
	} else if (ds > 0.0) {
		// The basin bared as it drains: its north wall in courses of stone, its floor wet and dark,
		// a wet dark ring just round the water, a glint now and then.
		vec3 c = STONE_0;
		if (q.y < s_min.y - 0.5 && ds > 1.0) {
			float course = floor(q.y / 3.0);
			bool bed = mod(q.y, 3.0) < 0.5;
			bool head = mod(q.x + course * 5.0, 10.0) < 0.5;
			c = (bed || head) ? OUTLINE : STONE_0;
		} else if (ds < 1.5) {
			c = OUTLINE;
		} else {
			// Its floor: big slabs, their joints dark, damp patches darker near the water.
			vec2 slab = vec2(mod(q.x + floor(q.y / 9.0) * 6.0, 13.0), mod(q.y, 9.0));
			bool joint = slab.x < 0.5 || slab.y < 0.5;
			bool damp = ds < 3.0 + 2.0 * blotches(q * 1.7, 0.0);
			c = (joint || damp) ? OUTLINE : STONE_0;
			if (!joint && !damp && hash2(floor(q * 2.0)) > 0.985) {
				c = WATER_0;
			}
		}
		colour = vec4(c, 1.0);
	} else {
		colour = vec4(liquid(q, -ds, north, s_centre, s_half, crest, blotch, f), 1.0);
	}
	float shown_share = clamp(come, 0.0, 1.0);
	COLOR = vec4(colour.rgb * (glow_layer ? shown_share : colour.a * shown_share), colour.a * shown_share);
}
