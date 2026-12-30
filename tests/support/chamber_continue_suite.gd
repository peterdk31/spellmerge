extends "res://tests/support/continue_suite.gd"
## The continue suite for chamber runs: one started, and played on from room to room.

const ChamberMaps := preload("res://tests/support/chamber_maps.gd")


## A chamber run's map.
func _map() -> ChamberMap:
	return flow.biome.map as ChamberMap


## A chamber run started by `players`.
func _start(players: int, run_seed: int = 5) -> void:
	_start_run(ChamberMaps.RUN, players, run_seed)


## The party plays the room it is in to its end (every foe felled as it stands), then goes through its first
## door: each step on its own count of ticks, so two games do the same.
func _play_on(players: int) -> void:
	var here: int = flow.chamber_doors.room
	for seat in players:
		_wizard(seat).health.invincible = true
	for _at in 600:
		if flow.life.has(here, RoomLife.CLEARED):
			break
		flow.stand_all_now()
		for foe: Node in (flow.get(&"_enemies") as Array).duplicate():
			if is_instance_valid(foe):
				(foe as Actor).die(-1)
		tick.run(DT)
	check(flow.life.has(here, RoomLife.CLEARED), "room %d is won" % here)
	_ticks(30)
	var door: int = flow.chamber_doors.doors_here()[0]
	for seat in players:
		_wizard(seat).set_place(flow.chamber_doors.zone_of(door).get_center())
	for _at in 300:
		if flow.chamber_doors.room != here:
			break
		tick.run(DT)
	check_equal(flow.chamber_doors.room, _map().door_to(door), "the party went on")
	for seat in players:
		_wizard(seat).health.invincible = false
	for _at in 60:
		if flow.life.has(flow.chamber_doors.room, RoomLife.ENTERED):
			break
		tick.run(DT)
