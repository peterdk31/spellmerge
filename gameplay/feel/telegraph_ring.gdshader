// SPDX-License-Identifier: GPL-3.0-or-later
// A telegraph's landing ring (the owner, 2026-11-30; gameplay/feel/lanes.gd): drawn on a Sprite2D
// whose region is a square round the point where the cast winding up sets its caster down (a
// leap's landing), on the floor under the bodies. A dotted ring `ring_radius` pixels out, as wide
// as the landing strikes, with a faint wash inside it and a second ring that grows from the middle
// to the edge as `telegraph_progress` runs 0 to 1 over the wind-up (so when it comes reads); it
// stays whole, at 1, while its caster is in the air. Hot in the last part and at a lock's beat.
// A strike from the sky's ring (a thunderbolt's, `ring_cloud` 1) darkens inside as the wind-up runs:
// a cloud's shadow gathering over the spot (docs/milestones/thunderbolt.md).
//
// Its own small shader, as the lane's is (telegraph.gdshader, which says why), in the lane's look:
// the ramp of a material (docs/STYLE.md: enemy telegraphs use Fire colours), additive glow with
// premultiplied alpha, by whole pixels.
shader_type canvas_item;
render_mode blend_premul_alpha;

#include "res://core/projectiles/ground_glare.gdshaderinc"
#include "res://core/projectiles/full_hue.gdshaderinc"

uniform vec4 ramp_base : source_color = vec4(0.878, 0.349, 0.184, 1.0);
uniform vec4 ramp_light : source_color = vec4(1.0, 0.635, 0.235, 1.0);
uniform float ring_radius = 32.0;
// The side of the sprite's square region, pixels: the ring's middle is its middle.
uniform float ring_side = 72.0;
uniform float telegraph_progress = 0.0;
// 1 to 0 over a beat as the caster's aim locks (`lanes.gd`): the ring flashes hot.
uniform float telegraph_beat = 0.0;
// 1 for a strike from the sky: a cloud's shadow gathers inside the ring; 0 for none.
uniform float ring_cloud = 0.0;
// How strong the whole ring is: one crossing a dark hall's edge is drawn on the floor and over the dark.
uniform float ring_share = 1.0;
// How much of the round it strikes to either side of its way, and that way (radians; PI and more: all of it), for a blade
// that sweeps an arc: a wedge of the ring, its two sides dotted as its edge is.
uniform float ring_half = 3.2;
uniform float ring_way = 0.0;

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
	vec2 at = floor(UV / TEXTURE_PIXEL_SIZE) + vec2(0.5) - vec2(ring_side * 0.5);
	float far = length(at);
	float p = clamp(telegraph_progress, 0.0, 1.0);
	float beat = clamp(telegraph_beat, 0.0, 1.0);
	bool last = p >= 0.8;
	float edge = max(ring_radius, 2.0);
	// Dots about three pixels long round the edge: an even count of them, so none is double.
	float dots = 2.0 * max(floor(PI * edge / 3.0), 2.0);
	float along = min(floor((atan(at.y, at.x) + PI) / TAU * dots), dots - 1.0);
	float inner = edge * p;
	// How far inside the wedge's nearer side.
	float off = abs(mod(atan(at.y, at.x) - ring_way + PI, TAU) - PI);
	float inside = ring_half >= PI ? edge : far * sin(clamp(ring_half - off, -0.5 * PI, 0.5 * PI));
	if (inside < -0.75) {
		COLOR = vec4(0.0);
	} else if (inside < 0.75 && far < edge) {
		COLOR = (last || beat > 0.0 || mod(floor(far / 3.0), 2.0) < 1.0) ? vec4((last || beat > 0.0) ? hot : mid, 1.0) : vec4(0.0);
	} else if (abs(far - edge) < 0.75 && (last || beat > 0.0 || mod(along, 2.0) < 1.0)) {
		COLOR = vec4((last || beat > 0.0) ? hot : mid, 1.0);
	} else if (p > 0.0 && p < 1.0 && abs(far - inner) < 0.75) {
		// The ring closing on the edge: how long is left.
		COLOR = vec4(hi, 1.0);
	} else if (far < edge) {
		float lit = 0.05 + 0.1 * p + 0.4 * beat;
		// The cloud's shadow: deepest in the middle, lumpy, by whole pixels, as dark as the wind-up
		// has run.
		float d = far / edge;
		float lump = 0.8 + 0.2 * sin(at.x * 0.35 + at.y * 0.2) * sin(at.y * 0.3 - at.x * 0.15);
		float shade = clamp(ring_cloud, 0.0, 1.0) * p * (1.0 - d * d * d) * 0.85 * lump;
		float cover = 0.12 + 0.2 * p + 0.35 * beat;
		COLOR = mix(vec4(glow * lit * (1.0 - shade), shade), vec4(bright * cover * (1.0 - shade), max(cover, shade)), glare);
	} else {
		float out_by = max(1.0 - (far - edge) / 3.0, 0.0);
		COLOR = mix(vec4(glow * out_by * out_by * (0.05 + 0.1 * p + 0.4 * beat), 0.0), vec4(0.0), glare);
	}
	COLOR *= ring_share;
}
