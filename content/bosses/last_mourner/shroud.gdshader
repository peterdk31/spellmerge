shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://core/display/time_drain.gdshaderinc"
// The Last Mourner's shroud (docs/milestones/graveyard.md, "The body"; the owner's pick D of
// 2026-12-22): a hooded robe of light, see-through and lit from inside, a sad face in the dark of
// its hood, tears of light, a hem that comes apart into wisps, and a soft glow round all of it.
//
// Drawn on the grid of its texture's own pixels (two a world pixel) and in flat steps, so it is
// pixel art that moves; only its glow is soft (docs/STYLE.md, "A body of light"). The texture itself
// is not read: it is the still the game reads a body's colours from, and its size is the room here.
//
// What the body does comes from `SpiritBody` (gameplay/actor/spirit_body.gd), already eased. Its
// staff's pieces are sprites under this one, seen through it.

uniform float clock = 0.0;
uniform float hurry = 0.0;         // seconds a beam of its own has been out: it moves faster by them
uniform vec2 trail = vec2(0.0);   // how far its lower part hangs behind (world px)
uniform vec2 gaze = vec2(0.0);    // the way it looks
uniform vec2 casting = vec2(0.0); // x its wind-up, y a beam of its own is out
uniform vec4 state = vec4(0.0);   // x ghost form, y dazed, z hurt, w faded away
uniform vec3 forming = vec3(0.0, 0.0, 1.0); // its entrance: x still to come, y its eyes shut, z its first tear's way
uniform float sinks = 0.0;        // buried: its light falls into the ground
uniform float parting = 0.0;      // on its way out for good
uniform int layer = 0;            // 0 all of it, 1 its glow only, 2 only what it is made of
uniform float lets_through = 0.0; // how much of its beams' light shines through its cloth
uniform float echo = 0.0;         // above 0: an afterimage, this far gone

// Its light: the palette's Ice leaned toward a moonlit blue, as the owner picked it, and stopped
// well short of Player 1's (docs/STYLE.md, "Readability"); the Outline; Stone's light, its husk.
uniform vec3 deep : source_color = vec3(0.071, 0.306, 0.439);
uniform vec3 low : source_color = vec3(0.114, 0.451, 0.565);
uniform vec3 mid : source_color = vec3(0.278, 0.725, 0.875);
uniform vec3 pale : source_color = vec3(0.776, 0.953, 0.992);
uniform vec3 dark : source_color = vec3(0.078, 0.071, 0.122);
uniform vec3 grave : source_color = vec3(0.478, 0.463, 0.58);

// The shape's own units are a little larger than the world's.
const float UNIT = 0.82;
// Its heart, its face and the floor under it, in those units from its middle (y down).
const vec2 HEART = vec2(0.0, 5.0);
const float FACE_Y = -40.5;
const float FLOOR_Y = 56.0;

// Its node's and its body's own tint (a spawn's fade, a fall's): written over the light it draws.
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

// A whole-number hash: the same speckle on every GPU, however long the clock has run.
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

float cloud(vec2 p) {
	return noise(p) * 0.6 + noise(p * 2.1 + 7.3) * 0.4;
}

// How far inside an oval a point is, about in px (below 0: outside).
float oval(vec2 p, vec2 r) {
	return (1.0 - length(p / r)) * min(r.x, r.y);
}

// `top` laid over `under`, both with their own alpha.
vec4 over(vec4 top, vec4 under) {
	float a = top.a + under.a * (1.0 - top.a);
	return a <= 0.0 ? vec4(0.0) : vec4((top.rgb * top.a + under.rgb * under.a * (1.0 - top.a)) / a, a);
}

void fragment() {
	vec2 texels = 1.0 / TEXTURE_PIXEL_SIZE;
	vec2 p = (floor(UV * texels) + 0.5 - texels * 0.5) / (2.0 * UNIT);
	float wind = casting.x;
	float beam = casting.y;
	float ghost = state.x;
	float daze = state.y;
	float hurt = state.z;
	float gone = max(state.w, parting);
	// The light in it: up with a wind-up and a beam, unsteady while dazed, out in ghost form.
	float beat = 0.9 + 0.1 * sin(clock * 2.2) - daze * 0.35 * smoothstep(0.35, 0.75, noise(vec2(clock * 7.0, 3.0)));
	float light = beat * (1.0 - ghost) * (1.0 - state.w) * (1.0 - smoothstep(0.55, 1.0, parting)) * (1.0 - forming.x);

	// --- The robe: `d` is how far inside it a point is.
	float y = p.y;
	float t = clamp((y + 62.0) / 128.0, 0.0, 1.0);
	float hang = t * t;
	// Dazed it sinks into its own hem, its hood nodding to one side.
	y -= daze * 7.0 * (1.0 - t);
	float nod = daze * 2.5 * (1.0 - t) * (1.0 - t) * sin(clock * 1.7);
	float x = p.x - sin(clock * 1.5 - t * 3.6) * (7.0 + 3.0 * beam) * hang - trail.x / UNIT * hang - nod;
	// A flinch runs down it.
	x += hurt * 1.7 * sin(y * 0.35 + clock * 40.0) * (1.0 - t);
	float over_brow = (y + 38.0) / 23.0;
	float hood = 18.5 * sqrt(max(0.0, 1.0 - over_brow * over_brow));
	float robe = 0.0;
	if (y > -40.0) {
		robe = mix(17.5, 38.0 - 7.0 * wind + 5.0 * beam + 6.0 * daze, smoothstep(-34.0, 30.0, y));
		robe += sin(y * 0.16 - clock * 2.4 - hurry * 2.0) * (2.0 + 1.5 * beam) * t;
	}
	float wide = max(hood, robe * smoothstep(-42.0, -24.0, y));
	if (y > -40.0 && y < -20.0) {
		wide = max(wide, 17.0);
	}
	float d = y < -61.0 ? -9.0 : min(wide - abs(x), y + 61.0);
	// The hem comes apart, from lower down the stiller it stands.
	float tear = cloud(vec2(x * 0.13, y * 0.035 - clock * 0.75 - hurry * 0.6));
	d -= smoothstep(0.5, 1.0, t) * 62.0 * max(tear - 0.12, 0.0) + max(0.0, y - 36.0 + trail.y * 0.5) * 1.1;
	// Fading away it is eaten from its hem to its hood, its last light its face's.
	float eaten = cloud(vec2(p.x * 0.16, p.y * 0.11 - clock * 0.8));
	d -= gone > 0.0 ? 46.0 * max(gone * 1.65 - (1.0 - t) * 0.75 - eaten * 0.55, 0.0) : 0.0;

	// Coming in it grows the other way: its hood first, its hem last.
	d -= forming.x > 0.0 ? 46.0 * max(forming.x * 2.1 - (1.0 - t) * 0.75 - eaten * 0.55, 0.0) : 0.0;

	if (echo > 0.0) {
		// An afterimage: its thin light, a little brighter at its edge.
		float shown = d > 0.0 ? (d < 1.6 ? 0.42 : 0.16) * (1.0 - echo) : 0.0;
		float a = shown * step(eaten * 0.7, 1.0 - echo * 0.6);
		COLOR = vec4(mix(mid, low, echo) * a, a);
	} else {
		// --- The glow round it, soft: about its body, at its heart and in a pool on the floor.
		vec4 c = vec4(mid, 0.0);
		float round_it = max(1.0 - length(vec2(p.x, p.y + 6.0) / vec2(76.0, 84.0)), 0.0);
		float pool = max(1.0 - length(vec2(p.x, p.y - FLOOR_Y) / vec2(50.0, 15.0)), 0.0);
		c.a = (0.55 + 0.15 * wind + 0.2 * beam) * round_it * round_it + 0.4 * pool * pool;
		c.a *= light;

		// --- What it is made of.
		float shade = 0.0;
		vec4 skin = vec4(0.0);
		if (d > 0.0) {
			float fold = sin(x / max(wide, 8.0) * 8.0 + sin(y * 0.05 + clock) * 1.2);
			shade = 0.38 + 0.28 * fold * smoothstep(-26.0, 0.0, y) + 0.25 * (1.0 - t);
			shade += (cloud(vec2(p.x * 0.05, y * 0.05 - clock * 0.5)) - 0.5) * 0.35 + 0.2 * beam;
			// At its end it is bright once more before it comes apart.
			shade += 0.55 * smoothstep(0.0, 0.18, parting);
			shade = floor(clamp(shade, 0.0, 1.0) * 4.0) / 4.0;
			skin = vec4(mix(deep, mid, min(shade * 1.35, 1.0)), 0.4 + 0.26 * shade);
			if (d < 3.0) {
				skin = vec4(mid, 0.72);
			}
			if (d < 1.1) {
				skin = vec4(pale, 0.96);
			}
		} else if (d > -1.0) {
			// A dark line round it, so it stands out on its own beams.
			skin = vec4(dark, 0.7);
		}
		// Its heart: where its spells gather and leave from.
		float heart = length((p - HEART) / vec2(1.0, 1.5)) / (17.0 + 5.0 * wind + 6.0 * beam);
		heart = max(1.0 - heart, 0.0);
		vec4 core = vec4(mix(pale, vec3(1.0), smoothstep(0.35, 0.8, heart)), min(heart * heart * (0.95 + 1.3 * wind + 1.0 * beam), 0.95) * light);

		// --- The face, in the dark of the hood (the staff's broken ring lies round it).
		vec2 f = vec2(x - trail.x * 0.02, y - FACE_Y);
		float hollow = d > 0.0 ? oval(f, vec2(9.4, 9.8)) : -1.0;
		float lit = 0.0;
		if (hollow > 0.0) {
			f -= gaze * vec2(1.1, 0.8);
			// How open its eyes are: heavy at rest, wide as it casts, squeezed by a hit, shut in
			// ghost form and at its end; it blinks now and then.
			float beat_at = clock * 0.23;
			float blink = smoothstep(0.945, 0.965, fract(beat_at)) * (1.0 - smoothstep(0.98, 1.0, fract(beat_at))) * (1.0 - daze);
			float open = mix(1.0, 1.75, max(wind, beam));
			open *= (1.0 - 0.75 * hurt) * (1.0 - 0.9 * blink);
			open *= 1.0 - 0.9 * max(max(ghost, forming.y), smoothstep(0.0, 0.25, parting));
			float side = f.x < 0.0 ? -1.0 : 1.0;
			vec2 e = vec2(f.x * side - 4.0, f.y - 0.6);
			// Its eyes hang down at their outer ends; a hit pinches them level.
			e.y -= e.x * (0.55 - 0.35 * hurt);
			float eye = oval(e, vec2(2.9, max(1.9 * open, 0.45)));
			// Dazed they are rings, seeing nothing.
			eye = min(eye, mix(3.0, 1.2 - eye, daze));
			lit = max(lit, eye);
			// Its brows: two short strokes, their inner ends raised; higher the more it asks of itself.
			vec2 b = vec2(f.x * side - 4.2, f.y + 3.9 + 1.0 * max(wind, beam) - 1.4 * hurt);
			b.y -= b.x * (0.5 + 0.25 * wind - 0.9 * hurt);
			lit = max(lit, step(abs(b.x), 2.6) * step(abs(b.y), 0.42) * (1.0 - ghost));
		}
		if (hollow > 0.0) {
			skin = vec4(mix(dark, deep, 0.35), hollow < 1.0 ? 0.8 : 0.92);
			core.a *= 0.4;
		}
		c = over(skin, c);
		c = over(core, c);
		if (lit > 0.0) {
			c = vec4(lit > 0.7 ? vec3(1.0) : mix(pale, vec3(1.0), beam), 1.0);
		}

		// --- Tears of light: a drop from each eye now and then, streams while a beam is out.
		vec2 w = vec2(abs(x) - 4.8, y - FACE_Y);
		float which = x < 0.0 ? 0.0 : 0.45;
		float fall = fract(clock * 0.45 + hurry * 0.65 + which);
		float drop = oval(w - vec2(0.0, 3.0 + fall * 27.0), vec2(0.95, 2.1 + 3.0 * beam));
		if (beam > 0.0 && abs(w.x) < 0.5 && w.y > 2.0 && w.y < 2.0 + 24.0 * beam && noise(vec2(which * 9.0, w.y * 0.3 - clock * 7.0)) > 0.35) {
			drop = 1.0;
		}
		if (drop > 0.0 && d > 0.0) {
			// Dried up while it is dazed, and in ghost form.
			float wet = (1.0 - ghost) * (1.0 - daze) * (1.0 - smoothstep(0.75, 1.0, fall) * (1.0 - beam));
			// None before its first has fallen.
			wet *= smoothstep(0.7, 1.0, forming.z);
			c = mix(c, vec4(mix(pale, vec3(1.0), 0.6), 1.0), wet);
		}

		if (forming.z > 0.0 && forming.z < 1.0 && x < 0.0 && d > 0.0) {
			// Its first tear: it swells in one eye, then falls.
			float down = max(forming.z - 0.25, 0.0) / 0.75;
			float first = oval(w - vec2(0.0, 2.0 + down * down * 30.0), vec2(1.3, 2.9) * smoothstep(0.0, 0.25, forming.z));
			if (first > 0.0) {
				c = mix(c, vec4(1.0), 1.0 - smoothstep(0.8, 1.0, down));
			}
		}

		// --- Struck: light runs over it, its edge last.
		if (hurt > 0.0 && d > 0.0 && lit <= 0.0) {
			c = mix(c, vec4(mix(pale, vec3(1.0), hurt), max(c.a, 0.85)), hurt * (hollow > 0.0 ? 0.25 : 0.65));
		}

		// --- Ghost form: its light goes out by patches; a torn grey outline and a shut face stay.
		if (ghost > 0.0) {
			vec4 husk = vec4(0.0);
			vec3 thin = mix(mid, grave, 0.6);
			if (d > 0.0) {
				husk = vec4(deep * 0.5, 0.18);
				if (d < 1.1 && cloud(vec2(p.x * 0.09, p.y * 0.09 - clock * 0.9)) > 0.4) {
					husk = vec4(thin, 0.66);
				}
				if (hollow > 0.0) {
					husk = vec4(dark, 0.4);
				}
				if (hollow > 0.0 && hollow < 1.0) {
					husk = vec4(thin, 0.55);
				}
				if (lit > 0.0) {
					husk = vec4(thin, 0.9);
				}
			}
			// Its light drains out from the hem up to the hood along a torn edge, and fills it again so.
			float up_it = clamp((48.0 - p.y) / 96.0, 0.0, 1.0);
			float drained = ghost * 1.04 - (0.72 * up_it + 0.28 * noise(p * vec2(0.3, 0.14) + 5.0)) - 0.02;
			if (drained > 0.0) {
				c = husk;
			} else if (drained > -0.035 && d > 0.0) {
				c = vec4(pale, max(c.a, 0.85));
			}
		}

		// --- Wisps: one falls in each of the hem's columns; going away it is all wisps, rising.
		float column = floor(p.x / 5.0);
		float own = hash(vec2(column, 7.0));
		float rate = 0.24 + 0.16 * own;
		float along = fract(clock * rate + own * 5.0);
		float turn = floor(clock * rate + own * 5.0);
		vec2 at = vec2((column + 0.5) * 5.0 + (hash(vec2(column, turn)) - 0.5) * 3.0 + sin(clock * 1.7 + own * 9.0) * 1.2, mix(26.0, 66.0, along));
		vec2 off = p - at - vec2(trail.x * along, 0.0);
		float wisp = step(max(abs(off.x), abs(off.y)), own > 0.5 ? 0.65 : 1.2) * step(abs(p.x), 40.0);
		wisp *= (1.0 - along) * min(along * 8.0, 1.0) * (1.0 - 0.7 * ghost) * (1.0 - gone) * (1.0 - forming.x);
		if (gone > 0.0) {
			float up = fract(clock * (0.5 + 0.4 * own) + own * 3.0);
			float from = mix(40.0, -40.0, clamp(gone + 0.3 * (own - 0.5), 0.0, 1.0));
			vec2 rising = p - vec2((column + 0.5) * 5.0 + sin(clock * 2.0 + own * 9.0) * 1.5, from - up * 34.0);
			float shown = step(max(abs(rising.x), abs(rising.y)), own > 0.5 ? 0.65 : 1.2) * step(abs(p.x), wide + 4.0);
			wisp = max(wisp, shown * (1.0 - up) * smoothstep(0.0, 0.15, gone) * (1.0 - smoothstep(0.85, 1.0, gone)));
		}
		// Coming in, light rises out of the ground into its cloth.
		if (forming.x > 0.0 && forming.x < 1.0) {
			float up = fract(clock * (0.8 + 0.5 * own) + own * 3.0);
			up = sinks > 0.5 ? 1.0 - up : up;
			float reach_y = mix(20.0, -44.0, forming.x);
			vec2 rising = p - vec2((column + 0.5) * 5.0 * mix(1.0, 0.45, up) + sin(clock * 2.0 + own * 9.0) * 1.5, mix(FLOOR_Y, reach_y, up));
			float shown = step(max(abs(rising.x), abs(rising.y) * 0.5), own > 0.5 ? 0.65 : 1.0) * step(abs(p.x), 34.0);
			wisp = max(wisp, shown * smoothstep(0.0, 0.2, forming.x) * (1.0 - smoothstep(0.85, 1.0, forming.x)));
		}
		// Winding up, light is drawn out of the air to its heart.
		if (wind > 0.0) {
			vec2 h = p - HEART;
			float spoke = floor(atan(h.y, h.x) * 3.0);
			float own_spoke = hash(vec2(spoke, 3.0));
			float in_it = 52.0 * (1.0 - fract(clock * 1.5 + own_spoke)) + 6.0;
			vec2 mote_at = vec2(cos((spoke + 0.5) / 3.0), sin((spoke + 0.5) / 3.0)) * in_it;
			vec2 m = abs(h - mote_at);
			wisp = max(wisp, step(max(m.x, m.y), 0.95) * wind * (1.0 - smoothstep(44.0, 58.0, in_it)));
		}
		c = over(vec4(mix(pale, vec3(1.0), wind * 0.5), wisp), c);
		COLOR = c;
		// What it is made of lies over its beams, all its glow and its wisps under them.
		bool made = d > -1.0;
		if (layer > 0 && made != (layer == 2)) {
			c.a = 0.0;
		}
		COLOR = vec4(c.rgb * c.a, c.a);
		// Its beams' light comes through its cloth and is added to the cloth's own, so it shines there in
		// the cloth's colour; not through its face.
		COLOR.a *= 1.0 - (hollow > 0.0 ? 0.0 : lets_through * beam * (1.0 - core.a));
	}
	COLOR *= vec4(tint.rgb * tint.a, tint.a);
	COLOR.rgb = drained(COLOR.rgb);
}
