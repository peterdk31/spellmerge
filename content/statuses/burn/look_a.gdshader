// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded, blend_premul_alpha, world_vertex_coords;
#include "res://content/statuses/burn/fire.gdshaderinc"

void vertex() {
	STATUS_ROW
	STATUS_BEHIND
}

// A: one sheet of fire, streaming up the body and joining over its crown.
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

	float tall = 28.0 * size;
	float wide = 6.5 * size;
	float sway = b.lean * tall * 0.9;
	Fed near = fed_from(b, t_near);
	Fed top = fed_from(b, t_top);
	Fed under = fed_from(b, t_under);
	near.aside -= b.lean * 2.5 * size * step(0.01, abs(near.aside));
	float heat = max(reach_of(near, tall, wide, sway), max(reach_of(top, tall, wide * 1.25, sway), reach_of(under, tall, wide, sway)));
	float rise = min(top.rise, tall);
	vec4 drawn = vec4(0.0);
	if (heat > 0.0 && size > 0.05) {
		// (Skewed, so what licks out at the sides points up.)
		float grain = streams(b.p + vec2(0.0, abs(near.aside) * 1.6), rise, sim_time, b.seed, sqrt(size));
		float flame = heat * 0.95 + (grain - 0.5) * 1.9 - 0.34;
		// Over the body only its strongest licks, so what it is stays seen.
		flame -= smoothstep(0.0, 3.0, near.inside) * 0.68;
		flame -= veiled * 1.15;
		// Hot low and inside, cooling as it climbs.
		float hot = flame * 0.8 + heat * 0.34 - 0.12;
		flame -= 0.35 * (1.0 - alive);
		hot -= 0.45 * (1.0 - alive);
		if (flame > 0.0) {
			drawn = solid(hot > 0.86 ? WHITE_HOT : (hot > 0.55 ? shades[5] : (hot > 0.33 ? shades[2] : (hot > 0.13 ? shades[1] : shades[0]))), hot > 0.13 ? 1.0 : 0.85);
		}
	}
	drawn.rgb += shades[1] * 0.22 * alive * clear * pow(clamp(heat * 0.6 + 0.35, 0.0, 1.0), 2.0) * (1.0 - drawn.a) * step(0.0, heat + 0.58);
	COLOR = eyes_clear(b, drawn);
	COLOR *= tops_shown();
}
