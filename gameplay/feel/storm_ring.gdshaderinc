// The rings a boss crows out over a roof (`StormRings`), for what they move there (`storm_roof.gdshader`,
// `storm_rain.gdshader`): three, one behind the other.

// How strong they are (0: there are none), how far the first is (px), and where they came from.
uniform float rings = 0.0;
uniform float ring_far = 0.0;
uniform vec2 ring_at = vec2(0.0);

const float RING_APART = 54.0;

// How high the rings lift what lies at `p` (0 to 1).
float ring_lift(vec2 p) {
	float behind = ring_far - length((p - ring_at) * vec2(1.0, 1.25));
	float which = floor(behind / RING_APART);
	float wave = sin(3.14159 * fract(behind / RING_APART));
	return which >= 0.0 && which < 3.0 ? rings * wave * wave * (1.0 - 0.27 * which) : 0.0;
}
