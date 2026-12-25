class_name SelfStruckPart
extends BodyPart
## The foot of a rake's shaft: when its body dies it treads on its own tines (`PartSelfStruck`), then falls to the side
## that has the fewest flower beds (`ground`), the one it leans to where both have as many. The parts it names go along
## with it (`BodyPart.goes_along`), and what its looks left on the lawn and over a head stays till it has faded.
##
## Drawn only, as every part.

@export var ground: FurrowLook = null
@export var around: AmbushLook = null
## How long it lies, and how far its head reaches over and under the line of its foot (px).
@export var length: float = 160.0
@export var half: float = 45.0
@export var bends: Array[StringName] = []
@export var fan: StringName = &""
@export var springy: Array[StringName] = []
@export var leaves: StringName = &""
@export var struck_cue: StringName = &""
@export var falls_cue: StringName = &""
@export var springs_cue: StringName = &""


func depart() -> PartLeaving:
	var going: PartSelfStruck = PartSelfStruck.from(self, maxf(topples, 0.0), free_side(), bends, fan, springy, leaves)
	going.struck_cue = struck_cue
	going.falls_cue = falls_cue
	going.springs_cue = springs_cue
	var furrows: Furrows = ground.hand_over() if ground != null else null
	if furrows != null:
		going.outlive(furrows, furrows.step)
	var stars: DizzyStars = around.hand_over() if around != null else null
	if stars != null:
		going.outlive(stars, stars.step)
	return going


## The side it falls to: -1 left, 1 right.
func free_side() -> float:
	var leans: float = -1.0 if global_rotation < 0.0 else 1.0
	return leans if ground == null or _in_the_way(leans) <= _in_the_way(-leans) else -leans


## How much of a flower bed it would come down on, to that side (0: none).
func _in_the_way(side: float) -> int:
	var found: int = 0
	for off: float in [-half, 0.0, half]:
		var from: Vector2 = global_position + Vector2(0.0, off)
		if not ground.is_free(from, from + Vector2(side * length, 0.0)):
			found += 1
	return found
