shader_type canvas_item;
render_mode unshaded;
// Where the staff will land (gameplay/actor/staff_bearer.gd, `floor_shader`): the light its curl throws on the floor while
// it is drawn back. The edge of the place stands at once, the light fills it from his feet out, and it is full as the
// blow falls.
uniform vec4 gold : source_color = vec4(1.0, 0.80, 0.38, 1.0);
uniform vec2 size = vec2(320.0);
// The way it strikes (radians), half its arc (radians, 0: a round spot), and from how far to how far of his feet (px).
uniform float way = 0.0;
uniform float half_arc = 3.2;
uniform vec2 lands = vec2(0.0);
// Half how wide a lane it is (px, 0: none): a thrust's, and no arc.
uniform float lane = 0.0;
// x how clear it is, y how full (0 to 1).
uniform vec2 shown = vec2(0.0);
// Over the light: its edge, and a breath of the rest (louder it would drown the shots in the night); none of it over him, who stands in its middle.
uniform bool rim = false;
void fragment() {
	vec2 p = floor((UV - 0.5) * size * 2.0) / 2.0 + 0.25;
	float r = length(p);
	float in_ring = min(r - lands.x, lands.y - r);
	float off = abs(mod(atan(p.y, p.x) - way + PI, TAU) - PI);
	float inside = half_arc < 3.1 ? min(in_ring, (half_arc - off) * r) : in_ring;
	// No arc: one round spot, filled from its own middle.
	float filled = mix(lands.x, lands.y, shown.y) - r;
	if (half_arc <= 0.0) {
		float wide = (lands.y - lands.x) * 0.5;
		float away = length(p - vec2(cos(way), sin(way)) * (lands.x + wide));
		inside = wide - away;
		filled = wide * shown.y - away;
	}
	if (lane > 0.0) {
		float along = dot(p, vec2(cos(way), sin(way)));
		float across = abs(dot(p, vec2(-sin(way), cos(way))));
		inside = min(min(along - lands.x, lands.y - along), lane - across);
		filled = mix(lands.x, lands.y, shown.y) - along;
	}
	float a = 0.0;
	if (inside > 0.0 && lands.y > 0.0) {
		float full = smoothstep(0.0, 6.0, filled);
		a = 0.16 + 0.30 * full;
		if (inside < 1.6) { a = 0.75 + 0.25 * shown.y; }
		else if (inside < 5.0) { a += 0.12; }
	}
	if (rim) {
		a = inside > 0.0 && inside < 1.6 ? 0.85 : a * 0.14;
		a *= p.y > 4.0 ? 1.0 : smoothstep(34.0, 48.0, abs(p.x));
	}
	COLOR = vec4(gold.rgb, a * shown.x);
}
