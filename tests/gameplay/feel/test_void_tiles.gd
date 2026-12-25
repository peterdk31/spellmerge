extends "res://tests/support/relic_rig.gd"
## The tiles of motes under a Void Step's wearer (gameplay/feel/void_tiles.gd; the owner, 2026-12-09:
## "When walking in the void, mote tiles should emerge and rise up to meet the players feet. And then
## disappear when walking out of that tile again."): the tile under a wearer on the void gathers over
## frames, its motes rising from below into their places in stages; once it walks off, the tile comes
## apart the same way back and is gone; none for a wizard on floor or without the relic; a new world
## clears them at once.
const VoidTilesScript := preload("res://gameplay/feel/void_tiles.gd")
const STEP: float = 1.0 / 60.0
const PIECE_A := Rect2(-224.0, -96.0, 192.0, 192.0)
const PIECE_B := Rect2(96.0, -96.0, 192.0, 192.0)

var _tiles: VoidTilesScript
var _thrown: int = 0


func before_each() -> void:
	super.before_each()
	_tiles = VoidTilesScript.new()
	root.add_child(_tiles)
	_thrown = 0


func after_each() -> void:
	_tiles.free()
	super.after_each()


func _throw(_at: Vector2, count: int) -> void:
	_thrown += count


func test_a_tile_gathers_under_the_wearer_in_stages_and_comes_apart_behind_it() -> void:
	_world.projectiles.grid().wall_outside([PIECE_A, PIECE_B] as Array[Rect2])
	var wearer: Actor = _wizard([&"bolt"], &"void_step", 0, Vector2(-60.0, 16.0))
	var plain: Actor = _wizard([&"bolt"], &"", 1, Vector2(-60.0, 48.0))
	_tiles.step(_world.table, STEP, _throw)
	check_equal(_tiles.count(), 0, "on floor: no tile")
	# Out onto the void and stood there.
	for _i in 40:
		_walk(wearer, Vector2(90.0, 0.0))
		_walk(plain, Vector2(90.0, 0.0))
		_tiles.step(_world.table, STEP, _throw)
	var feet: Vector2 = wearer.place()
	check(wearer.mover.on_void, "the wearer stands over the void: %s" % feet)
	var shares: Array[float] = []
	for _i in 30:
		_tiles.step(_world.table, STEP, _throw)
		shares.append(_tiles.share_at(feet))
	check(shares[0] > 0.0, "a tile gathers under its feet")
	check(shares[29] >= 1.0, "and is whole once it has stood there (%s)" % shares[29])
	var stages: int = 0
	for n in range(1, shares.size()):
		stages += int(shares[n] > shares[n - 1])
	check(stages >= 5, "gathered over frames, never at once (%d steps up)" % stages)
	check(_thrown > 0, "the spectacle's motes thrown as it gathers")
	check_equal(_tiles.share_at(plain.place()), 0.0, "none for a wizard without it")
	# Its motes rise from below into place, each in its own time: halfway, some are home, some not.
	var below: int = 0
	var home: int = 0
	for mote in _tiles.motes():
		var at: Vector2 = _tiles.mote_place(mote, 0.5)
		var place: Vector2 = _tiles.mote_place(mote, 1.0)
		check(at.y >= place.y, "mote %d rises from below its place" % mote)
		below += int(at.y > place.y)
		home += int(at == place)
	check(below > 0 and _tiles.mote_alpha(0, 0.0) == 0.0, "halfway some are still rising, and none shows at the start (%d below)" % below)
	# On: once it has walked off that tile, the tile behind comes apart through stages and is gone.
	var square: Vector2 = (feet / VoidTilesScript.TILE).floor()
	for _i in 120:
		_walk(wearer, Vector2(90.0, 0.0))
		_tiles.step(_world.table, STEP, _throw)
		if (wearer.place() / VoidTilesScript.TILE).floor() != square:
			break
	var falling: Array[float] = []
	for _i in roundi(VoidTilesScript.FADE / STEP) + 2:
		_tiles.step(_world.table, STEP, _throw)
		falling.append(_tiles.share_at(feet))
	var down: int = 0
	for n in range(1, falling.size()):
		down += int(falling[n] < falling[n - 1])
	check(falling[0] > 0.0 and falling[0] < 1.0, "the tile behind is coming apart, not gone at once (%s)" % falling[0])
	check(down >= 5, "through stages (%d steps down)" % down)
	check_equal(falling.back(), 0.0, "and is gone")


func test_a_new_world_clears_them() -> void:
	_world.projectiles.grid().wall_outside([PIECE_A, PIECE_B] as Array[Rect2])
	var wearer: Actor = _wizard([&"bolt"], &"void_step", 0, Vector2(-60.0, 16.0))
	for _i in 40:
		_walk(wearer, Vector2(90.0, 0.0))
		_tiles.step(_world.table, STEP)
	check(_tiles.count() > 0, "tiles show")
	_tiles.clear()
	check_equal(_tiles.count(), 0, "a new world: none")


func _walk(body: Actor, velocity: Vector2) -> void:
	body.velocity = velocity
	body.move(STEP)
