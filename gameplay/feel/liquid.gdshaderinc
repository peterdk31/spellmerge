// SPDX-License-Identifier: GPL-3.0-or-later
// The game's liquids, worked out and never painted: what the floor's (cover_flat.gdshader), the Pool card's
// (pool.gdshader), the puddle under a soaked body (soak_floor.gdshader) and the sea (surf.gdshader) are made of. A
// liquid is a set of numbers and colours (`liquid_set`, one row a kind) on the same few pieces, so a new one is a new
// row and no new shader. Each is told by its shape and its movement as well as its colour (docs/STYLE.md):
// - clear ones (`clear_liquid`): a crisp rim, brightest on the light's side, a bed that deepens in clear steps, one
//   broad soft glint inside the rim, slow swells; what heals is lit from below and bubbles;
// - heavy ones (`thick_liquid`): nearly black, a round edge standing up from the floor, lit on the light's side;
// - burning ones: a heavy one lit by its own fire, and flames that stand on it (`liquid_flame`).
//
// A liquid is asked for at a place (`p`, world px, the middle of an art pixel), `down` px in from its bank, where that
// bank `faces` (1 toward the light, -1 away from it), at its own clock `t`. Nothing here reads a texture, a uniform or
// TIME: it costs what is called and holds still when the clock does.
#ifndef LIQUID_INC
#define LIQUID_INC

// The kinds. The first are CoverState.FlatSurface's own numbers (core/base/cover_state.gd).
const int LIQUID_WATER = 1;
const int LIQUID_ICE = 2;
const int LIQUID_STEAM = 3;
const int LIQUID_OIL = 4;
const int LIQUID_FIRE = 5;
const int LIQUID_SCORCH = 6;
// The kinds no floor has yet: clear water over bright sand, and the Pool card's infusions.
const int LIQUID_CLEAR = 7;
const int LIQUID_MEND = 8;
const int LIQUID_SLUSH = 9;
const int LIQUID_VOID = 10;
const int LIQUID_CHARGED = 11;

// Toward the light, as all the art has it (docs/STYLE.md: from the upper left).
const vec2 LIQUID_LIGHT = vec2(-0.6, -0.8);

// A clear liquid. Every colour's alpha is how much of the floor under it that part hides.
struct Liquid {
	// Its bank's line toward the light and elsewhere, then its bed's steps and the light that lies on it.
	vec4 rim;
	vec4 lip;
	vec4 thin;
	vec4 shallow;
	vec4 deep;
	vec4 glint;
	// How wide the line is (px), and how far in its shallows and its middle begin.
	float line;
	float shelf;
	float reach;
	// How much its swells show (0: none), how fast it moves (1: water), and how many bubbles rise in it (0 to 1).
	float swell;
	float calm;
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

// How near `p` lies to a thread of the net of light on the sea's bed, `sway` px bent by two slow noises at the clock
// `t`, its meshes `wide` and `fine` to a pixel. For wide waters only: in a small one it breaks into loose squiggles.
float water_threads(vec2 p, float t, float sway, vec2 wide, vec2 fine) {
	vec2 q = p + sway * vec2(water_noise(p * 0.05 + t * 0.10), water_noise(p * 0.05 + 40.0 - t * 0.08));
	return min(abs(water_noise(q * wide) - 0.5), abs(water_noise(q * fine + 90.0) - 0.5));
}

// `down` px deep in whole steps of `wide` px, `steps` of them from nothing to full (0 to 1).
float water_shelf(float down, float wide, float steps, float grain) {
	return clamp(floor(down / wide + 0.4 * grain) / steps, 0.0, 1.0);
}

// How bright the ring of a touch is (0 to 1) `off` px from it, `along` its life (0 to 1), out to `reach` px: one soft
// crest, thinning as it runs.
float water_ring(vec2 off, float along, float reach) {
	float front = reach * (1.0 - (1.0 - along) * (1.0 - along));
	return (1.0 - along) * (1.0 - smoothstep(0.3, 1.3, abs(length(off) - front)));
}

// The numbers and colours of the clear liquid `kind`, from its material's three shades and white heat.
Liquid liquid_set(int kind, vec3 shade, vec3 base, vec3 light, vec3 white) {
	Liquid w;
	w.rim = vec4(mix(light, white, 0.8), 1.0);
	w.lip = vec4(mix(light, white, 0.2), 0.97);
	w.thin = vec4(mix(base, light, 0.85), 0.93);
	w.shallow = vec4(mix(base, light, 0.45), 0.95);
	w.deep = vec4(mix(base, shade, 0.3), 0.96);
	w.glint = vec4(mix(light, white, 0.7), 0.95);
	w.line = 1.0;
	w.shelf = 4.5;
	w.reach = 8.5;
	w.swell = 1.0;
	w.calm = 1.0;
	w.bubbles = 0.0;
	if (kind == LIQUID_CLEAR) {
		// Thin: bright ground is seen through it.
		w.rim = vec4(light, 0.95);
		w.lip = vec4(light, 0.75);
		w.thin = vec4(light, 0.42);
		w.shallow = vec4(base, 0.52);
		w.deep = vec4(base, 0.68);
		w.glint = vec4(light, 0.7);
		w.swell = 0.6;
	} else if (kind == LIQUID_MEND) {
		// Lit from below: dark at its bank, brightest in its middle.
		w.lip = vec4(light, 0.95);
		w.thin = vec4(mix(shade, base, 0.7), 0.94);
		w.shallow = vec4(mix(base, light, 0.25), 0.95);
		w.deep = vec4(mix(base, light, 0.8), 0.97);
		w.glint = vec4(mix(light, white, 0.5), 0.9);
		w.shelf = 2.6;
		w.reach = 5.0;
		w.bubbles = 0.9;
	} else if (kind == LIQUID_SLUSH) {
		// Half frozen: pale all through, hardly moving.
		w.deep = vec4(mix(base, light, 0.5), 0.92);
		w.calm = 0.15;
	} else if (kind == LIQUID_VOID) {
		w.shallow = vec4(shade, 0.94);
		w.deep = vec4(shade * 0.45, 0.97);
		w.bubbles = 0.4;
	} else if (kind == LIQUID_CHARGED) {
		w.calm = 3.0;
	}
	return w;
}

// A bubble at `p`: 0 none, 1 its inside, 2 its skin, or the ring it opens into. One at most in a cell of 13 px, each
// in its own time: it swells as it rises and opens at the surface. `share`: how many of the cells have one.
float liquid_bubble(vec2 p, float t, float share) {
	vec2 cell = floor(p / 13.0);
	float own = water_hash(cell + 7.0);
	float beat = t / (2.4 + 1.8 * own) + own * 9.0;
	float turn = floor(beat);
	float life = beat - turn;
	if (water_hash(cell + turn * 1.7 + 50.0) > share) {
		return 0.0;
	}
	vec2 spot = vec2(water_hash(cell + turn * 3.1 + 1.0), water_hash(cell + turn * 5.7 + 20.0));
	vec2 off = p - (cell + 0.36 + 0.28 * spot) * 13.0 + vec2(0.0, 3.0 * min(life, 0.7) - 1.0);
	if (life < 0.7) {
		float in_from = 0.4 + 2.0 * life / 0.7 - length(off);
		return in_from < 0.0 ? 0.0 : (in_from < 0.75 ? 2.0 : 1.0);
	}
	float open = (life - 0.7) / 0.3;
	return abs(length(off) - 2.4 - 2.2 * open) < 0.5 * (1.0 - open) ? 2.0 : 0.0;
}

// `over` laid on `under`: the colour as far as its alpha says, the floor hidden by whichever hides more.
vec4 liquid_lay(vec4 under, vec4 over, float share) {
	float much = over.a * share;
	return vec4(mix(under.rgb, over.rgb, much), max(under.a, much));
}

// The clear liquid `w`.
vec4 clear_liquid(vec2 p, float down, float faces, Liquid w, float t) {
	t *= w.calm;
	// One slow noise bends every line of it.
	float lap = water_noise(p * 0.09 + vec2(t * 0.16, -t * 0.12));
	if (down < w.line * (0.7 + 0.6 * lap) + 2.0 * max(faces, 0.0)) {
		return faces > 0.15 ? w.rim : w.lip;
	}
	float bed = down + 2.6 * (lap - 0.5);
	vec4 colour = bed < w.shelf ? w.thin : (bed < w.reach ? w.shallow : w.deep);
	// Slow swells where it is deep, each ending in a shape of its own before the bank.
	if (w.swell > 0.0 && down > 5.0) {
		float swell = water_noise(p * vec2(0.042, 0.07) + vec2(t * 0.11, 30.0 + t * 0.07));
		float shut = 0.3 * (1.0 - smoothstep(5.0, 13.0, down));
		if (swell > 0.46 + shut) {
			colour = liquid_lay(colour, w.shallow, (swell > 0.53 + shut ? 0.85 : 0.45) * w.swell);
		}
		if (swell > 0.62 + shut) {
			colour = liquid_lay(colour, w.glint, (swell > 0.67 + shut ? 0.85 : 0.4) * w.swell);
		}
	}
	// The glint: the light's own shape lying along the bank toward it, broad in its middle and thin at its ends.
	float broad = 3.4 * smoothstep(0.25, 0.85, faces + 0.35 * (lap - 0.5));
	float across = abs(down - 7.4 - 1.2 * (lap - 0.5));
	if (across < broad) {
		colour = liquid_lay(colour, w.glint, across < broad - 1.0 ? 0.85 : 0.4);
	}
	if (w.bubbles > 0.0 && down > 2.0) {
		float bubble = liquid_bubble(p, t, w.bubbles);
		if (bubble > 0.5) {
			colour = liquid_lay(colour, w.rim, bubble > 1.5 ? 0.95 : 0.4);
		}
	}
	return colour;
}

// Where a heavy liquid shines at `p` (.x: 0 nowhere to 1) and how much light must lie there for it to (.y): asked
// first, so a caller reads the light only where it shows.
vec2 thick_shine(vec2 p, float down, float faces, float t) {
	float lap = water_noise(p * 0.07 + vec2(-t * 0.05, t * 0.04));
	if (down < 4.5) {
		// Its round edge, lit along the side toward the light; a dull line of it comes back on the other.
		if (faces > 0.0) {
			float broad = 1.7 * smoothstep(0.0, 0.7, faces);
			return abs(down - 1.9) < broad ? vec2(abs(down - 1.9) < broad - 0.6 ? 1.0 : 0.55, 0.0) : vec2(0.0);
		}
		return abs(down - 1.7) < 0.6 * smoothstep(-0.2, -0.7, faces) ? vec2(0.4, 0.0) : vec2(0.0);
	}
	// A broad light lying on it, broader the more light there is.
	float gleam = lap + 0.16 * smoothstep(4.5, 9.0, down) * faces;
	if (gleam > 0.68) {
		return vec2(gleam > 0.74 ? 0.7 : 0.35, 0.0);
	}
	return gleam > 0.5 ? vec2(gleam > 0.56 ? 0.6 : 0.3, (0.68 - gleam) * 4.0) : vec2(0.0);
}

// The heavy liquid of `shade`, `base` and `light` there, `shine` as `thick_shine` has it, in the light that falls on
// it: how much (`lit`, 0 to 1) and its colour (`warm`), which its shine takes.
vec3 thick_liquid(float down, float faces, vec2 shine, vec3 shade, vec3 base, vec3 light, float lit, vec3 warm) {
	// It stands up from the floor: its side toward the light is paler, the far one its darkest.
	vec3 body = mix(shade, base, 0.12);
	if (down < 4.5) {
		float round_edge = 4.5 * smoothstep(-0.1, 0.6, faces);
		if (down < round_edge) {
			body = mix(shade, base, down < 0.75 * round_edge ? 0.7 : 0.35);
		} else if (down < 3.0 * smoothstep(0.1, -0.5, faces)) {
			body = shade * 0.62;
		}
	}
	float much = shine.x * (shine.y > 0.0 ? smoothstep(shine.y, shine.y + 0.25, lit) : 1.0);
	return mix(body, mix(light, warm, 0.85 * lit), much);
}

// The heavy liquid under its own flames, of the fire's `shade` and `base`: black, its round edge glowing with them.
vec3 burning_oil(float down, float faces, vec3 shade, vec3 base) {
	vec3 black = shade * vec3(0.24, 0.2, 0.26);
	if (down < 1.0) {
		return mix(shade, base, 0.35);
	}
	return down < 2.0 + 1.2 * max(faces, 0.0) ? shade : (down < 4.5 ? mix(black, shade, 0.4) : black);
}

// The flames standing on a burning liquid: in columns LIQUID_FLAME.x px wide, each cut into blocks LIQUID_FLAME.y px high
// at a height of its own, with one flame at most in a block and none ever out of it. So a place is asked for one flame
// only, and they stand in no rows. `liquid_flame_block` is the block a place lies in (.z: its column's height),
// `liquid_foot` where that block's flame stands, and `liquid_flame` how the place lies in it: 0 outside it, else 1 its
// tip to 4 its foot.
const vec2 LIQUID_FLAME = vec2(7.0, 15.0);
// How far under its foot's middle a flame is round (px), and the highest one stands over it.
const float LIQUID_FLAME_ROUND = 2.2;
const float LIQUID_FLAME_MOST = 12.5;

vec3 liquid_flame_block(vec2 p) {
	float column = floor(p.x / LIQUID_FLAME.x);
	float off = LIQUID_FLAME.y * water_hash(vec2(column, 5.0));
	return vec3(column, floor((p.y + off) / LIQUID_FLAME.y), off);
}

vec2 liquid_foot(vec3 block) {
	return vec2((block.x + 0.5) * LIQUID_FLAME.x, (block.y + 1.0) * LIQUID_FLAME.y - block.z - LIQUID_FLAME_ROUND);
}

// A smooth wave, 0 to 1 and back in one turn of `x`: a sine's look for a few steps (a flame is asked for at every pixel of a
// fire).
float liquid_wave(float x) {
	x = abs(fract(x) * 2.0 - 1.0);
	return x * x * (3.0 - 2.0 * x);
}

// `tall`: how much of its height it has now (0 to 1).
float liquid_flame(vec2 p, vec3 block, vec2 foot, float tall, float t) {
	vec2 off = p - foot;
	// They burn in clumps that wander over it, tallest in their middle, and leave it black between.
	float own = water_hash(block.xy + 29.0);
	float clump = 0.5 * (liquid_wave(foot.x * 0.016 + foot.y * 0.007 + t * 0.045) + liquid_wave(foot.y * 0.019 - foot.x * 0.009 + t * 0.03));
	float grown = clamp((clump + 0.4 * own) * 1.4, 0.0, 1.0);
	float beat = t * (0.8 + 0.5 * own) + own * 7.0;
	float high = tall * LIQUID_FLAME_MOST * (0.25 + 0.75 * grown) * (0.6 + 0.4 * liquid_wave(beat));
	float up = -off.y / max(high, 0.01);
	if (grown <= 0.0 || up < -0.18 || up > 1.0) {
		return 0.0;
	}
	// It leans over as it rises (never out of its column): a round foot, a hollow flank and a long tip.
	float lean = (2.2 * liquid_wave(beat * 0.6 - up * 0.5) - 1.1) * up;
	float left = 1.0 - max(up, 0.0);
	float half_wide = min(tall, 1.0) * (0.55 + 0.45 * grown) * (up < 0.1 ? 2.8 * sqrt(max(0.0, (up + 0.18) / 0.28)) : 2.8 * left * mix(left, 1.0, 0.45) + 0.25);
	float in_from = half_wide - abs(off.x - lean);
	// Hottest low in its middle.
	return in_from <= 0.0 ? 0.0 : clamp(floor(in_from * 1.1 + left * 2.8), 1.0, 4.0);
}

// A flame's shade by its `heat` (`liquid_flame`'s): the spark's pale yellow low in it, through the fire's `light` to its `base`
// at its tip.
vec3 flame_shade(float heat, vec3 base, vec3 light, vec3 spark) {
	return heat > 3.5 ? spark : (heat > 2.5 ? mix(light, spark, 0.5) : (heat > 1.5 ? light : base));
}
#endif
