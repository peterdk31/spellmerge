extends "res://tests/support/suite.gd"
## What every enemy and boss of the game resists and is weak to (docs/milestones/resistances.md, "The
## table"), read from the registry, so new content is held to it by itself: an ordinary enemy resists at
## most 0.5 and is weak by at most 0.5, a boss resists at most 0.6 (but the last one's frost); nothing
## resists all three much (nobody meets a foe their staff can't hurt), most ordinary enemies have nothing,
## and a body's numbers are the same through all its phases, so what a player found out stays true.
const RegistryScript := preload("res://core/registry/registry.gd")

const MOST_ORDINARY: float = 0.5
const MOST_BOSS: float = 0.6
const MOST_WEAK: float = 0.5
## No body resists the three together by more than this.
const MOST_TOGETHER: float = 1.0
## The one no ice holds (the owner's "Leave it!": nothing stops him).
const UNFROZEN: StringName = &"wizard"


static func _of(stats: ActorStats) -> PackedFloat32Array:
	return PackedFloat32Array([stats.resist_fire, stats.resist_frost, stats.resist_lightning]) if stats != null else PackedFloat32Array([0.0, 0.0, 0.0])


func _all(folder: StringName) -> Array[EnemyBase]:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var found: Array[EnemyBase] = []
	for item: Resource in registry.get_all(folder):
		var data := item as EnemyBase
		if data != null:
			found.append(data)
	return found


func test_every_number_is_within_its_bounds() -> void:
	for folder: StringName in [&"enemies", &"bosses"]:
		var foes: Array[EnemyBase] = _all(folder)
		check(foes.size() >= 10, "%s: found" % folder)
		var most: float = MOST_BOSS if folder == &"bosses" else MOST_ORDINARY
		for data: EnemyBase in foes:
			var shares: PackedFloat32Array = _of(data.stats)
			var together: float = 0.0
			for at in shares.size():
				var top: float = 1.0 if data.id == UNFROZEN and ActorStats.ELEMENTS[at] == &"frost" else most
				check(shares[at] <= top + 0.0001 and shares[at] >= -MOST_WEAK - 0.0001, "%s: %s %s is within %s" % [data.id, ActorStats.ELEMENTS[at], shares[at], top])
				together += maxf(shares[at], 0.0)
			check(together <= MOST_TOGETHER + 0.0001, "%s: resists %s together" % [data.id, together])


func test_a_bodys_numbers_stay_through_its_phases() -> void:
	for folder: StringName in [&"enemies", &"bosses"]:
		for data: EnemyBase in _all(folder):
			for phase: EnemyPhase in data.phases:
				if phase != null and phase.stats != null:
					check_equal(_of(phase.stats), _of(data.stats), "%s: a phase's are its own" % data.id)


func test_most_ordinary_enemies_have_none() -> void:
	var foes: Array[EnemyBase] = _all(&"enemies")
	var plain: int = 0
	for data: EnemyBase in foes:
		if _of(data.stats) == PackedFloat32Array([0.0, 0.0, 0.0]):
			plain += 1
	check(plain * 2 >= foes.size(), "%d of %d" % [plain, foes.size()])


func test_some_bosses_are_hard_to_freeze_and_some_easy() -> void:
	var hard: int = 0
	var easy: int = 0
	for data: EnemyBase in _all(&"bosses"):
		var frost: float = _of(data.stats)[1]
		hard += 1 if frost >= 0.6 else 0
		easy += 1 if data.boss and frost <= 0.0 else 0
	check(hard >= 3 and easy >= 3, "%d hard, %d easy (the owner: some are and some are not)" % [hard, easy])
