shader_type canvas_item;
// A floor that gives way (floor_break_look.gd; `FloorBreak`): one quad over the room's floor. Each piece (`map`) first
// cracks, seams running out from its middle with light in them, then breaks into shards that drop one after another,
// smaller and darker, into the hole that is there from then on (`fallen`).
const int MOST = 24;
uniform sampler2D floor_art : source_color, filter_nearest;
uniform sampler2D fallen : source_color, filter_nearest;
uniform sampler2D map : filter_nearest;
uniform vec2 size = vec2(864.0, 544.0);
// By piece: its middle (px) and when it falls (z, s); and the seconds since it all began.
uniform vec3 pieces[MOST];
uniform float clock = 0.0;
uniform float cracks = 2.4;
// How much brighter it is drawn, for the dark that comes over it (a boss's night).
uniform float lift = 1.0;
uniform vec4 seam : source_color = vec4(0.95, 0.76, 0.35, 1.0);

const float SHARD = 15.0;
const float DROP = 0.62;
const float RUNS = 0.5;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec2 middle_of(vec2 cell) {
	return (cell + 0.18 + 0.64 * vec2(hash(cell), hash(cell + 57.0))) * SHARD;
}

// The shard `p` lies in (its middle), and how far `p` is from the next one (px).
vec3 shard_at(vec2 p) {
	vec2 cell = floor(p / SHARD);
	vec2 best = vec2(0.0);
	float near = 1e9;
	float next = 1e9;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 at = middle_of(cell + vec2(float(x), float(y)));
			float far = distance(p, at);
			if (far < near) {
				next = near;
				near = far;
				best = at;
			} else if (far < next) {
				next = far;
			}
		}
	}
	return vec3(best, next - near);
}

int piece_at(vec2 p) {
	return int(round(textureLod(map, p / size, 0.0).r * 255.0)) - 1;
}

void fragment() {
	// On the art's own pixels, two a pixel of the world.
	vec2 p = (floor(UV * size * 2.0) + 0.5) * 0.5;
	int own = piece_at(p);
	vec4 shown = vec4(0.0);
	if (own >= 0 && own < MOST) {
		vec3 piece = pieces[own];
		float since = clock - piece.z;
		vec3 shard = shard_at(p);
		if (since < 0.0) {
			float share = clamp(since / cracks + 1.0, 0.0, 1.0);
			// The seams run out from the middle, and open.
			float out_to = share * 120.0;
			float ran = clamp((out_to - distance(p, piece.xy) * (0.8 + 0.5 * hash(shard.xy))) / 14.0, 0.0, 1.0);
			float wide = 0.9 + 1.9 * share * share;
			if (share > 0.0 && ran > 0.0 && shard.z < wide * ran) {
				float lit = smoothstep(0.25, 1.0, share);
				float core = step(shard.z, wide * 0.6);
				shown = vec4(mix(vec3(0.05, 0.03, 0.06), seam.rgb * lift, core * lit), 0.95);
			} else if (share > 0.55) {
				// The shards sink a little, each by its own.
				shown = vec4(0.05, 0.03, 0.06, 0.34 * (share - 0.55) / 0.45 * hash(shard.xy + 3.0));
			}
		} else {
			shown = textureLod(fallen, p / size, 0.0);
			shown.rgb *= lift;
			float late = RUNS * (0.45 * hash(shard.xy + 9.0) + 0.55 * clamp(distance(shard.xy, piece.xy) / 80.0, 0.0, 1.0));
			float fall = clamp((since - late) / DROP, 0.0, 1.0);
			float left = 1.0 - fall * fall * 0.85;
			vec2 from = shard.xy + (p - shard.xy) / left;
			vec3 was = shard_at(from);
			if (fall < 1.0 && distance(was.xy, shard.xy) < 0.01 && was.z > 0.8 && piece_at(from) == own) {
				vec4 stone = textureLod(floor_art, from / size, 0.0);
				float deep = 1.0 - fall;
				shown = mix(shown, vec4(stone.rgb * (0.25 + 0.75 * deep), 1.0), stone.a * smoothstep(0.0, 0.25, deep));
			}
		}
	}
	COLOR = shown * COLOR;
}
