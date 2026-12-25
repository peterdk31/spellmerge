extends "res://tests/support/suite.gd"
## Flower beds under a fight (CG1, docs/milestones/castle-gardens.md): every carrier the registry finds,
## cast by a wizard and by an enemy over fire, frost and lightning beds, plays the same twice and through a
## snapshot (tests/core/test_content_determinism.gd does the same on grass): the beds' states, what each spell
## in the world took of them and what is left on the bodies.
##
## The runner plays it in processes side by side (tests/support/suite.gd, "shards"):
# unit-test-shards: 4

const ContentFight := preload("res://tests/core/content_fight.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const BEDS: Array[CoverKind] = [preload("res://content/cover/fire_bed/fire_bed.tres"), preload("res://content/cover/frost_bed/frost_bed.tres"), preload("res://content/cover/lightning_bed/lightning_bed.tres")]
const TICKS: int = 150
const SNAPSHOT_FROM: int = 40
const SNAPSHOT_TO: int = 100
const PARTS: int = 4


func test_every_carrier_over_beds_plays_the_same_01() -> void:
	_part(0)


func test_every_carrier_over_beds_plays_the_same_02() -> void:
	_part(1)


func test_every_carrier_over_beds_plays_the_same_03() -> void:
	_part(2)


func test_every_carrier_over_beds_plays_the_same_04() -> void:
	_part(3)


func _part(part: int) -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var at: int = 0
	for card: Resource in registry.get_all(&"spells"):
		if card is CarrierCard:
			if at % PARTS == part:
				_check(card as CarrierCard)
			at += 1
	check(at >= 20, "it finds the carriers (%d)" % at)


func _check(card: CarrierCard) -> void:
	var at: int = SNAPSHOT_FROM + posmod(hash(String(card.id)), SNAPSHOT_TO - SNAPSHOT_FROM)
	var played: Array = _play(card, at)
	var snapshot: Snapshot = played[1]
	check(int(played[2]) > 0, "%s: the beds lent something in this fight" % card.id)
	for problem in snapshot.problems:
		check(false, "%s, its snapshot: %s" % [card.id, problem])
	var tick: int = Desync.first_parting(played[0], _play(card, at)[0])
	if tick >= 0:
		check(false, "%s played twice: %s" % [card.id, Desync.compare(_play(card, at, tick)[0], _play(card, at, tick)[0])])
	var after := Desync.new()
	after.hashes = (played[0] as Desync).hashes.slice(at + 1)
	tick = Desync.first_parting(after, _resume(card, snapshot, at))
	if tick < 0:
		return
	var kept: Desync = _play(card, at, at + 1 + tick)[0]
	kept.hashes = kept.hashes.slice(at + 1)
	kept.keep_tick = tick
	check(false, "%s restored from tick %d parts %d ticks after: %s" % [card.id, at, tick + 1, Desync.compare(kept, _resume(card, snapshot, at, tick))])


func _fight(card: CarrierCard) -> ContentFight:
	return ContentFight.new(root, ContentFight.CARD, card, 2, [], BEDS)


## [the hashes (tick `keep`'s leaves kept), the snapshot after tick `at`, how many spells and hits the beds made (of any card: tests/core/test_spell_beds.gd has each carrier)].
func _play(card: CarrierCard, at: int, keep: int = -1) -> Array:
	var fight: ContentFight = _fight(card)
	var run := Desync.new(keep)
	var snapshot: Snapshot = null
	for i in TICKS:
		fight.step()
		run.capture(fight.areas())
		if i == at:
			snapshot = Snapshot.take(fight.areas(), fight.world)
	var made: int = fight.fight.spells._beds._lent.size() + fight.fight.spells._beds._hits.size()
	fight.free_all()
	return [run, snapshot, made]


func _resume(card: CarrierCard, snapshot: Snapshot, at: int, keep: int = -1) -> Desync:
	var fight: ContentFight = _fight(card)
	for problem in fight.restore(snapshot, at):
		check(false, "%s restored: %s" % [card.id, problem])
	var run := Desync.new(keep)
	for i in range(at + 1, TICKS):
		fight.step()
		run.capture(fight.areas())
	fight.free_all()
	return run
