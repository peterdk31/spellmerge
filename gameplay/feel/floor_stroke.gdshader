shader_type canvas_item;
render_mode unshaded;
// A brushstroke on the floor (gameplay/feel/sweep_look.gd): the way a broom went, strand by strand. Each
// strand leaves a line of its own that wavers, thins and gives out; the dust is heaped in a ragged rim
// at both sides; it wears off strand by strand. One made by a burning broom is char, its embers cooling.
//
// Drawn in flat palette shades on the floor's own art pixels (two a world pixel), whatever its turn.
//
// A row: COLOR (heat, how hot its embers still are, 1 while it is being made, -), INSTANCE_CUSTOM (how far
// worn off, its length in px, half its width, its seed).

uniform vec3 dust_low : source_color = vec3(0.29, 0.275, 0.388);
uniform vec3 dust_mid : source_color = vec3(0.478, 0.463, 0.58);
uniform vec3 dust_high : source_color = vec3(0.639, 0.624, 0.722);
uniform vec3 char_low : source_color = vec3(0.078, 0.071, 0.122);
uniform vec3 char_mid : source_color = vec3(0.239, 0.165, 0.18);
uniform vec3 ember_low : source_color = vec3(0.561, 0.176, 0.165);
uniform vec3 ember_mid : source_color = vec3(0.878, 0.349, 0.184);
uniform vec3 ember_high : source_color = vec3(1.0, 0.635, 0.235);

const float PAD = 14.0;
// A strand's line is this wide (world px).
const float LINE = 1.5;

varying vec2 world;
varying vec2 local;
varying flat vec2 way;
varying flat vec4 more;
varying flat vec3 fire;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	way = normalize((MODEL_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xy + vec2(0.00001, 0.0));
	more = INSTANCE_CUSTOM;
	fire = COLOR.rgb;
	local = vec2((VERTEX.x + 0.5) * (more.y + 2.0 * PAD) - PAD, VERTEX.y * 2.0 * more.z);
}

float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell) + 32768) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// The middle of the art pixel this is on, in the stroke's own measure.
	vec2 off = (floor(world * 2.0) + 0.5) * 0.5 - world;
	vec2 p = local + vec2(dot(off, way), dot(off, vec2(-way.y, way.x)));
	float long = more.y;
	float half_wide = more.z;
	float seed = floor(more.w * 251.0);
	float side = p.y / half_wide;
	// Strands waver together, a little.
	float y = p.y + (noise(vec2(p.x * 0.035, seed)) - 0.5) * 3.0;
	float line = floor(y / LINE);
	float own = hash(vec2(line, seed));
	float tuft = hash(vec2(floor(line / 3.0), seed + 7.0));
	// Where this strand touched down and where it left the floor.
	float starts = -PAD + 22.0 * own + 10.0 * side * side;
	float ends = long + PAD * 0.5 - 12.0 * tuft - 14.0 * side * side;
	vec4 c = vec4(0.0);
	if (abs(side) < 1.0 && p.x > starts && p.x < ends) {
		// It gives out and takes hold again along its way.
		float hold = noise(vec2(p.x * 0.045 + own * 40.0, line * 0.9 + seed));
		float grain = hash(vec2(floor(p.x * 0.5), line + seed));
		float rim = smoothstep(0.82, 0.96, abs(side));
		float thick = 0.42 + 0.34 * tuft + 0.35 * rim - 0.9 * abs(hold - 0.55);
		// Worn off strand by strand, from where it began.
		float worn = more.x * 1.5 - 0.3 * clamp(p.x / max(long, 1.0), 0.0, 1.0);
		thick -= 1.1 * smoothstep(0.0, 1.0, worn - 0.35 * own);
		if (thick > 0.3 + 0.3 * grain) {
			vec3 cold = rim > 0.5 && grain > 0.5 ? dust_high : (own + 0.4 * rim > 0.6 ? dust_mid : dust_low);
			float alpha = cold == dust_low ? 0.55 : 0.7;
			if (fire.x > 0.0) {
				float burnt = step(own * 0.8 + 0.1, fire.x);
				float near = fire.z > 0.5 ? clamp(1.0 - (long - p.x) / 110.0, 0.0, 1.0) : 0.0;
				float hot = max(fire.y * 0.55, near) * (0.55 + 0.75 * noise(vec2(p.x * 0.12, line)));
				vec3 scorched = hot > 0.72 ? ember_high : (hot > 0.48 ? ember_mid : (hot > 0.26 ? ember_low : (own > 0.55 ? char_mid : char_low)));
				cold = mix(cold, scorched, burnt);
				alpha = mix(alpha, 0.8, burnt);
			}
			c = vec4(cold, alpha * (1.0 - smoothstep(0.75, 1.0, more.x)));
		}
	}
	COLOR = c;
}
