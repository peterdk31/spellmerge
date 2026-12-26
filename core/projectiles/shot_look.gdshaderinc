// SPDX-License-Identifier: GPL-3.0-or-later
// The look of a shot, flash or beam, shared by the shot shaders (core/README.md, "The shot
// shaders"): who it is (player ramp, zoom), its cards (the look bits and the kinds that give off
// particles), its ramp (white-hot, light, base, shadow and the glow) and the clock. Include
// `shot_palette.gdshaderinc` first.
//
// The instance data (the projectile manager's and Feel's batches):
//   custom data rgb  the core colour (the first infusion's tint; white for none)
//   custom data a    the kind and a code as 1 - (kind + code) / 16 (`coded_kind`, `coded_code`)
//   colour r         player + zoom x 4, as n / LOOK_CHANNEL: the shapes grow with the zoom while
//                    every line stays one pixel, so a bigger shot is bigger, never chunkier (255
//                    at most, LOOK_ZOOM_MAX: past the whole picture; Feel's flash shaders read
//                    their zoom from the row's transform instead, so no cue is capped in size)
//   colour g, b, a   the look, as n / LOOK_CHANNEL (ten bits a channel): one bit per layer kind
//                    (kind 1 is bit 0 of green, kind 11 bit 0 of blue, kind 21 bit 0 of alpha),
//                    every kind the shot's cards bring, and the flags (ENEMY_RAMP, EXACT, at the
//                    top). A colour channel keeps ten bits whole on both renderers (floats); one
//                    kept in bytes would not.
// A shader's vertex() works the look out once (`look_of`, `look_from_color`) and hands it to the
// fragments with SET_LOOK, so a pixel never does.
//
// THE PALETTE: every infusion shows, by default (the owner, 2026-11-08: "I would like this to be
// the case for all carriers/cards", and "hand each shader a palette of the colors it can use to
// render with"). A look's palette is every infusion on it, each as the palette material it is drawn
// in (`material_of`: its shadow, base and light in SHADES, `palette_shade`). A shader drawn per shot
// (a batch: bolts, runes, flashes, swings) has it from its look bits, which carry every
// infusion's layer, and the infusion table (core/spells/infusion_table.gd, the global uniform
// `infusion_tints`) that gives each layer's colour: `palette_of(core, bits, out materials)`, in
// vertex() (a texture read and a loop an infusion), the first the core colour's, then the others in
// layer order. A look drawn by a node of its own (the beam card, the slam's hammer) is handed its
// spell's infusions in slot order as a uniform array instead (`CompiledSpell.infusion_looks`: each
// tint and look kind), and makes the same materials from the tints.
// `look_of` uses the palette the default way, so a shader that does nothing shows every infusion of
// its palette (PALETTE_MOST; a fifth shows in the motes only), a ramp slot each: its light and base
// stay the first's, it cools into the second's (its shadow, the end of `ramp`), glows in the third's
// (the second's with two) and its white-hot core is the fourth's light whitened. A shader that draws the palette its own way (the beam card's
// strands) defines LOOK_OWN_INFUSIONS before including this, keeps the first's ramp in `look_of`,
// and reads the palette itself.

// Every infusion's colour by its look layer: a texel of alpha INFUSION_MARK is one's tint, any
// other (a table never published reads white or black) none.
global uniform sampler2D infusion_tints;
const float INFUSION_MARK = 128.0 / 255.0;

// Seconds of simulation (the projectile manager's, Feel's or Entities' clock); everything
// animates from it, not TIME, so a run stepped by hand (the clip recorder) draws the same frames.
uniform float sim_time = 0.0;
// How bright the glow is (1.0 the look; 0.0 none).
uniform float glow_strength = 1.0;
#include "res://core/projectiles/ground_glare.gdshaderinc"
#include "res://core/display/time_drain.gdshaderinc"

varying flat vec3 core;
varying flat float seed;
varying flat float player;
varying flat float zoom;
varying flat float plain;
varying flat vec3 bits;
// The ramp: white-hot, light, base, shadow; and the colour of the glow.
varying flat vec3 hot;
varying flat vec3 hi;
varying flat vec3 mid;
varying flat vec3 lo;
varying flat vec3 glow;
// How much the ground under it glares (ground_glare.gdshaderinc), at its middle.
// It is the same at each of a thing's vertices, so it rides in the tops' varying and takes no slot.
#include "res://core/projectiles/prop_tops.gdshaderinc"
#define ground_glares tops_at.w
// The kinds that give off particles, in order, four to a number (4 bits each), and how many.
varying flat vec4 emits;

struct Look {
	vec3 core;
	float seed;
	float player;
	float zoom;
	float plain;
	vec3 bits;
	vec3 hot;
	vec3 hi;
	vec3 mid;
	vec3 lo;
	vec3 glow;
	vec4 emits;
};

#define SET_LOOK(L) core = L.core; seed = L.seed; player = L.player; zoom = L.zoom; plain = L.plain; bits = L.bits; hot = L.hot; hi = L.hi; mid = L.mid; lo = L.lo; glow = L.glow; emits = L.emits; ground_glares = glare_at(MODEL_MATRIX[3].xy)

// The palette material (0 to MATERIALS - 1) nearest the colour `c`.
int material_of(vec3 c) {
	int best = 0;
	float near = 9.0;
	for (int i = 0; i < MATERIALS * 3; i++) {
		float d = distance(c, SHADES[i]);
		if (d < near) {
			near = d;
			best = i / 3;
		}
	}
	return best;
}

// The tint of the infusion of look layer `layer` (alpha 1), or none (alpha 0).
vec4 infusion_on(float layer) {
	vec4 t = texelFetch(infusion_tints, ivec2(int(layer), 0), 0);
	return abs(t.a - INFUSION_MARK) < 0.1 ? vec4(t.rgb, 1.0) : vec4(0.0);
}

// The most materials a palette holds (the first and three more).
const int PALETTE_MOST = 4;

// The palette of a look with the core colour `c` and the look bits `b` (see THE PALETTE above):
// how many different materials (0 for a plain or exact look; 1 for one infusion, or several drawn in
// one material), and in `materials` each one's, the core colour's first, the others in layer order
// (-1 past the count). In vertex().
int palette_of(vec3 c, vec3 b, out ivec4 materials) {
	materials = ivec4(-1);
	if (all(greaterThan(c, vec3(0.99))) || bit_set(b, EXACT)) {
		return 0;
	}
	materials.x = material_of(c);
	int count = 1;
	for (float layer = 1.0; layer <= KIND_COUNT; layer += 1.0) {
		if (count < PALETTE_MOST && bit_set(b, layer)) {
			vec4 t = infusion_on(layer);
			int m = t.a > 0.5 ? material_of(t.rgb) : materials.x;
			if (m != materials.x && m != materials.y && m != materials.z) {
				if (count == 1) {
					materials.y = m;
				} else if (count == 2) {
					materials.z = m;
				} else {
					materials.w = m;
				}
				count++;
			}
		}
	}
	return count;
}

// Shade `shade` (0 shadow, 1 base, 2 light) of the palette material `m`.
vec3 palette_shade(int m, int shade) {
	return SHADES[m * 3 + shade];
}

// The look of `c` (the core colour) for `who` (0-3 a hat ramp; ENEMY_PLAYER) at `z` with the
// look bits `b`: its ramp and, with `particles`, the kinds it gives off.
Look look_of(vec3 c, float who, float z, vec3 b, float s, bool particles) {
	Look L;
	L.core = c;
	L.seed = s;
	L.zoom = z;
	L.bits = b;
	L.player = bit_set(b, ENEMY_RAMP) ? ENEMY_PLAYER : who;
	int pi = int(L.player);
	int first = -1;
	L.plain = all(greaterThan(c, vec3(0.99))) ? 1.0 : 0.0;
	if (bit_set(b, EXACT)) {
		L.plain = 0.0;
		L.mid = c;
		L.hi = mix(c, vec3(1.0), 0.35);
		L.hot = mix(c, vec3(1.0), 0.7);
		L.lo = c * 0.55;
	} else if (L.plain > 0.5) {
		L.hot = BONE_LIGHT;
		L.hi = P_LIGHT[pi];
		L.mid = P_BASE[pi];
		L.lo = P_SHADOW[pi];
	} else {
		first = material_of(c);
		L.lo = SHADES[first * 3];
		L.mid = SHADES[first * 3 + 1];
		L.hi = SHADES[first * 3 + 2];
		L.hot = mix(L.hi, vec3(1.0), 0.5);
	}
	L.glow = mix(L.mid, L.hi, 0.35);
#ifndef LOOK_OWN_INFUSIONS
	if (first >= 0) {
		// The palette's default use, a slot an infusion so none is skipped: it cools into the
		// second's base, glows in the third's (the second's with two) and its white-hot core is the
		// fourth's light whitened (as the first's is with fewer).
		ivec4 materials;
		int count = palette_of(c, b, materials);
		if (count > 1) {
			int glows = count > 2 ? materials.z : materials.y;
			L.lo = palette_shade(materials.y, 1);
			L.glow = mix(palette_shade(glows, 1), palette_shade(glows, 2), 0.35);
			if (count > 3) {
				L.hot = mix(palette_shade(materials.w, 2), vec3(1.0), 0.5);
			}
		}
	}
#endif
	if (L.player == ENEMY_PLAYER) {
		// Theirs, and time stands still for them (the Pocket Watch): no colour is left in it.
		L.core = drained(L.core);
		L.hot = drained(L.hot);
		L.hi = drained(L.hi);
		L.mid = drained(L.mid);
		L.lo = drained(L.lo);
		L.glow = drained(L.glow);
	}
	vec3 packed = vec3(0.0);
	float n = 0.0;
	if (particles) {
		for (float look = 1.0; look <= KIND_COUNT; look += 1.0) {
			if (look != L_WEAVE && bit_set(b, look)) {
				float slot = mod(n, 4.0);
				float add = look * exp2(slot * 5.0);
				if (n < 4.0) {
					packed.x += add;
				} else if (n < 8.0) {
					packed.y += add;
				} else {
					packed.z += add;
				}
				n += 1.0;
			}
		}
	}
	L.emits = vec4(packed, n);
	return L;
}

// The look an instance colour carries (see above), with the core colour `c`.
Look look_from_color(vec4 color, vec3 c, float s, bool particles) {
	float red = floor(color.r * LOOK_CHANNEL + 0.5);
	return look_of(c, mod(red, 4.0), max(floor(red / 4.0), 1.0), floor(color.gba * LOOK_CHANNEL + 0.5), s, particles);
}

// A number in [0, 1) from three numbers and the shot's seed: the same on every machine.
float hash(float a, float b, float c) {
	return hash_seeded(a, b, c, seed);
}

// The animation frame (0-3) at `rate` frames a second. Each shot starts on its own frame, so
// a volley does not blink together.
float frame_of(float rate) {
	return mod(floor(sim_time * rate + seed + 0.001), 4.0);
}

bool has_layer(float look) {
	return bit_set(bits, look);
}

float emit_count() {
	return emits.w;
}

// The `i`th kind that gives off particles.
float emitter(int i) {
	float word = i < 4 ? emits.x : (i < 8 ? emits.y : emits.z);
	return mod(floor(word / exp2(float(i % 4) * 5.0) + 0.001), 32.0);
}

// A look's palette (see THE PALETTE above) for a shader that hands it to its fragments to draw its
// own way (a part of the look an infusion: the rune's facets, the mire's veins, the swap's sparks):
// its materials as floats, -1 past its count, from `palette_of` (in vertex()).
vec4 palette_floats(vec3 c, vec3 b) {
	ivec4 m;
	palette_of(c, b, m);
	return vec4(m);
}

// How many infusions a palette from `palette_floats` holds (0 for a plain or exact look).
float palette_count(vec4 pal) {
	return dot(step(vec4(-0.5), pal), vec4(1.0));
}

// Shade `shade` (0 shadow, 1 base, 2 light) of the `slot`th infusion of the palette `pal` in turn
// (from `palette_floats`), or `fallback` (the look's own shade) for a look of fewer than two.
vec3 palette_turn(vec4 pal, int slot, int shade, vec3 fallback) {
	float n = palette_count(pal);
	if (n < 1.5) {
		return fallback;
	}
	int k = int(mod(float(slot), n));
	float m = k == 0 ? pal.x : (k == 1 ? pal.y : (k == 2 ? pal.z : pal.w));
	return palette_shade(int(m), shade);
}

// The ramp's shade `s` (0 shadow, 1 base, 2 light, 3 white-hot: a mote's, `twinkle_px`).
vec3 shade_rgb(float s) {
	return s > 2.5 ? hot : (s > 1.5 ? hi : (s > 0.5 ? mid : lo));
}

// The ramp at `u` (0 white-hot, 1 shadow): what cools as it ages.
vec3 ramp(float u) {
	return u < 0.15 ? hot : (u < 0.4 ? hi : (u < 0.7 ? mid : lo));
}
