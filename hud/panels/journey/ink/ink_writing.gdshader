shader_type canvas_item;
// A name being written: what is left of the pen is there, its last stroke still wet and dark.

uniform float written = 1.0;
// From where to where it is written, across.
uniform vec2 span = vec2(-100.0, 100.0);

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	// The pen slants.
	float gone = mix(span.x - 12.0, span.y + 24.0, written) - place.x - place.y * 0.35;
	COLOR.a *= smoothstep(0.0, 5.0, gone);
	COLOR.rgb *= mix(0.55, 1.0, smoothstep(0.0, 60.0, gone));
}
