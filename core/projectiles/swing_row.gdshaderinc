// SPDX-License-Identifier: GPL-3.0-or-later
// A swing trail's row, as every trail shader reads it (the plain trail, `shot_swing.gdshaderinc`,
// and a card's own look, `CarrierCard.look_shader`: the Swing's, the Scythe's). Feel draws every
// trail of one shader in one batch (`gameplay/feel/swing_trails.gd`, a MultiMesh a shader), so a
// trail's swing is its instance's, never its material's uniforms. Included after the shot looks'
// includes (`shot_palette`, `shot_look`); the including file has `shader_type` and `render_mode`
// (world_vertex_coords: its vertices are placed in the world).
//
// A row (`SwingTrails._write_row`):
//   its transform    origin: the hand it turns round; x: the aim locked at the cast, as long as its
//                    reach; y: data, (its half arc in radians times its way, 1 clockwise on screen
//                    and -1 back; its sweep's seconds)
//   COLOR            its look, as a shot's instance colour (`ProjectileManager.look_color`: its
//                    caster's ramp and its look bits; `look_from_color`)
//   INSTANCE_CUSTOM  rgb its core colour (its infusion's); a the seconds since its sweep began
//                    (Feel's clock: small, so a half float holds it)
// Its seed is its row's (a trail keeps its row while it shows), as the other batches' are.
//
// vertex() reads it once (`swing_row`) and hands it to the fragments with SWING_SET; both read it
// by the names below (swing_origin, swing_reach, ...), the uniforms' names before the batch.

// How far the staff leans back past its arc before a sweep and swings on past it, in radians
// (`SpellLimits.SWING_LEAN`, set by Feel once for every trail).
uniform float swing_lean_past = 0.3927;
// How strongly every trail glows (Feel's preset).
uniform float swing_glow = 1.0;

struct SwingRow {
	vec2 origin;
	vec2 dir;
	float side;
	float half_arc;
	float lean;
	float reach;
	float now;
	float sweep;
	float seed;
};

// The row's swing.
varying flat vec4 swing_where;
varying flat vec4 swing_arc;
varying flat vec3 swing_times;

#define swing_origin swing_where.xy
#define swing_dir swing_where.zw
#define swing_side swing_arc.x
#define swing_half swing_arc.y
#define swing_lean swing_arc.z
#define swing_reach swing_arc.w
#define swing_now swing_times.x
#define swing_sweep swing_times.y
#define swing_seed swing_times.z
#define SWING_SET(S) swing_where = vec4(S.origin, S.dir); swing_arc = vec4(S.side, S.half_arc, S.lean, S.reach); swing_times = vec3(S.now, S.sweep, S.seed)

// The swing of the row with the transform `model`, the custom data `custom` and the id `id`.
SwingRow swing_row(mat4 model, vec4 custom, int id) {
	SwingRow S;
	S.origin = model[3].xy;
	S.reach = length(model[0].xy);
	S.dir = S.reach > 0.0 ? model[0].xy / S.reach : vec2(1.0, 0.0);
	S.side = model[1].x < 0.0 ? -1.0 : 1.0;
	S.half_arc = abs(model[1].x);
	S.lean = S.half_arc + swing_lean_past;
	S.sweep = max(model[1].y, 0.001);
	S.now = custom.a;
	S.seed = float(id % 61) * 1.618;
	return S;
}
