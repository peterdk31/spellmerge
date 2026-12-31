// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;
#include "res://content/statuses/burn/fire.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

// C: a low hot burn hugging the body; flakes of flame break loose and burn out as they climb.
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

	float tall = 11.0 * size;
	float wide = 4.6 * size;
	float sway = b.lean * tall * 0.9;
	Fed near = fed_from(b, t_near);
	Fed top = fed_from(b, t_top);
	Fed under = fed_from(b, t_under);
	float heat = max(reach_of(near, tall, wide, sway), max(reach_of(top, tall, wide * 1.3, sway), reach_of(under, tall, wide, sway)));
	vec4 drawn = vec4(0.0);
	float flame = -1.0;
	if (heat > 0.0 && size > 0.05) {
		float grain = streams(b.p + vec2(0.0, abs(near.aside) * 1.6), min(top.rise, tall), sim_time * 0.85, b.seed, sqrt(size) * 0.8);
		flame = heat * 1.0 + (grain - 0.5) * 1.5 - 0.42 - smoothstep(0.0, 2.0, near.inside) * 0.62;
	}
	// The loose flakes: columns that stream up, a flake in some of their cells.
	float far = 30.0 * size;
	float loose = max(reach_of(top, far, 9.0 * size, b.lean * far), reach_of(under, far, 7.0 * size, b.lean * far));
	if (loose > 0.0 && size > 0.05) {
		float rise = min(top.rise, far);
		float x = b.p.x - b.lean * rise * rise / far + sin(b.p.y * 0.16 + sim_time * 5.0 + b.seed * 20.0) * 1.6 * rise / far * 2.0;
		float wide_cell = 6.0 * sqrt(b.k);
		float column = floor(x / wide_cell + b.seed * 9.0);
		float tall_cell = 15.0 * sqrt(b.k);
		float y = b.p.y / tall_cell + sim_time * mix(2.0, 3.0, hash1(column)) + hash1(column + 7.0);
		float cell = floor(y);
		float n = hash2(vec2(column, cell));
		vec2 in_cell = vec2(fract(x / wide_cell + b.seed * 9.0) - 0.5 - (n - 0.67) * 0.7, fract(y));
		// A drop with its point up.
		float up = 1.0 - in_cell.y;
		float half_wide = 0.72 * mix(0.45, 1.0, hash1(n * 61.0)) * sqrt(loose) * (up < 0.3 ? sqrt(up / 0.3) : 1.0 - (up - 0.3) / 0.6);
		float one = (half_wide - abs(in_cell.x)) * 2.4;
		if (n > 0.35 && rise > 1.0) {
			flame = max(flame, one * smoothstep(0.05, 0.3, loose));
		}
	}
	flame -= 0.35 * (1.0 - alive);
	flame -= veiled * 1.15;
	if (flame > 0.0) {
		drawn = solid(flame > 0.72 ? WHITE_HOT : (flame > 0.42 ? shades[5] : (flame > 0.2 ? shades[2] : (flame > 0.07 ? shades[1] : shades[0]))), flame > 0.07 ? 1.0 : 0.85);
	}
	float flicker = 0.8 + 0.4 * (noise2(vec2(sim_time * 9.0, b.seed * 50.0)) - 0.5);
	drawn.rgb += mix(shades[1], shades[2], 0.3) * 0.42 * flicker * alive * clear * pow(clamp(1.0 - (abs(near.aside) + near.rise * 0.7 + near.under) / (12.0 * b.k), 0.0, 1.0), 2.0) * (1.0 - drawn.a);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
