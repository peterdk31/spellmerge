shader_type canvas_item;
render_mode unshaded, blend_mix;
// The Last Mourner as light, three takes. Drawn on a grid of half world pixels (the art's own pixels), in flat steps.
uniform int look = 0;
uniform float time = 0.0;
uniform float ghost = 0.0;   // 0 itself, 1 ghost form
uniform float echo = 0.0;    // above 0: an afterimage, this far gone
uniform vec2 lag = vec2(0.0); // how the lower part trails, px
uniform vec2 size = vec2(150.0, 180.0);
uniform vec3 deep; uniform vec3 mid; uniform vec3 pale; uniform vec3 white;

float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n(p) * 0.6 + n(p * 2.1 + 7.3) * 0.4; }
float ell(vec2 p, vec2 c, vec2 r) { return (1.0 - length((p - c) / r)) * min(r.x, r.y); }

void fragment() {
	vec2 p = ((floor(UV * size * 2.0) + 0.5) / 2.0 - vec2(size.x * 0.5, 80.0)) / 0.82; // (0,0): its middle, y down
	float y = p.y;
	float d = -99.0;      // how far inside, px
	float shade = 0.0;    // 0 deep .. 1 pale, inside
	float dark = 0.0;     // the face's hollow
	float eye = 0.0;
	float t = clamp((y + 62.0) / 128.0, 0.0, 1.0);
	float sway = sin(time * 1.5 - t * 3.6) * 7.0 * t * t + lag.x * t * t;
	float x = p.x - sway;
	float gone = smoothstep(0.5, 1.0, t);
	if (look == 0) {
		// The shroud: a hooded figure of light, its hem coming apart.
		float hood = 18.5 * sqrt(max(0.0, 1.0 - pow((y + 38.0) / 23.0, 2.0)));
		float robe = y > -40.0 ? mix(17.5, 38.0, smoothstep(-34.0, 30.0, y)) + sin(y * 0.16 - time * 2.4) * 2.0 * t : 0.0;
		float w = max(hood, robe * smoothstep(-42.0, -24.0, y));
		if (y > -40.0 && y < -20.0) w = max(w, 17.0);
		d = (y < -61.0) ? -9.0 : w - abs(x);
		d = min(d, y + 61.0);
		float tear = fbm(vec2(x * 0.13, y * 0.035 - time * 0.75));
		d -= gone * 62.0 * max(tear - 0.12, 0.0) + max(0.0, y - 36.0) * 1.1;
		float fold = sin(x / max(w, 8.0) * 8.0 + sin(y * 0.05 + time) * 1.2);
		shade = 0.38 + 0.28 * fold * smoothstep(-26.0, 0.0, y) + 0.25 * (1.0 - t);
		dark = ell(vec2(p.x - lag.x * 0.02, y), vec2(0.0, -40.5), vec2(9.4, 9.8));
		for (float m = -1.0; m < 2.0; m += 2.0) {
			vec2 q = vec2(p.x * m - 4.0, y + 40.5); q.y -= q.x * 0.55;
			eye = max(eye, ell(q, vec2(0.0), vec2(2.9, 1.9 + 0.3 * sin(time * 2.0))));
		}
		// tears of light
		for (float m = -1.0; m < 2.0; m += 2.0) {
			float fall = fract(time * 0.45 + m * 0.25);
			eye = max(eye, ell(vec2(p.x * m - 4.6, y), vec2(0.0, -36.0 + fall * 26.0), vec2(0.9, 2.0)) * step(fall, 0.8));
		}
	} else if (look == 1) {
		// The grave flame: a tall slow flame, the staff its wick.
		float lick = sin(time * 2.3 + y * 0.075) * 6.0 * (1.0 - t) * (1.0 - t) * 1.6;
		float fx = p.x - lick - lag.x * 0.5 * (1.0 - t) * (1.0 - t);
		float u = clamp((y + 72.0) / 132.0, 0.0, 1.0);
		float w = 31.0 * pow(u, 0.85) * pow(max(0.0, 1.0 - u), 0.42) * 1.72;
		w += (fbm(vec2(fx * 0.09 + 3.0, y * 0.05 + time * 1.5)) - 0.5) * 15.0 * (1.15 - u);
		d = w - abs(fx);
		d = min(d, (60.0 - y) * 0.8);
		// tongues let go of its top and rise
		for (float k = 0.0; k < 4.0; k += 1.0) {
			float f = fract(time * 0.42 + k * 0.27);
			vec2 c = vec2(sin(k * 2.4 + time * 1.1) * (9.0 + 10.0 * f), -44.0 - f * 34.0);
			d = max(d, ell(p, c, vec2(4.6, 8.0) * (1.0 - f)));
		}
		// wisps under it
		float low = fbm(vec2(fx * 0.12, y * 0.04 + time * 1.0));
		d -= smoothstep(0.55, 1.0, u) * 44.0 * max(low - 0.1, 0.0);
		float inner = (w * 0.62 - abs(fx)) / 10.0 + (fbm(vec2(fx * 0.1, y * 0.06 + time * 1.7)) - 0.5) * 1.4;
		shade = 0.12 + 0.85 * clamp(inner, 0.0, 1.0) * smoothstep(-52.0, 14.0, y);
		x = fx;
		for (float m = -1.0; m < 2.0; m += 2.0) {
			vec2 q = vec2(x * m - 9.0, y + 3.0); q.y -= q.x * 0.6;
			dark = max(dark, ell(q, vec2(0.0), vec2(6.2, 4.6)));
			eye = max(eye, ell(q, vec2(0.0, 0.4), vec2(3.0, 1.7)));
		}
			} else {
		// The willow: a weeping crown of hanging strands of light round the staff.
		float s = 0.0; float best = -99.0;
		for (float k = 0.0; k < 15.0; k += 1.0) {
			float a = (k - 7.0) / 7.0;
			float len = 66.0 + 40.0 * h(vec2(k, 3.0)) - 16.0 * a * a;
			float v = clamp((y + 46.0 - 4.0 * (1.0 - a * a)) / len, -0.2, 1.4);
			float bx = a * 10.0 + a * 25.0 * sqrt(clamp(v * 2.0, 0.0, 1.0)) + a * 5.0 * v
				+ sin(time * 1.6 + k * 0.9 - v * 4.0) * 5.5 * v * v + lag.x * v * v;
			float w = 2.5 * (1.0 - 0.75 * clamp(v, 0.0, 1.0));
			float e = w - abs(p.x - bx);
			e = min(e, min(v * len + 2.0, (1.0 - v) * len));
			// beads of light run down each strand
			float bead = fract(v * 1.4 - time * 0.33 + h(vec2(k, 9.0)));
			if (e > best) { best = e; s = 0.35 + 0.65 * smoothstep(0.82, 0.97, bead) + 0.2 * (1.0 - abs(a)); }
			float broken = step(0.42, fbm(vec2(k * 3.1, y * 0.11 - time * 0.8)) + 0.5 * (1.0 - smoothstep(0.55, 1.0, v)));
			if (e == best) best = mix(min(best, -2.0), best, broken);
		}
		d = best; shade = s;
				float veil = step(-44.0, y) * (10.0 + 20.0 * sqrt(clamp((y + 46.0) / 30.0, 0.0, 1.0))) - abs(p.x - sway * 0.7);
		veil = min(veil, 34.0 - y - 20.0 * fbm(vec2(p.x * 0.14, time * 0.7)));
		if (d < 0.0 && veil > 0.0) { d = 0.01; shade = -1.0; }   // the thin light between the strands
				for (float m = -1.0; m < 2.0; m += 2.0) {
			vec2 q = vec2(p.x * m - 7.5, y + 19.0); q.y -= q.x * 0.45;
			dark = max(dark, ell(q, vec2(0.0), vec2(6.0, 5.0)));
			eye = max(eye, ell(q, vec2(0.0), vec2(3.4, 1.6)));
		}
	}
	vec4 c = vec4(0.0);
	float glim = fbm(vec2(p.x * 0.05, y * 0.05 - time * 0.5));
	if (d > 0.0) {
		float s = clamp(shade + (glim - 0.5) * 0.35, 0.0, 1.0);
		float step4 = floor(s * 4.0) / 4.0;
		c.rgb = mix(deep, mid, step4 * 1.35);
		c.a = 0.4 + 0.26 * step4;
		if (look == 2) { c.rgb = mix(mid, white, step4); c.a = 0.62 + 0.38 * step4; if (shade < 0.0) { c.rgb = deep; c.a = 0.42; } }
		else {
			if (d < 3.0) { c.rgb = mid; c.a = 0.72; }
			if (d < 1.1) { c.rgb = pale; c.a = 0.96; }
		}
		if (dark > 0.0 && look != 2) { c.rgb = deep * 0.32; c.a = dark < 1.0 ? 0.75 : 0.9; }
		if (dark > 0.0 && look == 2) { c.rgb = deep * 0.35; c.a = 0.85; }
		if (eye > 0.0) { c.rgb = eye > 0.8 ? white : pale; c.a = 1.0; }
	} else if (d > -1.0) {
		c = vec4(deep * 0.35, 0.7); // a dark line round it, so it stands out on its own beams
	}
	if (look == 0 && d > 0.0 && eye > 0.0) c = vec4(white, 1.0);
	// ghost form: its light goes out; only a torn thin outline stays, its eyes shut.
	if (ghost > 0.0) {
		vec4 g = vec4(0.0);
		bool edge = look == 2 ? (d > 0.3 && shade >= 0.0) : (d > 0.0 && d < 1.1);
		if (edge && fbm(vec2(p.x * 0.09, y * 0.09 - time * 0.9)) > 0.4) g = vec4(mix(mid, vec3(0.62), 0.55), 0.62);
		else if (d > 0.0) g = vec4(deep * 0.5, 0.16);
		if (dark > 0.0 && dark < 1.0) g = vec4(mix(mid, vec3(0.62), 0.55), 0.5);
		if (eye > 0.0 && eye < 0.8) g.a = 0.7;
		float cut = step(n(floor(p * 0.5) * 0.7), ghost);
		c = mix(c, g, cut);
	}
	if (echo > 0.0) {
		bool ring = d > 0.0 && d < 1.6;
		c = d > 0.0 ? vec4(mix(mid, deep, echo), (ring ? 0.42 : 0.15) * (1.0 - echo)) : vec4(0.0);
	}
	COLOR = c;
}
