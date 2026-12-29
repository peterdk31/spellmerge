// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A rocket in flight (content/spells/carriers/rocket/: its card's own look, `CarrierCard.look_shader`;
// docs/milestones/card-looks.md): drawn from a copy of the plain shot head (`core/projectiles/shot_head.gdshaderinc`:
// read it for the instance, the quad kinds and why the fragment stage stays small) with a rocket for
// its core: a body along its flight in the shot's colours, lit from the top-left, a white-hot nose,
// fins at its back and a flickering flame behind them. It wobbles about its way, a world pixel and a
// half either side and its nose swinging with it, a round about every half second (drawing only:
// where it hits is its shot's place, `CarrierRocket`); its smoke is a plume naming its card
// (content/plumes/rocket_trail.tres, Feel's plumes). Drawn at the art's detail as the head is (ART2), by its card's
// pair of head batches (`ProjectileManager.register_body(shader, MESH_HEAD)`), warmed before the
// first room. Of the plain head's look layers it keeps only the light and the ramp: no speck, no
// pierce line (L_STREAKS), no homing weave (its wobble instead), no lightning flicker and no void
// colours; its infusions show in its ramp, its trail and its burst.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/shot_giants.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The flags (HEAD_LIVE in projectile_manager.gd): the shot is alive (its core is drawn).
const float HF_LIVE = 1.0;
// The quad kinds (HEAD_Q_* in projectile_manager.gd), in UV.y.
const float Q_LIGHT = 0.0;
const float Q_CORE = 1.0;
// The fragment's modes: a round light, the rocket's pixels.
const float M_GLOW = 0.0;
const float M_PIXELS = 2.0;
// Its wobble: how far either side (world units), how fast (radians a second) and how far its nose
// swings with it (radians).
const float WOBBLE = 1.5;
const float WOBBLE_RATE = 12.0;
const float WOBBLE_TURN = 0.3;
// Its size at zoom 1 in art pixels, times its zoom (`CarrierRocket.LOOK_LONG`, `LOOK_WIDE`,
// `LOOK_NOSE`, `LOOK_FIN`, `LOOK_FLAME`: the same numbers): from its middle to its nose (and as far
// to its fins), its body's half-width, its nose's taper, its fins' reach out past its body and their
// length, and its flame's length. All of it grows with the zoom, as its hit radius does (the zoom is
// its radius's, `ProjectileManager.look_zoom`), so a rocket of four Bigger is drawn as many times
// bigger as it hits (the owner, 2026-12-18); its lines stay one pixel.
const float LOOK_LONG = 5.5;
const float LOOK_WIDE = 1.5;
const float LOOK_NOSE = 2.5;
const float LOOK_FIN = 2.0;
const float LOOK_FLAME = 2.5;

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
	float z = L.zoom;
	bool live = flag_set(flags, HF_LIVE);
	vec2 q_lo = vec2(0.0);
	vec2 q_hi = vec2(0.0);
	float m = M_PIXELS;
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
		// The wobble: a sine about its way, its nose swinging with it, each shot of a fan at its own
		// phase (from its heading: a head has no seed of its own).
		float phase = sim_time * WOBBLE_RATE + atan(fly.y, fly.x) * 3.0;
		vec2 across = vec2(-fly.y, fly.x);
		vec2 at = head + across * sin(phase) * WOBBLE;
		float turn = cos(phase) * WOBBLE_TURN;
		vec2 nose = fly * cos(turn) + across * sin(turn);
		// Its middle art pixel (it moves by art pixels, half world units), in art pixels.
		vec2 px = floor(at * ART_DETAIL);
		vec2 mid_world = (px + 0.5) / ART_DETAIL;
		// Its length nose to fins and its half-width, art pixels, as many times its zoom-1 size as
		// its zoom.
		float long_half = LOOK_LONG * z;
		float wide = LOOK_WIDE * z;
		if (quad == Q_LIGHT) {
			m = M_GLOW;
			// Its light sits on its flame, behind it.
			vec2 lamp = mid_world - nose * (long_half + LOOK_FIN * z) / ART_DETAIL;
			float reach = 9.0 + 2.0 * z;
			q_lo = lamp - reach;
			q_hi = lamp + reach;
			a0 = vec4(lamp, 0.0, 6.0);
			a1 = vec4(0.8, 3.0 + z, 0.35, reach);
			k0 = vec4(L.glow, giant_glare(head));
		} else {
			// Its box: its flame's tip (its flicker at most 2 x zoom) or a fin's, whichever is further.
			float half_size = (long_half + (LOOK_FLAME + 2.0) * z + 2.0) / ART_DETAIL;
			q_lo = mid_world - half_size;
			q_hi = mid_world + half_size;
			a0 = vec4(px, long_half, wide);
			// Its nose's way, the flame's flicker (a new length every 20th of a second or so,
			// re-rolled as its wobble's round turns) and its zoom.
			a1 = vec4(nose, floor(hash_seeded(floor(sim_time * 20.0), floor(phase), 17.0, L.seed) * 3.0) * z, z);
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
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

// ---- Fragments ----
// Small on purpose (core/README.md, "The shot shaders"): a pixel only colours itself from what
// its quad's vertices worked out. No loops, nothing read from the path.

void fragment() {
	vec2 P = world;
	// The art pixel (ART_DETAIL a world unit) and its middle, in world units.
	vec2 A = floor(P * ART_DETAIL);
	vec2 c = (A + 0.5) / ART_DETAIL;
	vec4 colour = vec4(0.0);
	if (mode < M_GLOW + 0.5) {
		// A round light (v0 its middle, the dark it casts and how far; v1 two falloffs).
		float r = length(c - v0.xy);
		float lit = v1.x * falloff(r, v1.y) + v1.z * falloff(r, v1.w);
		colour = glare_stain(c0.rgb * lit * glow_strength, v0.z * falloff(r, v0.w), c0.a);
	} else {
		// The rocket round art pixel v0.xy, v0.z art pixels from its middle to its nose and as far
		// to its fins, v0.w its body's half-width; v1.xy its nose's way, v1.z its flame's flicker, v1.w
		// its zoom (what its nose, fins and flame are times). c0 white-hot, c1 light, c2 base, c3 shadow.
		vec2 q = A + 0.5 - (v0.xy + 0.5);
		vec2 nose = v1.xy;
		vec2 across = vec2(-nose.y, nose.x);
		float u = dot(q, nose);
		float v = dot(q, across);
		float s = abs(v);
		float len = v0.z;
		float wide = v0.w;
		// Lit from the top-left: the side of it facing up the screen is light.
		bool up = dot(across * sign(v + 0.001), vec2(-0.7071, -0.7071)) > 0.0;
		// Its half-width along it: a point at its nose, its body, fins at its back.
		float grown = v1.w;
		float taper = LOOK_NOSE * grown;
		float nose_from = len - taper;
		float body = u > nose_from ? wide * (len - u) / taper : wide;
		bool in_body = u >= -len && u <= len + 0.5 && s <= body + 0.5;
		float fin = LOOK_FIN * grown;
		bool in_fin = !in_body && u >= -len - 0.5 && u < -len + fin && s <= wide + fin;
		float flame = LOOK_FLAME * grown + v1.z;
		bool in_flame = u < -len - 0.5 && u >= -len - 0.5 - flame && s <= max(wide - 0.5, 0.5) * (1.0 - (-len - 0.5 - u) / (flame + 1.0)) + 0.5;
		if (in_body) {
			bool edge = s > body - 0.5;
			vec3 rgb = u > nose_from ? c0.rgb : (edge ? (up ? c1.rgb : c3.rgb) : (up ? c1.rgb : c2.rgb));
			colour = vec4(rgb, 1.0);
		} else if (in_fin) {
			colour = vec4(up ? c2.rgb : c3.rgb, 1.0);
		} else if (in_flame) {
			// White-hot at its root, light at its tip.
			colour = vec4(-u < len + 2.0 * grown ? c0.rgb : c1.rgb, 1.0);
		}
	}
	// Only the box's pixels: the rest of the triangle is outside the quad.
	bool inside = all(greaterThanEqual(c, box.xy)) && all(lessThan(c, box.zw));
	COLOR = inside ? colour : vec4(0.0);
	COLOR *= tops_shown();
}
