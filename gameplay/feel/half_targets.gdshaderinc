// SPDX-License-Identifier: GPL-3.0-or-later
// What is drawn into a view's half-resolution target (gameplay/feel/half_targets.gd: the mist's
// thickness, the spell light's factor) tells which view it is drawn for by the canvas transform it is
// drawn through: the target's whose own (its `keys`: scale, origin x, origin y; far off for a target not
// drawn) is nearest.

int half_target_view_of(mat4 canvas, vec4 key_0, vec4 key_1, vec4 key_2, vec4 key_3) {
	int best = 0;
	float nearest = 1.0e30;
	for (int k = 0; k < 4; k++) {
		vec4 v = k == 0 ? key_0 : (k == 1 ? key_1 : (k == 2 ? key_2 : key_3));
		float d = abs(canvas[0][0] - v.x) * 4096.0 + abs(canvas[3][0] - v.y) + abs(canvas[3][1] - v.z);
		if (d < nearest) {
			nearest = d;
			best = k;
		}
	}
	return best;
}
