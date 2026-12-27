// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// The rooms' long shades in native code (the owner, 2026-12-26: "Build it"; gameplay/feel/shade_rows.gd, the
// reference), as methods of LightKernel (light_kernel.h): `shade_gather` reads the bodies' sprites as they are drawn
// now (`_gather`, on the main thread), `shade_work` works a frame's rows, squares and shapes out (`_work`, on any).
// Each does what its GDScript does, to the bit, on the arrays of the object it is handed, in place, for one call,
// calling no script meanwhile (tests/gameplay/feel/test_shade_rows.gd runs both side by side). View only. See
// light_grid.cpp for how the numbers are kept to the bit.

#include "light_kernel.h"

#include <cmath>
#include <cstring>
#include <limits>

#include <godot_cpp/classes/sprite2d.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/rect2.hpp>
#include <godot_cpp/variant/transform2d.hpp>

#include "packed.h"

using namespace godot;

namespace {

// ShadeRows' constants (checked by `check_shade_rows`).
constexpr int64_t ROWS = 256, WIDE = 32, CELLS_X = 64, CELLS_Y = 32, NAMES = 32, BODIES = 96, PARTS = 48, PART = 14, DRAWN_WIDE = 512, TEXELS_A_FRAME = 40000, TURNS = 3;
constexpr double KIND_BODY = 2.0, CELL = 32.0, ACROSS = 2.0, SIDE_MOST = 124.0, TOP_MOST = 240.0, BODY_LONG = 100.0, FAINT_FROM = 0.12, FAINT_TO = 0.3,
				 NEAREST = 24.0, FADE = 0.4, UNDER_SECONDS = 0.25, LONGER = 4.0, SAME_WAY = 0.98, ASKED_AT = 0.35, VIEW_MARGIN = 16.0;
// Actors', ShadeLight's and ShadeRooms' (checked too).
constexpr int64_t ACTORS = 1024, MOST = 16, ROW = 84, R_LONG = 4, R_FADE = 5, R_COLOUR = 6, R_FLOOR_AT = 10, R_LIGHTS = 14, R_BACK = 15, R_SHOWN = 17, R_BODY_DARK = 18, R_BODY_FADE = 19, R_POINTS = 20, POINT = 4;
constexpr double WHOLE_TO = 0.5;
constexpr double ENDLESS = 100000.0;

// The members read and written: C++ name, type.
#define SHADE_FIELDS(X) \
	X(rows, PACKED_FLOAT32_ARRAY) \
	X(rows_was, PACKED_FLOAT32_ARRAY) \
	X(cells, PACKED_BYTE_ARRAY) \
	X(cells_was, PACKED_BYTE_ARRAY) \
	X(_counts, PACKED_BYTE_ARRAY) \
	X(stands, PACKED_FLOAT32_ARRAY) \
	X(drawn, PACKED_BYTE_ARRAY) \
	X(thing_rows, PACKED_FLOAT32_ARRAY) \
	X(thing_quads, PACKED_VECTOR2_ARRAY) \
	X(thing_rooms, PACKED_INT32_ARRAY) \
	X(rooms, PACKED_FLOAT32_ARRAY) \
	X(pictures, PACKED_BYTE_ARRAY) \
	X(views, PACKED_VECTOR4_ARRAY) \
	X(long_shown, PACKED_FLOAT32_ARRAY) \
	X(slot_id, PACKED_INT32_ARRAY) \
	X(slot_node, PACKED_INT64_ARRAY) \
	X(slot_live, PACKED_BYTE_ARRAY) \
	X(slot_parts, PACKED_INT32_ARRAY) \
	X(slot_x, PACKED_FLOAT32_ARRAY) \
	X(slot_y, PACKED_FLOAT32_ARRAY) \
	X(slot_radius, PACKED_FLOAT32_ARRAY) \
	X(slot_strength, PACKED_FLOAT32_ARRAY) \
	X(slot_come, PACKED_FLOAT32_ARRAY) \
	X(slot_room, PACKED_INT32_ARRAY) \
	X(slot_longer, PACKED_FLOAT32_ARRAY) \
	X(slot_under, PACKED_FLOAT32_ARRAY) \
	X(slot_share, PACKED_FLOAT32_ARRAY) \
	X(slot_tile, PACKED_INT32_ARRAY) \
	X(slot_left, PACKED_FLOAT32_ARRAY) \
	X(slot_used, PACKED_INT32_ARRAY) \
	X(slot_bare, PACKED_BYTE_ARRAY) \
	X(slot_due, PACKED_BYTE_ARRAY) \
	X(slot_draw, PACKED_BYTE_ARRAY) \
	X(slot_box, PACKED_FLOAT32_ARRAY) \
	X(needs, PACKED_INT32_ARRAY) \
	X(part_node, PACKED_INT64_ARRAY) \
	X(part_texture, PACKED_INT64_ARRAY) \
	X(part_bits, PACKED_INT32_ARRAY) \
	X(part_size, PACKED_INT32_ARRAY) \
	X(parts, PACKED_FLOAT32_ARRAY) \
	X(bits, PACKED_BYTE_ARRAY)
#define SHADE_NUMBERS(X) \
	X(used, INT) \
	X(things, INT) \
	X(lost, INT) \
	X(pictures_wide, INT) \
	X(next, INT)

struct ShadeNames {
#define SR_DECLARE(id, type) StringName id;
	SHADE_FIELDS(SR_DECLARE)
	SHADE_NUMBERS(SR_DECLARE)
#undef SR_DECLARE
	StringName texture;
	ShadeNames() {
#define SR_INIT(id, type) this->id = StringName(#id);
		SHADE_FIELDS(SR_INIT)
		SHADE_NUMBERS(SR_INIT)
#undef SR_INIT
		texture = StringName("texture");
	}
};

ShadeNames *shade_names = nullptr;

const ShadeNames &sn() {
	if (shade_names == nullptr) {
		shade_names = memnew(ShadeNames);
	}
	return *shade_names;
}

// ShadeRows' `_smooth`.
double smooth(double t) {
	const double c = clampf(t, 0.0, 1.0);
	return c * c * (3.0 - 2.0 * c);
}

// ShadeRows' `_strong_at`: how strong the point light whose numbers begin at `p` is, `off` px from it.
double strong_at(const float *p, double off) {
	const double reach = p[3];
	return (double)p[2] * (reach > 0.0 ? smooth((1.0 - off / reach) / (1.0 - WHOLE_TO)) : 1.0);
}

// ShadeRows' `_far_of`.
double far_of(const float *p, double squared) {
	const double far = maxf(squared, 1.0);
	return p[3] > 0.0f ? far * far : far;
}

// GDScript's `move_toward` (the engine's Math::move_toward).
double toward(double from, double to, double delta) {
	return std::fabs(to - from) <= delta ? to : from + (to - from >= 0.0 ? 1.0 : -1.0) * delta;
}

// The slots' columns, as both calls use them.
struct Slots {
	Arr<PackedInt32Array> id, parts, tile;
	Arr<PackedByteArray> live, draw;
	Arr<PackedInt32Array> room;
	Arr<PackedFloat32Array> left;
	Arr<PackedInt32Array> part_bits, part_size;
	Arr<PackedFloat32Array> part;

	bool load(Object *o, const ShadeNames &k) {
		id.load(o, k.slot_id);
		parts.load(o, k.slot_parts);
		tile.load(o, k.slot_tile);
		live.load(o, k.slot_live);
		draw.load(o, k.slot_draw);
		room.load(o, k.slot_room);
		left.load(o, k.slot_left);
		part_bits.load(o, k.part_bits);
		part_size.load(o, k.part_size);
		part.load(o, k.parts);
		return id.n >= BODIES && parts.n >= BODIES && tile.n >= BODIES * 4 && live.n >= BODIES && draw.n >= BODIES && room.n >= BODIES && left.n >= BODIES && part_bits.n >= BODIES * PARTS &&
				part_size.n >= BODIES * PARTS * 2 && part.n >= BODIES * PARTS * PART;
	}

	int64_t count_of(int64_t s) { return clampi(parts[s], 0, PARTS); }
};

struct Gather : Slots {
	const StringName *texture = nullptr;
	Arr<PackedInt64Array> node, part_node, part_texture;
	Arr<PackedByteArray> due;
	Arr<PackedFloat32Array> box;
	Arr<PackedInt32Array> needs;

	// `_read_parts`.
	bool read(int64_t s) {
		double least = 0.0;
		double most = 0.0;
		double top = 0.0;
		bool known = true;
		Node2D *body = Object::cast_to<Node2D>(ObjectDB::get_instance((uint64_t)node[s]));
		if (body == nullptr) {
			parts[s] = 0;
			return true;
		}
		const Vector2 at = body->get_global_position();
		const double at_x = at.x;
		const double at_y = at.y;
		for (int64_t n = 0; n < count_of(s); n++) {
			const int64_t p = s * PARTS + n;
			float *to = part.p + p * PART;
			to[8] = 0.0f;
			Sprite2D *sprite = Object::cast_to<Sprite2D>(ObjectDB::get_instance((uint64_t)part_node[p]));
			if (sprite == nullptr || !sprite->is_visible_in_tree() || (double)sprite->get_modulate().a * (double)sprite->get_self_modulate().a < 0.5) {
				continue;
			}
			Object *shows = sprite->get(*texture);
			if (shows == nullptr) {
				continue;
			}
			if ((int64_t)shows->get_instance_id() != part_texture[p]) {
				known = false;
				continue;
			}
			if (part_bits[p] < 0) {
				continue;
			}
			const Rect2 rect = sprite->get_rect();
			const Transform2D turn = sprite->get_global_transform();
			const double a = turn.columns[0].x;
			const double b = turn.columns[0].y;
			const double c = turn.columns[1].x;
			const double d = turn.columns[1].y;
			const double det = a * d - b * c;
			const double wide = rect.size.x;
			const double tall = rect.size.y;
			if (std::fabs(det) < 0.000001 || wide < 1.0 || tall < 1.0) {
				continue;
			}
			const double ox = (double)turn.columns[2].x - at_x;
			const double oy = (double)turn.columns[2].y - at_y;
			double sheet_x = 0.0;
			double sheet_y = 0.0;
			if (sprite->is_region_enabled()) {
				const Rect2 region = sprite->get_region_rect();
				sheet_x = std::floor((double)region.position.x);
				sheet_y = std::floor((double)region.position.y);
			}
			const int64_t across = maxi(sprite->get_hframes(), 1);
			const int64_t frame = sprite->get_frame();
			const double frame_x = sheet_x + (double)(frame % across) * std::floor(wide);
			const double frame_y = sheet_y + (double)(frame / across) * std::floor(tall);
			double ux = d / det;
			double uy = -c / det;
			double u0 = -(ux * ox + uy * oy) - (double)rect.position.x;
			double vx = -b / det;
			double vy = a / det;
			double v0 = -(vx * ox + vy * oy) - (double)rect.position.y;
			if (sprite->is_flipped_h()) {
				ux = -ux;
				uy = -uy;
				u0 = wide - u0;
			}
			if (sprite->is_flipped_v()) {
				vx = -vx;
				vy = -vy;
				v0 = tall - v0;
			}
			const double x0 = rect.position.x;
			const double y0 = rect.position.y;
			const double x1 = x0 + wide;
			const double y1 = y0 + tall;
			const double from = ox + minf(a * x0, a * x1) + minf(c * y0, c * y1);
			const double until = ox + maxf(a * x0, a * x1) + maxf(c * y0, c * y1);
			const double over = oy + minf(b * x0, b * x1) + minf(d * y0, d * y1);
			const double under = oy + maxf(b * x0, b * x1) + maxf(d * y0, d * y1);
			const double all[PART] = { ux, uy, u0 + frame_x, vx, vy, v0 + frame_y, frame_x, frame_y, std::floor(wide), std::floor(tall), from, until, over, under };
			for (int64_t i = 0; i < PART; i++) {
				to[i] = (float)all[i];
			}
			least = minf(least, from);
			most = maxf(most, until);
			top = maxf(top, -over);
		}
		if (!known) {
			return false;
		}
		least = maxf(least, -SIDE_MOST);
		most = minf(most, SIDE_MOST);
		top = minf(top, TOP_MOST);
		const int64_t t = s * 4;
		const double tile_left = left[s];
		if (tile[t + 2] == 0 || least < tile_left + 1.0 || most > tile_left + (double)tile[t + 2] / ACROSS - 1.0 || top > (double)tile[t + 3] - 1.0) {
			box[s * 3] = (float)least;
			box[s * 3 + 1] = (float)most;
			box[s * 3 + 2] = (float)top;
			return false;
		}
		return true;
	}
};

struct Work : Slots {
	Arr<PackedFloat32Array> rows, was, stands, thing_rows, rooms, long_shown, x, y, radius, strength, come, longer, under, shares;
	Arr<PackedByteArray> cells, cells_was, counts, drawn, pictures, bits, bare;
	Arr<PackedVector2Array> quads;
	Arr<PackedInt32Array> thing_rooms, used_of;
	Arr<PackedVector4Array> views;
	int64_t used = 0;
	int64_t lost = 0;
	int64_t pictures_wide = 1;
	int64_t room_count = 0;

	bool is_near(const Vector2 *q) {
		if (views.n == 0) {
			return true;
		}
		const double x0 = minf(minf(q[0].x, q[1].x), minf(q[2].x, q[3].x)) - VIEW_MARGIN;
		const double x1 = maxf(maxf(q[0].x, q[1].x), maxf(q[2].x, q[3].x)) + VIEW_MARGIN;
		const double y0 = minf(minf(q[0].y, q[1].y), minf(q[2].y, q[3].y)) - VIEW_MARGIN;
		const double y1 = maxf(maxf(q[0].y, q[1].y), maxf(q[2].y, q[3].y)) + VIEW_MARGIN;
		for (int64_t v = 0; v < views.n; v++) {
			const Vector4 view = views[v];
			if (x1 >= view.x && x0 <= view.z && y1 >= view.y && y0 <= view.w) {
				return true;
			}
		}
		return false;
	}

	void clear_stands() {
		float *list = stands.p + (ACTORS + 1) * 4;
		const int64_t count = clampi((int64_t)list[0], 0, ACTORS);
		for (int64_t n = 0; n < count; n++) {
			stands[clampi((int64_t)list[(n + 1) * 4], 0, ACTORS) * 4 + 3] = 0.0f;
		}
		list[0] = 0.0f;
	}

	// `_draw_shape`.
	void draw_shape(int64_t s) {
		bare[s] = 1;
		for (int64_t n = 0; n < count_of(s); n++) {
			if (part[(s * PARTS + n) * PART + 8] > 0.0f) {
				bare[s] = 0;
			}
		}
		if (bare[s] != 0) {
			return;
		}
		const int64_t tile_x = tile[s * 4];
		const int64_t tile_y = tile[s * 4 + 1];
		const int64_t wide = tile[s * 4 + 2];
		const int64_t tall = tile[s * 4 + 3];
		if (tile_x < 0 || tile_y < 0 || wide < 0 || tall < 0 || tile_x + wide > DRAWN_WIDE || (tile_y + tall) * DRAWN_WIDE / 8 > drawn.n) {
			return;
		}
		const double from_left = left[s];
		for (int64_t j = 0; j < tall; j++) {
			std::memset(drawn.p + (((tile_y + j) * DRAWN_WIDE + tile_x) >> 3), 0, (size_t)(wide >> 3));
		}
		int64_t first = wide;
		int64_t last = -1;
		int64_t top = 0;
		for (int64_t n = 0; n < count_of(s); n++) {
			const int64_t p = s * PARTS + n;
			const float *of = part.p + p * PART;
			const double frame_wide = of[8];
			if (frame_wide <= 0.0) {
				continue;
			}
			const int64_t from = part_bits[p];
			const int64_t sheet_wide = part_size[p * 2];
			const int64_t sheet_tall = part_size[p * 2 + 1];
			if (from < 0 || from + (sheet_wide * sheet_tall + 7) / 8 > bits.n) {
				continue;
			}
			const double u_least = of[6];
			const double v_least = of[7];
			const double u_most = minf(u_least + frame_wide, (double)sheet_wide);
			const double v_most = minf(v_least + (double)of[9], (double)sheet_tall);
			const int64_t i0 = maxi(floori(((double)of[10] - from_left) * ACROSS), 0);
			const int64_t i1 = mini(ceili(((double)of[11] - from_left) * ACROSS), wide);
			const int64_t j0 = maxi(floori((double)of[12] + (double)tall), 0);
			const int64_t j1 = mini(ceili((double)of[13] + (double)tall), tall);
			const double ux = (double)of[0] / ACROSS;
			const double vx = (double)of[3] / ACROSS;
			for (int64_t j = j0; j < j1; j++) {
				const double ry = (double)j + 0.5 - (double)tall;
				const double rx = from_left + 0.5 / ACROSS;
				const double u0 = (double)of[0] * rx + (double)of[1] * ry + (double)of[2];
				const double v0 = (double)of[3] * rx + (double)of[4] * ry + (double)of[5];
				const int64_t row = (tile_y + j) * DRAWN_WIDE + tile_x;
				for (int64_t i = i0; i < i1; i++) {
					const double u = u0 + ux * (double)i;
					const double v = v0 + vx * (double)i;
					if (u < u_least || v < v_least || u >= u_most || v >= v_most || u < 0.0 || v < 0.0) {
						continue;
					}
					const int64_t bit = (int64_t)v * sheet_wide + (int64_t)u;
					if (((bits[from + (bit >> 3)] >> (bit & 7)) & 1) == 0) {
						continue;
					}
					drawn[(row + i) >> 3] |= (uint8_t)(1 << ((row + i) & 7));
					first = mini(first, i);
					last = maxi(last, i);
					top = maxi(top, tall - j);
				}
			}
		}
		used_of[s * 3] = (int32_t)first;
		used_of[s * 3 + 1] = (int32_t)(last + 1);
		used_of[s * 3 + 2] = (int32_t)top;
	}

	bool is_in(int64_t r, double px, double py) {
		if (r < 0 || r >= room_count) {
			return false;
		}
		const float *of = rooms.p + r * ROW;
		return px >= of[0] && py >= of[1] && px < of[2] && py < of[3];
	}

	int64_t room_at(double px, double py, int64_t now) {
		if (now >= 0 && is_in(now, px, py)) {
			return now;
		}
		for (int64_t r = 0; r < room_count; r++) {
			if (is_in(r, px, py)) {
				return r;
			}
		}
		return -1;
	}

	void stand(int64_t number, double px, double py, double wide, double tall) {
		float *to = stands.p + number * 4;
		to[0] = (float)px;
		to[1] = (float)py;
		to[2] = (float)wide;
		to[3] = (float)tall;
		float *list = stands.p + (ACTORS + 1) * 4;
		const int64_t count = mini((int64_t)list[0] + 1, ACTORS);
		list[0] = (float)count;
		list[count * 4] = (float)number;
	}

	// `_dark_was`.
	double dark_was(const float *r, double px, double py, double height, int64_t number, double way_x, double way_y) {
		const double kind = r[14];
		const double up = height / (double)r[15];
		double along = 0.0;
		double lies = 0.0;
		const double from_x = px - (double)r[0];
		const double from_y = py - (double)r[1];
		if (kind < -0.5) {
			if ((double)r[4] * way_y - (double)r[5] * way_x < SAME_WAY) {
				return 0.0;
			}
			const double x0 = from_x * (double)r[8];
			const double x1 = (px - (double)r[2]) * (double)r[8];
			const double y0 = from_y * (double)r[9];
			const double y1 = (py - (double)r[3]) * (double)r[9];
			const double met = maxf(minf(x0, x1), minf(y0, y1));
			const double left_at = minf(maxf(x0, x1), maxf(y0, y1));
			along = maxf(met, 0.0);
			if (met > left_at || left_at < 0.0 || along + up >= 1.0) {
				return 0.0;
			}
			const double side = px * (double)r[4] + py * (double)r[5];
			lies = minf(minf(side - (double)r[6], (double)r[7] - side) / maxf((double)r[11] * along * (double)r[10], 1.5), 1.0);
		} else if (kind < 0.5) {
			const double ray_x = px - (double)r[8];
			const double ray_y = py - (double)r[9];
			const double off = std::sqrt(ray_x * ray_x + ray_y * ray_y);
			if (ray_x * way_x + ray_y * way_y < off * SAME_WAY) {
				return 0.0;
			}
			const double out_x = -((double)r[3] - (double)r[1]);
			const double out_y = (double)r[2] - (double)r[0];
			const double past = (out_x * ray_x + out_y * ray_y) / (out_x * ((double)r[0] - (double)r[8]) + out_y * ((double)r[1] - (double)r[9]));
			if (!(past >= 1.0)) {
				return 0.0;
			}
			const double gone = off * (1.0 - 1.0 / past);
			const double in_by = minf((double)r[4] * from_x + (double)r[5] * from_y, (double)r[6] * (px - (double)r[2]) + (double)r[7] * (py - (double)r[3]));
			along = gone / (double)r[10];
			if (in_by <= 0.0 || along + up >= 1.0) {
				return 0.0;
			}
			lies = minf(in_by / maxf((double)r[11] * gone, 1.5), 1.0);
		} else {
			if (kind > 1.5 && (int64_t)r[16] == number) {
				return 0.0;
			}
			const double fall_x = r[2];
			const double fall_y = r[3];
			if (fall_x * way_x + fall_y * way_y < SAME_WAY) {
				return 0.0;
			}
			const double down = from_x * fall_x + from_y * fall_y;
			const double side_x = fall_y > 0.0 ? fall_y : -fall_y;
			const double side_y = fall_y > 0.0 ? -fall_x : fall_x;
			const double over = ((from_x * side_x + from_y * side_y) / maxf(1.0 + down / (double)r[11], 0.01) - (double)r[8]) / (double)r[9];
			along = down / (double)r[10];
			const double top = along + up;
			if (!(along >= 0.0 && top < 1.0 && over >= 0.0 && over < 1.0)) {
				return 0.0;
			}
			const int64_t texel_x = (int64_t)((double)r[4] + over * (double)r[6]);
			const int64_t texel_y = (int64_t)((double)r[5] + (1.0 - top) * (double)r[7]);
			if (kind > 1.5) {
				const int64_t spot = texel_y * DRAWN_WIDE + texel_x;
				lies = spot >= 0 && spot >> 3 < drawn.n && ((drawn[spot >> 3] >> (spot & 7)) & 1) != 0 ? 1.0 : 0.0;
			} else {
				const int64_t spot = (texel_y * pictures_wide + texel_x) * 2 + 1;
				lies = spot >= 0 && spot < pictures.n && pictures[spot] >= 128 ? 1.0 : 0.0;
			}
		}
		const double begins = r[30];
		if (begins > 0.0) {
			lies *= smooth((along * (double)r[10] / begins - 0.35) / 0.65);
		} else if (along * (double)r[10] < -begins) {
			return 0.0;
		}
		return lies * (double)r[12] * (1.0 - (double)r[13] * clampf(along, 0.0, 1.0));
	}

	double darkest_was(double px, double py, double height, int64_t number, double way_x, double way_y) {
		const uint8_t *cell = cells_was.p + (((floori(py / CELL) & (CELLS_Y - 1)) * CELLS_X) + (floori(px / CELL) & (CELLS_X - 1))) * NAMES;
		double darkest = 0.0;
		for (int64_t n = 0; n < NAMES; n++) {
			if (cell[n] == 0) {
				break;
			}
			darkest = maxf(darkest, dark_was(was.p + (int64_t)cell[n] * WIDE, px, py, height, number, way_x, way_y));
		}
		return darkest;
	}

	double least = 0.0;
	double most = 0.0;

	void reach(double ax, double ay, double bx, double by, double y0, double y1) {
		if (maxf(ay, by) < y0 || minf(ay, by) > y1) {
			return;
		}
		double from = ax;
		double to = bx;
		if (std::fabs(by - ay) > 0.001) {
			from = ax + (bx - ax) * clampf((y0 - ay) / (by - ay), 0.0, 1.0);
			to = ax + (bx - ax) * clampf((y1 - ay) / (by - ay), 0.0, 1.0);
		}
		least = minf(least, minf(from, to));
		most = maxf(most, maxf(from, to));
	}

	void enter(int64_t row, double ax, double ay, double bx, double by, double cx, double cy, double dx, double dy) {
		const double top = minf(minf(ay, by), minf(cy, dy));
		const double bottom = maxf(maxf(ay, by), maxf(cy, dy));
		const int64_t from = floori(top / CELL);
		const int64_t to = mini(floori(bottom / CELL), from + CELLS_Y - 1);
		for (int64_t line = from; line <= to; line++) {
			least = std::numeric_limits<double>::infinity();
			most = -std::numeric_limits<double>::infinity();
			const double y0 = maxf((double)line * CELL, top);
			const double y1 = minf((double)(line + 1) * CELL, bottom);
			reach(ax, ay, bx, by, y0, y1);
			reach(bx, by, cx, cy, y0, y1);
			reach(cx, cy, dx, dy, y0, y1);
			reach(dx, dy, ax, ay, y0, y1);
			if (least > most) {
				continue;
			}
			const int64_t first = floori(least / CELL);
			const int64_t last = mini(floori(most / CELL), first + CELLS_X - 1);
			for (int64_t column = first; column <= last; column++) {
				const int64_t cell = (line & (CELLS_Y - 1)) * CELLS_X + (column & (CELLS_X - 1));
				const int64_t had = counts[cell];
				if (had >= NAMES) {
					lost += 1;
					continue;
				}
				cells[cell * NAMES + had] = (uint8_t)row;
				counts[cell] = (uint8_t)(had + 1);
			}
		}
	}

	// `_step_body`.
	void step_body(int64_t s, double delta) {
		const int64_t of = id[s];
		if (of >= ACTORS) {
			return;
		}
		const double px = x[s];
		const double py = y[s];
		const bool lives = live[s] != 0;
		const int64_t first = used_of[s * 3];
		const int64_t last = used_of[s * 3 + 1];
		const double high = (double)used_of[s * 3 + 2];
		const bool has_shape = tile[s * 4 + 2] > 0 && last > first && high > 0.0;
		double now = come[s];
		double target = lives && has_shape && bare[s] == 0 ? (double)strength[s] : 0.0;
		int64_t in = room[s];
		if (lives) {
			const int64_t here = room_at(px, py, in);
			if (here != in || here < 0) {
				target = 0.0;
				if (now <= 0.0) {
					in = here;
					room[s] = (int32_t)here;
				}
			}
		}
		now = toward(now, target, delta / FADE);
		come[s] = (float)now;
		const double shown = smooth(now);
		if (lives) {
			long_shown[of] = (float)shown;
			stand(of + 1, px, py + 1.0, has_shape ? maxf(maxf(-((double)left[s] + (double)first / ACROSS), (double)left[s] + (double)last / ACROSS), 4.0) : 12.0, has_shape ? maxf(high, 8.0) : 32.0);
		} else if (now <= 0.0) {
			id[s] = -1;
			return;
		}
		if (now <= 0.0 || in < 0 || in >= room_count || !has_shape) {
			return;
		}
		const float *r = rooms.p + in * ROW;
		const double longer_to = minf(r[R_LONG], BODY_LONG / high);
		double by = longer[s];
		by = by <= 0.0 ? longer_to : by + (longer_to - by) * minf(delta * LONGER, 1.0);
		longer[s] = (float)by;
		int64_t lights = clampi((int64_t)r[R_LIGHTS], 0, MOST);
		const bool endless = lights == 0;
		lights = maxi(lights, 1);
		double all = 0.0;
		if (!endless) {
			for (int64_t n = 0; n < lights; n++) {
				const float *p = r + R_POINTS + n * POINT;
				const double dx = px - (double)p[0];
				const double dy = py - (double)p[1];
				all += strong_at(p, std::sqrt(dx * dx + dy * dy)) / far_of(p, dx * dx + dy * dy);
			}
		}
		for (int64_t n = 0; n < lights; n++) {
			double way_x = -(double)r[R_BACK];
			double way_y = -(double)r[R_BACK + 1];
			double far = ENDLESS;
			double share = 1.0;
			const int64_t u = s * MOST + n;
			if (!endless) {
				const float *p = r + R_POINTS + n * POINT;
				const double dx = px - (double)p[0];
				const double dy = py - (double)p[1];
				const double off = std::sqrt(dx * dx + dy * dy);
				const double strong = strong_at(p, off);
				share = strong > 0.0 ? strong / far_of(p, dx * dx + dy * dy) / all : 0.0;
				way_x = off > 0.001 ? dx / off : 0.0;
				way_y = off > 0.001 ? dy / off : 1.0;
				far = maxf(off, NEAREST);
				share *= smooth((share - FAINT_FROM) / (FAINT_TO - FAINT_FROM)) * strong;
				if (p[3] > 0.0f) {
					share = shares[u] < 0.0f ? share : toward(shares[u], share, delta / UNDER_SECONDS);
					shares[u] = (float)share;
					if (share <= 0.0) {
						under[u] = 0.0f;
						continue;
					}
				}
			}
			const double gone = clampf(darkest_was(px, py + 1.0, high * ASKED_AT, of + 1, way_x, way_y) / maxf(share, 0.01), 0.0, 1.0);
			under[u] = (float)toward(under[u], gone, delta / UNDER_SECONDS);
			const double dark = share * shown * (double)r[R_BODY_DARK] * (1.0 - (double)under[u]);
			if (dark <= 0.01) {
				continue;
			}
			if (used >= ROWS - 1) {
				lost += 1;
				continue;
			}
			used += 1;
			float *to = rows.p + used * WIDE;
			const double length = high * by;
			const double side_left = (double)left[s] + (double)first / ACROSS;
			const double wide = (double)(last - first) / ACROSS;
			const double foot = maxf(radius[s], 4.0) + 1.0;
			const double numbers[WIDE] = {
				px, py, way_x, way_y,
				(double)(tile[s * 4] + first), (double)(tile[s * 4 + 1] + tile[s * 4 + 3] - used_of[s * 3 + 2]), (double)(last - first), high,
				side_left, wide, length, far,
				dark, r[R_BODY_FADE], KIND_BODY, high,
				(double)(of + 1), 0.0, 0.0, 0.0,
				r[R_COLOUR], r[R_COLOUR + 1], r[R_COLOUR + 2], r[R_COLOUR + 3],
				r[0], r[1], r[R_FLOOR_AT], r[R_FLOOR_AT + 1],
				r[R_FLOOR_AT + 2], r[R_FLOOR_AT + 3], foot * 0.4 / std::sqrt(way_y * way_y + way_x * way_x * 0.16) + 2.0 * maxf(way_y, 0.0), r[R_SHOWN]
			};
			for (int64_t i = 0; i < WIDE; i++) {
				to[i] = (float)numbers[i];
			}
			const double side_x = way_y > 0.0 ? way_y : -way_y;
			const double side_y = way_y > 0.0 ? -way_x : way_x;
			const double wider = 1.0 + length / far;
			const double l = side_left - 1.0;
			const double m = side_left + wide + 1.0;
			const double end_x = px + way_x * (length + 1.0);
			const double end_y = py + way_y * (length + 1.0);
			enter(used, px + side_x * l - way_x, py + side_y * l - way_y, px + side_x * m - way_x, py + side_y * m - way_y, end_x + side_x * m * wider, end_y + side_y * m * wider,
					end_x + side_x * l * wider, end_y + side_y * l * wider);
		}
	}
};

} // namespace

PackedStringArray LightKernel::check_shade_rows(Object *object) const {
	PackedStringArray wrong;
	ERR_FAIL_NULL_V(object, wrong);
	const ShadeNames &k = sn();
#define SR_CHECK(id, type)                                                                \
	if (object->get(k.id).get_type() != Variant::type) {                                  \
		wrong.push_back(String("shade rows member ") + #id + " missing or retyped");      \
	}
	SHADE_FIELDS(SR_CHECK)
	SHADE_NUMBERS(SR_CHECK)
#undef SR_CHECK
#define SR_SAME(name)                                                         \
	if ((double)object->get(#name) != (double)name) {                         \
		wrong.push_back(String("shade rows constant ") + #name + " differs"); \
	}
	SR_SAME(ROWS) SR_SAME(WIDE) SR_SAME(CELLS_X) SR_SAME(CELLS_Y) SR_SAME(NAMES) SR_SAME(BODIES) SR_SAME(PARTS) SR_SAME(PART) SR_SAME(DRAWN_WIDE) SR_SAME(TEXELS_A_FRAME) SR_SAME(TURNS)
	SR_SAME(KIND_BODY) SR_SAME(CELL) SR_SAME(ACROSS) SR_SAME(SIDE_MOST) SR_SAME(TOP_MOST) SR_SAME(BODY_LONG) SR_SAME(FAINT_FROM) SR_SAME(FAINT_TO)
	SR_SAME(NEAREST) SR_SAME(FADE) SR_SAME(UNDER_SECONDS) SR_SAME(LONGER) SR_SAME(SAME_WAY) SR_SAME(ASKED_AT) SR_SAME(VIEW_MARGIN)
#undef SR_SAME
	// The other scripts' numbers, as ShadeRows' `OTHERS` lists them.
	const PackedFloat64Array others = object->get("OTHERS");
	const double own[] = { (double)ACTORS, (double)MOST, ENDLESS, (double)ROW, (double)R_LONG, (double)R_FADE, (double)R_COLOUR, (double)R_FLOOR_AT, (double)R_LIGHTS, (double)R_POINTS, (double)R_BACK, (double)R_SHOWN, (double)R_BODY_DARK, (double)R_BODY_FADE, (double)POINT, WHOLE_TO };
	const int64_t count = sizeof(own) / sizeof(own[0]);
	bool same = others.size() == count;
	for (int64_t i = 0; same && i < count; i++) {
		same = others[i] == own[i];
	}
	if (!same) {
		wrong.push_back("shade rows constant OTHERS differs");
	}
	return wrong;
}

int64_t LightKernel::shade_gather(Object *object, bool due_only) {
	ERR_FAIL_NULL_V(object, 0);
	const ShadeNames &k = sn();
	Gather g;
	const bool loaded = g.load(object, k);
	g.node.load(object, k.slot_node);
	g.part_node.load(object, k.part_node);
	g.part_texture.load(object, k.part_texture);
	g.due.load(object, k.slot_due);
	g.box.load(object, k.slot_box);
	g.needs.load(object, k.needs);
	g.texture = &k.texture;
	ERR_FAIL_COND_V(!loaded || g.node.n < BODIES || g.part_node.n < BODIES * PARTS || g.part_texture.n < BODIES * PARTS || g.due.n < BODIES || g.box.n < BODIES * 3 || g.needs.n < BODIES, 0);
	int64_t wanted = 0;
	int64_t texels = 0;
	int64_t turn = BODIES;
	if (!due_only) {
		std::memset(g.draw.p, 0, (size_t)g.draw.n);
		int64_t free_slots = 0;
		for (int64_t s = 0; s < BODIES; s++) {
			free_slots += g.id[s] == -1 ? 1 : 0;
		}
		turn = (BODIES - free_slots + TURNS - 1) / TURNS;
	}
	const int64_t from = object->get(k.next);
	int64_t next = from;
	for (int64_t n = 0; n < BODIES; n++) {
		const int64_t s = (from + n) % BODIES;
		if (g.id[s] < 0 || g.live[s] == 0 || g.room[s] < 0 || g.parts[s] == 0) {
			continue;
		}
		if (due_only) {
			if (g.due[s] == 0) {
				continue;
			}
		} else if ((texels >= TEXELS_A_FRAME || turn <= 0) && g.due[s] == 0) {
			continue;
		}
		if (!g.read(s)) {
			g.due[s] = 1;
			g.needs[wanted] = (int32_t)s;
			wanted += 1;
			continue;
		}
		g.due[s] = 0;
		g.draw[s] = 1;
		if (!due_only && texels < TEXELS_A_FRAME && turn > 0) {
			next = (s + 1) % BODIES;
		}
		texels += (int64_t)g.tile[s * 4 + 2] * (int64_t)g.tile[s * 4 + 3];
		turn -= 1;
	}
	if (next != from) {
		object->set(k.next, next);
	}
	return wanted;
}

void LightKernel::shade_work(Object *object, double delta) {
	ERR_FAIL_NULL(object);
	const ShadeNames &k = sn();
	Work w;
	const bool loaded = w.load(object, k);
	w.rows.load(object, k.rows);
	w.was.load(object, k.rows_was);
	w.stands.load(object, k.stands);
	w.thing_rows.load(object, k.thing_rows);
	w.rooms.load(object, k.rooms);
	w.long_shown.load(object, k.long_shown);
	w.x.load(object, k.slot_x);
	w.y.load(object, k.slot_y);
	w.radius.load(object, k.slot_radius);
	w.strength.load(object, k.slot_strength);
	w.come.load(object, k.slot_come);
	w.longer.load(object, k.slot_longer);
	w.under.load(object, k.slot_under);
	w.shares.load(object, k.slot_share);
	w.cells.load(object, k.cells);
	w.cells_was.load(object, k.cells_was);
	w.counts.load(object, k._counts);
	w.drawn.load(object, k.drawn);
	w.pictures.load(object, k.pictures);
	w.bits.load(object, k.bits);
	w.quads.load(object, k.thing_quads);
	w.thing_rooms.load(object, k.thing_rooms);
	w.used_of.load(object, k.slot_used);
	w.bare.load(object, k.slot_bare);
	w.views.load(object, k.views);
	w.pictures_wide = object->get(k.pictures_wide);
	w.room_count = w.rooms.n / ROW;
	ERR_FAIL_COND(!loaded || w.rows.n < ROWS * WIDE || w.was.n < ROWS * WIDE || w.stands.n < (ACTORS + 1) * 8 || w.long_shown.n < ACTORS || w.x.n < BODIES || w.y.n < BODIES ||
			w.radius.n < BODIES || w.strength.n < BODIES || w.come.n < BODIES || w.longer.n < BODIES || w.under.n < BODIES * MOST || w.shares.n < BODIES * MOST || w.cells.n < CELLS_X * CELLS_Y * NAMES ||
			w.cells_was.n < CELLS_X * CELLS_Y * NAMES || w.counts.n < CELLS_X * CELLS_Y || w.used_of.n < BODIES * 3 || w.bare.n < BODIES || w.thing_rows.n < w.thing_rooms.n * WIDE || w.quads.n < w.thing_rooms.n * 4);
	std::memset(w.cells.p, 0, (size_t)w.cells.n);
	std::memset(w.counts.p, 0, (size_t)w.counts.n);
	w.clear_stands();
	int64_t n = 0;
	for (int64_t t = 0; t < w.thing_rooms.n; t++) {
		const int64_t room = w.thing_rooms[t];
		const Vector2 *q = w.quads.p + t * 4;
		if (room < 0 || room >= w.room_count || w.thing_rows[t * WIDE + 12] <= 0.0f || !w.is_near(q)) {
			continue;
		}
		if (n >= ROWS - 1) {
			w.lost += 1;
			continue;
		}
		n += 1;
		std::memcpy(w.rows.p + n * WIDE, w.thing_rows.p + t * WIDE, sizeof(float) * (WIDE - 1));
		w.rows[n * WIDE + WIDE - 1] = w.rooms[room * ROW + R_SHOWN];
		w.enter(n, q[0].x, q[0].y, q[1].x, q[1].y, q[2].x, q[2].y, q[3].x, q[3].y);
	}
	w.used = n;
	for (int64_t s = 0; s < BODIES; s++) {
		if (w.id[s] >= 0) {
			if (w.draw[s] != 0) {
				w.draw_shape(s);
			}
			w.step_body(s, delta);
		}
	}
	object->set(k.things, n);
	object->set(k.used, w.used);
	object->set(k.lost, w.lost);
}

void LightKernel::_bind_shades() {
	ClassDB::bind_method(D_METHOD("check_shade_rows", "rows"), &LightKernel::check_shade_rows);
	ClassDB::bind_method(D_METHOD("shade_gather", "rows", "due_only"), &LightKernel::shade_gather);
	ClassDB::bind_method(D_METHOD("shade_work", "rows", "delta"), &LightKernel::shade_work);
}

void LightKernel::_free_shade_names() {
	if (shade_names != nullptr) {
		memdelete(shade_names);
		shade_names = nullptr;
	}
}
