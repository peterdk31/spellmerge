// SPDX-License-Identifier: GPL-3.0-or-later
// The game's one water, worked out and never painted: what the sea along a shore (surf.gdshader) is made of, for
// every other water to share. A water brings its own place (`p`, world px, by the middle of an art pixel), how far in
// from its bank that is, its own colours and its own clock; nothing here reads a texture, a uniform or TIME, so it
// costs only what is called and holds still when the clock does.
//
// - `water_noise`, `water_hash`: the grain and the slow shapes under all of it.
// - `water_threads`: how near a place is to the net of light on the bed (0: on a thread), drifting.
// - `water_net`: the same net with threads of one width, for small waters.
// - `water_shelf`: a depth in whole steps, a pixel's step dealt by the grain, each edge its own slow line.
// - `still_water`: a pool lying still: its bright line at the bank, its bed deepening in steps, the net of light.
// - `water_ring`: a ring running out from where something touched it.
// - `water_mirror`: a light lying in it, broken in rows as the ripples pass.
#ifndef WATER_INC
#define WATER_INC

// A water lying still. Every colour's alpha is how much of the floor under it that depth hides.
struct StillWater {
	// The line where it meets its bank, the sheet inside that, the water from there on, and where it is deepest.
	vec4 rim;
	vec4 thin;
	vec4 shallow;
	vec4 deep;
	// The threads of light.
	vec4 light;
	// World px a step of its bed takes, and how far in from the bank (px) it is as deep as it gets.
	float shelf;
	float reach;
	// How wide the bank's line is (px), and half a thread's (px).
	float line;
	float thread;
	// The net's meshes to a pixel (0.062: the sea's), and how fast it all moves (1: the sea's shallows).
	float mesh;
	float calm;
};

float water_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float water_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(water_hash(cell), water_hash(cell + vec2(1.0, 0.0)), f.x), mix(water_hash(cell + vec2(0.0, 1.0)), water_hash(cell + vec2(1.0, 1.0)), f.x), f.y);
}

// How near `p` lies to a thread of the net of light, `sway` px bent by two slow noises at the clock `t`, its meshes
// `wide` and `fine` to a pixel.
float water_threads(vec2 p, float t, float sway, vec2 wide, vec2 fine) {
	vec2 q = p + sway * vec2(water_noise(p * 0.05 + t * 0.10), water_noise(p * 0.05 + 40.0 - t * 0.08));
	return min(abs(water_noise(q * wide) - 0.5), abs(water_noise(q * fine + 90.0) - 0.5));
}

// The noise at `p` (.x) and how steeply it runs there (.yz), of the same four corners.
vec3 water_slope(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = water_hash(cell);
	float b = water_hash(cell + vec2(1.0, 0.0));
	float c = water_hash(cell + vec2(0.0, 1.0));
	float e = water_hash(cell + vec2(1.0, 1.0));
	float k = a - b - c + e;
	return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y, du * (vec2(b - a, c - a) + k * u.yx));
}

// How far (px) `p` lies from the nearest thread of a net like `water_threads`', in true px
// however wide its meshes: for water seen close, where the sea's broad patches of light would lie as blots.
float water_net(vec2 p, float t, float sway, float mesh) {
	vec2 q = p + sway * vec2(water_noise(p * 0.05 + t * 0.10), water_noise(p * 0.05 + 40.0 - t * 0.08));
	vec3 one = water_slope(q * mesh);
	vec3 two = water_slope(q * mesh * 1.34 + 90.0);
	return min(abs(one.x - 0.5) / (length(one.yz) * mesh + 0.004), abs(two.x - 0.5) / (length(two.yz) * mesh * 1.34 + 0.004));
}

// `down` px deep in whole steps of `wide` px, `steps` of them from nothing to full (0 to 1).
float water_shelf(float down, float wide, float steps, float grain) {
	return clamp(floor(down / wide + 0.4 * grain) / steps, 0.0, 1.0);
}

// How bright the ring of a touch `age` s old is at `off` px from it (0 to 1): two crests running out to `reach` px,
// thinning as they go.
float water_ring(vec2 off, float age, float reach) {
	float last = 1.1;
	if (age < 0.0 || age > last) {
		return 0.0;
	}
	float far = length(off * vec2(1.0, 1.25));
	float along = age / last;
	float front = reach * (1.0 - (1.0 - along) * (1.0 - along));
	float crest = min(abs(far - front), abs(far - front * 0.55) + 0.3);
	return crest < 0.75 * (1.0 - along) + 0.22 ? 1.0 - along * 0.6 : 0.0;
}

// How far (px) the ripples carry a light at `p` aside: each row of art pixels its own way, more the farther below.
float water_mirror(vec2 p, float t, float sway) {
	return sway * (water_noise(vec2(p.x * 0.02, p.y * 0.42 - t * 0.7)) - 0.5) + 0.5 * sway * (water_noise(vec2(p.x * 0.05 + 30.0, p.y * 1.1 + t * 0.9)) - 0.5);
}

// Still water at `p`, `down` px in from its bank (from 0; past `reach` all alike), at its clock `t`.
vec4 still_water(vec2 p, float down, StillWater w, float t) {
	t *= w.calm;
	float grain = water_hash(floor(p * 2.0));
	// The bank's line, thinning and swelling along it, and broken where it is thinnest.
	float lap = water_noise(p * 0.11 + vec2(t * 0.22, -t * 0.17));
	if (down < w.line * (0.35 + 1.3 * lap)) {
		return w.rim;
	}
	// Its bed: each step's edge wanders.
	float bed = down + 5.0 * (water_noise(p * 0.075 + vec2(t * 0.05, 0.0)) - 0.5);
	vec4 colour = mix(w.thin, w.shallow, water_shelf(bed - w.line, w.shelf, 2.0, grain));
	colour = mix(colour, w.deep, water_shelf(bed - w.reach * 0.4, w.reach * 0.2, 3.0, grain));
	// The net of light, finer toward the bank, its threads swelling and breaking off along their way.
	float threads = water_net(p, t, 8.0, w.mesh);
	if (threads < w.thread * (4.4 * lap - 1.15) * smoothstep(0.0, w.shelf * 2.0, down)) {
		colour = vec4(mix(colour.rgb, w.light.rgb, w.light.a), max(colour.a, w.light.a));
	}
	return colour;
}
#endif
