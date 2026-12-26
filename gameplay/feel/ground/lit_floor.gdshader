// SPDX-License-Identifier: GPL-3.0-or-later
shader_type canvas_item;
render_mode blend_premul_alpha;
// A room's baked floor as it is shown (floor_bake.gd: premultiplied, as floor_bake.gdshader draws it), with the
// spells' light on it (gameplay/feel/spell_glow.gd; the owner, 2026-12-26). The floor's own drawing is read as a
// height toward the light, so its joints, stones and tufts catch it on the side that faces it, and it runs out
// unevenly, by the ground, never on a circle. A pixel with no light on it costs one read more than none; with no
// light in the view, or `floor_lit` off (weak machines), nothing. It is under the room's dark (the light's apply
// rect multiplies it): the field's gain makes up for that.

#include "res://gameplay/feel/spell_glow.gdshaderinc"
#include "res://core/display/art_detail.gdshaderinc"
#include "res://core/display/room_shade.gdshaderinc"

uniform bool floor_lit = true;

const float STRENGTH = 1.6;
// One spell's light is under this; more is several at once.
const float CROWDED = 0.25;
const vec3 GREY = vec3(0.35, 0.5, 0.15);

// The item's own colour (its modulate), before the texture is applied.
varying vec4 item;
varying vec2 at_world;
varying flat vec4 glow_view;
// The texture's step for a world pixel right and down.
varying flat vec4 uv_step;

void vertex() {
	item = COLOR;
	at_world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	glow_view = floor_lit ? glow_view_of(CANVAS_MATRIX, SCREEN_MATRIX) : vec4(0.0);
	mat2 back = inverse(mat2(MODEL_MATRIX[0].xy, MODEL_MATRIX[1].xy));
	uv_step = vec4(back[0] * TEXTURE_PIXEL_SIZE, back[1] * TEXTURE_PIXEL_SIZE);
}

// How high the floor's drawing stands at `uv` (its brightness). A macro: a function cannot be handed TEXTURE.
#define HIGH(uv) dot(textureLod(TEXTURE, uv, 0.0).rgb, GREY)

void fragment() {
	vec4 own = texture(TEXTURE, UV);
	vec4 colour = own * item;
	// The baked texture is premultiplied already: a modulate's alpha (a fade) scales it all.
	vec3 lit = vec3(0.0);
	vec2 p = art_centre(at_world);
	vec2 cell = glow_cell(glow_view, p);
	if (glow_inside(glow_view, cell) && own.a > 0.1) {
		vec4 light = glow_light(glow_view, cell);
		float amount = max(light.r, max(light.g, light.b));
		if (amount > GLOW_LEAST) {
			vec4 way = glow_way(glow_view, cell);
			vec2 toward = way.xy / max(length(way.xy), 0.35);
			vec2 on = uv_step.xy * toward.x + uv_step.zw * toward.y;
			// The ground's height toward the light: a stone's lip on, and past it.
			float here = dot(own.rgb, GREY);
			float lip = here - HIGH(UV + on * 1.5);
			float past = here - HIGH(UV + on * 6.0);
			float over = 1.0 / (here + 0.06);
			// Only what comes back to its own tone stands up: a joint, a tuft, a pebble. A step from one tone to another
			// (a mowing stripe, a patch of earth, a window's light, a painted shadow) is there past it too, and is
			// taken off whole.
			float other = here - HIGH(UV - on * 6.0);
			float step_on = lip * past > 0.0 ? min(abs(lip), abs(past)) : 0.0;
			float edge = min(max(abs(past), abs(other)) * over * 2.0, 1.0);
			float stands = max(abs(lip) - step_on, 0.0) * over;
			// The last of a step's blurred border, and what is hardly drawn at all, is left to the grain.
			float facing = sign(lip) * max(stands - 0.05 - 0.1 * edge, 0.0) * 5.0;
			facing = facing / (1.0 + 0.8 * abs(facing)) * 1.6;
			vec4 grain = textureLod(spell_glow_noise, p / vec2(170.0, 150.0) - vec2(0.0, way.z * spell_glow_now * 0.045), 0.0);
			float ground = grain.g;
			facing += (grain.r - 0.5) * 0.1;
			// Farther over what stands up, short in what lies low; fire's edge licks.
			float runs = mix(0.72 + 0.5 * ground, 0.55 + 0.85 * grain.b, way.z * 0.7);
			float fall = max(amount - 0.07 * (1.0 - ground), 0.0) / amount * runs;
			float soft = 0.42 + 1.35 * clamp(facing, -0.25, 1.4);
			float sharp = 0.2 + 1.7 * smoothstep(0.08, 0.8, facing);
			float caught = mix(soft, sharp, light.a);
			// Half by the ground's own colour, half by how bright it is: a green light on violet stays green, not grey.
			lit = light.rgb * GLOW_UNBEND * (mix(own.rgb, vec3(here), 0.5) * STRENGTH + 0.07) * caught * fall * way.w * STRENGTH;
			// A bright floor (sand by day) has little left to be lit with: tinted, never washed out.
			lit *= 1.0 - 0.75 * smoothstep(0.3, 0.8, here);
			// Where many lights meet, what they add up to is held back: no pool of colour lies on the floor.
			lit *= 1.0 / (1.0 + 3.5 * max(amount - CROWDED, 0.0));
			lit *= own.a / (1.0 + 0.6 * max(lit.r, max(lit.g, lit.b)));
		}
	}
	// What the room's low light does not reach (gameplay/feel/shade_field.gd); the spells' light goes into it. Where the
	// floor is darker than the shade's own colour (a pit dug in bright sand) it stays as it is: no shade lightens.
	vec4 shade = room_shade_at(p, SHADE_FLOOR);
	colour.rgb = min(colour.rgb, mix(colour.rgb, shade.rgb * colour.a, shade.a));
	COLOR = vec4((colour.rgb + lit * item.rgb) * item.a, colour.a);
}
