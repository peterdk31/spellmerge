shader_type canvas_item;
// The four colours that wind down his shaft, laid on with a wet brush: each goes round the light in the middle, behind it
// and before it, thinner as it turns away.

uniform vec2 size = vec2(42.0, 342.0);
uniform float clock = 0.0;

const vec3 COLOURS[4] = vec3[4](vec3(0.94, 0.34, 0.18), vec3(0.12, 0.68, 0.76), vec3(0.42, 0.74, 0.22), vec3(0.60, 0.26, 0.82));
const vec3 INK = vec3(0.106, 0.071, 0.149);

void fragment() {
	vec2 at = floor(UV * size) + 0.5;
	vec4 seen = vec4(0.0);
	// Those behind first, then those before.
	for (int half_turn = 0; half_turn < 2; half_turn++) {
		for (int which = 0; which < 4; which++) {
			float turn = at.y / 27.0 - clock * 0.8 + float(which) * 1.5708;
			float toward = cos(turn);
			float before = step(-0.05, toward);
			float swell = 0.75 + 0.35 * sin(at.y / 19.0 + float(which) * 2.4);
			float half_wide = 1.3 + 3.2 * max(toward, 0.0) * swell;
			float off = at.x - size.x * 0.5 - sin(turn) * 14.0;
			float held = step(abs(off), half_wide) * step(0.5, float(half_turn) * before + float(1 - half_turn) * (1.0 - before));
			// An ink line down its shaded side; the wash stands darker beside it.
			float line = step(half_wide - 1.2, off) * step(0.15, toward);
			vec3 wash = COLOURS[which] * (0.90 + 0.18 * step(off, 0.0));
			seen = mix(seen, vec4(mix(wash, INK, line), mix(0.42, 1.0, before)), held);
		}
	}
	// They come out of the dark under the carpet and thin out over the hub.
	seen.a *= smoothstep(0.0, 14.0, at.y) * (1.0 - smoothstep(size.y - 26.0, size.y, at.y));
	COLOR = seen;
}
