// The hub's veil (hub_dark.gd): black over the whole room, lifted in blocks behind the reveal's front, each block
// through three steps over three frames. One rectangle: which step a block stands at follows from how far its
// middle is from the reveal's origin and where the front was in the last frames, so nothing is kept a block.
// `HubDark.veil_at` is the same sum.
shader_type canvas_item;
render_mode unshaded;

uniform vec2 origin;
// The front now and one, two and three frames ago (all 0: black everywhere).
uniform vec4 fronts;
// The veil of a block passed this frame, the last and the one before.
uniform vec3 steps;
uniform float block = 8.0;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float away = distance((floor(at / block) + 0.5) * block, origin);
	float veil = 0.0;
	if (away >= fronts.x) {
		veil = 1.0;
	} else if (away >= fronts.y) {
		veil = steps.x;
	} else if (away >= fronts.z) {
		veil = steps.y;
	} else if (away >= fronts.w) {
		veil = steps.z;
	}
	COLOR = vec4(0.0, 0.0, 0.0, veil);
}
