extends Node
## Who lives in the castle's big teacup, as this machine shows them (docs/milestones/wizards-castle.md, "Who lives in the
## cup"): what the bus tells (`lodger_shown`, `lodger_gift_due`, Flow's `CupLodger`) handed to a `lodger_show.gd` that
## stands among the bodies of the world, over its home, and what it may hear and see near it: the players' bodies as they
## are drawn, the shots and the blasts (`stirs.gd`). It is only stepped while it is in or near the picture.
##
## A child of Feel. View only: nothing in the game reads it.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const StirsScript := preload("res://gameplay/feel/stirs.gd")
const ShowScript := preload("res://gameplay/feel/lodger_show.gd")

const VIEW_ONLY: bool = true

## The registry folder of the props (its home).
const PROPS: StringName = &"props"
## How far outside the picture it still moves (px).
const PICTURE_NEAR: float = 120.0
## A frame longer than this counts as this.
const LONGEST: float = 0.05
## What makes it duck: a blast this loud (0 to 1) heard from this far, a shot this near its eyes, a body that comes at it
## this fast (px a second) within this far of them.
const LOUD: float = 0.2
const HEARS: float = 170.0
const SHOT_REACH: float = 46.0
const SHOT_NEAR: float = 0.2
const RUSHES: float = 210.0
const RUSH_REACH: float = 72.0
## A body before it that covers its eyes: how wide and how high one is, from its feet.
const BODY: Vector2 = Vector2(15.0, 44.0)
## Where it leans out, from its home's feet, and how near a body's middle may be before it is in the way; one that was
## in the way is till it is a little farther.
const LEANS_TO: Vector2 = Vector2(-41.0, -61.0)
const CROWDS: Vector2 = Vector2(26.0, 42.0)
const CROWDS_ON: float = 1.25
## Its voice's level (dB).
const VOICE_LEVEL: float = -3.0
const CLINK_LEVEL: float = -9.0

var registry: RegistryScript = null
## Plays a sound (Feel's `_play`: its id, where, volume, pitch; none given: silent).
var sound: Callable = Callable()

var _show: ShowScript = null
var _crowded: bool = false
## What was told and stands nowhere yet: who, where, its seconds and its talk.
var _told: LodgerBase = null
var _room: int = -1
var _at: Vector2 = Vector2.ZERO
var _seconds: float = 0.0
var _talk: int = 0
var _bodies: PackedVector2Array = PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])


func _exit_tree() -> void:
	_let_go()


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.lodger_shown, _on_lodger_shown)
		ViewLater.hear(events.lodger_gift_due, _on_gift_due)


## Its show (null: nobody is there), for tests and films.
func show_now() -> ShowScript:
	return _show if is_instance_valid(_show) else null


## The same one told of again (a snapshot restored) goes on as it is.
func _on_lodger_shown(room: int, lodger: StringName, at: Vector2, seconds: float, talk: int) -> void:
	if _told != null and room == _room and lodger == _told.id and at == _at and talk == _talk and show_now() != null and not _show.is_queued_for_deletion():
		return
	_let_go()
	_told = registry.get_resource(LodgerBase.FOLDER, lodger) as LodgerBase if room >= 0 and registry != null else null
	_room = room
	_at = at
	_seconds = seconds
	_talk = talk


func _on_gift_due(_room: int, _lodger: StringName, _player: int, _spot: Vector2) -> void:
	if show_now() != null:
		_show.moves.give()


## A frame `delta` long, `picture` the world shown, `table` where the bodies are drawn; `stirs`: the shots and blasts of now,
## on Feel's clock `now`.
func step(delta: float, picture: Rect2, table: ActorsView, stirs: StirsScript, now: float) -> void:
	if _told == null or table == null:
		return
	_seconds += delta
	var world: Node = null
	var rushed: bool = false
	var nearest: Vector2 = Vector2.INF
	var covered: bool = false
	var crowded: bool = false
	var head: Vector2 = _show.head() if show_now() != null else _at
	for seat in ActorsScript.SEATS:
		var id: int = table.shown_of_seat(seat)
		var body := table.node_of(id) as Actor if id != ActorsScript.NONE else null
		var was: Vector2 = _bodies[seat]
		# Only who stands counts, as for its gift (`CupLodger.step`): it climbs out for nobody who is down.
		_bodies[seat] = BodyView.drawn_of(body) if body != null and body.is_visible_in_tree() and not body.seen.is_down() and not body.seen.is_gone() else Vector2.INF
		if not _bodies[seat].is_finite():
			continue
		if world == null:
			world = body.get_parent()
		if _bodies[seat].distance_to(_at) < nearest.length():
			nearest = _bodies[seat] - _at
		if was.is_finite() and _bodies[seat].distance_to(head) < RUSH_REACH and _bodies[seat].distance_to(head) < was.distance_to(head):
			rushed = rushed or was.distance_to(_bodies[seat]) > RUSHES * maxf(delta, 0.001)
		covered = covered or _covers(_bodies[seat], head)
		crowded = crowded or _crowds(_bodies[seat])
	_crowded = crowded
	if show_now() == null:
		if world == null:
			return
		_stand_in(world)
		head = _show.head()
	if not picture.grow(PICTURE_NEAR).has_point(_at):
		_show.moves.wait(delta)
		return
	var alarmed: bool = rushed or stirs != null and (stirs.loud_at(head, HEARS, now) > LOUD or stirs.shots_near(head, SHOT_REACH).z > SHOT_NEAR)
	_show.step(minf(delta, LONGEST), nearest, alarmed, covered, crowded)
	_sound_out(head)


## Whether a body whose feet are at `feet` stands before the lodger and hides its eyes at `eyes`.
func _covers(feet: Vector2, eyes: Vector2) -> bool:
	return feet.y > _at.y and absf(feet.x - eyes.x) < BODY.x and feet.y - BODY.y < eyes.y


## Whether a body whose feet are at `feet` stands where it leans out.
func _crowds(feet: Vector2) -> bool:
	var off: Vector2 = (feet - Vector2(0.0, BODY.y * 0.5) - _at - LEANS_TO).abs() / (CROWDS * (CROWDS_ON if _crowded else 1.0))
	return off.x < 1.0 and off.y < 1.0


func _sound_out(head: Vector2) -> void:
	if _show.moves.speaks and sound.is_valid():
		sound.call(_told.voice, head, VOICE_LEVEL)
	if _show.moves.knocks and sound.is_valid():
		sound.call(_told.clink, head, CLINK_LEVEL)
	_show.moves.speaks = false
	_show.moves.knocks = false


func _stand_in(world: Node) -> void:
	_show = ShowScript.new()
	_show.name = "Lodger"
	_show.setup(_told, _at, _home_picture(), _seconds, _talk)
	world.add_child(_show)


## The picture of the thing it lives in: the first prop's of its role.
func _home_picture() -> Texture2D:
	for found: Resource in registry.get_all(PROPS):
		var prop := found as PropBase
		if prop != null and prop.role == LodgerBase.HOME_ROLE and not prop.looks.is_empty() and not prop.looks[0].layers.is_empty():
			return prop.looks[0].layers[0].texture
	return null


func _let_go() -> void:
	if is_instance_valid(_show):
		_show.queue_free()
	_show = null
	_crowded = false
	_told = null
