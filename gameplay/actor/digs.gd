class_name Digs
extends ActorComponent
## The props a body dug (`AttackPlan.digs`, `PropDig`), by their actor ids: how many of them are there, and which are
## doors it goes under by (`BurrowMove`). The actor adds it itself for a body whose attacks dig (`AIProfile.digs_any`);
## Flow tells it of each it stood (`add`) and asks it, as the body dies, which are to be filled in. A few ids, asked only as
## an attack is drawn or made: nothing is stepped.

const ActorsScript := preload("res://core/actors/actors.gd")
## The purpose of its rolls (core/sim/README.md, "Chance").
const DOOR: StringName = &"burrow_door"
const SOUGHT: StringName = &"burrow_sought"

## State: the props and their births (`Actors.key_of`: an id is used again), the state each is filled in by, and how many doors were drawn.
var ids: PackedInt32Array = PackedInt32Array()
var keys: PackedInt64Array = PackedInt64Array()
var fills: Array[StringName] = []
var drawn: int = 0
## Which side the next is dug on (`PropDig.aside`).
var left: bool = false


## Flow stood the prop `id` for `dig`; those that are gone or filled in are forgotten.
func add(id: int, dig: PropDig) -> void:
	for at in range(ids.size() - 1, -1, -1):
		var prop: Actor = _prop(ids[at])
		if prop == null or ids[at] == id or prop.state_triggers.state_id() == fills[at]:
			if prop != null and ids[at] != id:
				_let_go(prop)
			ids.remove_at(at)
			keys.remove_at(at)
			fills.remove_at(at)
	ids.append(id)
	keys.append(actor.actors.key_of(id) if actor.actors != null else 0)
	fills.append(dig.fills)


## The body is no more: its props are nobody's.
func let_go() -> void:
	for id: int in ids:
		if _prop(id) != null:
			_let_go(_prop(id))


func _let_go(prop: Actor) -> void:
	if prop.health != null and prop.health.spared_by == actor.id:
		prop.health.spared_by = ActorsScript.NONE


## How many props of `dig` are there.
func count(dig: PropDig) -> int:
	var many: int = 0
	for id: int in ids:
		var prop: Actor = _prop(id)
		many += int(prop != null and prop.prop.id == dig.prop and dig.counts.has(prop.state_triggers.state_id()))
	return many


## Whether the prop `id` it dug is there still, in the state `state`.
func is_in(id: int, state: StringName) -> bool:
	var prop: Actor = _prop(id)
	return prop != null and prop.state_triggers.state_id() == state


## Whether the prop `id` it dug may have its turn: it is in the state `state`, with no player within `clear` of its middle.
func may_take_turn(id: int, state: StringName, clear: float) -> bool:
	return is_in(id, state) and not (clear > 0.0 and _stood_in(middle(id), clear))


func _stood_in(at: Vector2, clear: float) -> bool:
	for seat in ActorsScript.SEATS:
		var one := actor.actors.node_of(actor.actors.actor_of_seat(seat)) as Actor
		if one != null and one.is_present() and not one.is_down() and one.place().distance_squared_to(at) < clear * clear:
			return true
	return false


## The one of its props that may take a turn (`may_take_turn`) whose turn is number `turn`, round and round in the order they were dug; NONE
## with none.
func by_turn(turn: int, state: StringName, clear: float = 0.0) -> int:
	var many: int = 0
	for id: int in ids:
		many += int(may_take_turn(id, state, clear))
	if many == 0:
		return ActorsScript.NONE
	var left_over: int = posmod(turn, many)
	for id: int in ids:
		if may_take_turn(id, state, clear):
			if left_over == 0:
				return id
			left_over -= 1
	return ActorsScript.NONE


## Where the middle of the prop `id` it dug lies.
func middle(id: int) -> Vector2:
	return _prop(id).place()


## How far from the body the next prop of `dig` is looked for, with `way` the way to its target; the one after it lies on
## the other side.
func toward(way: Vector2, dig: PropDig) -> Vector2:
	left = not left
	return DMath.rotated(way.limit_length(dig.ahead), deg_to_rad(-dig.aside if left else dig.aside))


## Whether `dig` may add another with those now in play.
func may_add(dig: PropDig) -> bool:
	var players: int = 0
	for seat in ActorsScript.SEATS:
		players += int(actor.actors.home_of_seat(seat) != ActorsScript.NONE)
	return count(dig) < dig.most_with(players)


## Whether the prop `id` is a door of `move` now: in its state, with room for the body there.
func is_door(id: int, move: BurrowMove) -> bool:
	var prop: Actor = _prop(id)
	if prop == null or prop.state_triggers.state_id() != move.door or prop.room != actor.room or actor.projectiles == null:
		return false
	return not actor.projectiles.grid().circle_blocked(prop.place() + move.beside, actor.wall_radius(), true)


## Whether there are doors enough to go under by `move`.
func may_go(move: BurrowMove) -> bool:
	var doors: int = 0
	for id: int in ids:
		doors += int(is_door(id, move))
	return doors >= move.least_doors


## Where the door `id` lets the body down and up.
func spot(id: int, move: BurrowMove) -> Vector2:
	return _prop(id).place() + move.beside


## The door of `move` nearest to the body, or NONE.
func nearest(move: BurrowMove) -> int:
	var best: int = ActorsScript.NONE
	var least: float = INF
	for id: int in ids:
		if is_door(id, move):
			var far: float = spot(id, move).distance_squared_to(actor.place())
			if far < least:
				least = far
				best = id
	return best


## A door of `move` by a roll, or the nearest to a player who is drawn (`BurrowMove.seeks`), another than `but` unless it
## is the only one; NONE with none.
func draw(move: BurrowMove, but: int) -> int:
	var doors := PackedInt32Array()
	for id: int in ids:
		if id != but and is_door(id, move):
			doors.append(id)
	if doors.is_empty():
		return but if but != ActorsScript.NONE and is_door(but, move) else ActorsScript.NONE
	drawn += 1
	var game: Sim = actor.sim if actor.sim != null else Sim.found(actor)
	if move.seeks:
		var sought: Actor = _a_player(game)
		if sought != null:
			return _nearest_to(doors, sought.place(), move)
	return doors[game.chance_int(DOOR, actor.actors.key_of(actor.id), drawn, doors.size()) if game != null else 0]


## The door of `doors` nearest to `at`.
func _nearest_to(doors: PackedInt32Array, at: Vector2, move: BurrowMove) -> int:
	var best: int = doors[0]
	for id in doors:
		if spot(id, move).distance_squared_to(at) < spot(best, move).distance_squared_to(at):
			best = id
	return best


## The body a player drives in its room, one of them by a roll; null with none.
func _a_player(game: Sim) -> Actor:
	var found: Array[Actor] = []
	for seat in ActorsScript.SEATS:
		var one := actor.actors.node_of(actor.actors.actor_of_seat(seat)) as Actor
		if one != null and one.is_present() and not one.is_down() and one.room == actor.room:
			found.append(one)
	if found.is_empty():
		return null
	return found[game.chance_int(SOUGHT, actor.actors.key_of(actor.id), drawn, found.size()) if game != null else 0]


## The prop `id` it dug, or null once that is gone.
func _prop(id: int) -> Actor:
	var at: int = ids.find(id)
	if at < 0 or actor.actors == null or keys[at] != actor.actors.key_of(id):
		return null
	var prop := actor.actors.node_of(id) as Actor
	return prop if prop != null and prop.prop != null and prop.state_triggers != null and not prop.is_dying() else null
