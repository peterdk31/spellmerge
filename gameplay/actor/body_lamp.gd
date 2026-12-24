class_name BodyLamp
extends Node2D
## A light a body carries with it (docs/milestones/atmosphere.md, A): put under an actor, it lights
## the world round it as the wizards' staffs do (`gameplay/feel/carried_lights.gd`, which reads the
## lamps in play once a frame). A room's own lights stand still and are `LightSpot`s instead.
##
## Its body's look sets `level`, eased by the look: a lamp never pops by itself but when it is made
## or goes, so a look dims it first.
##
## Drawn only: nothing in the game reads it.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## How far it reaches (px, to where it is gone), how bright it is at its middle, its colour and its
## flicker.
@export var reach: float = 100.0
@export_range(0.0, 1.0) var strength: float = 0.5
@export var tint: Color = Color.WHITE
@export_range(0.0, 1.0) var flicker: float = 0.05
## Where the floor is under it, from it (what blocks its light goes by this).
@export var ground: Vector2 = Vector2.ZERO

## How much of it is lit now (1: whole).
var level: float = 1.0

## The lamps in play, in the order they came.
static var lit: Array[BodyLamp] = []


func _enter_tree() -> void:
	lit.append(self)


func _exit_tree() -> void:
	lit.erase(self)


## The body that carries it, itself or by a part of it (null: none).
func body() -> Actor:
	var above: Node = get_parent()
	while above != null and not above is Actor:
		above = above.get_parent()
	return above as Actor
