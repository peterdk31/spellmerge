extends Node2D
## The look of a body that vanishes and comes back elsewhere (`FadeAway`, graveyard GY13; the owner,
## 2026-12-22: "It should dissolve the player and make him emerge again like the boss does"), the same for
## a wizard, an enemy and a boss: it comes apart from its feet up (`body_dissolve.gd`) into glimmers, which
## drift where its driver steers it while it is gone (`glimmer_swarm.gd`), draw in as its time runs out,
## and are a body again. In the colour of the body's own spells, a wizard's its player's.
##
## It is drawn from the body's state (`BodyView.fade_shown`, `fade_glow`, `is_gone`), never from an event,
## so a machine that joins or a snapshot restored in the middle of one draws it as it is. The glimmers of one
## that died scatter and go out; the pieces it leaves go on coming apart (`remnants.gd`, `coming_apart`).
## What else is drawn at a body fades with it where it is drawn (its shadow, carried light, status, shell
## and stagger bar each read `fade_shown`). No member of a body's node is written.
##
## One that goes under the ground (`BodyView.is_under`) leaves no glimmers: its parts sink by themselves (`BodyPart`), and
## the earth heaves where it comes up (`burrow_look.gd`). One with no such parts (a wizard's staff) is sunk by
## `sink_look.gd`.
##
## A ghost that leaves (`BodyView.ghost_shown`) goes by its own look, `ghost_look.gd`.
##
## Feel steps it once a frame over the bodies near the views. View only.

const ActorsScript := preload("res://core/actors/actors.gd")
const NearBodiesScript := preload("res://gameplay/feel/near_bodies.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ShaderWarmupScript := preload("res://core/projectiles/shader_warmup.gd")
const BodyDissolveScript := preload("res://gameplay/feel/body_dissolve.gd")
const BurrowLookScript := preload("res://gameplay/feel/burrow_look.gd")
const SinkLookScript := preload("res://gameplay/feel/sink_look.gd")
const GlimmerSwarmScript := preload("res://gameplay/feel/glimmer_swarm.gd")

const VIEW_ONLY: bool = true


## One body it draws fading.
class Fading:
	extends RefCounted
	var dissolve := BodyDissolveScript.new()
	var swarm: GlimmerSwarmScript = null
	var was_gone: bool = false


var _ids: PackedInt32Array = PackedInt32Array()
## The bodies drawn fading, by instance id.
var _drawn: Dictionary[int, Fading] = {}
## The swarms of those that died, going out.
var _left: Array[GlimmerSwarmScript] = []
## The earth where a body that went under the ground comes up.
var burrows := BurrowLookScript.new()
## The bodies on their way into the ground or out of it.
var sinks := SinkLookScript.new()


func _init() -> void:
	top_level = true
	_ids.resize(ActorsScript.ACTORS)
	ShaderWarmupScript.want(BodyDissolveScript.SHADER, ShaderWarmupScript.RECT)
	add_child(burrows.ground)


## Draw every fading body of `actor_table` as it is now, and put back the ones whole again; with `near`,
## only its bodies. `delta`: the frame's seconds.
func step(actor_table: ActorsScript, near: NearBodiesScript = null, delta: float = 0.0) -> void:
	var table: ActorsView = actor_table.view if actor_table != null else null
	var had: bool = not _drawn.is_empty() or not _left.is_empty()
	var fading: int = 0
	if table != null:
		var ids: PackedInt32Array = near.movers if near != null else _ids
		var count: int = near.mover_count if near != null else table.open_ids(_ids)
		for n in count:
			var body := table.node_of(ids[n]) as Actor
			if body == null or not body.is_inside_tree():
				continue
			if body.seen.is_under():
				burrows.follow(body, ProjectileManagerScript.ramp_light(table.ramp_of(ids[n])))
				sinks.follow(body)
			# A ghost that leaves goes by its own look, but for one this has begun to take apart already.
			if not _is_fading(body) or (body.seen.ghost_shown() < 1.0 and not _drawn.has(body.get_instance_id())):
				continue
			fading += 1
			_step_body(table, body, delta)
	sinks.step()
	var stirred: bool = burrows.is_drawn()
	burrows.step(delta)
	if _drawn.size() > fading:
		_put_back()
	for at in range(_left.size() - 1, -1, -1):
		_left[at].step(_left[at].feet, delta)
		if _left[at].is_out():
			_left.remove_at(at)
	if had or stirred or not _drawn.is_empty():
		queue_redraw()


static func _is_fading(body: Actor) -> bool:
	return body.id != ActorsScript.NONE and body.is_inside_tree() and not body.seen.is_dying() and not body.seen.is_under() and (body.seen.is_gone() or body.seen.fade_shown() < 1.0)


func _step_body(table: ActorsView, body: Actor, delta: float) -> void:
	var key: int = body.get_instance_id()
	var at: Vector2 = body.seen.place_seen()
	var fading: Fading = _drawn.get(key)
	if fading == null:
		fading = Fading.new()
		fading.dissolve.take(body)
		fading.swarm = GlimmerSwarmScript.new(at, maxf(body.seen.hurt_radius(), body.seen.wall_radius()), fading.dissolve.tall)
		_drawn[key] = fading
	elif fading.was_gone and not body.seen.is_gone():
		# It may come back as something else than it went (another staff on show).
		fading.dissolve.take(body)
	fading.was_gone = body.seen.is_gone()
	var swarm: GlimmerSwarmScript = fading.swarm
	swarm.gone = 1.0 - body.seen.fade_shown()
	if fading.was_gone:
		# Kept as it comes back: the swarm stays drawn in.
		swarm.through = body.seen.fade_glow()
	swarm.tint = ProjectileManagerScript.ramp_light(table.ramp_of(body.id))
	swarm.body_tint = body.data.hit_color if body.data != null else swarm.tint
	swarm.step(at, delta)
	fading.dissolve.show(at, swarm.gone, swarm.clock, swarm.body_tint)


## Every body drawn fading that is whole again (or went, or is far from every view) has its own look back.
func _put_back() -> void:
	for key: int in _drawn.keys():
		var body := instance_from_id(key) as Actor
		if body != null and _is_fading(body):
			continue
		var fading: Fading = _drawn[key]
		if body == null or body.seen.is_dying():
			fading.swarm.dead_for = 0.0
			_left.append(fading.swarm)
		fading.dissolve.let_go()
		_drawn.erase(key)


func _draw() -> void:
	for key: int in _drawn:
		_drawn[key].swarm.draw(self)
	for swarm in _left:
		swarm.draw(self)
	burrows.draw_lights(self)


## What `body` is drawn through now as it comes apart (null: it is whole), for the pieces it leaves.
func coming_apart(body: Node) -> ShaderMaterial:
	var fading: Fading = _drawn.get(body.get_instance_id())
	return fading.dissolve.material if fading != null else null


## How many bodies it draws fading now, the swarm of `body` (null: none), and the swarms going out (tests).
func drawn() -> int:
	return _drawn.size()


func swarm_of(body: Actor) -> GlimmerSwarmScript:
	var fading: Fading = _drawn.get(body.get_instance_id())
	return fading.swarm if fading != null else null


func dissolve_of(body: Actor) -> BodyDissolveScript:
	var fading: Fading = _drawn.get(body.get_instance_id())
	return fading.dissolve if fading != null else null


func swarms_left() -> Array[GlimmerSwarmScript]:
	return _left
