shader_type canvas_item;
render_mode unshaded;
// A feather that holds a charge (gameplay/actor/shed_feather.gd): its copper lies in its light, and a pale band runs
// down it to the quill, again and again.
uniform vec4 pale : source_color = vec4(0.93, 1.0, 0.70, 1.0);
uniform vec4 lime : source_color = vec4(0.72, 0.95, 0.20, 1.0);
// How much charge is in it (0 to 1), and how far down the band is (0 the tip, 1 the quill).
uniform float charge = 0.0;
uniform float run = 0.0;

void fragment() {
	vec4 own = texture(TEXTURE, UV);
	float from_tip = 1.0 - UV.x;
	float band = 1.0 - smoothstep(0.0, 0.16, abs(from_tip - (run * 1.4 - 0.2)));
	band = floor(band * 4.0 + 0.4) / 4.0;
	vec3 lit = own.rgb * (1.0 + 0.45 * charge) + lime.rgb * 0.10 * charge;
	lit = mix(lit, mix(lime.rgb, pale.rgb, band), band * 0.85 * charge * step(0.12, dot(own.rgb, vec3(0.333))));
	COLOR = vec4(lit, own.a) * vec4(1.0, 1.0, 1.0, COLOR.a);
}
