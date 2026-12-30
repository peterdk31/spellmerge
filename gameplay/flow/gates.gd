class_name Gates
extends RefCounted
## A biome's gates and which are passed (open-world OW4, docs/milestones/open-world.md, "A. Come back
## with the right build: gates"): each room's gate and its need, as the map placed them
## (`BiomeMap.room_gates`, `room_needs`: `GateRule.GATE_KEY` needing a key, `GATE_ROCK` an element), and
## whether it was passed. Flow's state, hashed and snapshotted with the rest of its world; pure rules on
## it. Its doors are `LockDoors`' (a key door, a rock): as one opens, its room's gate is passed
## (`follow`), and **a gate passed stays passed** for the whole biome, for everyone (its need mark goes
## from the Y map; its door stays open).
##
## **The view** is told every gate and its need (`gates_shown`: as the biome begins, empty as it goes,
## `again` after a restore) and each gate as it is passed (`gate_passed(room, gate)`); never read back
## by the simulation.

const EventsScript := preload("res://core/events/events.gd")

## Not state: the bus (set by Flow).
const DERIVED: Array[StringName] = [&"events"]

## A saved run keeps (`RunKeep`, by `KeptWorld`) which gates were passed; the gates are the map's.
const SAVED: Array[StringName] = [&"passed"]
const ANEW: Array[StringName] = [&"gates", &"needs"]

var events: EventsScript = null
## Each room's gate (empty: none) and its need, by its number; 1 in `passed` once it was passed.
var gates: Array[StringName] = []
var needs: Array[StringName] = []
var passed: PackedByteArray = PackedByteArray()


## A biome's gates begin from `map` (its rows; a map with none has no gate), none passed, and the view
## told.
func begin(map: BiomeMap) -> void:
	var count: int = map.rooms() if map != null else 0
	gates.clear()
	needs.clear()
	for room in count:
		gates.append(map.gate_of(room))
		needs.append(map.need_of(room))
	passed.resize(count)
	passed.fill(0)
	tell_all(false)


## Gate `gate` stood before room `room` besides the map's own (the last place's door,
## `GateRule.GATE_BOSSES`), and the view told.
func add(room: int, gate: StringName) -> void:
	if room < 0 or room >= gates.size():
		return
	gates[room] = gate
	needs[room] = &""
	passed[room] = 0
	tell_all(false)


## No biome: no gate (the view told, when there were some).
func clear() -> void:
	var had: bool = not gates.is_empty()
	gates.clear()
	needs.clear()
	passed.resize(0)
	if had:
		tell_all(false)


## How many rooms it knows (the biome's).
func rooms() -> int:
	return gates.size()


## The gate room `room` stands behind (empty: none, or out of the biome).
func gate_of(room: int) -> StringName:
	return gates[room] if room >= 0 and room < gates.size() else &""


## What passes room `room`'s gate (empty: no gate).
func need_of(room: int) -> StringName:
	return needs[room] if room >= 0 and room < needs.size() else &""


## True once room `room`'s gate was passed (a room with no gate: never shut, so no).
func is_passed(room: int) -> bool:
	return room >= 0 and room < passed.size() and passed[room] != 0


## Every gate not passed yet whose door `locks` has opened is passed now (one tick: after the doors'
## step), each told (`gate_passed`). Returns how many were passed.
func follow(locks: LockDoors) -> int:
	var count: int = 0
	for room in gates.size():
		if gates[room] == &"" or passed[room] != 0 or locks == null or locks.rule_of(room) == LockDoors.RULE_NONE or not locks.is_open(room):
			continue
		passed[room] = 1
		count += 1
		if events != null:
			events.gate_passed.emit(room, gates[room])
	return count


## Room `room`'s gate passed now (a band gate opened: `BuildGates`), told (`gate_passed`).
## False when it has no gate or was passed already.
func pass_room(room: int) -> bool:
	if room < 0 or room >= gates.size() or gates[room] == &"" or passed[room] != 0:
		return false
	passed[room] = 1
	if events != null:
		events.gate_passed.emit(room, gates[room])
	return true


## Tell the view every gate, its need and whether it is passed (`gates_shown`; `again` after a
## restore: drawn as it stands).
func tell_all(again: bool) -> void:
	if events != null:
		events.gates_shown.emit(gates.duplicate(), needs.duplicate(), passed.duplicate(), again)
