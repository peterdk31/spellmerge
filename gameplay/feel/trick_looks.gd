extends Node2D
## The Magician's rooms as the view draws them (docs/milestones/magician.md; the owner, 2026-12-24: "It
## needs cool effects like confetti", "a high level of VFX and good animations"): what the bus tells of
## each trick (`trick_shown`) handed to a `TrickShow` of its own, which draws his stage, him and the hats.
## Nothing in the game reads it.
##
## **The confetti** is motes of the kind CONFETTI in a small ring of their own at the floor, under the
## bodies (the game's motes lie over them), made with the first trick told and stepped only while pieces
## live. It keeps to the players' settings: particles off draws none, and "Particle amount" thins it
## (`particles_on`, `density`, Feel's).
##
## A child of Feel, top level (world space). A show far from every view (`view_boxes`) keeps its clock
## and is not drawn; one whose room is freed (`piece_unlaid`) is hidden until it is laid again.

const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const TrickShowScript := preload("res://gameplay/feel/trick_show.gd")
const HatsShowScript := preload("res://gameplay/feel/hats_show.gd")
const ScarfShowScript := preload("res://gameplay/feel/scarf_show.gd")
const CardShowScript := preload("res://gameplay/feel/card_show.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const RampTableScript := preload("res://gameplay/feel/ramp_table.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const CONFETTI: StringName = &"confetti"
## The confetti's place: over the floor and the stage, under the bodies (0).
const CONFETTI_Z: int = -1
## The most pieces alive, and how long after the last burst the ring is still stepped (their longest life).
const CONFETTI_CAP: int = 512
const CONFETTI_SECONDS: float = 4.5
## How far past its zone a show reaches: its swags, his words, the cannons' throw.
const REACH: float = 40.0

var view_boxes: ViewBoxesScript = null
var registry: RegistryScript = null
## The colour table motes are drawn by (`Spectacle.ramp_table`).
var ramps: RampTableScript = null
## Plays a sound (Feel's `_play`: its id, where, volume, pitch; none given: silent).
var sound: Callable = Callable()
## A card's icon by its id (Feel's; none given: none).
var icon_of: Callable = Callable()
## The players' settings: whether particles are drawn, and how many of each burst.
var particles_on: Callable = Callable()
var density: Callable = Callable()

var _shows: Dictionary[int, TrickShowScript] = {}
var _motes: MotesScript = null
var _confetti: MoteKind = null
var _sources: PackedInt32Array = PackedInt32Array()
## The rooms freed (`piece_unlaid`), not drawn until laid again.
var _unlaid: Dictionary[int, bool] = {}
var _clock: float = 0.0
var _alive_until: float = -1.0


func _init() -> void:
	top_level = true


func bind(events: EventBus) -> void:
	if events != null:
		ViewLater.hear(events.trick_shown, _on_trick_shown)
		ViewLater.hear(events.scarf_shown, _on_scarf_shown)
		ViewLater.hear(events.card_given, _on_card_given)
		ViewLater.hear(events.room_entered, _on_room_entered)
		ViewLater.hear(events.piece_laid, _on_piece_laid)
		ViewLater.hear(events.piece_unlaid, _on_piece_unlaid)


## Room `room`'s show (null: none), for tests and screenshots.
func show_of(room: int) -> TrickShowScript:
	return _shows.get(room)


func _on_trick_shown(room: int, trick: StringName, middle: Vector2, phase: int, seconds: float, round_number: int, star: int, moves: PackedByteArray, picks: PackedInt32Array, right: PackedByteArray, played: PackedByteArray) -> void:
	if room < 0:
		for old: TrickShowScript in _shows.values():
			old.queue_free()
		_shows.clear()
		return
	var on: TrickShowScript = _shows.get(room)
	if on == null:
		var rules := registry.get_resource(TrickBase.FOLDER, trick) as TrickBase if registry != null else null
		if rules == null:
			return
		on = _new_show(rules)
		on.name = "Trick%d" % room
		on.setup(rules, room, middle)
		on.sound = sound
		on.confetti = throw_confetti
		add_child(on)
		_shows[room] = on
		on.visible = not _unlaid.has(room)
		_make_motes()
	on.tell(phase, seconds, round_number, star, moves, picks, right, played)


static func _new_show(rules: TrickBase) -> TrickShowScript:
	if rules is ScarfTrickBase:
		return ScarfShowScript.new()
	return CardShowScript.new() if rules is CardTrickBase else HatsShowScript.new()


func _on_card_given(player: int, room: int, card: StringName, level: int, way: int, got: StringName, got_level: int, count: int, at: Vector2) -> void:
	var on := _shows.get(room) as CardShowScript
	if on != null:
		on.tell_card(player, _icon(card), level, way, _icon(got), got_level, count, at)


func _icon(card: StringName) -> Texture2D:
	return icon_of.call(card) as Texture2D if icon_of.is_valid() and card != &"" else null


func _on_scarf_shown(room: int, places: PackedVector2Array, knots: PackedByteArray, openers: PackedInt32Array) -> void:
	var on := _shows.get(room) as ScarfShowScript
	if on != null:
		on.tell_scarf(places, knots, openers)


func _on_room_entered(_room_id: StringName, room: int) -> void:
	if room == EventBus.FIRST_ROOM:
		_unlaid.clear()
	if _shows.has(room):
		_shows[room].open()


func _on_piece_laid(_room_id: StringName, room: int, _layout_root: Node) -> void:
	_unlaid.erase(room)
	if _shows.has(room):
		_shows[room].visible = true


func _on_piece_unlaid(room: int) -> void:
	_unlaid[room] = true
	if _shows.has(room):
		_shows[room].visible = false


func _process(delta: float) -> void:
	advance(delta)


## Every show and the confetti `seconds` on.
func advance(seconds: float) -> void:
	_clock += seconds
	for on: TrickShowScript in _shows.values():
		on.advance(seconds, is_near(on))
	if _motes != null and _motes.visible:
		_motes.step(_clock)
		_motes.visible = _clock < _alive_until


## True when a view sees `on` (no boxes: always).
func is_near(on: TrickShowScript) -> bool:
	if not on.visible:
		return false
	return view_boxes == null or view_boxes.is_empty() or view_boxes.intersects(Rect2(on.position - TrickLook.ZONE_SIZE * 0.5, TrickLook.ZONE_SIZE), REACH)


## What the camera should hold while the party, its middle at `at`, watches one: his stage, his words
## over it and the hats (no area: nobody watches). A party that comes before a closed stage opens it (one
## restored while he waits tells no `room_entered`).
func scene_at(at: Vector2) -> Rect2:
	for on: TrickShowScript in _shows.values():
		on.come_near(at - on.position)
		if on.is_playing_to(at - on.position):
			return Rect2(on.position + TrickShowScript.SCENE.position, TrickShowScript.SCENE.size)
	return Rect2()


## True while any confetti may lie in the air (tests).
func is_raining() -> bool:
	return _motes != null and _motes.visible


func _make_motes() -> void:
	if _motes != null or ramps == null or registry == null:
		return
	_confetti = registry.get_resource(&"motes", CONFETTI) as MoteKind
	if _confetti == null:
		return
	_motes = MotesScript.new(CONFETTI_CAP, CONFETTI_Z, [_confetti] as Array[MoteKind], ramps)
	_motes.name = "Confetti"
	_motes.visible = false
	add_child(_motes)
	for colour: StringName in TrickShowScript.CONFETTI_COLOURS:
		_sources.append(ramps.source(_ramp_of(colour)))


## A colour of the game's from light to dark, as a mote's ramp runs.
static func _ramp_of(colour: StringName) -> PackedColorArray:
	var ramp: PackedColorArray = Palette.shades_of(colour)
	ramp.reverse()
	return ramp


## `count` pieces from `at` (world pixels) flying about `way`, `reach` times as fast as the kind's own.
func throw_confetti(at: Vector2, way: Vector2, count: int, reach: float) -> void:
	if _motes == null or (particles_on.is_valid() and not particles_on.call()):
		return
	if not _motes.visible:
		_motes.visible = true
		_motes.step(_clock)
	_motes.density = density.call() if density.is_valid() else 1.0
	_alive_until = _clock + CONFETTI_SECONDS
	for i in count:
		var colour: int = i % _sources.size()
		var core: Color = Palette.shades_of(TrickShowScript.CONFETTI_COLOURS[colour])[2]
		_motes.burst(0, at, way, 1, _confetti.speed * reach, _confetti.spread, _confetti.up * reach, _confetti.life, _sources[colour], core, _confetti.height)
