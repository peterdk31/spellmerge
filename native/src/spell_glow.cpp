// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The spells' light on the world in native code (the owner, 2026-12-26; gameplay/feel/spell_glow.gd and
// glow_field.gd, the reference), as methods of LightKernel (light_kernel.h): `glow_follow` moves the lights
// with their shots and begins the strongest and nearest new ones (`_follow`), `glow_rows` eases every light
// and writes the frame's rows (`_write`), and `glow_field` works the rows out on each view's cells and into
// the picture's bytes (`_work`). Each does what its GDScript does, to the bit, on the arrays of the object it
// is handed, in place, for one call, calling no script meanwhile (tests/gameplay/feel/test_spell_glow.gd
// runs both side by side). View only. See light_grid.cpp for how the numbers are kept to the bit.

#include "light_kernel.h"

#include <cmath>
#include <algorithm>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/packed_color_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector3.hpp>

#include "packed.h"

using namespace godot;

namespace {

// SpellGlow's constants (checked by `check_glow`).
constexpr int64_t MOVING = 48, LIGHTS = 64, ROW = 16, BEGIN_MOST = 8;
constexpr int64_t NONE = 0, BURST = 5, GONE = 6;
constexpr int64_t FIRE = 1, LIGHTNING = 3;
constexpr double HEIGHT = 12.0, COMES = 0.09, GOES = 0.4, PLACE_EASE = 0.35;
constexpr double JUMP = 90.0, SMALL = 1.5, BIG = 7.0, NEAR = 70.0, BETTER = 1.5, BURST_FAINT = 0.45;
const Vector2 STRENGTHS(0.62f, 1.25f);
const Vector2 REACHES(46.0f, 92.0f);
constexpr int64_t R_AT = 0, R_END = 2, R_COLOUR = 4, R_STRENGTH = 7, R_REACH = 8, R_KIND = 9, R_BURST = 10, R_LINE = 11, R_WAY = 12, R_GAIN = 14, R_HALL = 15;
// GlowField's (checked by `check_glow_field`).
constexpr int64_t SLOT_WIDTH = 112, SLOT_HEIGHT = 72, SUMS = 9;
constexpr double BURST_EDGES = 0.75, GAIN_MOST = 4.0;
const Vector3 EMBER(1.0f, 0.16f, 0.03f);
const double EMBERS[4] = {0.35, 0.85, 0.0, 0.0};
const double EDGES[4] = {0.1, 0.0, 1.0, 0.25};

// The members read and written: C++ name, GDScript member, type.
#define GLOW_FIELDS(X) \
	X(source, "source", PACKED_BYTE_ARRAY) \
	X(id, "id", PACKED_INT64_ARRAY) \
	X(index, "index", PACKED_INT32_ARRAY) \
	X(held, "held", PACKED_BYTE_ARRAY) \
	X(at, "at", PACKED_VECTOR2_ARRAY) \
	X(end, "end", PACKED_VECTOR2_ARRAY) \
	X(way, "way", PACKED_VECTOR2_ARRAY) \
	X(strength, "strength", PACKED_FLOAT32_ARRAY) \
	X(most, "most", PACKED_FLOAT32_ARRAY) \
	X(reach, "reach", PACKED_FLOAT32_ARRAY) \
	X(pop, "pop", PACKED_FLOAT32_ARRAY) \
	X(age, "age", PACKED_FLOAT32_ARRAY) \
	X(seconds, "seconds", PACKED_FLOAT32_ARRAY) \
	X(kind, "kind", PACKED_BYTE_ARRAY) \
	X(colour, "colour", PACKED_COLOR_ARRAY) \
	X(gain, "gain", PACKED_FLOAT32_ARRAY) \
	X(gain_to, "gain_to", PACKED_FLOAT32_ARRAY) \
	X(hall, "hall", PACKED_FLOAT32_ARRAY) \
	X(hall_to, "hall_to", PACKED_FLOAT32_ARRAY) \
	X(rows, "rows", PACKED_FLOAT32_ARRAY) \
	X(begun, "begun", PACKED_INT32_ARRAY) \
	X(taken, "taken", PACKED_BYTE_ARRAY)

#define GLOW_FIELD_FIELDS(X) \
	X(cell, "cell", FLOAT) \
	X(views, "views", INT) \
	X(corners, "corners", PACKED_VECTOR2_ARRAY) \
	X(sums, "sums", PACKED_FLOAT32_ARRAY) \
	X(still_sums, "still_sums", PACKED_FLOAT32_ARRAY) \
	X(stills, "stills", INT) \
	X(still_rest, "still_rest", FLOAT) \
	X(bytes, "bytes", PACKED_BYTE_ARRAY)

struct GlowNames {
#define SG_DECLARE(id, gd, type) StringName id;
	GLOW_FIELDS(SG_DECLARE)
#undef SG_DECLARE
	GlowNames() {
#define SG_INIT(id, gd, type) this->id = StringName(gd);
		GLOW_FIELDS(SG_INIT)
#undef SG_INIT
	}
};

struct GlowFieldNames {
#define SG_DECLARE(id, gd, type) StringName id;
	GLOW_FIELD_FIELDS(SG_DECLARE)
#undef SG_DECLARE
	GlowFieldNames() {
#define SG_INIT(id, gd, type) this->id = StringName(gd);
		GLOW_FIELD_FIELDS(SG_INIT)
#undef SG_INIT
	}
};

GlowNames *glow_names = nullptr;
GlowFieldNames *glow_field_names = nullptr;

const GlowNames &gl() {
	if (glow_names == nullptr) {
		glow_names = memnew(GlowNames);
	}
	return *glow_names;
}

const GlowFieldNames &gf() {
	if (glow_field_names == nullptr) {
		glow_field_names = memnew(GlowFieldNames);
	}
	return *glow_field_names;
}

// Both scripts' `_smooth`.
double smooth(double t) {
	const double c = clampf(t, 0.0, 1.0);
	return c * c * (3.0 - 2.0 * c);
}

// GDScript's `move_toward` (the engine's Math::move_toward).
double toward(double from, double to, double delta) {
	return std::fabs(to - from) <= delta ? to : from + (to - from >= 0.0 ? 1.0 : -1.0) * delta;
}

double share_of(double size) {
	return clampf((size - SMALL) / BIG, 0.0, 1.0);
}

double strength_of(double size) {
	return lerpf(STRENGTHS.x, STRENGTHS.y, share_of(size));
}

double worth(double x, double y, double strong, const Vector4 *views, int64_t count) {
	double best = 0.0;
	for (int64_t v = 0; v < count; v++) {
		const Vector4 view = views[v];
		if (x < (double)view.x - NEAR || y < (double)view.y - NEAR || x > (double)view.z + NEAR || y > (double)view.w + NEAR) {
			continue;
		}
		const double dx = x - ((double)view.x + (double)view.z) * 0.5;
		const double dy = y - ((double)view.y + (double)view.w) * 0.5;
		best = maxf(best, strong * (1.0 - 0.5 * minf(std::sqrt(dx * dx + dy * dy) / 400.0, 1.0)));
	}
	return best;
}

double hashed(int64_t n, int64_t of) {
	uint64_t h = ((uint64_t)n * 374761393ull + (uint64_t)of * 668265263ull) & 0xFFFFFFFFull;
	h = ((h ^ (h >> 13)) * 1274126177ull) & 0xFFFFFFFFull;
	h = h ^ (h >> 16);
	return (double)h / 4294967295.0;
}

double noise(double t, int64_t of) {
	const int64_t whole = floori(t);
	const double part = smooth(t - (double)whole);
	const double a = hashed(whole, of);
	return a + (hashed(whole + 1, of) - a) * part;
}

double tail(double t) {
	const double d = 1.0 + 0.65 * t;
	return 1.0 / (d * d * d * d);
}

double beat(int64_t of, int64_t slot, double now) {
	if (of == FIRE) {
		return 0.72 + 0.5 * noise(now * 9.0, slot) * (0.6 + 0.8 * noise(now * 3.1, slot + 101));
	}
	if (of == LIGHTNING) {
		const double t = now * 9.0 + (double)slot * 0.37;
		const int64_t whole = floori(t);
		const double part = t - (double)whole;
		const double last = hashed(whole - 1, slot);
		const double next = hashed(whole, slot);
		return 0.35 + 1.2 * (next * next * smooth(part / 0.3) * tail(part) + last * last * tail(1.0 + part));
	}
	return 1.0;
}

uint8_t byte_of(double share) {
	return (uint8_t)(int64_t)(clampf(share, 0.0, 1.0) * 255.0 + 0.5);
}

// GDScript's `sums[s] += v`: the element read as a float, added in doubles, rounded back.
inline void add(float &into, double v) {
	into = (float)((double)into + v);
}

// GlowField._light.
void light(const float *r, double ox, double oy, double cell, float *sums) {
	const double ax = r[R_AT];
	const double ay = r[R_AT + 1];
	const double bx = (double)r[R_END] - ax;
	const double by = (double)r[R_END + 1] - ay;
	const double strength = r[R_STRENGTH];
	const double reach = maxf(r[R_REACH], cell * 1.5);
	const int64_t kind = clampi((int64_t)r[R_KIND], 0, 3);
	const double burst = r[R_BURST];
	const bool line = r[R_LINE] > 0.0f;
	const double wx = r[R_WAY];
	const double wy = r[R_WAY + 1];
	const double most = reach * 1.3;
	const int64_t c0 = maxi(floori((minf(ax, ax + bx) - most - ox) / cell), 0);
	const int64_t c1 = mini(floori((maxf(ax, ax + bx) + most - ox) / cell), SLOT_WIDTH - 1);
	const int64_t l0 = maxi(floori((minf(ay, ay + by) - most - oy) / cell), 0);
	const int64_t l1 = mini(floori((maxf(ay, ay + by) + most - oy) / cell), SLOT_HEIGHT - 1);
	const double length = bx * bx + by * by;
	const double wake = line ? 0.0 : smooth((std::sqrt(length) - 6.0) / 94.0);
	const double ember = EMBERS[kind];
	const double edges = lerpf(EDGES[kind], BURST_EDGES, burst);
	const double warm = (kind == FIRE ? 1.0 : 0.0) * (1.0 - burst);
	const double red_c = r[R_COLOUR], green_c = r[R_COLOUR + 1], blue_c = r[R_COLOUR + 2];
	const double gain = r[R_GAIN];
	for (int64_t l = l0; l <= l1; l++) {
		const double py = oy + ((double)l + 0.5) * cell - ay;
		for (int64_t c = c0; c <= c1; c++) {
			const double px = ox + ((double)c + 0.5) * cell - ax;
			const double along = clampf((px * bx + py * by) / maxf(length, 1.0), 0.0, 1.0);
			const double dx = bx * along - px;
			const double dy = (by * along - py) * 1.2;
			const double far = std::sqrt(dx * dx + dy * dy);
			const double cold = along * wake;
			const double lean = 1.0 - 0.3 * ((dx * wx + dy * wy) / maxf(far, 8.0)) * (1.0 - cold);
			const double f = 1.0 - far / (reach * lean * (1.0 - 0.5 * cold));
			if (f <= 0.0) {
				continue;
			}
			const double cool = smooth(1.0 - cold);
			const double w = strength * f * f * cool;
			const double red = cold * ember;
			float *s = sums + (l * SLOT_WIDTH + c) * SUMS;
			add(s[0], (red_c * (1.0 - red) + (double)EMBER.x * red) * w);
			add(s[1], (green_c * (1.0 - red) + (double)EMBER.y * red) * w);
			add(s[2], (blue_c * (1.0 - red) + (double)EMBER.z * red) * w);
			add(s[3], w);
			add(s[4], dx / (far + 6.0) * w);
			add(s[5], dy / (far + 6.0) * w);
			add(s[6], edges * w);
			add(s[7], warm * w);
			add(s[8], gain * w);
		}
	}
}

} // namespace

PackedStringArray LightKernel::check_glow(Object *object) const {
	PackedStringArray wrong;
	ERR_FAIL_NULL_V(object, wrong);
	const GlowNames &k = gl();
#define SG_CHECK(id, gd, type)                                                   \
	if (object->get(k.id).get_type() != Variant::type) {                         \
		wrong.push_back(String("spell glow member ") + gd + " missing or retyped"); \
	}
	GLOW_FIELDS(SG_CHECK)
#undef SG_CHECK
#define SG_SAME(name)                                                       \
	if ((double)object->get(#name) != (double)name) {                       \
		wrong.push_back(String("spell glow constant ") + #name + " differs"); \
	}
	SG_SAME(MOVING) SG_SAME(LIGHTS) SG_SAME(ROW) SG_SAME(BEGIN_MOST) SG_SAME(NONE) SG_SAME(BURST) SG_SAME(GONE) SG_SAME(FIRE) SG_SAME(LIGHTNING)
	SG_SAME(HEIGHT) SG_SAME(COMES) SG_SAME(GOES) SG_SAME(PLACE_EASE) SG_SAME(JUMP) SG_SAME(SMALL) SG_SAME(BIG) SG_SAME(NEAR) SG_SAME(BETTER) SG_SAME(BURST_FAINT)
	SG_SAME(R_AT) SG_SAME(R_END) SG_SAME(R_COLOUR) SG_SAME(R_STRENGTH) SG_SAME(R_REACH) SG_SAME(R_KIND) SG_SAME(R_BURST) SG_SAME(R_LINE) SG_SAME(R_WAY) SG_SAME(R_GAIN) SG_SAME(R_HALL)
	if (Vector2(object->get("STRENGTHS")) != STRENGTHS || Vector2(object->get("REACHES")) != REACHES) {
		wrong.push_back("spell glow constant STRENGTHS or REACHES differs");
	}
	return wrong;
}

PackedStringArray LightKernel::check_glow_field(Object *object) const {
	PackedStringArray wrong;
	ERR_FAIL_NULL_V(object, wrong);
	const GlowFieldNames &k = gf();
#define SG_CHECK(id, gd, type)                                                   \
	if (object->get(k.id).get_type() != Variant::type) {                         \
		wrong.push_back(String("glow field member ") + gd + " missing or retyped"); \
	}
	GLOW_FIELD_FIELDS(SG_CHECK)
#undef SG_CHECK
	SG_SAME(SLOT_WIDTH) SG_SAME(SLOT_HEIGHT) SG_SAME(SUMS) SG_SAME(BURST_EDGES) SG_SAME(GAIN_MOST)
#undef SG_SAME
	const PackedFloat64Array embers = object->get("EMBERS");
	const PackedFloat64Array edges = object->get("EDGES");
	bool same = embers.size() == 4 && edges.size() == 4 && Vector3(object->get("EMBER")) == EMBER;
	for (int64_t i = 0; same && i < 4; i++) {
		same = embers[i] == EMBERS[i] && edges[i] == EDGES[i];
	}
	if (!same) {
		wrong.push_back("glow field constant EMBER, EMBERS or EDGES differs");
	}
	return wrong;
}

int64_t LightKernel::glow_follow(Object *glow, int64_t from, const PackedInt64Array &ids, const PackedVector2Array &places, const PackedVector2Array &was, const PackedByteArray &alive,
		const PackedFloat32Array &sizes, int64_t of, double fraction, const PackedVector4Array &views, double delta) {
	ERR_FAIL_NULL_V(glow, 0);
	const GlowNames &k = gl();
	Arr<PackedByteArray> source, held, taken;
	Arr<PackedInt64Array> id;
	Arr<PackedInt32Array> index, begun;
	Arr<PackedVector2Array> at, end, way;
	Arr<PackedFloat32Array> strength, most, reach, pop;
	source.load(glow, k.source);
	held.load(glow, k.held);
	taken.load(glow, k.taken);
	id.load(glow, k.id);
	index.load(glow, k.index);
	begun.load(glow, k.begun);
	at.load(glow, k.at);
	end.load(glow, k.end);
	way.load(glow, k.way);
	strength.load(glow, k.strength);
	most.load(glow, k.most);
	reach.load(glow, k.reach);
	pop.load(glow, k.pop);
	const bool gated = alive.size() > 0;
	ERR_FAIL_COND_V(source.n < LIGHTS || held.n < LIGHTS || taken.n < of || id.n < LIGHTS || index.n < LIGHTS || begun.n < BEGIN_MOST || at.n < LIGHTS || end.n < LIGHTS || way.n < LIGHTS ||
					strength.n < LIGHTS || most.n < LIGHTS || reach.n < LIGHTS || pop.n < LIGHTS || ids.size() < of || places.size() < of || was.size() < of || sizes.size() < of ||
					(gated && alive.size() < of),
			0);
	const int64_t *idp = ids.ptr();
	const Vector2 *to = places.ptr();
	const Vector2 *old = was.ptr();
	const uint8_t *there = alive.ptr();
	const float *size = sizes.ptr();
	const Vector4 *boxes = views.ptr();
	const int64_t box_count = views.size();
	const double turn = minf(delta * 14.0, 1.0);
	auto place_of = [&](int64_t n) {
		return Vector2((real_t)lerpf(old[n].x, to[n].x, fraction), (real_t)lerpf(old[n].y, to[n].y, fraction));
	};
	for (int64_t s = 0; s < MOVING; s++) {
		if (source[s] != from) {
			continue;
		}
		int64_t n = index[s];
		if (n < 0 || n >= of || idp[n] != id[s] || (gated && there[n] == 0)) {
			n = -1;
			if (!gated) {
				for (int64_t other = 0; other < of; other++) {
					if (idp[other] == id[s]) {
						n = other;
						break;
					}
				}
			}
		}
		if (n < 0) {
			continue;
		}
		index[s] = (int32_t)n;
		held[s] = 1;
		taken[n] = 1;
		const double x = lerpf(old[n].x, to[n].x, fraction);
		const double y = lerpf(old[n].y, to[n].y, fraction);
		const double dx = x - (double)at[s].x;
		const double dy = y - (double)at[s].y;
		const double far = std::sqrt(dx * dx + dy * dy);
		if (far > JUMP) {
			end[s] = Vector2((real_t)x, (real_t)y);
		} else if (far > 0.2) {
			way[s] = Vector2((real_t)lerpf(way[s].x, dx / far, turn), (real_t)lerpf(way[s].y, dy / far, turn));
		}
		at[s] = Vector2((real_t)x, (real_t)y);
	}
	double scores[BEGIN_MOST] = {};
	int64_t found = 0;
	for (int64_t n = 0; n < of; n++) {
		if (taken[n] != 0 || (gated && there[n] == 0)) {
			continue;
		}
		const double score = worth(to[n].x, to[n].y, strength_of(size[n]), boxes, box_count);
		if (score <= 0.0 || (found == BEGIN_MOST && score <= scores[found - 1])) {
			continue;
		}
		int64_t into = mini(found, BEGIN_MOST - 1);
		while (into > 0 && scores[into - 1] < score) {
			scores[into] = scores[into - 1];
			begun[into] = begun[into - 1];
			into -= 1;
		}
		scores[into] = score;
		begun[into] = (int32_t)n;
		found = mini(found + 1, BEGIN_MOST);
	}
	for (int64_t s = 0; s < MOVING; s++) {
		if (source[s] == from && held[s] != 0) {
			taken[index[s]] = 0;
		}
	}
	int64_t free = 0;
	int64_t out = 0;
	for (int64_t b = 0; b < found; b++) {
		while (free < MOVING && source[free] != NONE) {
			free += 1;
		}
		if (free >= MOVING) {
			// `_let_go`.
			int64_t least = -1;
			double least_worth = 0.0;
			for (int64_t s = 0; s < MOVING; s++) {
				if (source[s] == GONE) {
					return out;
				}
				const double own = worth(at[s].x, at[s].y, most[s], boxes, box_count);
				if (least < 0 || own < least_worth) {
					least = s;
					least_worth = own;
				}
			}
			if (scores[b] > least_worth * BETTER) {
				source[least] = (uint8_t)GONE;
				pop[least] = 0.0f;
			}
			break;
		}
		const int64_t n = begun[b];
		const Vector2 place = place_of(n);
		source[free] = (uint8_t)from;
		id[free] = idp[n];
		index[free] = (int32_t)n;
		held[free] = 1;
		at[free] = place;
		end[free] = place;
		way[free] = Vector2();
		strength[free] = 0.0f;
		most[free] = (float)strength_of(size[n]);
		reach[free] = (float)lerpf(REACHES.x, REACHES.y, share_of(size[n]));
		pop[free] = 0.0f;
		begun[out] = (int32_t)free;
		out += 1;
	}
	return out;
}

int64_t LightKernel::glow_rows(Object *glow, double now, double delta, const Vector4 &wakes, double share, bool beats) {
	ERR_FAIL_NULL_V(glow, 0);
	const GlowNames &k = gl();
	Arr<PackedByteArray> source, held, kind;
	Arr<PackedInt32Array> index;
	Arr<PackedVector2Array> at, end, way;
	Arr<PackedFloat32Array> strength, most, reach, pop, age, seconds, gain, gain_to, hall, hall_to, rows;
	Arr<PackedColorArray> colour;
	source.load(glow, k.source);
	held.load(glow, k.held);
	kind.load(glow, k.kind);
	index.load(glow, k.index);
	at.load(glow, k.at);
	end.load(glow, k.end);
	way.load(glow, k.way);
	strength.load(glow, k.strength);
	most.load(glow, k.most);
	reach.load(glow, k.reach);
	pop.load(glow, k.pop);
	age.load(glow, k.age);
	seconds.load(glow, k.seconds);
	gain.load(glow, k.gain);
	gain_to.load(glow, k.gain_to);
	hall.load(glow, k.hall);
	hall_to.load(glow, k.hall_to);
	rows.load(glow, k.rows);
	colour.load(glow, k.colour);
	ERR_FAIL_COND_V(source.n < LIGHTS || held.n < LIGHTS || kind.n < LIGHTS || index.n < LIGHTS || at.n < LIGHTS || end.n < LIGHTS || way.n < LIGHTS || strength.n < LIGHTS ||
					most.n < LIGHTS || reach.n < LIGHTS || pop.n < LIGHTS || age.n < LIGHTS || seconds.n < LIGHTS || gain.n < LIGHTS || gain_to.n < LIGHTS || hall.n < LIGHTS ||
					hall_to.n < LIGHTS || colour.n < LIGHTS || rows.n < LIGHTS * ROW,
			0);
	const double by_kind[4] = {wakes.x, wakes.y, wakes.z, wakes.w};
	int64_t out = 0;
	for (int64_t s = 0; s < LIGHTS; s++) {
		int64_t from = source[s];
		if (from == NONE) {
			continue;
		}
		double power = 0.0;
		double wide = reach[s];
		Vector2 far = end[s];
		if (from == BURST) {
			age[s] = (float)((double)age[s] + delta);
			if (age[s] >= seconds[s]) {
				source[s] = (uint8_t)NONE;
				continue;
			}
			power = (double)most[s] * (1.0 - (double)age[s] / (double)seconds[s]) * smooth((double)age[s] / minf(0.07, (double)seconds[s] * 0.4));
			if (!beats) {
				power *= BURST_FAINT;
			}
		} else {
			if (from != GONE && held[s] == 0) {
				from = GONE;
				source[s] = (uint8_t)GONE;
				pop[s] = 1.0f;
			}
			if (from == GONE) {
				pop[s] = (float)maxf((double)pop[s] - delta / GOES, 0.0);
				strength[s] = (float)maxf((double)strength[s] - delta * (double)most[s] / GOES, 0.0);
				if (strength[s] <= 0.0f) {
					source[s] = (uint8_t)NONE;
					continue;
				}
			} else {
				strength[s] = (float)minf((double)strength[s] + delta * (double)most[s] / COMES, most[s]);
			}
			power = strength[s];
			if (pop[s] > 0.0f && beats) {
				const double left = pop[s];
				const double up = minf((1.0 - left) * 5.0, 1.0);
				const double flare = up * (2.0 - up) * left * left;
				power += flare * 0.6 * (double)most[s];
				wide *= 1.0 + 0.35 * flare;
			}
			if (index[s] >= 0) {
				const double by = by_kind[kind[s] & 3];
				far = Vector2((real_t)lerpf(end[s].x, at[s].x, by), (real_t)lerpf(end[s].y, at[s].y, by));
				end[s] = far;
			}
		}
		const double step = delta / PLACE_EASE;
		gain[s] = (float)toward(gain[s], gain_to[s], step);
		hall[s] = (float)toward(hall[s], hall_to[s], step);
		if (beats) {
			power *= beat(kind[s], s, now);
		}
		float *r = rows.p + out * ROW;
		r[R_AT] = at[s].x;
		r[R_AT + 1] = (float)((double)at[s].y + HEIGHT);
		r[R_END] = far.x;
		r[R_END + 1] = (float)((double)far.y + HEIGHT);
		r[R_COLOUR] = colour[s].r;
		r[R_COLOUR + 1] = colour[s].g;
		r[R_COLOUR + 2] = colour[s].b;
		r[R_STRENGTH] = (float)(power * share);
		r[R_REACH] = (float)wide;
		r[R_KIND] = (float)kind[s];
		r[R_BURST] = from == BURST ? 1.0f : 0.0f;
		r[R_LINE] = index[s] < 0 ? 1.0f : 0.0f;
		r[R_WAY] = way[s].x;
		r[R_WAY + 1] = way[s].y;
		r[R_GAIN] = gain[s];
		r[R_HALL] = hall[s];
		out += 1;
	}
	return out;
}

// GlowField._still: the still lights of `view` summed into its part of `still_sums`.
void LightKernel::glow_still(Object *field, int64_t view, const PackedFloat32Array &rows, int64_t count) {
	ERR_FAIL_NULL(field);
	const GlowFieldNames &k = gf();
	const double cell = field->get(k.cell);
	Arr<PackedVector2Array> corners;
	Arr<PackedFloat32Array> still_sums;
	corners.load(field, k.corners);
	still_sums.load(field, k.still_sums);
	const int64_t each = SLOT_WIDTH * SLOT_HEIGHT * SUMS;
	ERR_FAIL_COND(cell <= 0.0 || view < 0 || corners.n <= view || still_sums.n < (view + 1) * each || rows.size() < count * ROW);
	float *into = still_sums.p + view * each;
	std::fill(into, into + each, 0.0f);
	const float *row = rows.ptr();
	for (int64_t r = 0; r < count; r++) {
		light(row + r * ROW, corners[view].x, corners[view].y, cell, into);
	}
}

void LightKernel::glow_field(Object *field, const PackedFloat32Array &rows, int64_t count) {
	ERR_FAIL_NULL(field);
	const GlowFieldNames &k = gf();
	const double cell = field->get(k.cell);
	const int64_t views = field->get(k.views);
	Arr<PackedVector2Array> corners;
	Arr<PackedFloat32Array> sums;
	Arr<PackedByteArray> bytes;
	corners.load(field, k.corners);
	sums.load(field, k.sums);
	bytes.load(field, k.bytes);
	const int64_t cells = SLOT_WIDTH * SLOT_HEIGHT;
	ERR_FAIL_COND(cell <= 0.0 || views < 0 || corners.n < views || sums.n < cells * SUMS || bytes.n < views * cells * 2 * 4 || rows.size() < count * ROW);
	const float *row = rows.ptr();
	const bool still = (int64_t)field->get(k.stills) > 0;
	Arr<PackedFloat32Array> still_sums;
	if (still) {
		still_sums.load(field, k.still_sums);
		ERR_FAIL_COND(still_sums.n < views * cells * SUMS);
	}
	double rest = still ? (double)field->get(k.still_rest) : 0.0;
	for (int64_t r = 0; r < count; r++) {
		rest = maxf(rest, row[r * ROW + R_GAIN]);
	}
	const uint8_t rest_byte = byte_of(rest / GAIN_MOST);
	const int64_t wide = views * SLOT_WIDTH;
	for (int64_t view = 0; view < views; view++) {
		if (still) {
			std::copy(still_sums.p + view * cells * SUMS, still_sums.p + (view + 1) * cells * SUMS, sums.p);
		} else {
			std::fill(sums.p, sums.p + cells * SUMS, 0.0f);
		}
		for (int64_t r = 0; r < count; r++) {
			light(row + r * ROW, corners[view].x, corners[view].y, cell, sums.p);
		}
		// `_bake`.
		for (int64_t l = 0; l < SLOT_HEIGHT; l++) {
			for (int64_t c = 0; c < SLOT_WIDTH; c++) {
				const float *s = sums.p + (l * SLOT_WIDTH + c) * SUMS;
				uint8_t *up = bytes.p + (l * wide + view * SLOT_WIDTH + c) * 4;
				uint8_t *low = bytes.p + ((l + SLOT_HEIGHT) * wide + view * SLOT_WIDTH + c) * 4;
				const double w = s[3];
				if (w <= 0.0) {
					up[0] = up[1] = up[2] = up[3] = 0;
					low[0] = low[1] = 128;
					low[2] = 0;
					low[3] = rest_byte;
					continue;
				}
				const double top = maxf(s[0], maxf(s[1], s[2]));
				const double bend = 1.0 / std::sqrt(1.0 + top * top);
				up[0] = byte_of((double)s[0] * bend);
				up[1] = byte_of((double)s[1] * bend);
				up[2] = byte_of((double)s[2] * bend);
				up[3] = byte_of((double)s[6] / w);
				low[0] = byte_of((double)s[4] / w * 0.5 + 0.502);
				low[1] = byte_of((double)s[5] / w * 0.5 + 0.502);
				low[2] = byte_of((double)s[7] / w);
				low[3] = byte_of((double)s[8] / w / GAIN_MOST);
			}
		}
	}
}

void LightKernel::_free_glow_names() {
	if (glow_names != nullptr) {
		memdelete(glow_names);
		glow_names = nullptr;
	}
	if (glow_field_names != nullptr) {
		memdelete(glow_field_names);
		glow_field_names = nullptr;
	}
}

void LightKernel::_bind_glow() {
	ClassDB::bind_method(D_METHOD("check_glow", "glow"), &LightKernel::check_glow);
	ClassDB::bind_method(D_METHOD("check_glow_field", "field"), &LightKernel::check_glow_field);
	ClassDB::bind_method(D_METHOD("glow_follow", "glow", "from", "ids", "places", "was", "alive", "sizes", "of", "fraction", "views", "delta"), &LightKernel::glow_follow);
	ClassDB::bind_method(D_METHOD("glow_rows", "glow", "now", "delta", "wakes", "share", "beats"), &LightKernel::glow_rows);
	ClassDB::bind_method(D_METHOD("glow_still", "field", "view", "rows", "count"), &LightKernel::glow_still);
	ClassDB::bind_method(D_METHOD("glow_field", "field", "rows", "count"), &LightKernel::glow_field);
}
