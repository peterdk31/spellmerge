class_name HitProfile
extends RefCounted
## What one hit of a spell's shot does, as `Spells.hit_profile(tag)` gives it to
## `gameplay/combat`: the numbers it needs and nothing else, so combat reads no spell
## field. One object per compiled spell, shared and read-only: no hit allocates.
##
## FROZEN (core/sim/README.md, "Contract", "Made once"): set whole where it is made (the compiler, `copy` and
## `scaled`, an infusion's merge before it is kept) and never written after, so the state walk hashes
## it by what it holds, not by which object it is, and a snapshot keeps it as itself (online-ready
## N10). Before, a snapshot copied a profile a shot held (its compiled spell's own, until an
## infusion changes it) as state, so the restored shot held an equal copy and the hash, which tells
## an object met twice from two equal ones, parted (N12 found it on echo).
const FROZEN: bool = true

## Damage of one hit; may be below 1 (health is decimal: an atom's speck takes 0.3).
var damage: float = 1.0
## Knockback strength of one hit, in pixels per second.
var knockback: float = 0.0
## The farthest its push may throw what it hits, in pixels, after everything that adds to it (heavy,
## a gust, the body's mass; Combat): below 0 for no limit. A whip's pull, so a body is never thrown
## past its caster however hard it is struck (`CarrierWhip._pulling`).
var knock_reach: float = -1.0
## Factor on the damage the hit puts on the stagger meter of what it hits (`CombatStagger.hit`;
## `ModifierBase.stagger_mult`, Jolt): 1 is the damage itself. An echo or a zap of it keeps it.
var stagger: float = 1.0
## The element's id, or `&""` for plain arcane damage.
var element_id: StringName = &""
## Every element of the hit in order (staffs: several infusions on one shot); `element_id` is
## the first. Empty for plain arcane damage.
var element_ids: Array[StringName] = []
## The status a hit applies (`&""` for none), for how long, and how strongly.
var status_id: StringName = &""
var status_duration: float = 0.0
var status_strength: float = 0.0
## The statuses of the elements after the first, in order (`element_ids[1]` first): the hit
## puts each on after the one before has reacted. Parallel arrays; shorter than `element_ids`
## means the missing ones carry no status.
var later_status_ids: Array[StringName] = []
var later_status_durations: PackedFloat32Array = PackedFloat32Array()
var later_status_strengths: PackedFloat32Array = PackedFloat32Array()

# Staffs (B3, docs/milestones/M2-staffs.md, "Self-harm and hits").
## The hit kind: `&"shot"`, `&"ray"`, `&"swing"` (melee), `&"cut"` (one of a burst of small cuts) or `&"burst"` (an explosion: a slam's
## shockwave, a blast's strikes, the cards that land on a point; `StaffCompiler.blast_hit`). Combat
## sets `reaction` and `status` for the hits it makes itself.
var kind: StringName = &"shot"
## Health a hit gives whatever it hits, friend or foe, instead of damage (mend); 0 for none. A
## heal does nothing else: no damage, push or status.
var heal: int = 0
## Damage an enemy takes when this hit knocks it into a wall (heavy); 0 for none.
var slam: int = 0
## Damage a body this hit carries takes when it is pinned against a wall (Plow, boss plan OB11); 0
## for a hit that carries nothing.
var pin: int = 0
## Blocked hits of the barrier the hit gives whatever it hits, friend or foe, after its heal or
## damage (the Barrier card); 0 for none. It lasts `barrier_seconds`.
var barrier: int = 0
## How long the barrier the hit gives lasts, in seconds.
var barrier_seconds: float = 0.0
## The share of its most health a body this hit leaves with so much or less loses too (the Snip card); 0 for none.
var snips: float = 0.0
## How far, in pixels, a reaction this hit sets off also strikes its caster's other foes (the Outbreak card); 0 for none.
var outbreak: float = 0.0
## The spell's own name, for "downed by your own <name>"; empty when not known.
var source_name: String = ""
## The carrier card whose hit this is (its id), so Feel can sound it as its own
## (`CarrierCard.hit_sound`); `&""` for a hit no carrier card makes (a blast's strike, a zap's arc).
var card: StringName = &""
## What a hit that lands turns whom it hits into (the Polymorph card); null for none. The carrier's own hit
## alone does: a blast or a zap of it (`StaffCompiler.blast_hit`, `zap_hit`) turns nobody.
var turns_into: PolymorphKind = null
## And for how many seconds.
var turned_seconds: float = 0.0
## It hurts what its caster dug itself too (`StaffBase.breaks_own`).
var breaks_own: bool = false
## Its attacker does not stop as it lands (`HitStop.hit`), only the body struck: a weapon still on its way through
## several (`Carrier.runs_through`). What its hits set off with this profile (an arc, a blast) does not stop it either.
var runs_through: bool = false
## Seconds it presses the body it hits flat (`CarrierCard.crush`); 0 for none.
var crush: float = 0.0
## It hurts neither its caster nor a prop (`StaffBase.spares_own`).
var spares_own: bool = false
## Its caster's place makes it no harder (`StaffBase.own_harm`).
var own_harm: bool = false
## It cuts a prop that can be cut (`StaffBase.cuts`).
var cuts: bool = false
## A later hit of a burst on the same body (`bared`): its damage alone, so nothing of its spell's cards goes off
## with it (`SpellHits._on_hit`: no payload, siphon, pull or chain).
var bare: bool = false


## A new profile with everything this one has: every element and status, the kind, heal, slam, pin
## and barrier.
## For a hit that changes later (`merge_hit`), so the shared one is never written.
func copy() -> HitProfile:
	return scaled(1.0, 1.0)


## This hit at `share` of its strength (an echo, an arc zap): damage, heal, slam, pin and barrier
## scaled, knockback by `knock_share`, and the rest (elements, statuses, kind) all kept, so a scaled
## hit is the same hit, weaker: an echoed mend still heals, an echoed heavy hit still slams.
func scaled(share: float, knock_share: float) -> HitProfile:
	var made: HitProfile = HitProfile.new()
	made.damage = damage * share
	made.heal = heal if share == 1.0 else roundi(float(heal) * share)
	made.slam = slam if share == 1.0 else roundi(float(slam) * share)
	made.pin = pin if share == 1.0 else roundi(float(pin) * share)
	made.barrier = barrier if share == 1.0 else roundi(float(barrier) * share)
	made.barrier_seconds = barrier_seconds
	made.snips = snips
	made.outbreak = outbreak
	made.knockback = knockback * knock_share
	made.knock_reach = knock_reach
	made.stagger = stagger
	made.element_id = element_id
	made.element_ids = element_ids.duplicate()
	made.status_id = status_id
	made.status_duration = status_duration
	made.status_strength = status_strength
	made.later_status_ids = later_status_ids.duplicate()
	made.later_status_durations = later_status_durations.duplicate()
	made.later_status_strengths = later_status_strengths.duplicate()
	made.kind = kind
	made.source_name = source_name
	made.card = card
	made.turns_into = turns_into
	made.turned_seconds = turned_seconds
	made.breaks_own = breaks_own
	made.runs_through = runs_through
	made.crush = crush
	made.spares_own = spares_own
	made.own_harm = own_harm
	made.cuts = cuts
	made.bare = bare
	return made


## This hit with its damage alone (`bare`), which finishes as it does (`snips`): no push (which fills the stagger meter too), element, status, heal,
## slam, pin, barrier or turning. A heal's has nothing left.
func bared() -> HitProfile:
	var made: HitProfile = HitProfile.new()
	made.damage = damage
	made.stagger = stagger
	made.kind = kind
	made.source_name = source_name
	made.card = card
	made.breaks_own = breaks_own
	made.runs_through = runs_through
	made.spares_own = spares_own
	made.own_harm = own_harm
	made.cuts = cuts
	made.snips = snips
	made.bare = true
	return made
