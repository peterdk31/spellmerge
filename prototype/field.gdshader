shader_type canvas_item;
// Throwaway prototype of the rune field's look: the mask says where each tiny rune's strokes are
// (R: 255 a rune, 200 a place's pattern; G: its family x 60; B: its phase), and the awakening's
// rings and the wizards' trails say how lit each is, in four whole steps, no fade.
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

void fragment() {
	vec4 m = texture(mask, UV);
	if (m.a < 0.5) { discard; }
	vec2 w = UV * room_size;
	vec2 dv = w - origin;
	dv.y /= 0.9;
	float d = length(dv);
	int fam = int(round(m.g * 255.0 / 60.0));
	bool pattern = m.r < 0.9;
	int level = 0;
	if (awakened == 1) {
		// at rest: the places' patterns dim, the field a carving with a rare twinkle
		level = pattern ? 1 : 0;
		if (m.b * 255.0 < 6.0) { level = max(level, 1); }
	} else {
		if (r2 >= 0.0 && d <= r2) { level = (r1 >= 0.0 && d <= r1) ? 2 : 1; }
		else if (r1 >= 0.0 && d <= r1) { level = 1; }
	}
	if (ring_r >= 0.0) {
		float f = ring_r - d;
		if (f >= 0.0 && f < 3.0) { level = 4; }
		else if (f >= 3.0 && f < 14.0) { level = max(level, 3); }
		else if (f >= 14.0 && f < 70.0 && ring_level == 3) { level = max(level, 2); }
		else if (f >= 70.0 && ring_level == 3) { level = pattern ? 1 : 0; }
	}
	for (int i = 0; i < 16; i++) {
		if (i >= trail_count) { break; }
		vec2 t = w - trail[i];
		t.y /= 0.8;
		float td = length(t);
		float age = trail_age[i];
		if (td < 7.0 && age < 0.25) { level = 4; }
		else if (td < 11.0 - age * 6.0) { level = max(level, 3); }
		else if (td < 15.0 - age * 8.0) { level = max(level, 2); }
	}
	if (level == 0) { discard; }
	vec3 c = shadow_c[fam];
	if (level == 2) { c = base_c[fam]; }
	if (level == 3) { c = light_c[fam]; }
	if (level == 4) { c = vec3(0.957, 0.945, 0.918); }
	COLOR = vec4(c, 1.0);
}
