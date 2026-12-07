extends "res://tests/support/suite.gd"
## Wards against foes (run loop RL7b, docs/milestones/run-loop.md, "Relics": the owner's answer P, any
## source): every enemy and boss the registry finds is played against two wizards, once plain and once
## each holding all three wards (Ember, Rime and Spark), in the content fight's world
## (tests/core/content_fight.gd: a short scripted fight, the same every run). A warded wizard never
## takes more than a plain one; a hit that hurt it was never of a warded element alone; and a foe
## whose every hurting hit on a plain wizard was of a warded element is emptied: it hurts a warded
## one not at all. Each foe's line is printed (which kits a ward empties, for the owner's balance
## read). Combat's wards go through a snapshot: a fight restored keeps them and plays on the same.
const ContentFight := preload("res://tests/core/content_fight.gd")
const Desync := preload("res://core/sim/desync.gd")

## How long each fight runs, in ticks.
const TICKS: int = 420
## The tick the snapshot of the warded fight is taken after.
const SNAPSHOT_AT: int = 150
## Every ward: Combat's bits for fire, frost and lightning.
const ALL_WARDS: int = 7
const WARDS: Array[StringName] = [&"ember_ward", &"rime_ward", &"spark_ward"]
## Health enough that no wizard is downed in a fight.
const HEALTH: float = 100000.0

var _registry: Node = null


func before_each() -> void:
	_registry = own(ContentFight.AIFixture.RegistryScript.new()) as Node
	_registry.call("scan")


func test_every_foe_against_warded_wizards() -> void:
	var foes: Array[EnemyBase] = _foes()
	check(foes.size() >= 10, "the registry's enemies and bosses: %d" % foes.size())
	var lines: PackedStringArray = []
	for data: EnemyBase in foes:
		var plain: Dictionary = _play(data, false)
		var warded: Dictionary = _play(data, true)
		var label: String = String(data.id)
		check(float(warded.lost) <= float(plain.lost) + 0.001, "%s: a warded wizard takes no more (%.1f, plain %.1f)" % [label, warded.lost, plain.lost])
		for element: StringName in (warded.hurt_by as Dictionary):
			check(not RelicBase.WARD_ELEMENTS.has(element) or bool(warded.mixed), "%s: a warded hit hurt (%s)" % [label, element])
		var every_warded: bool = float(plain.lost) > 0.0
		for element: StringName in (plain.hurt_by as Dictionary):
			every_warded = every_warded and RelicBase.WARD_ELEMENTS.has(element)
		if every_warded:
			check_equal(float(warded.lost), 0.0, "%s: every hurting hit of it is warded, so it is emptied" % label)
		var kit: String = "emptied" if float(plain.lost) > 0.0 and float(warded.lost) == 0.0 else ("not touched" if is_equal_approx(float(warded.lost), float(plain.lost)) else "weakened")
		lines.append("%s: plain %.1f %s, warded %.1f (%s)" % [label, plain.lost, _elements(plain.hurt_by), warded.lost, kit])
	print("Wards against foes (two wizards, %d ticks):\n  %s" % [TICKS, "\n  ".join(lines)])


func test_combat_s_wards_go_through_a_snapshot() -> void:
	var data := _registry.call(&"get_resource", &"enemies", &"ember_imp") as EnemyBase
	var first := ContentFight.new(root, ContentFight.ENEMY, data)
	_ward(first)
	var run := Desync.new()
	var snapshot: Snapshot = null
	for i in SNAPSHOT_AT + 60:
		first.step()
		run.capture(first.areas())
		if i == SNAPSHOT_AT:
			snapshot = Snapshot.take(first.areas(), first.world)
	first.free_all()
	check(snapshot != null and snapshot.problems.is_empty(), "the snapshot is whole: %s" % (snapshot.problems if snapshot != null else []))
	var second := ContentFight.new(root, ContentFight.ENEMY, data)
	# The fresh world's wizards hold no ward until the snapshot gives back their bags.
	for problem: String in second.restore(snapshot, SNAPSHOT_AT):
		check(false, "restored: %s" % problem)
	for body: Actor in second.fight.players:
		check_equal(second.fight.combat.wards_of(body), ALL_WARDS, "seat %d's wards asked again from its bag" % body.seat())
	var after := Desync.new()
	for i in 59:
		second.step()
		after.capture(second.areas())
	var played := Desync.new()
	played.hashes = run.hashes.slice(SNAPSHOT_AT + 1)
	check_equal(Desync.first_parting(played, after), -1, "it plays on the same")
	second.free_all()


## The enemies and bosses with a scene.
func _foes() -> Array[EnemyBase]:
	var out: Array[EnemyBase] = []
	for folder: StringName in [&"enemies", &"bosses"]:
		for data: Resource in _registry.call(&"get_all", folder):
			if data is EnemyBase and (data as EnemyBase).scene != null:
				out.append(data as EnemyBase)
	return out


## `data`'s content fight, its wizards warded or not: what they lost in all (`lost`), the elements
## of the hits that hurt them (`hurt_by`, the hit's first element: `&""` for plain) and whether a hurt
## came with a warded first element (`mixed`: a hit of several elements, the rest of it unwarded).
func _play(data: EnemyBase, warded: bool) -> Dictionary:
	var fight := ContentFight.new(root, ContentFight.ENEMY, data)
	if warded:
		_ward(fight)
	var hurt_by: Dictionary = {}
	var out: Dictionary = {"lost": 0.0, "hurt_by": hurt_by, "mixed": false}
	for body: Actor in fight.fight.players:
		body.health.max_health = HEALTH
		body.health.health = HEALTH
		body.damaged.connect(func(_by: int, amount: float, element: StringName) -> void:
			if amount > 0.0:
				hurt_by[element] = true
				out.lost = float(out.lost) + amount
				if warded and RelicBase.WARD_ELEMENTS.has(element):
					out.mixed = true)
	for i in TICKS:
		fight.step()
	fight.free_all()
	return out


## Every wizard of `fight` holds and wears the three wards (a slot each: only a worn relic wards).
func _ward(fight: ContentFight) -> void:
	for body: Actor in fight.fight.players:
		body.inventory.registry = fight.fight.registry
		body.inventory.set_relic_slots(WARDS.size())
		body.inventory.give_relics(WARDS)


static func _elements(hurt_by: Dictionary) -> String:
	var names: PackedStringArray = []
	for element: StringName in hurt_by:
		names.append(String(element) if element != &"" else "plain")
	names.sort()
	return "[%s]" % ", ".join(names)
