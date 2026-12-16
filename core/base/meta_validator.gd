class_name MetaValidator
extends RefCounted
## The meta content's checks that need more than one file (docs/milestones/meta-progression.md, MP2):
## pure, handed what the registry found (`Registry.validate_meta`), so a test can hand it fixtures.
##
## - each entry's and deed's own `problems()`;
## - an entry's place is known (`MetaEntry.FIRST_ISLAND_PLACES` and the folk's places);
## - what is named exists: an entry's `deed` and a blueprint rule's `deed` are deeds, an entry's
##   `needs` are meta ids (entries, deeds, and the namespace's other kinds: folk);
## - the meta ids are one namespace: no id is two entries', an entry's and a deed's, or also another
##   kind's; an entry's or a deed's file is named after its id;
## - the needs make no cycle;
## - Runedust's data (MP5b): each drops file's own `problems()` (`MetaDrops`), one file a foe or a
##   biome's elites, named after its id; the rules' (`MetaRules`), one file.
##
## Nothing here switches on a kind of effect or a place: each effect checks itself
## (`MetaEffect.problems`), and places are data.


## Every problem, one line each with its fix; empty when all is well. `meta` is every resource of the
## registry's `meta` folder (entries, deeds, drops and the rules; others are not looked at), `other_ids` the ids of the
## namespace's other kinds, `places` every known place, `holders` every content resource that may
## hold a blueprint rule (a card, an item: anything with a `blueprint` property).
static func problems(meta: Array[Resource], other_ids: Array[StringName], places: Array[StringName], holders: Array[Resource]) -> PackedStringArray:
	var found := PackedStringArray()
	var entries: Array[MetaEntry] = []
	var deeds: Dictionary = {}
	# The foes and biomes' elites a drops file names (one file each), and the rules files.
	var drops_seen: Dictionary = {}
	var rules_files: int = 0
	for res: Resource in meta:
		if res is MetaEntry:
			entries.append(res as MetaEntry)
			found.append_array((res as MetaEntry).problems())
		elif res is DeedRule:
			deeds[(res as DeedRule).id] = true
			found.append_array((res as DeedRule).problems())
		elif res is MetaDrops:
			found.append_array(_drops_problems(res as MetaDrops, drops_seen))
		elif res is MetaRules:
			rules_files += 1
			found.append_array((res as MetaRules).problems())
	if rules_files > 1:
		found.append("The meta folder holds %d meta rules files: keep one (content/meta/meta_rules.tres)." % rules_files)
	var known: Dictionary = deeds.duplicate()
	for entry: MetaEntry in entries:
		if known.has(entry.id):
			found.append("The meta id '%s' is used twice (%s): meta ids are one namespace, rename one." % [entry.id, entry.resource_path])
		known[entry.id] = true
	for res: Resource in meta:
		var id: Variant = res.get("id") if (res is MetaEntry or res is DeedRule or res is MetaDrops) else null
		var file: String = res.resource_path.get_file().get_basename()
		if id != null and res.resource_path != "" and file != String(id):
			found.append("The meta id '%s' is in %s: name its file (and an entry's folder) after its id." % [id, res.resource_path])
	for other: StringName in other_ids:
		if known.has(other):
			found.append("The meta id '%s' is used twice (an entry or a deed, and another kind): meta ids are one namespace, rename one." % other)
		known[other] = true
	for entry: MetaEntry in entries:
		var owner: String = "The meta entry '%s' (%s)" % [entry.id, entry.resource_path]
		if entry.place != &"" and not places.has(entry.place):
			found.append("%s names the place '%s', which no one keeps (known: %s)." % [owner, entry.place, ", ".join(PackedStringArray(places))])
		if entry.deed != &"" and not deeds.has(entry.deed):
			found.append("%s names the deed '%s', which is not in content/meta/deeds/." % [owner, entry.deed])
		for need: StringName in entry.needs:
			if need != &"" and not known.has(need):
				found.append("%s needs '%s', which is no meta id (an entry, a deed or a folk)." % [owner, need])
	found.append_array(_cycles(entries))
	for holder: Resource in holders:
		if holder == null or not ("blueprint" in holder):
			continue
		var rule := holder.get("blueprint") as BlueprintRule
		if rule == null:
			continue
		var label: String = "'%s' (%s)" % [holder.get("id") if "id" in holder else &"", holder.resource_path]
		found.append_array(rule.problems(label))
		if rule.deed != &"" and not deeds.has(rule.deed):
			found.append("%s has a blueprint rule naming the deed '%s', which is not in content/meta/deeds/." % [label, rule.deed])
	return found


## A drops file's own problems, and one naming a foe or a biome's elites another file named first
## (`seen`: what the files before named).
static func _drops_problems(drops: MetaDrops, seen: Dictionary) -> PackedStringArray:
	var found: PackedStringArray = drops.problems()
	var whose: String = ("foe '%s'" % drops.enemy) if drops.enemy != &"" else ("elites of '%s'" % drops.elites_of)
	if drops.enemy != &"" or drops.elites_of != &"":
		if seen.has(whose):
			found.append("The drops '%s' (%s) name the %s, which '%s' names already: one file each." % [drops.id, drops.resource_path, whose, seen[whose]])
		else:
			seen[whose] = drops.id
	return found


## One line for each entry on a cycle of needs (an entry that, through its needs, needs itself).
static func _cycles(entries: Array[MetaEntry]) -> PackedStringArray:
	var by_id: Dictionary = {}
	for entry: MetaEntry in entries:
		by_id[entry.id] = entry
	var found := PackedStringArray()
	# Each entry: walk what it needs, depth first, and see whether the walk comes back to it.
	for entry: MetaEntry in entries:
		var seen: Dictionary = {}
		var stack: Array[StringName] = []
		for need: StringName in entry.needs:
			if need != entry.id:  # needing itself outright is the entry's own problem
				stack.append(need)
		while not stack.is_empty():
			var at: StringName = stack.pop_back()
			if at == entry.id:
				found.append("The meta entry '%s' (%s) needs itself through its needs: break the cycle." % [entry.id, entry.resource_path])
				break
			if seen.has(at) or not by_id.has(at):
				continue
			seen[at] = true
			stack.append_array((by_id[at] as MetaEntry).needs)
	return found
