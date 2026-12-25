// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: VERTEX is in world space in vertex(), so each quad is placed in the world
// and the mote stands on the world's pixels (nothing else moves its vertices).
render_mode blend_premul_alpha, world_vertex_coords;

// The portals' motes (Feel's portal look, gameplay/feel/portal_look.gd and portal_motes.gd; the
// owner, 2026-12-17: "Portal look on the GPU"): a gate's lips, its loose motes and the dotted line
// to each exit, placed here, on the GPU, from a few numbers a stream, where the look placed each
// mote on the CPU before. Each is a mote of the motes' own look (`mote.gdshader`): a still mote
// just born there, its age (so its shade, white-hot to its ramp's shadow, and its glow) its
// twinkle's, drawn by its kind's shape from the motes' tables (`kind_table`, `shape_atlas`, handed
// over from the motes' material) in its spell's ramp (`mote_shade`). Drawn only.
//
// The batch's mesh is QUADS quads (`PortalMotes.QUADS`), the n-th quad's corners at UV
// (2 n + x, y) for x, y in 0, 1: the quad tells its mote by its UV. A row (an instance) is one
// stream, its quads its motes; a quad with no mote in its stream is folded away (no fragments).
// The batch sits untransformed at the origin, so the transform carries data, in full floats:
//   COLOR.r            the motes' source / SOURCE_CODE (`Motes.spell_source`: the ramp)
//   COLOR.g            their kind / KIND_CODE (the ward)
//   COLOR.b            what the row is / 255: LIP, LOOSE or LINE, plus MOUTH (a mouth's gate), RIGHT
//                      (the lip on the right of the way through) and FLIP (the gate's up is turned)
//   COLOR.a            a loose row's infusions / 255 (it draws every that-many-th loose mote)
//   INSTANCE_CUSTOM    the motes' core colour (their infusion's tint; the spell's with none)
// A lip's or a loose row's:
//   MODEL_MATRIX[0].x  the angle (radians) the way through the gate runs across it
//   MODEL_MATRIX[0].y  the gate's key (`PortalMotes.gate_key`: its motes' own numbers)
//   MODEL_MATRIX[1].xy a lip's: the lens's half height and half width now (px); a loose row's: the
//                      gate's size (its radius over the look's RADIUS) and its first loose mote
//   MODEL_MATRIX[3].xy the gate's middle
// A line's (a stretch of the dotted line to an exit, up to QUADS dots):
//   MODEL_MATRIX[0].xy from one dot to the next; MODEL_MATRIX[1].xy its first dot and the one past
//   its last, counted from MODEL_MATRIX[3].xy, the mouth.
//
// The placing is portal_look.gd's before (`_lips`, `_loose`, `_line`), line for line in its sums;
// the mote's look below is mote.gdshader's for a still mote of a kind not lit-only and not stirred
// (`mote_shade` and the fragment line for line: test_portal_look.gd compares them).

#include "res://core/projectiles/shot_palette.gdshaderinc"
// A mote is in one infusion's colours: its look is never woven.
#define LOOK_OWN_INFUSIONS
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

uniform sampler2D kind_table : filter_nearest;
uniform sampler2D ramp_table : filter_nearest;
uniform sampler2D shape_atlas : filter_nearest;

// Motes.SOURCE_CODE, KIND_CODE, EXACT_SOURCE, TABLE_SOURCE; MoteKind.SHAPE_SIZE and SHAPE_CELL.
const float SOURCE_CODE = 128.0;
const float KIND_CODE = 255.0;
const int MAX_KINDS = 256;
const int SHAPE_SIZE = 5;
const int SHAPE_CELL = 11;
const float EXACT_SOURCE = 8.0;
const float TABLE_SOURCE = 16.0;
// How far a hot mote's glow reaches past its shape (mote.gdshader's).
const float GLOW_REACH = 2.0;

// What a row is (`PortalMotes`: LIP, LOOSE, LINE and the flags).
const int LIP = 0;
const int LOOSE = 1;
const int LINE = 2;
const int MOUTH = 4;
const int RIGHT = 8;
const int FLIP = 16;
// The look's numbers (portal_look.gd's, test_portal_look.gd compares them): a lip's motes, rows and
// run (laps a second); the loose motes and how far out they reach; a placed mote's life, the ages it
// twinkles between, a dim one's age and the line's.
const int LIP_MOTES = 22;
const int LIP_ROWS = 2;
const float LIP_RUN = 0.45;
const int LOOSE_MOTES = 10;
const float LOOSE_REACH = 12.0;
const float ROW_LIFE = 1.0;
const float TWINKLE_FROM = 0.06;
const float TWINKLE_SPAN = 0.4;
const float DIM_AGE = 0.35;
const float LINE_AGE = 0.6;
const float LINE_SEED = 0.5;

// mote.gdshader's: the mote's pixel with its glow and detail; its shade and the shade hotter; its
// shape's square and turn; the world pixel drawn.
varying flat vec4 m_at;
varying flat vec3 m_rgb;
varying flat vec3 m_hot;
varying flat vec4 m_cell_turn;
varying vec2 m_px;

// How far from its pixel a hot mote's glow reaches (its falloff's end), in its art pixels: a pixel
// at least this far gets none of it.
float glow_radius(float detail) {
	return (float(SHAPE_SIZE / 2) + GLOW_REACH) * detail;
}

// Shade `shade` (0 white-hot ... 3 shadow) of the ramp of `source` (with the core colour `c`).
vec3 mote_shade(float source, vec3 c, float s, int shade) {
	if (source >= TABLE_SOURCE) {
		return texelFetch(ramp_table, ivec2(shade, int(source - TABLE_SOURCE)), 0).rgb;
	}
	// The shot's own ramp, as the shot shaders pick it.
	bool exact = source >= EXACT_SOURCE;
	Look L = look_of(c, mod(source, EXACT_SOURCE), 1.0, vec3(0.0, 0.0, exact ? 128.0 : 0.0), s, false);
	return shade == 0 ? L.hot : (shade == 1 ? L.hi : (shade == 2 ? L.mid : L.lo));
}

// A number in [0, 1) from three numbers (portal_look.gd's `_hash`).
float gate_hash(float a, float b, float c) {
	float s = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453;
	return s - floor(s);
}

// A twinkling mote's age now, by its `key` (portal_look.gd's `_twinkle`).
float twinkle(float key, bool dim) {
	float tw = fract(sim_time * (1.3 + gate_hash(key, 1.0, 0.0)) + gate_hash(key, 2.0, 0.0));
	return (dim ? DIM_AGE : 0.0) + TWINKLE_FROM + TWINKLE_SPAN * tw;
}

// Half the lens's width `n` (-1 to 1) of the way up it, for a lens `wide` across.
float lens_width(float n, float wide) {
	return wide * sqrt(max(0.0, 1.0 - n * n));
}

void vertex() {
	ground_glares = 0.0;
	int quad = int(floor(UV.x * 0.5));
	vec2 corner = vec2(mod(floor(UV.x), 2.0), UV.y > 0.5 ? 1.0 : 0.0);
	int code = int(floor(COLOR.b * 255.0 + 0.5));
	int what = code % 4;
	float dir = (code & MOUTH) != 0 ? 1.0 : -1.0;
	float source = floor(COLOR.r * SOURCE_CODE + 0.5);
	int k = clamp(int(floor(COLOR.g * KIND_CODE + 0.5)), 0, MAX_KINDS - 1);
	vec2 centre = MODEL_MATRIX[3].xy;
	vec2 across = vec2(cos(MODEL_MATRIX[0].x), sin(MODEL_MATRIX[0].x));
	vec2 up = vec2(-across.y, across.x) * ((code & FLIP) != 0 ? -1.0 : 1.0);
	float key = MODEL_MATRIX[0].y;
	// Where this quad's mote is, its age (its shade) and its seed; `drawn` false: no mote.
	vec2 at = vec2(0.0);
	float t = 0.0;
	float s = 0.0;
	bool drawn = false;
	if (what == LIP) {
		float side = (code & RIGHT) != 0 ? 1.0 : -1.0;
		int r = quad / LIP_MOTES;
		int m = quad % LIP_MOTES;
		drawn = r < LIP_ROWS;
		float tall = MODEL_MATRIX[1].x;
		float wide = MODEL_MATRIX[1].y;
		float lap = fract(float(m) / float(LIP_MOTES) + sim_time * (LIP_RUN + float(r) * 0.2) * side * dir + float(r) * 0.5 / float(LIP_MOTES));
		float n = lap * 2.0 - 1.0;
		at = centre + across * (side * (lens_width(n, wide) + 0.6 + float(r) * 1.3)) + up * (n * tall);
		float mote_key = float(m + r * 50 + (side > 0.0 ? 200 : 0)) + key;
		t = twinkle(mote_key, r > 0);
		s = gate_hash(mote_key, 3.0, 0.0);
	} else if (what == LOOSE) {
		// Every that-many-th loose mote from the first (its infusion's), each infusion a row.
		float size = MODEL_MATRIX[1].x;
		float m = MODEL_MATRIX[1].y + float(quad) * max(floor(COLOR.a * 255.0 + 0.5), 1.0);
		float v = sim_time * 0.7 + gate_hash(m, key, 0.0);
		float p = fract(v);
		drawn = m < float(LOOSE_MOTES) && (dir > 0.0 || p <= 0.85);
		float ang = gate_hash(m, floor(v), key + 1.0) * TAU + p * 1.5 * dir;
		float d = (dir > 0.0 ? LOOSE_REACH * (1.0 - p) + 2.0 : 2.0 + LOOSE_REACH * p) * size;
		at = centre + across * (cos(ang) * d * 0.7) + up * (sin(ang) * d);
		t = twinkle(m + key, true);
		s = gate_hash(m, key, 5.0);
	} else {
		float dot_at = MODEL_MATRIX[1].x + float(quad);
		drawn = dot_at < MODEL_MATRIX[1].y;
		at = centre + MODEL_MATRIX[0].xy * dot_at;
		t = LINE_AGE;
		s = LINE_SEED;
	}
	VERTEX = vec2(0.0);
	m_px = vec2(0.0);
	m_at = vec4(0.0, 0.0, 0.0, 1.0);
	m_rgb = vec3(0.0);
	m_hot = vec3(0.0);
	m_cell_turn = vec4(0.0, 0.0, 1.0, 0.0);
	// A quad with no mote: folded away, with none of the work below.
	if (drawn) {
		// On the world's whole pixels, as a placed mote is (`PlacedMotes.put`).
		vec2 seen = floor(at + 0.5);
		vec4 light_of = texelFetch(kind_table, ivec2(3, k), 0);
		vec4 motion = texelFetch(kind_table, ivec2(0, k), 0);
		vec4 sway = texelFetch(kind_table, ivec2(1, k), 0);
		vec4 shape = texelFetch(kind_table, ivec2(2, k), 0);
		// A still mote's sway (mote.gdshader's `mote_flight` with no velocity and no height).
		float phase = s * 6.2832;
		seen.x += sway.x * (sin(t * sway.y + phase) - sin(phase));
		// From here mote.gdshader's, for a mote not lit-only.
		float life = ROW_LIFE;
		float detail = max(light_of.z, 1.0);
		vec2 pixel = floor(seen * detail);
		float shade_from = sway.z;
		ground_glares = glare_at(seen);
		int shade = int(min(shade_from + floor(t / life * (4.0 - shade_from)), 3.0));
		float frames = max(shape.x, 1.0);
		float frame = shape.y < 0.5 ? floor(t / life * frames) : (shape.y < 1.5 ? floor(t * shape.z + s * frames) : floor(s * frames));
		frame = mod(clamp(frame, 0.0, 1.0e6), frames);
		// A still mote that turns with its way is turned the way it was thrown: none, so unturned.
		vec2 turn = vec2(1.0, 0.0);
		float reach = detail > 1.5 ? float(SHAPE_CELL / 2) : float(SHAPE_SIZE / 2);
		if (shape.w > 0.5) {
			reach += 1.0;
		}
		float lit = shade <= 1 ? motion.w * glow_strength : 0.0;
		reach = lit > 0.0 ? reach + GLOW_REACH * detail : sway.w;
		vec2 p = mix(pixel - reach, pixel + 1.0 + reach, corner);
		VERTEX = p / detail;
		m_px = p;
		m_at = vec4(pixel, lit, detail);
		m_cell_turn = vec4(vec2(frame, float(k)) * float(SHAPE_CELL), turn);
		m_rgb = mote_shade(source, INSTANCE_CUSTOM.rgb, s, shade);
		m_hot = mote_shade(source, INSTANCE_CUSTOM.rgb, s, max(shade - 1, 0));
		if (ground_glares > 0.0) {
			// On ground that glares its full colour, as much as it glares: never so pale it is lost, nor so
			// dark it is a burn.
			m_hot = mix(m_hot, mote_shade(source, INSTANCE_CUSTOM.rgb, s, min(shade, 1)), ground_glares);
			m_rgb = mix(m_rgb, mote_shade(source, INSTANCE_CUSTOM.rgb, s, 2), ground_glares);
			// Its rim (and its glow) fades out over the last of its hot shades, never gone at a step.
			float hot_for = life * (2.0 - shade_from) / (4.0 - shade_from);
			m_at.z *= mix(1.0, clamp(2.0 - 2.0 * t / max(hot_for, 0.001), 0.0, 1.0), ground_glares);
		}
	}
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

void fragment() {
	vec2 d = floor(m_px) - m_at.xy;
	// The shape's pixel this one is: turned back by its way, to the nearest pixel.
	vec2 q = round(vec2(m_cell_turn.z * d.x + m_cell_turn.w * d.y, -m_cell_turn.w * d.x + m_cell_turn.z * d.y));
	float half_size = float(SHAPE_CELL / 2);
	float mark = 0.0;
	if (abs(q.x) <= half_size && abs(q.y) <= half_size) {
		mark = texelFetch(shape_atlas, ivec2(m_cell_turn.xy + q + half_size), 0).r;
	}
	if (mark > 0.75) {
		COLOR = vec4(m_hot, 1.0);
	} else if (mark > 0.25) {
		COLOR = vec4(m_rgb, 1.0);
	} else {
		// The glow round a hot mote: light added, no alpha. A pixel it does not reach (past its
		// falloff, or round a mote with none: a lit-only one's) would add nothing: not drawn, so
		// it costs no blend.
		float reached = falloff(length(d), glow_radius(m_at.w));
		if (m_at.z * reached <= 0.0) {
			discard;
		}
		COLOR = vec4(m_rgb * m_at.z * 0.5 * reached, 0.0);
		if (ground_glares > 0.0) {
			// On ground that glares a thin dark rim round its shape in the glow's place.
			float beside = 0.0;
			for (int i = 0; i < 4; i++) {
				vec2 n = q + (i < 2 ? vec2(float(i) * 2.0 - 1.0, 0.0) : vec2(0.0, float(i) * 2.0 - 5.0));
				if (abs(n.x) <= half_size && abs(n.y) <= half_size) {
					beside = max(beside, texelFetch(shape_atlas, ivec2(m_cell_turn.xy + n + half_size), 0).r);
				}
			}
			float rim = beside > 0.25 ? min(m_at.z * 3.0, 1.0) : 0.0;
			COLOR = mix(COLOR, vec4(m_rgb * m_rgb * 0.35, 1.0) * rim, ground_glares);
		}
	}
	COLOR *= tops_shown();
}
