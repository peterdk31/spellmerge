// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A swing that is two blades shutting (`StaffBase.snips`, the Shears): two bright edges run together from the two
// sides of the wedge it strikes, thin green-white air left behind them, and meet on its aim in one hard line with a
// spark at its point, which thins and goes. It covers the wedge that strikes and nothing else. Its row, its quads and its
// batch are any swing trail's (swing_row.gdshaderinc); it is steel, so no player's or enemy's colour is in it.

#include "res://core/projectiles/shot_palette.gdshaderinc"
#include "res://core/projectiles/shot_look.gdshaderinc"
#include "res://core/projectiles/swing_row.gdshaderinc"
#include "res://core/projectiles/prop_tops.gdshaderinc"

const float Q_LINE = 1.0;
// Seconds the blades take to shut, the air behind an edge stays, and the line they meet in stays.
const float SHUTS = 0.07;
const float AIR_LIFE = 0.1;
const float LINE_LIFE = 0.26;
// Where the edges start (a share of the reach), how thick an edge is at its root and the line as they meet (px).
const float ROOT = 0.16;
const float EDGE = 4.5;
const float LINE = 5.0;
// The spark at the point: how long its arms are (px).
const float SPARK = 20.0;
const float MARGIN = 26.0;
const vec3 WHITE = vec3(0.957, 0.945, 0.918);
const vec3 STEEL = vec3(0.71, 0.82, 0.8);
const vec3 GREEN = vec3(0.56, 0.72, 0.5);

varying vec2 world;

void vertex() {
	SwingRow S = swing_row(MODEL_MATRIX, INSTANCE_CUSTOM, INSTANCE_ID);
	SWING_SET(S);
	int slot = int(floor(UV.x));
	vec2 corner = vec2(fract(UV.x) > 0.5 ? 1.0 : 0.0, fract(UV.y) > 0.5 ? 1.0 : 0.0);
	bool shown = slot == 0 && floor(UV.y) == Q_LINE && S.reach > 0.0 && S.now < SHUTS + LINE_LIFE;
	float h = S.reach + MARGIN;
	VERTEX = shown ? mix(S.origin - vec2(h), S.origin + vec2(h), corner) : vec2(-1.0e6);
	world = VERTEX;
	TOPS_PLACE(VERTEX, MODEL_MATRIX[3].y);
}

void fragment() {
	vec4 colour = vec4(0.0);
	vec2 v = art_centre(world) - swing_origin;
	float r = length(v);
	// Off its aim, whichever side: the two blades are one picture mirrored.
	float a = abs(atan(dot(v, vec2(-swing_dir.y, swing_dir.x)), dot(v, swing_dir)));
	float out_by = r / swing_reach;
	float shut = clamp(swing_now / SHUTS, 0.0, 1.0);
	float edge = swing_half * (1.0 - shut * shut);
	float after = swing_now - SHUTS;
	bool in_reach = out_by > ROOT && out_by < 1.0;
	// An edge is thickest near its root and comes to a point at the reach.
	float taper = 1.0 - smoothstep(0.35, 1.0, out_by);
	if (in_reach && after < 0.0) {
		float off = (a - edge) * r;
		float thick = EDGE * (0.35 + 0.65 * taper);
		if (abs(off) < thick * 0.5) {
			colour = vec4(off < 0.0 ? WHITE : STEEL, 1.0);
		}
	}
	if (in_reach && colour.a == 0.0 && a > edge && a < swing_half) {
		// The air an edge left: since it passed here.
		float passed = SHUTS * sqrt(1.0 - a / swing_half);
		float left = 1.0 - clamp((swing_now - passed) / AIR_LIFE, 0.0, 1.0);
		colour = vec4(mix(GREEN, STEEL, left), 1.0) * 0.5 * left * left * smoothstep(ROOT, 0.6, out_by);
	}
	if (after >= 0.0 && after < LINE_LIFE) {
		float gone = after / LINE_LIFE;
		float along = dot(v, swing_dir);
		float side = abs(dot(v, vec2(-swing_dir.y, swing_dir.x)));
		// It thins from its root out to its point.
		float from = mix(ROOT, 0.85, gone * gone) * swing_reach;
		float thick = LINE * (1.0 - gone * gone);
		if (along > from && along < swing_reach && side < thick * 0.5) {
			colour = vec4(side < thick * 0.25 ? WHITE : mix(STEEL, GREEN, gone), 1.0) * (1.0 - smoothstep(0.6, 1.0, gone));
		}
		vec2 p = abs(vec2(along - swing_reach, side));
		float arm = SPARK * (1.0 - gone) * (1.0 - gone);
		if (p.x + p.y * 6.0 < arm || p.y + p.x * 6.0 < arm * 0.7) {
			colour = vec4(WHITE, 1.0);
		}
	}
	COLOR = colour;
	COLOR *= tops_shown();
}
