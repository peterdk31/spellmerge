class_name RowView
extends RefCounted
## What a hub place's menu shows of one row (docs/milestones/meta-progression.md, "The hub's places";
## meta progression MP6): plain words and numbers a row makes of the hub's meta now
## (`PlaceRow.view`), so the one generic place menu (hud/menus/place) draws any kind of row (a boon, a
## blueprint, a pact's toggle, an islet raised) without knowing which. Made when the menu fills; it
## holds nothing of the game.

## The row's id at its place (what `place_act_requested` names).
var id: StringName = &""
## Its name, and what it does, plainly.
var title: String = ""
var detail: String = ""
## Its icon (null: the menu draws a plain tile).
var icon: Texture2D = null
## How far it is built (`rank` of `top_rank`; a top rank of 0: a row with no ranks, none shown).
var rank: int = 0
var top_rank: int = 0
## What acting on it costs in Runedust now (-1: nothing, or nothing more to buy).
var price: int = -1
## Whether acting on it would be done now, and if not why (said plainly: "Not enough Runedust").
var enabled: bool = false
var why_not: String = ""
## Whether its price is more than the hub's Runedust now (the menu marks the price short), and whether
## there is nothing more to do with it (built to its top: the menu says so in place of a price).
var short: bool = false
var done: bool = false
## What the menu's title says once acting on it was done, before its name ("Bought: Full Purse";
## a blueprint's "Built", MP9).
var done_verb: String = "Bought"
## What its menu's action row says A does on it (empty: the menu's own, "Buy"): a pact's "Turn on" or
## "Turn off" (MP13).
var act_word: String = ""
## The word its menu shows in place of a price when it has none and is not done (empty: the menu's
## own, "Locked"): a codex page's "Read".
var note: String = ""


## A view of `of_id` titled `of_title` (the rest set by the row).
static func make(of_id: StringName, of_title: String) -> RowView:
	var made := RowView.new()
	made.id = of_id
	made.title = of_title
	return made
