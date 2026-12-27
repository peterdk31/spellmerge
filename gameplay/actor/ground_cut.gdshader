shader_type canvas_item;
render_mode unshaded;
#include "res://core/display/time_drain.gdshaderinc"
#include "res://core/display/body_shade.gdshaderinc"
// A body's part coming up out of the ground (`BodyPart.buried`): only what is over the floor's line
// is drawn. Worn while it comes up, taken off as it is up.

// The floor's line, in the world.
uniform float floor_y = 0.0;

varying float at_y;

void vertex() {
	BODY_SHADE_VERTEX(0)
	at_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	COLOR.a *= step(at_y, floor_y);
	COLOR.rgb *= body_shaded_at(shade_world, shade_stands);
	COLOR.rgb = drained(COLOR.rgb);
}
