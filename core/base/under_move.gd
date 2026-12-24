class_name UnderMove
extends FadeMove
## A way under the ground: a `FadeMove` whose body sinks into the floor where it stands and breaks out where it
## comes up. Whoever drives the body steers it, as a vanish's glow. A boss's goes from door to door
## instead (`BurrowMove`); the Burrow card's lasts as its cards say (`Tunnel`, gameplay/actor/tunnel.gd).

## The palette's material the earth is of where it comes up (`Palette.shades_of`; none: the floor's own).
@export var earth: StringName = &""


func problems() -> PackedStringArray:
	var found: PackedStringArray = super.problems()
	if earth != &"" and not Palette.has(earth):
		found.append("its earth '%s' is no material of the palette." % earth)
	return found
