shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The charge in the feather the Lightning Rod left standing in its roof (gameplay/actor/shed_feather.gd). `on_floor`:
// the weathercock's cross under it, four arrows of lightning that point the ways its sparks leave, with a wake behind
// each as long as the wind turns it fast. 0: the small lightning that climbs the feather. 2: the bolt out of it into the
// small rod that put it out, along `size.x` (`turned`: how far along it has got, 0 to 1).
uniform float on_floor = 1.0;
uniform vec4 core : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 pale : source_color = vec4(0.93, 1.0, 0.70, 1.0);
uniform vec4 lime : source_color = vec4(0.72, 0.95, 0.20, 1.0);
uniform vec4 deep : source_color = vec4(0.20, 0.42, 0.10, 1.0);
uniform vec4 shade : source_color = vec4(0.03, 0.04, 0.10, 1.0);
uniform vec2 size = vec2(128.0);
// How far it has come (0 to 1), where its first arrow points (radians), how fast it turns (-1 to 1) and its seconds.
uniform float shown = 0.0;
uniform float turned = 0.0;
uniform float wind = 0.0;
uniform float t = 0.0;

float dice(float n) {
	return fract(sin(n * 91.345) * 47453.5453);
}

// A jagged line's way off its straight, -1 to 1, `along` in its joints; it goes over from one shape to the next.
float jag(float along, float seed) {
	float at = floor(along);
	float roll = t * 5.0 + dice(seed) * 7.0;
	float now = floor(roll);
	float over = smoothstep(0.0, 1.0, fract(roll));
	float a = mix(dice(at + now * 13.0 + seed), dice(at + (now + 1.0) * 13.0 + seed), over);
	float b = mix(dice(at + 1.0 + now * 13.0 + seed), dice(at + 1.0 + (now + 1.0) * 13.0 + seed), over);
	return mix(a, b, fract(along)) * 2.0 - 1.0;
}

vec4 floor_cross(vec2 p, float grown) {
	float r = length(p);
	float far = (size.x * 0.5 - 6.0) * grown;
	float quarter = TAU / 4.0;
	float at = atan(p.y, p.x) - turned;
	float arm = floor(at / quarter + 0.5);
	float off = at - arm * quarter;
	float along = r * cos(off);
	float beside = r * sin(off);
	// Its light on the slates, in steps, stronger toward the arrows.
	float lit = max(1.0 - r / (far + 5.0), 0.0) * (0.75 + 0.25 * cos(off * 4.0));
	lit = floor(lit * 5.0 + 0.5) / 5.0;
	vec4 drawn = vec4(mix(deep.rgb, lime.rgb, lit * 0.6) * lit * 0.55, lit * 0.2);
	// The hole its quill made.
	if (length(p * vec2(1.0, 1.8)) < 7.0 * grown) {
		drawn = vec4(shade.rgb, 1.0) * 0.85;
	}
	// The ring the arrows ride on, broken where they are.
	float ring = far * 0.74;
	float gap = abs(off) * ring;
	if (abs(r - ring) < 0.6 && gap > 9.0) {
		drawn = vec4(lime.rgb, 1.0) * 0.55;
	}
	// The wake: behind each arrow along the ring, as long as it is turned fast.
	float behind = -off * sign(wind) * ring;
	float wake = abs(wind) * quarter * ring * 0.62;
	if (behind > 6.0 && behind < wake) {
		float left = 1.0 - behind / max(wake, 1.0);
		if (abs(r - ring) < 0.5 + 3.0 * left) {
			drawn = vec4(mix(lime.rgb, pale.rgb, floor(left * 3.0) / 3.0), 1.0) * (0.35 + 0.6 * floor(left * 4.0 + 0.5) / 4.0);
		}
	}
	// The arms: lightning from the quill to each arrow.
	float bend = 2.6 * jag(along / 7.0, arm * 3.0 + 11.0) * smoothstep(4.0, 14.0, along) * (1.0 - smoothstep(ring - 12.0, ring - 4.0, along));
	if (along > 5.0 && along < ring && abs(beside - bend) < 1.6) {
		drawn = abs(beside - bend) < 0.6 ? vec4(pale.rgb, 1.0) : vec4(lime.rgb, 1.0) * 0.75;
	}
	// The arrows.
	float point = far - along;
	float wide = point * 0.62;
	if (point > 0.0 && along > far * 0.66 && abs(beside) < wide - max(far * 0.10 - abs(beside) * 0.9 - (along - far * 0.66), 0.0) * 8.0) {
		drawn = abs(beside) < wide - 2.0 && along > far * 0.70 ? vec4(pale.rgb, 1.0) : vec4(lime.rgb, 1.0);
	}
	return drawn;
}

vec4 climbing(vec2 p) {
	vec4 drawn = vec4(0.0);
	// `p.y` from its foot up.
	float up = -p.y / (size.y - 8.0);
	if (up < 0.0 || up > 1.0) {
		return drawn;
	}
	for (int n = 0; n < 3; n++) {
		float seed = float(n) * 5.0 + 2.0;
		float turn = t * (1.1 + 0.3 * float(n)) + seed + up * 5.0;
		float reach = size.x * 0.24 * (0.35 + 0.65 * sin(up * PI));
		float x = sin(turn) * reach + 3.5 * jag(up * 9.0, seed) * sin(up * PI);
		// Each climbs, and is gone at the top.
		float head = fract(t * 0.7 + float(n) / 3.0) * 1.7;
		float seen = smoothstep(head - 0.95, head - 0.45, up) * (1.0 - smoothstep(head - 0.08, head, up));
		float near = abs(p.x - x);
		if (near < 1.7 && seen > 0.05) {
			vec4 bolt = near < 0.6 ? vec4(pale.rgb, 1.0) : vec4(lime.rgb, 1.0) * 0.7;
			drawn = max(drawn, bolt * seen * (cos(turn) > 0.0 ? 1.0 : 0.5));
		}
	}
	return drawn;
}

vec4 out_of_it(vec2 p) {
	// `p.x` from the feather, `p.y` beside its line. It thins as it goes.
	float far = size.x - size.y * 0.5;
	float up = p.x / far;
	float ends = smoothstep(0.0, 0.06, up) * (1.0 - smoothstep(0.94, 1.0, up));
	vec4 drawn = vec4(0.0);
	float thick = 0.6 + 2.6 * shown;
	for (int n = 0; n < 3; n++) {
		float seed = float(n) * 7.0 + 3.0;
		float line = (n == 0 ? 6.0 : 13.0) * jag(p.x / 11.0, seed) * ends;
		float near = abs(p.y - line);
		float own = n == 0 ? thick : thick * 0.35;
		if (up >= 0.0 && up <= turned && near < own + 1.4) {
			drawn = max(drawn, near < own ? vec4(mix(pale.rgb, core.rgb, 0.6), 1.0) : vec4(lime.rgb, 1.0) * 0.8);
		}
	}
	// Where it goes in: a star that shrinks.
	vec2 hit = abs(p - vec2(far, 0.0));
	float star = size.y * 0.5 * shown * step(1.0, turned);
	if (hit.x + hit.y * 5.0 < star || hit.y + hit.x * 5.0 < star) {
		drawn = vec4(core.rgb, 1.0);
	} else if (length(hit) < star * 0.7) {
		drawn = max(drawn, vec4(lime.rgb, 1.0) * 0.45);
	}
	return drawn;
}

void fragment() {
	// On whole art pixels.
	if (on_floor > 1.5) {
		vec2 at = (floor(vec2(UV.x, UV.y - 0.5) * size * 2.0) + 0.5) * 0.5;
		COLOR = out_of_it(at) * smoothstep(0.0, 0.25, shown);
	} else {
	vec2 p = (floor((UV - vec2(0.5, on_floor > 0.5 ? 0.5 : 1.0)) * size * 2.0) + 0.5) * 0.5;
	float grown = shown * (2.0 - shown);
	COLOR = (on_floor > 0.5 ? floor_cross(p, grown) : climbing(p)) * smoothstep(0.0, 0.3, shown);
	}
}
