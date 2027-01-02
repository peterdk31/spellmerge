class_name FolkGift
extends Resource
## What a hub folk gives the party for the rest of the run as it is freed (the owner, 2027-01-02: "when first
## encountering them in a run, they should give a relevant reward if it makes sense. Like the scribe giving some stats
## for the run"; docs/milestones/rescue-room.md): data on the folk (`FolkBase.gift`), each part optional, any of them
## together. Who gives what: the run holds it as its own from then on (`Sim.gifts`), so a
## saved run gone on with and a snapshot have it too, and a wizard that joins later its effects (what is laid by the cage
## is for those there).
##
## - `effects`: as a hub entry's (`MetaEffect`), one rank of each in the run's ruling (`MetaEffects.add_gifts`): a stat of
##   every wizard (`WizardEffect`), a run stat (`StatEffect`).
## - `table`: a reward table (content/rewards) each player picks one thing from, lying by the cage.
## - `potions`: small healing potions a player, lying by the cage for whoever needs them.

## What the run has of it from the moment the folk is freed.
@export var effects: Array[MetaEffect] = []
## What is seen to go from the folk to every wizard for them (2x detail; null: nothing, what it gives lies by the cage).
@export var picture: Texture2D = null
## The reward table each player picks from (empty: none).
@export var table: StringName = &""
## The small healing potions a player.
@export_range(0, 4) var potions: int = 0
## What the folk says as it gives it, in its own voice (speech: `StoryValidator.check_speech`), and what was given, in a
## few plain words.
@export var line: String = ""
@export var sign_text: String = ""


## The most letters of `sign_text`: it is read in passing.
const MAX_SIGN: int = 32


## What is wrong with it, one line each, each naming `of`.
func problems(of: String) -> PackedStringArray:
	var found := PackedStringArray()
	if effects.is_empty() and table == &"" and potions == 0:
		found.append("%s: its gift gives nothing: clear `gift`, or give it effects, a table or potions." % of)
	for effect: MetaEffect in effects:
		if effect == null:
			found.append("%s: its gift has an empty effect." % of)
		else:
			found.append_array(effect.problems(of))
	if sign_text == "" or sign_text.length() > MAX_SIGN:
		found.append("%s: its gift's sign says what was given in 1 to %d letters (`sign_text`)." % [of, MAX_SIGN])
	for problem: Dictionary in StoryValidator.check_speech("%s (gift)" % of, [line]):
		found.append(StoryValidator.format(problem))
	return found
