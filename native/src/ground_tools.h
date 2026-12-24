// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// What the drawing of a room's ground shares between its passes (ground_kernel.cpp, ground_marks.cpp,
// ground_pits.cpp): `GroundNoise`'s hashes and colours, reading `GroundShape.spec`'s dictionaries, and a
// shape's outlines filled (`GroundGeometry`). Line by line the GDScript's (gameplay/feel/ground/).

#pragma once

#include "packed.h"

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>

namespace {

using namespace godot;

constexpr double TURN = 6.283185307179586;

// -- GroundNoise --

// Each step's `& 0xFFFFFFFF` is a 32-bit number's own wrap, so the hash is worked out in 32 bits.
inline uint32_t fnv(uint32_t x, int64_t v) { return (x ^ (uint32_t)v) * 16777619u; }
inline int64_t finish(uint32_t x) {
	x ^= x >> 13;
	x *= 0x5BD1E995u;
	return (int64_t)(x ^ (x >> 15));
}
inline int64_t hash2(int64_t a, int64_t b) { return finish(fnv(fnv(2166136261u, a), b)); }
inline int64_t hash3(int64_t a, int64_t b, int64_t c) { return finish(fnv(fnv(fnv(2166136261u, a), b), c)); }
inline int64_t hash4(int64_t a, int64_t b, int64_t c, int64_t d) { return finish(fnv(fnv(fnv(fnv(2166136261u, a), b), c), d)); }
inline double unit2(int64_t a, int64_t b) { return (double)hash2(a, b) / 4294967296.0; }
inline double unit3(int64_t a, int64_t b, int64_t c) { return (double)hash3(a, b, c) / 4294967296.0; }
inline double unit4(int64_t a, int64_t b, int64_t c, int64_t d) { return (double)hash4(a, b, c, d) / 4294967296.0; }
inline double smooth(double t) { return t * t * (3.0 - 2.0 * t); }
inline int64_t posmod_i(int64_t x, int64_t y) {
	int64_t v = x % y;
	if ((v < 0 && y > 0) || (v > 0 && y < 0)) {
		v += y;
	}
	return v;
}
inline double fposmod_f(double x, double y) {
	double v = std::fmod(x, y);
	if ((v < 0 && y > 0) || (v > 0 && y < 0)) {
		v += y;
	}
	v += 0.0;
	return v;
}
inline double absf(double x) { return std::fabs(x); }
inline int64_t absi(int64_t x) { return x < 0 ? -x : x; }

inline double noise1(double s, int64_t seed, int64_t period = 0) {
	const int64_t i = floori(s);
	const double t = smooth(s - (double)i);
	int64_t a = i, b = i + 1;
	if (period > 0) {
		a = posmod_i(a, period);
		b = posmod_i(b, period);
	}
	return unit2(seed, a) * (1.0 - t) + unit2(seed, b) * t;
}

// The GDScript's `round_even` (a half to the even number) is the machine's own rounding to the
// nearest, ties to even (`nearbyint` in the default rounding mode: one instruction on the desktop's
// x86-64-v2 and the web's wasm), the same number for every finite x.
inline int64_t round_even(double x) { return (int64_t)std::nearbyint(x); }

// -- reading the spec (JSON: every number a double) --

inline double num(const Dictionary &d, const char *key, double fallback) {
	return d.has(key) ? (double)d[key] : fallback;
}
inline int64_t inum(const Dictionary &d, const char *key, int64_t fallback) {
	return d.has(key) ? (int64_t)(double)d[key] : fallback;
}
inline Dictionary dict(const Dictionary &d, const char *key) {
	if (!d.has(key)) {
		return Dictionary();
	}
	const Variant v = d[key];
	return v.get_type() == Variant::DICTIONARY ? (Dictionary)v : Dictionary();
}
inline Array arr(const Dictionary &d, const char *key) {
	if (!d.has(key)) {
		return Array();
	}
	const Variant v = d[key];
	return v.get_type() == Variant::ARRAY ? (Array)v : Array();
}
inline double at(const Array &a, int64_t i) { return (double)a[i]; }
inline std::vector<double> numbers(const Array &a) {
	std::vector<double> out;
	for (int64_t i = 0; i < a.size(); i++) {
		out.push_back((double)a[i]);
	}
	return out;
}

// `GroundNoise.colour`: `#rrggbb` or a palette material's shade.
inline int64_t colour(const String &spec, const Dictionary &palette) {
	if (spec.begins_with("#")) {
		return spec.substr(1).hex_to_int();
	}
	const String name = spec.get_slice(".", 0);
	const String shade_name = spec.get_slice(".", 1);
	const int64_t shade = shade_name == "shadow" ? 0 : (shade_name == "base" ? 1 : (shade_name == "light" ? 2 : -1));
	const PackedInt32Array shades = palette.has(name) ? (PackedInt32Array)palette[name] : PackedInt32Array();
	if (shade < 0 || shades.size() != 3 || spec.get_slice_count(".") != 2) {
		return -1;
	}
	return shades[shade];
}
inline int64_t colour_of(const Variant &spec, const Dictionary &palette) { return colour((String)spec, palette); }

// -- GroundGeometry --

inline std::vector<double> outline_points(const Dictionary &spec, double step = 2.0) {
	// A polygon, its corners in `points`, taken as they are (a walkway's turn, connected biomes CB13).
	if (spec.has("points")) {
		const Array corners = arr(spec, "points");
		std::vector<double> points;
		for (int64_t i = 0; i < corners.size(); i++) {
			const Array corner = corners[i];
			points.push_back(at(corner, 0));
			points.push_back(at(corner, 1));
		}
		return points;
	}
	const Array centre = arr(spec, "centre");
	const Array radii = arr(spec, "radii");
	const double cx = at(centre, 0), cy = at(centre, 1), rx = at(radii, 0), ry = at(radii, 1);
	const int64_t seed = inum(spec, "seed", 0);
	const double mean = (rx + ry) * 0.5;
	const int64_t count = maxi(64, (int64_t)(TURN * mean / step));
	const Array waves = arr(spec, "waves");
	const Array rough = arr(spec, "rough");
	std::vector<int64_t> periods;
	for (int64_t j = 0; j < rough.size(); j++) {
		periods.push_back(maxi(1, round_even(TURN * mean / at((Array)rough[j], 0))));
	}
	std::vector<double> points((size_t)(count * 2));
	for (int64_t i = 0; i < count; i++) {
		const double a = (double)i / (double)count * TURN;
		double r = 1.0;
		for (int64_t k = 0; k < waves.size(); k++) {
			const Array wave = waves[k];
			r += at(wave, 1) * std::sin(at(wave, 0) * a + at(wave, 2));
		}
		for (int64_t j = 0; j < rough.size(); j++) {
			const int64_t period = periods[j];
			r += at((Array)rough[j], 1) * 2.0 * (noise1(a / TURN * (double)period, seed + 17 * j, period) - 0.5);
		}
		points[i * 2] = cx + std::cos(a) * rx * r;
		points[i * 2 + 1] = cy + std::sin(a) * ry * r;
	}
	return points;
}

inline void fill_polygon(std::vector<uint8_t> &mask, int64_t w, int64_t h, const std::vector<double> &points, uint8_t value) {
	const int64_t count = (int64_t)points.size() / 2;
	if (count == 0) {
		return;
	}
	double low = INFINITY, high = -INFINITY;
	for (int64_t i = 0; i < count; i++) {
		low = minf(low, points[i * 2 + 1]);
		high = maxf(high, points[i * 2 + 1]);
	}
	const int64_t top = maxi(0, (int64_t)low);
	const int64_t bottom = mini(h - 1, (int64_t)high + 1);
	if (bottom < top) {
		return;
	}
	// Where each side crosses each row's middle, by the GDScript's test and sum, each side asked only
	// of the rows near it (a row it is far from fails the test): counted, then gathered row by row.
	// A row's crossings are sorted below, so the order they are gathered in is no matter.
	const int64_t rows = bottom - top + 1;
	std::vector<int64_t> starts(rows + 1, 0);
	std::vector<double> crossings;
	for (int64_t pass = 0; pass < 2; pass++) {
		for (int64_t i = 0; i < count; i++) {
			const double x1 = points[i * 2], y1 = points[i * 2 + 1];
			const int64_t k = i + 1 < count ? i + 1 : 0;
			const double x2 = points[k * 2], y2 = points[k * 2 + 1];
			const int64_t from = maxi(top, floori(minf(y1, y2)) - 1), to = mini(bottom, floori(maxf(y1, y2)) + 1);
			for (int64_t y = from; y <= to; y++) {
				const double sy = (double)y + 0.5;
				if ((y1 <= sy && sy < y2) || (y2 <= sy && sy < y1)) {
					if (pass == 0) {
						starts[y - top + 1]++;
					} else {
						crossings[starts[y - top]++] = x1 + (sy - y1) * (x2 - x1) / (y2 - y1);
					}
				}
			}
		}
		if (pass == 0) {
			for (int64_t r = 0; r < rows; r++) {
				starts[r + 1] += starts[r];
			}
			crossings.resize(starts[rows]);
		} else {
			// Each row's start moved on to the next row's: put back.
			for (int64_t r = rows; r > 0; r--) {
				starts[r] = starts[r - 1];
			}
			starts[0] = 0;
		}
	}
	std::vector<double> xs;
	for (int64_t y = top; y <= bottom; y++) {
		xs.assign(crossings.begin() + starts[y - top], crossings.begin() + starts[y - top + 1]);
		// Sorted, as the GDScript's `sort` (equal numbers are the same number).
		for (size_t i = 1; i < xs.size(); i++) {
			const double v = xs[i];
			size_t j = i;
			while (j > 0 && xs[j - 1] > v) {
				xs[j] = xs[j - 1];
				j--;
			}
			xs[j] = v;
		}
		const int64_t row = y * w;
		for (int64_t k = 0; k + 1 < (int64_t)xs.size(); k += 2) {
			const int64_t start = maxi(0, ceili(xs[k] - 0.5));
			const int64_t end = mini(w - 1, floori(xs[k + 1] - 0.5));
			for (int64_t x = start; x <= end; x++) {
				mask[row + x] = value;
			}
		}
	}
}

// An image of `art` (`GroundDrawing.result`'s), RGBA8, written in place: taken out of the dictionary, so
// nothing else holds it and writing copies nothing, and put back when done. An image something else
// holds too is copied first, as the GDScript's own write would.
struct Taken {
	Dictionary &art;
	const char *name;
	PackedByteArray array;
	uint8_t *data = nullptr;

	Taken(Dictionary &from, const char *key) : art(from), name(key) {
		array = art[name];
		art[name] = Variant();
		data = array.ptrw();
	}
	~Taken() { art[name] = array; }
	Taken(const Taken &) = delete;
	Taken &operator=(const Taken &) = delete;

	// The pixel p as the number `decode_u32` reads, and written as `encode_u32` writes it.
	uint32_t get(int64_t p) const {
		uint32_t word;
		std::memcpy(&word, data + p * 4, 4);
		return word;
	}
	void set(int64_t p, uint32_t word) { std::memcpy(data + p * 4, &word, 4); }
	uint8_t green(int64_t p) const { return data[p * 4 + 1]; }
	uint8_t alpha(int64_t p) const { return data[p * 4 + 3]; }
};

// The four bytes of an opaque RGBA pixel of colour `rgb` (0xRRGGBB) as one number (`_word`).
inline uint32_t word_of(int64_t rgb) {
	return (uint32_t)(((rgb >> 16) & 0xFF) | (rgb & 0xFF00) | ((rgb & 0xFF) << 16)) | 0xFF000000u;
}
inline std::vector<uint32_t> words_of(const Array &list, const Dictionary &palette) {
	std::vector<uint32_t> found;
	for (int64_t i = 0; i < list.size(); i++) {
		found.push_back(word_of(colour_of(list[i], palette)));
	}
	return found;
}

// Pixel word `a` taken `percent` per cent of the way to `b`, a channel at a time, halves up (`_mix`,
// `_tinted`); opaque.
inline uint32_t mix_words(uint32_t a, uint32_t b, int64_t percent) {
	const uint32_t to = (uint32_t)percent, from = 100 - to;
	uint32_t out = 0xFF000000u;
	for (int shift = 0; shift <= 16; shift += 8) {
		out |= (((a >> shift) & 0xFF) * from + ((b >> shift) & 0xFF) * to + 50) / 100 << shift;
	}
	return out;
}

} // namespace
