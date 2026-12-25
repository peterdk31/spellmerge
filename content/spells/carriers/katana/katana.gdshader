// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A swing card's own look (content/spells/carriers/katana/: `CarrierCard.look_shader`; docs/milestones/card-looks.md;
// the owner, 2026-12-18: "its effect should also look more like a katana slash ... The effect should
// look \"fuller\""). A copy of the plain trail (`core/projectiles/shot_swing.gdshaderinc`, the
// fallback) drawing a sword's slash: a solid, filled crescent along the arc the blade sweeps, its
// outer edge the reach (where the blade's point passes), thickest in the middle of the arc and
// tapering to sharp points at both of its ends, so it covers exactly the arc that strikes. It is laid
// down behind the blade as the point passes: white-hot where the point has just been and along its
// outer edge (its leading edge, a bright near-white rim), the card's colour through its body (its
// infusion's ramp, its player's when plain) cooling inward to its inner edge, and the stretch the
// point passed longer ago already thinning and fading, a short tail behind the blade. Each art pixel
// of it lasts SLASH_LIFE after the point passed it, thinning from its inner edge toward its rim and
// fading as it goes (docs/STYLE.md, "Smooth": no jump in its look; its pixels crisp on the art grid),
// over a soft glow round it that fades a little slower (an effect's softness). Its thickness is a
// share of its reach (FULL), so a longer reach (a size card) draws a bigger slash where it strikes
// further. Each swing turns the other way, so its slash does too. An infused slash keeps its
// player's colour along its inner edge, so it reads as whose. Its vertices, quads and rows are the
// plain trail's (Feel's swing trails draw every trail of this card in one batch with it:
// swing_row.gdshaderinc); warmed as a batch before the first room.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/swing_row.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The quad kinds (SWING_Q_* in swing_trails.gd), in UV.y.
const float Q_LIGHT = 0.0;
const float Q_LINE = 1.0;
// The fragment's modes.
const float M_LIGHT = 0.0;
const float M_LINE = 1.0;
// Seconds a pixel of the slash stays after the point passed it, and its glow.
const float SLASH_LIFE = 0.18;
const float LIGHT_LIFE = 0.24;
// How thick the slash is at the middle of its arc, fresh: a share of its reach; and how sharply it
// tapers to its points (the power of its sine across the arc: 1 comes to a true point at each end).
const float FULL = 0.3;
const float TAPER = 1.0;
// Its rim: a share of its thickness, at least an art pixel; and how long (seconds) a pixel stays
// white-hot after the point passed it.
const float RIM = 0.12;
const float HOT_AGE = 0.035;
// The square round the hand this far outside the reach, and a share of the reach more (its glow,
// which grows with its thickness: never cut off by the square).
const float MARGIN = 10.0;
const float MARGIN_GROW = 0.15;


// The pixel in the world.
varying vec2 world;
varying flat float mode;
// The player's ramp (the line's own pixels; the look's ramp is its infusion's).
varying flat vec3 p_hot;
varying flat vec3 p_hi;
varying flat vec3 p_mid;
varying flat vec3 p_lo;

// When the tip passed `a` radians off the aim (in the swing's turning), in seconds since its sweep
// began: the sweep's ease undone.
float passed_at(float a) {
	float y = clamp((a + swing_lean) / max(2.0 * swing_lean, 0.001), 0.0, 1.0);
	float x = y < 0.5 ? sqrt(y * 0.5) : 1.0 - sqrt((1.0 - y) * 0.5);
	return swing_sweep * x;
}

// `a` radians off the aim of the point `p` round the hand, in the swing's turning.
float angle_of(vec2 p) {
	vec2 v = p - swing_origin;
	float d = atan(v.y, v.x) - atan(swing_dir.y, swing_dir.x);
	d = mod(d + 3.14159265, 6.2831853) - 3.14159265;
	return d * swing_side;
}

vec3 ramp4(vec3 h, vec3 l, vec3 m, vec3 s, float u) {
	return u < 0.15 ? h : (u < 0.4 ? l : (u < 0.7 ? m : s));
}

void vertex() {
	// Its swing, from its row in the batch (swing_row.gdshaderinc).
	SwingRow S = swing_row(MODEL_MATRIX, INSTANCE_CUSTOM, INSTANCE_ID);
	SWING_SET(S);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, S.seed, true);
	SET_LOOK(L);
	// The player's ramp, as `look_of` gives a plain shot's (the enemy ramp's for an enemy).
	int pi = int(L.player);
	p_hot = BONE_LIGHT;
	p_hi = P_LIGHT[pi];
	p_mid = P_BASE[pi];
	p_lo = P_SHADOW[pi];
	int slot = int(floor(UV.x));
	float quad = floor(UV.y);
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 1.0 : 0.0, fract(UV.y) > 0.5 ? 1.0 : 0.0);
	// The square round the hand, out past the reach.
	bool shown = slot == 0 && S.reach > 0.0;
	float h = S.reach * (1.0 + MARGIN_GROW) + MARGIN;
	vec2 at = mix(S.origin - vec2(h), S.origin + vec2(h), corner);
	// Folded away when there is nothing to draw.
	VERTEX = shown ? at : vec2(-1.0e6);
	world = VERTEX;
	mode = quad == Q_LINE ? M_LINE : M_LIGHT;
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

// ---- Fragments ----
// Small on purpose (core/README.md, "The shot shaders"): no loops.

// The slash's shade `k` (0 white-hot to 3 shadow): its infusion's ramp, or its player's when plain.
vec3 slash_shade(float k) {
	vec3 own = ramp4(hot, hi, mid, lo, k / 3.0 * 0.99);
	vec3 theirs = ramp4(p_hot, p_hi, p_mid, p_lo, k / 3.0 * 0.99);
	return plain > 0.5 ? theirs : own;
}

// Rounded to whole art pixels (ART_DETAIL a world unit).
float art_round(float x) {
	return floor(x * ART_DETAIL + 0.5) / ART_DETAIL;
}

void fragment() {
	vec4 colour = vec4(0.0);
	vec2 c = art_centre(world);
	float r = length(c - swing_origin);
	float a = angle_of(c);
	float age = swing_now - passed_at(a);
	bool on_arc = abs(a) <= swing_half;
	// Across its arc (0 where the swing began, 1 where it ends): thickest in the middle, to a point at
	// both ends.
	float along = clamp((a / max(swing_half, 0.001) + 1.0) * 0.5, 0.0, 1.0);
	float body = pow(max(sin(along * 3.14159265), 0.0), TAPER);
	float thick = FULL * swing_reach * body;
	float u = age / SLASH_LIFE;
	// Pixels in from its outer edge (the reach), in world units.
	float d = swing_reach - r;
	if (mode < M_LIGHT + 0.5) {
		if (on_arc && age >= 0.0 && age < LIGHT_LIFE) {
			// A soft glow round the slash and through it, fading fast.
			float k = 1.0 - age / LIGHT_LIFE;
			float off = d < 0.0 ? -d : max(d - thick, 0.0);
			float lit = 0.55 * k * k * falloff(off, 4.0 + thick * 0.4) * (0.4 + 0.6 * body);
			colour = shed_light(glow * lit * swing_glow * glow_strength, 0.0, glare_at(world));
		}
	} else if (on_arc && age >= 0.0 && u < 1.0) {
		// Thinning from its inner edge toward its rim as it ages, and fading out (an effect's fade:
		// whole art pixels throughout).
		float now_thick = art_round(thick * (1.0 - u * u));
		float rim = max(art_round(now_thick * RIM), 1.0 / ART_DETAIL);
		float fade = 1.0 - smoothstep(0.35, 1.0, u);
		if (d >= 0.0 && d < now_thick) {
			float f = d / max(now_thick, 0.001);
			// Its rim white-hot; then the card's colour cooling inward: light, base, shadow at its
			// inner edge; a step brighter where the point has just been.
			float k = d < rim ? 0.0 : (f < 0.4 ? 1.0 : (f < 0.8 ? 2.0 : 3.0));
			k = age < HOT_AGE ? max(k - 1.0, 0.0) : k;
			vec3 rgb = slash_shade(k);
			// An infused slash keeps its player's colour along its inner edge.
			rgb = plain < 0.5 && d >= now_thick - 1.0 / ART_DETAIL && d >= rim ? p_mid : rgb;
			colour = vec4(rgb, 1.0) * fade;
		}
	}
	COLOR = colour;
	COLOR *= tops_shown();
}
