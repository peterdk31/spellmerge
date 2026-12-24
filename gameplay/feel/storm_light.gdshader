shader_type canvas_item;
render_mode unshaded, blend_add;
#include "res://gameplay/feel/slates.gdshaderinc"
// The light a bolt throws on the floor (`StormStrike`): one quad of added light round where it struck. Every
// slate takes it by how wet it is, in hard steps, and what stands in it keeps it off the floor behind: a hard
// shadow, for as long as the light lasts, with nothing drawn for it.

uniform float strength = 0.0;
// Half the quad (world px), and how high the light hangs.
uniform float reach = 200.0;
uniform float high = 130.0;
// A slate's size (world px; x 0: a floor with no slates), and where its rows start in the world.
uniform vec2 slate = vec2(0.0);
uniform vec2 slate_from = vec2(0.0);
// The floor it may light (the world: its corner and its size; no size: all there is).
uniform vec4 inside = vec4(0.0);
uniform vec2 at = vec2(0.0);
// What stands in the light: xy its foot from where it struck, z half its width, w its height.
uniform vec4 stands[8];
uniform int standing = 0;
// Its dim steps are a cold white, its bright ones a pale yellow (Spark's light shade).
uniform vec4 edge : source_color = vec4(0.62, 0.70, 0.92, 1.0);
uniform vec4 pale : source_color = vec4(1.0, 0.953, 0.78, 1.0);

void fragment() {
	// On whole art pixels, as the floor is.
	vec2 p = (floor((UV - 0.5) * reach * 4.0) + 0.5) * 0.5;
	float far = length(p * vec2(1.0, 1.25)) / reach;
	float lit = strength * pow(max(1.0 - far, 0.0), 1.2) * 1.4;
	if (slate.x > 0.0) {
		vec4 s = slate_at(p + at - slate_from, slate);
		vec2 cell = s.xy;
		float down = s.z;
		float over = s.w;
		float foot = slate_foot(over);
		float wet = slate_dice(cell);
		float shine = smoothstep(0.2, 0.9, down + 0.5 * (slate_dice(cell + 7.0) - 0.5) * over);
		lit *= 0.32 + 1.3 * wet * wet * shine;
		// Its lip catches the light, all along it.
		lit += down > foot - 0.16 ? 0.3 * strength * max(1.0 - far, 0.0) : 0.0;
		lit *= down > foot || abs(over) > 0.93 ? 0.12 : 1.0;
		// The bolt stands on its head in the wet: broken up by the slates, wider and fainter the farther down.
		float under = p.y - 4.0;
		if (under > 0.0) {
			float wide = 5.0 + under * 0.07;
			float sway = 5.0 * (slate_dice(cell + 3.0) - 0.5) * min(under / 40.0, 1.5);
			float mirrored = (1.0 - smoothstep(wide * 0.5, wide, abs(p.x + sway))) * max(1.0 - under / (reach * 0.8), 0.0);
			lit += mirrored * strength * (0.35 + 0.8 * wet) * (down > foot ? 0.25 : 1.0);
		}
	}
	float shade = 1.0;
	vec2 on = p + at - inside.xy;
	if (inside.z > 0.0 && (on.x < 0.0 || on.y < 0.0 || on.x > inside.z || on.y > inside.w)) {
		shade = 0.0;
	}
	for (int i = 0; i < standing; i++) {
		vec2 foot = stands[i].xy;
		float away = max(length(foot), 1.0);
		vec2 way = foot / away;
		float along = dot(p - foot, way);
		float across = abs(dot(p - foot, vec2(-way.y, way.x)));
		float long = stands[i].w * (away + 12.0) / max(high - stands[i].w, 8.0) + 10.0;
		if (along > 0.0 && along < long && across < stands[i].z * (1.0 + 0.4 * along / long)) {
			shade = 0.0;
		}
	}
	lit = floor(min(lit, 1.0) * shade * 5.0 + 0.35) / 5.0;
	vec3 tint = mix(edge.rgb, pale.rgb, smoothstep(0.35, 1.0, lit));
	COLOR = vec4(tint * lit * 0.85, 1.0);
}
