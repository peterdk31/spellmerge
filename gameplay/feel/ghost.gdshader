shader_type canvas_item;
render_mode unshaded;
// A foe that got up again as a ghost (`ghost_look.gd`): a dark, see-through veil in its own shape with a bright rim and
// eyes in its raiser's colour, hanging in the air, its lower end torn and drifting. One shader for every
// kind of foe: the body's own art is laid together first (its canvas group, the screen texture here), so the
// rim goes round the whole of it, not round each part.
//
//     rising    a light runs up through where it fell, then it is drawn up out of it (`risen`);
//     moving    its hem and two thin copies of it hang behind (`trail`);
//     leaving   it is eaten from its hem up and goes up in motes (`gone`).
//
// Worked out an art pixel at a time, in flat steps.

#include "res://core/display/art_detail.gdshaderinc"

uniform sampler2D body : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 feet = vec2(0.0);   // where it stands, in the world
uniform float tall = 32.0;       // how far up from there it reaches
uniform float risen = 1.0;       // 0 not begun, 1 up
uniform float gone = 0.0;        // how far on its way out
uniform float strength = 1.0;    // its flicker
uniform vec2 trail = vec2(0.0);  // how far it hangs behind the way it goes
uniform float clock = 0.0;
uniform vec4 light : source_color = vec4(1.0); // its raiser's colour

const vec3 DARK = vec3(0.078, 0.071, 0.122); // the Outline
// How high it hangs, and how much wider its hem is than its foot.
const float LIFT = 5.0;
const float FLARE = 1.1;
// The share of its rising the light runs through the wreck, before it comes.
const float RUNS = 0.38;
const float PIXEL = 1.0 / ART_DETAIL;
// A mote's square.
const float CELL = 2.0;

// Its raiser's colour as its rim has it: deeper, so the room's light on it does not wash it white.
vec3 rim_of(vec3 colour) {
	return mix(colour * colour, colour, 0.65);
}

varying vec2 world_at;
varying vec4 tint;
varying flat vec2 screen_per_world;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	screen_per_world = vec2(length(CANVAS_MATRIX[0].xy), length(CANVAS_MATRIX[1].xy));
	tint = COLOR;
}

float hash(vec2 cell) {
	uvec2 q = uvec2(ivec2(cell) + 32768) * uvec2(1597334677u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334677u;
	return float(n >> 8u) / 16777215.0;
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float up_at(vec2 q) {
	return clamp(-(q.y + LIFT) / tall, 0.0, 1.0);
}

// Where in the standing body's art the point `q` (from its feet) of the ghost shows, `grown` of it out.
vec2 from_art(vec2 q, float grown) {
	float hang = 1.0 - up_at(q);
	hang *= hang;
	vec2 at = q + vec2(0.0, LIFT + sin(clock * 2.1) * 1.2);
	at.x -= sin(clock * 1.9 + q.y * 0.16) * 2.2 * hang + trail.x * 0.7 * hang;
	at.x /= (1.0 + FLARE * hang) * mix(0.4, 1.0, grown);
	at.y /= max(grown, 0.06);
	return at;
}

// The art at `at` from the feet; `here` is this pixel's own place, `uv` its place in the picture.
// Nothing past the body and the margin cleared round it: the picture there is whatever was drawn before.
vec4 art(vec2 uv, vec2 at, vec2 here, vec2 per_world) {
	if (abs(at.x) > 50.0 || at.y > 40.0 || at.y < -tall - 40.0) {
		return vec4(0.0);
	}
	return texture(body, uv + (at - here) * per_world);
}

// Whether the veil is whole at `q`: torn toward its hem, eaten from there up as it goes.
bool whole(vec2 q) {
	float up = up_at(q);
	float torn = noise(vec2(q.x * 0.3, q.y * 0.11 - clock * 1.1)) * 0.7 + noise(vec2(q.x * 0.7 + 9.0, q.y * 0.25 - clock * 1.7)) * 0.3;
	if (torn < smoothstep(0.52, 1.0, 1.0 - up) * 0.95) {
		return false;
	}
	return gone <= 0.0 || gone * 1.5 < up * 0.8 + torn * 0.5 + 0.02;
}

void fragment() {
	vec2 per_world = screen_per_world * SCREEN_PIXEL_SIZE;
	vec2 here = world_at - feet;
	vec2 p = art_centre(world_at) - feet;
	vec3 rim = rim_of(light.rgb);
	float grown = smoothstep(RUNS * 0.6, 1.0, risen);
	float out_of_it = smoothstep(RUNS * 0.6, RUNS, risen);
	vec4 c = vec4(0.0);

	vec4 own = art(SCREEN_UV, from_art(p, grown), here, per_world);
	bool inside = own.a > 0.5 && whole(p);
	// How near its edge: 1 on it, 2 beside it; outside, 1 against it.
	int edge = 0;
	for (int i = 0; i < 8; i++) {
		float far = i < 4 ? PIXEL : 2.0 * PIXEL;
		vec2 way = (i & 1) == 0 ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
		vec2 q = p + way * ((i & 2) == 0 ? far : -far);
		bool there = art(SCREEN_UV, from_art(q, grown), here, per_world).a > 0.5 && whole(q);
		if (there != inside && edge == 0) {
			edge = i < 4 ? 1 : 2;
		}
	}
	if (inside) {
		float bright = own.r;
		if (min(own.r, own.b) - own.g > 0.4 && abs(own.r - own.b) < 0.03) {
			// Its eyes.
			bright = (own.r - 0.5) * 2.0;
			c = bright < 0.3 ? vec4(DARK, 0.95) : vec4(mix(rim, light.rgb, smoothstep(0.55, 0.95, bright)), 1.0);
		} else if (edge == 1) {
			c = vec4(rim, 1.0);
		} else {
			bright = dot(own.rgb, vec3(0.299, 0.587, 0.114));
			float shade = smoothstep(0.05, 0.8, bright);
			c = vec4(mix(DARK, rim * 0.55, shade), 0.72 - 0.1 * shade);
			if (edge == 2) {
				c = vec4(mix(c.rgb, rim, 0.4), 0.8);
			}
			// Struck, it fills with its own colour, never with white.
			c = mix(c, vec4(rim * 0.85, 0.8), smoothstep(0.96, 1.0, bright));
		}
	} else {
		if (edge == 1) {
			// A dark line round it, so its rim stands out on a bright floor.
			c = vec4(DARK, 0.75);
		}
		// Its thin copies behind it.
		float lag = clamp(length(trail) / 6.0, 0.0, 1.0);
		if (lag > 0.05) {
			for (int k = 1; k < 3; k++) {
				vec2 q = p - trail * 0.5 * float(k);
				if (art(SCREEN_UV, from_art(q, grown), here, per_world).a > 0.5 && whole(q)) {
					float thin = lag * (0.52 - 0.18 * float(k));
					c = thin > c.a ? vec4(rim * 0.8, thin) : c;
				}
			}
		}
	}
	c.a *= out_of_it;

	// The light runs up through where it fell.
	if (risen < RUNS + 0.2) {
		vec2 q = p + vec2(0.0, LIFT);
		if (art(SCREEN_UV, p, here, per_world).a > 0.5) {
			float behind = risen / RUNS * 1.2 - up_at(q);
			float lit = smoothstep(0.0, 0.08, behind) * (1.0 - smoothstep(0.1, 0.55, behind)) * 0.85;
			c = lit > c.a ? vec4(mix(rim, light.rgb, smoothstep(0.6, 0.85, lit)), lit) : c;
		}
	}
	// It goes up in motes.
	if (gone > 0.0) {
		for (int i = 0; i < 4; i++) {
			float layer = float(i);
			float rise = gone * (22.0 + 9.0 * layer);
			vec2 q = p + vec2(sin(clock * 2.6 + layer * 1.9) * 3.0 * gone, rise);
			vec2 cell = floor(q / CELL);
			vec2 middle = (cell + 0.5) * CELL;
			float mine = hash(cell + vec2(layer * 37.0, 5.0));
			vec2 off = abs(q - middle);
			bool freed = gone * 1.5 > up_at(middle) * 0.8 + mine;
			if (mine < 0.17 && freed && max(off.x, off.y) < (mine < 0.08 ? 1.0 : 0.5) && art(SCREEN_UV, from_art(middle, 1.0), here, per_world).a > 0.5) {
				float shown = (1.0 - smoothstep(0.6, 1.0, gone)) * smoothstep(0.0, 0.1, gone);
				c = shown > c.a ? vec4(mine < 0.03 ? light.rgb : rim, shown) : c;
			}
		}
	}
	c.a *= strength;
	COLOR = c * tint;
}
