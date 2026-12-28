shader_type canvas_item;
render_mode unshaded;
// The tracks the Old Broom sweeps for a row of its shots (gameplay/ai/swept_look.gd): one quad a track, as long as its
// shot will fly. Strands of straw draw the dust aside and leave the stone bare in fine lines, a ridge of dust along both
// edges with the row's own colour in it. Drawn on the world's art pixels (two a unit).
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.3, 1.0);
// How wide a track is (px), how far it has run out, how far its shot has come (below 0: it has not left), and how much
// of the whole is there (0 to 1).
uniform float wide = 20.0;
uniform float grown = 0.0;
uniform float passed = -1.0;
uniform float shown = 1.0;

const float LONGEST = 4096.0;
const float SETTLES = 90.0;
const vec3 BARE = vec3(0.66, 0.60, 0.51);
const vec3 DUST = vec3(0.83, 0.77, 0.66);
const vec3 SHADE = vec3(0.13, 0.11, 0.11);

varying flat vec2 track;

void vertex() {
	track = vec2(floor(COLOR.r * 32.0), COLOR.g * LONGEST);
}

float hash(vec2 at) {
	at = fract(at * vec2(0.1031, 0.1137));
	at += dot(at, at.yx + 19.19);
	return fract((at.x + at.y) * at.x * 43.0);
}

void fragment() {
	vec2 p = floor(vec2(UV.x * track.y, (UV.y - 0.5) * wide) * 2.0) * 0.5 + 0.25;
	float strand = floor(p.y);
	float own = hash(vec2(strand + 37.0, track.x + 3.0));
	// Its front is as ragged as the straw that draws it.
	float front = grown - own * 16.0;
	float across = abs(p.y) / (wide * 0.5);
	float worn = hash(vec2(floor(p.x / (5.0 + 9.0 * own)) + track.x * 61.0, strand + 11.0));
	bool ridge = across > 0.78;
	vec3 colour = own > 0.55 ? BARE : SHADE;
	float there = own > 0.55 ? 0.34 * step(0.22, worn) : own < 0.3 ? 0.3 * step(0.3, worn) : 0.05;
	if (ridge) {
		// The dust it drew aside, in lumps, the row's colour glinting in it.
		float lump = hash(vec2(floor(p.x / 3.0) + track.x * 29.0, strand));
		colour = lump > 0.62 ? mix(DUST, tint.rgb, 0.75) : DUST;
		there = lump > 0.34 ? 0.62 : 0.12;
	}
	// Its colour runs along with its front, and lies faintly in all of it.
	float lead = clamp(1.0 - (front - p.x) / 46.0, 0.0, 1.0) * (1.0 - smoothstep(0.0, 40.0, passed));
	colour = mix(colour, tint.rgb, 0.25 + 0.6 * lead);
	there = max(there, lead * 0.6 * step(0.25, worn));
	// The dust settles again behind the shot, grain by grain.
	float settled = passed < 0.0 ? 0.0 : clamp((passed - p.x) / SETTLES, 0.0, 1.0);
	// Its row on the way, the track steps back: the shots tell their way themselves, and the next row's are the news.
	there *= 1.0 - 0.6 * smoothstep(0.0, 70.0, passed);
	there *= 1.0 - smoothstep(worn * 0.5, worn * 0.5 + 0.5, settled);
	COLOR = vec4(colour, there * step(p.x, front) * shown);
}
