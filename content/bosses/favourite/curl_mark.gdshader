shader_type canvas_item;
render_mode unshaded;
// Where a staff the King planted goes on casting without him (gameplay/actor/stand_marks.gd): his own curl, drawn in
// light on the floor. It winds out of the point the shots come from as the staff is planted, horn after horn, with his
// gem and his studs on it, turns while it casts, and winds back in when it is over.
uniform vec4 gold : source_color = vec4(1.0, 0.82, 0.28, 1.0);
uniform vec4 pale : source_color = vec4(1.0, 0.98, 0.80, 1.0);
uniform vec4 warm : source_color = vec4(0.95, 0.60, 0.16, 1.0);
uniform vec4 gem : source_color = vec4(0.30, 0.95, 0.90, 1.0);
uniform vec4 stud : source_color = vec4(0.85, 0.32, 0.85, 1.0);
uniform vec2 size = vec2(80.0);
// How far it has come (0 to 1), and how far it has turned (radians).
uniform float shown = 0.0;
uniform float turned = 0.0;

// How many times it winds round, how far out it begins and how much farther it ends (px).
const float WINDS = 1.62;
const float BEGINS = 4.0;
const float WIDENS = 22.0;
// Along it (0 to 1): its first horn and how far apart they are, its gem, its first stud and how far apart those are.
const int HORNS = 5;
const vec2 HORNS_AT = vec2(0.52, 0.1075);
const float GEM_AT = 0.80;
const int STUDS = 3;
const vec2 STUDS_AT = vec2(0.575, 0.1625);

// How far out it is at `t` along it.
float out_at(float t) {
	return BEGINS + WIDENS * pow(t, 0.85);
}

// How far round from the place `t` along it a pixel at the angle `round_at` and `r` px out is (px).
float beside(float t, float round_at, float r) {
	return (mod(round_at - t * WINDS * TAU + PI, TAU) - PI) * r;
}

// How much of what sits at `t` along it is there, once it has wound out as far as `grown`.
float there(float t, float grown) {
	return smoothstep(-0.03, 0.15, grown - t);
}

void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	float r = length(p);
	float round_at = mod(atan(p.y, p.x) - turned, TAU);
	float grown = shown * (2.0 - shown);
	float body = 0.0;
	float lit = 0.0;
	for (int wind = 0; wind < 2; wind++) {
		float t = (round_at / TAU + float(wind)) / WINDS;
		// It thickens on its way out, and is thin at its end.
		float half_wide = (0.8 + 2.1 * t) * smoothstep(0.0, 0.1, grown - t);
		float over = r - out_at(min(t, 1.0));
		float inside = step(abs(over), half_wide) * step(t, grown);
		body = max(body, inside);
		lit = max(lit, inside * step(half_wide - 1.6, over));
	}
	for (int horn = 0; horn < HORNS; horn++) {
		float t = HORNS_AT.x + HORNS_AT.y * float(horn);
		float come = there(t, grown);
		float up = (r - out_at(t) - 1.5) / max(9.0 * come, 0.01);
		float side = abs(beside(t, round_at, r) + 3.5 * up * up);
		body = max(body, step(0.0, up) * step(up, 1.0) * step(side, 2.6 * (1.0 - up) * come));
	}
	float studs = 0.0;
	for (int at = 0; at < STUDS; at++) {
		float t = STUDS_AT.x + STUDS_AT.y * float(at);
		studs = max(studs, step(length(vec2(beside(t, round_at, r), r - out_at(t))), 1.7 * there(t, grown) - 0.01));
	}
	float gems = step(length(vec2(beside(GEM_AT, round_at, r), r - out_at(GEM_AT))), 3.6 * there(GEM_AT, grown) - 0.01);
	float core = step(r, 2.6 * min(shown * 3.0, 1.0));
	float glow = (1.0 - smoothstep(0.0, 4.0 + 34.0 * grown, r)) * 0.55;
	vec3 colour = mix(warm.rgb, gold.rgb, body);
	colour = mix(colour, pale.rgb, max(lit, core));
	colour = mix(colour, stud.rgb, studs);
	colour = mix(colour, gem.rgb, gems);
	float solid = max(max(body, core), max(studs, gems));
	COLOR = vec4(colour, max(solid * 0.95, glow) * smoothstep(0.0, 0.25, shown));
}
