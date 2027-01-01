extends RefCounted
## The clip scenarios (#245), read from the content so a new row or component is a new clip
## with no code change: one per combo file (each in its card's `combos/` folder), one per component (a carrier card,
## an element, a modifier or a trigger alone), one per element reaction in `reactions.tres`,
## and a co-op version of each reaction with two players.
##
## A scenario is a Dictionary: `id` (the clip's folder name, `^[a-z0-9_]{1,60}$`), `kind` (one
## of the kinds in ci/smbot/clips.py), `title`, `imps` (Vector2s, from the caster at (0, 0)),
## `mates` (each a teammate's body that shots can hit: `at` Vector2 and `player`), `casts` (each
## `player`, `staff`, `cards`: card ids by slot, `at` seconds, `origin` and `aim`) and `seconds`.
## A combo row's `mates` ([x, y, player]) and cast `dir` ([x, y], along +x when left out) are kept,
## and its `walks` ([at, x, y]) as `walks` (each `at` seconds, `player` 0 and `to`: the caster steps
## there, as in `combo_arena.gd`).
## A cast always starts at the origin (as in `combo_arena.gd`), whoever the player is; a mate is
## only the body a bolt meets.
## Ids: `combo_<id>`, `<kind>_<id>` for a component (`element_fire`), `reaction_<id>` and
## `reaction_<id>_coop`. The kind prefix keeps the combo "shatter" and the reaction "shatter"
## apart.

const ComboFiles := preload("res://tests/support/combo_files.gd")
const REACTIONS: String = "res://content/spells/reactions.tres"
const ID_PATTERN: String = "^[a-z0-9_]{1,60}$"
## The longest a clip runs, in seconds (the recorder's frame cap follows from it).
const MAX_SECONDS: float = 8.0
## Where the imps stand for a component or a reaction: one in front and two behind it, so a
## chain, a split or a spread has something to reach.
const SPREAD_IMPS: Array[Vector2] = [Vector2(100.0, 0.0), Vector2(135.0, -38.0), Vector2(135.0, 38.0)]
const COMPONENT_SECONDS: float = 2.5
const REACTION_SECONDS: float = 1.6
## Seconds between the bolt that puts a status on and the one that sets the reaction off.
const REACTION_GAP: float = 0.3
## Where the two players of a co-op clip stand; both aim at the first imp.
const COOP_ORIGINS: Array[Vector2] = [Vector2(0.0, -28.0), Vector2(0.0, 28.0)]
## The four-player clips: where the wizards stand, the cards they all cast, how often and how long.
const FOUR_ORIGINS: Array[Vector2] = [Vector2(0.0, -42.0), Vector2(0.0, -14.0), Vector2(0.0, 14.0), Vector2(0.0, 42.0)]
const FOUR_PLAYER_CARDS: Array = [&"fire", &"frost", &"bigger", &"bolt"]
const CROWD_CARDS: Array = [&"fire", &"frost", &"lightning", &"plus_two", &"nova", &"bolt"]
## A card that does something only with others round it has its own row: Spill splashes an
## infusion wider where it lands, so its bolt carries Water (docs/milestones/oil-spill.md); Taunt draws
## foes to what stays behind, so its bolt is a totem's; Broadside sets shots side by side, so its cast has three.
const OWN_ROWS: Dictionary = {&"broadside": [&"broadside", &"plus_two", &"bolt"], &"spill": [&"spill", &"water", &"bolt"], &"taunt": [&"taunt", &"totem", &"bolt"]}
## The card a trigger's clip puts on its bolt, for a trigger whose event needs one (otherwise the
## compiler lists it as wasted, rules R2b).
const TRIGGER_NEEDS: Dictionary = {&"on_block": &"shield", &"on_reaction": &"fire"}
## The clip pipeline's name of a card kind, where it is not the kind itself: a carrier card is a
## `form` to ci/smbot/clips.py and tools/atlas.py (its clip `form_<id>`, its gallery section), which
## kept the name when the game's kind became `carrier` (2026-11-12); a copy card is filed with the multicasts, the
## nearest kind the pipeline has (it leaves out a clip of a kind it does not know).
const PIPELINE_KINDS: Dictionary = {&"carrier": "form", &"copy": "multicast"}
const FOUR_PLAYER_ROUNDS: int = 3
const FOUR_PLAYER_GAP: float = 0.6
const FOUR_PLAYER_SECONDS: float = 3.0


## Every scenario for `registry` (a scanned Registry), `spells` (a Spells node that knows it:
## component names and kinds are asked of it, never read from the components), `combos` (the
## combo rows, `read_combos()`) and `table` (the ReactionTable), in a stable order.
static func build(registry: Node, spells: Node, combos: Array, table: ReactionTable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for combo: Dictionary in combos:
		out.append(_combo(combo))
	for id: StringName in registry.call("get_ids", &"spells"):
		var infusions: Array = _reacting(table) if _needs_infusion(registry.call("get_resource", &"spells", id) as ModifierBase) else []
		out.append(_component(id, spells.call("component_kind", id) as StringName, spells.call("component_name", id) as String, infusions))
	out.append(_four_players(FOUR_PLAYER_CARDS, "combo_four_players", "Four players, one card"))
	out.append(_four_players(CROWD_CARDS, "combo_spark_crowd", "Four players, a crowd of sparks"))
	var rows: Dictionary = {}
	for row in table.rows:
		if row != null:
			if not rows.has(row.reaction_id):
				rows[row.reaction_id] = []
			(rows[row.reaction_id] as Array).append(row)
	for reaction: StringName in rows:
		var pair: Array = rows[reaction]
		if pair.size() < 2:
			continue
		# A pair of elements reacts both ways: the other row's element puts the status on.
		var first: StringName = (pair[1] as ReactionRow).element_id
		out.append(_reaction(pair[0] as ReactionRow, first, false))
		out.append(_reaction(pair[0] as ReactionRow, first, true))
	return out


## Four wizards in a column, all aiming at the first imp, each casting the same cards twice
## (staffs B6b): a shot's look is told apart by its player at 1x (pillar 4), and a crowd of
## looked shots is where the spark pool thins the trails first.
static func _four_players(cards: Array, id: String, title: String) -> Dictionary:
	var casts: Array[Dictionary] = []
	for round_index in FOUR_PLAYER_ROUNDS:
		for player in 4:
			var entry: Dictionary = _cast(player, 0, cards, float(round_index) * FOUR_PLAYER_GAP)
			entry["origin"] = FOUR_ORIGINS[player]
			entry["aim"] = (SPREAD_IMPS[0] - FOUR_ORIGINS[player]).normalized()
			casts.append(entry)
	return _scenario(id, "combo", title, SPREAD_IMPS, casts, FOUR_PLAYER_SECONDS)


## The combo rows of the catalogue, one file each (empty when none can be read).
static func read_combos() -> Array:
	return ComboFiles.read_all()


static var _id_regex: RegEx = null


## True when `id` is a folder name the pipeline accepts.
static func valid_id(id: String) -> bool:
	if _id_regex == null:
		_id_regex = RegEx.new()
		_id_regex.compile(ID_PATTERN)
	return _id_regex.search(id) != null


static func _combo(combo: Dictionary) -> Dictionary:
	var imps: Array[Vector2] = []
	for at: Array in combo.get("imps", []):
		imps.append(Vector2(float(at[0]), float(at[1])))
	var casts: Array[Dictionary] = []
	for entry: Dictionary in combo.get("casts", []):
		var made: Dictionary = _cast(int(entry.get("player", 0)), int(entry["staff"]), entry["cards"] as Array, float(entry.get("at", 0.0)))
		var dir: Array = entry.get("dir", [1, 0])
		var aim: Vector2 = Vector2(float(dir[0]), float(dir[1]))
		if not aim.is_zero_approx():
			made["aim"] = aim.normalized()
		casts.append(made)
	var scenario: Dictionary = _scenario("combo_" + str(combo["id"]), "combo", str(combo.get("name", combo["id"])), imps, casts, float(combo.get("seconds", 1.0)))
	var mates: Array[Dictionary] = []
	for mate: Array in combo.get("mates", []):
		mates.append({"at": Vector2(float(mate[0]), float(mate[1])), "player": int(mate[2])})
	scenario["mates"] = mates
	var walks: Array[Dictionary] = []
	for walk: Array in combo.get("walks", []):
		walks.append({"at": float(walk[0]), "player": 0, "to": Vector2(float(walk[1]), float(walk[2]))})
	scenario["walks"] = walks
	return scenario


## Whether `card` does something only with an infusion on its carrier (false for none).
static func _needs_infusion(card: ModifierBase) -> bool:
	var rule: Dictionary = ModifierBase.RULES.get(card.behaviour, {}) if card != null else {}
	return bool((rule.get("needs", {}) as Dictionary).get("infused", false))


## Two elements of `table` that react with each other, what a card that needs an infusion has on its bolt, so one that
## does something with a reaction has one (none: no reaction goes both ways).
static func _reacting(table: ReactionTable) -> Array:
	for row: ReactionRow in table.rows:
		for other: ReactionRow in table.rows:
			if other != row and other.reaction_id == row.reaction_id:
				return [other.element_id, row.element_id]
	return []


## `infusions`: the elements a card that needs one has on its bolt.
static func _component(id: StringName, kind: StringName, title: String, infusions: Array = []) -> Dictionary:
	# The card on a bolt: alone for a carrier, before the bolt for the others; a trigger fires a
	# nova (with the card its event needs on the bolt: a shield to block, an infusion to react),
	# a multicast pulls three bolts, a copy card copies the fire bolt before it.
	var cards: Array = [id] + infusions + [&"bolt"]
	match kind:
		&"carrier":
			cards = [id]
		&"trigger":
			cards = [id, &"bolt", &"nova", &"bolt"]
			if TRIGGER_NEEDS.has(id):
				cards.insert(1, TRIGGER_NEEDS[id])
		&"multicast":
			cards = [id, &"bolt", &"bolt", &"bolt"]
		&"copy":
			cards = [&"fire", &"bolt", id]
	if OWN_ROWS.has(id):
		cards = (OWN_ROWS[id] as Array).duplicate()
	var casts: Array[Dictionary] = [_cast(0, 0, cards, 0.0)]
	var named: String = pipeline_kind(kind)
	return _scenario("%s_%s" % [named, id], named, title if title != "" else String(id), SPREAD_IMPS, casts, COMPONENT_SECONDS)


## The clip pipeline's name of the card kind `kind` (`PIPELINE_KINDS`).
static func pipeline_kind(kind: StringName) -> String:
	return String(PIPELINE_KINDS.get(kind, String(kind)))


## A reaction made by two real bolts: the first (of element `first`) puts the status on, the
## second (of the row's element) sets it off. In co-op the two bolts come from two players.
static func _reaction(row: ReactionRow, first: StringName, coop: bool) -> Dictionary:
	var rows: Array = [[first, &"bolt"], [row.element_id, &"bolt"]]
	var casts: Array[Dictionary] = []
	for i in 2:
		var entry: Dictionary = _cast(i if coop else 0, i, rows[i] as Array, float(i) * REACTION_GAP)
		if coop:
			entry["origin"] = COOP_ORIGINS[i]
			entry["aim"] = (SPREAD_IMPS[0] - COOP_ORIGINS[i]).normalized()
		casts.append(entry)
	var name: String = String(row.reaction_id).capitalize()
	var id: String = "reaction_" + String(row.reaction_id) + ("_coop" if coop else "")
	return _scenario(id, "reaction", name + (" (co-op)" if coop else ""), SPREAD_IMPS, casts, REACTION_SECONDS)


static func _cast(player: int, staff: int, cards: Array, at: float) -> Dictionary:
	return {"player": player, "staff": staff, "cards": cards, "at": at, "origin": Vector2.ZERO, "aim": Vector2.RIGHT}


static func _scenario(id: String, kind: String, title: String, imps: Array[Vector2], casts: Array[Dictionary], seconds: float) -> Dictionary:
	return {"id": id, "kind": kind, "title": title, "imps": imps, "casts": casts, "seconds": clampf(seconds, 0.5, MAX_SECONDS)}
