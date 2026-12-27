shader_type canvas_item;
render_mode unshaded;
#include "res://gameplay/feel/slates.gdshaderinc"
#include "res://gameplay/feel/storm_ring.gdshaderinc"
#include "res://core/display/room_shade.gdshaderinc"
// A roof under a storm (`StormWeather`), one quad over the room and far past it: inside the walls the wet slates and
// the puddles the rain keeps full, round them a gutter; between, the walls' own art shows; and past them the clouds,
// drifting far below, lit from inside by lightning, with a town's few windows where they part. It lies over the
// room's baked floor, so it asks for the room's long shades in its place (core/display/room_shade.gdshaderinc).

uniform vec4 slates_box = vec4(0.0);
uniform vec4 walls_box = vec4(0.0);
uniform vec2 slate = vec2(20.0, 14.4);
uniform vec4 puddles[8];
uniform int puddle_count = 0;
uniform vec4 skylights[4];
uniform int skylight_count = 0;
uniform float clock = 0.0;
// A strike near: how bright it is now, and where it struck (room px). A far one in the clouds: the same.
uniform float flash = 0.0;
uniform vec2 flash_at = vec2(0.0);
uniform float far_flash = 0.0;
uniform vec2 far_at = vec2(0.0);

// How far the clouds have torn open (0 to 1): the moon comes through in more and brighter patches.
uniform float torn = 0.0;

uniform vec4 joint : source_color = vec4(0.071, 0.086, 0.149, 1.0);
uniform vec4 slate_dark : source_color = vec4(0.137, 0.165, 0.255, 1.0);
uniform vec4 tone : source_color = vec4(0.196, 0.235, 0.345, 1.0);
uniform vec4 lip : source_color = vec4(0.294, 0.349, 0.506, 1.0);
uniform vec4 deep : source_color = vec4(0.086, 0.114, 0.204, 1.0);
uniform vec4 shine : source_color = vec4(0.42, 0.52, 0.74, 1.0);
uniform vec4 cloud_dark : source_color = vec4(0.035, 0.039, 0.075, 1.0);
uniform vec4 cloud_pale : source_color = vec4(0.153, 0.176, 0.282, 1.0);
uniform vec4 cold : source_color = vec4(0.72, 0.80, 1.0, 1.0);
// What the storm turns to as it tears open: verdigris, over the clouds and the roof.
uniform vec4 turned : source_color = vec4(0.16, 0.62, 0.52, 1.0);
uniform vec4 lamp : source_color = vec4(0.96, 0.67, 0.32, 1.0);
uniform vec4 warm : source_color = vec4(0.80, 0.52, 0.27, 1.0);

varying vec2 on_roof;
// From the room to the world.
varying flat vec2 room_from;

void vertex() {
	on_roof = VERTEX;
	room_from = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(slate_dice(i), slate_dice(i + vec2(1.0, 0.0)), f.x), mix(slate_dice(i + vec2(0.0, 1.0)), slate_dice(i + vec2(1.0, 1.0)), f.x), f.y);
}

// How far outside `box` (below 0: inside).
float past(vec2 p, vec4 box) {
	vec2 d = max(box.xy - p, p - box.zw);
	return max(d.x, d.y);
}

vec3 clouds(vec2 p) {
	// The town lies still; two banks of cloud go over it, the near one faster.
	vec2 q = p * vec2(1.0, 1.7);
	float low = noise(q / 74.0 + vec2(clock * 0.055, 0.0));
	float high = noise(q / 31.0 + vec2(clock * 0.13, 3.0 + clock * 0.01));
	float bank = low * 0.68 + high * 0.32;
	// A tear: a hole with a pale, moonlit rim.
	float hole = torn * smoothstep(0.52, 0.34, low);
	bank -= hole * 0.3;
	float level = floor(clamp((bank - 0.22) * 1.75, 0.0, 0.99) * 6.0) / 5.0;
	vec3 seen = mix(cloud_dark.rgb, mix(cloud_pale.rgb, turned.rgb * 0.55, torn * 0.8), level);
	seen += cold.rgb * 0.15 * step(0.14, hole) * step(hole, 0.27);
	vec2 house = floor(p / vec2(9.0, 7.0));
	vec2 in_house = p - house * vec2(9.0, 7.0);
	if (level < 0.3 && slate_dice(house + 11.0) > 0.93 && in_house.x > 3.0 && in_house.x < 4.6 && in_house.y > 2.0 && in_house.y < 4.6) {
		seen = mix(seen, warm.rgb, 0.75 * (1.0 - level / 0.3));
	}
	// Lit from inside: the thick of the cloud glows, its rims stay dark.
	float near = flash * (0.35 + 0.65 * max(1.0 - length(p - flash_at) / 520.0, 0.0));
	float far = far_flash * max(1.0 - length((p - far_at) * vec2(1.0, 1.5)) / 230.0, 0.0);
	float lit = floor(clamp((near + far) * smoothstep(0.3, 0.75, bank) * 1.1, 0.0, 1.0) * 6.0 + 0.4) / 6.0;
	return seen + cold.rgb * lit * 0.62;
}

// The moon on the roof, through the gaps the clouds leave as they go over (0 to 1, in steps).
float moon(vec2 p) {
	vec2 q = p * vec2(1.0, 1.4) + vec2(p.y * 0.5, 0.0);
	float gap = noise(q / 105.0 + vec2(clock * 0.16, 7.0)) * 0.7 + noise(q / 37.0 + vec2(clock * 0.22, 2.0)) * 0.3;
	float edge = mix(0.60, 0.40, torn);
	return floor(smoothstep(edge, edge + 0.2, gap) * 4.0 + 0.5) * 0.25 * mix(0.5, 1.0, torn);
}

// How much of its room's light a skylight throws on the slates round it at `off` from its middle.
float spill(vec2 off, vec2 half_size) {
	float away = length(max(abs(off) - half_size, 0.0) * vec2(1.0, 1.3));
	return floor(pow(max(1.0 - away / 62.0, 0.0), 1.6) * 7.0 + 0.5) / 7.0;
}

// The skylight itself: a lead frame, panes with the lit room under them, rain on the glass, and now and then
// somebody's hat going by below.
vec3 skylight(vec2 off, vec2 half_size, float which) {
	vec2 in_from = half_size - abs(off);
	if (min(in_from.x, in_from.y) < 3.0) {
		return off.y < 0.0 && in_from.y < 1.5 ? lip.rgb : joint.rgb;
	}
	vec2 pane = fract((off + half_size - 3.0) / ((half_size - 3.0) * vec2(0.6667, 1.0)));
	vec2 bar = 1.5 / ((half_size - 3.0) * vec2(0.6667, 1.0));
	if (pane.x < bar.x || pane.y < bar.y) {
		return joint.rgb * 1.3;
	}
	float deep_in = length(off / half_size - vec2(0.15, 0.2));
	vec3 seen = mix(lamp.rgb, warm.rgb * 0.55, floor(clamp(deep_in, 0.0, 0.99) * 5.0) / 4.0);
	seen *= 0.94 + 0.06 * sin(clock * 2.3 + which * 2.0) * sin(clock * 5.1);
	// The hat: a brim and a bent cone, across in some six seconds of each forty.
	vec2 hat = off - vec2((mod(clock + which * 19.0, 40.0) - 3.0) * 14.0 - half_size.x, 5.0);
	float cone = 7.5 * clamp((hat.y + 17.0) / 17.0, 0.0, 1.0);
	bool shaded = (abs(hat.y) < 2.0 && abs(hat.x) < 14.0) || (hat.y <= 0.0 && hat.y > -17.0 && abs(hat.x + hat.y * 0.2) < cone);
	seen = shaded ? seen * 0.42 : seen;
	float drop = step(0.93, slate_dice(floor(off / 2.0) + floor(clock * 4.0 + which)));
	return seen + shine.rgb * drop * 0.25;
}

vec3 water(vec2 p, float rim) {
	// The sky in it, in slow bands, and a ring where a drop fell.
	float band = noise(vec2(p.x / 34.0 + clock * 0.12, p.y / 7.0));
	vec3 seen = mix(deep.rgb, tone.rgb, step(0.62, band) * 0.55);
	seen = rim > -0.13 ? lip.rgb : seen;
	vec2 cell = floor(p / 15.0);
	float turn = clock * (0.8 + 0.5 * slate_dice(cell)) + slate_dice(cell + 5.0);
	float gone = fract(turn);
	vec2 drop = (cell + 0.3 + 0.4 * vec2(slate_dice(cell + floor(turn)), slate_dice(cell - floor(turn)))) * 15.0;
	float ring = abs(length((p - drop) * vec2(1.0, 1.5)) - 6.0 * gone);
	seen += shine.rgb * step(ring, 0.6) * (1.0 - gone) * (1.0 - gone) * 0.7;
	return seen + cold.rgb * flash * (0.25 + 0.5 * step(0.45, band)) * max(1.0 - length(p - flash_at) / 330.0, 0.0);
}

void fragment() {
	// On whole art pixels, as the room is.
	vec2 p = (floor(on_roof * 2.0) + 0.5) * 0.5;
	vec4 drawn = vec4(0.0);
	float in_floor = past(p, slates_box);
	if (past(p, walls_box) > 0.0) {
		drawn = vec4(clouds(p), 1.0);
	} else if (in_floor < 0.0 && slate.x > 0.0) {
		vec4 s = slate_at(p, slate);
		// A ring lifts each slate whole: it is drawn higher, and under its foot it is dark.
		float lift = 0.0;
		if (rings > 0.0) {
			vec2 middle = vec2((s.x + 0.5 - 0.5 * mod(s.y, 2.0)) * slate.x, (s.y + 0.5) * slate.y);
			lift = ring_lift(middle);
			s.z += floor(lift * 12.0 + 0.5) * 0.5 / slate.y;
		}
		float foot = slate_foot(s.w);
		float dice = slate_dice(s.xy + 19.0);
		vec3 seen = mix(slate_dark.rgb, tone.rgb, floor(dice * 4.0) / 3.0 * 0.85);
		// Its head lies in the shade of the row before; its lip is wet.
		seen *= s.z < 0.22 ? 0.84 : 1.0;
		seen = s.z > foot - 0.11 ? mix(seen, lip.rgb, 0.35 + 0.35 * dice) : seen;
		seen = s.z > foot || abs(s.w) > 0.93 ? joint.rgb : seen;
		// Water runs down some of them.
		float wet = slate_dice(s.xy + 31.0);
		float run = step(0.8, wet) * step(abs(s.w - 1.2 * (dice - 0.5)), 0.13) * step(fract(s.z * 0.5 - clock * (0.5 + dice) + wet * 9.0), 0.22) * step(s.z, foot - 0.11);
		seen += shine.rgb * run * 0.3;
		seen += shine.rgb * lift * (s.z <= foot ? 0.55 : 0.0);
		float moonlit = moon(p);
		seen = mix(seen, seen * turned.rgb * 2.1, torn * 0.55);
		vec3 light = mix(shine.rgb, turned.rgb * 1.15, torn * 0.8);
		seen = seen * (1.0 + 0.55 * moonlit) + light * moonlit * (s.z > foot - 0.11 && s.z <= foot ? 0.22 : 0.07);
		// A far lightning grazes the wet lips, most on the side it stands.
		float far = far_flash * max(1.0 - length(p - far_at) / 1150.0, 0.0);
		far = floor(far * 6.0 + 0.4) / 6.0;
		seen += cold.rgb * far * (s.z > foot - 0.11 && s.z <= foot ? 0.62 : 0.17);
		float rim = 1.0;
		for (int i = 0; i < puddle_count; i++) {
			vec4 puddle = puddles[i];
			vec2 off = (p - puddle.xy) / puddle.zw;
			float away = length(off) - 1.0;
			// Past this its uneven rim cannot reach.
			if (away < 0.225) {
				rim = min(rim, away + 0.45 * (noise(p / 13.0 + float(i) * 7.0) - 0.5));
			}
		}
		// The gutter along the walls, the water in it on its way to a spout.
		if (in_floor > -9.0) {
			seen = in_floor > -7.5 ? deep.rgb : lip.rgb * 0.8;
			vec2 mid = 0.5 * (slates_box.xy + slates_box.zw);
			bool side = max(slates_box.x - p.x, p.x - slates_box.z) > max(slates_box.y - p.y, p.y - slates_box.w);
			float along = side ? abs(p.y - mid.y) : abs(p.x - mid.x);
			seen += in_floor > -7.5 && in_floor < -1.0 ? shine.rgb * step(0.7, noise(vec2(along / 11.0 - clock * 3.2, in_floor * 0.6))) * 0.32 : vec3(0.0);
		} else if (rim < 0.0) {
			seen = water(p, rim);
		}
		// What the moon does not reach; the skylights shine up into it.
		vec4 shade = room_shade_at(p + room_from, SHADE_FLOOR);
		seen = mix(seen, shade.rgb, shade.a);
		for (int i = 0; i < skylight_count; i++) {
			vec2 off = p - skylights[i].xy;
			vec2 half_size = skylights[i].zw;
			if (all(lessThan(abs(off), half_size))) {
				seen = skylight(off, half_size, float(i));
			} else {
				seen = mix(seen, seen * lamp.rgb * 2.4 + warm.rgb * (0.10 + 0.10 * torn), spill(off, half_size));
			}
		}
		drawn = vec4(seen, 1.0);
	}
	COLOR = drawn;
}
