// SPDX-License-Identifier: GPL-3.0-or-later
// The game's liquids, worked out and never painted, from what the sea along a shore (surf.gdshader) is made of. Each
// is a set of numbers and colours (`Liquid`) on the same few pieces, and each is told by its shape and its movement as
// well as its colour (docs/STYLE.md: colour never alone):
// - water: a crisp line along its bank, brightest toward the light, darker inward, slow swells, rings where it is touched;
// - oil: black, a round shoulder that shines on the side toward the light and is dark on the other, a slow film;
// - what heals: brighter inward, as if lit from below, bubbles rising in it and opening into rings;
// - burning oil: the black oil between rows of low flames, white-hot at the foot.
// A liquid brings its own place (`p`, world px, by the middle of an art pixel), how far in from its bank that is and its
// own clock; nothing here reads a texture, a uniform or TIME, so it costs only what is called and holds still when the
// clock does.
//
// - `water_noise`, `water_hash`: the grain and the slow shapes under all of it.
// - `water_threads`: how near a place is to the net of light on the bed (0: on a thread), drifting.
// - `water_net`: a net whose every mesh closes, by true distance, for small waters seen close; `water_swell`: slow swells.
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
	// Which way its bank faces here: 1 toward the light (up left), -1 away from it, 0 where nobody can tell.
	float facing;
	// How much of its skin the slow swells lift into the light (0: none).
	float swell;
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

// How far (px) `p` lies from the nearest thread of a net whose every mesh closes, about 1 / `mesh` px across, for water
// seen close: the borders between slowly wandering points.
float water_net(vec2 p, float t, float mesh) {
	vec2 q = p * mesh + 0.5 * vec2(water_noise(p * mesh * 0.9 + t * 0.07), water_noise(p * mesh * 0.9 + 40.0 - t * 0.06));
	vec2 cell = floor(q);
	float near = 9.0;
	float next = 9.0;
	for (int k = 0; k < 9; k++) {
		vec2 at = cell + vec2(float(k % 3), float(k / 3)) - 1.0;
		float own = water_hash(at);
		vec2 off = at + 0.5 + 0.36 * vec2(sin(t * 0.5 + own * 40.0), cos(t * 0.41 + own * 71.0)) - q;
		float d = dot(off, off);
		if (d < near) {
			next = near;
			near = d;
		} else if (d < next) {
			next = d;
		}
	}
	return (sqrt(next) - sqrt(near)) * 0.6 / mesh;
}

// The long slow swells on a small water's skin (0 to 1): lying down, drifting toward whoever looks.
float water_swell(vec2 p, float t) {
	float bow = 5.0 * water_noise(vec2(p.x * 0.035 + 3.0, t * 0.05));
	return water_noise(vec2(p.x * 0.024 + t * 0.03, (p.y + bow) * 0.125 - t * 0.16));
}

// `down` px deep in whole steps of `wide` px, `steps` of them from nothing to full (0 to 1).
float water_shelf(float down, float wide, float steps, float grain) {
	return clamp(floor(down / wide + 0.4 * grain) / steps, 0.0, 1.0);
}

// How bright the ring of a touch `age` s old is at `off` px from it (0 to 1): one crest running out to `reach` px,
// thinning and fading as it goes.
float water_ring(vec2 off, float age, float reach) {
	float last = 1.1;
	if (age < 0.0 || age > last) {
		return 0.0;
	}
	float along = age / last;
	float front = reach * (1.0 - (1.0 - along) * (1.0 - along));
	return abs(length(off * vec2(1.0, 1.25)) - front) < 0.7 * (1.0 - along) + 0.2 ? 0.7 * (1.0 - along) : 0.0;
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
	// The bank's line: crisp and whole on the side toward the light, thin and dim on the other.
	float lap = water_noise(p * 0.11 + vec2(t * 0.22, -t * 0.17));
	float wide = w.line * (0.75 + 0.45 * w.facing + 0.5 * (lap - 0.5));
	if (down < wide) {
		return mix(w.thin, w.rim, clamp(0.72 + 0.5 * w.facing, 0.45, 1.0));
	}
	// Its bed: each step's edge wanders. The side toward the light stands steeper, so its shade lies there.
	float bed = down + 3.5 * (water_noise(p * 0.075 + vec2(t * 0.05, 0.0)) - 0.5) + 0.8 * w.facing;
	vec4 colour = mix(w.thin, w.shallow, water_shelf(bed - w.line, w.shelf, 2.0, grain));
	colour = mix(colour, w.deep, water_shelf(bed - w.reach * 0.4, w.reach * 0.2, 3.0, grain));
	if (w.swell > 0.0) {
		float lift = water_swell(p, t) + 0.03 * (grain - 0.5);
		if (lift > 0.58 && down > w.line + 1.0) {
			colour = mix(colour, w.light, (lift > 0.68 ? 0.8 : 0.35) * w.swell);
		}
	}
	// The net of light: every mesh closes, and it is brightest over the shallows.
	if (w.thread > 0.0) {
		float shows = w.light.a * (1.0 - 0.6 * smoothstep(w.reach * 0.3, w.reach, down)) * smoothstep(0.0, w.shelf, down - w.line);
		if (water_net(p, t, w.mesh) < w.thread * (0.6 + 0.9 * lap)) {
			colour = vec4(mix(colour.rgb, w.light.rgb, shows), max(colour.a, shows));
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

// A heavy liquid at `p`, `down` px in from its bank, which faces `facing` there (`Liquid.facing`): its body `shade`, its
// middle tone `base`, its shine `light`; `lit` the light that falls on it (0 to 1) in the colour `warm`, which its shine
// takes. It stands up from the floor: its bank is a round shoulder, lit where it faces the light and dark where it turns
// away, and a slow film lies on its skin.
vec4 thick_liquid(vec2 p, float down, float facing, vec3 shade, vec3 base, vec3 light, float lit, vec3 warm, float t) {
	float grain = water_hash(floor(p * 2.0));
	vec3 body = mix(shade, base, 0.22);
	vec3 shine = mix(light, warm, 0.75 * lit);
	float lap = water_noise(p * 0.13 + vec2(-t * 0.05, t * 0.04));
	const float SHOULDER = 7.0;
	if (down < SHOULDER) {
		// How the shoulder is turned: at its foot all the way out, level at its top.
		float turned = facing * sqrt(1.0 - down / SHOULDER) + 0.1 * (grain - 0.5) + 0.25 * (lap - 0.5);
		if (down < 0.8) {
			return vec4(shade * 0.55, 1.0);
		}
		if (facing > 0.25 && abs(down - 2.4) < 0.4 + 1.1 * (facing - 0.25) * lap) {
			return vec4(mix(shine, vec3(1.0), 0.45), 1.0);
		}
		if (facing < -0.35 && abs(down - 1.7) < 0.5 && lap > 0.3 - 0.3 * lit) {
			// What the floor throws back onto the side turned away.
			return vec4(mix(base, shine, 0.35 + 0.5 * lit), 1.0);
		}
		if (turned > 0.55) {
			return vec4(mix(base, shine, 0.55 + 0.3 * lit), 1.0);
		}
		if (turned > 0.28) {
			return vec4(mix(base, shine, 0.15 + 0.3 * lit), 1.0);
		}
		if (turned < -0.3) {
			return vec4(shade * 0.7, 1.0);
		}
	}
	// The film: a few bands of colour lying one inside the other like the rings of a tree, wandering slowly.
	vec2 q = p + 11.0 * vec2(water_noise(p * 0.035 + vec2(t * 0.045, 0.0)), water_noise(p * 0.035 + vec2(30.0, t * 0.035)));
	float hill = water_noise(q * 0.052 + vec2(0.0, -t * 0.03));
	float band = fract(hill * 4.0 + t * 0.02) + 0.05 * (grain - 0.5);
	float inside = smoothstep(4.0, 9.0, down);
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

// A low flame at `p`, of those standing in columns `wide` px apart, one above another at most every `tall` px, each column
// at its own height; `t` its clock: how far up it `p` is (0 its foot, 1 its tip), or -1 beside it. Each burns down and
// up again in its own time, licking aside, and comes up elsewhere.
float low_flame(vec2 p, float wide, float tall, float t, float salt) {
	float at = floor(p.x / wide);
	float y = p.y / tall + water_hash(vec2(at, salt)) * 7.0;
	float row = floor(y);
	float own = water_hash(vec2(at, row + salt));
	float beat = t * (0.7 + 0.6 * own) + own * 20.0;
	float turn = floor(beat);
	if (water_hash(vec2(at + turn * 3.0, row + salt + 5.0)) < 0.3) {
		return -1.0;
	}
	float life = beat - turn;
	float height = (0.5 + 0.45 * own) * smoothstep(0.0, 0.25, life) * (1.0 - smoothstep(0.7, 1.0, life)) * (0.85 + 0.15 * sin(t * 17.0 + own * 60.0));
	float along = (1.0 - (y - row)) / max(height, 0.01);
	if (along > 1.0 || height < 0.12) {
		return -1.0;
	}
	float lick = wide * 0.3 * along * sin(t * 7.0 + own * 30.0 - along * 2.6);
	float off = abs(p.x - (at + 0.5 + 0.2 * (own - 0.5)) * wide - lick);
	return off < wide * 0.42 * pow(1.0 - along, 0.75) * min(0.6 + along * 2.5, 1.0) ? along : -1.0;
}

// A liquid alight at `p`, `down` px in from its bank: the liquid itself (`black`), a low light on it round the foot of
// each flame, and rows of low flames standing on it, white-hot at the foot (`gold`, `flame`, their tips `red`).
vec4 burning_liquid(vec2 p, float down, vec3 black, vec3 red, vec3 flame, vec3 gold, float t) {
	float burns = -1.0;
	burns = max(burns, low_flame(p, 5.0, 13.0, t, 3.0));
	if (burns < 0.0) {
		burns = low_flame(p + vec2(2.5, 0.0), 4.0, 9.0, t, 11.0);
	}
	if (burns >= 0.0) {
		return vec4(burns < 0.2 ? mix(gold, vec3(1.0, 0.97, 0.86), 0.7) : (burns < 0.42 ? gold : (burns < 0.72 ? flame : mix(red, flame, 0.4))), 1.0);
	}
	float ember = water_noise(p * 0.2 + vec2(0.0, t * 0.8)) + 0.08 * (water_hash(floor(p * 2.0)) - 0.5) + 0.12 * (1.0 - smoothstep(0.0, 3.0, down));
	return vec4(ember > 0.8 ? mix(black, red, 0.5) : (ember > 0.66 ? mix(black, red, 0.2) : black), 1.0);
}
#endif
