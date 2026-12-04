// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A black hole, drawn as magic (content/spells/carriers/black_hole/: its card's own shot shader,
// `CarrierCard.look_shader`; docs/milestones/black-hole-carrier.md, "How it looks and sounds"; the
// owner, 2026-12-03: "Black Hole, drawn as magic"; "So it starts as a rotating point sucking in motes
// in a spiral and then it grows and flies forward"). A rift torn in the spell's own light, not a star:
// - a core of Outline (the darkest colour, nothing else on the floor is that dark and round), a one-art-
//   pixel inner edge in its first infusion's shadow shade (Void's with none), a one-art-pixel rim in the
//   caster's light shade, lit from the top-left (its lower right a shade down, a two-pixel white-hot
//   glint on its upper left), and three short arcs in the caster's base shade (its second infusion's, with two or more) swirling in (a portal
//   mouth's language, turned inward), their tips a shade lighter where they meet the rim. An enemy's is
//   ringed in its ramp's base (Blight) just outside the rim.
// - **Its birth** (its card's `look_open`, the carrier's `birth_time`): a tiny point, a few pixels of
//   Outline with its rim turning, two lit quarters chasing round it; then it opens in 3 frames, its
//   inner edge, its arcs (longer a frame) and its glint coming in.
// - **Its swirl:** the arcs turn a third of a round in an 8-frame loop (they are three: the loop ends
//   where it began), and a white-hot pixel runs in along each, from its tip to the rim.
// - **Its implosion** (its card's `look_fade`, the last seconds of its life: the carrier's last suck
//   and its freeze, SpellLimits.HOLE_SUCK and HOLE_FREEZE): it shrinks to a point in 3 frames over the
//   suck, its arcs drawn tight round it, and holds the point through the freeze (HOLD); its burst is
//   its end cue's (`black_hole_collapse`: the white ring, the shake, the motes thrown). Its crush ring
//   (stages 8 to 10) is drawn by no stage now.
// Its cards' particles (their looks') are born round it past its arcs once it is open.
// Every stage is whole frames and whole art pixels (docs/STYLE.md, "Smooth"): no fades, no blur. Its size is
// its shot's (it opens as a point a quarter of its size and grows), so every stage scales with it.
// The floor round it drawn in toward it (the lens) is Feel's light apply's warp list, and the motes
// spiralling in are Feel's (gameplay/feel/hole_looks.gd); with the Effects row low this art is drawn
// alone. Blending is premultiplied: its pixels are opaque.
//
// It knows its time since it was placed, and its life left, from its still clock (`still_since`,
// `still_left`: the code beside its kind, `ProjectileManager.still_code`). Its quad is drawn at its
// exact size (its card is a hole: `ProjectileManager.exact_size`, its hit size as drawn its radius,
// whatever it is), so it grows by every pixel; its side is read from the instance's transform
// (`_write_quad`). It turns with its shot; the drawing stays upright (its glint top-left). Feel draws
// the same rows again for a hole that ended early, its clock run on through its collapse
// (gameplay/feel/hole_looks.gd).

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/shot_particle.gdshaderinc"

// The spark pool's share (set by the projectile manager, 1.0 is everything): the fraction of
// every shot's particles drawn this frame.
uniform float particle_share = 1.0;

// The frames a second its stages step at: its opening, its swirl loop and its turning point.
const float FPS = 12.0;
// The frames of its swirl loop, of its opening, and of its collapse and crush ring together.
const float LOOP = 8.0;
const float OPEN_FRAMES = 3.0;
const float END_FRAMES = 6.0;
// The share of its `look_fade` it holds as a point (its freeze: SpellLimits.HOLE_FREEZE over
// HOLE_SUCK plus HOLE_FREEZE; gameplay/feel/hole_looks.gd's HOLD_SHARE, which a test checks).
const float HOLD = 0.15 / 0.65;
// How far the arcs reach out past the rim (a share of its size), and how far they twist round
// (radians from their tip to the rim).
const float ARC_REACH = 0.9;
const float ARC_TWIST = 1.1;
// Void's shadow shade (SHADES' Void row): the inner edge with no infusion.
const vec3 VOID_SHADOW = vec3(0.290, 0.078, 0.314);
// Its card's `look_clock` (set by the projectile manager, `set_body_shape`): x the seconds of its birth
// (`look_open`), y the seconds of its end it collapses over (`look_fade`).
uniform vec2 look_clock = vec2(0.4, 0.65);

// Worked out once a hole (vertex): its stage (0 born, 1 to 3 opening, 4 swirling, 5 to 7 collapsing,
// 8 to 10 its crush ring), its swirl frame (0 to 7), whether it is an enemy's, its frame's seed.
varying flat vec4 phase;
// The quad's +x on the screen (it turns with a drifting hole; the drawing stays upright).
varying flat vec2 axis;
// Its quad's side in world pixels (its exact size: the instance's transform).
varying flat float side;
// Its palette (`palette_floats`): the materials of its infusions, -1 past them.
varying flat vec4 pal;

void vertex() {
	float code = coded_code(INSTANCE_CUSTOM.a);
	Look L = look_from_color(COLOR, INSTANCE_CUSTOM.rgb, float(INSTANCE_ID % 61) * 1.618, true);
	SET_LOOK(L);
	float since = still_since(code);
	float left = still_left(code);
	float birth = max(look_clock.x, 0.0);
	float stage = 4.0;
	if (since < birth) {
		stage = 0.0;
	} else {
		stage = min(floor((since - birth) * FPS) + 1.0, 4.0);
	}
	float fade = max(look_clock.y, 0.001);
	if (left < fade) {
		stage = 5.0 + min(floor((fade - left) / (fade * (1.0 - HOLD)) * (OPEN_FRAMES - 1.0)), OPEN_FRAMES - 1.0);
	}
	float swirl = mod(floor(sim_time * FPS + L.seed * LOOP), LOOP);
	phase = vec4(stage, swirl, L.player == ENEMY_PLAYER ? 1.0 : 0.0, L.seed);
	pal = palette_floats(L.core, L.bits);
	side = length(MODEL_MATRIX[0].xy);
	axis = side > 0.0001 ? MODEL_MATRIX[0].xy / side : vec2(1.0, 0.0);
}

// The angle from `a` to `b` round the circle, -PI to PI.
float turn_between(float a, float b) {
	return mod(b - a + PI, TAU) - PI;
}

vec4 hole_look(vec2 uv) {
	vec2 size = vec2(side * ART_DETAIL);
	vec2 local = uv * size - size * 0.5;
	// The art pixel, upright on the screen, its centre at 0.
	vec2 p = floor(vec2(axis.x * local.x - axis.y * local.y, axis.y * local.x + axis.x * local.y));
	vec2 c = p + 0.5;
	float d = length(c);
	float ang = atan(c.y, c.x);
	float stage = phase.x;
	// Its size as drawn: its hit size (STILL_HIT of the quad), in whole art pixels, at least a point.
	float full = max(floor(size.x * STILL_HIT + 0.5), 3.0);
	float r = full;
	bool born = stage < 0.5;
	float opening = born ? 0.0 : min(stage, OPEN_FRAMES);
	float collapse = clamp(stage - 4.0, 0.0, OPEN_FRAMES);
	bool crushed = stage > 7.5;
	if (collapse > 0.0) {
		// Shrinking to a point: two thirds, a third, then the point (3 art pixels).
		r = max(floor(mix(full, 3.0, collapse / OPEN_FRAMES) + 0.5), 3.0);
	}
	if (born) {
		r = min(full, max(3.0, floor(full * 0.6 + 0.5)));
	}
	vec3 inner = palette_count(pal) < 0.5 ? VOID_SHADOW : palette_turn(pal, 0, 0, lo);
	vec3 rim = hi;
	vec3 arc = palette_turn(pal, 1, 1, mid);
	float spin = phase.y / LOOP * TAU / 3.0;
	vec4 colour = vec4(0.0);
	if (crushed) {
		// The crush ring: out from the point in 3 frames, 3, 2 then 1 art pixels thick, broken into 6 at the last.
		float k = stage - 7.0;
		float ring = floor(full * (0.5 + 0.55 * k) + 0.5);
		float thick = 4.0 - k;
		bool whole = k < 2.5 || fract((ang + spin) / TAU * 6.0) < 0.6;
		if (whole && d >= ring - thick && d < ring) {
			colour = vec4(d < ring - 1.0 ? rim : hot, 1.0);
		}
		// The point it left, gone by the last frame.
		if (k < 2.5 && d < 1.5) {
			colour = vec4(OUTLINE, 1.0);
		}
		return colour;
	}
	// The arcs: three, swirling in to the rim, longer a frame as it opens, drawn tight as it collapses.
	if (!born && d >= r) {
		float reach = r * ARC_REACH * (collapse > 0.0 ? 1.0 - collapse / OPEN_FRAMES : opening / OPEN_FRAMES);
		float out_by = d - r;
		if (out_by < reach) {
			float along = out_by / max(r * ARC_REACH, 1.0);
			// Each arc four pixels thick at the rim, thinning to one at its tip.
			float half_width = (2.0 - 1.4 * along) / d;
			for (int k = 0; k < 3; k++) {
				float centre = spin + float(k) * TAU / 3.0 + along * ARC_TWIST;
				if (abs(turn_between(ang, centre)) < half_width) {
					// A white-hot pixel runs in along it, from its tip to the rim, once a loop.
					float runner = (1.0 - phase.y / LOOP) * r * ARC_REACH;
					bool run = opening > 2.5 && collapse < 0.5 && abs(out_by - runner) < 0.75;
					colour = vec4(run ? hot : (out_by < 1.5 ? rim : arc), 1.0);
				}
			}
		}
	}
	// What its cards give off (their looks' particles), born round it past its arcs, once it is open.
	if (opening > 2.5 && collapse < 0.5 && emit_count() > 0.5) {
		// The same rule as `particles_of` in projectile_manager.gd; keep the two equal.
		float asked = min(4.0 + 2.0 * emit_count(), float(MAX_PARTICLES));
		// Each shot rounds its share by its own seed, so the pool's total stays near the share.
		int count = int(floor(asked * particle_share + fract(seed)));
		for (int k = 0; k < MAX_PARTICLES; k++) {
			if (k >= count) {
				break;
			}
			float i = float(k);
			float t = sim_time * (1.5 + 1.0 * hash(i, 0.0, 3.0)) + hash(i, 0.0, 4.0);
			float cyc = floor(t);
			float look = emitter(int(min(floor(hash(i, cyc, 7.0) * emit_count()), emit_count() - 1.0)));
			float at_ang = hash(i, cyc, 8.0) * TAU;
			vec4 q = particle(look, vec2(cos(at_ang), sin(at_ang)) * r * (1.0 + ARC_REACH) / ART_DETAIL, fract(t), i, cyc, floor(p / ART_DETAIL), zoom);
			if (q.a > 0.0 && colour.a == 0.0) {
				colour = q;
			}
		}
	}
	// The enemy's ring of Blight, just outside the rim.
	if (phase.z > 0.5 && !born && d >= r && d < r + 1.0) {
		colour = vec4(mid, 1.0);
	}
	if (d < r) {
		// The rim, lit from the top-left: its lower right a shade down.
		bool lower_right = c.x + c.y > 0.0;
		colour = vec4(lower_right ? arc : rim, 1.0);
		if (born) {
			// Turning: two lit quarters chase round it, the rest of it dark.
			float q = fract((ang - spin * 3.0) / TAU * 2.0);
			colour = vec4(q < 0.5 ? rim : lo, 1.0);
		}
		if (d < r - 1.0) {
			colour = vec4(born || r < 4.0 ? OUTLINE : inner, 1.0);
		}
		if (d < r - 2.0) {
			colour = vec4(OUTLINE, 1.0);
		}
		// The glint: two white-hot pixels on its upper left, inside the rim, once it has opened.
		if (opening > 1.5 && collapse < 1.5 && r >= 6.0) {
			vec2 g = floor(vec2(-0.62, -0.62) * (r - 2.5));
			if (p == g || p == g + vec2(1.0, 0.0)) {
				colour = vec4(hot, 1.0);
			}
		}
	}
	return colour;
}

void fragment() {
	COLOR = hole_look(UV);
}
