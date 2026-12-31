shader_type canvas_item;
// The magic in the shaft: four ribbons wound round each other, always on their way down, dimmer where they go behind.

uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 size = vec2(60.0, 350.0);
uniform float half_wide = 15.0;
uniform float clock = 0.0;

void fragment() {
	vec2 at = floor(UV * size) + 0.5;
	float down = at.y / size.y;
	float ends = smoothstep(0.0, 0.05, down) * (1.0 - smoothstep(0.92, 1.0, down));
	float wide = half_wide + 12.0 * pow(clamp((down - 0.88) / 0.12, 0.0, 1.0), 2.0);
	vec4 seen = vec4(0.0);
	for (int k = 0; k < 4; k++) {
		float turn = at.y / 27.0 - clock * 1.5 + float(k) * 1.5708;
		float off = abs(at.x - size.x * 0.5 - sin(turn) * wide);
		float ahead = cos(turn);
		float body = texture(noise, vec2(float(k) * 0.23, at.y / 210.0 - clock * 0.10)).r;
		float thick = 1.4 + 2.6 * max(ahead, 0.0) * (0.35 + 1.1 * body);
		float on = step(off, thick) * step(0.30, texture(noise, vec2(0.61 + float(k) * 0.19, at.y / 420.0 - clock * 0.16)).g);
		vec3 colour = k == 0 ? vec3(0.878, 0.349, 0.184) : k == 1 ? vec3(0.310, 0.839, 0.863) : k == 2 ? vec3(0.608, 0.878, 0.290) : vec3(0.643, 0.310, 0.816);
		float core = step(off + 0.8, thick - 2.4) * step(-0.15, ahead);
		colour = mix(colour, vec3(1.0, 0.953, 0.847), core * 0.55);
		float much = on * (ahead > -0.15 ? 0.90 : 0.30) * (1.0 - 0.40 * down);
		// One before another: the later lies over what is there, but for a part of it that is behind.
		float over = ahead > -0.15 ? much : much * (1.0 - seen.a);
		seen = vec4(mix(seen.rgb, colour, over / max(over + seen.a * (1.0 - over), 0.001)), over + seen.a * (1.0 - over));
	}
	COLOR = vec4(seen.rgb, seen.a * ends);
}
