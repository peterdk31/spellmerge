shader_type canvas_item;
// The shadow of the wizard's hand and sleeve on his carpet (gameplay/feel/ending/wizard_hand.gd): both pictures' shapes as
// one, so nothing is darker where they overlap, softer the higher the hand is. A quad of its own, in the pictures' pixels
// from the wrist (`low` its corner). Compiles on both renderers: two varyings, no return inside a loop, no texelFetch.

uniform sampler2D hand : filter_linear, repeat_disable;
uniform sampler2D sleeve : filter_linear, repeat_disable;
uniform vec2 low = vec2(0.0);
uniform vec2 quad = vec2(1.0);
// The hand's frame's corner on its sheet, a frame's size, the sheet's, and the wrist in a frame.
uniform vec2 cell = vec2(0.0);
uniform vec2 frame = vec2(520.0, 560.0);
uniform vec2 sheet = vec2(3120.0, 1680.0);
uniform vec2 wrist = vec2(292.0, 66.0);
// The sleeve's size, and the wrist in it.
uniform vec2 long = vec2(480.0, 900.0);
uniform vec2 hem = vec2(240.0, 822.0);
uniform vec4 dark : source_color = vec4(0.03, 0.01, 0.05, 0.7);
// How far its edge runs out (pixels), and how much of it is there.
uniform float soft = 4.0;
uniform float shown = 1.0;

varying vec2 at;

void vertex() {
	at = low + UV * quad;
}

float covered(vec2 place) {
	vec2 in_hand = place + wrist;
	vec2 in_sleeve = place + hem;
	float a = textureLod(hand, (cell + clamp(in_hand, vec2(0.5), frame - 0.5)) / sheet, 0.0).a;
	a *= step(0.0, in_hand.x) * step(in_hand.x, frame.x) * step(0.0, in_hand.y) * step(in_hand.y, frame.y);
	float b = textureLod(sleeve, in_sleeve / long, 0.0).a;
	// Its cut top goes on out of the picture.
	b *= step(0.0, in_sleeve.x) * step(in_sleeve.x, long.x) * step(0.0, in_sleeve.y) * step(in_sleeve.y, long.y);
	return max(a, b);
}

void fragment() {
	float sum = covered(at) * 2.0;
	float turn = 0.0;
	for (int i = 0; i < 20; i++) {
		// A sunflower's seeds: even over the round.
		float far = sqrt((float(i) + 0.5) / 20.0);
		turn += 2.399963;
		sum += covered(at + vec2(cos(turn), sin(turn)) * far * soft);
	}
	COLOR = vec4(dark.rgb, dark.a * shown * smoothstep(0.0, 1.0, sum / 22.0));
}
