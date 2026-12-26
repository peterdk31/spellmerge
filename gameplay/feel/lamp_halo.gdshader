// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// world_vertex_coords: VERTEX is in world space in vertex(), so a halo is moved by world pixels.
render_mode world_vertex_coords, blend_add, unshaded;

// A flame's halo (gameplay/feel/lamp_halos.gd; docs/milestones/atmosphere.md, G): the glow in the air round
// a lamp's, a candle's or a torch's flame, soft (docs/STYLE.md, "Light and shading"), added over the dark.
// A row is the spell light's own spot row (SpellLight.write_spot_row): MODEL_MATRIX its middle and reach,
// COLOR its colour and strength (a), INSTANCE_CUSTOM.x its flicker (0: no flame, and no halo), .y its seed.
// Breathing and swaying are worked out here from the clock, slow, each lamp in its own time.

// Feel's clock.
uniform float halo_now = 0.0;
// How much of its breath it takes (LampHalos.step: none with the "Flashes" setting off).
uniform float halo_breath = 1.0;
// How far it glows, a share of its light's reach, and how bright it is.
uniform float reach = 0.72;
uniform float strength = 0.38;
// How far it sways (px).
uniform vec2 sway = vec2(4.0, 1.5);

varying vec3 glow;

void vertex() {
	vec2 middle = MODEL_MATRIX[3].xy;
	float turn = INSTANCE_CUSTOM.y * TAU;
	float breath = halo_breath * (0.65 * sin(halo_now * 1.7 + turn) + 0.35 * sin(halo_now * 3.9 + turn * 3.0));
	vec2 swung = vec2(sin(halo_now * 1.1 + turn), cos(halo_now * 1.9 + turn * 2.0)) * sway;
	float shown = INSTANCE_CUSTOM.x > 0.0 ? reach * (1.0 + 0.07 * breath) : 0.0;
	VERTEX = middle + swung + (VERTEX - middle) * shown;
	glow = COLOR.rgb * COLOR.a * strength * (1.0 + 0.2 * breath);
}

void fragment() {
	float near = max(1.0 - length(UV * 2.0 - 1.0), 0.0);
	// Wide and faint, and a small bright heart round the flame itself.
	COLOR = vec4(glow * (0.75 * near * near + 0.9 * pow(near, 7.0)), 1.0);
}
