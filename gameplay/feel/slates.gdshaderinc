// The slates of a wet roof, for everything that draws them or lights them (`storm_roof.gdshader`,
// `storm_light.gdshader`): the same slates in the same places. Rows run across; every other one stands half a slate
// aside; each has a round foot, under which the next row's shows, in its shade.

float slate_dice(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// The slate at `w` (px from where the rows start): xy which it is, z how far down it (0 to 1), w how far to its
// side (-1 to 1).
vec4 slate_at(vec2 w, vec2 slate) {
	float row = floor(w.y / slate.y);
	float along = w.x / slate.x + 0.5 * mod(row, 2.0);
	return vec4(floor(along), row, fract(w.y / slate.y), 2.0 * fract(along) - 1.0);
}

// How far down its foot is, `side` to its side.
float slate_foot(float side) {
	return 0.98 - 0.34 * side * side * side * side;
}
