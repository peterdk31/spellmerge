shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The wizard, a sketch: one tall closed shape of night, a white beard, and in the dark inside
// the robe the eyes of everybody he ever threw away. Drawn on its texture's own pixels, in flat steps.
uniform float clock = 0.0;
uniform float hurry = 0.0;
uniform vec2 trail = vec2(0.0);
uniform vec2 gaze = vec2(0.0);
uniform vec2 casting = vec2(0.0);
uniform vec4 state = vec4(0.0);
uniform vec3 forming = vec3(0.0, 0.0, 1.0);
uniform float sinks = 0.0;
uniform float parting = 0.0;
uniform int layer = 0;
uniform float lets_through = 0.0;
uniform float echo = 0.0;
// The sketch's own: how far the robe stands open, how open his eyes are, a lean (px at the hat), and
// where his hands are from the chest (0: folded away).
uniform float opened = 0.0;
uniform float looks = 0.0;
uniform float lean = 0.0;
uniform vec2 hand_l = vec2(0.0);
uniform vec2 hand_r = vec2(0.0);
// Round four: how much his right sleeve hangs to the floor (0 to 1), whether his right and his left hand close
// on a staff, the way that staff points (radians, 0: up), and a second sprite over the staff that is only the fists.
uniform float drape = 0.0;
uniform float grip_r = 0.0;
uniform float grip_l = 0.0;
uniform float staff = 0.0;
uniform bool fists = false;
uniform float black = 0.0;
// How far he has come apart (0 to 1): the robe is a hole and only its edge is left.
uniform float ends = 0.0;
// What is left: the empty robe on the floor, his hat on it.
uniform bool heap = false;
uniform vec3 ink : source_color = vec3(0.060, 0.050, 0.105);
uniform vec3 deep : source_color = vec3(0.106, 0.086, 0.180);
uniform vec3 low : source_color = vec3(0.176, 0.145, 0.286);
uniform vec3 mid : source_color = vec3(0.318, 0.271, 0.455);
uniform vec3 pale : source_color = vec3(0.804, 0.780, 0.910);
uniform vec3 white : source_color = vec3(0.957, 0.945, 0.965);
const float FOOT = 98.0;
varying vec4 tint;
void vertex() { tint = COLOR; }
float hash(vec2 c) { uvec2 q = uvec2(ivec2(c) + 32768) * uvec2(1597334677u, 3812015801u); uint n = (q.x ^ q.y) * 1597334677u; n ^= n >> 15u; n *= 2246822519u; return float(n >> 8u) / 16777215.0; }
float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y); }
float oval(vec2 p, vec2 r) { return (1.0 - length(p / r)) * min(r.x, r.y); }
vec4 over(vec4 top, vec4 under) { float a = top.a + under.a * (1.0 - top.a); return a <= 0.0 ? vec4(0.0) : vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / a, a); }
// How far inside a capsule that widens from ra to rb.
float limb(vec2 p, vec2 a, vec2 b, float ra, float rb) { vec2 ab = b - a; float h = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.01), 0.0, 1.0); return mix(ra, rb, h) - length(p - a - ab * h); }
vec3 bands(float s) { return s < 0.25 ? ink : (s < 0.5 ? deep : (s < 0.78 ? low : mid)); }
// A sleeve from the shoulder, falling wide and open at the wrist, and the long hand in it.
// How far inside a convex shape of four corners, given in turn (either way round).
float quad(vec2 p, vec2 a, vec2 b, vec2 c, vec2 e) {
	vec2 q[4] = {a, b, c, e}; float turn = sign((b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x)); float d = 1e3;
	for (int i = 0; i < 4; i++) { vec2 u = q[(i + 1) % 4] - q[i]; vec2 w = p - q[i]; d = min(d, turn * (u.x * w.y - u.y * w.x) / max(length(u), 0.01)); }
	return d;
}
// A fist round the staff.
vec4 fist(vec2 p, vec2 at, float light) {
	vec2 a = vec2(sin(staff), -cos(staff)); vec2 n = vec2(-a.y, a.x); vec4 c = vec4(0.0);
	vec2 q = vec2(dot(p - at, n), dot(p - at, a)); float d = -9.0; float line = 9.0;
	for (int i = 0; i < 4; i++) { float y = (float(i) - 1.5) * 4.0; float w = 8.6 - abs(float(i) - 1.6) * 0.8; float f = limb(q, vec2(-w, y - 0.8), vec2(w - 1.5, y + 1.0), 2.4, 1.9); if (f > d) { d = f; line = f; } }
	d = max(d, limb(q, vec2(8.0, -7.0), vec2(8.6, 6.0), 3.4, 2.4));
	if (d > 0.0) { c = vec4(line < 0.75 && q.x < 7.0 && d < 0.9 && abs(q.y) < 7.0 ? low : (q.x > 3.0 ? pale : white), 1.0); c.rgb *= light; }
	else if (d > -1.0) { c = vec4(ink * 0.5, 0.95); }
	return c;
}
vec4 arm(vec2 p, vec2 shoulder, vec2 to, float side, float light, float falls, float shut) {
	if (length(to) < 2.0) { return vec4(0.0); }
	vec2 dir = normalize(to - shoulder); vec2 across = vec2(-dir.y, dir.x); if (across.y < 0.0) { across = -across; }
	float far = length(to - shoulder);
	vec2 wrist = to - dir * 7.0;
	// The sleeve: tight at the shoulder, a long mouth that hangs straight down from the wrist.
	float hang = mix(min(far * 0.62, 34.0), max(FOOT - 9.0 - wrist.y, 20.0), falls);
	vec2 low_end = wrist + vec2(-side * 3.0 * sign(dir.x * side + 0.01), hang);
	float bow = 2.2 * sin(clamp(dot(p - shoulder, dir) / far, 0.0, 1.0) * PI);
	low_end.x -= side * 10.0 * falls;
	float d = quad(p + across * -bow, shoulder - across * 8.0, wrist - across * 5.0, low_end, mix(shoulder + across * 11.0 - dir * 3.0, vec2(side * 17.0, low_end.y + 6.0), falls));
	d = min(d, FOOT - 2.0 - 2.0 * sin(p.x * 0.3) - p.y);
	d = max(d, limb(p, shoulder, mix(shoulder, wrist, 0.5), 8.5, 5.0));
	vec4 c = vec4(0.0);
	float over_it = dot(p - shoulder, across);
	if (d > 0.0) {
		float along = clamp(dot(p - shoulder, dir) / far, 0.0, 1.0);
		float ray = atan(p.y - shoulder.y + 10.0, abs(p.x - shoulder.x) + 6.0);
		float s = 0.60 - over_it * mix(0.017, 0.0035, falls) + 0.17 * sin(ray * 13.0) * along - (side > 0.0 ? 0.08 : 0.0);
		if (falls > 0.5) { float fx = (p.x - side * 17.0) / max(abs(wrist.x - side * 17.0), 6.0); s = 0.47 + 0.20 * sin(fx * side * 9.0 + 0.6 + p.y * 0.012) - 0.0022 * over_it; }
		c = vec4(bands(clamp(s, 0.0, 1.0)), 1.0);
		// Its mouth: the dark inside.
		float rim = abs(p.x - mix(wrist.x, low_end.x, clamp((p.y - wrist.y) / hang, 0.0, 1.0)));
		if (p.y > wrist.y - 3.0 && rim < 4.5 * (1.0 - clamp((p.y - wrist.y) / hang, 0.0, 1.0)) + 1.0) { c.rgb = ink * 0.6; }
		if (d < 0.8) { c.rgb = over_it < 0.0 ? mix(mid, pale, 0.7) : mid; }
	} else if (d > -0.7) { c = vec4(ink * 0.5, 0.95); }
	if (shut > 0.5) { return c; }
	// The hand: narrow, the fingers long and close, one apart.
	vec2 palm = wrist + dir * 5.0;
	float h = limb(p, wrist - dir * 2.0, palm, 1.9, 2.9);
	for (int i = 0; i < 4; i++) { float f = float(i) - 1.5; vec2 root = palm + across * f * 1.5; vec2 knee = root + dir * 5.0 + across * f * 0.55; vec2 tip = knee + dir * (4.6 - abs(f) * 1.1) + vec2(0.0, 1.4); h = max(h, max(limb(p, root, knee, 1.0, 0.8), limb(p, knee, tip, 0.8, 0.45))); }
	vec2 thumb = palm - dir * 1.0 - across * 2.0; h = max(h, limb(p, thumb, thumb - across * 3.0 + dir * 4.0, 1.0, 0.5));
	if (h > 0.0) { c = vec4(dot(p - palm, across) < 0.6 ? white : pale, 1.0); c.rgb *= mix(0.86, 1.0, light); }
	else if (h > -0.7) { c = vec4(ink * 0.5, 0.95); }
	return c;
}
void fragment() {
	vec2 texels = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = (floor(UV * texels) + 0.5 - texels * 0.5) / 2.0;
	float wind = casting.x; float daze = state.y; float hurt = state.z; float gone = max(state.w, parting);
	float t = clamp((p.y + 94.0) / 192.0, 0.0, 1.0);   // 0 hat's tip, 1 the hem
	float hang = max(t - 0.35, 0.0); hang *= hang * 2.0;
	// One body: the lean runs from the hem to the hat in one bow, the hem trails.
	p.x -= lean * (1.0 - t) * (1.0 - t * 0.35);
	p.x -= trail.x * hang + sin(clock * 0.9 - t * 3.0) * 2.4 * hang;
	p.y -= abs(lean) * 0.10 * (1.0 - t);
	float x = p.x; float y = p.y;
	float c_open = clamp(opened + wind * 0.35, 0.0, 1.0);
	// --- The hat: tall and narrow, its tip bent over a little.
	// It is as long as an arm: up, over, and down behind him to his shoulder, a hook like a staff's.
	float ht = clamp((y + 90.0) / 46.0, 0.0, 1.0);
	float bend = pow(1.0 - ht, 2.0) * -5.0;
	float cone = mix(8.5, 16.0, ht);
	float swing = trail.x * 0.4 + sin(clock * 0.8) * 1.2;
	vec2 h0 = vec2(0.0, -46.0); vec2 h1 = vec2(-2.0, -76.0); vec2 h2 = vec2(-8.0, -93.0); vec2 h3 = vec2(-22.0, -99.0); vec2 h4 = vec2(-35.0 - swing * 0.3, -90.0); vec2 h5 = vec2(-41.0 - swing, -72.0); vec2 h6 = vec2(-39.0 - swing * 1.6, -54.0);
	float hat = max(limb(p, h0, h1, 16.5, 11.0), limb(p, h1, h2, 11.0, 8.4)); hat = max(hat, limb(p, h2, h3, 8.4, 6.6)); hat = max(hat, limb(p, h3, h4, 6.6, 5.0)); hat = max(hat, limb(p, h4, h5, 5.0, 3.2)); hat = max(hat, limb(p, h5, h6, 3.2, 0.8));
	if (y > -44.0 && x > -30.0) { hat = -9.0; }
	// The brim, drooping at its ends onto his shoulders: hat and robe are one outline.
	float by = y + 45.0 - x * x * 0.0105;
	float bt_ = 3.6 * sqrt(max(0.0, 1.0 - x * x / (35.0 * 35.0))); float brim = abs(x) < 35.0 ? bt_ - abs(by) : -9.0;
	// --- The robe: narrow shoulders, straight down, wide only at the floor.
	float rt = clamp((y + 42.0) / 140.0, 0.0, 1.0);
	float wide = mix(17.0, 25.0, smoothstep(0.0, 0.16, rt)) + 2.0 * rt + 19.0 * rt * rt * rt + c_open * 7.0 * smoothstep(0.1, 0.8, rt);
	wide += sin(y * 0.09 - clock * 1.3) * 0.9 * rt;
	float robe = y > -44.0 ? min(wide - abs(x), FOOT - 1.5 - 2.2 * sin(x * 0.30 + 1.0) * rt - y - 0.0016 * x * x) : -9.0;
	float d = max(max(hat, brim), robe);
	d -= gone > 0.0 ? 60.0 * max(gone * 1.6 - (1.0 - t) * 0.7 - noise(p * 0.15) * 0.6, 0.0) : 0.0;
	vec4 c = vec4(0.0);
	// The dark he stands in, and the one pale light, from his beard.
	float pool = max(1.0 - length(vec2(x, y - FOOT + 4.0) / vec2(66.0, 15.0)), 0.0);
	c = vec4(ink * 0.5, 0.75 * smoothstep(0.0, 0.7, pool));
	float halo = max(1.0 - length((p - vec2(0.0, -8.0)) / vec2(74.0, 92.0)), 0.0);
	c = over(vec4(mix(mid, pale, 0.25), 0.30 * halo * halo * (1.0 + wind)), c);
	bool made = d > -1.0;
	if (d > 0.0) {
		// Cloth in long straight folds, lit from the top left.
		float f = sin(x / max(wide, 8.0) * 9.0 + sin(y * 0.03) * 0.6);
		float s = 0.40 - 0.18 * (x / max(wide, 10.0)) + 0.18 * f * smoothstep(-36.0, 10.0, y) - 0.16 * rt;
		if (hat > 0.0 || brim > 0.0) { s = x < -14.0 && y < -44.0 ? 0.36 + 0.05 * hat - 0.012 * (y + 90.0) : 0.52 - 0.5 * (x - bend) / max(cone, 6.0) * 0.55; }
		if (brim > 0.0) { s = by < 0.6 ? 0.66 - x * 0.013 : 0.1; }
		// The band of the hat.
		if (hat > 0.0 && brim <= 0.0 && x > -20.0 && y > -55.0 && y < -50.0) { s = 0.1; }
		c = vec4(bands(clamp(s, 0.0, 1.0)), 1.0);
		// Under the brim it is dark.
		if (brim <= 0.0 && y > -44.0 && y < -34.0 + x * x * 0.012) { c.rgb = ink; }
		// --- The robe falls open: inside is no lining but the shaft everybody fell down.
		float slit = (2.5 + 23.0 * c_open) * smoothstep(-24.0, 70.0, y) * (0.9 + 0.1 * sin(y * 0.11));
		float inside = robe > 0.0 && brim <= 0.0 ? slit - abs(x) : -1.0;
		inside = min(inside, robe);
		if (inside > 0.0) {
			c.rgb = mix(ink * 0.45, ink * 0.8, step(3.0, inside) * 0.0);
			// The eyes in it: pairs, the farther down the smaller; few awake, more as it opens.
			// Three depths: the nearest near the hem, as large as a player's own.
			for (int k = 2; k >= 0; k--) {
				float size = k == 0 ? 15.0 : (k == 1 ? 9.0 : 5.0);
				float col = floor((x + float(k) * 4.3 + 60.0) / size);
				float sway = hash(vec2(col, float(k) + 3.0)) * size;
				vec2 cell = vec2(col, floor((y + sway + 90.0) / size));
				float own = hash(cell + float(k) * 31.0);
				vec2 at = vec2((col + 0.5) * size - float(k) * 4.3 - 60.0, (cell.y + 0.5) * size - sway - 90.0) + (vec2(hash(cell + 5.0), hash(cell + 9.0)) - 0.5) * size * 0.22;
				vec2 e = vec2(x, y) - at;
				float tilt = (hash(cell + 13.0) - 0.5) * 0.7; e = vec2(e.x + e.y * tilt, e.y - e.x * tilt);
				float shut = step(0.05, fract(clock * (0.09 + 0.1 * own) + own * 7.0));
				float gap = k == 0 ? 2.3 : (k == 1 ? 1.35 : 0.9); float rad = k == 0 ? 2.0 : (k == 1 ? 1.12 : 0.5);
				bool awake = own > (k == 0 ? mix(0.72, 0.42, c_open) : 0.52) && slit - abs(at.x) > gap + rad + 0.6 && at.y > -8.0 + 14.0 * float(2 - k) && at.y < 90.0;
				vec2 one = vec2(abs(e.x) - gap, e.y);
				if (awake && shut > 0.5 && length(one) < rad) {
					c.rgb = k == 0 ? white : (k == 1 ? mix(mid, pale, 0.7) : mid);
					// They look up, at whoever is outside.
					if (k == 0 && length(vec2(one.x + 0.2, one.y + 0.75)) < 0.8) { c.rgb = ink; }
				}
			}
		}
		else if (inside > -1.0 && robe > 0.0 && y > -20.0) { c.rgb = mix(mid, pale, 0.45 * smoothstep(0.0, 0.4, c_open + 0.2)); }
		// The sleeves folded into each other, while his hands are away.
		float folded = 1.0 - smoothstep(0.0, 8.0, max(length(hand_l), length(hand_r)));
		if (folded > 0.5) {
			float cy = 6.0 - 0.012 * x * x;
			float sl = min(9.0 + 3.0 * abs(x) / 25.0 - abs(y - cy - abs(x) * 0.12), wide - 1.0 - abs(x));
			if (sl > 0.0) { c.rgb = bands(0.62 - 0.045 * (y - cy) - x * 0.006 + 0.08 * sin(x * 0.7)); if (abs(x + 2.0 + (y - cy) * 0.35) < 0.9) { c.rgb = ink; } if (sl < 0.8) { c.rgb = y < cy ? mid : ink; } }
		}
		// --- The beard, the one light thing on him: long, narrow, straight.
		float bt = clamp((y + 34.0) / 62.0, 0.0, 1.0);
		float bw = mix(8.6, 10.2, smoothstep(0.0, 0.22, bt)) * (1.0 - pow(bt, 1.9)) + 0.4;
		float bx = x - trail.x * 0.10 * bt - lean * 0.05 * bt - sin(clock * 0.8 - bt * 2.0) * 1.0 * bt;
		float beard = y > -34.0 && y < 28.0 ? min(bw - abs(bx), y + 34.0) : -1.0;
		if (beard > 0.0) {
			float st = sin(bx * 0.82 + 0.9 + sin(y * 0.10 + 0.6) * 0.9);
			vec3 b = st > -0.15 ? white : pale;
			if (st < -0.93 || bx > bw * 0.68) { b = mix(pale, mid, 0.42); }
			// The mouth's shadow, under a straight moustache.
			if (abs(y + 27.2 - abs(bx) * 0.32) < 0.6 && abs(bx) < 6.6) { b = mix(pale, mid, 0.28); }
			if (beard < 0.6) { b = mix(pale, mid, 0.25); }
			c.rgb = b;
		}
		// --- The face in the brim's shadow: cheek and nose barely there, two level eyes.
		vec2 fp = vec2(x - gaze.x * 1.0 - lean * 0.01, y + 36.4 - gaze.y * 0.5);
		if (brim <= 0.0 && abs(fp.x) < 8.6 && y > -41.0 && y < -33.0) {
			c.rgb = deep;
			if (abs(fp.x) < 1.3 && fp.y > -1.0) { c.rgb = mix(mid, pale, 0.35); }
			vec2 e = vec2(abs(fp.x) - 4.6, fp.y + 0.1);
			float open = looks * (1.0 - 0.7 * hurt) * step(0.03, fract(clock * 0.17));
			// Shut they are two short lines; open, narrow, cut off straight by the brow, and they look at you.
			float lid = e.y + 0.9 - e.x * 0.10;
			if (open > 0.05) {
				if (lid > 0.0 && oval(e, vec2(3.0, 0.5 + 0.95 * open)) > 0.0) { c.rgb = white; }
			} else if (abs(e.x) < 2.6 && abs(e.y - 0.6) < 0.4) { c.rgb = mix(mid, pale, 0.5); }
			if (abs(e.x) < 3.7 && abs(lid + 0.9) < 0.85) { c.rgb = mix(mid, pale, 0.8); }
		}
		// The outline of light, his left and top; a thin one on the other side.
		if (d < 0.9 && y < 90.0) { c.rgb = x < bend * step(y, -44.0) + 2.0 || y < -92.0 ? mix(mid, pale, 0.75) : mid; }
		if (hurt > 0.0) { c.rgb = mix(c.rgb, white, hurt * 0.6); }
	} else if (made) { c = vec4(ink * 0.5, 0.95); }
	// --- His arms, when he uses them.
	vec4 la = arm(p, vec2(-17.0, -22.0), hand_l, -1.0, 1.0, 0.0, grip_l);
	vec4 ra = arm(p, vec2(17.0, -22.0), hand_r, 1.0, 0.85, drape, grip_r);
	if (la.a > 0.0) { c = over(la, c); made = made || la.a > 0.5; }
	if (ra.a > 0.0) { c = over(ra, c); made = made || ra.a > 0.5; }
	if (echo > 0.0) { float a = d > 0.0 ? 0.20 * (1.0 - echo) : 0.0; c = vec4(low, a); }
	else if (layer > 0 && made != (layer == 2)) { c.a = 0.0; }
	c.a *= 1.0 - state.x * 0.0;
	if (heap) {
		c = vec4(0.0); float u = x / 70.0; float hill = 17.0 * pow(max(1.0 - u * u, 0.0), 0.7) + 5.0 * sin(x * 0.13 + 1.0) * (1.0 - abs(u)) + 2.0 * sin(x * 0.31);
		float in_it = min(y - (FOOT - 3.0 - hill), FOOT + 5.0 * sqrt(max(1.0 - u * u, 0.0)) + 1.5 * sin(x * 0.24) - y); if (abs(u) > 1.0) { in_it = -9.0; }
		float dim = max(1.0 - length(vec2(x, y - FOOT) / vec2(92.0, 20.0)), 0.0); c = vec4(ink * 0.5, 0.8 * smoothstep(0.0, 0.6, dim));
		if (in_it > 0.0) { float s = 0.42 + 0.26 * sin(x * 0.22 + (y - FOOT) * 0.16 + sin(x * 0.07) * 2.0) - 0.012 * (y - FOOT + 10.0); c = vec4(bands(clamp(s, 0.0, 1.0)), 1.0); if (in_it < 0.9) { c.rgb = y < FOOT - 2.0 ? mix(mid, pale, 0.75) : mid; } }
		// The hat on its side, its hook up.
		vec2 q = p - vec2(24.0, FOOT - 15.0); q = vec2(q.x * 0.94 + q.y * 0.34, q.y * 0.94 - q.x * 0.34);
		float h = max(limb(q, vec2(0.0), vec2(28.0, -1.0), 13.0, 8.6), limb(q, vec2(28.0, -1.0), vec2(42.0, -8.0), 8.6, 5.6)); h = max(h, limb(q, vec2(42.0, -8.0), vec2(47.0, -22.0), 5.6, 3.0)); h = max(h, limb(q, vec2(47.0, -22.0), vec2(40.0, -33.0), 3.0, 0.8)); if (q.x < 0.0) { h = -9.0; }
		float rim = 1.0 - length(vec2((q.x + 1.0) / 4.6, q.y / 25.0)); rim *= 5.0;
		if (h > 0.0) { c = vec4(bands(clamp(0.52 - q.y * 0.030, 0.0, 1.0)), 1.0); if (q.x > 5.0 && q.x < 10.0) { c.rgb = ink; } if (h < 0.9) { c.rgb = q.y < 0.0 ? mix(mid, pale, 0.75) : mid; } }
		if (rim > 0.0) { c = vec4(q.x < -1.5 ? low : ink, 1.0); if (rim < 1.0) { c.rgb = mix(mid, pale, 0.75); } }
	}
	if (fists) { c = vec4(0.0); if (grip_l > 0.5) { c = fist(p, hand_l - vec2(0.0, 0.0), 1.0); } if (grip_r > 0.5) { c = over(fist(p, hand_r, 0.95), c); } }
	if (black > 0.5) { c.rgb = vec3(0.0); c.a = step(0.9, c.a); }
	COLOR = vec4(c.rgb * c.a, c.a) * vec4(tint.rgb * tint.a, tint.a);
}
