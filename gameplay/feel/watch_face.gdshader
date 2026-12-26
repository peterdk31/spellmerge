// SPDX-License-Identifier: GPL-3.0-or-later
// A pocket watch's face, large and faint on the floor while time stands still (the Pocket Watch;
// gameplay/feel/stopped_time_look.gd): two rings, a stroke for every minute and a longer one for every
// hour, two hands just before twelve, and a thin third one that stands, and ticks as the time runs out.
// Drawn on a Sprite2D whose region is a square round where time was stopped, by whole art pixels.
shader_type canvas_item;
render_mode unshaded;

#include "res://core/projectiles/ground_glare.gdshaderinc"
#include "res://core/display/art_detail.gdshaderinc"

uniform vec4 ink : source_color = vec4(0.93, 0.87, 0.70, 1.0);
// The ink on ground that glares, where a pale line is not seen.
uniform vec4 ink_deep : source_color = vec4(0.20, 0.17, 0.26, 1.0);
// The face's radius now and the side of the sprite's square region, world pixels.
uniform float radius = 100.0;
uniform float side = 232.0;
// How much of it shows, 0 to 1.
uniform float shown = 0.0;
// The third hand's turn from twelve, radians, and how bright a tick lights the rim, 0 to 1.
uniform float hand = 0.0;
uniform float tick = 0.0;

const float HOUR_HAND = -0.62;
const float MINUTE_HAND = -0.10;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

// How much of a hand turned `turn` from twelve, `long` and `wide` (half), lies at `p`; it tapers.
float hand_at(vec2 p, float turn, float from, float long, float wide) {
	vec2 way = vec2(sin(turn), -cos(turn));
	float along = dot(p, way);
	float off = abs(p.x * way.y - p.y * way.x);
	return step(from, along) * step(along, long) * step(off, wide * (1.0 - 0.6 * max(along, 0.0) / long) + 0.25);
}

void fragment() {
	vec2 p = art_centre(UV / TEXTURE_PIXEL_SIZE - vec2(side * 0.5));
	float far = length(p);
	float r = far / radius;
	float line = 0.0;
	if (r < 1.02) {
		// The rings, by their width in world pixels.
		line = max(step(abs(far - radius), 1.0), 0.6 * step(abs(far - radius * 0.93), 0.5));
		float turned = atan(p.x, -p.y) / TAU;
		float minutes = abs(fract(turned * 60.0 + 0.5) - 0.5) / 60.0 * TAU * far;
		float hours = abs(fract(turned * 12.0 + 0.5) - 0.5) / 12.0 * TAU * far;
		float quarters = abs(fract(turned * 4.0 + 0.5) - 0.5) / 4.0 * TAU * far;
		line = max(line, 0.45 * step(minutes, 0.5) * step(0.88, r) * step(r, 0.93));
		line = max(line, 0.9 * step(hours, 1.0) * step(0.79, r) * step(r, 0.93));
		line = max(line, step(quarters, 2.0) * step(0.74, r) * step(r, 0.93));
		line = max(line, 0.9 * hand_at(p, HOUR_HAND, -radius * 0.06, radius * 0.44, 3.4));
		line = max(line, 0.9 * hand_at(p, MINUTE_HAND, -radius * 0.08, radius * 0.68, 2.6));
		line = max(line, hand_at(p, hand, -radius * 0.16, radius * 0.86, 0.8));
		line = max(line, step(far, 4.0));
	}
	float glare = glare_at(world);
	vec4 drawn = mix(ink, ink_deep, glare);
	// The face itself: a breath of shade in its ring, so the strokes are read on any floor.
	float face = (r < 1.0 ? 0.16 : 0.0) * (1.0 - 0.6 * glare);
	float lit = line * (0.34 + 0.30 * tick);
	float a = lit + face * (1.0 - lit);
	COLOR = vec4(a > 0.0 ? drawn.rgb * lit / a : vec3(0.0), a * shown);
}
