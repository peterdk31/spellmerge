// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;
#include "res://content/statuses/burn/fire.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

// B: a few big tongues that climb, curl, let go of the body and burn out above it.
const int LICKS = 9;
void fragment() {
	Body b = STATUS_BODY;
	float alive = burning(b);
	float size = mix(1.0, b.k, 0.8) * mix(0.8, 1.15, b.strength) * mix(1.0, 0.6, b.small) * alive;
	vec2 way = b.head - b.tail;
	float t_near = clamp(dot(b.p - b.tail, way) / (b.tall * b.tall), 0.0, 1.0);
	float t_under = abs(way.x) > 1.0 ? clamp((b.p.x - b.tail.x) / way.x, 0.0, 1.0) : t_near;
	float t_top = way.y < 0.0 ? 1.0 : 0.0;
	float clear = off_eyes(b, b.p);
	float veiled = (1.0 - clear) * 0.8;

	Fed near = fed_from(b, t_near);
	float many = mix(3.0, clamp(7.0 * b.k, 7.0, float(LICKS)), detail) * mix(1.0, 0.6, b.small);
	float sum = 0.0;
	float bend = (noise2(vec2(b.p.x * 0.08 + b.seed * 31.0, b.p.y * 0.09 + sim_time * 4.0)) - 0.5) * 2.0;
	for (int i = 0; i < LICKS && float(i) < many && size > 0.05; i++) {
		float n = float(i) * 3.0 + b.seed * 37.0;
		float beat = sim_time * mix(1.15, 1.6, hash1(n)) + float(i) * 0.382;
		float life = fract(beat);
		float turn = floor(beat) * 1.7 + n;
		float h = hash1(turn);
		// More of them from its upper half.
		float u = 0.04 + 0.94 * sqrt(fract(float(i) * 0.618 + h * 0.3));
		if (!near_body(b, b.p, u, (9.0 + abs(b.lean) * 26.0) * size, 38.0 * size, 3.0 * size)) {
			continue;
		}
		vec2 root = on_body(b, u, (hash1(turn + 2.0) > 0.5 ? 1.0 : -1.0) * mix(0.35, 0.95, hash1(turn + 4.0)));
		float grown = smoothstep(0.0, 0.35, life);
		float tall = size * mix(19.0, 31.0, hash1(turn + 1.0));
		// Its foot stays, then lets go; its tip runs on.
		float foot = tall * 0.8 * smoothstep(0.4, 1.0, life);
		float tip = tall * (0.15 + 1.05 * pow(life, 0.75));
		float y = root.y - b.p.y;
		float at = (y - foot) / max(tip - foot, 1.0);
		if (at < -0.3 || at > 1.0) {
			continue;
		}
		float x = b.p.x - root.x - b.lean * y * 0.9 - bend * max(y, 0.0) * 0.28;
		float wide = size * mix(4.8, 7.0, h) * grown * (1.0 - 0.75 * smoothstep(0.45, 1.0, life));
		float half_wide = wide * (at < 0.12 ? sqrt(max((at + 0.3) / 0.42, 0.0)) : pow((1.0 - at) / 0.88, 0.8));
		float one = (1.0 - abs(x) / max(half_wide, 0.05)) * min(half_wide * 0.4, 1.0);
		sum = max(sum, 0.0) + max(one, 0.0) * mix(1.0, 0.6, max(at, 0.0)) * min(many - float(i), 1.0);
	}
	float sheet = -1.0;
	float ragged = 0.0;
	float sheet_near = abs(near.aside) + near.rise + near.under * 2.5;
	bool by_sheet = sheet_near < 4.5 * size && near.inside < 5.0;
	if (by_sheet || sum > 0.0) {
		ragged = noise2(vec2(b.p.x * 0.35, b.p.y * 0.17 + sim_time * 8.0)) - 0.5;
	}
	if (by_sheet) {
	sheet = (1.0 - sheet_near / (3.2 * size + 0.01)) * 0.62 + ragged * 1.0;
	sheet -= 0.75 * noise2(vec2(b.p.x * 0.13 - b.seed * 19.0, b.p.y * 0.08 + sim_time * 2.2)) - 0.2;
	sheet -= smoothstep(0.0, 4.0, near.inside) * 0.8;
	}
	float flame = max(sum - 0.12 + ragged * 0.35 * step(0.001, sum), sheet) - 0.1;
	flame -= veiled * 1.15 + smoothstep(0.0, 2.5, near.inside) * 0.35;
	flame -= 0.35 * (1.0 - alive);
	vec4 drawn = vec4(0.0);
	if (flame > 0.0 && size > 0.05) {
		drawn = solid(flame > 0.85 ? WHITE_HOT : (flame > 0.52 ? shades[5] : (flame > 0.27 ? shades[2] : (flame > 0.09 ? shades[1] : shades[0]))), flame > 0.09 ? 1.0 : 0.85);
	}
	float away = max(abs(near.aside), near.rise + near.under) / (9.0 * b.k);
	drawn.rgb += shades[1] * 0.2 * alive * clear * pow(clamp(1.0 - away, 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
