// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;

// A black hole, drawn as magic (content/spells/carriers/black_hole/: its card's own shot shader,
// `CarrierCard.look_shader`; docs/milestones/black-hole-carrier.md, "How it looks and sounds"; the
// owner, 2026-12-03: "Black Hole, drawn as magic"; "So it starts as a rotating point sucking in motes
// in a spiral and then it grows and flies forward"). A rift torn in the spell's own light, not a star:
// - a core of Outline (the darkest colour, nothing else on the floor is that dark and round), a one-art-
//   pixel inner edge in its first infusion's shadow shade (Void's with none), a one-art-pixel rim in the
//   caster's light shade, lit from the top-left (its lower right a shade down: the caster's base shade,
//   its second infusion's with two or more; a two-pixel white-hot glint on its upper left). An enemy's
//   is ringed in its ramp's base (Blight) just outside the rim. Its rotating arms are not drawn here:
//   they are motes thrown from spots turning round it, falling in (the owner, 2026-12-04;
//   gameplay/feel/hole_arms.gd).
// - **Its birth** (its card's `look_open`, the carrier's `birth_time`): a tiny point, a few pixels of
//   Outline with its rim turning, two lit quarters chasing round it (an 8-frame loop); then it opens
//   over OPEN_TIME, growing smoothly, eased out (`ease_open`), its inner edge and its glint coming in.
// - **Its implosion** (its card's `look_fade`, the last seconds of its life: the carrier's last suck
//   and its freeze, SpellLimits.HOLE_SUCK and HOLE_FREEZE): it shrinks smoothly to a point over the
//   suck, eased in (`ease_implode`: slow, then all at once), and holds the point through the freeze
//   (HOLD); its burst is its end cue's (`black_hole_collapse`: the white ring, the shake, the motes thrown).
// Its cards' particles (their looks') are born round it, out among its arms, once it is open.
// Its size changes smoothly, a little every frame, never in steps (the owner, 2026-12-04: "The collapse
// of the black hole should happen more smoothly"); its pixels are the art's, crisp, no blur; a detail that comes or goes (the turning rim, the inner edge, the glint, an enemy's ring) fades. Its size is
// its shot's (it opens as a point a quarter of its size and grows), so all of it scales with it.
// The floor round it drawn in toward it (the lens) is Feel's light apply's warp list, and its arms of
// motes are Feel's (gameplay/feel/hole_looks.gd): no lens with the Effects row low, no arms with
// particles off. Blending is premultiplied: its pixels are opaque.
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
#include "res://core/projectiles/prop_tops.gdshaderinc"

// The spark pool's share (set by the projectile manager, 1.0 is everything): the fraction of
// every shot's particles drawn this frame.
uniform float particle_share = 1.0;

// The frames a second of its turning loop (its turning point), and the frames of that loop.
const float FPS = 12.0;
const float LOOP = 8.0;
// The seconds it opens over after its birth (gameplay/feel/hole_looks.gd's OPEN_TIME, which a test checks).
const float OPEN_TIME = 0.25;
// The share of its `look_fade` it holds as a point (its freeze: SpellLimits.HOLE_FREEZE over
// HOLE_SUCK plus HOLE_FREEZE; gameplay/feel/hole_looks.gd's HOLD_SHARE, which a test checks).
const float HOLD = 0.15 / 0.65;
// How far out past the rim its cards' particles are born (a share of its size).
const float PARTICLE_REACH = 0.9;
// Void's shadow shade (SHADES' Void row): the inner edge with no infusion.
const vec3 VOID_SHADOW = vec3(0.290, 0.078, 0.314);
// Its card's `look_clock` (set by the projectile manager, `set_body_shape`): x the seconds of its birth
// (`look_open`), y the seconds of its end it collapses over (`look_fade`).
uniform vec2 look_clock = vec2(0.4, 0.65);

// Worked out once a hole (vertex): how far it has opened (0 to 1 eased; -1 while it is born), its
// turning frame (0 to 7), whether it is an enemy's, its frame's seed.
varying flat vec4 phase;
// How far it has imploded (0 to 1 eased; 1 its point, held through its freeze).
varying flat float imploded;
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
	// As gameplay/feel/hole_looks.gd's `state_of`, `ease_open` and `ease_implode`; keep them equal.
	float birth = max(look_clock.x, 0.0);
	float opened = -1.0;
	if (since >= birth) {
		float open_left = 1.0 - clamp((since - birth) / OPEN_TIME, 0.0, 1.0);
		opened = 1.0 - open_left * open_left * open_left;
	}
	float fade = max(look_clock.y, 0.001);
	float shrink = left < fade ? clamp((fade - left) / (fade * (1.0 - HOLD)), 0.0, 1.0) : 0.0;
	imploded = shrink * shrink;
	float swirl = mod(floor(sim_time * FPS + L.seed * LOOP), LOOP);
	phase = vec4(opened, swirl, L.player == ENEMY_PLAYER ? 1.0 : 0.0, L.seed);
	pal = palette_floats(L.core, L.bits);
	side = length(MODEL_MATRIX[0].xy);
	axis = side > 0.0001 ? MODEL_MATRIX[0].xy / side : vec2(1.0, 0.0);
	TOPS_PLACE((MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy, MODEL_MATRIX[3].y);
}

vec4 hole_look(vec2 uv) {
	vec2 size = vec2(side * ART_DETAIL);
	vec2 local = uv * size - size * 0.5;
	// The art pixel, upright on the screen, its centre at 0.
	vec2 p = floor(vec2(axis.x * local.x - axis.y * local.y, axis.y * local.x + axis.x * local.y));
	vec2 c = p + 0.5;
	float d = length(c);
	float ang = atan(c.y, c.x);
	// Its size as drawn: its hit size (STILL_HIT of the quad) in art pixels, at least a point (3); born
	// at 0.6 of it, growing to it as it opens, shrinking to its point as it implodes: any part of a
	// pixel, so it changes a little every frame (as hole_looks.gd's `core_of`).
	float full = max(size.x * STILL_HIT, 3.0);
	bool born = phase.x < 0.0;
	float opening = max(phase.x, 0.0);
	float collapse = imploded;
	float small = min(full, max(3.0, full * 0.6));
	float grown = born ? small : mix(small, full, opening);
	float r = mix(grown, min(grown, 3.0), collapse);
	vec3 inner = palette_count(pal) < 0.5 ? VOID_SHADOW : palette_turn(pal, 0, 0, lo);
	vec3 rim = hi;
	vec3 shade = palette_turn(pal, 1, 1, mid);
	float spin = phase.y / LOOP * TAU / 3.0;
	vec4 colour = vec4(0.0);
	// What its cards give off (their looks' particles), born round it among its arms, once it is open.
	if (opening > 0.99 && collapse <= 0.0 && emit_count() > 0.5) {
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
			vec4 q = particle(look, vec2(cos(at_ang), sin(at_ang)) * r * (1.0 + PARTICLE_REACH) / ART_DETAIL, fract(t), i, cyc, floor(p / ART_DETAIL), zoom);
			if (q.a > 0.0 && colour.a == 0.0) {
				colour = q;
			}
		}
	}
	// The enemy's ring of Blight, just outside the rim.
	if (phase.z > 0.5 && !born && d >= r && d < r + 1.0) {
		// Fading in with its lit rim (premultiplied: its colour times how much of it shows).
		float shown = clamp(opening * 3.0, 0.0, 1.0);
		colour = vec4(mid * shown, shown);
	}
	if (d < r) {
		// The rim, lit from the top-left: its lower right a shade down. Born, it turns: two lit quarters
		// chase round it, the rest of it dark; the turning fades into the lit rim over the first third of
		// its opening (never a change of look in one frame).
		bool lower_right = c.x + c.y > 0.0;
		float q = fract((ang - spin * 3.0) / TAU * 2.0);
		vec3 turning = q < 0.5 ? rim : lo;
		float lit = born ? 0.0 : clamp(opening * 3.0, 0.0, 1.0);
		colour = vec4(mix(turning, lower_right ? shade : rim, lit), 1.0);
		if (d < r - 1.0) {
			// Its inner edge comes in over the first half of its opening, and goes as it nears its point.
			float edge = born ? 0.0 : clamp(opening * 2.0, 0.0, 1.0) * clamp(r - 3.0, 0.0, 1.0);
			colour = vec4(mix(OUTLINE, inner, edge), 1.0);
		}
		if (d < r - 2.0) {
			colour = vec4(OUTLINE, 1.0);
		}
		// The glint: two white-hot pixels on its upper left, inside the rim, fading in over the second
		// half of its opening and out as it starts to implode (or grows too small to hold it).
		float glint = clamp(opening * 2.0 - 1.0, 0.0, 1.0) * (1.0 - clamp(collapse * 2.5, 0.0, 1.0)) * clamp((r - 5.0) * 0.5, 0.0, 1.0);
		if (glint > 0.0) {
			vec2 g = floor(vec2(-0.62, -0.62) * (r - 2.5));
			if (p == g || p == g + vec2(1.0, 0.0)) {
				colour = vec4(mix(colour.rgb, hot, glint), 1.0);
			}
		}
	}
	return colour;
}

void fragment() {
	COLOR = hole_look(UV);
	COLOR *= tops_shown();
}
