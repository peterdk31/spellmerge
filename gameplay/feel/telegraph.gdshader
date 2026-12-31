// SPDX-License-Identifier: GPL-3.0-or-later
// A telegraph lane (staffs F8b; a cue's `lane` part since cast timing T6b, gameplay/feel/lanes.gd):
// drawn on a Sprite2D whose region is the lane. Where the cast winding up goes, `beam_length` pixels along the aim and
// `telegraph_lane` pixels either side of the middle at the caster's end (`lanes.gd` keeps it to 14
// but for a body's pass, a dash's), widening evenly to
// `telegraph_lane_end` at the far end (a cone: a spray's; as wide as at the start for any other,
// `Carrier.lane_radius`). `telegraph_progress` runs 0 to 1 over the
// windup: the arrowhead grows, the lane brightens a little, and in
// the last part the arrowhead is white-hot.
//
// Its own small shader, not a mode of a shot shader: with a crowd winding up at once the
// shot shader's size made every telegraph pixel cost as much as a shot's, and the web build (and
// the stress run in the software renderer CI uses) went over its frame budget. The look is the
// shot shader's beam look: the ramp of a material (docs/STYLE.md: enemy telegraphs use Fire
// colours), hot = light halfway to white, glow = base toward light, additive glow with
// premultiplied alpha. Subtle (the owner, 2026-11-18): a faint wash between its dotted edges, its
// arrowhead in the ramp's own shades, hot only in the last part and at a lock's beat; no dashed
// line down its middle.
// It fades in from its caster's end (the owner, 2026-11-18: "a gradient"): nothing at the caster,
// whole after `FADE_SHARE` of its length (`FADE_MOST` pixels at most), smoothly (the owner: "I
// want it smooth"; no bands), so it reads as where the cast goes, not as a block on its caster.
shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://core/projectiles/ground_glare.gdshaderinc"
#include "res://core/projectiles/full_hue.gdshaderinc"

// The material's base and light shades (Fire for the imp).
uniform vec4 ramp_base : source_color = vec4(0.878, 0.349, 0.184, 1.0);
uniform vec4 ramp_light : source_color = vec4(1.0, 0.635, 0.235, 1.0);
uniform float beam_length = 0.0;
uniform float telegraph_progress = 0.0;
uniform float telegraph_lane = 6.0;
// Pixels either side of the middle at the far end (below `telegraph_lane`: as wide as it).
uniform float telegraph_lane_end = 0.0;
// 1 to 0 over a beat as the caster's aim locks (boss plan OB14, `lanes.gd`): the lane flashes hot.
uniform float telegraph_beat = 0.0;
// 0 to 1 as a broken wind-up's lane breaks apart (a stagger, gameplay/combat/README.md, "Stagger";
// `lanes.gd`'s `break_apart`): it splits into pieces that drift apart sideways, greys and fades.
uniform float telegraph_break = 0.0;

// A lane of a beam that goes round its caster (`lanes.gd`): 1 when it will turn toward the lane's own
// down (clockwise on screen), -1 the other way, 0 for any other lane. Its arrowhead points that way,
// past the lane's edge near its far end, in place of the one along the lane.
uniform float telegraph_turn = 0.0;

// The widest a lane is drawn either side (pixels; `lanes.gd` makes its sprite tall enough).
const float LANE_MOST = 72.0;
// How far from a lane's end the middle of its turning arrow is, and how far past the lane's edge the
// arrow's head begins (pixels).
const float TURN_BACK = 8.0;
const float TURN_OUT = 1.0;

// A broken lane's pieces: this many pixels long, the most a piece drifts sideways, and the most of
// each piece that opens as a gap.
const float PIECE = 6.0;
const float DRIFT = 6.0;
const float GAP_MOST = 4.0;

// The lane fades in over this share of its length from its caster's end, at most this many pixels.
const float FADE_SHARE = 0.5;
const float FADE_MOST = 96.0;

float falloff(float x, float reach) {
	float k = max(1.0 - x / reach, 0.0);
	return k * k;
}

// The pixel's place in the world: the glare is read there (a long lane may cross sand and shade).
varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float glare = glare_at(world);
	vec3 mid = ramp_base.rgb;
	vec3 hi = ramp_light.rgb;
	vec3 hot = mix(hi, vec3(1.0), 0.5);
	vec3 glow = mix(mid, hi, 0.35);
	// On ground that glares the marks go the other way: the nearer the cast, the darker.
	vec3 bright = full_hue(mix(mid, hi, 0.25));
	vec3 full = mid / max(dot(mid, vec3(0.299, 0.587, 0.114)), 0.2);
	mid = mix(mid, min(mid, full * 0.26), glare);
	hi = mix(hi, min(hi, full * 0.18), glare);
	hot = mix(hot, full * 0.09, glare);
	float len = max(beam_length, 1.0);
	float at = floor(UV.x / TEXTURE_PIXEL_SIZE.x);
	float y = floor(UV.y / TEXTURE_PIXEL_SIZE.y - 0.5 / TEXTURE_PIXEL_SIZE.y);
	float brk = clamp(telegraph_break, 0.0, 1.0);
	bool gap = false;
	if (brk > 0.0) {
		// Each piece drifts its own way (a fixed scatter by its place along the lane), by whole pixels.
		float piece = floor(at / PIECE);
		float scatter = fract(sin(piece * 12.9898) * 43758.5453) - 0.5;
		y -= round(scatter * 2.0 * DRIFT * brk);
		gap = mod(at, PIECE) >= PIECE - round(GAP_MOST * brk);
	}
	float p = clamp(telegraph_progress, 0.0, 1.0);
	bool last = p >= 0.8;
	float near = clamp(telegraph_lane, 1.0, LANE_MOST);
	float far = clamp(max(telegraph_lane_end, near), near, LANE_MOST);
	float lane = round(mix(near, far, clamp(at / len, 0.0, 1.0)));
	float beat = clamp(telegraph_beat, 0.0, 1.0);
	float fade = smoothstep(0.0, 1.0, at / min(len * FADE_SHARE, FADE_MOST));
	// The arrowhead at the far end, growing as the cast nears.
	float head = round(mix(3.0, 7.0, p));
	float back = len - at;
	float side = abs(y + 0.5);
	bool tip = telegraph_turn == 0.0 && back >= 0.0 && back <= head && side <= back * 0.9 + 0.5;
	bool rim = tip && back < 1.5;
	if (telegraph_turn != 0.0 && at >= 0.0 && back >= 0.0) {
		// How far to the side it turns to, and how far off the arrow's middle.
		float out_by = (y + 0.5) * sign(telegraph_turn);
		float off = abs(back - TURN_BACK);
		float point = lane + TURN_OUT + head - out_by;
		tip = out_by > lane + TURN_OUT ? point >= 0.0 && off <= point * 0.9 + 0.5 : out_by >= -lane && off <= 1.0;
		rim = tip && out_by > lane + TURN_OUT && point < 1.5;
	}
	if (tip) {
		COLOR = vec4(last ? hot : (rim ? hi : mid), 1.0);
	} else if (at < 0.0 || at > len) {
		COLOR = vec4(0.0);
	} else {
		// On dark ground its edges are dotted, so the hit width reads, round a faint light: no line down
		// its middle (the owner, 2026-11-18), its edges and its arrowhead say enough.
		float inside = side <= lane + 0.5 ? 1.0 : falloff(side - lane, 3.0);
		bool edge = side == lane + 0.5;
		if (edge && mod(at, 3.0) < 1.0) {
			COLOR = vec4((beat > 0.0 ? hot : mid) * fade, fade);
		} else {
			COLOR = vec4(glow * inside * (0.05 + 0.1 * p + 0.4 * beat) * fade, 0.0);
		}
		if (glare > 0.0) {
			// On ground that glares they are dashes in a dark shade, a line of its colour inside them, round
			// a wash of it.
			float cover = inside * (0.12 + 0.2 * p + 0.35 * beat) * fade;
			vec4 on_glare = vec4(bright * cover, cover);
			on_glare = side == lane - 0.5 ? vec4(bright * fade, fade) : on_glare;
			on_glare = edge && mod(at, 6.0) < 4.0 ? vec4((last || beat > 0.0 ? hot : mid) * fade, fade) : on_glare;
			COLOR = mix(COLOR, on_glare, glare);
		}
	}
	if (brk > 0.0) {
		// Grey, fading, with its gaps open (premultiplied: the whole colour scales).
		float grey = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
		COLOR.rgb = mix(COLOR.rgb, vec3(grey), 0.6 * brk);
		COLOR *= gap ? 0.0 : 1.0 - brk;
	}
}
