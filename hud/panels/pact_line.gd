extends "res://hud/panels/placed_line.gd"
## The circle's line (meta progression MP13, docs/milestones/meta-progression.md, "Pacts"; node
## Root/PactLine, made by `panels.gd`): which pacts the run from the circle takes, said at the hub's
## teleporter stone ("Pacts: Thin Veil, Lean Purse"), since stepping into the circle is each player's
## consent (the owner's answer 12, the door rule). Shown while the stone stands (`start_stone_placed`)
## and any pact is on (`pacts_changed`, Progression's: the hub's meta's pacts on, their names the
## registry's `PactBase`s), under the stone's top edge, in a glass plate with the pact stone's word in
## gold; none once the party rises or departs. Under the pacts, the perks the run takes (MP14, "Perks":
## "Perks: Dowsing Rod", from `perks_changed`, their names the registry's `PerkBase`s, by group), a line
## of their own in the same plate; either line alone when the other has none. Last, where the run's last foe is awake
## (docs/milestones/wizard-boss.md), what the run is won by, so nobody loses a win by surprise.
## Smooth (docs/STYLE.md): it fades in and out over FADE_SECONDS, never pops, on real time, and keeps
## its last words while fading out; new words while it shows cross over through a fade out and in. Display only: it reads no input, sends nothing and never touches
## the simulation.
##
##     line.bind(events, registry)
##     line.step(delta, to_screen, views, layer)    # every frame

const EventsScript := preload("res://core/events/events.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## The words before the pacts' names, and before the perks'.
const LEAD: String = "Pacts:"
const PERKS_LEAD: String = "Perks:"
## Where the run's last foe is awake (`RunDefinition.last_foe_for`): what it is won by, said before it begins.
const AWAKE_LEAD: String = "The wizard is awake."
const AWAKE_WORDS: String = "This run is won when he falls."

## The registry the pacts' names are read from (anything that answers `get_resource(folder, id)`).
var _registry: Object = null
## The pacts' names now (empty: no pact on), and the perks' (empty: none set).
var _names: String = ""
var _perks: String = ""
## The run the circle starts, and the hub's meta (null: not told yet).
var _run: StringName = &""
var _meta: RunMeta = null
var _awake: bool = false
## Whether the stone stands.
var _stands: bool = false
## True while the party rises or departs (the run begun): no line then.
var _rising: bool = false
var _departing: bool = false


## Hear `events`; read the pacts' names from `registry` (null: the "Registry" autoload).
func bind(events: EventsScript, registry: Object = null) -> void:
	_registry = registry if registry != null else get_node_or_null(^"/root/Registry")
	if events != null:
		ViewLater.hear(events.pacts_changed, _on_pacts_changed)
		ViewLater.hear(events.perks_changed, _on_perks_changed)
		ViewLater.hear(events.hub_meta_told, _on_hub_meta_told)
		ViewLater.hear(events.run_switch_changed, _on_run_switch_changed)
		ViewLater.hear(events.start_stone_placed, _on_start_stone_placed)
		ViewLater.hear(events.party_rising, _on_party_rising)
		ViewLater.hear(events.run_departure_changed, _on_run_departure_changed)


## The lines now: each a lead and its names joined by a tab, a line a row; "" for none.
func _lines_now() -> String:
	var lines := PackedStringArray()
	if _names != "":
		lines.append("%s\t%s" % [LEAD, _names])
	if _perks != "":
		lines.append("%s\t%s" % [PERKS_LEAD, _perks])
	if _awake:
		lines.append("%s\t%s" % [AWAKE_LEAD, AWAKE_WORDS])
	return "\n".join(lines)


## True while it is wanted: a pact on or a perk set, the stone standing, the party not rising or
## departing.
func wants() -> bool:
	return (_names != "" or _perks != "" or _awake) and _stands and not _rising and not _departing


## The pacts' names, in their stone's order, joined ("Thin Veil, Lean Purse"); an id the registry has
## no pact of is said in words.
static func names_of(ids: Array[StringName], registry: Object) -> String:
	var pacts: Array[PactBase] = []
	var unknown: PackedStringArray = PackedStringArray()
	for id: StringName in ids:
		var pact: PactBase = registry.call(&"get_resource", PactBase.FOLDER, id) as PactBase if registry != null else null
		if pact != null:
			pacts.append(pact)
		else:
			unknown.append(String(id).capitalize())
	pacts.sort_custom(func(a: PactBase, b: PactBase) -> bool: return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	var out: PackedStringArray = PackedStringArray()
	for pact: PactBase in pacts:
		out.append(pact.shown_name())
	out.append_array(unknown)
	return ", ".join(out)


## The perks' names, by their group's id, then their satchel's order, joined ("Pocket Key, Dowsing
## Rod"); an id the registry has no perk of is said in words, last.
static func perk_names_of(ids: Array[StringName], registry: Object) -> String:
	var perks: Array[PerkBase] = []
	var unknown: PackedStringArray = PackedStringArray()
	for id: StringName in ids:
		var perk: PerkBase = registry.call(&"get_resource", PerkBase.FOLDER, id) as PerkBase if registry != null else null
		if perk != null:
			perks.append(perk)
		else:
			unknown.append(String(id).capitalize())
	perks.sort_custom(func(a: PerkBase, b: PerkBase) -> bool:
		if a.group != b.group:
			return String(a.group) < String(b.group)
		return a.order < b.order if a.order != b.order else String(a.id) < String(b.id))
	var out: PackedStringArray = PackedStringArray()
	for perk: PerkBase in perks:
		out.append(perk.shown_name())
	out.append_array(unknown)
	return ", ".join(out)


func _on_pacts_changed(pacts: Array[StringName]) -> void:
	_names = names_of(pacts, _registry)


func _on_perks_changed(perks: Array[StringName]) -> void:
	_perks = perk_names_of(perks, _registry)


func _on_hub_meta_told(meta: RunMeta) -> void:
	_meta = meta
	_look_awake()


func _on_run_switch_changed(_standing: bool, _at_stone: Vector2, run: StringName, _next: StringName) -> void:
	if run != &"":
		_run = run
		_look_awake()


func _look_awake() -> void:
	var run: RunDefinition = _registry.call(&"get_resource", &"runs", _run) as RunDefinition if _registry != null and _run != &"" else null
	_awake = run != null and _meta != null and run.last_foe_for(_meta, _registry.call(&"get_all", RegistryScript.META_FOLDER) as Array[Resource]) != &""


func _on_start_stone_placed(standing: bool, at: Vector2) -> void:
	_stands = standing
	if standing:
		# Kept as the hub is left, so a line fading out stays where it was.
		_at = at


func _on_party_rising(rising: bool) -> void:
	_rising = rising


func _on_run_departure_changed(departing: bool) -> void:
	_departing = departing
