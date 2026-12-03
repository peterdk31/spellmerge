class_name GuideLines
extends Resource
## What a guide says (hub awakening HA-N, docs/milestones/hub-awakening.md, "The Runekeeper"): the
## lines of a prop with the role `guide` (`PropBase.ROLE_GUIDE`), named by its `lines` field, a file of
## their own under `content/story/` (`content/story/runekeeper.tres`). Words only: nothing in the game
## reads them. The HUD's speech box shows them (hud/panels/speech_box.gd), one box for the party that
## moves on by itself or by any seat's A, so talking stops nothing and nobody waits.
##
## - `stirs`: one line a pulse before the last (the Runekeeper's first and second hits), shown for a
##   moment as the pulse goes out, with any seat in its reach.
## - `intro`: what it says once it is awake, line by line, once a landing to the party, as soon as any
##   seat is in its reach (A beside it says it again).
##
## Every line is speech: one line of at most `StoryValidator.MAX_SPEECH_CHARS` characters
## (`StoryValidator.check_guide`, run with the rest of the story by `Registry.validate_story`). It has
## no `id`, so the registry never takes it for content.

## The lines said as each pulse before the last goes out (the first hit's, the second's).
@export var stirs: Array[String] = []
## The intro, in order.
@export var intro: Array[String] = []
## How near a seat's wizard stands to be talked to (world units, from the guide's feet).
@export_range(8.0, 256.0, 1.0) var reach: float = 64.0


## The stir line of pulse `level` (1 the first; empty when it has none).
func stir_of(level: int) -> String:
	return stirs[level - 1] if level >= 1 and level <= stirs.size() else ""


## What is wrong with its lines, one line each (empty when nothing is), as the story validator says
## it (`StoryValidator.check_guide`); `file` names where they are.
func problems(file: String) -> PackedStringArray:
	var found := PackedStringArray()
	for problem: Dictionary in StoryValidator.check_guide(file, self):
		found.append(StoryValidator.format(problem))
	return found
