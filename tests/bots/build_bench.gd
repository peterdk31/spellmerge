extends RefCounted
## Plays the runs of the build-steering bench (tests/bots/build_odds.gd): every build and both players over the same
## seeds, under one variant of the game (build_variants.gd). The same variant, seeds, party and pool give the same records.

const Targets := preload("res://tests/bots/build_targets.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const Maps := preload("res://tests/bots/build_maps.gd")
const World := preload("res://tests/bots/build_world.gd")
const Walk := preload("res://tests/bots/build_run.gd")

var world: World = null
## The share of the coins that is picked up.
var coin_share: float = 1.0


func _init(root: Node, players: int) -> void:
	world = World.new(root, players)


func free_all() -> void:
	world.free_all()


## The records of `runs` seeds from `first`, for `targets` and both players, under `variant` with the content `meta`
## leaves. Seat 0 plays the build; the seats after it the next ones of the list.
func play(variant: Variants.Variant, meta: RunMeta, targets: Array[Targets.Target], first: int, runs: int) -> Array[Walk.Record]:
	var out: Array[Walk.Record] = []
	variant.add_content(world.registry)
	world.fresh_loot = variant.fresh_loot
	world.works_lean = variant.works_lean
	var run := Walk.new(world, Maps.new(world.registry, variant, meta, world.wizards.size()))
	run.maps.coin_share = coin_share
	for seed_value in range(first, first + runs):
		for at in targets.size():
			for steers: bool in [true, false]:
				var record: Walk.Record = run.play(seed_value, _party(targets, at), steers)
				if record != null:
					out.append(record)
		run.maps.forget(seed_value)
	variant.remove_content(world.registry)
	return out


## Every card `meta` leaves, by kind.
func cards_of(meta: RunMeta) -> Dictionary[StringName, Array]:
	var cards: RewardCards = ContentPool.of(world.registry, meta).cards()
	var out: Dictionary[StringName, Array] = {}
	for id: StringName in cards.ids:
		var kind: StringName = cards.kind_of(id)
		if not out.has(kind):
			out[kind] = []
		out[kind].append(id)
	return out


func _party(targets: Array[Targets.Target], first: int) -> Array[Targets.Target]:
	var all: Array[Targets.Target] = Targets.all()
	var from: int = all.find_custom(func(target: Targets.Target) -> bool: return target.id == targets[first].id)
	var out: Array[Targets.Target] = []
	for seat in world.wizards.size():
		out.append(all[(from + seat) % all.size()])
	return out
