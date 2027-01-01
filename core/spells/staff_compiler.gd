class_name StaffCompiler
extends RefCounted
## Reads a staff's cards into its cycle (staffs A4; the rules are docs/milestones/M2-staffs.md,
## "Reading a staff"). `Spells.compile_staff` is the one caller; it hands in a lookup from card
## id to card, so this script needs no registry.
##
## In short: a cast reads one group from the cursor. Modifiers and infusions wait for the next
## carrier; a multicast card makes the group want more carriers (or fire again); a trigger waits
## for the next carrier, whose payload is the group read right after it (with more triggers, each
## takes the next group in turn). Reading wraps past the
## last slot, and a card already read in this cast ends the group. Cards left with no carrier
## after them are wasted: the Pulse card is a ring out from where it is cast (props W9a; it
## replaced the fallback carriers this compiler once picked for them). Nothing is refused: a card that
## does nothing is listed as wasted (`wasted`); the builder shows it.
##
## **Copy cards** (`CopyBase`, docs/milestones/copy-cards.md) are written out first (`WrittenRow`): what is read
## is the row with each replaced by the cards it stands for, so the reading below knows of none. `_cards` and
## `_row` are that written row; a place in it is told by its slot (`_slot_of`).
##
## **A relic's cards** (run loop RL7a, `RelicBase`): the holder's relics are handed in with the cards.
## Each `CardChange` changes the numbers of the cards it names, after a card's own and its level
## (`_card_at`). Each `CardGraft` adds its card to every carrier it fits, as if it stood in the staff,
## free of mana: a modifier joins the carrier's own and is kept or wasted by the same rules
## (`_modifiers_on`), a trigger rides on it when it would fire there (`_trigger_fires`) with its payload
## read as a staff's cards are (`_read_graft`). A grafted card has no slot: what it did is on its spell
## (`CompiledSpell.grafts`), and a card it wastes is simply not there. Each copy of a relic stacks (the owner,
## 2026-12-03): a modifier's graft is one more card a copy (an echo's copies each echo once more,
## `CompiledSpell.echoes`), a card change applies once a copy, and a trigger's graft goes one generation
## deeper a copy, up to SpellLimits.GRAFT_COPIES (`_grafts_on`, `_graft_depth`). Nothing else grafts onto
## what a graft added. A graft's infusion joins the carrier's own as a modifier does (`_elements_on`).
##
## **A staff's built-in cards** (`StaffBase.built_in`) are read by the very same rules, before the relics', with
## `CardGraft.BUILT_IN` for their relic.


const SNIP_SHADER: Shader = preload("res://core/projectiles/shot_snip.gdshader")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
## How the description says when a trigger fires, by `TriggerBase.Event`.
const WHEN: Array[String] = ["on hit", "when it ends", "every %s s", "when its shield blocks", "on a kill", "at once", "on a wall", "when you are hurt", "on a reaction", "when you cast the staff again", "when an enemy comes near", "when you cast any staff"]

## Test only (tests/core/test_card_rules.gd): true keeps every card the waste table would drop on
## its carrier (a behaviour, numbers, an infusion, a trigger that "never fires"), so the runtime
## alone decides what it does and the test can see whether a W cell really changes nothing.
static var keep_wasted: bool = false

## Test only (tests/core/test_card_rules.gd and test_content_determinism.gd, run with CARD_LEVEL=2 or 3:
## tests/support/card_level.gd): above 0, every card is read at this level whatever its slot's, so the
## tests that play every card play them at each level (run loop RL6a).
static var test_level: int = 0

## Not state: services, caches and scratch, set up again (core/sim/README.md).
const DERIVED: Array[StringName] = [&"_lookup", &"keep_wasted", &"test_level"]

## A graft's card, its relic and what it grafts (`_grafts`).
class Graft:
	extends RefCounted
	var how: CardGraft = null
	var relic: StringName = &""
	var card: SpellComponent = null
	## The copies of its relic held (each copy of a relic stacks: the owner, 2026-12-03), at most
	## SpellLimits.GRAFT_COPIES.
	var count: int = 1
	## It is the staff's own (built in, or a sigil's on it), no relic's: on every spell it makes, whatever made that.
	var of_staff: bool = false

## id -> SpellComponent (or null for an unknown id).
var _lookup: Callable

# Per compile.
var _out: CompiledStaff = null
var _cards: Array[SpellComponent] = []
## The row `_cards` was made from: each one's slot, level and id (not in a graft's payload: `_graft_depth`).
var _row: WrittenRow = null
## The cards' levels by slot (run loop RL6a; empty: every card at the first level).
var _levels: PackedInt32Array = PackedInt32Array()
var _count: int = 0
# Per cast.
var _cast: CompiledCast = null
var _used: PackedByteArray = PackedByteArray()
## The places of `_cards` the cast read, in order.
var _read: PackedInt32Array = PackedInt32Array()
var _pos: int = 0
## True once a reading tried to go past the last slot: the staff's cycle ends with this cast.
var _reached_end: bool = false
## True while a payload's group is read: its carriers and multicast cards add no wind-down.
var _in_payload: bool = false
## Slots that did something in some cast, so they are not listed as wasted for the staff.
var _useful: Dictionary = {}
## The casting body's spell scale (boss plan OB7: `Stats.spell_scale`), × every spell's size.
var _spell_scale: float = 1.0
## The staff's damage factor (`StaffBase.damage_mult`; 1 for no staff), × every spell's damage.
var _damage_mult: float = 1.0
## Its shots are drawn as clods (`StaffBase.throws_clods`).
var _throws_clods: bool = false
## Its shots are drawn as orbs (`StaffBase.throws_orbs`).
var _throws_orbs: bool = false
## Its orbs are drawn as leaves (`StaffBase.throws_leaves`).
var _throws_leaves: bool = false
## Its orbs are drawn as fish (`StaffBase.throws_fish`: 0 none, 1 silver, 2 coral).
var _throws_fish: int = 0
## Its hits hurt what its holder dug (`StaffBase.breaks_own`).
var _breaks_own: bool = false
## They hurt neither it nor the props (`StaffBase.spares_own`).
var _spares_own: bool = false
## Their caster's place makes them no harder (`StaffBase.own_harm`).
var _own_harm: bool = false
## Its hits cut what can be cut (`StaffBase.cuts`).
var _cuts: bool = false
## It is compiled for a foe's body (`compile`).
var _foe: bool = false
## Its hammers strike along their length (`StaffBase.strikes_along`).
var _strikes_along: bool = false
## What they strike goes back over its hand (`StaffBase.flings_over`).
var _flings_over: bool = false
## Its hammers' landing is its cast cue (`StaffBase.lands_itself`).
var _lands_itself: bool = false
## Its swings are two blades that shut (`StaffBase.snips`).
var _snips: bool = false
## The holder's relics' grafts (`Graft`, in the relics' order) and card changes (run loop RL7a).
var _grafts: Array[Graft] = []
## What the staff's strikes send flying (its sigils', `StaffShaping.edge`), null for nothing.
var _edge: FlyingEdge = null
var _changes: Array[CardChange] = []
## How many grafts' payloads deep the reading is (0: the staff's own cards). Inside one the cards have no
## slots, and only a trigger's graft of more copies than that depth grafts again (`_grafts_on`).
var _graft_depth: int = 0


func _init(lookup: Callable) -> void:
	_lookup = lookup


## The cycle of `cards` (ids by slot, `&""` for empty) in `staff`, for a body of `spell_scale`
## (its stats': every spell's size times it, `Carrier.scale_size`; 1 as the cards say). Cards past
## `staff.slots` (or `slots`, when 0 or more: an elite's staff has one more) are ignored; an unknown id
## is wasted. `levels`: the cards' levels by slot (run loop RL6a, `CardLevels`: each card read at its
## level, its numbers scaled; empty, or a slot past it, the first level). `relics`: its holder's relics
## (run loop RL7a: their grafts and card changes; see the class doc). `foe`: its body is not on the wizards' side, so
## its weapons have no `CarrierCard.wizard_reach`, `wizard_stagger` or `wizard_move`. `shaping`: what the sigils on the
## staff make of its spells (null: nothing).
func compile(cards: Array[StringName], staff: StaffBase, spell_scale: float = 1.0, slots: int = -1, levels: PackedInt32Array = PackedInt32Array(), relics: Array[RelicBase] = [], foe: bool = false, shaping: StaffShaping = null) -> CompiledStaff:
	_spell_scale = spell_scale if spell_scale > 0.0 else 1.0
	_foe = foe
	var slots_held: int = slots if slots >= 0 else (staff.slots if staff != null else cards.size())
	_edge = shaping.edge() if shaping != null else null
	_damage_mult = (staff.damage_mult if staff != null else 1.0) * (shaping.damage(cards, slots_held) if shaping != null else 1.0)
	_breaks_own = staff != null and staff.breaks_own
	_spares_own = staff != null and staff.spares_own
	_own_harm = staff != null and staff.own_harm
	_cuts = staff != null and staff.cuts
	_strikes_along = staff != null and staff.strikes_along
	_flings_over = staff != null and staff.flings_over
	_lands_itself = staff != null and staff.lands_itself
	_snips = staff != null and staff.snips
	_throws_clods = staff != null and staff.throws_clods
	_throws_orbs = staff != null and staff.throws_orbs
	_throws_leaves = _throws_orbs and staff.throws_leaves
	_throws_fish = staff.throws_fish if _throws_orbs else 0
	_out = CompiledStaff.new()
	_out.staff = staff
	_out.cards = cards.duplicate()
	_take_relics(relics)
	_take_staff_s(staff, shaping)
	_levels = levels
	_out.levels = PackedInt32Array()
	for slot in cards.size():
		_out.levels.append(_level_of(slot) if cards[slot] != &"" else CardLevels.FIRST)
	var held: int = mini(cards.size(), slots_held)
	_cards.clear()
	_useful.clear()
	var unknown: Dictionary = {}
	var row: Array[SpellComponent] = []
	var row_levels := PackedInt32Array()
	for slot in held:
		var card: SpellComponent = null
		if cards[slot] != &"":
			card = _lookup.call(cards[slot]) as SpellComponent
			if card == null:
				unknown[slot] = true
		row.append(card)
		row_levels.append(_level_of(slot))
	_row = WrittenRow.of(row, row_levels)
	_out.copies = _row.copies
	_out.copies_topped = _row.topped
	unknown.merge(_row.empty_copies)
	_count = _row.cards.size()
	for at in _count:
		var card: SpellComponent = _row.cards[at]
		if card is CarrierCard:
			# As its holder casts it; a staff that snips makes its own blow of the card's swing.
			card = (card as CarrierCard).in_hands(_foe or _snips)
		# Its numbers at its level (run loop RL6a), then as its holder's relics change them (RL7a):
		# the card itself when neither does.
		_cards.append(_changed(CardLevels.leveled(card, _row.levels[at])) if card != null else null)
	var cursor: int = 0
	while _has_card_from(cursor) and _out.casts.size() < _count + 1:
		var cast: CompiledCast = _read_cast(cursor, staff)
		_out.casts.append(cast)
		if cast.ends_cycle:
			break
		cursor = _pos
	for cast in _out.casts:
		for slot: int in cast.wasted:
			if not _useful.has(slot):
				_out.wasted[slot] = true
	_out.wasted.merge(unknown)
	return _out


## The grafts and card changes of `relics` (in their order), each graft's card looked up (an unknown one
## is left out) and changed as a staff's card is; the relic ids into the compiled staff.
func _take_relics(relics: Array[RelicBase]) -> void:
	_grafts.clear()
	_changes.clear()
	_graft_depth = 0
	for relic: RelicBase in relics:
		if relic == null:
			continue
		_out.relics.append(relic.id)
		for change: CardChange in relic.card_changes:
			if change != null:
				_changes.append(change)
	for relic: RelicBase in relics:
		if relic == null:
			continue
		for how: CardGraft in relic.grafts:
			# Another copy of a relic already read: its graft counts one more copy.
			var known: Graft = _graft_of(how)
			if known != null:
				known.count = mini(known.count + 1, SpellLimits.GRAFT_COPIES)
				continue
			var graft: Graft = _graft_made(how, relic.id)
			if graft != null:
				_grafts.append(graft)


## The cards `staff` has built in, then those its sigils add (`shaping`), before its holder's relics' grafts (which are
## read: `_take_relics`).
func _take_staff_s(staff: StaffBase, shaping: StaffShaping) -> void:
	var own: Array[Graft] = []
	if staff != null:
		for how: CardGraft in staff.built_in:
			own.append(_graft_made(how, CardGraft.BUILT_IN))
	if shaping != null:
		for sigil: SigilBase in shaping.sigils:
			for how: CardGraft in sigil.grafts:
				own.append(_graft_made(how, sigil.id))
	own = own.filter(func(graft: Graft) -> bool: return graft != null)
	for graft: Graft in own:
		graft.of_staff = true
	_grafts = own + _grafts


## The graft `how` of the relic `relic`, its card looked up and changed as a staff's card is; null for one that adds
## nothing.
func _graft_made(how: CardGraft, relic: StringName) -> Graft:
	var card: SpellComponent = _changed(_lookup.call(how.card) as SpellComponent) if how != null else null
	if not (card is ModifierBase or card is ElementBase or (card is TriggerBase and how.has_payload())):
		return null
	var graft := Graft.new()
	graft.how = how
	graft.relic = relic
	# Its own copy: a staff's card of the same id stays apart from it (it pays its mana, it is
	# no graft), as two relics' grafts of one card do.
	graft.card = card.duplicate() as SpellComponent
	return graft


## The graft read of `how` (another copy of its relic), null for none yet.
func _graft_of(how: CardGraft) -> Graft:
	for graft: Graft in _grafts:
		if graft.how == how:
			return graft
	return null


## `card` as the holder's relics change it (`CardChange`, in order): itself when none names it, else a
## copy with the numbers changed.
func _changed(card: SpellComponent) -> SpellComponent:
	var made: SpellComponent = card
	for change: CardChange in _changes:
		if change.applies_to(made):
			if made == card:
				made = card.duplicate() as SpellComponent
			change.apply(made)
	return made


## The level the card in slot `slot` is read at: its slot's (`_levels`), or `test_level` when set.
func _level_of(slot: int) -> int:
	return CardLevels.clamp_level(test_level) if test_level > 0 else CardLevels.level_at(_levels, slot)


func _read_cast(start: int, staff: StaffBase) -> CompiledCast:
	_cast = CompiledCast.new()
	_used = PackedByteArray()
	_used.resize(_count)
	_read = PackedInt32Array()
	_pos = start
	_reached_end = false
	_in_payload = false
	_cast.group = _read_group(staff.draw if staff != null else 1, false)
	_cast.chain = ChainPrice.count(_cast.group)
	_cast.chain_mana = ChainPrice.mana_for(_cast.chain)
	_cast.mana += _cast.chain_mana
	_cast.ends_cycle = _reached_end or not _has_card_from(_pos)
	# A carrier's wind-down may be below 0 (`ModifierBase.wind_down_add`); the floor is the cast's
	# (docs/milestones/staff-language.md, L1).
	_cast.wind_down = maxf(_cast.wind_down, 0.0)
	_cast.wind_up = _cast.group.wind_up + (staff.wind_up if staff != null else 0.0)
	_cast.delay = _cast.wind_down
	if _cast.ends_cycle and staff != null:
		_cast.delay += staff.cooldown
	_cast.description = "%s. %s mana, %s%s s%s." % [_group_text(_cast.group), _number(_cast.mana), ("%s s wind-up, " % _number(_cast.wind_up)) if _cast.wind_up > 0.0 else "", _number(_cast.wind_down), (", then %s s cooldown" % _number(staff.cooldown)) if _cast.ends_cycle and staff != null and staff.cooldown > 0.0 else ""]
	_cast.sense = CastSense.of(_cast)
	_cast.list_cards()
	# As it was read, its copies written out: the row that makes the same spell on any staff.
	for at: int in _read:
		_cast.cards.append(_row.cards[at].id)
		_cast.card_levels.append(_row.levels[at])
	return _cast


## Reads one group that wants `want` carriers. `payload` is true for a trigger's (or a payload
## carrier's) group, which adds no wind-down to its staff.
func _read_group(want: int, payload: bool, wind_up: float = 0.0) -> CompiledGroup:
	var outer_payload: bool = _in_payload
	_in_payload = payload
	var group := CompiledGroup.new()
	var mana_before: float = _cast.mana
	# A trigger's own wind-up starts its payload's (`wind_up`); no card changes it (a staff or a
	# relic may, later: docs/milestones/cast-timing.md, T9).
	group.wind_up = maxf(wind_up, 0.0)
	var elements: Array[ElementBase] = []
	var modifiers: Array[ModifierBase] = []
	var kept: PackedInt32Array = PackedInt32Array()
	# The triggers kept for the next carrier, in slot order; each takes its own payload.
	var triggers: Array[TriggerBase] = []
	var trigger_slots: PackedInt32Array = PackedInt32Array()
	# The multicast cards read, in slot order; whether each did anything is known at the end.
	var multicasts: PackedInt32Array = PackedInt32Array()
	# The carriers the group asked for before any multicast, and the ones it found.
	var asked: int = want
	var found: int = 0
	while want > 0:
		var slot: int = _next_slot()
		if slot < 0:
			break
		var card: SpellComponent = _cards[slot]
		if card is ElementBase:
			elements.append(card as ElementBase)
			kept.append(slot)
		elif card is ModifierBase:
			modifiers.append(card as ModifierBase)
			kept.append(slot)
		elif card is MulticastBase:
			multicasts.append(slot)
			want += (card as MulticastBase).extra_draws
		elif card is TriggerBase:
			triggers.append(card as TriggerBase)
			trigger_slots.append(slot)
		elif card is CarrierCard:
			var carrier_card := card as CarrierCard
			var on: Carrier = Carriers.of(carrier_card.carrier)
			# The staff's built-in modifiers and infusions on it and its holder's relics' (run loop RL7a), after the
			# cards' own, kept or wasted by the same rules.
			var grafts: Array[Graft] = _grafts_on(on, payload, false)
			var with_grafts: Array[ModifierBase] = modifiers
			var infusions: Array[ElementBase] = elements
			if not grafts.is_empty():
				with_grafts = modifiers.duplicate()
				infusions = elements.duplicate()
				for graft: Graft in grafts:
					# Each copy of its relic is one more card, as two in the staff stack; but an echo's
					# copies each echo once more (`CompiledSpell.echoes`), where a second echo card only
					# waits longer.
					for copy in graft.count if not _echoes(graft) else 1:
						if graft.card is ElementBase:
							infusions.append(graft.card as ElementBase)
						else:
							with_grafts.append(graft.card as ModifierBase)
			on = on.with_cards(with_grafts, _foe)
			# An infusion that counts there (a blast's carries one too): what a spill needs.
			var infused: bool = not _elements_on(on, infusions, with_grafts).is_empty()
			var kept_modifiers: Array[ModifierBase] = _modifiers_on(on, with_grafts, payload, carrier_card.wind_up, infused, on.numbers_of(carrier_card), carrier_card.shots)
			var kept_elements: Array[ElementBase] = _elements_on(on, infusions, kept_modifiers)
			var spell: CompiledSpell = _build(carrier_card, on, kept_elements, kept_modifiers, grafts)
			spell.slot = _slot_of(slot)
			_use(slot)
			var thrown: Thrown = _throw_edge(spell, on, carrier_card, with_grafts, infusions, grafts, payload)
			_land(spell, kept, _with(kept_modifiers, thrown.modifiers), _with_elements(kept_elements, thrown.elements), slot)
			_tell(spell, slot)
			for graft: Graft in grafts:
				if kept_elements.has(graft.card as ElementBase) if graft.card is ElementBase else kept_modifiers.has(graft.card as ModifierBase):
					for copy in graft.count:
						spell.grafts.append(graft.card.id)
						spell.graft_relics.append(graft.relic)
					if _echoes(graft):
						spell.echoes += graft.count - 1
			for t in triggers.size():
				_read_trigger(spell, slot, triggers[t], trigger_slots[t], kept_elements, kept_modifiers, thrown)
			for graft: Graft in _grafts_on(on, payload, true):
				_read_graft(spell, graft, carrier_card, kept_elements, kept_modifiers)
			if spell.edge != null:
				for graft: Graft in _grafts_on(Carriers.of(spell.edge.carrier), payload, true):
					_read_graft(spell.edge, graft, thrown.card, thrown.elements, thrown.modifiers)
			group.spells.append(spell)
			group.wind_up += spell.wind_up
			# Its share of the wind-up's looks, in staff order (`CompiledGroup.wind_look_cards`).
			group.wind_look_cards.append(spell.carrier_card_id if carrier_card.wind_look != &"" else &"")
			group.wind_look_seconds.append(spell.wind_up)
			elements = []
			modifiers = []
			kept = PackedInt32Array()
			triggers = []
			trigger_slots = PackedInt32Array()
			want -= 1
			found += 1
	# Cards with no carrier after them are wasted: triggers, modifiers and infusions alike (the Pulse
	# card is a ring out from where it is cast).
	for at: int in trigger_slots:
		_waste(at)
	for at: int in kept:
		_waste(at)
	_take_multicasts(group, multicasts, maxi(found - asked, 0), _cast.mana - mana_before)
	_in_payload = outer_payload
	return group


## The multicast cards of `group` (`slots`, in slot order) after it was read: `extra` carriers came
## beyond what the group asked for. Those carriers go to the cards in slot order, each up to its `extra_draws`. A card works when it got one of them, or for what else it does: a
## burst repeats a group that fires anything. Any other is
## wasted (owner, 2026-11-06: one that adds no carrier at all; one that adds fewer than it asks for
## still works) and costs nothing. A card that works joins the group: its cost (`MulticastBase.mana_for`:
## `group_mana` is what the group costs without these cards), its mode.
func _take_multicasts(group: CompiledGroup, slots: PackedInt32Array, extra: int, group_mana: float) -> void:
	for slot: int in slots:
		var multicast := _cards[slot] as MulticastBase
		var got: int = mini(multicast.extra_draws, extra)
		extra -= got
		var works: bool = got > 0
		match multicast.mode:
			MulticastBase.Mode.BURST:
				works = works or (multicast.repeats > 1 and not group.is_empty())
		if not works and not keep_wasted:
			_waste(slot)
			continue
		group.multicast_ids.append(multicast.id)
		if _graft_depth == 0:
			group.multicast_slots.append(_slot_of(slot))
		_use(slot)
		var price: float = multicast.mana_for(group_mana)
		_cast.mana += price
		if multicast.mana_share > 0.0:
			# A second Burst fires the first one's firings again, so it pays for them too.
			group_mana += price
		if not _in_payload:
			_cast.wind_down += multicast.wind_down
		match multicast.mode:
			MulticastBase.Mode.BURST:
				group.repeats *= maxi(multicast.repeats, 1)
				group.repeat_interval = maxf(group.repeat_interval, multicast.repeat_interval)


## Reads the payload of `trigger` (at `trigger_slot`) on the carrier `spell` (`carrier_card`, at `carrier_place`): the group
## read next. A trigger whose event never happens on this carrier still reads its payload, so the
## cards after it are read in the same order whether it fires or not; the payload is then wasted
## with it (rules R2b). One with nothing to fire is wasted too. Every trigger of a carrier is read
## the same way, in slot order, so each takes the next group (owner, 2026-10-31).
func _read_trigger(spell: CompiledSpell, carrier_place: int, trigger: TriggerBase, trigger_slot: int, elements: Array[ElementBase], modifiers: Array[ModifierBase], thrown: Thrown) -> void:
	var on_strike: bool = keep_wasted or _trigger_fires(trigger, Carriers.of(spell.carrier), elements, modifiers)
	# (`on cast` is the strike's: one cast sets it off once.)
	var on_edge: bool = spell.edge != null and trigger.event != TriggerBase.Event.CAST and _trigger_fires(trigger, Carriers.of(spell.edge.carrier), thrown.elements, thrown.modifiers)
	var never: bool = not on_strike and not on_edge
	var first: int = _read.size()
	var mana: float = _cast.mana
	var wind_down: float = _cast.wind_down
	var useful: Dictionary = _useful.duplicate() if never else {}
	var held: CompiledGroup = _read_group(1, true, trigger.wind_up)
	if held.is_empty():
		_waste(trigger_slot)
	elif never:
		_waste(trigger_slot)
		_cast.mana = mana
		_cast.wind_down = wind_down
		for at: int in _read.slice(first):
			if _along(at):
				continue
			var told: int = _slot_of(at)
			_cast.targets.erase(told)
			if not useful.has(told):
				_useful.erase(told)
			_waste(at)
	else:
		# A trigger's level lowers the mana of what it fires (run loop RL6a, its rules: `CardLevels`); at
		# the first level the mana is left exactly as read.
		var trigger_level: int = _row.levels[trigger_slot] if _graft_depth == 0 else CardLevels.FIRST
		if trigger_level > CardLevels.FIRST:
			_cast.mana = mana + CardLevels.payload_mana(trigger, _cast.mana - mana, trigger_level)
		_attach(trigger_slot, carrier_place)
		var fires := CompiledSpell.Trigger.new()
		fires.id = trigger.id
		fires.event = trigger.event
		# A timer's tick is its payload's whole wind-up (cast timing T8); `on near` waits as long
		# before it fires again, and fires when a foe is within its payload's reach.
		var paced: bool = trigger.event == TriggerBase.Event.TIMER or trigger.event == TriggerBase.Event.NEAR
		fires.interval = held.wind_up if paced else 0.0
		if trigger.event == TriggerBase.Event.NEAR:
			fires.reach = CastSense.reach_of(held)
		fires.payload = held
		fires.slot = _slot_of(trigger_slot)
		fires.copied = _along(trigger_slot)
		if on_strike:
			spell.triggers.append(fires)
		if on_edge:
			spell.edge.triggers.append(fires)


## The holder's grafts that go on the carrier `on`, in a payload (`payload`) or not: its triggers' when
## `triggers`, else its modifiers' and infusions'. Inside a graft's payload, only the triggers' of more copies than its
## depth, and the staff's own (`Graft.of_staff`), which is on every spell it makes (but a trigger with a payload of its own:
## that would fire itself without end).
func _grafts_on(on: Carrier, payload: bool, triggers: bool) -> Array[Graft]:
	var out: Array[Graft] = []
	for graft: Graft in _grafts:
		# Inside a graft's payload only a trigger's graft of more copies than that depth grafts again: each
		# copy of its relic is one more generation (a split shot splits again), bounded by its copies.
		var always: bool = graft.of_staff and (not triggers or graft.how.again)
		if _graft_depth > 0 and not always and (not triggers or graft.count <= _graft_depth):
			continue
		if (graft.card is TriggerBase) == triggers and graft.how.fits(on.traits(), on.id(), payload):
			out.append(graft)
	return out


## True when `graft` adds an echo (its copies each echo once more).
static func _echoes(graft: Graft) -> bool:
	return graft.card is ModifierBase and (graft.card as ModifierBase).behaviour == ModifierBase.Behaviour.ECHO


## Reads the trigger of `graft` on the carrier `spell` (from `carrier_card`, with these kept infusions
## and modifiers), as `_read_trigger` reads a staff's: nothing when it would never fire there (wasted, as
## its card is: `_trigger_fires`), else its payload, the graft's cards then the copy of the carrier
## (`CardGraft.copy_shots`, `copy_size`), read as a staff's cards are and free of mana.
func _read_graft(spell: CompiledSpell, graft: Graft, carrier_card: CarrierCard, elements: Array[ElementBase], modifiers: Array[ModifierBase]) -> void:
	var trigger := graft.card as TriggerBase
	if not keep_wasted and not _trigger_fires(trigger, Carriers.of(spell.carrier), elements, modifiers):
		return
	if graft.how.again:
		_put_trigger(spell, graft, null)
		return
	var cards: Array[SpellComponent] = []
	for id: StringName in graft.how.payload:
		var card: SpellComponent = _changed(_lookup.call(id) as SpellComponent)
		if card != null:
			cards.append(card)
	if graft.how.copy_shots > 0:
		var copy := carrier_card.duplicate() as CarrierCard
		copy.base_damage *= graft.how.copy_size
		copy.radius *= graft.how.copy_size
		copy.shots = graft.how.copy_shots
		cards.append(copy)
	var held: CompiledGroup = _read_cards(cards, trigger.wind_up)
	if not held.is_empty():
		_put_trigger(spell, graft, held)


## Puts the trigger of `graft` on `spell`, firing `held`, or the spell again when it is null (`CardGraft.again`).
func _put_trigger(spell: CompiledSpell, graft: Graft, held: CompiledGroup) -> void:
	var trigger := graft.card as TriggerBase
	var fires := CompiledSpell.Trigger.new()
	fires.id = trigger.id
	fires.event = trigger.event
	fires.again = held == null
	if held != null:
		var paced: bool = trigger.event == TriggerBase.Event.TIMER or trigger.event == TriggerBase.Event.NEAR
		fires.interval = held.wind_up if paced else 0.0
		if trigger.event == TriggerBase.Event.NEAR:
			fires.reach = CastSense.reach_of(held)
	fires.payload = held
	fires.relic = graft.relic
	spell.triggers.append(fires)
	spell.grafts.append(trigger.id)
	spell.graft_relics.append(graft.relic)


## One payload group read from `cards` (a graft's, no slots) as a staff's cards are read, wanting one
## carrier and starting its wind-up at `wind_up`, free of mana: the cast's reading (its slots, its place,
## its wrap, its mana and wind-down) is as it was after.
func _read_cards(cards: Array[SpellComponent], wind_up: float) -> CompiledGroup:
	var saved_cards: Array[SpellComponent] = _cards
	var saved_count: int = _count
	var saved_used: PackedByteArray = _used
	var saved_pos: int = _pos
	var saved_end: bool = _reached_end
	var saved_wrapped: bool = _cast.wrapped
	var mana: float = _cast.mana
	var wind_down: float = _cast.wind_down
	_cards = cards
	_count = cards.size()
	_used = PackedByteArray()
	_used.resize(_count)
	_pos = 0
	_graft_depth += 1
	var group: CompiledGroup = _read_group(1, true, wind_up)
	_graft_depth -= 1
	_cards = saved_cards
	_count = saved_count
	_used = saved_used
	_pos = saved_pos
	_reached_end = saved_end
	_cast.wrapped = saved_wrapped
	_cast.mana = mana
	_cast.wind_down = wind_down
	return group


## The modifiers of `modifiers` that do something on the carrier `on`, in order (every one with
## `keep_wasted`): a behaviour it runs (`Carrier.works`; homing on a rune, return on a beam do
## nothing, and change nothing else either) and numbers it uses (`_numbers_count`). The one rule for
## every carrier. `payload`: the carrier is a payload's, which adds no
## wind-down to a staff. `wind_up`: its carrier card's wind-up; with a
## charge kept on it the carrier winds up too, so a shorter wind-up counts there. `infused`: an
## infusion counts on it (what a spill needs, `Carrier.works`). `numbers`: the number fields its
## carrier card uses (`Carrier.numbers_of`; -1 for its carrier's `numbers`). `shots`: the carrier
## card's own (what a card for more than one shot counts with, `_fans`).
static func _modifiers_on(on: Carrier, modifiers: Array[ModifierBase], payload: bool, wind_up: float = 0.0, infused: bool = false, numbers: int = -1, shots: int = 1) -> Array[ModifierBase]:
	var used: int = on.numbers() if numbers < 0 else numbers
	var deflects: bool = false
	var blasts: bool = false
	var totems: bool = false
	# A number field that counts with one of some cards beside it (`Carrier.numbers_with_cards`).
	var with_cards: Dictionary = on.numbers_with_cards()
	for field: int in with_cards:
		for modifier in modifiers:
			if (with_cards[field] as Array).has(modifier.behaviour) and on.works(modifier.behaviour):
				used |= field
				break
	for modifier in modifiers:
		deflects = deflects or (modifier.behaviour == ModifierBase.Behaviour.DEFLECT and on.works(modifier.behaviour))
		blasts = blasts or (modifier.behaviour == ModifierBase.Behaviour.BLAST and on.works(modifier.behaviour))
		totems = totems or (modifier.behaviour == ModifierBase.Behaviour.TOTEM and on.works(modifier.behaviour))
	var winds_up: bool = wind_up > 0.0
	for modifier in modifiers:
		# A charge's wind-up is a cost: it is there when the charge is kept for what else it does.
		winds_up = winds_up or (modifier.wind_up_add > 0.0 and on.works(modifier.behaviour, blasts) and _numbers_count(modifier, on, used, blasts, payload, false))
	# A held carrier that lasts lives as long as it is held (`SpellLimits.HOLD_LIFETIME`), whatever
	# its life: a cap on its life does nothing there.
	var held: bool = false
	for modifier in modifiers:
		# With a totem the totem is held, never what it casts.
		held = held or (modifier.behaviour == ModifierBase.Behaviour.HOLD and on.works(modifier.behaviour) and not totems and not on.has(CarrierTraits.REPEATING))
	var fanned: bool = _fans(on, used, modifiers, shots, totems)
	var out: Array[ModifierBase] = []
	for modifier in modifiers:
		# A deflect turns every shot that touches it first, so a shield with it never blocks.
		var works: bool = not (deflects and _shield_outrun(modifier, on)) and on.works(modifier.behaviour, blasts, infused, totems, fanned) and _numbers_count(modifier, on, used, blasts, payload, winds_up, held)
		if works or keep_wasted:
			out.append(modifier)
	return out


## True when a cast of the carrier `on` (its card fires `shots` and uses the number fields `used`)
## with `modifiers` on it sends more than one shot, or swarm, out in a fan: not one that circles
## (Orbit), and with `totems` the shots cards add are totems instead.
static func _fans(on: Carrier, used: int, modifiers: Array[ModifierBase], shots: int, totems: bool) -> bool:
	if not Broadside.lines_up(on, used):
		return false
	var count: int = 1 if on.uses(CarrierNumbers.SWARMS) else maxi(shots, 1)
	for modifier in modifiers:
		if modifier.behaviour == ModifierBase.Behaviour.ORBIT and on.works(modifier.behaviour):
			return false
		count *= modifier.shot_mult
		if not totems:
			count += modifier.shot_add
	return count > 1


## The infusions of `elements` that count on the carrier `on` with `modifiers` on it (every one with
## `keep_wasted`): an infusion is a hit's element, so on a carrier that hits nothing itself only a
## blast carries it (`Carrier.takes_element`).
static func _elements_on(on: Carrier, elements: Array[ElementBase], modifiers: Array[ModifierBase]) -> Array[ElementBase]:
	var blasts: bool = false
	for modifier in modifiers:
		blasts = blasts or (modifier.behaviour == ModifierBase.Behaviour.BLAST and on.works(modifier.behaviour))
	var out: Array[ElementBase] = []
	for element in elements:
		if on.takes_element(element, blasts) or keep_wasted:
			out.append(element)
	return out


## What of a strike's cards goes along on its edge, and the edge's card (`_throw_edge`).
class Thrown:
	extends RefCounted
	var card: CarrierCard = null
	var modifiers: Array[ModifierBase] = []
	var elements: Array[ElementBase] = []


## Gives the strike `spell` (of `carrier_card` on `on`) what its staff's sigil sends flying (`_edge`, `StrikeEdge`): a
## spell of its own, built of the strike's `modifiers` and `infusions` by the rules of a shot, free of mana and of time.
## Nothing for a carrier that throws none.
func _throw_edge(spell: CompiledSpell, on: Carrier, carrier_card: CarrierCard, modifiers: Array[ModifierBase], infusions: Array[ElementBase], grafts: Array[Graft], payload: bool) -> Thrown:
	var thrown := Thrown.new()
	if _edge == null or not StrikeEdge.throws(on):
		return thrown
	thrown.card = StrikeEdge.card_of(_edge, on, spell, carrier_card, _spell_scale)
	var flies: Carrier = Carriers.of(thrown.card.carrier)
	var along: Array[ModifierBase] = StrikeEdge.cards_along(modifiers)
	var infused: bool = not _elements_on(flies, infusions, along).is_empty()
	thrown.modifiers = _modifiers_on(flies, along, payload, 0.0, infused, flies.numbers_of(thrown.card), thrown.card.shots)
	thrown.elements = _elements_on(flies, infusions, thrown.modifiers)
	var mana: float = _cast.mana
	var wind_down: float = _cast.wind_down
	spell.edge = _build(thrown.card, flies, thrown.elements, thrown.modifiers, grafts)
	_cast.mana = mana
	_cast.wind_down = wind_down
	spell.edge.slot = spell.slot
	if flies.has(CarrierTraits.WAVE):
		# A ring has no shots of its own: one goes out a strike.
		spell.edge.shots = maxi(spell.shots, 1)
	return thrown


static func _with(cards: Array[ModifierBase], more: Array[ModifierBase]) -> Array[ModifierBase]:
	return cards if more.is_empty() else cards + more


static func _with_elements(cards: Array[ElementBase], more: Array[ElementBase]) -> Array[ElementBase]:
	return cards if more.is_empty() else cards + more


## Each card of `kept` (slots, in order) on `spell`: attached to `target` (its carrier's place) when
## it is in `modifiers` or `elements`, the cards that work there, else wasted.
func _land(spell: CompiledSpell, kept: PackedInt32Array, modifiers: Array[ModifierBase], elements: Array[ElementBase], target: int) -> void:
	for at: int in kept:
		var card: SpellComponent = _cards[at]
		if (card is ModifierBase and not modifiers.has(card)) or (card is ElementBase and not elements.has(card)):
			_waste(at)
		else:
			_attach(at, target)
			_tell(spell, at)


## True when `trigger` can fire on the carrier `on` with these infusions and kept modifiers: all the
## trigger needs (`TriggerBase.NEEDS`, `Carrier.fires_with`), the one rule for the compiler and `card_works`.
func _trigger_fires(trigger: TriggerBase, on: Carrier, elements: Array[ElementBase], modifiers: Array[ModifierBase]) -> bool:
	var has: Dictionary = {}
	for modifier in modifiers:
		has[modifier.behaviour] = true
	return on.fires_with(trigger.event, has, not elements.is_empty())


## True when `card` does something on the carrier `carrier` when it is the only other card there:
## what the builder, a reward screen or a bot asks before a card is placed. The same rules as a
## compile of `[card, carrier]` (a trigger with a payload after it); a carrier card or a multicast always.
## With `carrier_card` (one of that carrier's cards) it answers for that card, as its compile does:
## a number the card does not use (`Carrier.numbers_of`: spread on a Scythe) counts for nothing.
static func card_works(card: SpellComponent, carrier: StringName, carrier_card: CarrierCard = null) -> bool:
	var on: Carrier = Carriers.of(carrier)
	if card is ModifierBase:
		var modifier := card as ModifierBase
		on = on.with_cards([modifier], false)
		var used: int = on.numbers_of(carrier_card) if carrier_card != null else on.numbers()
		var fanned: bool = _fans(on, used, [modifier], carrier_card.shots if carrier_card != null else 1, false)
		return on.works(modifier.behaviour, false, false, false, fanned) and _numbers_count(modifier, on, used, false, false, false)
	if card is ElementBase:
		return on.takes_element(card as ElementBase, false)
	if card is TriggerBase:
		return on.fires_with((card as TriggerBase).event, {}, false)
	return true


## True when one of a modifier's numbers counts on the carrier `on` (or it has a behaviour). Its
## costs (more mana, a slower cast, less damage) are no effect; an effect counts where the carrier
## uses that number: a shorter wind-down where it adds one to its staff (not a payload's carrier,
## `payload`), a shorter wind-up where the
## carrier winds up (`winds_up`), damage where it hits (or blasts), speed where it travels and lifetime where it moves or lasts, a move's curve where it moves its caster along a way,
## shots, spread and pierce where it fires shots that use them (`used`, the `CarrierNumbers` its
## carrier card uses). A behaviour card is judged by its behaviour (`Carrier.works`), its numbers ride with it.
static func _numbers_count(modifier: ModifierBase, on: Carrier, used: int, blasts: bool, payload: bool, winds_up: bool, held: bool = false) -> bool:
	if modifier.behaviour != ModifierBase.Behaviour.NONE:
		return true
	var any: bool = false
	if not is_equal_approx(modifier.radius_mult, 1.0):
		return true
	if modifier.wind_up_mult < 1.0:
		any = true
		if winds_up:
			return true
	if modifier.wind_down_mult < 1.0:
		any = true
		if not payload:
			return true
	if modifier.damage_mult > 1.0 or modifier.stagger_mult > 1.0:
		any = true
		if on.has(CarrierTraits.HIT) or blasts:
			return true
	if not is_equal_approx(modifier.speed_mult, 1.0):
		any = true
		if used & CarrierNumbers.SPEED != 0:
			return true
	if not is_equal_approx(modifier.lifetime_mult, 1.0):
		any = true
		if used & CarrierNumbers.SPEED != 0 or on.has(CarrierTraits.DURATION):
			return true
	if modifier.lifetime_base > 0.0:
		any = true
		if used & CarrierNumbers.SPEED != 0 or on.has(CarrierTraits.DURATION):
			return true
	if modifier.lifetime_most > 0.0:
		any = true
		# A move's time is its distance over its speed, not its life (a dash; `MoveCurve`), but for one steered under
		# the ground.
		# Nor a carrier kept on while it is held (`held`), which lives as long as that.
		if (used & CarrierNumbers.SPEED != 0 or on.has(CarrierTraits.DURATION)) and (not on.has(CarrierTraits.MOVEMENT) or on.has(CarrierTraits.UNDER)) and not held:
			return true
	if modifier.wind_down_add < 0.0:
		any = true
		if not payload:
			return true
	if modifier.shot_mult != 1 or modifier.shot_add != 0:
		any = true
		if used & CarrierNumbers.SHOTS != 0:
			return true
	if not is_equal_approx(modifier.speed_start, 1.0) or not is_equal_approx(modifier.speed_end, 1.0):
		any = true
		if on.has(CarrierTraits.PROJECTILE):
			return true
	# An ease alone shapes nothing (start and end 1 keep the speed even), as for `speed_ease`.
	if not is_equal_approx(modifier.move_start, 1.0) or not is_equal_approx(modifier.move_end, 1.0):
		any = true
		if on.has(CarrierTraits.TRAVEL):
			return true
	if not is_equal_approx(modifier.reach_mult, 1.0):
		any = true
		if used & CarrierNumbers.REACH != 0:
			return true
	if not is_equal_approx(modifier.spread_mult, 1.0):
		any = true
		# A placed carrier (rune, totem) appears along its aim, so its spread moves it (rules R4 F3).
		if used & CarrierNumbers.SPREAD != 0:
			return true
	if modifier.extra_pierce != 0:
		any = true
		# A wall stands through every hit (rules R4 F6).
		if used & CarrierNumbers.PIERCE != 0:
			return true
	return not any


## A compiled spell of the carrier `on` from its carrier card and the cards that attach to it; those of
## `grafts` (a relic's, run loop RL7a) cost no mana.
func _build(carrier_card: CarrierCard, on: Carrier, elements: Array[ElementBase], modifiers: Array[ModifierBase], grafts: Array[Graft] = []) -> CompiledSpell:
	var spell := CompiledSpell.new()
	spell.node = _out.nodes.size()
	_out.nodes.append(spell)
	spell.behaviours.resize(ModifierBase.Behaviour.size())
	# A carrier's own blast (a rocket's burst), under its cards': a blast card adds to it.
	if on.own_blast() > 0.0:
		spell.behaviours[ModifierBase.Behaviour.BLAST] = on.own_blast()
		if carrier_card.end_cue != &"":
			spell.behaviour_cues[ModifierBase.Behaviour.BLAST] = carrier_card.end_cue
	# The staff's own damage factor (`StaffBase.damage_mult`), with the cards' below.
	var damage: float = carrier_card.base_damage * _damage_mult
	var mana: float = carrier_card.mana_cost
	var wind_down: float = carrier_card.wind_down
	var speed: float = carrier_card.speed
	var radius: float = carrier_card.radius
	var shots: int = carrier_card.shots
	# A swarm's shots, for a carrier whose shots come in swarms (each added shot a whole swarm).
	var swarm: int = carrier_card.shots if on.uses(CarrierNumbers.SWARMS) else 0
	var pierce: int = carrier_card.pierce
	var homing_reach: float = 0.0
	var heals: bool = false
	var later_ids: Array[StringName] = []
	# Every `wind_up_mult` on the carrier, applied to its whole wind-up once all are read.
	var wind_up_mult: float = 1.0
	# The shots every `shot_add` added: their mana is added once all are read (SHOT_ADD_MANA).
	var added: int = 0
	var later_durations: PackedFloat32Array = PackedFloat32Array()
	var later_strengths: PackedFloat32Array = PackedFloat32Array()
	var carrier: Carrier = on
	spell.carrier = on.id()
	spell.carrier_card_id = carrier_card.id
	spell.carrier_card_name = _name(carrier_card)
	spell.lifetime = carrier_card.lifetime
	spell.card_lifetime = carrier_card.lifetime
	spell.ray_length = carrier_card.ray_length * (1.0 if _foe else carrier_card.wizard_reach)
	spell.arc = carrier_card.arc
	spell.wind_up = maxf(carrier_card.wind_up, 0.0)
	spell.pose_wind_up = spell.wind_up
	spell.staff_pose = carrier_card.packed_pose()
	spell.staff_form = carrier_card.staff_form
	spell.spread = carrier_card.spread
	spell.look_shader = carrier_card.look_shader
	spell.strikes_along = _strikes_along
	spell.flings_over = _flings_over
	spell.weapon_size = carrier_card.weapon_size
	spell.card_length = carrier_card.ray_length
	spell.lands_cue = carrier_card.lands_cue
	spell.misses_cue = carrier_card.misses_cue
	spell.foe = _foe
	spell.lands_itself = _lands_itself
	if _snips and on.can_snip():
		spell.snips = true
		spell.arc = minf(spell.arc, SpellLimits.SNIP_ARC)
		spell.look_shader = SNIP_SHADER
	if _throws_clods:
		spell.tint = ProjectilesScript.CLOD_TINT
	elif _throws_leaves:
		spell.tint = ProjectilesScript.LEAF_TINT
	elif _throws_fish > 0:
		spell.tint = ProjectilesScript.FISH_CORAL_TINT if _throws_fish == 2 else ProjectilesScript.FISH_TINT
	for element in elements:
		if spell.element_ids.is_empty():
			spell.element_id = element.id
			spell.element_name = _name(element)
			spell.status_id = element.status_id
			spell.status_duration = element.status_duration
			spell.status_strength = element.status_strength
			spell.tint = element.tint
		else:
			later_ids.append(element.status_id)
			later_durations.append(element.status_duration)
			later_strengths.append(element.status_strength)
		if not spell.element_ids.has(element.id):
			spell.infusion_looks.append(Color(element.tint.r, element.tint.g, element.tint.b, float(element.look_layer) / 255.0))
		spell.element_ids.append(element.id)
		damage *= element.damage_scale
		heals = heals or element.heals
	# A card's `lifetime_base` replaces the carrier card's life before any factor (the longest counts), so
	# the factors below act on it whatever the slot order.
	var life_base: float = 0.0
	# The shortest `lifetime_most`, applied after every other life card (0: none).
	var life_most: float = 0.0
	# Every `wind_down_add`, added after every `wind_down_mult`.
	var wind_down_add: float = 0.0
	# Every `stagger_mult`, multiplied: the hit's share of its damage on the stagger meter (Jolt).
	var stagger: float = 1.0 if _foe else carrier_card.wizard_stagger
	# Every `mana_add`, added after every `mana_mult` (a totem's own cost).
	var mana_add: float = 0.0
	# A totem on it (core/spells/totem.gd): each shot a card adds is one more totem, not a shot.
	var totem: bool = false
	for modifier in modifiers:
		totem = totem or modifier.behaviour == ModifierBase.Behaviour.TOTEM
		life_base = maxf(life_base, modifier.lifetime_base)
		wind_down_add += modifier.wind_down_add
		if modifier.lifetime_most > 0.0:
			life_most = modifier.lifetime_most if life_most <= 0.0 else minf(life_most, modifier.lifetime_most)
	if life_base > 0.0:
		spell.lifetime = life_base
	for modifier in modifiers:
		spell.modifier_ids.append(modifier.id)
		damage *= modifier.damage_mult
		stagger *= modifier.stagger_mult
		if not _is_graft(modifier, grafts):
			mana *= modifier.mana_mult
			mana_add += modifier.mana_add
		wind_down *= modifier.wind_down_mult
		spell.wind_up += maxf(modifier.wind_up_add, 0.0)
		wind_up_mult *= maxf(modifier.wind_up_mult, 0.0)
		speed *= modifier.speed_mult
		spell.speed_scale *= modifier.speed_mult
		radius *= modifier.radius_mult
		spell.radius_scale *= modifier.radius_mult
		shots *= modifier.shot_mult
		swarm *= modifier.shot_mult
		if totem and carrier.uses(CarrierNumbers.SHOTS):
			spell.totems += modifier.shot_add
		else:
			shots += modifier.shot_add * (swarm if swarm > 0 else 1)
		# Paid for, a graft's too, only where they are shots (a carrier that fans: `CarrierNumbers.SHOTS`).
		if carrier.uses(CarrierNumbers.SHOTS):
			added += modifier.shot_add
		pierce += modifier.extra_pierce
		spell.spread_mult *= modifier.spread_mult
		spell.speed_start *= modifier.speed_start
		spell.speed_end *= modifier.speed_end
		spell.speed_ease *= modifier.speed_ease
		spell.move_start *= modifier.move_start
		spell.move_end *= modifier.move_end
		spell.move_ease *= modifier.move_ease
		spell.lifetime *= modifier.lifetime_mult
		carrier.stretch_reach(spell, modifier.reach_mult)
		if modifier.behaviour == ModifierBase.Behaviour.ZAP:
			spell.zap_reach = maxf(spell.zap_reach, modifier.behaviour_reach)
		elif modifier.behaviour == ModifierBase.Behaviour.FENCE:
			spell.fence_reach = maxf(spell.fence_reach, modifier.behaviour_reach)
		elif modifier.behaviour == ModifierBase.Behaviour.ORBIT:
			spell.orbit_radius = maxf(spell.orbit_radius, modifier.behaviour_reach)
		spell.behaviours[modifier.behaviour] = stacked(modifier.behaviour, spell.behaviours[modifier.behaviour], modifier.behaviour_strength)
		if modifier.cue != &"" and not spell.behaviour_cues.has(modifier.behaviour):
			spell.behaviour_cues[modifier.behaviour] = modifier.cue
		match modifier.behaviour:
			ModifierBase.Behaviour.HOMING:
				# Homing stacks by multiplying: the tightest card's curve, / HOMING_STACK for each
				# more (owner, 2026-10-27); an instant carrier's bend follows from it.
				homing_reach = maxf(homing_reach, modifier.behaviour_reach)
				if spell.homing_curve <= 0.0:
					spell.homing_curve = modifier.behaviour_strength
				else:
					spell.homing_curve = minf(spell.homing_curve, modifier.behaviour_strength) / SpellLimits.HOMING_STACK
			ModifierBase.Behaviour.CHAIN:
				spell.chain_jumps += int(modifier.behaviour_strength)
	if life_most > 0.0:
		spell.lifetime = minf(spell.lifetime, life_most)
	spell.look = _look_made(elements, modifiers)
	spell.damage = maxf(damage, SpellLimits.MIN_DAMAGE)
	# Each added shot costs a share of the spell's mana (+2, +3), added, so stacking them grows its cost
	# with the shots, never by a factor a card.
	if added > 0:
		mana *= 1.0 + SpellLimits.SHOT_ADD_MANA * added
	spell.mana_cost = mana + mana_add
	# Below 0 allowed: the cast floors its sum (`_read_cast`).
	spell.wind_down = maxf(wind_down, 0.0) + wind_down_add
	spell.wind_up *= wind_up_mult
	spell.pose_wind_up *= wind_up_mult
	spell.speed = speed
	spell.radius = radius
	spell.card_scale = spell.radius_scale
	spell.pull_reach = carrier_card.pull_reach
	spell.pull_strength = carrier_card.pull_strength
	spell.grow_from = carrier_card.grow_from
	spell.grow_time = carrier_card.grow_time
	spell.birth_time = carrier_card.birth_time
	spell.collapse_bang = carrier_card.collapse_bang
	var blast: int = ModifierBase.Behaviour.BLAST
	if spell.behaviours[blast] > 0.0:
		# A blast grows with its shot (the owner, 2026-11-18): a bigger card's radius is its blast's.
		spell.behaviours[blast] *= spell.radius_scale
	# What else its size is grows with its radius, by its cards' one factor (a melee carrier's reach,
	# a pulse's ring, a hole's pull, a swarm's mill: `Carrier.scale_reach`), so what it hits grows as
	# it is drawn (the owner, 2026-12-18; docs/CARRIERS.md, "Size").
	if spell.card_scale != 1.0:
		carrier.scale_reach(spell, spell.card_scale)
	# Its weapon's own size, no further out (the cards' is above).
	spell.radius_scale *= carrier_card.weapon_size
	if _spell_scale != 1.0:
		# The body's own size, after the cards' (boss plan OB7): as `bigger`'s radius, no damage or speed.
		carrier.scale_size(spell, _spell_scale)
	spell.shots = shots
	spell.swarm_shots = swarm
	spell.shots_requested = shots
	spell.pierce = pierce
	if carrier.has(CarrierTraits.PROJECTILE) and spell.behaviour(ModifierBase.Behaviour.PLOW) > 0.0:
		# A battering ram (Plow, boss plan OB11): it passes on through what it meets, carrying it.
		spell.pierce += SpellLimits.PLOW_MOST
	if spell.shots > 1 and spell.spread <= 0.0:
		spell.spread = SpellLimits.SPLIT_SPREAD
	spell.abreast = Broadside.gap_of(spell, carrier, Broadside.count_of(spell))
	if spell.abreast > 0.0 and swarm <= 0:
		# No fan at all (a swarm keeps its own: its wisps leave the tip in it).
		spell.spread = 0.0
	spell.hit = HitProfile.new()
	spell.hit.damage = spell.damage
	spell.hit.knockback = carrier_card.knockback if carrier_card.knockback > 0.0 else SpellLimits.KNOCKBACK
	spell.hit.stagger = stagger
	spell.hit.breaks_own = _breaks_own
	spell.hit.runs_through = not _foe and carrier.runs_through()
	spell.hit.spares_own = _spares_own
	spell.hit.own_harm = _own_harm
	spell.hit.cuts = _cuts
	spell.hit.element_id = spell.element_id
	spell.hit.element_ids = spell.element_ids
	spell.hit.status_id = spell.status_id
	spell.hit.status_duration = spell.status_duration
	spell.hit.status_strength = spell.status_strength
	spell.hit.later_status_ids = later_ids
	spell.hit.later_status_durations = later_durations
	spell.hit.later_status_strengths = later_strengths
	spell.hit.card = carrier_card.id
	spell.hit.crush = carrier_card.crush
	spell.hit.turns_into = carrier_card.turns_into
	spell.hit.turned_seconds = carrier_card.turned_seconds
	# A swing's sweep, a slam's shockwave (`burst`), a beam's ray.
	if carrier.hit_kind() != &"":
		spell.hit.kind = carrier.hit_kind()
	carrier.settle(spell)
	# Orbit: a carrier that circles has no heading of its own to steer, so homing does nothing on it.
	if spell.homing_curve > 0.0 and not Orbit.orbits_on(spell, carrier):
		spell.homing_range = carrier.homing_range(spell.ray_length, homing_reach)
		# Past 180 degrees it would be bending back the other way: that is all the way round.
		spell.homing_angle = minf(rad_to_deg(SpellLimits.INSTANT_HOMING_REACH / spell.homing_curve), 180.0)
	# What a whole cast deals one body: of a burst of small hits (`Carrier.burst_hits`), all of them, so what a card
	# makes of a hit's damage (a heal, a slam, a blast) is the cast's, given once.
	var blows: float = float(maxi(on.burst_hits(), 1))
	var whole: float = spell.damage * blows
	if heals:
		spell.hit.heal = maxi(roundi(whole), 1)
		# Heal only, whatever it hits (owner 2026-11-12): no damage, for friend or foe.
		spell.hit.damage = 0.0
	var barrier: float = spell.behaviour(ModifierBase.Behaviour.BARRIER)
	if barrier > 0.0:
		spell.hit.barrier = roundi(barrier)
		spell.hit.barrier_seconds = SpellLimits.BARRIER_SECONDS
	spell.hit.snips = spell.behaviour(ModifierBase.Behaviour.SNIP)
	spell.hit.outbreak = spell.behaviour(ModifierBase.Behaviour.OUTBREAK)
	var heavy: float = spell.behaviour(ModifierBase.Behaviour.HEAVY)
	if heavy > 0.0:
		spell.hit.knockback *= heavy
		spell.hit.slam = roundi(whole * SpellLimits.SLAM_SHARE)
	if spell.behaviour(ModifierBase.Behaviour.PLOW) > 0.0:
		# What it carries, pinned against a wall, takes twice the hit (boss plan OB11, decision 10).
		spell.hit.pin = maxi(roundi(whole * SpellLimits.PIN_SHARE), 1)
	if spell.behaviour(ModifierBase.Behaviour.ECHO) > 0.0:
		spell.echo_hit = spell.hit.scaled(SpellLimits.ECHO_DAMAGE, 1.0)
	if on.burst_hits() > 1:
		spell.bare_hit = spell.hit.bared()
		if spell.echo_hit != null:
			spell.echo_bare_hit = spell.echo_hit.bared()
	var later: Vector2 = on.later_share()
	if later != Vector2.ZERO:
		spell.later_hit = spell.hit.scaled(later.x, later.y)
		if spell.echo_hit != null:
			spell.echo_later_hit = spell.echo_hit.scaled(later.x, later.y)
	if spell.behaviour(ModifierBase.Behaviour.BLAST) > 0.0:
		spell.blast_hit = blast_hit(spell.hit, carrier.blast_knockback(spell, spell.hit))
		spell.blast_hit.damage *= blows
		if spell.echo_hit != null:
			spell.echo_blast_hit = blast_hit(spell.echo_hit, carrier.blast_knockback(spell, spell.echo_hit))
			spell.echo_blast_hit.damage *= blows
	var zap: float = spell.behaviour(ModifierBase.Behaviour.ZAP)
	# An arc strikes with its post's hit, so what hits nothing itself (a field) is no post.
	spell.fence_arcs = roundi(spell.behaviour(ModifierBase.Behaviour.FENCE)) if carrier.has(CarrierTraits.HIT) else 0
	if zap > 0.0 or spell.fence_arcs > 0:
		# The chance each body the shot passes is zapped, once (zap cards combine as chances,
		# `stacked`); a zap hits like a ray, at ZAP_DAMAGE of the shot, and so does a fence's arc.
		spell.zap_chance = zap
		spell.zap_hit = zap_hit(spell.hit)
		if spell.echo_hit != null:
			spell.echo_zap_hit = zap_hit(spell.echo_hit)
	if spell.fence_arcs > 0:
		spell.fence_hit = fence_hit(spell.zap_hit)
		spell.echo_fence_hit = fence_hit(spell.echo_zap_hit)
	_cast.mana += spell.mana_cost
	if not _in_payload:
		_cast.wind_down += spell.wind_down
	return spell


## True when `card` is one of `grafts`' (a relic's, free of mana).
static func _is_graft(card: SpellComponent, grafts: Array[Graft]) -> bool:
	for graft: Graft in grafts:
		if graft.card == card:
			return true
	return false


## What a zap (`arc`) of a shot that hits with `hit` does: the same hit, ray kind, at ZAP_DAMAGE of
## its strength and knockback. Spells asks it again for a shot whose hit changed (`merge_hit`).
static func zap_hit(hit: HitProfile) -> HitProfile:
	var zap: HitProfile = hit.scaled(SpellLimits.ZAP_DAMAGE, SpellLimits.ZAP_DAMAGE)
	zap.kind = &"ray"
	# The arc is the zap's, not its carrier's: it sounds as its kind (`HitProfile.card`).
	zap.card = &""
	zap.turns_into = null
	zap.crush = 0.0
	return zap


## What a fence's arc of a shot whose zap is `zap` (null: null) hits with: the zap itself with any element on
## it, less with none (SpellLimits.FENCE_PLAIN).
static func fence_hit(zap: HitProfile) -> HitProfile:
	if zap == null or not zap.element_ids.is_empty():
		return zap
	return zap.scaled(SpellLimits.FENCE_PLAIN, SpellLimits.FENCE_PLAIN)


## What a blast's strike of a carrier that hits with `hit` does: the same hit, kind `burst` (its
## hit-stop, shake and sound, "downed by your own Blast"): what it strikes is the carrier's hit
## (rules R4 F2), and it feels like an explosion. Spells asks it again for a hit that changed (`merge_hit`).
## It throws with `knockback` (its carrier's `Carrier.blast_knockback`: the hit's own but a whip's).
static func blast_hit(hit: HitProfile, knockback: float) -> HitProfile:
	var blast: HitProfile = hit.copy()
	blast.knockback = knockback
	blast.kind = &"burst"
	# The strike is the blast's, not its carrier's: it sounds as its kind (`HitProfile.card`).
	blast.card = &""
	blast.turns_into = null
	blast.crush = 0.0
	return blast


## The strength of `behaviour` after one more card of `strength` on top of `before` (0 for none), by its
## `ModifierBase.RULES` "stacks": counts add (bounces, shields, seconds, pixels) and multipliers multiply (heavy's knockback,
## growth's factor; rule 3, docs/milestones/M2-rules.md R1c), so two heavy cards are 4 x 4, not 4 + 4.
## Homing multiplies too, by its own rule (HOMING_STACK). Chances (zap's) combine as chances do:
## two 50% cards are 75%, never past 100%.
static func stacked(behaviour: int, before: float, strength: float) -> float:
	var stack: ModifierBase.Stack = ModifierBase.stacks(behaviour)
	if before > 0.0 and stack == ModifierBase.Stack.MULTIPLY:
		return before * strength
	if stack == ModifierBase.Stack.CHANCE:
		return 1.0 - (1.0 - clampf(before, 0.0, 1.0)) * (1.0 - clampf(strength, 0.0, 1.0))
	return before + strength


## True when `modifier` is a shield that a deflect on the carrier `on` leaves with nothing to do: on
## a carrier whose shield only stops shots that touch it (`Carrier.shield_on_touch`) a deflect turns every
## such shot first (owner, 2026-10-29), so a shield with it never blocks.
static func _shield_outrun(modifier: ModifierBase, on: Carrier) -> bool:
	return modifier.behaviour == ModifierBase.Behaviour.SHIELD and on.shield_on_touch()


## The look of a carrier's shots (docs/milestones/M2-staffs.md, "The look of a shot"): the
## looks of every infusion and modifier on it, combined.
## The look of a shot of these cards from this staff: its cards', a clod's or an orb's.
func _look_made(elements: Array, modifiers: Array) -> int:
	if _throws_orbs:
		return _look_of(elements, []) | (_orb_look() if elements.is_empty() else ProjectilesScript.LOOK_ORB)
	var look: int = _look_of(elements, modifiers)
	return look & ~ProjectilesScript.LOOK_ORB | ProjectilesScript.LOOK_CLOD if _throws_clods else look


## The look of its orbs that no card infuses.
func _orb_look() -> int:
	if _throws_leaves:
		return ProjectilesScript.LOOK_LEAF
	match _throws_fish:
		1:
			return ProjectilesScript.LOOK_FISH
		2:
			return ProjectilesScript.LOOK_FISH_CORAL
	return ProjectilesScript.LOOK_ORB


static func _look_of(elements: Array, modifiers: Array) -> int:
	var kinds := PackedInt32Array()
	for cards: Array in [elements, modifiers]:
		for card: SpellComponent in cards:
			kinds.append(int(card.get(&"look_layer")))
	return ProjectilesScript.pack_look(kinds)


## The next card slot to read, or -1 when the group must end: no card is left, or the next
## card was already read in this cast (which is what keeps wrap-around finite).
func _next_slot() -> int:
	var steps: int = 0
	var crossed: bool = false
	while steps <= _count:
		if _pos >= _count:
			_pos = 0
			_reached_end = true
			crossed = true
		var slot: int = _pos
		if _cards[slot] == null:
			_pos += 1
			steps += 1
			continue
		if _used[slot] != 0:
			return -1
		_used[slot] = 1
		_pos += 1
		if _graft_depth == 0:
			_read.append(slot)
			if not _along(slot):
				_cast.slots.append(_slot_of(slot))
		if crossed:
			_cast.wrapped = true
		return slot
	return -1


## True when a card sits in a slot at `from` or after it.
func _has_card_from(from: int) -> bool:
	for slot in range(maxi(from, 0), _count):
		if _cards[slot] != null:
			return true
	return false


# The reading goes by places in the written row; the cast, its spells and the staff tell of slots. A graft's
# payload's cards have none, and a card a copied spell brought along is not told by its copy's: the slot is its carrier's.

## The slot of the card at `place` of the written row, -1 in a graft's payload.
func _slot_of(place: int) -> int:
	return _row.slots[place] if _graft_depth == 0 else -1


## Whether the card at `place` came along with a copied spell (`WrittenRow.Part`).
func _along(place: int) -> bool:
	return _graft_depth == 0 and _row.parts[place] == WrittenRow.Part.ALONG


func _attach(place: int, target: int) -> void:
	if _graft_depth > 0 or _along(place):
		return
	_cast.targets[_slot_of(place)] = _slot_of(target)
	_useful[_slot_of(place)] = true


func _use(place: int) -> void:
	if _graft_depth == 0:
		_useful[_slot_of(place)] = true


func _waste(place: int) -> void:
	if _graft_depth == 0 and not _along(place):
		_cast.wasted[_slot_of(place)] = true


## Lists the card at `place` as one of `spell`'s: by its slot, and by its id when it is of a copied spell.
func _tell(spell: CompiledSpell, place: int) -> void:
	if _graft_depth > 0:
		return
	if _row.parts[place] != WrittenRow.Part.OWN:
		spell.copied_cards.append(_row.cards[place].id)
	if not _along(place):
		spell.card_slots.append(_slot_of(place))


func _group_text(group: CompiledGroup) -> String:
	if group == null or group.is_empty():
		return "Nothing"
	var parts: PackedStringArray = PackedStringArray()
	for spell in group.spells:
		parts.append(_spell_text(spell))
	var text: String = " and ".join(parts)
	if group.repeats > 1:
		text += ", %d times" % group.repeats
	return text


func _spell_text(spell: CompiledSpell) -> String:
	var names: PackedStringArray = PackedStringArray()
	for id in spell.element_ids:
		names.append(_name(_lookup.call(id) as SpellComponent))
	names.append(spell.carrier_card_name)
	var text: String = " ".join(names)
	var modifiers: PackedStringArray = _modifier_names(spell)
	if not modifiers.is_empty():
		text += " (%s)" % ", ".join(modifiers)
	for trigger in spell.all_triggers():
		var when: String = WHEN[trigger.event] if trigger.event < WHEN.size() else "then"
		if trigger.event == TriggerBase.Event.TIMER:
			when = when % _number(trigger.interval)
		text += "; %s: %s" % [when, "itself again" if trigger.again else _group_text(trigger.payload)]
	return text


func _modifier_names(spell: CompiledSpell) -> PackedStringArray:
	var names: PackedStringArray = PackedStringArray()
	for id in spell.modifier_ids:
		names.append(_name(_lookup.call(id) as SpellComponent))
	return names


func _name(card: SpellComponent) -> String:
	if card == null:
		return "?"
	return card.display_name if not card.display_name.is_empty() else String(card.id)


func _number(value: float) -> String:
	return String.num(value, 2)
