// SPDX-License-Identifier: GPL-3.0-or-later
// The drawing of `shot_head.gdshader` (read it for what this draws and how its instance or mesh
// is encoded), in an include so a card's own look that starts from it (`CarrierCard.look_shader`;
// docs/milestones/card-looks.md) includes it and keeps every fix to it, until the card replaces
// the include with code of its own. The including file has `shader_type` and `render_mode`.

// The core is drawn at the art's detail (ART_DETAIL art pixels a world unit: ArtDetail.DETAIL, 64 px
// a 32-unit cell; docs/STYLE.md, "The picture and the art's detail"; ART2), a shaded bead lit from the
// top-left: white-hot over its upper-left half (it is a light: shots outshine the floor, docs/STYLE.md
// "Readability"), its body in the light shade, its rim on the lower right in the base shade, rays
// out of it a pixel wide, and a thin dark edge round it all (`EDGE_WIDE`; docs/STYLE.md "Outline"). Its shape
// (`q` an art pixel's place from the middle pixel, `a` = abs(q)): HEAD_BODY(q) its distance from the
// middle by the body's own measure (the plain head's is round), HEAD_RAY(a, r, reach) a pixel of its
// rays past the body's radius `r` out to `reach` (the plain head's are a `+`),
// HEAD_RAY_EDGE(a, reach) a pixel of the dark edge round those rays. A card's own head may define all four before it
// includes this (the bolt's faceted diamond and `x`).
#ifndef HEAD_BODY
#define HEAD_BODY(q) length(q)
#define HEAD_RAY(a, r, reach) ((a.x == 0.0 || a.y == 0.0) && a.x + a.y > r && a.x + a.y <= reach)
#define HEAD_RAY_EDGE(a, reach) (min(a.x, a.y) <= 1.0 && a.x + a.y <= reach + 1.0)
#endif
// Round every core, on every ground, a thin dark edge (the owner, 2026-12-29: "Thin dark edge everywhere"): added
// light is not seen on bright sand, the edge is. How far past the body it reaches by the body's own measure, in art
// pixels (its shade: `EDGE_DEEP`).
const float EDGE_WIDE = 2.0;
// How much of its reach a shot's light is drawn to (past it nobody sees it, and a crowd's lights are most of its pixels).
const float LIGHT_SEEN = 0.92;

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/shot_orb.gdshaderinc"
#include "res://core/projectiles/shot_big.gdshaderinc"
#include "res://core/projectiles/shot_flame.gdshaderinc"
#include "res://core/projectiles/shot_giants.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The flags (HEAD_LIVE in projectile_manager.gd): the shot is alive (its core is drawn).
const float HF_LIVE = 1.0;
// The quad kinds (HEAD_Q_* in projectile_manager.gd), in UV.y.
const float Q_LIGHT = 0.0;
const float Q_CORE = 1.0;
// The fragment's modes: a round light, pixels (a square, a cross, a line beside it).
const float M_GLOW = 0.0;
const float M_PIXELS = 2.0;
// A neighbour or a line that is not there.
const vec2 FAR = vec2(1.0e7);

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
	// Zoom 0 in the look (`look_core_zoom`): a speck, its core one world pixel; the rest is drawn at 1.
	bool speck = floor(COLOR.r * LOOK_CHANNEL + 0.5) < 4.0;
	float z = L.zoom;
	vec3 b = L.bits;
	bool live = flag_set(flags, HF_LIVE);
	bool lightning = bit_set(b, L_SPARKS);
	bool pull = bit_set(b, L_PULL);
	bool orb = bit_set(b, CLOD) && bit_set(b, L_WEAVE);
	bool flame = bit_set(b, CLOD) && !orb && !pull && bit_set(b, L_EMBERS);
	// The light: lightning flickers, void's is dimmer, and a clod hardly gives any.
	float flicker = (lightning ? 0.55 + 0.9 * hash_seeded(floor(sim_time * 20.0), 0.0, 21.0, L.seed) : 1.0) * (pull ? 0.6 : 1.0) * (bit_set(b, CLOD) && !pull && !orb && !flame ? 0.35 : 1.0);
	vec3 hue = L.glow;
	// Its exact hit radius (`_write_head`): from BIG_FROM on a player's shot is a big one (shot_big.gdshaderinc).
	float hits = MODEL_MATRIX[0].x;
	bool big = false;
#ifdef BIG_LOOK
	big = hits > BIG_FROM && !bit_set(b, CLOD) && L.player != ENEMY_PLAYER;
#endif
	vec2 q_lo = vec2(0.0);
	vec2 q_hi = vec2(0.0);
	float m = M_PIXELS;
	vec4 a0 = vec4(0.0);
	vec4 a1 = vec4(FAR, FAR);
	vec4 k0 = vec4(0.0);
	vec4 k1 = vec4(0.0);
	vec4 k2 = vec4(0.0);
	vec4 k3 = vec4(0.0);
	bool shown = false;
	if (live && (quad == Q_LIGHT || quad == Q_CORE)) {
		shown = true;
		vec2 fly = length(way) > 0.01 ? normalize(way) : vec2(1.0, 0.0);
		vec2 at = head;
		if (bit_set(b, L_WEAVE) && !orb) {
			// Homing weaves it a world pixel either side.
			at += vec2(-fly.y, fly.x) * (triangle(sim_time * 3.0 + L.seed * 0.25) > 0.0 ? 1.0 : 0.0);
		}
		// Its middle art pixel (it moves by art pixels, half world units), in art pixels.
		vec2 px = floor(at * ART_DETAIL);
		vec2 mid_world = (px + 0.5) / ART_DETAIL;
		if (quad == Q_LIGHT) {
			m = M_GLOW;
			// A speck's light is a smaller one.
			float reach = speck ? 6.0 : big ? mix(8.0 + 2.0 * z, 1.7 * hits, smoothstep(BIG_FROM, BIG_WHOLE, hits)) : 8.0 + 2.0 * z;
			// Its quad ends where its light is under a level of the picture's 255; over a giant its comet needs it whole.
			float giant = giant_glare(head);
			float seen = giant > 0.0 ? reach : reach * LIGHT_SEEN;
			q_lo = mid_world - seen;
			q_hi = mid_world + seen;
			a0 = vec4(mid_world, pull ? 0.45 : 0.0, 6.0);
			a1 = vec4((speck ? 0.6 : 0.8) * flicker, speck ? 2.0 : 3.0 + z, 0.35 * flicker, reach);
			// Its alpha: how bright a giant under it is.
			k0 = vec4(hue, giant);
			// Over one it is a comet in its ramp (`glare_ball`): the way it flies beside it.
			k1 = vec4(pull ? VOID_LIGHT : L.hi, fly.x);
			k2 = vec4(pull ? VOID_BASE : L.mid, fly.y);
			k3 = vec4(pull ? OUTLINE : L.lo, speck ? 1.6 : (2.6 + 0.9 * z) * (lightning ? min(0.7 + 0.3 * flicker, 1.0) : 1.0));
		} else {
			// The bead: its body's radius in art pixels (a speck's is its middle pixel and the
			// three right and down of it, one world pixel), its rays to as far as the old `+` reached;
			// pierce lengthens it along the flight with a one-pixel line; void's is a dark heart
			// ringed in pink.
			// As big as the old `+` (the owner, 2026-11-26: the new detail at the old size, about
			// as wide as the hit): 2z + 1 world pixels across, its rays' tips 2z + 0.5 art pixels
			// from its middle.
			float r = speck ? 0.0 : 0.6 + 0.9 * z;
			float reach = speck ? 0.0 : 2.0 * z + 0.5;
			float half_size = (max(reach, r + EDGE_WIDE) + 1.0) / ART_DETAIL;
			q_lo = mid_world - half_size;
			q_hi = mid_world + half_size;
			a0 = vec4(px, speck ? -1.0 : r, reach);
			if (bit_set(b, L_STREAKS)) {
				a1 = vec4(at, at - fly * (2.0 + z)) * ART_DETAIL;
				q_lo = min(q_lo, min(at, at - fly * (2.0 + z)) - 1.0);
				q_hi = max(q_hi, max(at, at - fly * (2.0 + z)) + 1.0);
			}
			k0 = vec4(pull ? OUTLINE : L.hot, 1.0);
			k1 = vec4(pull ? VOID_LIGHT : L.hi, 1.0);
			k2 = vec4(pull ? VOID_BASE : L.mid, 1.0);
			// Void's dark heart (c3's alpha half: its middle dark, never its lit half).
			k3 = vec4(pull ? VOID_BASE : L.lo, pull ? 0.5 : 1.0);
			if (orb) {
				// An orb (c3's alpha a fifth; shot_orb.gdshaderinc): its body as big as it hits (a zoom step is four world
				// units of hit radius, `LOOK_CELL_PER_RADIUS`), its dark rim just past that.
				float body = max(8.5, 2.0 * ART_DETAIL * 2.0 * z + 1.5);
				bool leaf = bit_set(b, LEAF);
				// (A leaf is never infused, so a drip on one says it is a fish, a ripple beside that a coral one.)
				bool fish = leaf && bit_set(b, L_DROPS);
				float form = fish ? (bit_set(b, L_RIPPLE) ? ORB_FISH_CORAL : ORB_FISH) : leaf ? ORB_LEAF : orb_form(z, pull);
				a0 = vec4(px, body, form);
				// (A leaf turns from the way it flies, so a ring of them turns as one figure.)
				float spin = leaf ? sim_time * 3.5 + atan(fly.y, fly.x) : sim_time * (z >= ORB_HUGE ? 0.2 : 0.9) + L.seed;
				// (An eye blinks, and shuts for a moment as it does.)
				float beat = form == ORB_EYE ? clamp(abs(fract(sim_time / 2.6 + L.seed) - 0.5) * 16.0 - 0.6, 0.0, 1.0) : 0.5 + 0.5 * sin(sim_time * 3.0 + L.seed);
				beat = fish ? fract(sim_time * 2.4 + L.seed) : beat;
				a1 = vec4(form == ORB_EYE || fish ? fly : vec2(cos(spin), sin(spin)), beat, 0.0);
				float wide = (fish ? body * FISH_REACH : form == ORB_STAR || form == ORB_STAR_ARCS || leaf ? body * 1.36 : body) + 5.5;
				q_lo = min(q_lo, mid_world - wide / ART_DETAIL);
				q_hi = max(q_hi, mid_world + wide / ART_DETAIL);
				k0 = vec4(pull ? VOID_LIGHT : L.hi, 1.0);
				k1 = vec4(L.hot, 1.0);
				k2 = vec4(pull ? VOID_BASE : L.mid, 1.0);
				k3 = vec4(OUTLINE.rgb, 0.2);
			} else if (big) {
				// A sun (c3's alpha two fifths): it opens from its gem to as big as it hits, and kindles over its first moment
				// (the flags' fraction, `young_flags`), so its caster is seen in it.
				float open = smoothstep(BIG_FROM, BIG_WHOLE, hits);
				float body = mix(0.6 + 0.9 * z, hits * ART_DETAIL, open);
				a0 = vec4(px, body, big_element(b));
				a1 = vec4(fly, sim_time + L.seed, L.player);
				q_lo = mid_world - (body * BIG_REACH + 6.0) / ART_DETAIL;
				q_hi = mid_world + (body * BIG_REACH + 6.0) / ART_DETAIL;
				k0 = vec4(L.hot, hits);
				k1 = vec4(L.hi, min(1.0 - fract(flags) * 2.5, 0.3 + 0.7 * open));
				k2 = vec4(L.mid, 1.0);
				k3 = vec4(L.lo, 0.4);
			} else if (bit_set(b, CLOD)) {
				// A clod (c3's alpha 0): bigger than a bead, and no rays.
				a0 = vec4(px, r + 4.5, -1.0);
				q_lo = min(q_lo, mid_world - (r + 7.5) / ART_DETAIL);
				q_hi = max(q_hi, mid_world + (r + 7.5) / ART_DETAIL);
				k3.a = 0.0;
				if (pull) {
					// With void in it a ball of black smoke (c3's alpha an eighth), its ember as hot as its ramp.
					a0.z = r + 6.5;
					q_lo = min(q_lo, mid_world - (r + 10.5) / ART_DETAIL);
					q_hi = max(q_hi, mid_world + (r + 10.5) / ART_DETAIL);
					k3 = vec4(L.hot, 0.125);
				} else if (flame) {
					// With fire in it the flame of a candle (c3's alpha three tenths), its tip streaming out behind it.
					float body = r + FLAME_WIDER;
					a0.z = body;
					a1 = vec4(fly, sim_time + L.seed, 0.0);
					vec2 tip = mid_world - fly * body * FLAME_LONG / ART_DETAIL;
					q_lo = min(mid_world, tip) - (body + 4.0) / ART_DETAIL;
					q_hi = max(mid_world, tip) + (body + 4.0) / ART_DETAIL;
					k3 = vec4(OUTLINE.rgb, 0.3);
				}
			}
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
// its quad's vertices worked out. No loops, no look kinds, nothing read from the path.

// True when the art pixel at `P` (art pixels) is on the one-pixel line from `a` to `b`, drawn as the
// mockup's lines are: one pixel per step along the longer axis; `along` is how far along it is.
bool on_line(vec2 P, vec2 a, vec2 b, out float along) {
	vec2 ab = b - a;
	float l = length(ab);
	vec2 c = floor(P) + 0.5;
	if (l < 0.5) {
		along = 0.0;
		return all(equal(floor(P), floor(a)));
	}
	vec2 dir = ab / l;
	along = dot(c - a, dir);
	float s = dot(c - a, vec2(-dir.y, dir.x));
	float thin = 0.5 * max(abs(dir.x), abs(dir.y));
	return along >= -0.5 && along <= l + 0.5 && s >= -thin && s < thin;
}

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
		// Behind it the comet's body runs out to a tail.
		vec2 d = c - v0.xy;
		vec2 fly = vec2(c1.a, c2.a);
		float past = dot(d, fly);
		float round_by = length(vec2(past < 0.0 ? past * 0.42 : past, dot(d, vec2(-fly.y, fly.x))));
		colour = glare_ball(round_by, c3.a, c1.rgb, c2.rgb, c3.rgb, c0.rgb * lit * glow_strength, v0.z * falloff(r, v0.w), c0.a);
	} else {
		// The bead round art pixel v0.xy, its body's radius v0.z (below 0: a speck) and its rays'
		// reach v0.w; a line v1.xy-v1.zw (art pixels) beside it. c0 white-hot, c1 light, c2 base,
		// c3 shadow.
		vec2 q = A - v0.xy;
		vec2 a = abs(q);
		float d = HEAD_BODY(q);
		float lit = q.x + q.y;
		float along;
		bool speck = v0.z < 0.0;
		if (c3.a > 0.35 && c3.a < 0.45) {
			colour = big_colour(q, d, v0.z, c0.a, v1.z, v0.w, v1.xy, c1.a, BigRamp(c0.rgb, c1.rgb, c2.rgb, c3.rgb, P_LIGHT[int(v1.w)], P_BASE[int(v1.w)]));
		} else if (c3.a > 0.27 && c3.a < 0.33) {
			colour = flame_colour(q, v0.z, v1.xy, v1.z, c0, c1, c2, vec4(c3.rgb, 1.0));
		} else if (c3.a > 0.15 && c3.a < 0.25) {
			// An orb (shot_orb.gdshaderinc): v0.w its form, v1 its inside's turn and beat.
			colour = orb_colour(q, v0.z, v0.w, v1.xy, v1.z, c0, c1, c2, c3);
		} else if (c3.a > 0.0 && c3.a < 0.25) {
			// Smoke: three lumps grown together, dark, its rim lit up and left, an ember in it, its dark edge outside.
			float lumps = min(length(q), min(length(q - vec2(2.5, -1.5)), length(q + vec2(2.0, -2.5))) + 1.5);
			if (length(q) < 2.6) {
				colour = length(q) < 1.6 ? vec4(c3.rgb, 1.0) : c1;
			} else if (lumps <= v0.z + 1.0) {
				colour = lumps <= v0.z && lumps > v0.z - 1.6 ? (lit < 0.0 ? c1 : c2) : c0;
			}
		} else if (c3.a < 0.25) {
			// A clod: a lump, its lit edge up and left, a dark one round it, grass standing on its top.
			float lump = length(q + vec2(q.y > 0.0 ? 0.6 : -0.4, 0.0));
			bool blade = q.y < 0.0 && lump > v0.z - 1.0 && lump <= v0.z + 2.0 && mod(q.x, 2.0) < 0.5 && a.x < v0.z;
			if (blade) {
				colour = vec4(CLOD_GRASS, 1.0);
			} else if (lump <= v0.z) {
				colour = lump > v0.z - 1.2 && lit < 0.0 ? c0 : (all(equal(q, vec2(1.0, 1.0))) || all(equal(q, vec2(-2.0, 0.0))) || lit < -2.0 ? c1 : c2);
			} else if (lump <= v0.z + 1.0) {
				colour = vec4(c3.rgb, 1.0);
			}
		} else if (speck && q.x >= 0.0 && q.y >= 0.0 && q.x < 2.0 && q.y < 2.0) {
			// A speck: one world pixel, its highlight at the top-left.
			colour = lit < 0.5 ? c0 : c1;
		} else if (!speck && d <= v0.z) {
			// The body: the highlight up and left of the middle, the rim's lower right in the base.
			bool white = all(equal(q, vec2(0.0))) || (d <= max(v0.z - 1.0, 1.0) && lit <= 0.0);
			white = c3.a < 0.75 ? d <= max(v0.z - 2.0, 0.0) : white;
			colour = white ? c0 : (d > v0.z - 1.0 && lit > 0.0 ? c2 : c1);
		} else if (!speck && HEAD_RAY(a, v0.z, v0.w)) {
			// A ray: light, its tip in the base.
			colour = HEAD_RAY((a + step(vec2(0.5), a)), v0.z, v0.w) ? c1 : c2;
		} else if (v1.x < 1.0e6 && on_line(A + 0.5, v1.xy, v1.zw, along)) {
			// Pierce's line (a speck's too), over the dark edge.
			colour = c1;
		} else if (speck ? q.x >= -1.0 && q.y >= -1.0 && q.x <= 2.0 && q.y <= 2.0 : d <= v0.z + EDGE_WIDE || HEAD_RAY_EDGE(a, v0.w)) {
			colour = vec4(c3.rgb * EDGE_DEEP, 1.0);
		}
	}
	// Only the box's pixels: the rest of the triangle is outside the quad.
	bool inside = all(greaterThanEqual(c, box.xy)) && all(lessThan(c, box.zw));
	COLOR = inside ? colour : vec4(0.0);
	COLOR *= tops_shown();
}
