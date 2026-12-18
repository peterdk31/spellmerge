// SPDX-License-Identifier: GPL-3.0-or-later
// A ground crack as a branching tree (the owner, 2026-12-18: "The star impact cracks does not look
// very well when they are enlarged. Please rework it and allow it to scale well in size"), shared by
// the quake's flash (core/projectiles/shot_flash.gdshader) and the crack mark
// (gameplay/feel/mark.gdshader), so a crack looks the same however it is shown and a bigger one is a
// bigger, richer pattern, never the small one blown up.
//
// Needs `hash_seeded` (shot_palette.gdshaderinc) and ART_DETAIL. Everything is in art pixels; the
// pattern is the view's own, from the seed it is given (never the simulation's dice).
//
// **The tree.** Main cracks leave the crushed middle, one in each of `mains` equal sectors round it,
// and the reach is cut into `bands` rings. At each ring a branch splits into two children, one in
// each half of its sector, so no branch ever crosses another: the first is its heir and goes on
// most of the time (CRACK_HEIR), the other forks off now and then (CRACK_FORK); a branch with no
// child ends short of the ring, at a length its hash gives. A bigger crack has more rings (a fork
// more each time its reach about doubles, `crack_bands`) and a few more main cracks
// (`crack_mains`), so it grows forks and twigs where the small one had a line.
//
// **Its lines** are one art pixel wide, the main cracks' first stretch two, however big (docs/STYLE.md:
// crisp pixel lines); each stretch is jagged across itself at knots CRACK_KNOT apart (by `rough`), never
// at its ends, so the stretches join. A lit lip (the crack's far wall, lit from the top-left) runs an
// art pixel beside the main cracks and their first forks, on the side away from the light.
//
// No loop grows with the crack: a pixel looks at the two rings it is nearest, and in each at the
// branches of its own sector and the next one's (four at most), each walking up its few levels.

// The most rings (a fork level each after the first).
const int CRACK_BANDS = 5;
// Each main crack's sector is cut in two at each ring: the most sectors there are, all told
// (CRACK_MAINS_MOST x 2^(CRACK_BANDS - 1)), fit an int with room to spare.
const int CRACK_MAINS_MOST = 12;
// How often a branch's heir goes on, and its other child forks off.
const float CRACK_HEIR = 0.9;
const float CRACK_FORK = 0.5;
// World pixels: the jag's knots, the most it bends across, and how far past each ring the next is
// looked at too (a line's width, so a join has no gap).
const float CRACK_KNOT = 3.0;
const float CRACK_BEND = 2.0;
const float CRACK_JOIN = 1.5;
// The crushed middle: an eighth of the reach, this many world pixels at most.
const float CRACK_CRUSH = 5.0;

// A crack's seed is one of CRACK_SEED_STEPS whole steps (core/projectiles/crack_tree.gd, `seed_at`, the
// same numbers): a crack's pattern is its place's, so the quake flash and the crack mark of one impact
// draw the same lines, and the glow cools into its mark.
const int CRACK_SEED_STEPS = 1009;
const int CRACK_SEED_X = 37;
const int CRACK_SEED_Y = 101;

// The seed (0-1) of a crack at `at` (world pixels, a whole pixel), in whole numbers.
float crack_seed_at(vec2 at) {
	ivec2 whole = ivec2(floor(at + 0.5));
	int m = (whole.x * CRACK_SEED_X + whole.y * CRACK_SEED_Y) % CRACK_SEED_STEPS;
	return float(m < 0 ? m + CRACK_SEED_STEPS : m) / float(CRACK_SEED_STEPS);
}

// A pixel of a crack: `part` 1 its dark line, 2 its lit lip, 0 none; how far out it is (0-1 of the
// reach) and the level of its branch (0 a main crack).
struct CrackHit {
	int part;
	float out_of;
	float level;
};

// Rings a crack `reach` world pixels round is cut into: one more each time it about doubles, two
// (a fork each) for a plain hammer's, five for one four times Bigger.
int crack_bands(float reach) {
	return clamp(int(floor(log2(max(reach, 1.0) / 3.5) + 0.5)), 1, CRACK_BANDS);
}

// Main cracks round one `reach` world pixels round, from its kind's own `base`: one more every 32
// world pixels, at most four more.
int crack_mains(float base, float reach) {
	return clamp(int(base) + min(int(floor(reach / 32.0)), 4), 1, CRACK_MAINS_MOST);
}

// A number in [0, 1) for branch `i` of level `l`.
float crack_hash(int i, int l, float salt, float crack_seed) {
	return hash_seeded(float(i), float(l), salt, crack_seed);
}

// Whether branch `i` of level `l` stands: each of its forebears down from the main crack is its
// parent's heir (CRACK_HEIR) or its fork (CRACK_FORK), by their hashes.
bool crack_alive(int i, int l, float crack_seed) {
	bool alive = true;
	for (int k = 1; k < CRACK_BANDS; k++) {
		if (k <= l) {
			int c = i >> (l - k);
			int p = c >> 1;
			int heir = 2 * p + (crack_hash(p, k - 1, 3.0, crack_seed) < 0.5 ? 0 : 1);
			alive = alive && crack_hash(c, k, 4.0, crack_seed) < (c == heir ? CRACK_HEIR : CRACK_FORK);
		}
	}
	return alive;
}

// The way (radians) branch `i` of level `l` ends at, of `sectors` round, turned by `turn`: inside its
// own sector, a hash's way from its middle.
float crack_way(int i, int l, int sectors, float turn, float crack_seed) {
	return (float(i) + 0.5 + 0.6 * (crack_hash(i, l, 1.0, crack_seed) - 0.5)) / float(sectors) * TAU + turn;
}

// The ring `k` of `bands` (art px) of a crack `reach` round, its crushed middle `crush`: evenly out,
// each inner ring moved a little by the crack_seed.
float crack_ring(int k, int bands, float crush, float reach, float crack_seed) {
	if (k <= 0) {
		return crush * 0.5;
	}
	if (k >= bands) {
		return reach;
	}
	return crush + (reach - crush) * (float(k) + 0.3 * (hash_seeded(float(k), 9.0, 61.0, crack_seed) - 0.5)) / float(bands);
}

// The pixel `q` (art px from the middle) against branch `i` of level `l`, `sectors` round: 1 on its
// line, 2 on its lip, else 0, with its rings `r0` and `r1`. `lit` is the way the light comes from,
// turned into q's space.
int crack_branch(vec2 q, int i, int l, int sectors, int bands, float r0, float r1, float turn, float crack_seed, float rough, float reach_w, vec2 lit) {
	float a1 = crack_way(i, l, sectors, turn, crack_seed);
	float a0 = l == 0 ? a1 : crack_way(i >> 1, l - 1, sectors >> 1, turn, crack_seed);
	// A tip (the last ring, or no child stands) ends short of its ring.
	bool tip = l + 1 >= bands;
	if (!tip) {
		int heir = 2 * i + (crack_hash(i, l, 3.0, crack_seed) < 0.5 ? 0 : 1);
		bool has_child = crack_hash(heir, l + 1, 4.0, crack_seed) < CRACK_HEIR || crack_hash(4 * i + 1 - heir, l + 1, 4.0, crack_seed) < CRACK_FORK;
		tip = !has_child;
	}
	float end = tip ? r0 + (r1 - r0) * (0.35 + 0.65 * crack_hash(i, l, 2.0, crack_seed)) : r1;
	vec2 from = vec2(cos(a0), sin(a0)) * r0;
	vec2 to = vec2(cos(a1), sin(a1)) * end;
	vec2 way = to - from;
	float len = max(length(way), 0.001);
	vec2 u = way / len;
	vec2 rel = q - from;
	float along = dot(rel, u);
	float straight = dot(rel, vec2(-u.y, u.x));
	// Most pixels are far from every branch: off its straight line by more than its jag, its width and
	// its lip, it is not walked any further (its forebears, its jag).
	if (along < -0.5 || along > len + 0.5 || abs(straight) > rough * CRACK_BEND * ART_DETAIL + 2.0) {
		return 0;
	}
	if (!crack_alive(i, l, crack_seed)) {
		return 0;
	}
	// Jagged across at knots CRACK_KNOT apart, by up to CRACK_BEND (and a tenth of the stretch), none at
	// its ends.
	float knot = CRACK_KNOT * ART_DETAIL;
	float t = clamp(along, 0.0, len) / knot;
	float n = floor(t);
	float j = mix(crack_hash(int(n), l, 5.0, crack_seed + float(i) * 0.137), crack_hash(int(n) + 1, l, 5.0, crack_seed + float(i) * 0.137), t - n) - 0.5;
	float bend = 2.0 * rough * min(CRACK_BEND * ART_DETAIL, len * 0.1) * sin(3.14159265 * clamp(along / len, 0.0, 1.0));
	float across = straight - j * bend;
	// Two art pixels across the main cracks' first stretch (a crack bigger than a speck), one elsewhere.
	float half_w = l == 0 && along < len * 0.7 && reach_w >= 10.0 ? 1.0 : 0.5;
	if (abs(across) < half_w) {
		return 1;
	}
	// The lit lip: an art pixel on the side away from the light, beside the main cracks and their first forks.
	float away = dot(vec2(-u.y, u.x), lit) < 0.0 ? 1.0 : -1.0;
	if (l <= 1 && across * away >= half_w && across * away < half_w + 1.0 && along > 0.0 && along < len) {
		return 2;
	}
	return 0;
}

// The crack at `q` (art px from its middle; `reach` art px round, `base` main cracks at its least,
// `rough` how jagged, `crack_seed` 0-1), its light from `lit` (q's space, toward the light).
CrackHit crack_tree(vec2 q, float reach, float base, float rough, float crack_seed, vec2 lit) {
	CrackHit hit;
	hit.part = 0;
	hit.out_of = 0.0;
	hit.level = 0.0;
	float r = length(q);
	if (r > reach + 2.0 || reach < 1.0) {
		return hit;
	}
	hit.out_of = r / reach;
	float reach_w = reach / ART_DETAIL;
	// Its seed's whole step, so a seed worked out anywhere (a mark's row, a flash's place) is the same one.
	float s = floor(crack_seed * float(CRACK_SEED_STEPS) + 0.5) * 0.0961;
	int bands = crack_bands(reach_w);
	int mains = crack_mains(base, reach_w);
	float crush = min(reach * 0.12, CRACK_CRUSH * ART_DETAIL);
	// The crushed middle: specks, dark and lit.
	if (r < crush) {
		float h = hash_seeded(floor(q.x), floor(q.y), 7.0, s);
		hit.part = h < 0.45 ? 1 : (h < 0.6 ? 2 : 0);
		return hit;
	}
	float turn = hash_seeded(1.0, 2.0, 3.0, s) * TAU;
	float a = mod(atan(q.y, q.x) - turn, TAU) / TAU;
	// The ring it is in, and the one beside it when it is near their edge.
	int ring = 0;
	for (int k = 1; k < CRACK_BANDS; k++) {
		if (k < bands && r >= crack_ring(k, bands, crush, reach, s)) {
			ring = k;
		}
	}
	float join = CRACK_JOIN * ART_DETAIL;
	int ring_lo = ring;
	int ring_hi = ring;
	if (ring > 0 && r - crack_ring(ring, bands, crush, reach, s) < join) {
		ring_lo = ring - 1;
	}
	if (ring + 1 < bands && crack_ring(ring + 1, bands, crush, reach, s) - r < join) {
		ring_hi = ring + 1;
	}
	// A line wins over a lip; no `return` inside the loops (docs: both renderers).
	int found = 0;
	for (int l = 0; l < CRACK_BANDS; l++) {
		if (l < ring_lo || l > ring_hi || found == 1) {
			continue;
		}
		float r0 = crack_ring(l, bands, crush, reach, s);
		float r1 = crack_ring(l + 1, bands, crush, reach, s);
		int sectors = mains << l;
		// Its parent's sector and the nearer one beside it, two children each (a main crack: its own
		// and the nearer one).
		int parents = l == 0 ? mains : sectors >> 1;
		float pf = a * float(parents);
		int p0 = int(floor(pf));
		int pn = p0 + (pf - float(p0) < 0.5 ? -1 : 1);
		for (int c = 0; c < 4; c++) {
			int p = c < 2 ? p0 : pn;
			p = ((p % parents) + parents) % parents;
			if ((l == 0 && (c & 1) == 1) || found == 1) {
				continue;
			}
			int i = l == 0 ? p : 2 * p + (c & 1);
			int part = crack_branch(q, i, l, sectors, bands, r0, r1, turn, s, rough, reach_w, lit);
			if (part == 1 || (part == 2 && found == 0)) {
				found = part;
				hit.level = float(l);
			}
		}
	}
	hit.part = found;
	return hit;
}
