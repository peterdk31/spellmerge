class_name CodexEntry
extends RefCounted
## One entry of a codex page (meta progression MP12, docs/milestones/meta-progression.md, "The codex"):
## what a page's source makes of one thing it records (a reaction, a foe), plain words and a look, so
## the codex's reader (hud/menus/codex) draws any kind of entry without knowing which. Made from the
## content when a page is first read; it holds nothing of the game.

## Its id within its source's kind (a reaction's id, an enemy's id).
var id: StringName = &""
## Its name, and a line on what it is (shown once seen).
var title: String = ""
var detail: String = ""
## Its look (null: none; a seen entry is drawn in it, an unknown one as its silhouette), and the part
## of `look` it shows (an empty rect: the whole texture).
var look: Texture2D = null
var region: Rect2 = Rect2()
## A look made of several (a combo's cards' icons, in order), drawn side by side in its tile in place
## of `look`; empty: `look` alone.
var looks: Array[Texture2D] = []


## An entry `of_id` titled `of_title`, saying `of_detail`.
static func make(of_id: StringName, of_title: String, of_detail: String = "") -> CodexEntry:
	var made := CodexEntry.new()
	made.id = of_id
	made.title = of_title
	made.detail = of_detail
	return made
