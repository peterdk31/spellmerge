// SPDX-License-Identifier: GPL-3.0-or-later
// The morph every staff form shares (the owner, 2026-12-17: "For the bazooka, it should morph the
// whole staff. This is how every morph animation should work"; "Staff reshapes into it"): as a form's
// amount rises the staff's own art reshapes, its outline stretching, swelling and thinning into the
// weapon's (`StaffForms.outline`: the form's stations), then hands over to the weapon pixel by
// pixel, so at a whole form only the weapon is drawn; falling, the same back. Two stages, each ending
// where the next begins (docs/STYLE.md, "Smooth"): the reshape (0 to MORPH_SHAPED_BY, eased) and the
// hand-over (MORPH_HAND_FROM to MORPH_HAND_TO). Mirrored to the number by gameplay/player/staff_morph.gd
// (`StaffMorph`), which places what strikes by the same stages.
//
// Drawn by a staff's forms' node (staff_morph.gdshader, `StaffForms`) under the form's own node, and
// by the stand-ins' ghost batch (staff_ghost.gdshader) under the form's include. A form's include
// draws its pixels only where `staff_morph_weapon` lets them (its hand-over), and this include draws
// the reshaped staff where it does not, and the weapon's haft (`StaffForms.haft`) where it does.
//
// Before including: `shot_palette.gdshaderinc`; and to reshape the staff (`staff_morph_source`),
// `MORPH_STATION(i)`, the form's station `i` (0 to MORPH_STATIONS - 1), and `MORPH_STAFF(i)`, the
// staff's own outline's pair `i` (0 to MORPH_PROFILE_TEXELS - 1: `StaffMorph.profile`, its span across
// at two places along, lo above hi where its art has none), as the including shader holds them, which
// may read the functions' `m_row` (a form's own shader only hands its weapon over).
// A station (`StaffForms.outline`): x how far along (world units: from the tip, or from the grip
// with w 1), y its middle's offset across, z its half width; past the last one, and before the
// first, the weapon has no outline.

#ifndef STAFF_DETAIL_SET
#define STAFF_DETAIL_SET
// Art pixels a world unit (the 2x detail).
const float STAFF_DETAIL = 2.0;
#endif
const int MORPH_STATIONS = 8;
// The stages (StaffMorph's SHAPED_BY, HAND_FROM, HAND_TO).
const float MORPH_SHAPED_BY = 0.5;
const float MORPH_HAND_FROM = 0.5;
const float MORPH_HAND_TO = 0.9;
// How far a staff's butt is behind the grip (the reshape stretches it to the weapon's).
const float MORPH_STAFF_BUTT = 11.0;
// The staff's own outline's samples (StaffMorph's PROFILE_*): how many, where the first is along from
// the grip and how far apart they are (world units).
const int MORPH_PROFILE_TEXELS = 8;
const float MORPH_PROFILE_FROM = -12.0;
const float MORPH_PROFILE_STEP = 2.25;
// How far outside the outline between the two the staff's art may still be drawn while it has not
// reshaped at all (shrinking to none as it does): the parts of its art the outline misses.
const float MORPH_LOOSE = 12.0;
// The hand-over's seed (one for every form, so a form's include and the staff under it agree).
const float MORPH_SEED = 57.0;

// What the staff's sprite looks like now, for the weapon too (`StaffForms`): its tint (its modulates:
// a soul's pale wash, see-through), and 1 while it flashes white from a hit (its look's own flash).
uniform vec4 morph_weapon_tint = vec4(1.0);
uniform float morph_flash = 0.0;

// The premultiplied colour `m_colour` tinted `m_tint` (alpha its opacity) and, at `m_flash` 1, its
// opaque pixels white, as the sprite's own flash draws it. (An opaque pixel's colour clamps at 1; a
// light's, alpha 0, at 1 too.)
vec4 staff_morph_lit(vec4 m_colour, vec4 m_tint, float m_flash) {
	// Clamped as a sprite's colour is before it blends (a tint past 1 pales toward white, no further).
	vec3 rgb = m_flash > 0.5 && m_colour.a > 0.0 ? vec3(m_colour.a) : min(m_colour.rgb * m_tint.rgb, vec3(max(m_colour.a, 1.0)));
	return vec4(rgb, m_colour.a) * m_tint.a;
}

float staff_morph_shaped(float m_amount) {
	return smoothstep(0.0, MORPH_SHAPED_BY, m_amount);
}

float staff_morph_handed(float m_amount) {
	return clamp((m_amount - MORPH_HAND_FROM) / (MORPH_HAND_TO - MORPH_HAND_FROM), 0.0, 1.0);
}

// The art pixel (index from the grip, in the staff's frame) of the point `m_at` (world units).
vec2 staff_morph_pixel(vec2 m_at) {
	return floor(m_at * STAFF_DETAIL);
}

// True where the weapon has taken over the art pixel `m_px` at `m_handed` of the hand-over.
bool staff_morph_taken(vec2 m_px, float m_handed) {
	return hash_seeded(m_px.x, m_px.y, MORPH_SEED, 0.0) < m_handed;
}

// A form's colour `m_colour` (its include's, premultiplied: opaque pixels, added light) at `m_at`
// (world units from the grip) as far as it has taken over at `m_amount`: its pixels where it has
// taken over, its light as strong as it has; tinted and flashing as its staff's sprite is
// (`morph_weapon_tint`, `morph_flash`).
vec4 staff_morph_weapon(vec4 m_colour, vec2 m_at, float m_amount) {
	float handed = staff_morph_handed(m_amount);
	if (m_colour.a > 0.5) {
		return staff_morph_taken(staff_morph_pixel(m_at), handed) ? staff_morph_lit(m_colour, morph_weapon_tint, morph_flash) : vec4(0.0);
	}
	return staff_morph_lit(m_colour * handed, morph_weapon_tint, 0.0);
}

#ifdef MORPH_STATION
// Station `i`'s place along (world units from the grip) for a staff whose tip is `m_reach` out.
float staff_morph_along(vec4 m_station, float m_reach) {
	return m_station.w > 0.5 ? m_station.x : m_reach + m_station.x;
}

// The weapon's outline `m_a` along from the grip: x its middle's offset across, y its half width (0
// outside it).
vec2 staff_morph_outline(float m_a, float m_reach, int m_row) {
	vec2 found = vec2(0.0);
	vec4 last = MORPH_STATION(0);
	float last_a = staff_morph_along(last, m_reach);
	for (int i = 1; i < MORPH_STATIONS; i++) {
		vec4 next = MORPH_STATION(i);
		float next_a = staff_morph_along(next, m_reach);
		if (m_a >= last_a && m_a <= next_a && next_a > last_a) {
			float t = (m_a - last_a) / (next_a - last_a);
			found = mix(last.yz, next.yz, t);
		}
		last = next;
		last_a = next_a;
	}
	return found;
}

// The staff's own sample `k`'s span across (lo, hi), padded by an art pixel each way; z 0 where its
// art has none.
vec3 staff_morph_sample(int k, int m_row) {
	vec4 pair = MORPH_STAFF(clamp(k, 0, MORPH_PROFILE_TEXELS * 2 - 1) / 2);
	vec2 span = k % 2 == 0 ? pair.xy : pair.zw;
	float pad = 1.0 / STAFF_DETAIL;
	return span.x <= span.y ? vec3(span.x - pad, span.y + pad, 1.0) : vec3(0.0);
}

// The staff's own outline's span across (lo, hi, world units) `m_a` along from the grip, between its
// samples (one with none holds the other's); z 0 where neither has any.
vec3 staff_morph_staff_span(float m_a, int m_row) {
	float at = clamp((m_a - MORPH_PROFILE_FROM) / MORPH_PROFILE_STEP, 0.0, float(MORPH_PROFILE_TEXELS * 2 - 1));
	int k = int(floor(at));
	vec3 a = staff_morph_sample(k, m_row);
	vec3 b = staff_morph_sample(k + 1, m_row);
	a = a.z > 0.5 ? a : b;
	b = b.z > 0.5 ? b : a;
	return mix(a, b, at - float(k));
}

// Where on the staff (world units from the grip, the same frame) the reshaped art at `m_at` comes
// from, for a staff pointing `m_dir` whose tip is `m_reach` out, `m_shaped` of the way reshaped into
// its form's outline; x is 1e6 where none does. Each pixel along the staff keeps its share of the
// way from the grip to an end (the tip and the butt stretch to the weapon's ends), and across it is
// stretched from the staff's own outline there (`MORPH_STAFF`) to the weapon's (none past the
// weapon's ends: the staff's art thins to nothing there).
vec2 staff_morph_source(vec2 m_at, vec2 m_dir, float m_reach, float m_shaped, int m_row) {
	vec2 across_dir = vec2(-m_dir.y, m_dir.x);
	vec2 at = (staff_morph_pixel(m_at) + 0.5) / STAFF_DETAIL;
	float a = dot(at, m_dir);
	float c = dot(at, across_dir);
	float far_w = staff_morph_along(MORPH_STATION(MORPH_STATIONS - 1), m_reach);
	float butt_w = max(-staff_morph_along(MORPH_STATION(0), m_reach), 0.0);
	float far = mix(m_reach, far_w, m_shaped);
	float butt = mix(MORPH_STAFF_BUTT, butt_w, m_shaped);
	float a_s = 0.0;
	float a_w = 0.0;
	if (a >= 0.0) {
		a_s = a * m_reach / max(far, 0.001);
		a_w = a * far_w / max(far, 0.001);
	} else {
		a_s = a * MORPH_STAFF_BUTT / max(butt, 0.001);
		a_w = a * butt_w / max(butt, 0.001);
	}
	// Across: the staff's own span there onto the weapon's (a weapon with none there: its middle).
	vec2 outline = staff_morph_outline(a_w, m_reach, m_row);
	vec3 found = staff_morph_staff_span(a_s, m_row);
	vec2 weapon = outline.y > 0.0 ? outline.x + vec2(-outline.y, outline.y) : vec2(outline.x);
	float loose = (1.0 - m_shaped) * MORPH_LOOSE;
	if (found.z < 0.5) {
		// No outline of its own scanned here (none, or past its samples): its art as it is, kept
		// only near the weapon's as it reshapes.
		if (c < weapon.x - loose || c > weapon.y + loose) {
			return vec2(1e6);
		}
		return m_dir * a_s + across_dir * c;
	}
	vec2 span = found.xy;
	vec2 now = mix(span, weapon, m_shaped);
	float wide = max(now.y - now.x, 0.05);
	if (c < now.x - loose || c > now.y + loose) {
		return vec2(1e6);
	}
	return m_dir * a_s + across_dir * (span.x + (c - now.x) / wide * (span.y - span.x));
}

#endif

// The weapon's haft at `m_at` (world units from the grip), pointing `m_dir`, the tip `m_reach` out:
// `m_haft` (`StaffForms.haft`: x its butt from the grip, y its end from the tip, z its half width)
// a wooden shaft, outlined, lit from the top-left, bound in `m_band` at the grip. Opaque, or none.
vec4 staff_morph_haft(vec2 m_at, vec2 m_dir, float m_reach, vec4 m_haft, vec3 m_band) {
	vec2 across_dir = vec2(-m_dir.y, m_dir.x);
	vec2 p = staff_morph_pixel(m_at) + 0.5;
	float along = dot(p, m_dir);
	float across = dot(p, across_dir);
	float side = abs(across);
	float from = floor(m_haft.x * STAFF_DETAIL + 0.5);
	float to = floor((m_reach + m_haft.y) * STAFF_DETAIL + 0.5);
	float half_wide = floor(m_haft.z * STAFF_DETAIL + 0.5);
	if (half_wide < 1.0 || along < from || along > to || side > half_wide + 0.5) {
		return vec4(0.0);
	}
	bool edge = side > half_wide - 0.5 || along < from + 1.0;
	float up = dot(across_dir * sign(across + 0.001), vec2(-0.7071, -0.7071));
	vec3 wood = side < 0.75 ? OIL_BASE : (up > 0.0 ? OIL_LIGHT : OIL_SHADOW);
	// Bound at the grip, two bands round where the hand holds it.
	bool bound = abs(along) < 2.5 && mod(floor(along), 2.0) < 1.0;
	return vec4(edge ? OUTLINE : (bound ? m_band : wood), 1.0);
}
