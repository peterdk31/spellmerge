class_name Totem
extends CarrierEntity
## Totem, the planting modifier (`ModifierBase.Behaviour.TOTEM`; the owner, 2026-12-17: "make the
## decoy carrier into a modifier instead, called totem"): `totem, X` does not cast X from what casts
## it. A totem is planted a step ahead (`SpellLimits.TOTEM_AHEAD`): a body of its caster's that
## `ai` makes (Entities, kind `&"totem"`: a carved post holding a copy of its staff, `TotemLook`),
## and the totem casts X with the rest of the spell's cards from where it stands, along the way it
## aims (its controller aims it at the nearest foe), every time its staff could cast X again (`gap`:
## its wind-up and wind-down, so Faster Casting speeds it, `SpellLimits.TOTEM_LEAST_GAP` at least),
## for `SpellLimits.TOTEM_SECONDS`; then it crumbles. Its recasts are free: the cast that planted it
## paid (the totem card's own `mana_add` with it).
##
## Every card but the totem is X's, and the totem plays them: what X's carrier does with them is as
## anywhere (a nova of eight round the totem, an echo after each of its casts, a Penta ring round
## it). A carrier that moves its caster moves the totem (a dash, a leap, a teleport, a swap: the
## body casts it, and its Mover takes the move). A swing, a slam or another carrier that plays its
## staff's animation has no staff of its own there: a stand-in plays it on the totem's copy
## (`Carrier.stood_in`, `StandInView.holder`). Each shot a card adds (+2, +3) is one more totem
## (`CompiledSpell.totems`), in a fan `SpellLimits.TOTEM_FAN` apart; the Entities pool's limits
## stand (an owner's oldest one more ends). Homing makes it creep toward its target (as a homing
## rune creeps, `homing_reach`) as well as steer X. With Hold the totem is held (the owner,
## 2026-12-17: "Yes, stays until pressed"): it stands until its staff is pressed again, or until it
## breaks; what it casts is never held (`SpellGenerations._holds`, `_holds_totem`).
##
## It is no carrier a card names: the runtime makes it beside the carriers (`Spells._init`, under
## its `id`) so it is stepped, ended and cleared with them, and an entity of its kind that ends comes
## back to it (`Spells`' `entity_ended`). It counts as a live shot of its tag while it stands, as
## a totem does (`CarrierEntity`), so its build stays known; its rhythm is a row of the live
## carriers (`SpellLasting.TOTEM_ROW`) following its body, which leaves as it ends. It ends with no
## blast and no payload of its own: X's are X's, each time the totem casts it.
##
## The runtime calls it at the places marked "Totem": `_fire_spell` (a cast that plants), `_holds`,
## the live carriers' step (`SpellLasting._step_live`). Taking it out again is this file, the card
## folder, those calls, and the totem rows in Entities.

## The kind of entity it asks `ai` for, and its own name among the runtime's carriers.
const KIND: StringName = &"totem"
## The cue (`content/cues`) shown where a totem ends (its time out, broken): it crumbles away.
const END_CUE: StringName = &"dismiss"

## The tag of the spell a totem casts now (`cast`; 0 between): that spell plants no totem again.
var _casting: int = 0


func id() -> StringName:
	return KIND


## The totem of the runtime `spells` (its `Spells.carrier`), for what reads its own getters (the
## looks, `ai`, the tests).
static func of(spells: SpellRuntime) -> Totem:
	return spells.carrier(KIND) as Totem


func traits() -> int:
	return CarrierTraits.DURATION | CarrierTraits.STEERABLE | CarrierTraits.MINION | CarrierTraits.STAYS


## True when a cast of `spell` under `tag` plants totems instead of leaving: it has the card, and it
## is no totem's own cast of it (`cast`) nor an echo of one (`echoed`: the planting itself never
## echoes, so every echo of a totem's spell is of a totem's cast).
func plants(spell: CompiledSpell, tag: int, echoed: bool) -> bool:
	return not echoed and tag != _casting and spell.behaviour(ModifierBase.Behaviour.TOTEM) > 0.0


## The seconds between two casts of a totem of `spell`: its staff's pace for it, its wind-up and
## wind-down (Faster Casting halves both), never under `SpellLimits.TOTEM_LEAST_GAP`.
static func gap(spell: CompiledSpell) -> float:
	return maxf(maxf(spell.wind_up, 0.0) + maxf(spell.wind_down, 0.0), SpellLimits.TOTEM_LEAST_GAP)


## How far the totem with `tag` creeps toward a target (its homing reach); 0 when it does not home.
func homing_reach(tag: int) -> float:
	var spell: CompiledSpell = kit.spell_of(tag)
	return spell.homing_range if spell != null else 0.0


## Plants the totems of one cast of `spell` (`tag`) by `actor` from `origin` along `heading`: one,
## and one more for each shot a card added (`CompiledSpell.totems`), in a fan. Each is an entity
## (`CarrierEntity`) that stands `SpellLimits.TOTEM_SECONDS` (`held`: until its staff is pressed
## again, a hold's switch-off, `CarrierEntity.switch_off`) and casts `spell` again and again
## (`cast`). The card's cue shows where each stands. Returns how many were asked for.
func plant(spell: CompiledSpell, tag: int, actor: int, origin: Vector2, heading: Vector2, held: bool = false) -> int:
	var count: int = maxi(spell.totems, 1)
	var way: Vector2 = heading.normalized() if heading.is_finite() and not heading.is_zero_approx() else Vector2.RIGHT
	var made: int = 0
	for n in count:
		var turn: float = deg_to_rad(SpellLimits.TOTEM_FAN) * (float(n) - float(count - 1) * 0.5)
		var dir: Vector2 = DMath.rotated(way, turn) if turn != 0.0 else way
		var ahead: Vector2 = origin + dir * SpellLimits.TOTEM_AHEAD
		var at: Vector2 = ahead if kit.projectiles == null or kit.projectiles.grid().clip_to_walls(origin, ahead) == ahead else origin
		made += _spawn(spell, tag, actor, at, dir, SpellLimits.HOLD_LIFETIME if held else SpellLimits.TOTEM_SECONDS)
	return made


## Where a totem's body stands and how it aims, as it appears: the card's cue (`ModifierBase.cue`).
## Its rhythm joins the live carriers (`SpellLasting.TOTEM_ROW`), its first cast `gap` from now.
func _body_made(spell: CompiledSpell, tag: int, actor: int, body: int, at: Vector2, lifetime: float) -> void:
	var cue: StringName = spell.cue_of(ModifierBase.Behaviour.TOTEM)
	if kit.events != null and cue != &"":
		kit.set_cue_tag(tag)
		kit.events.cue_shown.emit(actor, cue, at, Vector2.UP, lifetime, spell.tint, spell.look)
		kit.set_cue_tag(0)


## It shows itself by its body's look and the card's cue (`_body_made`), not by X's card.
func _shown(_spell: CompiledSpell, _actor: int, _at: Vector2, _heading: Vector2) -> void:
	pass


## A totem's casts follow its body, so its live row is its own (`SpellLasting.TOTEM_ROW`), not the
## rows of X's triggers, which X's own casts list (`CarrierEntity._spawn`).
func _join_live(spell: CompiledSpell, tag: int, body: int, key: int, seconds: float, at: Vector2, heading: Vector2) -> void:
	if body >= 0:
		kit.live_join_totem(tag, body, key, seconds, at, heading, gap(spell))


## The totem standing on `body` (an actor id) casts `spell` (`tag`) now from `at` along `way`: the
## whole of it, its other cards with it (`SpellLaunches._fire_spell`), cast by the body as a
## payload a body fires is.
func cast(spell: CompiledSpell, tag: int, body: int, at: Vector2, way: Vector2) -> void:
	var outer: int = _casting
	_casting = tag
	kit.cast_as(SpellRuntime.body_caster(body), 0)
	kit.fire_spell(spell, SpellTag.caster_of(tag), SpellTag.staff_of(tag), SpellTag.generation_of(tag), at, way)
	kit.cast_done()
	_casting = outer


## A totem of this actor ended where it stood (its time ran out, it broke, the cap): its rhythm
## leaves and it stops counting as a live shot. No blast and no payload: those are X's, each time
## the totem casts it.
func entity_ended(actor: int, position: Vector2, tag: int, key: int = 0) -> void:
	if not SpellTag.is_spell_tag(tag) or actor != SpellTag.caster_of(tag):
		return
	var count: int = _entities.get(tag, 0)
	if count <= 0:
		return
	if count == 1:
		_entities.erase(tag)
	else:
		_entities[tag] = count - 1
	if key != 0:
		kit.live_leave_key(tag, key)
	else:
		kit.live_leave(tag, false)
	var spell: CompiledSpell = kit.spell_of(tag)
	if spell != null and kit.events != null and position.is_finite():
		kit.set_cue_tag(tag)
		kit.events.cue_shown.emit(actor, END_CUE, position, Vector2.UP, 0.0, spell.tint, spell.look)
		kit.set_cue_tag(0)
	kit.entity_ended(tag)
