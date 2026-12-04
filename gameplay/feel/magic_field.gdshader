// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode unshaded;

// The magic field's look (hub awakening HA-R, docs/milestones/hub-awakening.md, "The magic field:
// motes and the places' runes", "How it is drawn, for cost"): one sprite over the hub's floor, its
// texture the field's mask (tools/magic_field.py, HA4), drawn over the light so a woken mote shows in
// the dark. It mirrors gameplay/feel/field_look.gd line for line (`level_at`, `shimmers`,
// `jitter_side`, `colour_of`), which the tests and the smoke test hold it to.
//
// A mote's pixel: the highest of the rings' level and its glow texel's, in its colour. A rune's pixel:
// the same at its rune's anchor (so a glyph is never split), drawn only above dim once the island is
// awake (the floor already shows its dim). An empty pixel: lit a level dimmer by a neighbouring mote
// at half or more whose jitter side is this pixel (the highest of them), only where the floor is the
// bare black (never off the island). At most ten reads, written out (no loop, no return inside one),
// every read with texture() on a clamped texture (D1: both renderers).
//
// The rune rings are provisional (the owner, 2026-12-03): a rune's path is its own branch (KIND_RUNE).

#define KIND_MOTE 1
#define KIND_RUNE 2
#define REST 0
#define DIM 1
#define HALF 2
#define LIT 3
#define FLARE 4

// The mask (the sprite's own texture, read through a sampler of its own so a function may), the
// bare floor at the mask's detail, and the glow field (field_glow.gd: level | colour << 3).
uniform sampler2D mask_tex : filter_nearest, repeat_disable;
uniform sampler2D floor_tex : filter_nearest, repeat_disable;
uniform sampler2D glow_tex : filter_nearest, repeat_disable;
// Art pixels a world unit of the mask; the room's first corner (world); the glow field's texels and
// world units a texel.
uniform float detail = 2.0;
uniform vec2 origin = vec2(0.0);
uniform vec2 glow_size = vec2(1.0);
uniform float cell = 4.0;
// The rings: the level the island has reached (0 to 3), the live ring's level (0: none), its centre,
// radius and the radius its front is drawn within; Feel's clock (seconds) for the twinkle and jitter.
uniform int reached = 0;
uniform int ring = 0;
uniform vec2 ring_centre = vec2(0.0);
uniform float ring_radius = 0.0;
uniform float ring_clip = 0.0;
uniform float clock = 0.0;
// field_look.gd's numbers.
uniform vec3 reach = vec3(96.0, 275.0, 557.7);
uniform vec3 front = vec3(8.0, 16.0, 24.0);
uniform int shimmer_phases = 4;
uniform float twinkle_seconds = 0.5;
uniform float jitter_turns = 6.0;
// The colours: the families' (shadow, base, light, a rune's dim), the spell ramps' (index 1 on: light,
// base), Bone's light, and the bare floor.
uniform vec3 family_shadow[5];
uniform vec3 family_base[5];
uniform vec3 family_light[5];
uniform vec3 family_dim[5];
uniform vec3 spell_light[15];
uniform vec3 spell_base[15];
uniform vec3 white_hot = vec3(1.0);
uniform vec3 bare = vec3(0.0);

int byte_of(float v) {
	return int(floor(v * 255.0 + 0.5));
}

// A mask pixel's grey and alpha: the renderer hands a grey-and-alpha texture either as (L, L, L, A) or
// as (L, A, 0, 1); a pixel with something in it has a grey over 0, so its blue tells which.
ivec2 mask_at(vec2 uv) {
	vec4 m = texture(mask_tex, uv);
	return ivec2(byte_of(m.r), byte_of(m.b == m.r ? m.a : m.g));
}

bool shimmers(int phase) {
	return (phase - 1 + int(floor(clock / twinkle_seconds))) % 255 < shimmer_phases;
}

int jitter_side(int phase) {
	return ((phase & 3) + int(floor(clock * jitter_turns))) & 3;
}

int rest_level(bool is_rune, int phase, int at, float d) {
	if (at >= 3) {
		return (is_rune || shimmers(phase)) ? DIM : REST;
	}
	if (at == 2) {
		return d <= reach.x ? HALF : (d <= reach.y ? DIM : REST);
	}
	if (at == 1) {
		return d <= reach.x ? DIM : REST;
	}
	return REST;
}

int ring_level(bool is_rune, int phase, float d) {
	if (ring <= 0 || d > ring_radius) {
		return rest_level(is_rune, phase, reached, d);
	}
	int at = rest_level(is_rune, phase, ring, d);
	if (d <= ring_clip) {
		float behind = ring_radius - d;
		if (behind < front.x) {
			at = FLARE;
		} else if (behind < front.y) {
			at = max(at, LIT);
		} else if (behind < front.z) {
			at = max(at, HALF);
		}
	}
	return at;
}

// The glow field's byte at mask pixel `pixel`.
int glow_at(vec2 pixel) {
	vec2 texel = floor((pixel + 0.5) / (detail * cell));
	return byte_of(texture(glow_tex, (texel + 0.5) / glow_size).r);
}

// A mote's or rune's level (x) and its spell ramp (y, 0 its own) at mask pixel `pixel` (an anchor).
ivec2 level_at(bool is_rune, int phase, vec2 pixel) {
	vec2 world = origin + (pixel + 0.5) / detail;
	int ringed = ring_level(is_rune, phase, length(world - ring_centre));
	int g = glow_at(pixel);
	int glow = g & 7;
	return glow >= ringed && glow > REST ? ivec2(glow, g >> 3) : ivec2(ringed, 0);
}

vec4 colour_of(int level, bool is_rune, int family, int spell) {
	if (level <= REST) {
		return vec4(0.0);
	}
	if (level >= FLARE) {
		return vec4(white_hot, 1.0);
	}
	if (level == DIM) {
		return vec4(is_rune ? family_dim[family] : family_shadow[family], 1.0);
	}
	if (spell > 0) {
		return vec4(level == LIT ? spell_light[spell] : spell_base[spell], 1.0);
	}
	return vec4(level == LIT ? family_light[family] : family_base[family], 1.0);
}

// What the neighbour at `pixel` lights this pixel at, it lying on side `side` of the neighbour
// (x: the level, REST for none; y: the colour's spell ramp; z: its family).
ivec3 jittered(vec2 pixel, vec2 px, int side) {
	ivec2 m = mask_at((pixel + 0.5) * px);
	if ((m.x & 3) != KIND_MOTE || jitter_side(m.y) != side) {
		return ivec3(REST, 0, 0);
	}
	ivec2 lit = level_at(false, m.y, pixel);
	return ivec3(lit.x >= HALF ? lit.x - 1 : REST, lit.y, (m.x >> 2) & 7);
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 pixel = floor(UV / px);
	ivec2 m = mask_at((pixel + 0.5) * px);
	int kind = m.x & 3;
	int family = (m.x >> 2) & 7;
	vec4 drawn = vec4(0.0);
	if (kind == KIND_MOTE) {
		ivec2 lit = level_at(false, m.y, pixel);
		drawn = colour_of(lit.x, false, family, lit.y);
	} else if (kind == KIND_RUNE) {
		vec2 anchor = pixel - vec2(float((m.y - 1) / 5), float((m.y - 1) % 5));
		ivec2 lit = level_at(true, 0, anchor);
		if (lit.x > DIM || reached < 3) {
			drawn = colour_of(lit.x, true, family, lit.y);
		}
	} else {
		// The four neighbours, each lighting this pixel from its own side of it: the one on the left
		// jitters right (side 0), above down (1), on the right left (2), below up (3).
		ivec3 best = jittered(pixel + vec2(-1.0, 0.0), px, 0);
		ivec3 next = jittered(pixel + vec2(0.0, -1.0), px, 1);
		best = next.x > best.x ? next : best;
		next = jittered(pixel + vec2(1.0, 0.0), px, 2);
		best = next.x > best.x ? next : best;
		next = jittered(pixel + vec2(0.0, 1.0), px, 3);
		best = next.x > best.x ? next : best;
		if (best.x > REST) {
			vec3 under = texture(floor_tex, (pixel + 0.5) * px).rgb;
			if (all(lessThan(abs(under - bare), vec3(1.5 / 255.0)))) {
				drawn = colour_of(best.x, false, best.z, best.y);
			}
		}
	}
	COLOR = drawn;
}
