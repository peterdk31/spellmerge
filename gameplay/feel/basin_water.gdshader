// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;

// Water standing in a prop's basin (`BasinWater`, a `PropLayer`'s `water`): the game's one water
// (liquid.gdshaderinc) where the layer's picture says there is some. That picture is no art but a map, a pixel an art
// pixel: red how far in from its bank or from what floats on it (4 a world px), green how much shade lies on it, clear
// where there is no water. So the stones, the pads and the leaves stay drawn as they are, in the layer beside it.
// What stands over it lies in it: a round light (the moon) and tall ones (lit windows), each broken in rows as the
// ripples pass; and a stream may fall into it. One read a pixel.

#include "res://gameplay/feel/liquid.gdshaderinc"

// Feel's clock (gameplay/feel/cover_clock.gd).
global uniform float cover_view_time;
uniform vec4 rim : source_color = vec4(1.0);
uniform vec4 thin : source_color = vec4(1.0);
uniform vec4 shallow : source_color = vec4(1.0);
uniform vec4 deep : source_color = vec4(1.0);
uniform vec4 light : source_color = vec4(1.0);
uniform vec4 shade : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float shelf = 4.0;
uniform float reach = 40.0;
uniform float line = 1.0;
uniform float thread = 0.02;
uniform float mesh = 0.062;
uniform float calm = 0.6;
uniform float swell = 0.0;
// The round light in it: its middle (world px from the picture's), its radius (.z; 0: none), and its colour.
uniform vec4 moon = vec4(0.0);
uniform vec4 moon_light : source_color = vec4(1.0);
// The tall ones: x, top and length of each (.z 0: none), half its width (.w), and their colour.
uniform vec4 window_a = vec4(0.0);
uniform vec4 window_b = vec4(0.0);
uniform vec4 window_light : source_color = vec4(1.0);
// A stream falling in: from (.xy) to where it lands (.zw), and half its width (0: none).
uniform vec4 fall = vec4(0.0);
uniform float fall_wide = 0.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// How much of a tall light `w` lies at `p` (0 to 1): whole where it begins, then broken streaks, wider and rarer the
// farther they come toward whoever looks.
float window_in(vec2 p, vec4 w, float t) {
	float down = (p.y - w.y) / max(w.z, 1.0);
	if (w.z <= 0.0 || down < 0.0 || down > 1.0) {
		return 0.0;
	}
	float off = abs(p.x - w.x + water_mirror(p, t, 3.0 + 8.0 * down)) / (w.w * (1.0 + 0.9 * down));
	float gaps = water_noise(vec2(p.x * 0.05 + w.x, p.y * 0.6 - t * 0.3));
	return off < 1.0 && gaps > 0.12 + 0.5 * down ? (off < 0.55 - 0.3 * down ? 1.0 : 0.8) * (1.0 - 0.45 * down) : 0.0;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = (floor(UV * size) + 0.5 - 0.5 * size) * 0.5;
	vec4 map = texture(TEXTURE, UV);
	float t = cover_view_time;
	vec4 colour = vec4(0.0);
	if (map.a > 0.5) {
		Liquid w;
		w.rim = rim;
		w.thin = thin;
		w.shallow = shallow;
		w.deep = deep;
		w.light = light;
		w.shelf = shelf;
		w.reach = reach;
		w.line = line;
		w.thread = thread;
		w.mesh = mesh;
		w.calm = calm;
		w.facing = 0.0;
		w.swell = swell;
		w.bubbles = 0.0;
		float down = map.r * 63.75;
		colour = still_liquid(p, down, w, t);
		if (fall_wide > 0.0) {
			// Two rings on their way out from where the stream lands, and the foam it beats up.
			vec2 off = (p - fall.zw) * vec2(1.0, 2.6);
			for (int k = 0; k < 2; k++) {
				float shown = water_ring(off, fract(t * 0.55 + float(k) * 0.5) * 1.1, 26.0);
				colour.rgb = mix(colour.rgb, rim.rgb, 0.75 * shown);
			}
			if (length(off) < fall_wide * 2.2 + 2.5 * water_noise(p * 0.9 + vec2(0.0, t * 5.0))) {
				colour = rim;
			}
		}
		if (moon.z > 0.0) {
			vec2 off = p - moon.xy;
			float side = off.x + water_mirror(p, t, 3.2 + 0.2 * max(off.y + 6.0, 0.0));
			float disc = length(vec2(side, off.y * 1.06));
			// The path it lays toward whoever looks: dashes, fewer the farther down.
			float path = (off.y - moon.z * 0.7) / 48.0;
			float dash = water_noise(vec2(p.x * 0.09 + 11.0, p.y * 0.62 - t * 0.4));
			if (disc < moon.z) {
				colour = vec4(mix(moon_light.rgb, colour.rgb, disc < moon.z * 0.78 ? 0.0 : 0.35), 1.0);
			} else if (path > 0.0 && path < 1.0 && abs(side) < moon.z * (0.85 - 0.35 * path) && dash > 0.5 + 0.3 * path) {
				colour = vec4(mix(colour.rgb, moon_light.rgb, 0.8 - 0.5 * path), 1.0);
			}
		}
		float gold = max(window_in(p, window_a, t), window_in(p, window_b, t));
		colour = mix(colour, vec4(window_light.rgb, 1.0), gold * window_light.a);
		colour = mix(colour, vec4(shade.rgb, 1.0), map.g * shade.a);
	}
	if (fall_wide > 0.0 && p.y > fall.y && p.y < fall.w) {
		float down = (p.y - fall.y) / (fall.w - fall.y);
		float off = p.x - mix(fall.x, fall.z, down * down) + 0.5 * (water_noise(vec2(3.0, p.y * 0.16 - t * 5.0)) - 0.5);
		float half_wide = fall_wide * (1.0 - 0.3 * down) ;
		if (abs(off) < half_wide) {
			float run = water_noise(vec2(off * 1.4 + 7.0, p.y * 0.13 - t * 6.0));
			colour = abs(off) > half_wide - 0.5 ? shallow : (run > 0.52 ? rim : (run > 0.34 ? light : thin));
			colour.a = 1.0;
		}
	}
	COLOR = vec4(colour.rgb * tint.rgb, colour.a * tint.a);
}
