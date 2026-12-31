shader_type canvas_item;
// The wizard's map: each place in pencil until it is awake, then in ink and wash. A place wakes from its gate outwards:
// the ink's lines run first, the colour spreads behind them with a dark wet edge. `places` says whose each pixel is
// (tools/journey_art/ink: the road's stretch times 32; 0 is always inked).

uniform sampler2D pencil : filter_linear, repeat_disable;
uniform sampler2D places : filter_nearest, repeat_disable;
// By stretch of the road: how far awake, where its waking begins, and how far it reaches from there.
uniform float awake[6];
uniform vec2 gates[6];
uniform float reaches[6];
uniform float clock = 0.0;

const vec2 SIZE = vec2(1280.0, 720.0);
// Shares of a place's reach: how far the colour is behind the lines, how wide its wet edge is, and how far past the
// place's end the lines run, so that the colour gets there too.
const float BEHIND = 0.20;
const float WET = 0.055;
const float PAST = 1.62;
const vec2 RUNES = vec2(616.0, 663.0);

float hash(vec2 at) {
	vec3 p = fract(vec3(at.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 within = fract(at);
	within = within * within * (3.0 - 2.0 * within);
	float top = mix(hash(cell), hash(cell + vec2(1.0, 0.0)), within.x);
	return mix(top, mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), within.x), within.y);
}

// The art's pixels stay square and sharp at any scale: only their seams are mixed.
vec2 crisp(vec2 at) {
	vec2 seam = floor(at + 0.5);
	return (seam + clamp((at - seam) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / SIZE;
}

void fragment() {
	vec2 at = UV * SIZE;
	vec2 pixel = floor(at) + 0.5;
	vec2 from = crisp(at);
	vec3 inked = texture(TEXTURE, from).rgb;
	vec3 sketched = texture(pencil, from).rgb;
	int place = int(texture(places, pixel / SIZE).r * 255.0 / 32.0 + 0.5);
	float woken = place == 0 ? 1.0 : awake[place];
	vec3 seen = woken >= 1.0 ? inked : sketched;
	if (woken > 0.0 && woken < 1.0) {
		// Ragged as ink runs in paper: great tongues, small ones, and the paper's tooth.
		float ragged = (noise(pixel / 46.0) - 0.5) * 0.34 + (noise(pixel / 11.0) - 0.5) * 0.09 + (hash(pixel) - 0.5) * 0.022;
		float lines = woken * PAST - distance(pixel, gates[place]) / reaches[place] - ragged - 0.02;
		float colour = lines - BEHIND;
		float dark = 1.0 - smoothstep(0.24, 0.36, dot(inked, vec3(0.34, 0.5, 0.16)));
		seen = mix(sketched, inked, dark * step(0.0, lines) * step(colour, 0.0));
		// Damp runs a little ahead of the colour; its edge is where the wash pools, and it dries paler behind.
		seen *= 1.0 - 0.10 * smoothstep(-WET * 1.5, 0.0, colour) * step(colour, 0.0);
		seen = mix(seen, inked, step(0.0, colour));
		float pooled = step(0.0, colour) * (1.0 - smoothstep(0.0, WET, colour));
		seen *= 1.0 - pooled * vec3(0.46, 0.42, 0.24);
		float gloss = step(0.0, colour) * (1.0 - smoothstep(WET, WET * 5.0, colour)) * step(0.80, noise(pixel / vec2(9.0, 3.0)));
		seen += gloss * 0.16;
	}
	// The hub's runes breathe.
	float rune = 1.0 - smoothstep(0.8, 1.0, length((pixel - RUNES) / vec2(47.0, 16.0)));
	seen += rune * step(seen.r + 0.12, seen.b) * vec3(0.10, 0.16, 0.14) * (0.5 + 0.5 * sin(clock * 1.9));
	COLOR = vec4(seen, 1.0);
}
