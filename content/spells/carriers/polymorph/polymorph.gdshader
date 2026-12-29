// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: VERTEX is in world space in vertex(), so each quad is placed in the world
// and every pixel can be found on the world's pixel grid (nothing else moves its vertices).
render_mode blend_premul_alpha, world_vertex_coords;

// A polymorph's shot in flight, the wool ball (content/spells/carriers/polymorph/: its card's own look,
// `CarrierCard.look_shader`; the owner, 2026-12-27): a ball of white curls that rolls the way it flies, a
// curl of the spell's colour wound into its middle, and tufts that come off it and shrink away behind. Every
// infusion shows (its palette): a spell of two to four winds as many colours into the curl.
// A copy of the plain head (`core/projectiles/shot_head.gdshader`: read it for the instance, the quad
// kinds and why the fragment stage stays small) with its core replaced by the ball: the same mesh of two
// quads, the core's light as the plain head's, the core quad grown to hold the ball and its tufts. Drawn by
// its card's pair of head batches (`ProjectileManager.register_body(shader, MESH_HEAD)`), warmed before the
// first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/shot_giants.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The flags (HEAD_LIVE in projectile_manager.gd): the shot is alive (its core is drawn).
const float HF_LIVE = 1.0;
// The quad kinds (HEAD_Q_* in projectile_manager.gd), in UV.y.
const float Q_LIGHT = 0.0;
const float Q_CORE = 1.0;
// The fragment's modes: a round light, the wool ball.
const float M_GLOW = 0.0;
const float M_BALL = 2.0;
// The ball, in world pixels at zoom 1: its curls' ring and size, its middle's size, how fast it rolls
// (radians a second); its tufts: how many, how far apart, how fast they come (a second).
const int CURLS = 6;
const float RING = 2.5;
const float CURL = 1.75;
const float HEART = 2.5;
const float ROLL = 11.0;
const int TUFTS = 4;
const float TUFT_STEP = 3.4;
const float TUFT_RATE = 5.0;
// The wool (docs/STYLE.md's Bone) and the outline round it.
const vec3 WOOL_HI = vec3(0.957, 0.945, 0.918);
const vec3 WOOL = vec3(0.831, 0.816, 0.878);
const vec3 WOOL_LO = vec3(0.639, 0.624, 0.722);
const vec3 LINE = vec3(0.078, 0.071, 0.122);

// What the vertex stage hands a pixel (by mode; see `fragment`): the pixel's world position, the
// mode, two numbers and four colours.
varying vec2 world;
varying flat vec4 box;
varying flat float mode;
varying flat vec4 v0;
varying flat vec4 v1;
varying flat vec4 c0;
varying flat vec4 c1;
varying flat vec4 c2;
varying flat vec4 c3;
// Its palette (`palette_floats`): the materials of its infusions, -1 past them.
varying flat vec4 inf;

// ---- Vertices ----

void vertex() {
	float flags = MODEL_MATRIX[1].y;
	vec2 head = MODEL_MATRIX[3].xy;
	// The way it flies (`_write_head`).
	vec2 way = vec2(MODEL_MATRIX[1].x, MODEL_MATRIX[0].y);
	// The mesh's vertex: its quad kind and corner in UV.y (kind + 0.25 or 0.75), its corner in
	// UV.x; a corner of the triangle is 0 or twice the box.
	float quad = floor(UV.y);
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 2.0 : 0.0, fract(UV.y) > 0.5 ? 2.0 : 0.0);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, 0.0, true);
	// Zoom 0 in the look (`look_core_zoom`): a speck; the rest is drawn at 1.
	bool speck = floor(COLOR.r * LOOK_CHANNEL + 0.5) < 4.0;
	float z = L.zoom;
	vec3 b = L.bits;
	bool live = flag_set(flags, HF_LIVE);
	bool lightning = bit_set(b, L_SPARKS);
	bool pull = bit_set(b, L_PULL);
	// The light: lightning flickers, void's is dimmer.
	float flicker = (lightning ? 0.55 + 0.9 * hash_seeded(floor(sim_time * 20.0), 0.0, 21.0, L.seed) : 1.0) * (pull ? 0.6 : 1.0);
	vec2 q_lo = vec2(0.0);
	vec2 q_hi = vec2(0.0);
	float m = M_BALL;
	vec4 a0 = vec4(0.0);
	vec4 a1 = vec4(0.0);
	vec4 k0 = vec4(0.0);
	vec4 k1 = vec4(0.0);
	vec4 k2 = vec4(0.0);
	vec4 k3 = vec4(0.0);
	bool shown = false;
	if (live && (quad == Q_LIGHT || quad == Q_CORE)) {
		shown = true;
		vec2 fly = length(way) > 0.01 ? normalize(way) : vec2(1.0, 0.0);
		vec2 at = head;
		if (bit_set(b, L_WEAVE)) {
			// Homing weaves it a pixel either side.
			at += vec2(-fly.y, fly.x) * (triangle(sim_time * 3.0 + L.seed * 0.25) > 0.0 ? 1.0 : 0.0);
		}
		vec2 px = floor(at);
		if (quad == Q_LIGHT) {
			m = M_GLOW;
			// A speck's light is a smaller one.
			float reach = speck ? 6.0 : 8.0 + 2.0 * z;
			q_lo = px + 0.5 - reach;
			q_hi = px + 0.5 + reach;
			a0 = vec4(px + 0.5, pull ? 0.45 : 0.0, 6.0);
			a1 = vec4((speck ? 0.6 : 0.8) * flicker, speck ? 2.0 : 3.0 + z, 0.35 * flicker, reach);
			k0 = vec4(L.glow, giant_glare(head));
		} else {
			// The ball round the head and its tufts behind along the way it flies: the box holds them all.
			vec2 back = at - fly * TUFT_STEP * z * float(TUFTS + 1);
			float pad = (RING + CURL) * z + 2.0;
			q_lo = floor(min(at, back) - pad);
			q_hi = floor(max(at, back) + pad) + 1.0;
			a0 = vec4(at, sim_time * ROLL * (fly.x < 0.0 ? -1.0 : 1.0), z);
			a1 = vec4(fly * TUFT_STEP * z, fract(sim_time * TUFT_RATE), floor(sim_time * TUFT_RATE));
			k0 = vec4(L.hot, 1.0);
			k1 = vec4(L.hi, 1.0);
			k2 = vec4(L.mid, 1.0);
			k3 = vec4(L.lo, 1.0);
		}
	}
	// Folded away when there is nothing to draw.
	VERTEX = shown ? q_lo + (q_hi - q_lo) * corner : vec2(-1.0e6);
	world = VERTEX;
	box = vec4(q_lo, q_hi);
	mode = m;
	v0 = a0;
	v1 = a1;
	c0 = k0;
	c1 = k1;
	c2 = k2;
	c3 = k3;
	inf = palette_floats(L.core, L.bits);
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

// ---- Fragments ----
// Small on purpose (core/README.md, "The shot shaders"): a pixel only colours itself from what
// its quad's vertices worked out, over the trail's few places. No look kinds, nothing read from
// the path.

void fragment() {
	vec2 P = world;
	// The art pixel's middle (art_centre; ART2) for its glow and its box; its sparkles stay a world
	// pixel each (`twinkle_px`), so they read zoomed out.
	vec2 c = art_centre(P);
	vec4 colour = vec4(0.0);
	if (mode < M_GLOW + 0.5) {
		// A round light (v0 its middle, the dark it casts and how far; v1 two falloffs).
		float r = length(c - v0.xy);
		float lit = v1.x * falloff(r, v1.y) + v1.z * falloff(r, v1.w);
		colour = glare_stain(c0.rgb * lit * glow_strength, v0.z * falloff(r, v0.w), c0.a);
	} else {
		// The tufts first (the ball is over them): each drifts to its side and shrinks as it falls behind.
		// v0: the ball's middle, its roll, its zoom; v1: a tuft's step back, how far the tufts are through
		// one, and how many came before.
		float z = v0.w;
		vec3 got = vec3(0.0);
		float a = 0.0;
		vec2 side = normalize(vec2(-v1.y, v1.x) + vec2(0.0001, 0.0));
		for (int j = 0; j < TUFTS; j++) {
			float age = float(j) + v1.z;
			float own = mod(v1.w - float(j), 7.0);
			float size = 1.7 * z * (1.0 - age / float(TUFTS));
			vec2 at = v0.xy - v1.xy * (age + 1.0) + side * (own - 3.0) * 0.16 * (1.0 + age) * z;
			float d = length(c - at) - size;
			if (size > 0.45 && d < 0.0) {
				got = (c.x - at.x) + (c.y - at.y) > size * 0.35 ? WOOL : WOOL_HI;
				a = 1.0;
			}
		}
		// The ball: its curls round its middle, each lit from the top left; the outline beyond them.
		vec2 p = (c - v0.xy) / z;
		float near = length(p) - HEART;
		vec2 of = p / HEART;
		for (int k = 0; k < CURLS; k++) {
			float turn = v0.z + TAU * float(k) / float(CURLS);
			vec2 q = p - vec2(cos(turn), sin(turn)) * RING;
			float d = length(q) - CURL;
			if (d < near) {
				near = d;
				of = q / CURL;
			}
		}
		if (near < 0.5 / z) {
			a = 1.0;
			float lit = dot(of, vec2(-0.62, -0.78)) + dot(p, vec2(-0.1, -0.13));
			got = near > 0.0 ? LINE : (lit > 0.05 ? WOOL_HI : (lit > -0.75 ? WOOL : WOOL_LO));
			// The curl of colour wound into its middle, turning with it.
			float r = length(p);
			if (r < 2.3) {
				float wound = fract((atan(p.y, p.x) - v0.z) / TAU + r * 0.42);
				if (wound < 0.42) {
					float n = max(palette_count(inf), 1.0);
					int who = int(mod(floor(r / 2.3 * n), n));
					vec3 own = r < 1.0 ? c1.rgb : c2.rgb;
					got = palette_turn(inf, who, r < 1.0 ? 2 : 1, own);
				}
			}
		}
		colour = vec4(got * a, a);
	}
	// Only the box's pixels: the rest of the triangle is outside the quad.
	bool inside = all(greaterThanEqual(c, box.xy)) && all(lessThan(c, box.zw));
	COLOR = inside ? colour : vec4(0.0);
	COLOR *= tops_shown();
}
