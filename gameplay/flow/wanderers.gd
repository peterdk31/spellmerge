class_name Wanderers
extends RefCounted
## The enemies that belong to no place (`WanderRule`; the Shepherd): whether any comes in a fight's room, rolled as the
## room is first entered, for only then is it known how many places the run has entered. One that comes takes the place
## of ordinary foes worth its cost or a little more, never of an elite, and never of all of them: it comes with company, or
## not at all. By a rule that is `on_top` it takes nobody's place: the room's groups grow by it. Rolled by the run's chance, keyed by the room, so every machine and every replay has the same.

## The rolls of the enemy `id` are made under this and its id.
const PURPOSE: String = "wanderer_"


## Which of `registry`'s enemies come in `fight` of room `room`, in the `place`-th place entered, with `players` in
## play: put into it. True when any did.
static func join(fight: RoomFight, room: int, place: int, players: int, registry: Object, sim: Sim) -> bool:
	if fight == null or registry == null or sim == null or place < 0:
		return false
	var came: bool = false
	for enemy: EnemyBase in _of(registry):
		var rule: WanderRule = WanderSection.rule_of(sim.meta_ruling, enemy)
		if place < rule.from_place:
			continue
		for at in rule.most_for(players):
			if sim.chance(StringName(PURPOSE + enemy.id), room, at) >= (rule.share if at == 0 else rule.again):
				break
			if rule.on_top:
				_join_on_top(fight, enemy, at)
			elif not _swap_in(fight, enemy, registry):
				break
			came = true
	return came


## The enemies that wander, in id order.
static func _of(registry: Object) -> Array[EnemyBase]:
	var found: Array[EnemyBase] = []
	for item: Resource in registry.call(&"get_all", EnemyBase.FOLDERS[0]):
		var enemy := item as EnemyBase
		if enemy != null and enemy.wanders != null and enemy.scene != null:
			found.append(enemy)
	found.sort_custom(func(a: EnemyBase, b: EnemyBase) -> bool: return String(a.id) < String(b.id))
	return found


## One `enemy` joins `fight`'s first group beside its first foe, `before` of its kind already there: a group is that much
## bigger and the next comes with that much more still standing, so it holds nobody back.
static func _join_on_top(fight: RoomFight, enemy: EnemyBase, before: int) -> void:
	fight.put_in(mini(1 + before, fight.enemies.size()), enemy.id)
	if fight.group > 0:
		fight.group += enemy.cost
		fight.refill_at += enemy.cost


## One `enemy` takes the place of the last ordinary foes of `fight` worth its cost, where the first of them stood in the
## list. False, and nothing changed, where that would leave no other foe.
static func _swap_in(fight: RoomFight, enemy: EnemyBase, registry: Object) -> bool:
	var gone := PackedInt32Array()
	var freed: int = 0
	for at in range(fight.enemies.size() - 1, -1, -1):
		if freed >= enemy.cost:
			break
		var other := registry.call(&"get_resource", EnemyBase.FOLDERS[0], fight.enemies[at]) as EnemyBase
		if other != null and other.wanders == null and fight.elite_of(at) == &"":
			gone.append(at)
			freed += other.cost
	if freed < enemy.cost or gone.size() >= fight.enemies.size():
		return false
	for at in gone:
		fight.take_out(at)
	fight.put_in(gone[gone.size() - 1], enemy.id)
	return true
