// SPDX-License-Identifier: GPL-3.0-or-later
// The game's liquids, worked out and never painted: what the floor's (cover_flat.gdshader), the Pool card's
// (pool.gdshader), the puddle under a soaked body (soak_floor.gdshader) and the sea (surf.gdshader) are made of. A
// liquid is a set of numbers and colours (`liquid_set`, one row a kind) on the same few pieces, so a new one is a new
// row and no new shader. Each is told by its shape and its movement as well as its colour (docs/STYLE.md):
// - clear ones (`clear_liquid`): a thin crisp rim, brightest on the light's side, a soft darker middle, one or two slow
//   swells; what heals is lit from below and bubbles;
// - heavy ones (`thick_skin`, `thick_liquid`): nearly black, a round shoulder standing up from the floor, lit on the
//   light's side, a slow film of colour on it;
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
	// Its bank's line, the sheet inside that, the water from there on, where it is deepest, and the light on its swells.
	vec4 rim;
	vec4 thin;
	vec4 shallow;
	vec4 deep;
	vec4 glint;
	// How wide the line is (px), how far a step of its shallows takes, and how far in from the bank it is deepest.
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
	// Its body is brighter than a dim floor even where it is deepest, so it is found by its light alone.
	w.rim = vec4(mix(light, white, 0.85), 1.0);
	w.thin = vec4(light, 0.94);
	w.shallow = vec4(mix(base, light, 0.72), 0.94);
	w.deep = vec4(mix(base, light, 0.34), 0.95);
	w.glint = vec4(mix(light, white, 0.45), 0.95);
	w.line = 1.9;
	w.shelf = 1.6;
	w.reach = 12.0;
	w.swell = 1.0;
	w.calm = 1.0;
	w.bubbles = 0.0;
	if (kind == LIQUID_CLEAR) {
		// Thin: bright ground is seen through it.
		w.rim = vec4(light, 0.95);
		w.thin = vec4(light, 0.42);
		w.shallow = vec4(base, 0.5);
		w.deep = vec4(base, 0.72);
		w.glint = vec4(light, 0.7);
	} else if (kind == LIQUID_MEND) {
		// Lit from below: dark inside its rim, brightest in its middle.
		w.rim = vec4(mix(light, white, 0.4), 0.95);
		w.thin = vec4(mix(shade, base, 0.7), 0.94);
		w.shallow = vec4(mix(base, light, 0.25), 0.95);
		w.deep = vec4(mix(base, light, 0.85), 0.97);
		w.line = 1.2;
		w.reach = 8.0;
		w.swell = 0.0;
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
	float grain = water_hash(floor(p * 2.0));
	// One slow noise bends its line and its bed. The line is whole toward the light, thin and dim on the other side.
	float lap = water_noise(p * 0.09 + vec2(t * 0.16, -t * 0.12));
	if (down < w.line * (0.6 + 0.45 * faces + 0.6 * lap)) {
		return mix(w.thin, w.rim, clamp(0.8 + 0.5 * faces, 0.5, 1.0));
	}
	// Its bed sinks in soft steps, dealt by the grain; the side toward the light stands steeper.
	float bed = down + 4.0 * (lap - 0.5) + 0.8 * faces;
	vec4 colour = mix(w.thin, w.shallow, water_shelf(bed - w.line, w.shelf, 2.0, grain));
	colour = mix(colour, w.deep, water_shelf(bed - w.reach * 0.4, w.reach * 0.2, 3.0, grain));
	if (w.swell > 0.0) {
		// Slow swells on its skin, lying a little aslant, one or two in a puddle, each ending before the bank.
		vec2 q = p + vec2(0.0, 11.0 * lap + 0.22 * p.x);
		float lift = water_noise(vec2(q.x * 0.03 + t * 0.03, q.y * 0.075 - t * 0.1)) - 0.45 * (1.0 - smoothstep(3.0, 11.0, down)) + 0.05 * (grain - 0.5);
		if (lift > 0.56) {
			colour = liquid_lay(colour, w.glint, (lift > 0.7 ? 0.72 : (lift > 0.63 ? 0.45 : 0.2)) * w.swell);
		}
	}
	if (w.bubbles > 0.0 && down > 2.0) {
		float bubble = liquid_bubble(p, t, w.bubbles);
		if (bubble > 0.5) {
			colour = liquid_lay(colour, w.rim, bubble > 1.5 ? 0.95 : 0.4);
		}
	}
	return colour;
}

// A place on a heavy liquid's skin before any light falls on it: its colour, how much it shines (0 to 1), how much more it
// does in a full light, and how white that shine is. Asked first, so a caller reads the light only where it shows.
struct Skin {
	vec3 body;
	float shine;
	float in_light;
	float white;
};

// How wide a heavy liquid's round shoulder is (px), and the two colours of the film on it (Void's and Ice's shadows,
// docs/STYLE.md).
const float THICK_SHOULDER = 7.0;
const vec3 THICK_FILM_WARM = vec3(0.29, 0.078, 0.314);
const vec3 THICK_FILM_COLD = vec3(0.122, 0.439, 0.502);

// The skin of the heavy liquid of `shade` and `base`: it stands up from the floor, so its bank is a round shoulder, lit
// where it faces the light and dark where it turns away, and a slow film lies on top.
Skin thick_skin(vec2 p, float down, float faces, vec3 shade, vec3 base, float t) {
	float grain = water_hash(floor(p * 2.0));
	float lap = water_noise(p * 0.13 + vec2(-t * 0.05, t * 0.04));
	Skin skin = Skin(mix(shade, base, 0.2), 0.0, 0.0, 0.0);
	if (down < THICK_SHOULDER) {
		// How the shoulder is turned: at its foot all the way out, level at its top.
		float turned = faces * sqrt(1.0 - down / THICK_SHOULDER) + 0.1 * (grain - 0.5) + 0.25 * (lap - 0.5);
		if (down < 0.8) {
			return Skin(shade * 0.55, 0.0, 0.0, 0.0);
		}
		if (faces > 0.25 && abs(down - 2.4) < 0.4 + 1.1 * (faces - 0.25) * lap) {
			return Skin(base, 1.0, 0.0, 0.35);
		}
		if (faces < -0.35 && abs(down - 1.7) < 0.5 && lap > 0.3) {
			// What the floor throws back onto the side turned away.
			return Skin(base, 0.35, 0.5, 0.0);
		}
		if (turned > 0.28) {
			return Skin(base, turned > 0.55 ? 0.55 : 0.15, 0.3, 0.0);
		}
		if (turned < -0.3) {
			return Skin(shade * 0.7, 0.0, 0.0, 0.0);
		}
	}
	// The film: a few bands of colour one inside the other, wandering slowly.
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p + 16.0 * lap;
	float hill = water_noise(q * vec2(0.034, 0.05) + vec2(t * 0.02, -t * 0.03));
	float band = fract(hill * 4.0 + t * 0.02) + 0.05 * (grain - 0.5);
	float inside = smoothstep(4.0, 9.0, down);
	if (hill > 0.42) {
		if (band < 0.34) {
			skin.shine = (band < 0.16 ? 0.55 : 0.24) * inside;
			skin.in_light = 0.35 * inside;
		} else if (band < 0.55) {
			skin.body = mix(skin.body, band < 0.46 ? THICK_FILM_WARM : THICK_FILM_COLD, 0.4 * inside);
		}
	}
	// A light lying on it: long, lying down, few, and broader the more light there is.
	float gleam = water_noise(vec2(p.x * 0.055 + t * 0.05, p.y * 0.2 - 0.02 * p.x));
	if (gleam > 0.68) {
		skin.shine = gleam > 0.84 ? 0.8 : skin.shine;
		skin.in_light = 0.8;
	}
	return skin;
}

// The heavy liquid whose skin is `skin` and whose shine is `light`, in the light that falls on it: how much (`lit`, 0 to
// 1) and its colour (`warm`), which its shine takes.
vec3 thick_liquid(Skin skin, vec3 light, float lit, vec3 warm) {
	return mix(skin.body, mix(mix(light, warm, 0.8 * lit), vec3(1.0), skin.white), min(skin.shine + skin.in_light * lit, 1.0));
}

// The heavy liquid under its own flames, of the fire's `shade` and `base`: black, its round edge glowing with them.
vec3 burning_oil(float down, float faces, vec3 shade, vec3 base) {
	vec3 black = shade * vec3(0.24, 0.2, 0.26);
	if (down < 1.0) {
		return mix(shade, base, 0.35);
	}
	return down < 2.0 + 1.2 * max(faces, 0.0) ? shade : (down < 4.5 ? mix(black, shade, 0.4) : black);
}

// The flames standing on a burning liquid: fires of joined tongues, never in rows: the floor is dealt in blocks of
// LIQUID_FLAME px, those of a column at a height of their own, and each holds one big fire or a middling one with two
// little ones beside it, each somewhere in its part. None reaches out of its part, so a place is asked for one only.
// `liquid_flame_foot` is where the fire a place may lie in stands (.xy), its size (.z) and a number of its own (.w);
// `liquid_flame` how the place lies in it: 0 outside it, else 1 its tips to 4 its foot.
const vec2 LIQUID_FLAME = vec2(22.0, 25.0);
// The room a fire of size 1 needs, how high it stands over its foot at most, and how far under it it is round (px).
const vec2 LIQUID_FLAME_ROOM = vec2(11.6, 17.0);
const float LIQUID_FLAME_HIGH = 14.6;
const float LIQUID_FLAME_ROUND = 2.2;
// The highest any stands (px): a cell of the floor, whose flames are looked for a cell up and no more
// (cover_flat.gd, `FLAMES`). A big one grows wide instead.
const float LIQUID_FLAME_MOST = 16.0;

// A smooth wave, 0 to 1 and back in one turn of `x`: a sine's look for a few steps (a flame is asked for at every pixel of a
// fire).
vec3 liquid_waves(vec3 x) {
	x = abs(fract(x) * 2.0 - 1.0);
	return x * x * (3.0 - 2.0 * x);
}

vec4 liquid_flame_foot(vec2 p) {
	float column = floor(p.x / LIQUID_FLAME.x);
	float off = LIQUID_FLAME.y * fract(column * 0.382 + 0.3 * water_hash(vec2(column, 5.0)));
	float row = floor((p.y + off) / LIQUID_FLAME.y);
	vec2 block = vec2(column, row) * LIQUID_FLAME - vec2(0.0, off);
	vec2 at = p - block;
	float own = water_hash(vec2(column, row) + 29.0);
	vec2 from = vec2(0.0);
	vec2 part = LIQUID_FLAME;
	if (own > 0.42) {
		// A middling one, and on one side of it two little ones, one over the other.
		float little = 0.4 * LIQUID_FLAME.x;
		bool on_left = fract(own * 13.0) < 0.5;
		bool in_little = on_left ? at.x < little : at.x >= LIQUID_FLAME.x - little;
		part.x = in_little ? little : LIQUID_FLAME.x - little;
		from.x = in_little == on_left ? 0.0 : LIQUID_FLAME.x - part.x;
		own = fract(own * 41.0 + (in_little ? 0.37 : 0.0));
		if (in_little) {
			part.y = 0.5 * LIQUID_FLAME.y;
			from.y = at.y >= part.y ? part.y : 0.0;
			own = fract(own + (from.y > 0.0 ? 0.53 : 0.0));
		}
	}
	vec2 fits = part / LIQUID_FLAME_ROOM;
	float grade = min(fits.x, fits.y);
	vec2 spare = part - grade * LIQUID_FLAME_ROOM;
	vec2 foot = vec2(0.5 * part.x + spare.x * (fract(own * 17.0) - 0.5), part.y - grade * LIQUID_FLAME_ROUND - spare.y * fract(own * 29.0));
	return vec4(block + from + foot, grade, own);
}

// `foot`: `liquid_flame_foot`'s of `p`; `tall`: how much of its height the fire has there (0 to 1).
float liquid_flame(vec2 p, vec4 foot, float tall, float t) {
	vec2 at = (p - foot.xy) / foot.z;
	float rise = -at.y;
	float own = foot.w;
	vec3 owns = fract(own * vec3(7.3, 23.7, 61.1));
	// They burn in clumps that wander over the liquid, a few no more than a low lick; each tongue dies down and comes up
	// again in its own time and flickers; and one slow draught bends them all, more the higher.
	vec3 slow = liquid_waves(vec3(foot.x * 0.0155 + foot.y * 0.0065 + t * 0.045, foot.y * 0.018 - foot.x * 0.0086 + t * 0.03, t * 0.11 + foot.x * 0.0026));
	vec3 life = liquid_waves(t * (0.13 + 0.12 * owns) + owns.yzx * 9.0);
	vec3 beat = liquid_waves(t * (0.9 + 0.7 * owns) + owns.zxy * 5.0);
	float grown = clamp(0.5 * (slow.x + slow.y) + 0.95 * own, 0.22, 1.0);
	float highest = min(LIQUID_FLAME_HIGH, LIQUID_FLAME_MOST / foot.z);
	vec3 high = highest * tall * grown * vec3(0.75 + 0.25 * owns.x, 0.2 + 0.5 * owns.y, 0.2 + 0.5 * owns.z) * (0.6 + 0.4 * life) * (0.82 + 0.18 * beat);
	float over = max(rise, 0.0);
	float bend = (4.4 * slow.z - 1.6) * over * over / (LIQUID_FLAME_HIGH * LIQUID_FLAME_HIGH);
	float x = at.x - (owns.y - 0.5) - bend;
	vec3 off = abs(x - vec3(0.0, -2.5 - 0.8 * owns.z, 2.5 + 0.8 * owns.x) * (0.3 + 0.7 * grown * tall) - 0.7 * (beat.yzx - 0.5) * over / LIQUID_FLAME_HIGH);
	// A round foot, hollow flanks and a long tip.
	vec3 left = clamp(1.0 - over / max(high, 0.01), 0.0, 1.0);
	float round_foot = sqrt(clamp(1.0 + min(rise, 0.0) / LIQUID_FLAME_ROUND, 0.0, 1.0));
	vec3 wide = vec3(2.7, 2.0, 2.0) * min(high * vec3(0.11, 0.19, 0.19) + 0.15, 1.0) * left * (0.5 + 0.5 * left) * round_foot;
	vec3 in_from = min(wide - off, step(over, high - 0.5) * 9.0);
	float most = max(in_from.x, max(in_from.y, in_from.z));
	if (most <= 0.0) {
		return 0.0;
	}
	// Hottest low in the thick of it.
	return clamp(floor(0.9 + 0.9 * most + (in_from.x > 0.0 ? 2.2 * left.x * min(high.x * 0.12, 1.0) : 0.9 * max(left.y, left.z))), 1.0, 4.0);
}

// A flame's shade by its `heat` (`liquid_flame`'s): the spark's pale yellow low in it, through the fire's `light` to its `base`
// at its tip.
vec3 flame_shade(float heat, vec3 base, vec3 light, vec3 spark) {
	return heat > 3.5 ? spark : (heat > 2.5 ? mix(light, spark, 0.5) : (heat > 1.5 ? light : base));
}
#endif
