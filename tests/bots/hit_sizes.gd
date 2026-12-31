extends "res://tests/support/screenshot.gd"
## How hard one hit is: what a hit of each attack of every boss takes of a wizard's health, next to the elites and the
## common foes met at the same place of a run. Read from the content, so no fight is played; not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/hit_sizes.gd -- --boss=castaway
##
## `--boss=a,b` (all of far_fights.gd's), `--rolls=N` (200: how many elites of a place are rolled). First a line for each
## place and kind of hit, then every attack of the bosses.
##
## A hit is what the spell says times what its caster's body adds (`ActorStats.power`, by phase), as Combat has it
## (`Combat._strike`). It is ONE hit: a fan whose shots strike together, or a beam that is stood in, takes it several
## times, and a burn's or a slam's own damage comes on top (`+ burn`, `+ slam`).

const Fights := preload("res://tests/bots/far_fights.gd")
const RunScript := preload("res://gameplay/run/run.gd")
## A wizard's most health with nothing bought and no potion drunk (content/wizard/base/wizard.tscn).
const HEALTH: float = 100.0
## A shot this wide (its radius) is a big one: about a wizard's body.
const BIG: float = 9.0
const KINDS: Array[String] = ["small shot", "big shot", "beam", "melee", "burst", "touch"]
const PERCENT: Array[float] = [0.5, 0.9, 1.0]

var _registry: Node = null
var _spells: Node = null


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	if not need(["Registry", "Spells"]):
		return
	_registry = root.get_node("Registry")
	_spells = root.get_node("Spells")
	var bosses := PackedStringArray(Fights.BOSSES.keys())
	var rolls: int = 200
	for arg: String in OS.get_cmdline_user_args():
		match arg.get_slice("=", 0):
			"--boss": bosses = arg.get_slice("=", 1).split(",")
			"--rolls": rolls = arg.get_slice("=", 1).to_int()
	var out := PackedStringArray(["| Place | Who | Kind | Attacks | Median % | 9 of 10 under % | Hardest % |", "|---|---|---|---|---|---|---|"])
	var each := PackedStringArray(["", "| Place | Boss | Attack | Phase | Kind | One hit % | Hits to down | Also |", "|---|---|---|---|---|---|---|---|"])
	for place in Fights.CHAMBERS.chambers.size():
		_summed(out, place, "common foes", common_hits(place))
		_summed(out, place, "elites", elite_hits(place, rolls))
		for boss in bosses:
			if int(Fights.BOSSES[StringName(boss)][0]) != place:
				continue
			var hits: Array[Dictionary] = boss_hits(StringName(boss))
			_summed(out, place, boss, hits)
			for hit in hits:
				each.append("| %d | %s | %s | %s | %s | %.0f | %d | %s |" % [place + 1, boss, hit["attack"], hit["phases"], hit["kind"], hit["share"], ceili(100.0 / maxf(hit["share"], 0.1)), hit["also"]])
	print("\n".join(out + each))


## Every hit of the boss's own attacks (its partners' too; not its adds'), the same one in several phases once.
func boss_hits(id: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var boss := _registry.call("get_resource", &"bosses", id) as EnemyBase
	var bodies: Array[EnemyBase] = [boss]
	for partner in boss.partners:
		bodies.append(_registry.call("get_resource", &"bosses", partner) as EnemyBase)
	for body in bodies:
		var staffs: Array[StaffCards] = body.staffs
		var stats: ActorStats = body.stats
		for at in body.phases.size() + 1:
			if at > 0:
				var phase: EnemyPhase = body.phases[at - 1]
				staffs = phase.staffs if not phase.staffs.is_empty() else staffs
				stats = phase.stats if phase.stats != null else stats
			for entry in staffs:
				_add(out, hits_of(entry, stats), str(at + 1))
		if body.contact_damage > 0:
			_add(out, [_hit("(touching %s)" % body.id, "touch", body.contact_damage)], "all")
	return out


## The hits of the foes that live at `place` with the staffs they come with.
func common_hits(place: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for foe: EnemyBase in _foes(place):
		for entry in foe.staffs:
			_add(out, hits_of(entry, foe.stats), "")
		if foe.contact_damage > 0:
			_add(out, [_hit("(touching %s)" % foe.id, "touch", foe.contact_damage)], "")
	return out


## The hits of the staffs `rolls` elites met halfway through `place` are rolled.
func elite_hits(place: int, rolls: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var depth: int = Fights.CHAMBERS.chambers[place].mini_boss_row
	for before in place:
		depth += Fights.CHAMBERS.chambers[before].rows
	var rules: Dictionary = RunScript.elite_rules(_registry)
	var builder: StaffBuilder = RunScript.elite_builder(_registry, (_registry.call(&"run_content") as RunContent).cards)
	var foes: Array[EnemyBase] = _foes(place)
	for at in rolls:
		var foe: EnemyBase = foes[at % foes.size()]
		for row: Array in EliteStaffs.rows_of(rules, builder, Sim.seeded(at + 1), 1, depth, 0, EliteStaffs.style_of(foe)):
			var stack: ItemStack = StaffRow.stack_of(row, _registry)
			var entry := StaffCards.new()
			entry.staff = stack.as_staff()
			entry.cards = stack.cards
			out.append_array(hits_of(entry, foe.stats))
	return out


## One hit of every spell a staff casts, the payloads' too: its attack, kind, and share of a wizard's health.
func hits_of(entry: StaffCards, stats: ActorStats) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var power: float = stats.power if stats != null else 1.0
	var compiled := _spells.call("compile_staff", entry.cards, entry.staff, stats.spell_scale if stats != null else 1.0, -1, entry.levels, [] as Array[RelicBase], true) as CompiledStaff
	for spell in compiled.nodes:
		for profile: HitProfile in [spell.hit, spell.blast_hit, spell.zap_hit, spell.fence_hit]:
			if profile == null or profile.heal > 0 or profile.damage <= 0.0 or (profile == spell.hit and not spell.has_trait(CarrierTraits.HIT)):
				continue
			var hit: Dictionary = _hit(entry.staff.display_name, kind_of(profile, spell.radius), profile.damage * power)
			var also := PackedStringArray()
			if profile.status_id == &"burn" or profile.later_status_ids.has(&"burn"):
				also.append("+ burn")
			if profile.slam > 0:
				also.append("+ slam")
			hit["also"] = " ".join(also)
			_add(out, [hit], "")
	return out


static func kind_of(profile: HitProfile, radius: float) -> String:
	match profile.kind:
		&"ray": return "beam"
		&"swing": return "melee"
		&"burst": return "burst"
	return "big shot" if radius >= BIG else "small shot"


func _foes(place: int) -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for foe: EnemyBase in _registry.call("get_all", &"enemies"):
		if foe.biomes.has(Fights.CHAMBERS.chambers[place].rules.biome):
			out.append(foe)
	return out


static func _hit(attack: String, kind: String, damage: float) -> Dictionary:
	return {"attack": attack, "kind": kind, "share": 100.0 * damage / HEALTH, "also": "", "phases": ""}


## Adds `hits` to `out`, one that is there already only by its phase.
static func _add(out: Array[Dictionary], hits: Array, phase: String) -> void:
	for hit: Dictionary in hits:
		var same: Array[Dictionary] = out.filter(func(one: Dictionary) -> bool: return one["attack"] == hit["attack"] and one["kind"] == hit["kind"] and is_equal_approx(one["share"], hit["share"]))
		if same.is_empty():
			hit["phases"] = phase
			out.append(hit)
		elif not (same[0]["phases"] as String).split(", ").has(phase):
			same[0]["phases"] += ", " + phase


static func _summed(out: PackedStringArray, place: int, who: String, hits: Array[Dictionary]) -> void:
	for kind in KINDS:
		var shares: Array = hits.filter(func(hit: Dictionary) -> bool: return hit["kind"] == kind).map(func(hit: Dictionary) -> float: return hit["share"])
		if shares.is_empty():
			continue
		shares.sort()
		var at: Array = PERCENT.map(func(part: float) -> String: return "%.0f" % shares[floori(part * (shares.size() - 1))])
		out.append("| %d | %s | %s | %d | %s |" % [place + 1, who, kind, shares.size(), " | ".join(PackedStringArray(at))])
