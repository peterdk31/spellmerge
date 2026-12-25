shader_type canvas_item;
// What lies on a room's floor and must stay on it (a long shade near the edge: floor_bake.gd,
// `ON_FLOOR`), as the bake copies it: drawn only where the floor's own picture is, so no shade falls
// on the void beside it. The bake's canvas is the floor, `size` bake pixels, from its corner.

uniform sampler2D ground : filter_nearest, repeat_disable;
uniform vec2 size = vec2(1.0);

varying vec2 on_ground;

void vertex() {
	on_ground = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy / size;
}

void fragment() {
	COLOR.a *= step(0.5, texture(ground, on_ground).a);
}
