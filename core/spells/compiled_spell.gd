class_name CompiledSpell
extends RefCounted
## One carrier of a staff turned into final numbers (`StaffCompiler`, docs/milestones/
## M2-staffs.md): what it fires, with the infusions, modifiers and triggers that attached to it,
## and the payload each trigger fires (`triggers`). It is read-only data for the spell runtime;
## nothing but `core/spells/` reads it (the builder gets plain values from `Spells.staff_view`).

## Made whole by the staff compiler and never changed after: the state walk hashes it once
## (core/sim/README.md).
const FROZEN: bool = true

## Not state (core/sim/README.md): `plain_hit`'s answer, worked out from the spell's own numbers the
## first time a hit asks. A compiled staff outlives a run (the compile cache), so it would carry
## from one run into the next (online-ready N3b).
const DERIVED: Array[StringName] = [&"_plain_hit"]

var carrier_card_id: StringName = &""
var element_id: StringName = &""
## Display names taken while compiling, so a description needs no second look-up.
var carrier_card_name: String = ""
var element_name: String = ""
var modifier_ids: Array[StringName] = []
## The id of its first trigger, `&""` for none (for its name; the runtime reads `triggers`).
var trigger_id: StringName:
	get:
		return triggers[0].id if not triggers.is_empty() else &""

## Damage of one hit; may be below 1 (health is decimal: an atom's speck takes 0.3).
var damage: float = 1.0
var mana_cost: float = 0.0
## Seconds its staff is busy after it leaves (`CarrierCard.wind_down` times the modifiers').
var wind_down: float = 0.5
var speed: float = 0.0
## How many times faster its cards made it (the modifiers' `speed_mult`, multiplied: 1 for none), for
## what moves with no `speed` of its own (a beam going round its caster, `Orbit.sweep_of`).
var speed_scale: float = 1.0
var lifetime: float = 1.0
## Its carrier card's own `lifetime`, before the cards on it: how many times as long it lasts is `lifetime` over this.
var card_lifetime: float = 1.0
var radius: float = 4.0
## How many times its cards grew its `radius` (the modifiers' `radius_mult`, multiplied: 1 for
## none, 1.6 with a bigger card), for a look that draws its carrier bigger as it grows.
var radius_scale: float = 1.0
## `radius_scale` by its cards alone, before its caster's spell scale (`Carrier.scale_size`): the
## factor the compiler grows the rest of its size by (`Carrier.scale_reach`).
var card_scale: float = 1.0
## How many times its reach cards stretched it, for a carrier with no reach of its own that stretches
## what its other cards reach instead (`Carrier.stretch_reach`: a thunderbolt's homing, chain and orbit
## ring); 1 for none.
var reach_scale: float = 1.0
## Shots one cast of this carrier makes, after split and the carrier card's own count.
var shots: int = 1
## The shots one swarm of it is, for a carrier whose shots come in swarms (`CarrierNumbers.SWARMS`:
## its card's own `shots`, times any split); 0 for any other.
var swarm_shots: int = 0
## Degrees the shots fan over.
var spread: float = 0.0
## The id of its carrier (`CarrierCard.carrier`: the bolt card's is `atom`).
## Setting it reads the carrier's `traits` and `look_drawer` once.
var carrier: StringName = &"":
	set(value):
		carrier = value
		traits = Carriers.of(value).traits()
		look_drawer = Carriers.of(value).look_drawer()
## Its carrier's tags (`Carrier.traits`, `CarrierTraits`), kept here so the runtime asks
## them per shot with no lookup (`has_trait`).
var traits: int = 0
## What draws its carrier's look (`Carrier.look_drawer`, LOOK_*), kept with the traits.
var look_drawer: int = Carrier.LOOK_NONE
var pierce: int = 0
## Its hammer strikes along its whole length, not under its head alone (`StaffBase.strikes_along`).
var strikes_along: bool = false
## What its hammer strikes goes back over the hand that swings it (`StaffBase.flings_over`).
var flings_over: bool = false
## Its weapon's own size and a slam's landing cues (`CarrierCard.weapon_size`, `lands_cue`, `misses_cue`).
var weapon_size: float = 1.0
## How far ahead its card strikes with no other card on it (`CarrierCard.ray_length`).
var card_length: float = 0.0
var lands_cue: StringName = &""
var misses_cue: StringName = &""
## Compiled for a foe's body (`StaffCompiler.compile`, `foe`), not a wizard's, soul's or copy's: a carrier may strike
## another way in a wizard's hands (`CarrierJavelin`).
var foe: bool = false
## Its landing is its staff's cast cue (`StaffBase.lands_itself`).
var lands_itself: bool = false
## Its swing is two blades that shut (`StaffBase.snips`).
var snips: bool = false
## The circle it goes round when it has the Orbit card (core/spells/orbit.gd): the largest of its
## Orbit cards' `behaviour_reach`; 0 without one.
var orbit_radius: float = 0.0
var ray_length: float = 0.0
## Pixels between the ways of two of its shots that fly side by side instead of in a fan
## (`Broadside.gap_of`); 0 for a spell whose shots fan.
var abreast: float = 0.0
## A pulling carrier's pull (`CarrierCard.pull_reach`, times the cards' radius scale like its radius)
## and its strength at the core (`CarrierCard.pull_strength`); 0 for one that does not pull.
var pull_reach: float = 0.0
var pull_strength: float = 0.0
## A carrier that opens small: the share of its full size it opens at and the seconds it takes to open
## fully (`CarrierCard.grow_from`, `grow_time`); 0 for one that opens full.
var grow_from: float = 0.0
## How long it is born for, still and small where it opens, before it grows (`CarrierCard.birth_time`).
var birth_time: float = 0.0
var grow_time: float = 0.0
## How violently a black hole's collapse bursts with what it consumed (`CarrierCard.collapse_bang`).
var collapse_bang: float = 0.0
## SWING: degrees its sweep hits over (`CarrierCard.arc`). `wind_up`: the seconds its cast winds up
## before it leaves, its carrier card's plus its modifiers' `wind_up_add`, times their `wind_up_mult`
## (docs/milestones/cast-timing.md).
var arc: float = 0.0
var wind_up: float = 0.0
## The wind-up its staff animation's keys are timed for: its carrier card's own, times the cards'
## `wind_up_mult`, with no `wind_up_add` (a charge's 2 s). A longer wind-up is spent before the
## animation's blow, which keeps this pace (`StaffPoses.start`).
var pose_wind_up: float = 0.0
## The carrier's staff animation (`CarrierCard.packed_pose`, shared, never written).
var staff_pose: PackedFloat32Array = PackedFloat32Array()
## What its staff turns into while that animation's `form` channel is up (`CarrierCard.staff_form`).
var staff_form: StringName = &""
## The shots the cards asked for (the same as `shots`; kept for the description).
var shots_requested: int = 1
## How many totems one cast plants when it has the Totem card (core/spells/totem.gd): one, and one
## more for each shot a card adds (+2, +3), which go to the totems instead of its shots.
var totems: int = 1

## Element: the status a hit applies (`&""` for plain arcane damage) and the shot tint.
var status_id: StringName = &""
var status_duration: float = 0.0
var status_strength: float = 0.0
var tint: Color = Color.WHITE
## The shot's look, packed by `core/projectiles`' `pack_look`: the `look_layer` of every
## infusion and modifier on it, combined (0 none).
var look: int = 0
## The shader its carrier's look is drawn by (`CarrierCard.look_shader`; null for the plain one of
## whatever draws it): for shots, a body the projectile manager numbers (`register_body`, by
## `look_drawer`'s mesh); its card's id goes with every shot (`Projectiles.set_looks`), for its looks.
var look_shader: Shader = null

## What a hit does, for `Spells.hit_profile`; set by the compiler.
var hit: HitProfile = null
## What an echo's second firing does: the whole hit at ECHO_DAMAGE (heal, slam, every status
## and the kind kept). Null without an `echo` modifier.
var echo_hit: HitProfile = null
## What the later hits of one cast on one body do, for a carrier whose cast is a burst of small hits
## (`Carrier.burst_hits`): `hit` and `echo_hit` with nothing but their damage and a share of their push
## (`HitProfile.bared`), so the cast's cards go off once a body. Null for every other.
var bare_hit: HitProfile = null
var echo_bare_hit: HitProfile = null
## What the lesser second blow of a cast does, for a carrier that has one (`Carrier.later_share`: a smash's haul): `hit` and
## `echo_hit` at that share. Null for every other.
var later_hit: HitProfile = null
var echo_later_hit: HitProfile = null
## What a `blast`'s strikes do: the carrier's hit (and its echo's), as `burst` (`StaffCompiler.blast_hit`),
## so an explosion feels like one whatever set it off. Null without a blast.
var blast_hit: HitProfile = null
var echo_blast_hit: HitProfile = null

## The radius in pixels of the tightest curve a homing carrier turns on toward a target, at any
## speed (whatever moves turns its speed / this radians a second); 0 means no homing.
var homing_curve: float = 0.0
## Degrees off its aim a homing beam or teleport still bends to a target: what that curve turns
## over SpellLimits.INSTANT_HOMING_REACH pixels, up to all the way round (0 without homing).
var homing_angle: float = 0.0
## Pixels away a homing spell looks for its target (`Carrier.homing_range`); 0 when it does
## not home, or its carrier card cannot be steered (its homing cards are then listed as wasted).
var homing_range: float = 0.0
## Times a hit jumps on to another target; 0 means no chain.
var chain_jumps: int = 0
## Factor on the staff's `spread` for this carrier's shots (its modifiers' `spread_mult`,
## multiplied); 1 means the staff's own spread.
var spread_mult: float = 1.0
## Speed over life (`ProjectileManager.set_speed_curve`): every shot's default motion, the
## SpellLimits.SHOT_SPEED_* curve, times its modifiers' `speed_start`, `speed_end` and
## `speed_ease`, each multiplied. All 1 would be a shot that keeps its speed.
var speed_start: float = SpellLimits.SHOT_SPEED_START
var speed_end: float = SpellLimits.SHOT_SPEED_END
var speed_ease: float = SpellLimits.SHOT_SPEED_EASE
## Speed over a move (a dash's, `MoveCurve`): its modifiers' `move_start`, `move_end` and
## `move_ease`, each multiplied. All 1 (the default): the move keeps its speed.
var move_start: float = 1.0
var move_end: float = 1.0
var move_ease: float = 1.0


## `triggers` and those only its flying edge fires (`edge`), in slot order, each once (a relic's is grafted on both): every payload a cast of it may let
## go. The list itself for a spell with no edge; read-only.
func all_triggers() -> Array[Trigger]:
	if edge == null:
		return triggers
	var all: Array[Trigger] = triggers.duplicate()
	for trigger: Trigger in edge.triggers:
		if triggers.any(func(own: Trigger) -> bool: return own == trigger or (own.relic != &"" and own.relic == trigger.relic and own.id == trigger.id)):
			continue
		var at: int = 0
		while at < all.size() and all[at].slot <= trigger.slot:
			at += 1
		all.insert(at, trigger)
	return all


## True when the spell's shots change speed over their life (every spell's, unless its cards
## cancel the default curve out).
func has_speed_curve() -> bool:
	return speed_start != 1.0 or speed_end != 1.0
## `zap`: the chance (0 to 1; 0 for none) that each body coming within `zap_reach` of a shot is
## zapped (rolled again `SpellLimits.ZAP_AGAIN` after it was zapped or lost), and what a zap hits with.
var zap_chance: float = 0.0
var zap_reach: float = 0.0
var zap_hit: HitProfile = null
## An echoed shot's zap: `zap_hit` at ECHO_DAMAGE. Null without both `zap` and `echo`.
var echo_zap_hit: HitProfile = null
## `fence`: how many other posts each of its shots is joined to (0 for none) within how many pixels
## (`SpellFences`), and what an arc hits with, an echoed shot's too (`StaffCompiler.fence_hit` of its zap's).
var fence_arcs: int = 0
var fence_reach: float = 0.0
var fence_hit: HitProfile = null
var echo_fence_hit: HitProfile = null

## The spell its staff compiled, for one that crossed a flower bed and goes on with its element
## (`SpellBeds.lent`); null for a spell as compiled. Same build, same tag, same cards.
var unlent: CompiledSpell = null
## Every infusion on the shot, in slot order; `element_id` is the first.
var element_ids: Array[StringName] = []
## How each different infusion on it looks, in slot order (a card twice is once): rgb its `tint`,
## alpha its `look_layer` / 255. Drawn by a carrier's look that shows every infusion (the beam's
## strands, `beam_infusions`); the first is `tint`'s.
var infusion_looks: PackedColorArray = PackedColorArray()
## The stacked `behaviour_strength` of the modifiers, indexed by `ModifierBase.Behaviour`
## (`StaffCompiler.stacked`: three shields give 3 at SHIELD, two heavy cards 16 at HEAVY).
var behaviours: PackedFloat32Array = PackedFloat32Array()
## The cue each behaviour goes off with (`ModifierBase.cue`), by `ModifierBase.Behaviour`: the
## first card of that behaviour in slot order that names one. Only the named ones are kept.
var behaviour_cues: Dictionary = {}
## Every trigger on the carrier that fires, in slot order, each with its own payload: the
## triggers before a carrier take the groups read after it in turn (owner, 2026-10-31,
## docs/milestones/M2-staffs.md, "Reading a staff"). A trigger that never fires or found nothing
## to fire is not here (it is wasted).
var triggers: Array[Trigger] = []
## The first trigger's payload, or null without a trigger (for a reader that follows one chain,
## such as `chain_length`; the runtime fires every one of `triggers`).
var payload: CompiledGroup:
	get:
		return triggers[0].payload if not triggers.is_empty() else null
## What this strike sends flying ahead once its blow is over (`FlyingEdge`, `StrikeEdges`): a spell of its own, with a node
## of its own; null for none.
var edge: CompiledSpell = null
## Index in `CompiledStaff.nodes`; the tag of this spell's shots carries it.
var node: int = -1
## The carrier's slot in the staff.
var slot: int = -1
## The slots of its own cards, in the order they were read: the infusions and modifiers attached
## to it, then its carrier. Set where the compiler
## attaches them; its triggers are in `triggers` and a group's multicasts in the group. For the
## builder's tree (docs/milestones/M2-builder-tree.md, part T3).
var card_slots: PackedInt32Array = PackedInt32Array()
## The cards a copy of the staff's last spell wrote out for it (`CopyBase`, `WrittenRow`), by id as they were
## read, its carrier last; their one slot, the copy card's, is in `card_slots`. Empty for any other spell.
var copied_cards: Array[StringName] = []
## The cards its holder's relics grafted on it (run loop RL7a, `CardGraft`: a modifier or an infusion that works here, a
## trigger that fires here) and those its staff has built in (`StaffBase.built_in`), by id, and the relic of each
## (`graft_relics`, as long; `CardGraft.BUILT_IN` for the staff's): what the builder shows on its row.
var grafts: Array[StringName] = []
var graft_relics: Array[StringName] = []
## How many times it echoes when it has the echo behaviour (each `echo_hit`, the k-th after k times its
## echo's wait): 1, and one more for each further copy of a relic grafting echo (run loop RL7a; a second
## echo card in the staff only waits longer).
var echoes: int = 1
## The behaviours that make a hit not plain (`plain_hit`), and its answer once worked out (-1 not yet).
const PLAIN_HIT_BEHAVIOURS: Array[int] = [ModifierBase.Behaviour.SIPHON, ModifierBase.Behaviour.POSSESS, ModifierBase.Behaviour.PULL, ModifierBase.Behaviour.BLAST, ModifierBase.Behaviour.PLOW, ModifierBase.Behaviour.REEL]
var _plain_hit: int = -1


## The stacked strength of `behaviour` (a `ModifierBase.Behaviour`) on this spell, 0 for none.
func behaviour(kind: int) -> float:
	return behaviours[kind] if kind >= 0 and kind < behaviours.size() else 0.0


## This spell as its staff compiled it: `unlent`, or itself.
func as_compiled() -> CompiledSpell:
	return unlent if unlent != null else self


## A new spell with everything this one has (its arrays, hits and triggers shared: a frozen spell's are
## never written), for one that goes on changed (`SpellBeds.lent`).
func copy() -> CompiledSpell:
	var made: CompiledSpell = CompiledSpell.new()
	for property: Dictionary in get_property_list():
		var name: StringName = property["name"]
		# (`trigger_id` and `payload` are read from the triggers.)
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0 and name != &"trigger_id" and name != &"payload":
			made.set(name, get(name))
	return made


## The cue `behaviour` (a `ModifierBase.Behaviour`) goes off with on this spell, `&""` for none.
func cue_of(kind: int) -> StringName:
	return behaviour_cues.get(kind, &"") as StringName


## How many ways it is cast at once (`ModifierBase.Behaviour.NOVA`): its Nova cards' count (8 a
## card, more add, with no cap: owner, 2026-10-29, cards are not limited), or 1 without one. Of a
## ring (a Pulse) that is as many rings on one another (the owner, 2026-11-30).
func nova_ways() -> int:
	var ways: float = behaviour(ModifierBase.Behaviour.NOVA)
	return maxi(roundi(ways), 1)


## True when it is cast again with its aim reversed (`mirror`); a ring (a Pulse) is cast a second
## time where it is (the owner, 2026-11-30).
func mirrors() -> bool:
	return behaviour(ModifierBase.Behaviour.MIRROR) > 0.0


## How many of it one cast lets go at once, its later echoes counted: its shots (a swarm is one), every
## way of a nova, the one a mirror casts back and every copy of a Penta.
func at_once() -> int:
	var own: int = maxi(shots, 1)
	if swarm_shots > 0:
		own = maxi(own / swarm_shots, 1)
	return own * copies()


## How many of each of its shots one cast lets go: a nova's ways, a mirror's two, its echoes, a Penta's copies.
func copies() -> int:
	return nova_ways() * (2 if mirrors() else 1) * (1 + (echoes if echo_hit != null else 0)) * maxi(roundi(behaviour(ModifierBase.Behaviour.PENTA)), 1)


## How many spells there are in this chain of payloads, this one included (following the first
## spell of each payload).
func chain_length() -> int:
	if payload == null or payload.is_empty():
		return 1
	return 1 + payload.spells[0].chain_length()


## True when its hit does nothing of its own besides its payload and chain: no siphon, possess,
## pull or blast (`Spells._on_hit_effects`). Worked out once (performance, 2026-11-02: every hit
## asks); the compiler is done with a spell before it is fired, and nothing changes it after.
func plain_hit() -> bool:
	if _plain_hit < 0:
		_plain_hit = 1
		for kind: int in PLAIN_HIT_BEHAVIOURS:
			if behaviour(kind) > 0.0:
				_plain_hit = 0
	return _plain_hit == 1


## True when one of its triggers goes off on `event` (a `TriggerBase.Event`).
func fires_on(event: int) -> bool:
	for trigger in triggers:
		if trigger.event == event:
			return true
	return false


## True when it has a trigger its carrier fires while it lives (`TriggerBase.LIVE`): it is listed
## as a live carrier (`CarrierKit.live_join`).
func fires_live() -> bool:
	for trigger in triggers:
		if TriggerBase.LIVE.has(trigger.event):
			return true
	return false


## True when its carrier answers yes to `flag` (a `CarrierTraits` flag).
func has_trait(flag: int) -> bool:
	return traits & flag != 0


## One trigger of a carrier and the group it fires.
class Trigger:
	extends RefCounted
	var id: StringName = &""
	## A `TriggerBase.Event` value.
	var event: int = TriggerBase.Event.HIT
	## Seconds between fires, for a timer: its payload's whole wind-up (the timer card's and the
	## payload's cards'; docs/milestones/cast-timing.md, T8), which the tick then fires without.
	var interval: float = 0.0
	## How near a foe must come for `on near` to fire (its payload's reach, `CastSense.reach_of`);
	## 0 for the other triggers.
	var reach: float = 0.0
	var payload: CompiledGroup = null
	## The trigger card's slot in the staff (-1: a relic's graft, `relic`).
	var slot: int = -1
	## It came along with a copied spell (`copied_cards`): `slot` is the copy card's.
	var copied: bool = false
	## The relic that grafted it (run loop RL7a; `CardGraft.BUILT_IN`: the staff has it built in), &"" for a staff's own
	## trigger.
	var relic: StringName = &""
	## It casts the spell it is on again (`CardGraft.again`), and has no payload of its own.
	var again: bool = false

	## What it fires, being a trigger of `spell`: its payload, or `spell` again, wound up as its cards say.
	func group_of(spell: CompiledSpell) -> CompiledGroup:
		if not again:
			return payload
		var whole := CompiledGroup.new()
		whole.spells.append(spell)
		whole.wind_up = spell.wind_up
		return whole


## What is wrong with this state another machine sent, before it is taken (`StateReader`; core/sim/README.md, "The state on the wire"):
## more of a thing than anybody casts, or a speed no step can follow.
static func state_problem(state: Dictionary[StringName, Variant], _now: Object) -> String:
	var found: String = StateForm.many_problem(state, [&"shots", &"shots_requested", &"swarm_shots", &"totems", &"echoes", &"chain_jumps", &"fence_arcs"])
	return found if found != "" else StateForm.far_problem(state, [&"speed", &"speed_scale", &"speed_start", &"speed_end", &"radius", &"radius_scale", &"ray_length", &"abreast", &"orbit_radius"])
