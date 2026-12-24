class_name RoomAdds
extends RefCounted
## The adds standing in the room (boss plan OB13, docs/milestones/boss-old-broom.md, "Phase adds and
## player-count scaling"): each add Flow stood for a body's phase (`adds_requested`), with the body
## that called it and which of its entries it is (`Phases.adds_key`), so the entry's cap counts those
## alive (`alive`) and the adds crumble when their caller dies (`orphan`, then `orphans`), but for
## those of an entry that stays (`EnemyAdds.stays`, a burst's pieces): those are forgotten as adds as
## their caller dies and fight on as the room's own enemies. Where they
## stand is worked out here too (`ring`), and which elements their caller is lent (`lent_to`). Flow's state (it holds one); the adds are also among
## Flow's enemies, so the room is cleared only when they are down.

const ActorsScript := preload("res://core/actors/actors.gd")

## Pixels between the caller's hurt shape and an add's body on the ring.
const RING_GAP: float = 10.0
## Radians each add stood before turns the next call's ring (about 137.5°, the golden angle: no two
## calls stand on the same spots).
const RING_TURN: float = 2.399963

## State as who they point at (core/sim/README.md).
const REFS: Array[StringName] = [&"adds", &"callers"]

## The adds standing, in the order they stood.
var adds: Array[Node] = []
## The body that called each (null once it died: the add crumbles).
var callers: Array[Node] = []
## Which of its caller's entries each is.
var keys: PackedInt32Array = PackedInt32Array()
## 1 for each that stays when its caller dies (`EnemyAdds.stays`), 0 for one that crumbles.
var stays: PackedByteArray = PackedByteArray()
## How many have stood in the room (the next to stand at the room's spawns takes the spawn after).
var stood: int = 0
## An add stood or went since the callers were last told of theirs (`Flow._tell_callers`).
var changed: bool = false


## The add `add` stood for `caller`'s entry `key`; with `stay`, it outlives its caller. One that lends
## its caller an element or holds it is tied to it (`Actor.tied_to`) until it falls or is let go.
func track(add: Node, caller: Node, key: int, stay: bool = false) -> void:
	adds.append(add)
	callers.append(caller)
	keys.append(key)
	stays.append(1 if stay else 0)
	stood += 1
	changed = true
	var body := add as Actor
	var by := caller as Actor
	if body != null and by != null and body.called_as != null and body.called_as.ties():
		body.tie(by.id, body.called_as.lends)
		body.show_cue(body.called_as.tied_cue)


## How many of `caller`'s entry `key` are alive (an add freed without a death told is not).
func alive(caller: Node, key: int) -> int:
	var found: int = 0
	for i in adds.size():
		if callers[i] == caller and keys[i] == key and is_instance_valid(adds[i]):
			found += 1
	return found


## The element cards `caller` is lent (`EnemyAdds.lends`): each add alive that lends lends its own, the
## first raised first, an element once however many lend it. Each with its place among them on a staff:
## its entry's in the phase (the first entry's of several that lend it), so the same adds standing
## always make the same spell, in whatever order they rose.
func lent_to(caller: Node) -> Dictionary[StringName, int]:
	var found: Dictionary[StringName, int] = {}
	for i in adds.size():
		var add := adds[i] as Actor if callers[i] == caller and is_instance_valid(adds[i]) else null
		if add == null or add.called_as == null:
			continue
		var card: StringName = add.called_as.lends
		if card != &"":
			found[card] = mini(found.get(card, keys[i]) as int, keys[i])
	return found


## True while an add has no caller (it is to crumble), or went without a death told (it is to be
## forgotten): Flow's step asks it first, so a room with no adds allocates nothing.
func has_orphans() -> bool:
	for i in adds.size():
		if callers[i] == null or not is_instance_valid(adds[i]):
			return true
	return false


## The body `body` is gone: forget it as an add, and every add it called has no caller now (one that
## stays is forgotten as an add: it is the room's own enemy from now on).
func orphan(body: Node) -> void:
	var at: int = adds.find(body)
	if at >= 0:
		_forget(at)
	for i in range(callers.size() - 1, -1, -1):
		if callers[i] != body:
			continue
		if stays[i] != 0:
			_untie(i)
			_forget(i)
		else:
			_untie(i)
			callers[i] = null


func _untie(at: int) -> void:
	var body := adds[at] as Actor if is_instance_valid(adds[at]) else null
	if body != null:
		body.tie(ActorsScript.NONE, &"")


## `caller` lets go of the adds of its entry `key`: they have no caller now, so they crumble, but for
## one that stays.
func dismiss(caller: Node, key: int) -> void:
	for i in callers.size():
		if callers[i] == caller and keys[i] == key and stays[i] == 0:
			_untie(i)
			callers[i] = null
			changed = true


## The adds whose caller is gone, in the order they stood (they crumble), and those freed without a
## death told (null: Flow forgets them).
func orphans() -> Array[Node]:
	var found: Array[Node] = []
	for i in adds.size():
		if not is_instance_valid(adds[i]):
			found.append(null)
		elif callers[i] == null:
			found.append(adds[i])
	return found


## Forget every add freed without a death told; returns how many.
func forget_gone() -> int:
	var gone: int = 0
	for i in range(adds.size() - 1, -1, -1):
		if not is_instance_valid(adds[i]):
			_forget(i)
			gone += 1
	return gone


## Every add forgotten (the room's enemies went).
func clear() -> void:
	adds.clear()
	callers.clear()
	keys.clear()
	stays.clear()
	stood = 0
	changed = false


func _forget(at: int) -> void:
	adds.remove_at(at)
	callers.remove_at(at)
	keys.remove_at(at)
	stays.remove_at(at)
	changed = true


## Pixels between a boss and a partner that stands beside it.
const BESIDE: float = 96.0


## Where the `n`-th partner of a boss at `centre` stands, of `radius`: by turns on its right and its left,
## each pair farther out, slid against the walls as the ring's adds are.
static func beside(centre: Vector2, n: int, radius: float, slide: Callable) -> Vector2:
	@warning_ignore("integer_division")
	var out: Vector2 = Vector2.RIGHT * BESIDE * float(n / 2 + 1) * (1.0 if n % 2 == 0 else -1.0)
	return slide.call(centre, out, radius) if slide.is_valid() else centre + out


## Where the `n`-th of `of` adds stands on a ring round `centre`, a caller whose hurt shape reaches
## `caller_reach`, for an add of `radius`: evenly spaced, the first turned by `turn` from straight
## down (the adds stood before, so a wave does not stand on the burst), slid out from the
## middle against the walls (`slide`, the room grid's `slide_body`), so none stands in a
## wall or a blocking prop.
static func ring(centre: Vector2, caller_reach: float, radius: float, n: int, of: int, slide: Callable, turn: int = 0) -> Vector2:
	var angle: float = TAU * float(n) / float(maxi(of, 1)) + RING_TURN * float(turn)
	var out: Vector2 = DMath.rotated(Vector2.DOWN, angle) * (caller_reach + radius + RING_GAP)
	return slide.call(centre, out, radius) if slide.is_valid() else centre + out
