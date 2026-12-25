extends SpellsView
## A test's stand-in for the spell runtime's view (core/spells/spells_view.gd): the beams' and the
## swings' rows read from an object that answers the carriers' getters by name (`beam_on`,
## `beam_point`, `swing_turned`...), each time Feel asks, so a test's fake rows stay a few small
## functions. `var view: SpellsView = GettersView.new(self)` in the fake Feel holds as its Spells.

## What answers the getters.
var rows: Object = null


func _init(of: Object) -> void:
	super(null)
	rows = of
	_beams.hold_own()
	_swings.hold_own()


func beams() -> BeamView:
	_beams.rows = 0
	if rows.has_method(&"beam_slots"):
		fill_beams(_beams, rows)
	return _beams


func swings() -> SwingView:
	_swings.rows = 0
	if rows.has_method(&"swing_slots"):
		fill_swings(_swings, rows)
	return _swings


## `view` as `from`'s `beam_*` getters say (the ones it lacks: none, plain, whole).
static func fill_beams(view: BeamView, from: Object) -> void:
	var count: int = int(from.call(&"beam_slots")) if from.has_method(&"beam_slots") else 1
	var most: int = 1
	if from.has_method(&"beam_point_count"):
		for at in count:
			most = maxi(most, int(from.call(&"beam_point_count", at)))
	view.hold(count, most)
	view.clock = 0.0
	# `fade` is the life left of a span of 1.
	view.fade_share = 1.0
	for at in count:
		view.on[at] = 1 if not from.has_method(&"beam_on") or bool(from.call(&"beam_on", at)) else 0
		view.count[at] = int(from.call(&"beam_point_count", at)) if from.has_method(&"beam_point_count") else 0
		for n in view.count[at]:
			view.points[at * most + n] = from.call(&"beam_point", at, n)
		view.reach[at] = float(_ask(from, &"beam_reach", at, 0.0))
		view.caster[at] = int(_ask(from, &"beam_caster", at, 0))
		view.tag[at] = int(_ask(from, &"beam_tag", at, 0))
		view.hit_at[at] = -float(_ask(from, &"beam_since_hit", at, 0.0))
		view.life[at] = float(_ask(from, &"beam_fade", at, 1.0))
		view.span[at] = 1.0
		var spell := CompiledSpell.new()
		spell.tint = _ask(from, &"beam_tint", at, Color.WHITE)
		spell.look = int(_ask(from, &"beam_look", at, 0))
		spell.carrier_card_id = _ask(from, &"beam_carrier_card", at, &"")
		spell.infusion_looks = _ask(from, &"beam_infusions", at, PackedColorArray())
		if from.has_method(&"beam_elements"):
			spell.element_ids = from.call(&"beam_elements", at)
		view.spell[at] = spell


## `view` as `from`'s `swing_*` getters say.
static func fill_swings(view: SwingView, from: Object) -> void:
	var count: int = int(from.call(&"swing_slots"))
	view.hold(count)
	for at in count:
		view.on[at] = 1 if bool(from.call(&"swing_on", at)) else 0
		view.born[at] = int(from.call(&"swing_born", at))
		view.actor[at] = int(from.call(&"swing_actor", at))
		view.tag[at] = int(_ask(from, &"swing_tag", at, 0))
		view.origin[at] = from.call(&"swing_origin", at)
		view.dir[at] = from.call(&"swing_dir", at)
		view.side[at] = int(from.call(&"swing_side", at))
		view.turned[at] = float(from.call(&"swing_turned", at))
		view.age[at] = float(from.call(&"swing_age", at))
		view.wind[at] = float(from.call(&"swing_wind", at))
		view.life[at] = float(from.call(&"swing_sweep", at))
		var spell := CompiledSpell.new()
		spell.arc = float(from.call(&"swing_arc", at))
		spell.ray_length = float(from.call(&"swing_reach", at))
		spell.lifetime = float(from.call(&"swing_sweep", at))
		spell.tint = from.call(&"swing_tint", at)
		spell.look = int(from.call(&"swing_look", at))
		spell.carrier_card_id = _ask(from, &"swing_carrier_card", at, &"")
		view.spell[at] = spell


static func _ask(from: Object, getter: StringName, at: int, otherwise: Variant) -> Variant:
	return from.call(getter, at) if from.has_method(getter) else otherwise
