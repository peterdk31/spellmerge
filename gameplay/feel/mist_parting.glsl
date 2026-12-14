#[compute]
#version 450
// SPDX-License-Identifier: GPL-3.0-or-later
// Where bodies part a room's mist, worked out on the GPU (gameplay/feel/mist_parting_gpu.gd; the
// owner's decision of 2026-11-22, drawing only): MistParting's `work` (gameplay/feel/mist_parting.gd,
// and MoteKernel.part_work, native/src/feel_loops.cpp) a cell a thread. Each cell wants to be parted
// as much as the nearest of the grid's feet is near it (an oval REACH across and REACH_DOWN up and
// down, full well inside, easing out at its rim), and what it shows opens toward that by `opens` and
// closes by `closes`, closed below CLOSED. What it shows is kept in `state` (a float a cell, as the
// CPU keeps it) and written into `parted`, the R of a byte-a-channel image the mist's density pass
// samples (mist_density.gdshaderinc), as the CPU writes its R8 picture.
// The maths is the CPU's in floats (the CPU's own `opens` and `closes` in doubles): a cell may differ
// by a byte (tests/gameplay/feel/test_mist_parting_gpu.gd).

layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;

layout(set = 0, binding = 0, std430) restrict buffer State {
	float shown[];
} state;

layout(set = 0, binding = 1, rgba8) uniform restrict writeonly image2D parted;

layout(set = 0, binding = 2, std430) restrict readonly buffer Feet {
	vec2 at[];
} feet;

layout(push_constant, std430) uniform Push {
	ivec4 grid; // width, height, first foot, feet
	vec4 rates; // cell px, opens, closes, 1: every cell closed first (a new grid, `clear`)
	vec4 reach; // REACH, REACH_DOWN, CLOSED, unused
} push;

void main() {
	ivec2 xy = ivec2(gl_GlobalInvocationID.xy);
	int width = push.grid.x;
	if (xy.x >= width || xy.y >= push.grid.y) {
		return;
	}
	int at = xy.y * width + xy.x;
	float cell = push.rates.x;
	float reach = push.reach.x;
	float squash = reach / push.reach.y;
	vec2 middle = (vec2(xy) + 0.5) * cell;
	float wanted = 0.0;
	for (int k = 0; k < push.grid.w; k++) {
		vec2 foot = feet.at[push.grid.z + k];
		vec2 off = vec2(middle.x - foot.x, (middle.y - foot.y) * squash);
		float near = 1.0 - length(off) / reach;
		if (near > 0.0) {
			wanted = max(wanted, min(near * 2.0, 1.0));
		}
	}
	float was = push.rates.w > 0.5 ? 0.0 : state.shown[at];
	float now = wanted > was ? min(was + push.rates.y, wanted) : max(was - push.rates.z, wanted);
	if (now < push.reach.z && wanted <= 0.0) {
		now = 0.0;
	}
	state.shown[at] = now;
	imageStore(parted, xy, vec4(now, 0.0, 0.0, 1.0));
}
