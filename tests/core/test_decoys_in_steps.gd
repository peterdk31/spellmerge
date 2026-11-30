extends "res://tests/support/suite.gd"
## Decoys made and ended in the tick's steps play as ones made and ended outside them (perf plan
## change 4, T4-7b): Entities puts a decoy in play with `Actor.enter_play` and takes it out with
## `leave_play`, its node joining and leaving the tree after the steps, and a decoy it frees there (its
## row reused within one tick) is gone at once for the simulation (`TreeLater.free_at_once`). The decoy
## card's fight (tests/core/content_fight.gd, its decoys spawning, ending and their rows reused) is
## played twice: each tick stepped as the Tick does (`TreeLater.holding`, `Sim.stepping`, then
## `TreeLater.run`), and stepped plainly (every change at once); they agree at every tick.
# A long file: it runs in the heavy tier, in a process of its own (tests/README.md).
# unit-test-heavy

const ContentFight := preload("res://tests/core/content_fight.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const TICKS: int = 300


func after_each() -> void:
	TreeLater.run()
	Sim.stepping = null


func _play(card: Resource, as_the_tick: bool, keep: int = -1) -> Desync:
	var fight := ContentFight.new(root, ContentFight.CARD, card, 2, [] as Array[Rect2])
	var run := Desync.new(keep)
	for i in TICKS:
		if as_the_tick:
			TreeLater.holding = true
			Sim.stepping = Sim.found(fight.entities)
			fight.step()
			Sim.stepping = null
			TreeLater.run()
		else:
			fight.step()
		run.capture(fight.areas())
	fight.free_all()
	return run


func test_decoys_made_in_the_steps_play_as_ones_made_outside_them() -> void:
	var registry := own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var card: Resource = registry.get_resource(&"spells", &"decoy")
	check(card != null, "the decoy card is found")
	if card == null:
		return
	var plain: Desync = _play(card, false)
	var stepped: Desync = _play(card, true)
	var parting: int = Desync.first_parting(plain, stepped)
	if parting >= 0:
		check(false, "the decoy fight played as the Tick does: %s" % Desync.compare(_play(card, false, parting), _play(card, true, parting)))
