class_name StrikeEdge
extends RefCounted
## The rules of a flying edge (`FlyingEdge`, the sigil Flying Edge; docs/CARRIERS.md, "A strike's flying edge"): which
## carriers throw one, which of its cards a strike throws, how wide it is and which cards go along. The compiler builds the
## edge by them (`StaffCompiler`, `CompiledSpell.edge`); `StrikeEdges` throws it. Nothing here keeps state.

## The cards about the whole cast: what they make more of or hold is the strike, and each strike throws its own edge.
## (The others of that kind, a Nova, a Mirror, a Penta, an Echo or a Totem, stay on the edge, where nothing reads them but
## its half hit as an echo's.) Nothing falls from the sky that leaves a hand, and nothing is left lying for a lure.
const STRIKES_OWN: Array[int] = [ModifierBase.Behaviour.HOLD, ModifierBase.Behaviour.SKYFALL, ModifierBase.Behaviour.TAUNT]
## The least half-width of an edge, in pixels: a thrust's line is as thin as its point.
const LEAST: float = 7.0


## True when a strike of `on` throws an edge: one made from the hand that stays on it (a swing, a slam, a thrust, a lash).
static func throws(on: Carrier) -> bool:
	return on.has(CarrierTraits.ATTACHED) and on.has(CarrierTraits.HIT) and on.poses_itself() and not on.has(CarrierTraits.MOVEMENT | CarrierTraits.FLIES)


## The card the strike `spell` of `carrier_card` on `on` throws by `edge`, as its strike makes it: its name and look-ups the
## strike's, its damage `edge.share` of all the strike deals one body, a shot as wide as the strike. `scale`: the body's
## own size, which the compiler puts on again with the cards'.
static func card_of(edge: FlyingEdge, on: Carrier, spell: CompiledSpell, carrier_card: CarrierCard, scale: float) -> CarrierCard:
	var turns: bool = spell.arc >= 360.0
	var made: CarrierCard = (edge.ring if turns else edge.crossed if on.burst_hits() > 1 else edge.shot).duplicate() as CarrierCard
	made.id = carrier_card.id
	made.display_name = carrier_card.display_name
	made.hit_sound = carrier_card.hit_sound
	made.base_damage = carrier_card.base_damage * float(maxi(maxi(on.burst_hits(), on.hits_per_target(spell.lifetime)), 1)) * edge.share
	if not turns:
		made.radius = maxf(half_width(on, spell), LEAST) / maxf(spell.card_scale * scale, 0.001)
	return made


## How wide the strike `spell` of `on` is, either side of its aim.
static func half_width(on: Carrier, spell: CompiledSpell) -> float:
	if spell.arc > 0.0:
		return spell.ray_length * DMath.sin(minf(deg_to_rad(spell.arc) * 0.5, PI * 0.5))
	return maxf(on.strike_round(spell).x, on.lane_radius(spell))


## How far along its aim the strike `spell` of `on` reaches with its edge, which starts where the strike ends; 0 without one.
static func reach_of(on: Carrier, spell: CompiledSpell) -> float:
	return on.reach_of(spell) + Carriers.of(spell.edge.carrier).reach_of(spell.edge) if spell.edge != null else 0.0


## `modifiers` without those that stay the strike's.
static func cards_along(modifiers: Array[ModifierBase]) -> Array[ModifierBase]:
	return modifiers.filter(func(modifier: ModifierBase) -> bool: return not STRIKES_OWN.has(modifier.behaviour))
