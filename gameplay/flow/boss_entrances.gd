class_name BossEntrances
extends RefCounted
## The bosses that lie asleep or are on their way in (`EnemyBase.entrance`, `BossEntrance`): each is
## woken by the first body a player drives that comes near it, and told once it stands, when its intro
## may open. A boss its room places itself is among them (`lay_placed`), so its intro waits for the game's first
## step, behind no loading screen. Flow's state (it holds one); how far each is on its way is its body's own (`Actor.spawn_left`).

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"bodies"]
## Not state: scratch of a step.
const DERIVED: Array[StringName] = [&"_stood"]

## The bosses not standing yet, in the order they were stood.
var bodies: Array[Node] = []
## What the last `step` returned (one list, so a tick makes none).
var _stood: Array[Node] = []


## `boss` lies asleep from now on.
func lay(boss: Actor) -> void:
	boss.wait_to_enter(boss.data.entrance)
	bodies.append(boss)


## The bosses among `placed` (a room's own bodies) that do not stand yet, as `RoomContents` placed them.
func lay_placed(placed: Array[Node]) -> void:
	for body: Node in placed:
		var boss := body as Actor if is_instance_valid(body) else null
		if boss != null and boss.is_spawning() and boss.data != null and boss.data.boss:
			bodies.append(boss)


## Wake the bosses a body of `players` (null: none of a seat) is near, and take those that stand now off
## the list: they are returned, until the next step.
func step(players: Array[Node2D]) -> Array[Node]:
	_stood.clear()
	for at in range(bodies.size() - 1, -1, -1):
		var boss: Actor = bodies[at] as Actor if is_instance_valid(bodies[at]) else null
		if boss == null or not boss.is_spawning():
			bodies.remove_at(at)
			if boss != null and not boss.is_dying():
				_stood.push_front(boss)
		elif boss.spawn_waits and _someone_near(boss, players):
			boss.spawn_waits = false
	return _stood


func clear() -> void:
	bodies.clear()
	_stood.clear()


## True when a body that stands is near enough to `boss`, in its own room.
static func _someone_near(boss: Actor, players: Array[Node2D]) -> bool:
	var near: float = boss.data.entrance.near
	for body: Node2D in players:
		var player := body as Actor if is_instance_valid(body) else null
		if player == null or player.is_down() or player.is_dying() or player.room != boss.room:
			continue
		if player.place().distance_squared_to(boss.place()) <= near * near:
			return true
	return false
