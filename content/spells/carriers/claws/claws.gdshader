// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// The Claws card's claw marks (content/spells/carriers/claws/: `CarrierCard.look_shader`; the owner,
// 2026-12-17: "Add claw-mark trails"): each rake leaves three thin parallel slashes along its arc,
// one a talon, that fade fast. Drawn as a swing trail is (Feel's swing trails draw every rake of
// this card in one batch with it, a row a rake: `CarrierClaws.read_view`, swing_row.gdshaderinc),
// round the hand from the aim locked at the cast, at the rake's own reach and way.
//
// A slash's pixel shows once the tip has passed it (fading in over FADE_IN, so nothing pops), white-
// hot, cooling through its ramp as it ages and fading out by LINE_LIFE (the Smooth rule: the owner,
// 2026-12-04). The outer slash is its rake's reach; the other two are GAP inside it, each a little
// shorter at both ends (a talon further in trails less of the arc). A slash is a hairline where it
// began, a pixel thicker through its middle while fresh, and comes to a point at its end. Under them,
// a faint glow of the slashes while fresh (an effect's softness). An infused rake is in its
// infusion's ramp, a plain one in its player's.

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
// How far a rake leans past its arc at both ends, in radians (`CarrierClaws.RAKE_LEAN`, 15 degrees):
// its own, not the swings' `swing_lean_past`.
const float RAKE_LEAN = 0.2618;
// Seconds a slash's pixel takes to show once the tip passed it, to fade once it has, and its light.
const float FADE_IN = 0.02;
const float LINE_LIFE = 0.18;
const float LIGHT_LIFE = 0.14;
// The slashes: how far apart (world units, inward from the outer one), how much shorter each inner
// one is at either end (a share of the arc), and how thick (art pixels) through its middle, fresh.
const float GAP = 2.5;
const float SHORTER = 0.08;
const float THICK = 2.0;
// The line runs this far inside the reach, and the square round the hand this far outside it.
const float LINE_IN = 1.5;
const float MARGIN = 6.0;

// The pixel in the world.
varying vec2 world;
varying flat float mode;
// The player's ramp (a plain rake's slashes).
varying flat vec3 p_hi;
varying flat vec3 p_mid;
varying flat vec3 p_lo;

// When the tip passed `a` radians off the aim (in the rake's turning), in seconds since its rake
// began: the sweep's ease undone (`CarrierSwing.swing_ease`).
float passed_at(float a, float lean) {
	float y = clamp((a + lean) / max(2.0 * lean, 0.001), 0.0, 1.0);
	float x = y < 0.5 ? sqrt(y * 0.5) : 1.0 - sqrt((1.0 - y) * 0.5);
	return swing_sweep * x;
}

// `a` radians off the aim of the point `p` round the hand, in the rake's turning.
float angle_of(vec2 p) {
	vec2 v = p - swing_origin;
	float d = atan(v.y, v.x) - atan(swing_dir.y, swing_dir.x);
	d = mod(d + 3.14159265, 6.2831853) - 3.14159265;
	return d * swing_side;
}

void vertex() {
	// Its rake, from its row in the batch (swing_row.gdshaderinc).
	SwingRow S = swing_row(MODEL_MATRIX, INSTANCE_CUSTOM, INSTANCE_ID);
	S.lean = S.half_arc + RAKE_LEAN;
	SWING_SET(S);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, S.seed, true);
	SET_LOOK(L);
	int pi = int(L.player);
	p_hi = P_LIGHT[pi];
	p_mid = P_BASE[pi];
	p_lo = P_SHADOW[pi];
	int slot = int(floor(UV.x));
	float quad = floor(UV.y);
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 1.0 : 0.0, fract(UV.y) > 0.5 ? 1.0 : 0.0);
	// The square round the hand, out past the reach; folded away when there is nothing to draw.
	bool shown = slot == 0 && S.reach > 0.0;
	float h = S.reach + MARGIN;
	vec2 at = mix(S.origin - vec2(h), S.origin + vec2(h), corner);
	VERTEX = shown ? at : vec2(-1.0e6);
	world = VERTEX;
	mode = quad == Q_LINE ? M_LINE : M_LIGHT;
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

// ---- Fragments ----
// Small on purpose (core/README.md, "The shot shaders"): no loops.

// A slash's shade `k` (0 white-hot to 3 shadow): its infusion's ramp, or its player's when plain.
vec3 slash_shade(float k) {
	vec3 own = k < 0.5 ? hot : (k < 1.5 ? hi : (k < 2.5 ? mid : lo));
	vec3 theirs = k < 0.5 ? BONE_LIGHT : (k < 1.5 ? p_hi : (k < 2.5 ? p_mid : p_lo));
	return plain > 0.5 ? theirs : own;
}

void fragment() {
	vec4 colour = vec4(0.0);
	vec2 c = art_centre(world);
	float r = length(c - swing_origin);
	float a = angle_of(c);
	float age = swing_now - passed_at(a, swing_lean);
	float line_r = swing_reach - LINE_IN;
	// Which slash the pixel is nearest (0 the outer), and how far off its middle, in art pixels.
	float k = clamp(floor((line_r - r) / GAP + 0.5), 0.0, 2.0);
	float off = abs(line_r - k * GAP - r) * ART_DETAIL;
	// How far along its slash (0 where it began, 1 its end), each inner one shorter at both ends.
	float along = (a / max(swing_half, 0.001) + 1.0) * 0.5;
	float cut = SHORTER * k;
	float stretch = (along - cut) / max(1.0 - 2.0 * cut, 0.001);
	bool on_slash = stretch >= 0.0 && stretch <= 1.0 && age >= 0.0;
	float u = age / LINE_LIFE;
	if (mode < M_LIGHT + 0.5) {
		if (on_slash && age < LIGHT_LIFE) {
			float f = 1.0 - age / LIGHT_LIFE;
			float lit = 0.35 * f * f * falloff(off, 5.0);
			colour = shed_light(glow * lit * swing_glow * glow_strength, 0.0, glare_at(world));
		}
	} else if (on_slash && u < 1.0) {
		// A hairline where it began, thicker through its middle while fresh, to a point at its end.
		float taper = min(stretch * 3.0, 1.0) * min((1.0 - stretch) * 5.0, 1.0);
		float half_w = 0.5 + 0.5 * (THICK - 1.0) * taper * (1.0 - u);
		if (off < half_w && taper > 0.05) {
			// White-hot where the tip just passed, cooling with age; fading in, then out.
			float shade = u < 0.15 ? 0.0 : (u < 0.4 ? 1.0 : (u < 0.7 ? 2.0 : 3.0));
			float alpha = clamp(age / FADE_IN, 0.0, 1.0) * (1.0 - smoothstep(0.55, 1.0, u));
			colour = vec4(slash_shade(shade) * alpha, alpha);
		}
	}
	COLOR = colour;
	COLOR *= tops_shown();
}
