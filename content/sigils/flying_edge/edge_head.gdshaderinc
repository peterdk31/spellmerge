// SPDX-License-Identifier: GPL-3.0-or-later
// A strike's edge in flight (the sigil Flying Edge, content/sigils/flying_edge/; `StrikeEdges`): drawn from a copy of the
// plain shot head (`core/projectiles/shot_head.gdshaderinc`: read it for the instance, the quad kinds and why the fragment
// stage stays small). It is the front of the circle it hits with, a crescent from one side to the other, thick in its
// middle and a point at either end: white-hot along its front, its ramp behind, a thin dark edge round it, and a thinner
// second line trailing it. With CROSSED it is two cuts across each other (a burst's). Drawn at the art's detail, as big as
// it hits: its exact hit radius is in its row. Of the plain head's look layers it keeps only the light and the ramp.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/shot_giants.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// Where its light sits, a share of its radius ahead of its middle.
#ifdef CROSSED
#define LAMP_AT 0.0
#else
#define LAMP_AT 0.7
#endif

// The flags (HEAD_LIVE in projectile_manager.gd): the shot is alive (its core is drawn).
const float HF_LIVE = 1.0;
// The quad kinds (HEAD_Q_* in projectile_manager.gd), in UV.y.
const float Q_LIGHT = 0.0;
const float Q_CORE = 1.0;
// The fragment's modes: a round light, the edge's pixels.
const float M_GLOW = 0.0;
const float M_PIXELS = 2.0;
// How thick it is in its middle, a share of its radius, and the least and the most of that, art pixels.
const float THICK = 0.26;
const float THICK_LEAST = 2.5;
const float THICK_MOST = 11.0;
// The dark edge round it, art pixels.
const float RIM = 1.5;

// What the vertex stage hands a pixel (by mode; see `fragment`).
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
	// The way it flies (`_write_head`) and its exact hit radius.
	vec2 way = vec2(MODEL_MATRIX[1].x, MODEL_MATRIX[0].y);
	float hits = MODEL_MATRIX[0].x;
	float quad = floor(UV.y);
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 2.0 : 0.0, fract(UV.y) > 0.5 ? 2.0 : 0.0);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, 0.0, true);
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
		vec2 px = floor(head * ART_DETAIL);
		vec2 mid_world = (px + 0.5) / ART_DETAIL;
		if (quad == Q_LIGHT) {
			m = M_GLOW;
			// Its light sits on its front's middle.
			vec2 lamp = mid_world + fly * hits * LAMP_AT;
			float reach = 10.0 + 0.6 * hits;
			q_lo = lamp - reach;
			q_hi = lamp + reach;
			a0 = vec4(lamp, 0.0, 6.0);
			a1 = vec4(0.45, 6.0 + 0.2 * hits, 0.2, reach);
			k0 = vec4(L.glow, giant_glare(head));
		} else {
			float half_size = hits + (RIM + 1.0) / ART_DETAIL;
			q_lo = mid_world - half_size;
			q_hi = mid_world + half_size;
			float round_px = hits * ART_DETAIL;
			a0 = vec4(px, round_px, clamp(round_px * THICK, THICK_LEAST, THICK_MOST));
			a1 = vec4(fly, 0.0, 0.0);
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
// No loops, nothing read from the path: a pixel only colours itself from what its quad's vertices worked out.

// How far inside a blade a pixel is, `behind` its front line, where the blade is `thick`: its colour, or none past it.
vec4 blade(float behind, float thick) {
	if (thick <= 0.0 || behind < -RIM || behind > thick + RIM) {
		return vec4(0.0);
	}
	if (behind < 0.0 || behind > thick) {
		return vec4(c3.rgb * 0.35, 1.0);
	}
	float deep = behind / thick;
	return vec4(deep < 0.34 ? c0.rgb : (deep < 0.67 ? c1.rgb : c2.rgb), 1.0);
}

// The edge at `q`, art pixels from its middle, of radius `size` and middle thickness `wide`.
#ifdef CROSSED
// One cut along `along`, `beside` its line: thickest in its middle.
vec4 cut(float along, float beside, float size, float wide) {
	float thick = wide * 0.8 * (1.0 - (along * along) / (size * size));
	return abs(along) < size ? blade(beside + thick * 0.5, thick) : vec4(0.0);
}

vec4 edge_at(vec2 q, float size, float wide) {
	vec4 over = cut(0.5 * q.x + 0.866 * q.y, 0.5 * q.y - 0.866 * q.x, size, wide);
	return over.a > 0.0 ? over : cut(0.5 * q.x - 0.866 * q.y, -0.5 * q.y - 0.866 * q.x, size, wide);
}
#else
vec4 edge_at(vec2 q, float size, float wide) {
	float r = length(q);
	// 1 straight ahead, 0 to either side, where it ends.
	float ahead = q.x / max(r, 0.5);
	if (ahead <= 0.0) {
		return vec4(0.0);
	}
	float thick = wide * ahead;
	vec4 front = blade(size - r, thick);
	// The line that trails it.
	float behind = size - r - wide * 1.9;
	return front.a > 0.0 ? front : (behind >= 0.0 && behind <= 1.5 * ahead && ahead > 0.35 ? vec4(c2.rgb, 1.0) : vec4(0.0));
}
#endif

void fragment() {
	// The art pixel (ART_DETAIL a world unit) and its middle, in world units.
	vec2 A = floor(world * ART_DETAIL);
	vec2 c = (A + 0.5) / ART_DETAIL;
	vec4 colour = vec4(0.0);
	if (mode < M_GLOW + 0.5) {
		// A round light (v0 its middle, the dark it casts and how far; v1 two falloffs).
		float r = length(c - v0.xy);
		float lit = v1.x * falloff(r, v1.y) + v1.z * falloff(r, v1.w);
		colour = glare_stain(c0.rgb * lit * glow_strength, v0.z * falloff(r, v0.w), c0.a);
	} else {
		// v0 its middle art pixel, its radius and its thickness; v1.xy its way. c0 white-hot, c1 light, c2 base, c3 shadow.
		vec2 q = A - v0.xy;
		colour = edge_at(vec2(dot(q, v1.xy), dot(q, vec2(-v1.y, v1.x))), v0.z, v0.w);
	}
	// Only the box's pixels: the rest of the triangle is outside the quad.
	bool inside = all(greaterThanEqual(c, box.xy)) && all(lessThan(c, box.zw));
	COLOR = inside ? colour : vec4(0.0);
	COLOR *= tops_shown();
}
