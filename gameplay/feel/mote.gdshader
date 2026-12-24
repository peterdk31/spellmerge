// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: VERTEX is in world space in vertex(), so each quad is placed in the world
// and the mote stands on the world's pixels (nothing else moves its vertices).
render_mode blend_premul_alpha, world_vertex_coords;

// Motes (gameplay/feel/mote.gd; docs/milestones/spell-spectacle.md, P1): single pixels (or a 2x2
// chunk) thrown from a point, with no game logic. A mote's whole flight comes from its row,
// written once by the CPU, its kind's numbers and the time since its birth: it flies with drag,
// rises or falls by a fake height, lands, bounces once, lies still, and cools step by step
// through its ramp's shades (no partial alpha; docs/STYLE.md), then is gone. Blending is
// premultiplied: the pixel is opaque, the glow round a hot one light added to what is below.
//
// Nothing here is a kind or a colour of its own:
// - the kinds' numbers are data (`MoteKind`, content/motes), handed over by mote.gd as
//   `kind_table`, a row a kind (up to MAX_KINDS), four texels across: its motion (gravity, drag,
//   bounce, glow), its sway (sway, its rate, first shade, how far its shape reaches from its pixel
//   in any frame and any way it turns: `Motes.reach_of`), its shape (frames, how they play: 0
//   life, 1 loop, 2 pick; frames a second; 1 when it turns with its flight) and its light (x: 1
//   for a kind drawn only where light falls, `MoteKind.lit_only`; y: how much the world's stirs
//   move it, `MoteKind.stirred`; z: the art pixels a world unit its shape is drawn at,
//   `MoteKind.detail`: 2 for a kind drawn at the art's detail, `shape_2x`, ART2), and their shapes as
//   `shape_atlas`: SHAPE_CELL squares, a kind's frames along its row (a shape at 1x in the middle of
//   its square), each pixel 0 none, 0.5 its shade, 1 the shade hotter. A kind at 2x stands on art
//   pixels (half world units) and its shape, reach and glow are counted in them;
// - a spell's ramp is the shot's own, picked by the shot shaders' `look_of` from its core colour
//   and its caster's ramp; any other ramp (a room's walls) is a row of `ramp_table` (white-hot,
//   light, base, shadow across).
//
// A row (Motes.DRAW_STRIDE floats; the batch sits untransformed at the origin, so the transform
// carries data, in full floats on every renderer):
//   MODEL_MATRIX[0].xy  its velocity along the floor (px/s)
//   MODEL_MATRIX[1].x   its birth, on `sim_time`'s clock (s)
//   MODEL_MATRIX[1].y   its height's velocity, up (px/s)
//   MODEL_MATRIX[3].xy  its ground point at birth (it is drawn there, raised by its height)
//   COLOR               its source / SOURCE_CODE (0-3 a hat ramp, 4 the enemies', +8 an exact
//                       colour; from 16 a row of the ramp table), its kind / KIND_CODE, its
//                       life / LIFE_MAX, its height at birth / HEIGHT_MAX
//   INSTANCE_CUSTOM     the core colour (a spell's), a seed (0-1)
// The colour and custom data are between 0 and 1 and need no more than bytes: a renderer may
// keep them as half floats or bytes.
//
// `mote_flight` is `Motes.flight` line for line.
//
// In a biome a batch holds one room's motes and is boxed to the room (`MoteRegions`,
// gameplay/feel/mote_regions.gd): a view culls the rooms it does not show, so nothing is culled here.
//
// A lit-only kind (docs/milestones/atmosphere.md, B: a room's dust in the air) reads the spell
// light's grid (light_grid.gdshaderinc, the grid of the view it is drawn in, as light_apply.gdshader
// reads it) at where it is: below the first of `lit_steps` it is not drawn (the dark), above each
// step it is a shade brighter (shadow, base, light, white-hot), in the light's hue. Its life does
// not cool it: it comes in through its shades and goes out through them (its brightest at the
// middle of its life, `shade_from`), the dimmer of the two winning, so it changes a shade at a time
// and is only ever gone from its shadow shade: it never pops. Its highlights are drawn as its body
// (a hotter pixel would skip a shade). `Motes.lit_shade` and `Motes.lit_life_shade` are the same
// lines on the CPU. With no light buffer (`light_on` off: the "Spell light" setting off) it is not
// drawn.

#include "res://core/projectiles/shot_palette.gdshaderinc"
// A mote is in one infusion's colours (`Motes.set_infusions` picks it): its look is never woven.
#define LOOK_OWN_INFUSIONS
#include "res://core/projectiles/shot_look.gdshaderinc"
// The world's stirs (gameplay/feel/stirs.gd; docs/milestones/atmosphere.md, E): a stirred kind's
// mote is drawn moved by the shots' wake (up to STIR_SHOT_PIXELS) and a blast's push (up to
// STIR_BLAST_PIXELS) where it is, times its kind's share; its flight is its own.
#include "res://gameplay/feel/stir.gdshaderinc"
const float STIR_SHOT_PIXELS = 5.0;
const float STIR_BLAST_PIXELS = 8.0;

uniform sampler2D kind_table : filter_nearest;
uniform sampler2D ramp_table : filter_nearest;
uniform sampler2D shape_atlas : filter_nearest;
// The spell light's buffer (Motes.set_light), for the lit-only kinds; `light_on` false: none. A mote
// reads it once, at its vertex (one light a mote, where it is).
#define LIGHT_VIEW_IN_VERTEX
#include "res://gameplay/feel/light_views.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"
uniform bool light_on = false;
// The light's brightest channel from which a lit-only mote shows in its shadow, base, light and
// white-hot shade (`SpellLight.lit_steps`, from the apply rect's own steps; Motes.DEFAULT_LIT_STEPS
// until handed them); and how much it takes the light's hue (0 none, 1 all of it).
uniform vec4 lit_steps = vec4(0.12, 0.16, 0.305, 0.45);
uniform float lit_hue = 0.6;

// Motes.LIFE_MAX, SOURCE_CODE, KIND_CODE, HEIGHT_MAX, MAX_KINDS, EXACT_SOURCE, TABLE_SOURCE;
// MoteKind.SHAPE_SIZE and SHAPE_CELL.
const float LIFE_MAX = 4.0;
const float SOURCE_CODE = 128.0;
const float KIND_CODE = 255.0;
const float HEIGHT_MAX = 63.75;
const int MAX_KINDS = 256;
const int SHAPE_SIZE = 5;
const int SHAPE_CELL = 11;
const float EXACT_SOURCE = 8.0;
const float TABLE_SOURCE = 16.0;
// How far a hot mote's glow reaches past its shape.
const float GLOW_REACH = 2.0;
// How far before now its way is read, to turn its shape (s).
const float TURN_LOOK = 0.03;
// How much quicker than its half life a lit-only mote comes into its first shade (and goes out of
// it): 2 is in its brightest from a quarter of its life to three quarters (Motes.RISE_SPEED).
const float RISE_SPEED = 2.0;

// The mote's pixel (its shape's middle) with its glow and the art pixels a world unit (`m_at`); its
// shade (`m_rgb`) and the shade hotter (`m_hot`); its shape (the atlas's square: kind's row, frame's
// column) and the way it is turned (cos, sin; 1, 0 unturned) (`m_cell_turn`); and the world pixel
// drawn (`m_px`). The small ones
// go together in a vector, since the Vulkan renderer gives every varying a slot of its own and a GPU
// has 32 (2026-11-22, D1: 33 failed to compile there).
//
// All a mote's own (not a pixel's) is worked out here at its vertex, so a pixel does only its shape
// (the motes' cost is their pixels': the owner, 2026-12-14, the web's 50-60 fps): a lit-only mote's
// light, its shade and tint (one colour, as m_hot and m_rgb both) and whether it is drawn at all (in
// the dark: no quad); and a quad holds only the pixels its shape and glow can reach.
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

// Where a mote of a kind of the motion `motion` and the sway `sway` (its `kind_table` row) is `t`
// seconds after its birth at the ground point `from` with the velocity `vel`, the height `h0` and
// the height's velocity `vz`: its ground point (xy) and its height (z). A falling kind lands,
// bounces once and then lies still.
vec3 mote_flight(vec2 from, vec2 vel, float h0, float vz, float t, vec4 motion, vec4 sway, float s) {
	float g = motion.x;
	float land = 1.0e9;
	float rest = 1.0e9;
	float rebound = 0.0;
	if (g > 0.0) {
		land = (vz + sqrt(vz * vz + 2.0 * g * max(h0, 0.0))) / g;
		rebound = (g * land - vz) * motion.z;
		rest = land + 2.0 * rebound / g;
	}
	float tm = min(max(t, 0.0), rest);
	float h = 0.0;
	if (tm < land) {
		h = h0 + vz * tm - 0.5 * g * tm * tm;
	} else if (tm < rest) {
		float q = tm - land;
		h = rebound * q - 0.5 * g * q * q;
	}
	float drag = motion.y;
	float along = drag > 0.0 ? (1.0 - exp(-drag * tm)) / drag : tm;
	vec2 ground = from + vel * along;
	float phase = s * 6.2832;
	ground.x += sway.x * (sin(tm * sway.y + phase) - sin(phase));
	return vec3(ground, max(h, 0.0));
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

void vertex() {
	ground_glares = 0.0;
	vec2 vel = MODEL_MATRIX[0].xy;
	float born = MODEL_MATRIX[1].x;
	float vz = MODEL_MATRIX[1].y;
	vec2 from = MODEL_MATRIX[3].xy;
	float source = floor(COLOR.r * SOURCE_CODE + 0.5);
	int k = clamp(int(floor(COLOR.g * KIND_CODE + 0.5)), 0, MAX_KINDS - 1);
	float life = COLOR.b * LIFE_MAX;
	float h0 = COLOR.a * HEIGHT_MAX;
	float ground_now = MODEL_MATRIX[3].y;
	float s = INSTANCE_CUSTOM.a;
	float t = sim_time - born;
	bool alive = life > 0.0 && t >= 0.0 && t < life;
	VERTEX = vec2(0.0);
	m_px = vec2(0.0);
	m_at = vec4(0.0, 0.0, 0.0, 1.0);
	m_rgb = vec3(0.0);
	m_hot = vec3(0.0);
	m_cell_turn = vec4(0.0, 0.0, 1.0, 0.0);
	vec4 light_of = alive ? texelFetch(kind_table, ivec2(3, k), 0) : vec4(0.0);
	bool lit_only = light_of.x > 0.5;
	// A lit-only mote with no light to read is not drawn.
	alive = alive && (light_on || !lit_only);
	// An unused row has no life: folded away, with none of the work below.
	if (alive) {
		vec4 motion = texelFetch(kind_table, ivec2(0, k), 0);
		vec4 sway = texelFetch(kind_table, ivec2(1, k), 0);
		vec4 shape = texelFetch(kind_table, ivec2(2, k), 0);
		vec3 at = mote_flight(from, vel, h0, vz, t, motion, sway, s);
		ground_now = at.y;
		if (light_of.y > 0.0) {
			at.xy += (stir_wake(at.xy) * STIR_SHOT_PIXELS + stir_blasts_at(at.xy, sim_time) * STIR_BLAST_PIXELS) * light_of.y;
		}
		vec2 seen = at.xy - vec2(0.0, at.z);
		ground_glares = glare_at(seen);
		vec3 shine = vec3(0.0);
		float most = 0.0;
		if (lit_only) {
			// The light it reads, in the view it is drawn in (found for a lit-only mote alone).
			shine = VERTEX_VIEW_LIGHT(seen);
			most = max(shine.r, max(shine.g, shine.b));
		}
		// In the dark (below the light's first step) a lit-only mote is not drawn: no quad.
		if (!lit_only || most >= lit_steps.x) {
			// Its art pixel (a world pixel at 1x, half of one at 2x): every place below is in them.
			float detail = max(light_of.z, 1.0);
			vec2 pixel = floor(seen * detail);
			// Cooling: evenly from its first shade down to shadow over its life.
			float shade_from = sway.z;
			int shade = int(min(shade_from + floor(t / life * (4.0 - shade_from)), 3.0));
			// Its frame: through them over its life, round them, or its own.
			float frames = max(shape.x, 1.0);
			float frame = shape.y < 0.5 ? floor(t / life * frames) : (shape.y < 1.5 ? floor(t * shape.z + s * frames) : floor(s * frames));
			frame = mod(clamp(frame, 0.0, 1.0e6), frames);
			// Turned with its way (8 ways), read over the last moment; at rest, the way it was thrown.
			vec2 turn = vec2(1.0, 0.0);
			float reach = detail > 1.5 ? float(SHAPE_CELL / 2) : float(SHAPE_SIZE / 2);
			if (shape.w > 0.5) {
				vec3 before = mote_flight(from, vel, h0, vz, t - TURN_LOOK, motion, sway, s);
				vec2 way = seen - (before.xy - vec2(0.0, before.z));
				if (dot(way, way) < 0.0025) {
					way = vel;
				}
				float angle = round(atan(way.y, way.x) / 0.7854) * 0.7854;
				turn = vec2(cos(angle), sin(angle));
				reach += 1.0;
			}
			// A lit-only mote is drawn as its body alone: it has no glow.
			float lit = shade <= 1 && !lit_only ? motion.w * glow_strength : 0.0;
			// A glowing mote's quad holds its glow (as far from its pixel for every shape); one
			// with none only its shape's pixels (P1c: most motes are a pixel or two, and their
			// fragments were most of their cost). A pixel in it nothing reaches is discarded.
			reach = lit > 0.0 ? reach + GLOW_REACH * detail : sway.w;
			vec2 corner = vec2(UV.x > 0.5 ? 1.0 : 0.0, UV.y > 0.5 ? 1.0 : 0.0);
			vec2 p = mix(pixel - reach, pixel + 1.0 + reach, corner);
			VERTEX = p / detail;
			m_px = p;
			m_at = vec4(pixel, lit, detail);
			m_cell_turn = vec4(vec2(frame, float(k)) * float(SHAPE_CELL), turn);
			if (!lit_only) {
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
			} else {
				// In through its shades and out again: its first shade at the middle of its life.
				float rise = min((1.0 - abs(2.0 * t / life - 1.0)) * RISE_SPEED, 1.0);
				float life_shade = clamp(3.0 - floor(rise * (4.0 - shade_from)), shade_from, 3.0);
				// As bright as the light under it, no brighter than its life allows; a highlight is
				// drawn as its body (one colour for all its pixels).
				float step_of = most >= lit_steps.w ? 0.0 : (most >= lit_steps.z ? 1.0 : (most >= lit_steps.y ? 2.0 : 3.0));
				int lit_shade = int(max(step_of, life_shade));
				vec3 rgb = mote_shade(source, INSTANCE_CUSTOM.rgb, s, lit_shade);
				m_rgb = rgb * mix(vec3(1.0), shine / max(most, 0.0001), lit_hue);
				m_hot = m_rgb;
			}
		}
	}
	// Its line: a hand's height over its ground point now, or as high as it was thrown when that is lower (a
	// shot's motes: the shot's own line).
	TOPS_PLACE(VERTEX, ground_now - min(h0, TOPS_LINE_UP));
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
