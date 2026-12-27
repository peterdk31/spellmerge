// The way each of them goes in a SoulStorm (gameplay/actor/soul_storm.gd): out along one arm of a turning spiral, slowly
// first, then right across the room; the last few only drift.
// own: x its arm (radians), y when it comes out (s), z how fast it is, w a number of its own (0 to 1).
const float TURNS = 1.35;
const float LAST_ONES = 0.84;
const float NEAR = 12.0;

float storm_far(vec4 own, float t) {
	float age = max(t - own.y, 0.0);
	return own.w > LAST_ONES ? 14.0 + own.z * 190.0 * (1.0 - exp(-age * 0.7)) : 14.0 + own.z * 105.0 * pow(age, 1.55);
}

vec2 storm_at(vec4 own, float far, float t) {
	float a = own.x + TURNS * log(far / NEAR) + 0.12 * t;
	return vec2(cos(a) * far, sin(a) * far * 0.64 - far * 0.10);
}

// How much of it is there: nothing before it comes out, nothing once it is out of the room or the storm is over;
// the last ones go out slowly.
float storm_there(vec4 own, float far, float t) {
	float here = smoothstep(0.0, 0.12, t - own.y);
	return own.w > LAST_ONES ? here * (1.0 - smoothstep(3.2, 5.4, t + own.w * 0.8)) : here * (1.0 - smoothstep(380.0, 640.0, far)) * (1.0 - smoothstep(4.5, 5.4, t));
}
