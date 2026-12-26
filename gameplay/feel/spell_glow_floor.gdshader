// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_add, unshaded;

// A spell's light on the floor (spell_glow.gd, a prototype): one quad a light over the room's baked floor. The
// floor's own drawing is read as a height, so its joints, stones, tufts and cracks catch the light on the side
// that faces it, and the light runs out unevenly, by the ground, never on a circle. Under the room's dark (the
// apply rect multiplies it), so what it adds is made up for that dark.

#include "res://gameplay/feel/spell_glow.gdshaderinc"
#include "res://core/display/art_detail.gdshaderinc"

// The baked floor and where it lies in the world (its corner, one over its size); how strong here.
uniform sampler2D ground : filter_nearest, repeat_disable;
uniform vec4 ground_at;
uniform float strength = 1.0;
uniform float dark = 0.6;

varying flat int row;
varying vec2 at_world;

void vertex() {
	row = int(round(COLOR.r * 255.0));
	at_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec4 floor_at(vec2 p) {
	return textureLod(ground, (p - ground_at.xy) * ground_at.zw, 0.0);
}

float high(vec2 p) {
	return dot(floor_at(p).rgb, vec3(0.35, 0.5, 0.15));
}

// How near `q` (from the light, world px) lies to one of four jagged arms, by `seed` (0 to 1).
float glow_arms(vec2 q, float seed) {
	float r = length(q);
	float near = 0.0;
	for (int k = 0; k < 4; k++) {
		float who = float(k) * 7.0 + seed * 13.0;
		float turn = (float(k) + glow_hash(vec2(who, 3.0))) * 1.5708;
		vec2 d = vec2(cos(turn), sin(turn));
		float bend = max(dot(q, d), 0.0) / 10.0;
		float jag = mix(glow_hash(vec2(who, floor(bend))), glow_hash(vec2(who, floor(bend) + 1.0)), fract(bend)) - 0.5;
		float off = abs(dot(q, vec2(-d.y, d.x)) - jag * 13.0 * smoothstep(0.0, 14.0, r));
		float ends = 26.0 + 44.0 * glow_hash(vec2(who, 9.0));
		near = max(near, step(0.0, dot(q, d)) * smoothstep(1.1, 0.2, off) * smoothstep(ends, ends * 0.4, r));
	}
	return near;
}

void fragment() {
	vec2 p = art_centre(at_world);
	vec4 l0 = texelFetch(lights, ivec2(0, row), 0);
	vec4 l1 = texelFetch(lights, ivec2(1, row), 0);
	vec4 l2 = texelFetch(lights, ivec2(2, row), 0);
	vec4 l3 = texelFetch(lights, ivec2(3, row), 0);
	vec4 art = floor_at(p);
	if (art.a < 0.5 || l1.a <= 0.0) {
		discard;
	}
	float kind = way == 3 ? l2.y : 0.0;
	float reach = l2.x;
	// The nearest place on the light's wake: 0 at its head, 1 at its end.
	vec2 back = l0.zw - l0.xy;
	float along = way == 1 ? 0.0 : clamp(dot(p - l0.xy, back) / max(dot(back, back), 1.0), 0.0, 1.0);
	vec2 to = l0.xy + back * along - p;
	// A short wake is hardly one: it cools by how long it is, so no edge stands behind the head.
	along *= smoothstep(6.0, 100.0, length(back));
	to.y *= 1.2;
	float far = length(to);
	vec2 dir = to / max(far, 0.5);
	// Brighter ahead of it than beside it.
	float ahead = dot(-dir, l3.xy);
	float lean = way == 1 ? 1.0 : 1.0 + 0.45 * ahead * (1.0 - l2.w) * (1.0 - along);
	float wide = reach * lean * mix(1.0, 0.5, along);
	// The ground's height: its drawing, near and a little farther.
	float here = high(p);
	vec2 e = vec2(0.5, 0.0);
	vec2 fine = vec2(high(p + e.xy) - high(p - e.xy), high(p + e.yx) - high(p - e.yx));
	vec2 broad = vec2(high(p + e.xy * 5.0) - high(p - e.xy * 5.0), high(p + e.yx * 5.0) - high(p - e.yx * 5.0));
	vec2 grade = (fine + broad * 0.8) / (here + 0.035);
	// A painted shadow's edge is a long step between two flat sides, not a thing that stands up: it hardly counts.
	vec2 far_grade = vec2(high(p + vec2(5.0, 0.0)) - high(p - vec2(5.0, 0.0)), high(p + vec2(0.0, 5.0)) - high(p - vec2(0.0, 5.0))) / (here + 0.035);
	grade *= 1.0 - 0.8 * smoothstep(0.35, 0.9, length(far_grade));
	// The drawn ground is flat in places: a little roughness of its own, in patches.
	float rough = glow_noise(p / 6.3) * 0.3 + glow_noise(p / 17.0 + 31.0) * 0.7;
	grade += vec2(glow_noise(p / 2.3 + 7.0) - 0.5, glow_noise(p / 2.3 + 71.0) - 0.5) * 0.16;
	grade /= 1.0 + 0.8 * length(grade);
	float facing = -dot(grade, dir) * 1.6;
	// The light runs farther over what stands up and stops short in what lies low.
	float fall = clamp(1.0 - far / (wide * (0.7 + 0.8 * rough)), 0.0, 1.0);
	fall *= fall * (1.6 - 0.6 * fall);
	float caught;
	vec3 tint = l1.rgb;
	float cool = 1.0 - along;
	if (kind == 1.0) {
		// Fire: warm all round, tongues that lick outward, and embers left in the low places behind it.
		float lick = glow_noise(vec2(atan(dir.y, dir.x) * 2.2 + l2.z * 40.0, now * 3.4 + far * 0.03));
		fall *= 0.55 + 0.9 * lick;
		caught = 0.55 + 1.0 * clamp(facing, -0.4, 1.4);
		float low = smoothstep(0.02, -0.12, here - 0.25 * (high(p + vec2(3.0, 0.0)) + high(p - vec2(3.0, 0.0)) + high(p + vec2(0.0, 3.0)) + high(p - vec2(0.0, 3.0)))) + smoothstep(0.62, 0.85, glow_noise(p / 2.0));
		caught += low * along * 1.3 * glow_noise(p / 5.0 + now * 1.3);
		tint = mix(tint, vec3(1.0, 0.16, 0.03), along * 0.85);
	} else if (kind == 2.0) {
		// Frost: steady and thin; only what faces it catches it, as rime does, and here and there a glint.
		caught = 0.24 + 1.7 * smoothstep(0.08, 0.8, facing);
		float grain = glow_hash(floor(p * 2.0));
		caught += step(0.9945, grain) * 2.4 * (0.5 + 0.5 * sin(now * 2.6 + grain * 900.0));
		tint = mix(tint, vec3(0.8, 0.96, 1.0), 0.35);
		cool = mix(1.0, 0.0, along * along);
	} else if (kind == 3.0) {
		// Lightning: jagged arms that strike out over the ground, others at each beat, the old dying as the new come.
		float t = now * 9.0 + l2.z * 17.0;
		float arms = mix(glow_arms(p - l0.xy, floor(t) - 1.0 + l2.z * 90.0) * exp(-3.0 * fract(t)), glow_arms(p - l0.xy, floor(t) + l2.z * 90.0), smoothstep(0.0, 0.3, fract(t)));
		caught = 0.3 + 1.1 * clamp(facing, -0.2, 1.2) + arms * 3.2;
		tint = mix(tint, vec3(0.9, 0.95, 1.0), 0.4);
	} else if (way == 1) {
		caught = 0.1 + 0.75 * smoothstep(0.1, 0.9, facing);
	} else {
		caught = 0.45 + 1.25 * clamp(facing, -0.33, 1.4);
		tint = mix(tint, tint * vec3(1.0, 0.55, 0.45), along * 0.7);
	}
	// A hit's or a blast's light only catches on the ground's edges: evenly over the floor it would be a disc.
	caught *= mix(1.0, 0.15 + 0.6 * smoothstep(0.25, 1.0, facing), clamp(l2.w, 0.0, 1.0));
	float power = l1.a * fall * caught * mix(1.0, cool * cool * (3.0 - 2.0 * cool) * l3.z, along) * mix(glow_beat(l2.y, l2.z), 1.0, along);
	// The floor's own colour lit, and a little of the light itself off its wet and polished places.
	vec3 lit = tint * (art.rgb * 1.6 + 0.05) * power * strength / max(dark, 0.22);
	// A bright floor (sand by day) has little left to be lit with: tinted, never washed out.
	lit *= 1.0 - 0.75 * smoothstep(0.3, 0.8, here);
	COLOR = vec4(lit / (1.0 + 0.5 * max(lit.r, max(lit.g, lit.b))), 1.0);
}
