extends Node2D
## Plays every moment of a layered body one after the other, for review, with no run (`BodyMoments`;
## tests/README.md, "The body moments"): left and right step through the moments, space plays one again and
## again, G changes the ground, tab takes the next body. Run the scene itself; it is in no build.

const GROUNDS: Array[Color] = [Color8(207, 163, 97), Color8(52, 74, 52)]

var _all: Dictionary[StringName, BodyMoments] = {}
var _body: int = 0
var _at: int = 0
var _ground: int = 0
var _holds: bool = false
var _player: MomentsPlayer = null

@onready var _floor: ColorRect = $Under/Floor
@onready var _name: Label = $Over/Name


func _ready() -> void:
	_all = BodyMomentsList.found()
	_take_body(0)


func _process(delta: float) -> void:
	if _player != null and not _player.step(minf(delta, 0.05)):
		_play(_at if _holds else _at + 1)


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_RIGHT:
			_play(_at + 1)
		KEY_LEFT:
			_play(_at - 1)
		KEY_SPACE:
			_holds = not _holds
			_show_name()
		KEY_TAB:
			_take_body(_body + 1)
		KEY_G:
			_ground = (_ground + 1) % GROUNDS.size()
			_floor.color = GROUNDS[_ground]


func _take_body(at: int) -> void:
	if _all.is_empty():
		_name.text = "No body lists its moments."
		return
	_body = posmod(at, _all.size())
	if _player != null:
		_player.free()
	_player = MomentsPlayer.of(_all.values()[_body] as BodyMoments)
	add_child(_player)
	_play(0)


func _play(at: int) -> void:
	_at = posmod(at, _player.moments.moments.size())
	_player.play(_player.moments.moments[_at].id)
	_show_name()


func _show_name() -> void:
	_name.text = "%s: %s (%d of %d)%s" % [_all.keys()[_body], _player.now.id, _at + 1, _player.moments.moments.size(), ", again and again" if _holds else ""]
