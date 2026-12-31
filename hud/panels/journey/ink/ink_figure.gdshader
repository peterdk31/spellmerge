shader_type canvas_item;
// One of the party in pen and wash: its own pixels in a few flat watered colours with the map's ink for its lines; or,
// `halo`, only the paper left bare round it, drawn under it.

uniform bool halo = false;

const vec3 INK = vec3(0.106, 0.071, 0.149);
const vec3 PAPER = vec3(0.992, 0.945, 0.827);

float tooth(vec2 at) {
	vec3 p = fract(vec3(at.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec4 own = texture(TEXTURE, UV);
	if (halo) {
		float held = own.a;
		for (int turn = 0; turn < 8; turn++) {
			float angle = float(turn) * 0.7854;
			held = max(held, texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * 2.0 * TEXTURE_PIXEL_SIZE).a);
		}
		COLOR = vec4(PAPER, step(0.5, held));
	} else {
		float most = max(own.r, max(own.g, own.b));
		vec3 wash = clamp(own.rgb * 1.22 + 0.13, 0.0, 1.0);
		wash = floor(wash * 5.0 + 0.5) / 5.0;
		// The wash catches on the paper's grain.
		float grain = tooth(floor(UV / TEXTURE_PIXEL_SIZE));
		wash = mix(wash * PAPER, PAPER, step(0.86, grain) * 0.22);
		COLOR = vec4(mix(INK, wash, step(0.27, most)), step(0.5, own.a));
	}
}
