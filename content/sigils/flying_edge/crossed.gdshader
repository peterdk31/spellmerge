// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha, world_vertex_coords;

// A burst's edge in flight: two cuts across each other (edge_head.gdshaderinc).
#define CROSSED

#include "res://content/sigils/flying_edge/edge_head.gdshaderinc"
