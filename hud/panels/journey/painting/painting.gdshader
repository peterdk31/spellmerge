shader_type canvas_item;
// The painting: the world by moonlight where a place sleeps, in its own colours with its lamps lit where it is awake.
// `places` holds how much each point is each place's (tools/journey_art/painting): the Vaults, the graveyard and the
// shore in its upper half, the gardens, the castle and the open water in its lower.

uniform sampler2D lamps : filter_linear, repeat_disable;
uniform sampler2D places : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
// How awake the five places are: 0 or 1 but for the one waking, which wakes from its gate outwards.
uniform vec3 awake_low = vec3(0.0);
uniform vec2 awake_high = vec2(0.0);
uniform vec3 waking_low = vec3(0.0);
uniform vec2 waking_high = vec2(0.0);
uniform float waking = 0.0;
uniform vec2 gate = vec2(0.0);
uniform float reach = 400.0;
// The wizard's window, which is never dark, and the light the party carries.
uniform vec2 window = vec2(600.0, 143.0);
uniform vec2 party = vec2(0.0);
uniform float clock = 0.0;

const vec2 SIZE = vec2(1280.0, 720.0);

// The art's pixels stay square and sharp at any scale: only their seams are mixed.
vec2 crisp(vec2 at) {
	vec2 seam = floor(at + 0.5);
	return (seam + clamp((at - seam) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / SIZE;
}

void fragment() {
	vec2 at = UV * SIZE;
	vec2 half_uv = vec2(UV.x, UV.y * 0.5);
	vec3 low = texture(places, half_uv).rgb;
	vec3 high = texture(places, half_uv + vec2(0.0, 0.5)).rgb;
	float water = smoothstep(0.4, 0.8, high.z);
	// The sea heaves: each row slides by whole pixels, no two alike.
	float swell = sin(at.y * 0.55 + clock * 1.7) + sin(at.y * 0.21 - clock * 1.1);
	vec2 seen = at + vec2(floor(swell * 0.9 + 0.5) * water, 0.0);
	vec2 from = crisp(seen);
	vec3 day = texture(TEXTURE, from).rgb;
	vec3 light = texture(lamps, from).rgb;
	vec2 grain = texture(noise, at / vec2(310.0, 230.0)).rg;

	float always = clamp(1.0 - low.r - low.g - low.b - high.r - high.g, 0.0, 1.0);
	float far = distance(at, gate) / reach + (grain.x - 0.5) * 0.35;
	float front = waking * 1.65 - far;
	float here = smoothstep(0.0, 0.30, front) * step(0.001, waking);
	float of_waking = dot(low, waking_low) + dot(high.xy, waking_high);
	float awake = clamp(always + dot(low, awake_low) + dot(high.xy, awake_high) + of_waking * here, 0.0, 1.0);

	// Asleep: the moon alone, and mist that drifts over it.
	float bright = dot(day, vec3(0.30, 0.55, 0.15));
	vec3 cold = pow(bright, 0.95) * vec3(0.36, 0.38, 0.76) + vec3(0.03, 0.026, 0.085);
	cold = cold * 0.86 + day * 0.14;
	float mist = texture(noise, vec2(at.x / 620.0 + clock * 0.007, at.y / 130.0)).r * 0.6 + texture(noise, vec2(at.x / 260.0 - clock * 0.012, at.y / 70.0 + 0.3)).g * 0.4;
	mist = clamp((mist - 0.42) * 2.4, 0.0, 1.0) * 0.40;
	cold = mix(cold, vec3(0.36, 0.36, 0.62), mist);

	// The lamps live: each patch of them a little on its own.
	float flicker = 0.90 + 0.16 * texture(noise, vec2(clock * 0.21, 0.0) + floor(at / 46.0) * 0.137).r;
	float open_window = pow(clamp(1.0 - distance(at, window) / 60.0, 0.0, 1.0), 1.2) * mix(0.5, 1.0, high.y);
	vec3 seen_colour = mix(cold + light * open_window * (1.0 - awake), day + light * flicker, awake);
	// Glints on the water that is awake.
	float glint = step(0.72, texture(noise, vec2(at.x / 90.0 + clock * 0.03, at.y / 22.0 - clock * 0.05)).g) * step(0.30, bright);
	seen_colour += vec3(0.10, 0.16, 0.15) * glint * water * awake;
	// Where it is waking, the first light runs ahead.
	float edge = smoothstep(-0.10, 0.06, front) * (1.0 - smoothstep(0.06, 0.34, front)) * of_waking * step(0.001, waking) * (1.0 - smoothstep(0.92, 1.0, waking));
	seen_colour += (bright * 1.2 + 0.05) * vec3(1.0, 0.72, 0.34) * edge;
	// What light the party has with it.
	float near = pow(clamp(1.0 - length((at - party) / vec2(100.0, 62.0)), 0.0, 1.0), 1.5);
	near = floor(near * 10.0 + grain.y) / 10.0;
	seen_colour = seen_colour * (1.0 + near * vec3(0.85, 0.70, 0.42)) + near * vec3(0.09, 0.07, 0.035);
	COLOR = vec4(seen_colour, 1.0);
}
