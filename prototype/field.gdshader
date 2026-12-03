shader_type canvas_item;
// Throwaway prototype of the field's look. mode 0: the rune field (the mask holds each tiny rune's
// strokes). mode 1: the mote field (the mask holds single-pixel motes on a black ground; a mote lit
// half or more also lights one neighbouring pixel, its direction turning with `t`, so the field reads
// as energy, not a print). R: 255 a rune/mote, 200 a place's pattern; G: family x 60; B: phase.
uniform sampler2D mask : filter_nearest;
uniform vec2 room_size = vec2(1600.0, 1088.0);
uniform vec2 origin = vec2(800.0, 374.0);
uniform float ring_r = -1.0;
uniform int ring_level = 0;
uniform float r1 = -1.0;
uniform float r2 = -1.0;
uniform int awakened = 0;
uniform vec2 trail[16];
uniform float trail_age[16];
uniform int trail_count = 0;
uniform vec3 shadow_c[5];
uniform vec3 base_c[5];
uniform vec3 light_c[5];
uniform vec2 shot_trail[12];
uniform float shot_age[12];
uniform int shot_count = 0;
uniform vec2 ripple_o = vec2(-999.0);
uniform float ripple_r = -1.0;
uniform vec3 elem_base = vec3(0.0);
uniform vec3 elem_light = vec3(0.0);
uniform int mode = 0;
uniform float t = 0.0;

// x: level 0..4, y: 1 when a spell lit it
ivec2 level_at(vec2 w, vec4 m) {
	vec2 dv = w - origin;
	dv.y /= 0.9;
	float d = length(dv);
	bool pattern = m.r < 0.9;
	int level = 0;
	if (awakened == 1) {
		if (mode == 0) {
			level = pattern ? 1 : 0;
			if (m.b * 255.0 < 6.0) { level = max(level, 1); }
		} else if (mode == 2 && pattern) {
			level = 1;
		} else {
			if (m.b * 255.0 < 4.0) { level = 1; }
		}
	} else {
		if (r2 >= 0.0 && d <= r2) { level = (r1 >= 0.0 && d <= r1) ? 2 : 1; }
		else if (r1 >= 0.0 && d <= r1) { level = 1; }
	}
	if (ring_r >= 0.0) {
		float f = ring_r - d;
		if (f >= 0.0 && f < 3.0) { level = 4; }
		else if (f >= 3.0 && f < 14.0) { level = max(level, 3); }
		else if (f >= 14.0 && f < 70.0 && ring_level == 3) { level = max(level, 2); }
		else if (f >= 70.0 && ring_level == 3) { level = (mode != 1 && pattern) ? 1 : 0; }
	}
	for (int i = 0; i < 16; i++) {
		if (i >= trail_count) { break; }
		vec2 tv = w - trail[i];
		tv.y /= 0.8;
		float td = length(tv);
		float age = trail_age[i];
		if (td < 7.0 && age < 0.25) { level = 4; }
		else if (td < 11.0 - age * 6.0) { level = max(level, 3); }
		else if (td < 15.0 - age * 8.0) { level = max(level, 2); }
	}
	int spell = 0;
	for (int i = 0; i < 12; i++) {
		if (i >= shot_count) { break; }
		float sd = length(w - shot_trail[i]);
		float sa = shot_age[i];
		int sl = 0;
		if (sd < 3.5 && sa < 0.2) { sl = 4; }
		else if (sd < 6.0 - sa * 3.0) { sl = 3; }
		else if (sd < 9.0 - sa * 5.0) { sl = 2; }
		if (sl >= level && sl > 0) { level = sl; spell = 1; }
	}
	if (ripple_r >= 0.0) {
		vec2 rv = w - ripple_o; rv.y /= 0.9;
		float rf = ripple_r - length(rv);
		int rl = 0;
		if (rf >= 0.0 && rf < 2.5) { rl = 4; }
		else if (rf >= 2.5 && rf < 7.0) { rl = 3; }
		else if (rf >= 7.0 && rf < 14.0) { rl = 2; }
		if (rl >= level && rl > 0) { level = rl; spell = 1; }
	}
	return ivec2(level, spell);
}

vec3 colour_of(int level, int spell, int fam) {
	vec3 c = shadow_c[fam];
	if (level == 2) { c = spell == 1 ? elem_base : base_c[fam]; }
	if (level == 3) { c = spell == 1 ? elem_light : light_c[fam]; }
	if (level == 4) { c = vec3(0.957, 0.945, 0.918); }
	return c;
}

void fragment() {
	vec2 px = 1.0 / (room_size * 2.0);
	vec4 m = texture(mask, UV);
	vec2 w = UV * room_size;
	if (m.a >= 0.5) {
		ivec2 ls = level_at(w, m);
		if (ls.x == 0) { discard; }
		COLOR = vec4(colour_of(ls.x, ls.y, int(round(m.g * 255.0 / 60.0))), 1.0);
	} else if (mode >= 1) {
		// a neighbouring excited mote may spill onto this pixel, one step dimmer
		vec2 dirs[4] = vec2[](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
		bool hit = false;
		vec4 col = vec4(0.0);
		for (int k = 0; k < 4; k++) {
			vec2 q = UV - dirs[k] * px;
			vec4 n = texture(mask, q);
			if (n.a >= 0.5 && n.r > 0.9 && !hit) {
				int dir = (int(n.b * 255.0) + int(t * 6.0)) % 4;
				if (dir == k) {
					ivec2 ls = level_at(q * room_size, n);
					if (ls.x >= 2) {
						col = vec4(colour_of(ls.x - 1, ls.y, int(round(n.g * 255.0 / 60.0))), 1.0);
						hit = true;
					}
				}
			}
		}
		if (!hit) { discard; }
		COLOR = col;
	} else {
		discard;
	}
}
