// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A scattershot's pellet in flight (content/spells/carriers/scattershot/: its card's own look,
// `CarrierCard.look_shader`; docs/milestones/card-looks.md; the owner, 2026-12-17: "small pellets",
// small fast streaks that read as buckshot): the plain shot head (`core/projectiles/shot_head.gdshader`:
// read it for the instance, the quad kinds and why the fragment stage stays small), drawn by its
// include, so every fix to the head reaches the pellet, with the pellet's own core: a small square
// shot, lit from the top-left as the head is (its body measured as a square, `HEAD_BODY`), with no
// rays past it (`HEAD_RAY`), so a blast of them is a spray of hard pellets behind their streaks (every
// shot's trail), not a cloud of sparkling beads. Drawn at the art's detail as the head is (ART2), by
// its card's pair of head batches (`ProjectileManager.register_body(shader, MESH_HEAD)`), warmed
// before the first room with every card's look (`Spells.look_shaders`).

#define HEAD_BODY(q) max(abs(q.x), abs(q.y))
#define HEAD_RAY(a, r, reach) false

#include "res://core/projectiles/shot_head.gdshaderinc"
