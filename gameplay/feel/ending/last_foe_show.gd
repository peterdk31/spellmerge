extends Node2D
## How the one who sat at the desk comes into his fight (`BiomeMap.last_foe`; docs/milestones/wizard-boss.md, "How it
## starts"): there is one of him, so nobody sits there while he stands in the room, nor once he is dead; and the staff he
## takes up is the very one that fell (`Remnants.take_lying`), from where it lies, as it lies. The body itself is its own
## parts' to draw (`StaffBearer`).
##
## Read off the bodies as they are, never off an event, so a machine that joins in the middle draws the same. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const RemnantsScript := preload("res://gameplay/feel/remnants.gd")
const PickedBodies := preload("res://gameplay/feel/picked_bodies.gd")
const DeskScript := preload("res://gameplay/feel/ending/desk_wizard.gd")

const VIEW_ONLY: bool = true

## How much of his rising it takes until his place at the desk is empty.
const LEAVES_DESK: float = 0.35

## Where the staff lies (Feel's).
var remnants: RemnantsScript = null

var _bosses: PickedBodies = PickedBodies.new(_is_boss)
## The body he is now (its instance; 0: none came yet), its bearer, and the staff that fell, until his hand is on it.
var _body: int = 0
var _bearer: StaffBearer = null
var _fallen: PartToppling = null
var _desk: Sprite2D = null


func _init() -> void:
	top_level = true


## A drawn frame, the bodies in `table`.
func step(table: ActorsScript) -> void:
	if table == null:
		return
	var body: Actor = _found(table)
	if body == null:
		return
	if body.get_instance_id() != _body:
		_meet(body, table)
	if is_instance_valid(_bearer):
		for seat in ActorsScript.SEATS:
			var who := table.view.node_of(table.view.shown_of_seat(seat)) as Actor
			_bearer.lets_see(seat, BodyView.drawn_of(who) if who != null else Vector2.INF)
	var entrance: BossEntrance = body.data.entrance if EntranceLook.is_entering(body) else null
	var into: float = body.seen.spawn_share() * entrance.seconds if entrance != null else INF
	if is_instance_valid(_desk):
		_desk.modulate.a = 1.0 - (smoothstep(0.0, LEAVES_DESK, entrance.share(StaffBearer.RISES, into)) if entrance != null else 1.0)
	if _fallen != null and is_instance_valid(_bearer):
		# The one hand over the other: his is drawn as the fallen one's picture goes.
		var held: float = smoothstep(0.0, 1.0, entrance.share(StaffBearer.BENDS, into)) if entrance != null else 1.0
		_bearer.staff_there = held
		_fallen.modulate.a = 1.0 - held
		if held >= 1.0:
			_drop_fallen()


## Another world stands.
func clear() -> void:
	_drop_fallen()
	_body = 0
	_bearer = null
	_desk = null


func _found(table: ActorsScript) -> Actor:
	for id: int in _bosses.gather(table.view):
		var body := table.view.node_of(id) as Actor
		if body != null and (body.get_instance_id() == _body or _bearer_of(body) != null):
			return body
	return null


static func _is_boss(body: Actor) -> bool:
	return body.data != null and body.data.boss


static func _bearer_of(body: Actor) -> StaffBearer:
	var sprite: Node = body.get_node_or_null(^"Sprite")
	if sprite == null:
		return null
	for child in sprite.get_children():
		if child is StaffBearer:
			return child as StaffBearer
	return null


## He is there: his desk is looked for, and the staff on the floor is his from now on.
func _meet(body: Actor, table: ActorsScript) -> void:
	_drop_fallen()
	_body = body.get_instance_id()
	_bearer = _bearer_of(body)
	_desk = DeskScript.find(table)
	_fallen = remnants.take_lying(true) if remnants != null else null
	if _fallen == null:
		return
	var at: Transform2D = _fallen.global_transform
	if _fallen.get_parent() != null:
		_fallen.get_parent().remove_child(_fallen)
	add_child(_fallen)
	_fallen.global_transform = at
	_fallen.z_index = PartToppling.LIES_Z
	_bearer.staff_there = 0.0
	_bearer.finds_staff(at.origin, at.get_rotation())


func _drop_fallen() -> void:
	if is_instance_valid(_fallen):
		_fallen.queue_free()
	_fallen = null
