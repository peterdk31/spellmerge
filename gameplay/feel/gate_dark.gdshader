// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: VERTEX is in world space in vertex(), so the dark lies where its band is.
render_mode world_vertex_coords;

#include "res://core/display/art_detail.gdshaderinc"

// A dark way's darkness (gameplay/feel/gate_dark_layer.gd, gate_band_looks.gd; open-world OW5b, the
// redraw of 2026-12-11): a thick, living dark over the doorway's floor, an effect (docs/STYLE.md,
// "Smooth": soft and see-through, worked out an art pixel at a time). Slow wisps drift through it,
// it breathes, and its ends fray out along the bridge. Each lamp lit pushes it back from round
// itself (`lit` 0 ... 1 as it lights) and lays a warm pool on the floor; with every lamp lit it is
// gone but for the pools. Drawn over the floor, under the bodies.

// The doorway's floor (world pixels: position, size) and the axis along the bridge (1, 0 or 0, 1).
uniform vec4 band = vec4(0.0, 0.0, 16.0, 64.0);
uniform vec2 along = vec2(1.0, 0.0);
// How far the dark frays out past the band's ends along the bridge (world pixels).
uniform float spill = 6.0;
// The two lamps (world pixels) and how lit each is.
uniform vec2 lamp_a = vec2(0.0);
uniform vec2 lamp_b = vec2(0.0);
uniform float lit_a = 0.0;
uniform float lit_b = 0.0;
// How far a lamp's light reaches (world pixels).
uniform float reach = 30.0;
// The dark's colour (the outline's black) and the light's (fire's light).
uniform vec4 dark : source_color = vec4(0.078, 0.071, 0.122, 1.0);
uniform vec4 warm : source_color = vec4(1.0, 0.635, 0.235, 1.0);
// The wisps' edges, catching what light there is (stone's shadow).
uniform vec4 smoke : source_color = vec4(0.169, 0.157, 0.251, 1.0);
// The dark's thickness at its thickest.
uniform float thickness = 0.93;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// How lit a point `d` from a lamp lit `lit` is (0 ... 1), its edge flickering.
float pushed(float d, float lit, float flicker) {
	float r = reach * (0.35 + 0.65 * lit) * (1.0 + 0.05 * flicker);
	return lit * (1.0 - smoothstep(r * 0.3, r, d));
}

void fragment() {
	vec2 p = art_centre(world);
	// Two layers of wisps drifting across each other, and a slow breath.
	float slow = TIME * 0.18;
	float wisps = noise(p * 0.16 + vec2(slow, -slow * 0.6)) * 0.6 + noise(p * 0.37 - vec2(slow * 0.8, slow)) * 0.4;
	float breath = 0.03 * sin(TIME * 0.7);
	float density = thickness * (0.8 + 0.2 * wisps) + breath;
	// Its ends fray: how far in from the band's ends along the bridge, roughened by the wisps.
	float from_start = dot(p - band.xy, along);
	float depth = dot(band.zw, along);
	float inside = min(from_start, depth - from_start) + (wisps - 0.5) * spill;
	density *= smoothstep(-spill, spill * 0.5, inside);
	// The lamps push it back and light the floor round them.
	float flicker_a = sin(TIME * 9.0) * 0.6 + sin(TIME * 13.7) * 0.4;
	float flicker_b = sin(TIME * 8.3 + 1.7) * 0.6 + sin(TIME * 12.1 + 0.4) * 0.4;
	float clear_a = pushed(distance(p, lamp_a), lit_a, flicker_a);
	float clear_b = pushed(distance(p, lamp_b), lit_b, flicker_b);
	float dark_alpha = clamp(density * (1.0 - clear_a) * (1.0 - clear_b) * (1.0 - 0.5 * (lit_a + lit_b)), 0.0, 1.0);
	float pool = clamp(0.32 * (clear_a + clear_b), 0.0, 0.4);
	// The wisps' edges, paler: a band of the noise, so they read as smoke curling, not a flat shade.
	float edge = smoothstep(0.48, 0.62, wisps) * (1.0 - smoothstep(0.62, 0.82, wisps));
	vec3 shade = mix(dark.rgb, smoke.rgb, edge * 0.55);
	// The dark over the warm pool, as one colour.
	float alpha = dark_alpha + pool * (1.0 - dark_alpha);
	vec3 colour = alpha > 0.0 ? (shade * dark_alpha + warm.rgb * pool * (1.0 - dark_alpha)) / alpha : dark.rgb;
	COLOR = vec4(colour, alpha);
}
