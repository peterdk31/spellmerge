// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// A body whose time stands still (gameplay/feel/stopped_time_look.gd): the sprite as it is, its colour
// drained as far as `time_drain` says; the plain sprite at 0, so it is put on and taken off unseen.

#include "res://core/display/time_drain.gdshaderinc"

void fragment() {
	COLOR.rgb = drained(COLOR.rgb);
}
