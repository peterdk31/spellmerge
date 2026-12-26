shader_type canvas_item;
// The dark that closes over the ending's picture round one place and opens again (gameplay/feel/ending/ending_stage.gd).
// A soft edge: it is light, not art. Compiles on both renderers.

uniform vec4 dark : source_color = vec4(0.02, 0.016, 0.04, 1.0);
// The quad's size, where the light is left, how far it reaches (pixels), and how wide its edge is.
uniform vec2 size = vec2(1280.0, 720.0);
uniform vec2 middle = vec2(640.0, 360.0);
uniform float reach = 900.0;
uniform float edge = 260.0;

void fragment() {
	vec2 from = (UV * size - middle) / vec2(1.0, 0.82);
	COLOR = vec4(dark.rgb, dark.a * smoothstep(reach - edge * 0.5, reach + edge * 0.5, length(from)));
}
