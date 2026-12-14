// SPDX-FileCopyrightText: 2026 peterdk31 and Spellmerge contributors
// SPDX-License-Identifier: GPL-3.0-or-later
//
// `BodyKernel.wake_bodies`: Flow's room life's second pass in one call (the run's frame, 2026-12-14),
// `RoomLife.wake`'s loop over the open bodies after their places are found (`RoomLife._wake_one`,
// gameplay/flow/room_life.gd, is the reference and the fallback): each body in a piece whose count is
// up may rest (`RoomLife.may_rest`, asked until one may), and each place still asleep is woken by the
// first body in it that acts (`RoomLife.keeps_awake`). Simulation: the same to the bit, in id order.
//
// It reads each body through its node by the actor table's instance ids (native/README.md, "Bodies read
// by a kernel": typed `Node` calls and `get` of a member by name, on the calling thread, in id order),
// calls no script method, and writes only the room life's own arrays (`awake`, `woken`) in place.
// A body whose place GDScript must find (`ASK_GDSCRIPT`: another manager's) stops the pass and is
// handed back: GDScript takes that one and calls again past it, so the order is the GDScript's.
// It is called only while no node came or went in the steps (`TreeLater.settled`): `TreeLater.in_play`
// is then `is_inside_tree()`. tests/gameplay/flow/test_room_life.gd plays both side by side.
//
// `BodyKernel.party_points`: the party's points a tick (`Flow.gd_gather_party`, gameplay/flow/flow.gd, the
// reference and the fallback), where the laying wants pieces laid: every open body in play that a seat
// drives or owns, or of the wizards' team, its place in the body table carried into the room's pixels.
// Only the actor table's arrays are read (`body_flags`, its seats, teams and places); the points are
// written into the caller's array. Simulation: the same to the bit (tests/gameplay/flow/test_room_life.gd).

#include "body_kernel.h"

#include <godot_cpp/classes/node.hpp>
#include <godot_cpp/core/object.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/transform2d.hpp>

using namespace godot;

namespace {

// `RoomGrid.ASK_GDSCRIPT`, as body_kernel.cpp has it (checked by `configure`, which `wake_bodies` needs).
constexpr int64_t ASK_GDSCRIPT = -2;

// The actor behind an instance id, or null (`Actors.node_of(id) as Actor`): freed, no node, or a node
// that is no actor (an actor has `_dying`, a bool).
Node *actor_of(const int64_t *node_ids, int64_t nodes, int64_t id) {
	static const StringName DYING("_dying");
	if (id < 0 || id >= nodes || node_ids[id] == 0) {
		return nullptr;
	}
	Node *node = Object::cast_to<Node>(ObjectDB::get_instance((uint64_t)node_ids[id]));
	if (node == nullptr || node->get(DYING).get_type() != Variant::BOOL) {
		return nullptr;
	}
	return node;
}

} // namespace

Vector3i BodyKernel::wake_bodies(Object *table, const PackedInt32Array &ids, int64_t from, int64_t count, const PackedInt32Array &places,
		const PackedInt32Array &counts, int64_t unlay_ticks, bool strays, const PackedByteArray &awake, const PackedInt32Array &woken, int64_t woke,
		int64_t team_world, int64_t none) const {
	static const StringName NODE("_node");
	static const StringName STILL("still");
	static const StringName SEAT("_seat");
	static const StringName HOME_SEAT("_home_seat");
	static const StringName DYING("_dying");
	static const StringName LEAVING("_leaving");
	static const StringName CONTROLLER("controller");
	static const StringName HOME_CONTROLLER("home_controller");
	static const StringName SEAT_OF("seat");
	static const StringName TEAM("team");
	static const StringName IDLE_TEAM("idle_team");
	const Vector3i refused(-1, (int32_t)woke, strays ? 1 : 0);
	ERR_FAIL_COND_V_MSG(!_ready, refused, "BodyKernel: configure it first");
	ERR_FAIL_NULL_V_MSG(table, refused, "BodyKernel.wake_bodies: no actor table");
	ERR_FAIL_COND_V_MSG(from < 0 || count > ids.size() || count > places.size(), refused, "BodyKernel.wake_bodies: the ids or the places are fewer than count");
	const PackedInt64Array nodes = table->get(NODE);
	const PackedByteArray still = table->get(STILL);
	const PackedInt32Array seats = table->get(SEAT);
	const PackedInt32Array home_seats = table->get(HOME_SEAT);
	const int64_t n_nodes = nodes.size();
	ERR_FAIL_COND_V_MSG(seats.size() < n_nodes || home_seats.size() < n_nodes, refused, "BodyKernel.wake_bodies: the actor table's seats are fewer than its nodes");
	const int64_t places_awake = awake.size();
	const int64_t places_counted = counts.size();
	// The room life's arrays, written through their buffers (native/README.md, "The object's arrays").
	uint8_t *awake_out = const_cast<uint8_t *>(awake.ptr());
	int32_t *woken_out = const_cast<int32_t *>(woken.ptr());
	const int64_t woken_room = woken.size();
	const int64_t *node_ids = nodes.ptr();
	const int32_t *id_of = ids.ptr();
	const int32_t *place_of = places.ptr();
	const int32_t *count_of = counts.ptr();
	for (int64_t n = from; n < count; n++) {
		const int64_t place = place_of[n];
		if (place == ASK_GDSCRIPT) {
			// Its place is GDScript's to find: handed back, the pass so far kept.
			return Vector3i((int32_t)n, (int32_t)woke, strays ? 1 : 0);
		}
		const int64_t id = id_of[n];
		if (place >= 0 && place < places_counted && count_of[place] >= unlay_ticks && !strays) {
			// `RoomLife.may_rest`: a body in the tree, not dying nor leaving, that no seat drives or owns.
			Node *body = actor_of(node_ids, n_nodes, id);
			strays = body != nullptr && body->is_inside_tree() && !(bool)body->get(DYING) && !(bool)body->get(LEAVING) &&
					seats[id] == none && home_seats[id] == none;
		}
		if (place >= 0 && place < places_awake && awake_out[place] == 0) {
			Node *body = actor_of(node_ids, n_nodes, id);
			if (body == nullptr || !body->is_inside_tree() || (bool)body->get(DYING)) {
				continue;
			}
			// `RoomLife.keeps_awake`: a body a seat drives acts; else one not still that is no world prop.
			bool keeps = false;
			Object *controller = body->get(CONTROLLER);
			if (controller != nullptr && (int64_t)controller->get(SEAT_OF) >= 0) {
				keeps = true;
			} else {
				const bool is_still = id >= 0 && id < still.size() && still[id] != 0;
				Object *home = body->get(HOME_CONTROLLER);
				const int64_t team = home != nullptr ? (int64_t)home->get(TEAM) : (int64_t)body->get(IDLE_TEAM);
				keeps = !is_still && team != team_world;
			}
			if (keeps) {
				if (woke >= woken_room) {
					// No room left to list it (never, as a place wakes once and the list holds every
					// place): handed back as a body GDScript takes, the pass so far kept.
					return Vector3i((int32_t)n, (int32_t)woke, strays ? 1 : 0);
				}
				awake_out[place] = 1;
				woken_out[woke] = (int32_t)place;
				woke++;
			}
		}
	}
	return Vector3i((int32_t)count, (int32_t)woke, strays ? 1 : 0);
}

int64_t BodyKernel::party_points(Object *table, const PackedInt32Array &ids, int64_t count, const Transform2D &inverse, const PackedVector2Array &out,
		int64_t flag_body, int64_t none, int64_t team_wizards) const {
	static const StringName BODY_FLAGS("body_flags");
	static const StringName OPEN("_open");
	static const StringName SEAT("_seat");
	static const StringName HOME_SEAT("_home_seat");
	static const StringName TEAM("_team");
	static const StringName PLACES("places");
	ERR_FAIL_NULL_V_MSG(table, -1, "BodyKernel.party_points: no actor table");
	ERR_FAIL_COND_V_MSG(count < 0 || count > ids.size() || count > out.size(), -1, "BodyKernel.party_points: the ids or the points are fewer than count");
	const PackedByteArray flags = table->get(BODY_FLAGS);
	const PackedByteArray open = table->get(OPEN);
	const PackedInt32Array seats = table->get(SEAT);
	const PackedInt32Array home_seats = table->get(HOME_SEAT);
	const PackedInt32Array teams = table->get(TEAM);
	const PackedVector2Array places = table->get(PLACES);
	const int64_t size = flags.size();
	ERR_FAIL_COND_V_MSG(open.size() < size || seats.size() < size || home_seats.size() < size || teams.size() < size || places.size() < size, -1,
			"BodyKernel.party_points: the actor table's arrays are fewer than its bodies' flags");
	const int32_t *id_of = ids.ptr();
	// The caller's array, written through its buffer (native/README.md, "The object's arrays").
	Vector2 *points = const_cast<Vector2 *>(out.ptr());
	int64_t found = 0;
	for (int64_t n = 0; n < count; n++) {
		const int64_t id = id_of[n];
		ERR_FAIL_COND_V_MSG(id < 0 || id >= size, -1, "BodyKernel.party_points: an id past the actor table");
		// No body in play (never there, or gone); a downed wizard still counts.
		if ((flags[id] & flag_body) == 0) {
			continue;
		}
		// `Actors.seat_of`, `home_seat_of`, `team_of`: NONE for an id not open.
		const bool is_open = open[id] != 0;
		const int64_t seat = is_open ? (int64_t)seats[id] : none;
		const int64_t home = is_open ? (int64_t)home_seats[id] : none;
		const int64_t team = is_open ? (int64_t)teams[id] : none;
		if (seat != none || home != none || team == team_wizards) {
			points[found] = inverse.xform(places[id]);
			found++;
		}
	}
	return found;
}
