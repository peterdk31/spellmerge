// SPDX-License-Identifier: GPL-3.0-or-later
// The game's liquids, worked out and never painted, from what the sea along a shore (surf.gdshader) is made of. Each
// is a set of numbers and colours (`Liquid`) on the same few pieces, and each is told by its shape and its movement as
// well as its colour (docs/STYLE.md: colour never alone):
// - water: a thin line all round its bank, darker inward, a net of light drifting on its bed, rings where it is touched;
// - oil: black, a thick round edge that shines on the side toward the light and is dark on the other, a slow film;
// - what heals: brighter inward, as if lit from below, bubbles rising in it and opening into rings;
// - burning oil: the black oil showing between patches of fire that run up it.
// A liquid brings its own place (`p`, world px, by the middle of an art pixel), how far in from its bank that is and its
// own clock; nothing here reads a texture, a uniform or TIME, so it costs only what is called and holds still when the
// clock does.
//
// - `water_noise`, `water_hash`: the grain and the slow shapes under all of it.
// - `water_threads`: how near a place is to the net of light on the bed (0: on a thread), drifting.
// - `water_net`: the same net by true distance, for small waters seen close.
// - `water_shelf`: a depth in whole steps, a pixel's step dealt by the grain, each edge its own slow line.
// - `water_ring`: a ring running out from where something touched it.
// - `water_mirror`: a light lying in it, broken in rows as the ripples pass.
// - `still_liquid`: a clear liquid lying still; `thick_liquid`: a heavy one; `burning_liquid`: one alight.
#ifndef LIQUID_INC
#define LIQUID_INC

// A liquid lying still. Every colour's alpha is how much of the floor under it that depth hides.
struct Liquid {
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
	// How many bubbles rise in it (0: none, 1: one a cell of 13 px at a time).
	float bubbles;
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

// How far (px) `p` lies from the nearest thread of a net like `water_threads`': true px, however wide its meshes,
// for water seen close, where the sea's broad patches of light would lie as blots.
float water_net(vec2 p, float t, float sway, float mesh) {
	// Bent often, and each net turned its own way: a thread along the noise's own rows would lie ruler straight.
	vec2 q = p + sway * vec2(water_noise(p * 0.085 + t * 0.10), water_noise(p * 0.085 + 40.0 - t * 0.08));
	q = vec2(0.87 * q.x + 0.5 * q.y, 0.87 * q.y - 0.5 * q.x);
	vec3 one = water_slope(q * mesh);
	vec3 two = water_slope(vec2(q.x - 0.7 * q.y, q.y + 0.7 * q.x) * mesh * 1.1 + 90.0);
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

// A bubble at `p`: 0 none, 1 its inside, 2 its skin, or the ring it opens into. One at most in a cell of 13 px, each in
// its own time: it swells as it rises and opens at the surface.
float liquid_bubble(vec2 p, float t, float share) {
	vec2 cell = floor(p / 13.0);
	float own = water_hash(cell + 7.0);
	float beat = t / (2.4 + 1.8 * own) + own * 9.0;
	float turn = floor(beat);
	float life = beat - turn;
	vec2 spot = vec2(water_hash(cell + turn * 3.1 + 1.0), water_hash(cell + turn * 5.7 + 20.0));
	if (water_hash(cell + turn * 1.7 + 50.0) > share) {
		return 0.0;
	}
	vec2 off = p - (cell + 0.36 + 0.28 * spot) * 13.0 + vec2(0.0, 3.0 * min(life, 0.7) - 1.0);
	if (life < 0.7) {
		float in_from = 0.4 + 2.0 * life / 0.7 - length(off);
		return in_from < 0.0 ? 0.0 : (in_from < 0.75 ? 2.0 : 1.0);
	}
	float open = (life - 0.7) / 0.3;
	return abs(length(off * vec2(1.0, 1.25)) - 2.4 - 2.2 * open) < 0.5 * (1.0 - open) ? 2.0 : 0.0;
}

// A clear liquid at `p`, `down` px in from its bank (from 0; past `reach` all alike), at its clock `t`.
vec4 still_liquid(vec2 p, float down, Liquid w, float t) {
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
	if (w.thread > 0.0) {
		float threads = water_net(p, t, 8.0, w.mesh);
		if (threads < w.thread * (4.4 * lap - 1.15) * smoothstep(0.0, w.shelf * 2.0, down)) {
			colour = vec4(mix(colour.rgb, w.light.rgb, w.light.a), max(colour.a, w.light.a));
		}
	}
	if (w.bubbles > 0.0 && down > 2.0) {
		float bubble = liquid_bubble(p, t, w.bubbles);
		if (bubble > 0.5) {
			colour = vec4(mix(colour.rgb, w.rim.rgb, bubble > 1.5 ? 0.95 : 0.4), max(colour.a, 0.9));
		}
	}
	return colour;
}

// A heavy liquid at `p`, `down` px in from its bank, `low` where that bank faces down or right (away from the light):
// its body `shade`, its middle tone `base`, its shine `light`; `lit` the light that falls on it (0 to 1) in the colour
// `warm`, which its shine takes. It stands up from the floor with a round edge and carries a slow film on its skin.
vec4 thick_liquid(vec2 p, float down, bool low, vec3 shade, vec3 base, vec3 light, float lit, vec3 warm, float t) {
	float grain = water_hash(floor(p * 2.0));
	vec3 body = mix(shade, base, 0.22);
	vec3 shine = mix(light, warm, 0.75 * lit);
	float lap = water_noise(p * 0.13 + vec2(-t * 0.05, t * 0.04));
	// The round edge: light runs along the side toward it, a dull line of it comes back on the other.
	if (down < 4.5) {
		if (!low) {
			if (down > 0.9 && down < 1.2 + 1.3 * smoothstep(0.25, 0.75, lap)) {
				return vec4(mix(shine, vec3(1.0), 0.35 * smoothstep(0.55, 0.8, lap)), 1.0);
			}
			return vec4(mix(base, body, clamp(floor(down + 0.8 * grain) / 4.0, 0.0, 1.0)), 1.0);
		}
		if (down < 1.6) {
			return vec4(shade * 0.7, 1.0);
		}
		if (down < 2.6 && lap > 0.42 - 0.3 * lit) {
			return vec4(mix(base, shine, 0.4 + 0.5 * lit), 1.0);
		}
		return vec4(body, 1.0);
	}
	// The film: a few bands of colour lying one inside the other like the rings of a tree, wandering slowly.
	vec2 q = p + 11.0 * vec2(water_noise(p * 0.035 + vec2(t * 0.045, 0.0)), water_noise(p * 0.035 + vec2(30.0, t * 0.035)));
	float hill = water_noise(q * 0.052 + vec2(0.0, -t * 0.03));
	float band = fract(hill * 4.0 + t * 0.02) + 0.05 * (grain - 0.5);
	float inside = smoothstep(4.5, 9.0, down);
	vec3 colour = body;
	if (hill > 0.42) {
		if (band < 0.16) {
			colour = mix(body, shine, 0.62 * inside);
		} else if (band < 0.34) {
			colour = mix(body, shine, 0.26 * inside);
		} else if (band < 0.46) {
			colour = mix(body, vec3(0.42, 0.22, 0.38), (0.5 + 0.2 * lit) * inside);
		} else if (band < 0.55) {
			colour = mix(body, vec3(0.16, 0.34, 0.42), (0.5 + 0.2 * lit) * inside);
		}
	}
	// A light lying on it: long, lying down, few.
	float gleam = water_noise(vec2(p.x * 0.055 + t * 0.05, p.y * 0.2 - 0.02 * p.x));
	if (gleam > 0.86 - 0.16 * lit) {
		colour = mix(colour, shine, 0.8);
	}
	return vec4(colour, 1.0);
}

// A liquid alight at `p`, `down` px in from its bank: the liquid itself (`black`) between patches of fire that run up
// it, hottest in their middle (`red`, `flame`, `gold`), thickest along the bank.
vec4 burning_liquid(vec2 p, float down, vec3 black, vec3 red, vec3 flame, vec3 gold, float t) {
	vec2 q = vec2(p.x + 5.0 * (water_noise(vec2(p.x * 0.08, p.y * 0.1 + t * 1.3)) - 0.5), p.y + t * 15.0);
	float heat = 0.58 * water_noise(q * vec2(0.19, 0.085)) + 0.42 * water_noise(q * vec2(0.46, 0.2) + vec2(9.0, t * 2.1));
	heat += 0.16 * (1.0 - smoothstep(0.0, 5.0, down)) + 0.05 * (water_hash(floor(p * 2.0)) - 0.5);
	return vec4(heat < 0.42 ? black : (heat < 0.53 ? red : (heat < 0.68 ? flame : gold)), 1.0);
}
#endif
