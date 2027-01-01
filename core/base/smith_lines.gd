class_name SmithLines
extends Resource
## What the Staffsmith says (docs/milestones/staffsmith.md, "Who he is"): short lines over his head, one at a time and
## each list in turn. Words only, a file of their own (`content/story/staffsmith.tres`); each is speech, one line of at
## most `StoryValidator.MAX_SPEECH_CHARS`. It has no `id`, so the registry never takes it for content.

## As a wizard steps up to him, after a hard blow, and when there is not enough Heartwood.
@export var greets: Array[String] = []
@export var struck: Array[String] = []
@export var refused: Array[String] = []
