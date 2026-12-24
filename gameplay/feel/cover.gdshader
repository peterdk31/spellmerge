// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: the batch sits untransformed at the world's corner, so each tuft's quad is
// placed by its row alone.
render_mode blend_mix, world_vertex_coords;

// Ground cover (gameplay/feel/cover.gd; docs/milestones/ground-cover.md, rule 6): one batch a cover
// kind, one row a tuft, its frame a cell of the kind's sheet (`CoverKind.sheet`, frames side by side
// of `frame_size` along its top, the sheet `sheet_size`), the rows in drawing order (cover.gd). A
// tuft stands on its foot and sways in a slow wind from it: its tip moves by whole pixels (docs/STYLE.md: pixels are hard), its foot never. The wind rolls across the room as a wave,
// two slow sines so it never beats in step; its time is Feel's clock (`cover_view_time`), a look's.
//
// An animated state (CoverState.animation_frames; docs/STYLE.md, "Smooth") steps each tuft through
// its frames, side by side in the sheet from its first, from when its cell began to show the state
// (`cell_times`' green, Feel's clock) at its fps: once, holding the last, or looping from the
// tuft's own place in the loop (its sway's start, a byte). Cover.frame_at mirrors it.
//
// Bodies bend it and trample it (GC4, look only: decision 4). Each frame Feel hands over the bodies
// nearest the camera (`bodies`, at most Cover.BODIES, `body_count` of them): a tuft within
// `bend_reach` of one leans its tip away from it and is pressed lower, the nearer the more. Feel's
// view grid of when each cell was last walked through (`cell_times`' red, Feel's clock)
// flattens a cell's tufts while bodies walk it and for `trample_hold` seconds after, then lets them
// spring back over `trample_spring`: a tuft drawing a trampled frame (COLOR.r) swaps to it while
// more than half flat, one with none is pressed down by whole pixels. How far a tuft bends (its
// state's `bend`) scales both; a state that does not bend is never trampled.
//
// The world takes notice (docs/milestones/atmosphere.md, E): a tuft leans with the air the shots
// drag past it (`stir_wake`, at most STIR_SHOT_PIXELS at its tip) and is pushed out by a blast's
// wave and sways back (`stir_blasts_at`, at most STIR_BLAST_PIXELS), on top of the wind and the
// bodies' bend, as far as its state bends; both ease on Feel's clock (gameplay/feel/stirs.gd), and
// the tip still moves by whole pixels.
//
// An open flower on a seat's aim line glows and leans along it (docs/milestones/castle-gardens.md, "How you
// see it before you cast"; gameplay/feel/bed_aim.gd): the nearer the line the more, as strongly as the line
// shows, over AIM_TURN seconds as the flower opens or closes. Only the batches of beds are handed lines.
//
// A row (Cover.STRIDE floats):
//   MODEL_MATRIX[0].x   1, or -1 for a tuft drawn mirrored
//   MODEL_MATRIX[3].xy  its foot, in world pixels
//   COLOR.r             its trampled frame + 1, / 255; 0 for none (pressed flat instead)
//   COLOR.g             how many frames it plays, / 255 (1: a still frame)
//   COLOR.b             its frames a second (1-127), + 128 when it loops, / 255
//   COLOR.a             0 not drawn (a state that draws no frame: folded away); else 1, or by whether
//                       its state lends an element (CoverBeds.code): 0.9, 0.8 began to, 0.7 ceased to
//   INSTANCE_CUSTOM     its frame / 255, its sway in pixels at its tip / SWAY_CODE, how far it bends
//                       (0-1), where in the sway it starts (0-1)
// The colour and custom data are between 0 and 1 and need no more than bytes. The colour is data
// only: the fragment draws the sheet's own colours.

uniform vec2 frame_size = vec2(16.0, 16.0);
uniform vec2 sheet_size = vec2(16.0, 16.0);
// The sheet's art pixels a world pixel (ArtDetail, core/display/art_detail.gd: 2 for a sheet drawn
// at 2x detail): its frame is frame_size / art_detail world pixels, its UVs in its own pixels.
uniform float art_detail = 1.0;
// Feel's clock, one global uniform for every view (gameplay/feel/cover_clock.gd).
global uniform float cover_view_time;
// The bodies bending it (Cover.BODIES at most) and how many there are.
uniform vec2 bodies[32];
uniform int body_count = 0;
// Cover's bend numbers (Cover.BEND_REACH, BEND_PIXELS, FLATTEN), set once a batch, and its kind's
// trample (CoverKind.trample_hold, trample_spring), set as a kind is laid.
uniform float bend_reach = 14.0;
uniform float bend_pixels = 4.0;
uniform float trample_hold = 0.6;
uniform float trample_spring = 1.5;
uniform float flatten = 0.5;
// The seats' aim lines (from xy to zw, world pixels; BedAim.lines) and how strongly each shows (0: not).
uniform vec4 aim_lines[4];
uniform float aim_strengths[4];
// Feel's view grid, a texel a cell (CoverLayout.CELL pixels): when it was last walked through (red)
// and when it began to show its state (green).
uniform sampler2D cell_times : filter_nearest;
// Where the view grid's first texel's cell lies in the world (`CoverLayout.origin`, connected biomes
// CB3b: a room laid elsewhere in a biome; (0, 0) for one laid as its scene).
uniform vec2 cell_origin = vec2(0.0, 0.0);

// Cover.SWAY_CODE: the most a tuft sways, in pixels.
const float SWAY_CODE = 8.0;
// The wind: its two waves' speeds (radians a second) and how fast each rolls across the room
// (radians a pixel).
const float WIND_SLOW = 0.9;
const float WIND_FAST = 2.1;
const float ROLL_SLOW = 0.011;
const float ROLL_FAST = 0.027;
// CoverLayout.CELL: a cell's side in pixels; Cover.BODIES.
const float CELL = 16.0;
const int BODIES = 32;
const int SEATS = 4;
// How near an aim line a flower glows (px: in full, and fading to nothing), how far above its foot the
// line is met (a cell's middle), how far its tip leans along the line, how much brighter and how much
// paler it glows, and the seconds it takes to begin or cease as its state changes.
const float AIM_FULL = 6.0;
const float AIM_NEAR = 18.0;
const float AIM_FOOT = 8.0;
const float AIM_LEAN = 3.0;
const float AIM_GLOW = 0.8;
const float AIM_MOST = 1.4;
const float AIM_PALE = 0.14;
const float AIM_TURN = 0.3;
// Cover.STIR_SHOT_PIXELS, STIR_BLAST_PIXELS: how far the shots' wake and a blast lean a tuft's tip.
const float STIR_SHOT_PIXELS = 2.5;
const float STIR_BLAST_PIXELS = 10.0;

#include "res://gameplay/feel/stir.gdshaderinc"

varying float glow;

void vertex() {
	glow = 0.0;
	vec2 foot = MODEL_MATRIX[3].xy;
	float flip = MODEL_MATRIX[0].x;
	float frame = floor(INSTANCE_CUSTOM.r * 255.0 + 0.5);
	float sway = INSTANCE_CUSTOM.g * SWAY_CODE;
	float bend = INSTANCE_CUSTOM.b;
	float start = INSTANCE_CUSTOM.a * 6.2831853;
	float trampled_frame = floor(COLOR.r * 255.0 + 0.5) - 1.0;
	// A vertex's UV is its corner of the unit quad: (0, 0) the top left, (1, 1) the bottom right.
	vec2 corner = UV;
	if (COLOR.a < 0.5) {
		VERTEX = vec2(0.0);
	} else {
		float wind = 0.7 * sin(cover_view_time * WIND_SLOW - foot.x * ROLL_SLOW + start)
			+ 0.3 * sin(cover_view_time * WIND_FAST - foot.y * ROLL_FAST + start * 2.0);
		float tip = 1.0 - corner.y;
		// Away from the bodies beside it, the nearer the more (at most a full bend).
		vec2 push = vec2(0.0);
		for (int i = 0; i < BODIES; i++) {
			if (i >= body_count) {
				break;
			}
			vec2 away = foot - bodies[i];
			float far = length(away);
			if (far < bend_reach) {
				push += (far > 0.5 ? away / far : vec2(flip, 0.0)) * (1.0 - far / bend_reach);
			}
		}
		float pushed = min(length(push), 1.0) * bend;
		vec2 lean = pushed > 0.0 ? normalize(push) * pushed * bend_pixels : vec2(0.0);
		lean += (stir_wake(foot) * STIR_SHOT_PIXELS + stir_blasts_at(foot, cover_view_time) * STIR_BLAST_PIXELS) * bend;
		vec2 times = texelFetch(cell_times, ivec2(floor((foot - cell_origin) / CELL - vec2(0.0, 0.001))), 0).rg;
		if (COLOR.a < 0.95) {
			float turned = clamp((cover_view_time - times.g) / AIM_TURN, 0.0, 1.0);
			float lends = COLOR.a > 0.85 ? 1.0 : (COLOR.a > 0.75 ? turned : 1.0 - turned);
			vec2 along = vec2(0.0);
			for (int i = 0; i < SEATS; i++) {
				if (aim_strengths[i] > 0.0) {
					vec2 from = aim_lines[i].xy;
					vec2 way = aim_lines[i].zw - from;
					vec2 at = foot - vec2(0.0, AIM_FOOT) - from;
					float share = clamp(dot(at, way) / max(dot(way, way), 1.0), 0.0, 1.0);
					float lit = (1.0 - smoothstep(AIM_FULL, AIM_NEAR, length(at - way * share))) * aim_strengths[i] * lends;
					glow = max(glow, lit);
					along += normalize(way + vec2(0.0001, 0.0)) * lit;
				}
			}
			lean += along * AIM_LEAN * bend;
		}
		// Animated: its frame now, from when its cell began to show its state.
		float count = floor(COLOR.g * 255.0 + 0.5);
		if (count > 1.0) {
			float code = floor(COLOR.b * 255.0 + 0.5);
			float loops = step(128.0, code);
			float fps = code - 128.0 * loops;
			float stepped = floor(max(cover_view_time - times.g, 0.0) * fps);
			frame += loops > 0.5 ? mod(stepped + floor(INSTANCE_CUSTOM.a * 255.0 + 0.5), count) : min(stepped, count - 1.0);
		}
		// Walked through lately: flat, then springing back.
		float since = cover_view_time - times.r;
		float lying = clamp(1.0 - (since - trample_hold) / max(trample_spring, 0.001), 0.0, 1.0) * bend;
		float lower = abs(lean.y) * 0.5;
		if (trampled_frame >= 0.0 && lying > 0.5) {
			frame = trampled_frame;
		} else {
			lower += lying * flatten * frame_size.y / art_detail;
		}
		vec2 drawn = frame_size / art_detail;
		VERTEX = foot + vec2((corner.x - 0.5) * drawn.x * flip + round((wind * sway + lean.x) * tip), (corner.y - 1.0) * drawn.y + round(lower * tip));
	}
	// Exactly a frame of the sheet's top row, whatever the sheet's size (as the editor draws it).
	UV = (vec2(frame * frame_size.x, 0.0) + corner * frame_size) / max(sheet_size, vec2(1.0));
}

void fragment() {
	vec4 drawn = texture(TEXTURE, UV);
	// Brighter up to AIM_MOST (over 1, as the room's dusk dims it after this), so its hue stays, and a
	// touch paler.
	float most = max(max(drawn.r, drawn.g), max(drawn.b, 0.001));
	vec3 full = drawn.rgb * min(1.0 + glow * AIM_GLOW, max(AIM_MOST / most, 1.0));
	COLOR = vec4(mix(full, vec3(AIM_MOST), glow * AIM_PALE * most), drawn.a);
}
