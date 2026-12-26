// SPDX-License-Identifier: GPL-3.0-or-later
// The colour drained out of what stands still while time is stopped (the Pocket Watch;
// gameplay/feel/stopped_time_look.gd sets it once a frame, 0 while time goes on). Included by the shots'
// look (the enemies' ramp), by the material the enemies' bodies wear meanwhile, and by the shaders of the
// bodies that have one of their own.
#ifndef TIME_DRAIN_INC
#define TIME_DRAIN_INC

// 0: every colour as it is, 1: drained.
global uniform float time_drain;

// What is left of a drained colour: its lightness, a little cold and dim.
const vec3 DRAINED = vec3(0.80, 0.84, 0.92);
const float DRAIN_MOST = 0.94;

vec3 drained(vec3 c) {
	return mix(c, dot(c, vec3(0.299, 0.587, 0.114)) * DRAINED, time_drain * DRAIN_MOST);
}

#endif
