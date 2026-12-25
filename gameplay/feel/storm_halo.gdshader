shader_type canvas_item;
render_mode unshaded, blend_add;
// The burst of light behind what a bolt struck (`StormStrike`): a disc in hard steps with uneven rays, under every
// body, so the one that was struck stands dark against it.

uniform float strength = 0.0;
// Turns its rays: another burst each strike.
uniform float turned = 0.0;
// Half the quad (world px).
uniform float reach = 150.0;
uniform vec4 edge : source_color = vec4(0.40, 0.52, 0.86, 1.0);
uniform vec4 pale : source_color = vec4(0.933, 1.0, 0.78, 1.0);

void fragment() {
	// On whole art pixels.
	vec2 p = (floor((UV - 0.5) * reach * 4.0) + 0.5) * 0.5;
	float angle = atan(p.y, p.x) + turned;
	float rays = 0.5 * sin(angle * 7.0) + 0.3 * sin(angle * 12.0 + turned * 5.0) + 0.2 * sin(angle * 19.0 - turned * 3.0);
	float far = length(p) / (reach * (0.8 + 0.2 * rays));
	float lit = floor(clamp((1.0 - far) * 1.5, 0.0, 1.0) * strength * 5.0 + 0.3) / 5.0;
	COLOR = vec4(mix(edge.rgb, pale.rgb, smoothstep(0.3, 1.0, lit)) * lit, 1.0);
}
