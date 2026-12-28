shader_type canvas_item;
render_mode unshaded;
// The feather the Lightning Rod left standing (gameplay/actor/shed_feather.gd), its quill at the left of its art. Charged, its
// copper lies in its own light, its rim is lit all round, and a pale band runs up it from the quill, again and again. It bends.
// Burnt, it is dark.
uniform vec4 pale : source_color = vec4(0.93, 1.0, 0.70, 1.0);
uniform vec4 lime : source_color = vec4(0.72, 0.95, 0.20, 1.0);
uniform vec4 burn : source_color = vec4(0.13, 0.10, 0.13, 1.0);
// How much charge is in it (0 to 1), how far up the band is (0 the quill, 1 the tip), how far its tip is bent (shares of its
// art's height), and how far it is burnt (0 to 1).
uniform float charge = 0.0;
uniform float run = 0.0;
uniform float bend = 0.0;
uniform float burnt = 0.0;
// It is drawn on a larger sheet than its art, with room to bend and for its rim.
const float ROOM = 1.7;
// How it is modulated. (The fragment's own COLOR has the art at its unbent place in it already.)
varying vec4 tint;

void vertex() {
	tint = COLOR;
	vec2 out_by = UV - vec2(0.5);
	VERTEX += out_by * (ROOM - 1.0) / TEXTURE_PIXEL_SIZE;
	UV = out_by * ROOM + vec2(0.5);
}

// Whether `at` lies on its art.
float on_art(vec2 at) {
	return at.x >= 0.0 && at.y >= 0.0 && at.x <= 1.0 && at.y <= 1.0 ? 1.0 : 0.0;
}

// Its art at `at`, nothing beside it. (No function: Godot logs an error where TEXTURE is handed to one.)
#define ART(at) (texture(TEXTURE, clamp(at, vec2(0.0), vec2(1.0))) * on_art(at))

void fragment() {
	float up = clamp(UV.x, 0.0, 1.0);
	vec2 at = UV + vec2(0.0, bend * up * up);
	vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
	vec4 own = ART(at);
	float beside = max(max(ART(at + vec2(px.x, 0.0)).a, ART(at - vec2(px.x, 0.0)).a), max(ART(at + vec2(0.0, px.y)).a, ART(at - vec2(0.0, px.y)).a));
	float band = 1.0 - smoothstep(0.0, 0.2, abs(up - (run * 1.5 - 0.25)));
	band = floor(band * 4.0 + 0.4) / 4.0;
	vec3 lit = own.rgb * (1.0 + 0.7 * charge) + lime.rgb * 0.16 * charge;
	lit = mix(lit, mix(lime.rgb, pale.rgb, band), band * 0.8 * charge * step(0.12, dot(own.rgb, vec3(0.333))));
	lit = mix(lit, burn.rgb * (0.6 + 2.0 * dot(own.rgb, vec3(0.333))), burnt);
	float rim = step(0.5, beside) * (1.0 - step(0.5, own.a));
	vec4 edge = vec4(mix(lime.rgb, pale.rgb, 0.35 + 0.65 * band), rim * charge);
	COLOR = (own.a >= 0.5 ? vec4(lit * tint.rgb, own.a) : edge) * vec4(1.0, 1.0, 1.0, tint.a);
}
