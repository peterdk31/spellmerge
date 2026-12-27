// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
// A body whose time stands still (gameplay/feel/stopped_time_look.gd): the sprite as it is, its colour
// drained as far as `time_drain` says; the plain sprite at 0, so it is put on and taken off unseen. The
// spells' light is on it as on the sprite it stands for, before the colour goes.

#include "res://core/display/time_drain.gdshaderinc"
#include "res://gameplay/feel/lit_body.gdshaderinc"

void vertex() {
	LIT_BODY_VERTEX(0)
}

void fragment() {
	LIT_BODY(1.0)
	COLOR.rgb = drained(COLOR.rgb);
}
