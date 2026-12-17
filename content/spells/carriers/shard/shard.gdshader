// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A shard in flight (content/spells/carriers/shard/: its card's own look, `CarrierCard.look_shader`;
// docs/milestones/card-looks.md), the crystal and the lesser shards it shatters into alike (a shard
// is drawn at its own, smaller radius): the plain shot head (`core/projectiles/shot_head.gdshader`:
// read it for the instance, the quad kinds and why the fragment stage stays small), drawn by its
// include, so every fix to the head reaches the shard, with the shard's own core: a long six-sided
// crystal standing on its point, lit from the top-left (`HEAD_BODY`: as tall as half again its width
// each way), with a glint two pixels long out of its top and bottom points (`HEAD_RAY`), where the plain
// head is a round bead with a `+`. Drawn at the art's detail as the head is (ART2), by its card's pair
// of head batches (`ProjectileManager.register_body(shader, MESH_HEAD)`), warmed before the first room
// with every card's look.

// The crystal: a hexagon twice as tall as it is wide (its sides at |x| = r / 2, its points at
// |y| = r * 1.5), and glints out of its points.
#define HEAD_BODY(q) max(abs(q.x) * 2.0, (abs(q.y) + abs(q.x)) * 0.6667)
#define HEAD_RAY(a, r, reach) (a.x == 0.0 && a.y > r * 1.5 && a.y <= r * 1.5 + 2.0)

#include "res://core/projectiles/shot_head.gdshaderinc"
