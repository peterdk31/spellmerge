class_name SpellValidator
extends RefCounted
## The content validator for spell components and the reaction table (M2 part 9). It reads
## nothing from disk except the art manifest and holds no state: hand it the components
## the registry found and it returns the problems, so a test, the registry in a debug
## build and a contributor's agent all get the same answer.
##
## A problem is a Dictionary with the same four parts as `tools/check.sh`: `rule` (a short
## slug), `file` (the resource path), `field` (what is wrong in it) and `fix` (what to do).
## `format()` turns one into a line.
##
##     var problems: Array[Dictionary] = SpellValidator.check_all(
##             Registry.get_all(&"spells"), reactions, SpellValidator.load_manifest())
##     for problem in problems:
##         push_warning(SpellValidator.format(problem))
##
## What it checks, per component: `id` set and equal to the folder name; a name; an icon that
## is listed in the art manifest; every number inside `ranges()` (which keeps a component's
## `complexity` to 1-4, well inside the whole-spell budget); and the fields its kind needs (a carrier card's speed, orbit radius or ray
## length for its carrier (`Carrier.required_fields`); an element's known status and duration; a modifier's strength
## for its behaviour; a timer trigger's wind-up). Across the list: no id twice. For the
## reaction table: each row names a known status, an existing element and a real effect,
## has the numbers its effect uses, and no pair of status and element is listed twice.

## The art manifest, whose `assets[].path` lists shared art and the older icons.
const MANIFEST_PATH: String = "res://art/manifest.json"
## A card's own assets are listed in a file of this name beside them, in the same shape as
## the manifest (`{"assets": [{"path": "content/...", ...}]}`), so card PRs never edit one
## shared list (staffs A2, docs/milestones/M2-staffs.md, "Working in parallel").
const FRAGMENT_NAME: String = "assets.json"
## Where `load_manifest` looks for those files, and for the audio manifest.
const FRAGMENT_ROOTS: Array[String] = ["res://content", "res://art", "res://audio"]

## The statuses an element may put on a target. `freeze` is not here: three stacks of chill
## make it, no element sets it. `tests/content/spells/test_validators.gd` checks this list
## against the ones `gameplay/combat` implements.
const KNOWN_STATUSES: Array[StringName] = [&"burn", &"chill", &"gust", &"hex", &"static", &"soak"]

## Allowed numbers of a reaction row, {field: Vector2(min, max)}, both ends included.
const REACTION_RANGES: Dictionary = {
	"damage": Vector2(0, 200),
	"radius": Vector2(0.0, 256.0),
	"duration": Vector2(0.0, 30.0),
	"strength": Vector2(0.0, 100.0),
	"pull": Vector2(0.0, 2000.0),
	# The last effect; test_validators.gd fails when an effect is added after it.
	"effect": Vector2(0, ReactionRow.Effect.CONDUCT),
}


## The `path` of every asset in the manifest at `path` and in every `assets.json` (and
## `manifest.json`) under `fragment_roots`, as {path: true}. Files that are missing or are not
## a manifest add nothing, so an icon listed nowhere reports as unlisted.
static func load_manifest(path: String = MANIFEST_PATH, fragment_roots: Array[String] = FRAGMENT_ROOTS) -> Dictionary:
	var listed: Dictionary = {}
	_add_listed(path, listed)
	for root in fragment_roots:
		var folders: Array[String] = [root]
		while not folders.is_empty():
			var folder: String = folders.pop_back()
			for sub: String in DirAccess.get_directories_at(folder):
				folders.append(folder.path_join(sub))
			for file_name: String in DirAccess.get_files_at(folder):
				if file_name == FRAGMENT_NAME or file_name == "manifest.json":
					_add_listed(folder.path_join(file_name), listed)
	return listed


## `problems`, less the icons listed nowhere where the lists are not there to read (`packed` false): a
## shipped export leaves them out (export_presets.cfg), and one made with debug checks its cards too.
static func without_lists(problems: Array[Dictionary], packed: bool) -> Array[Dictionary]:
	if packed:
		return problems
	return problems.filter(func(problem: Dictionary) -> bool: return problem.get("rule", "") != "icon-manifest")


## Adds the `path` of every asset listed in the manifest file `file` to `listed`.
static func _add_listed(file: String, listed: Dictionary) -> void:
	if not FileAccess.file_exists(file):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not (parsed is Dictionary):
		return
	var assets: Variant = (parsed as Dictionary).get("assets")
	if not (assets is Array):
		return
	for asset: Variant in assets:
		if asset is Dictionary and (asset as Dictionary).get("path") is String:
			listed[(asset as Dictionary)["path"]] = true


## Every problem in `resources` (resources that are not spell components are skipped), in `reactions` (null skips the table), and in the duplicate
## ids the registry reported while scanning (`duplicates`: one line each, naming the id and
## both files).
static func check_all(resources: Array[Resource], reactions: ReactionTable, manifest: Dictionary, duplicates: PackedStringArray = PackedStringArray()) -> Array[Dictionary]:
	var components: Array[SpellComponent] = []
	for resource in resources:
		if resource is SpellComponent:
			components.append(resource as SpellComponent)
	var problems: Array[Dictionary] = check_components(components, manifest)
	for duplicate in duplicates:
		problems.append(_problem("unique-id", "content/spells", "id", "Duplicate id (%s). Ids are unique across carrier cards, elements, modifiers and triggers; rename one." % duplicate))
	if reactions != null:
		var element_ids: Array[StringName] = []
		for component in components:
			if component is ElementBase and component.id != &"":
				element_ids.append(component.id)
		problems.append_array(check_reactions(reactions, element_ids))
	return problems


## The problems of each component and the ids used twice in the list. The registry keeps
## only the first file per id, so in the game duplicates arrive through `check_all`'s
## `duplicates` instead; this check is for a list that holds both.
static func check_components(components: Array[SpellComponent], manifest: Dictionary) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var seen: Dictionary = {}
	for component in components:
		problems.append_array(check_component(component, manifest))
		if component.id == &"":
			continue
		if seen.has(component.id):
			problems.append(_problem("unique-id", component.resource_path, "id", "'%s' is also the id of %s. Ids are unique across all four kinds; rename one." % [component.id, seen[component.id]]))
		else:
			seen[component.id] = component.resource_path
	return problems


## The problems of one component on its own.
static func check_component(component: SpellComponent, manifest: Dictionary) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var file: String = component.resource_path
	var folder: String = file.get_base_dir().get_file()
	if component.id == &"":
		problems.append(_problem("required-field", file, "id", "Set `id` to the folder name ('%s')." % folder))
	elif String(component.id) != folder:
		problems.append(_problem("id-folder", file, "id", "`id` is '%s' but the folder is '%s'. Rename one so they match." % [component.id, folder]))
	if component.display_name.strip_edges() == "":
		problems.append(_problem("required-field", file, "display_name", "Give it a name for the builder, for example \"Frost\"."))
	if component.icon == null:
		problems.append(_problem("icon", file, "icon", "Add its icons to the folder: `icon@2x.svg` (32 by 32 art pixels, 16 world units at 2x detail) as `icon`, and `icon.svg` (16 by 16) as `icon_small` for the HUD's small cells (content/spells/README.md)."))
	else:
		var icon_path: String = component.icon.resource_path
		if icon_path == "" or not manifest.has(icon_path.trim_prefix("res://")):
			problems.append(_problem("icon-manifest", file, "icon", "Add a line for '%s' to the assets.json beside it (path, origin, author, license; the same shape as art/manifest.json)." % icon_path.trim_prefix("res://")))
	if component.icon_small != null:
		var small_path: String = component.icon_small.resource_path
		if small_path == "" or not manifest.has(small_path.trim_prefix("res://")):
			problems.append(_problem("icon-manifest", file, "icon_small", "Add a line for '%s' to the assets.json beside it (path, origin, author, license; the same shape as art/manifest.json)." % small_path.trim_prefix("res://")))
	for line in component.range_problems():
		var field: String = line.get_slice(":", 0)
		problems.append(_problem("range", file, field, "%s. Change it to a value inside the range (documented next to the field)." % line))
	for rule: CardLevel in component.levels:
		# What its level improves (run loop RL6c): a number it has, raised or multiplied.
		var lines: PackedStringArray = rule.problems(component) if rule != null else PackedStringArray(["levels: an empty level rule."])
		for line in lines:
			problems.append(_problem("levels", file, "levels", "%s Fix the rule in its `levels` (core/base/card_level.gd)." % line))
	if component is CarrierCard:
		problems.append_array(_check_carrier(component as CarrierCard))
	elif component is ElementBase:
		problems.append_array(_check_element(component as ElementBase))
	elif component is ModifierBase:
		problems.append_array(_check_modifier(component as ModifierBase))
	elif component is TriggerBase:
		problems.append_array(_check_trigger(component as TriggerBase))
	return problems


## The problems of one staff (`StaffBase`, staffs A3): an `id` equal to its folder, a name,
## and every number inside its `ranges()`. With `kinds` (a card id to its kind) its built-in cards are checked against
## the cards there are too (`StaffBase.built_in`, `CardGraft.problems`).
static func check_staff(staff: StaffBase, kinds: Dictionary = {}) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var file: String = staff.resource_path
	var folder: String = file.get_base_dir().get_file()
	if staff.id == &"":
		problems.append(_problem("required-field", file, "id", "Set `id` to the folder name ('%s')." % folder))
	elif file != "" and String(staff.id) != folder:
		problems.append(_problem("id-folder", file, "id", "`id` is '%s' but the folder is '%s'. Rename one so they match." % [staff.id, folder]))
	if staff.display_name.strip_edges() == "":
		problems.append(_problem("required-field", file, "display_name", "Give it a name for the builder, for example \"Starter staff\"."))
	for line in staff.range_problems():
		problems.append(_problem("range", file, line.get_slice(":", 0), "%s. Change it to a value inside the range (documented next to the field)." % line))
	for graft: CardGraft in staff.built_in:
		if graft == null:
			problems.append(_problem("built-in", file, "built_in", "An empty built-in card. Remove it or name its card."))
		elif graft.again:
			problems.append(_problem("built-in", file, "built_in", "'%s' casts the spell again: that is a sigil's to do (SigilBase.grafts), a staff has cards built in only." % graft.card))
		elif not kinds.is_empty():
			for line in graft.problems("The staff '%s'" % staff.id, kinds):
				problems.append(_problem("built-in", file, "built_in", line))
	if staff.face != null:
		for line in staff.face.problems():
			problems.append(_problem("face-art", file, "face", "Its face sheets cannot be drawn: %s Fix the sheets or the frame size." % line))
	return problems


## The problems of the reaction table's rows. `element_ids` are the ids of the elements
## that exist.
static func check_reactions(table: ReactionTable, element_ids: Array[StringName]) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var file: String = table.resource_path
	var pairs: Dictionary = {}
	for i in table.rows.size():
		var row: ReactionRow = table.rows[i]
		var where: String = "rows[%d]" % i
		if row == null:
			problems.append(_problem("reaction-row", file, where, "The row is empty. Remove it or fill it in."))
			continue
		if row.reaction_id == &"":
			problems.append(_problem("required-field", file, where + ".reaction_id", "Name the reaction, for example &\"shatter\"."))
		else:
			where = "%s (%s)" % [where, row.reaction_id]
		if row.display_name.strip_edges() == "":
			problems.append(_problem("required-field", file, where + ".display_name", "Give the reaction a name for the builder."))
		if not KNOWN_STATUSES.has(row.status_id):
			problems.append(_problem("unknown-status", file, where + ".status_id", "'%s' is not a status combat knows. Use one of: %s." % [row.status_id, _join(KNOWN_STATUSES)]))
		if not element_ids.has(row.element_id):
			problems.append(_problem("reaction-element", file, where + ".element_id", "No element has the id '%s'. Use an element's id or add the element." % row.element_id))
		var pair: String = "%s+%s" % [row.status_id, row.element_id]
		if pairs.has(pair):
			problems.append(_problem("reaction-pair", file, where, "Status '%s' and element '%s' already react in %s. A pair has one row." % [row.status_id, row.element_id, pairs[pair]]))
		else:
			pairs[pair] = "rows[%d]" % i
		for field: String in REACTION_RANGES:
			var bounds: Vector2 = REACTION_RANGES[field]
			var value: float = float(row.get(field))
			if value < bounds.x or value > bounds.y:
				var rule: String = "unknown-effect" if field == "effect" else "range"
				problems.append(_problem(rule, file, "%s.%s" % [where, field], "%s: %s is outside [%s, %s]. Change it." % [field, str(row.get(field)), str(bounds.x), str(bounds.y)]))
		problems.append_array(_check_row_effect(row, file, where))
	return problems


## One line for a problem: "rule: file: field: fix".
static func format(problem: Dictionary) -> String:
	return "%s: %s: %s: %s" % [problem["rule"], problem["file"], problem["field"], problem["fix"]]


static func _check_carrier(carrier_card: CarrierCard) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var file: String = carrier_card.resource_path
	problems.append_array(_check_pose(carrier_card, file))
	for line: String in carrier_card.look_problems():
		problems.append(_problem("look", file, "look_shader", line))
	for line: String in carrier_card.move_problems():
		problems.append(_problem("move", file, "wizard_move", line))
	if carrier_card.wizard_move != null and carrier_card.wizard_move.wizard_move == null:
		for line: String in carrier_card.wizard_move.range_problems():
			problems.append(_problem("range", file, "wizard_move", "%s. Change it to a value inside the range (documented next to the field)." % line))
		problems.append_array(_check_carrier(carrier_card.wizard_move))
	var carrier: Carrier = Carriers.of(carrier_card.carrier)
	if not Carriers.exists(carrier_card.carrier):
		problems.append(_problem("unknown-carrier", file, "carrier", "`%s` is no carrier: use one of %s (core/spells/carriers/)." % [carrier_card.carrier, ", ".join(Carriers.ids())]))
	var required: Dictionary = carrier.required_fields()
	for field: String in required:
		var value: Variant = carrier_card.get(field)
		# A number over 0, or a resource of its own (what a hit turns a body into).
		if value == null or (not value is Object and float(value) <= 0.0):
			problems.append(_problem("required-field", file, field, str(required[field])))
	return problems


## A carrier's `staff_pose` (CarrierCard): every key a dictionary of known names, a known phase, ease
## and mood, its time inside its phase and not before the key before it, every channel in range,
## `land` only on a carrier that strikes a point to land on (`Carrier.strikes_point`), and `form`
## only with a `staff_form` to turn into, one of `CarrierCard.STAFF_FORMS`.
static func _check_pose(carrier_card: CarrierCard, file: String) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var allowed: Array[String] = ["phase", "at", "ease", "mood"]
	allowed.append_array(CarrierCard.POSE_CHANNELS)
	var last: Vector2 = Vector2.ZERO
	for n in carrier_card.staff_pose.size():
		var key: Dictionary = carrier_card.staff_pose[n]
		for name: Variant in key.keys():
			if not allowed.has(str(name)):
				problems.append(_problem("pose", file, "staff_pose", "Key %d: `%s` is not a pose name (%s)." % [n, name, ", ".join(PackedStringArray(allowed))]))
		var phase: String = str(key.get("phase", ""))
		if not CarrierCard.POSE_PHASES.has(phase):
			problems.append(_problem("pose", file, "staff_pose", "Key %d: its `phase` is one of %s." % [n, ", ".join(PackedStringArray(CarrierCard.POSE_PHASES.keys()))]))
			continue
		var at: float = float(key.get("at", 0.0))
		var place: int = CarrierCard.POSE_PHASES[phase]
		var fraction: bool = phase == "wind" or phase == "strike"
		if at < 0.0 or (fraction and at > 1.0) or Vector2(place, at) < last:
			problems.append(_problem("pose", file, "staff_pose", "Key %d: `at` is 0 to 1 in the wind-up and strike, seconds in the hold and after, and never before the key before it." % n))
		last = Vector2(place, at)
		if not CarrierCard.POSE_EASES.has(str(key.get("ease", "inout"))):
			problems.append(_problem("pose", file, "staff_pose", "Key %d: its `ease` is one of %s." % [n, ", ".join(PackedStringArray(CarrierCard.POSE_EASES.keys()))]))
		if key.has("mood") and not CarrierCard.POSE_MOODS.has(StringName(str(key["mood"]))):
			problems.append(_problem("pose", file, "staff_pose", "Key %d: its `mood` is one of %s." % [n, ", ".join(PackedStringArray(CarrierCard.POSE_MOODS))]))
		for channel: String in CarrierCard.POSE_CHANNELS:
			var range_of: Vector2 = CarrierCard.POSE_RANGES[channel]
			var value: float = float(key.get(channel, 0.0))
			if value < range_of.x or value > range_of.y:
				problems.append(_problem("pose", file, "staff_pose", "Key %d: `%s` %s is outside %s to %s." % [n, channel, value, range_of.x, range_of.y]))
		if float(key.get("land", 0.0)) > 0.0 and not Carriers.of(carrier_card.carrier).strikes_point():
			problems.append(_problem("pose", file, "staff_pose", "Key %d: `land` puts the tip on the point the carrier strikes, and `%s` strikes none (`Carrier.strikes_point`, core/spells/carriers/)." % [n, carrier_card.carrier]))
		if float(key.get("form", 0.0)) > 0.0 and carrier_card.staff_form == &"":
			problems.append(_problem("pose", file, "staff_form", "Key %d: `form` turns the staff into its card's `staff_form`, and it names none (one of %s)." % [n, ", ".join(PackedStringArray(CarrierCard.STAFF_FORMS))]))
	if carrier_card.staff_form != &"" and not CarrierCard.STAFF_FORMS.has(carrier_card.staff_form):
		problems.append(_problem("pose", file, "staff_form", "`%s` is not a staff form (one of %s)." % [carrier_card.staff_form, ", ".join(PackedStringArray(CarrierCard.STAFF_FORMS))]))
	return problems


static func _check_element(element: ElementBase) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	var file: String = element.resource_path
	if element.status_id != &"":
		if not KNOWN_STATUSES.has(element.status_id):
			problems.append(_problem("unknown-status", file, "status_id", "'%s' is not a status combat knows. Use one of: %s, or leave it empty." % [element.status_id, _join(KNOWN_STATUSES)]))
		if element.status_duration <= 0.0:
			problems.append(_problem("required-field", file, "status_duration", "An element with a status needs a `status_duration` above 0, or it does nothing."))
	return problems


static func _check_modifier(modifier: ModifierBase) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	if modifier.behaviour_id != &"" and modifier.behaviour_strength <= 0.0:
		problems.append(_problem("required-field", modifier.resource_path, "behaviour_strength", "A behaviour needs a `behaviour_strength` above 0 (what it means is next to the behaviour in core/base/modifier_base.gd; 1 where it means nothing)."))
	if modifier.behaviour == ModifierBase.Behaviour.HOMING and modifier.behaviour_reach <= 0.0:
		problems.append(_problem("required-field", modifier.resource_path, "behaviour_reach", "A HOMING modifier needs a `behaviour_reach` above 0: how many pixels round a shot it looks for a target."))
	return problems


static func _check_trigger(trigger: TriggerBase) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	if trigger.event == TriggerBase.Event.TIMER and not trigger.wind_up > 0.0:
		problems.append(_problem("required-field", trigger.resource_path, "wind_up", "A TIMER trigger needs a `wind_up` above 0 seconds: its tick (it fires at most once a physics step)."))
	elif trigger.event == TriggerBase.Event.TIMER:
		# Its tick at every level (its own `levels` may shorten it: `CardLevels`) stays above 0 too.
		for level in range(CardLevels.FIRST + 1, CardLevels.TOP + 1):
			var at: float = (CardLevels.leveled(trigger, level) as TriggerBase).wind_up
			if not at > 0.0:
				problems.append(_problem("levels", trigger.resource_path, "levels", "A TIMER trigger's `wind_up` is %s s at level %d; its tick must stay above 0 seconds at every level. Shorten it less in its `levels` (core/base/card_level.gd)." % [at, level]))
	return problems


static func _check_row_effect(row: ReactionRow, file: String, where: String) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	match row.effect:
		ReactionRow.Effect.BURST, ReactionRow.Effect.SPREAD, ReactionRow.Effect.CONDUCT:
			if row.radius <= 0.0:
				problems.append(_problem("required-field", file, where + ".radius", "This effect works in a circle: set `radius` above 0."))
		ReactionRow.Effect.CONSUME:
			if row.damage <= 0:
				problems.append(_problem("required-field", file, where + ".damage", "CONSUME deals bonus damage: set `damage` above 0."))
		ReactionRow.Effect.EXTEND:
			if row.duration <= 0.0:
				problems.append(_problem("required-field", file, where + ".duration", "EXTEND lengthens the status: set `duration` above 0."))
		ReactionRow.Effect.FREEZE:
			if row.duration <= 0.0:
				problems.append(_problem("required-field", file, where + ".duration", "FREEZE freezes for a time: set `duration` above 0."))
		ReactionRow.Effect.CONDUCT:
			if row.damage <= 0:
				problems.append(_problem("required-field", file, where + ".damage", "CONDUCT strikes the soaked bodies: set `damage` above 0."))
	return problems


static func _problem(rule: String, file: String, field: String, fix: String) -> Dictionary:
	return {"rule": rule, "file": file, "field": field, "fix": fix}


static func _join(names: Array[StringName]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for name in names:
		parts.append(String(name))
	return ", ".join(parts)


## Problems in the descriptions of these cards (`SpellComponent.description`, the builder's line,
## in the card's own `.tres`): one with none (`missing-lore`, which only warns: docs/DECISIONS.md,
## a card PR is not blocked by its words), and one that is not a short line
## (`StoryValidator.check_line`).
static func check_descriptions(cards: Array[SpellComponent]) -> Array[Dictionary]:
	var problems: Array[Dictionary] = []
	for card: SpellComponent in cards:
		if card.description.is_empty():
			problems.append(_problem("missing-lore", card.resource_path, "description", "Add a description for the component `%s`: one line, at most %d characters." % [card.id, StoryValidator.MAX_DESCRIPTION_CHARS]))
		else:
			problems.append_array(StoryValidator.check_line(card.resource_path, "description", card.description, StoryValidator.MAX_DESCRIPTION_CHARS))
	return problems
