extends RefCounted
## What a seat's menu at the Staffsmith lists of one staff (docs/milestones/staffsmith.md): each place with its card and
## what another one costs, the next place and its price, and taking the last one out. Plain views for `smith_row.gd`, each
## with its `key`, its `word` (what A does) and what he says of it (`says`, two lines at most); made as the menu fills.

const RegistryScript := preload("res://core/registry/registry.gd")

## The key of a place's row, and of the one that says he won't.
const PLACE_KEY: String = "place_%d"
const FIXED: StringName = &"fixed"

const EMPTY_TITLE: String = "An empty place"
const ANOTHER_DETAIL: String = "Another card instead"
const FILL_DETAIL: String = "He fills it for nothing"
const OPEN_TITLE: String = "Add a place"
const OPEN_DETAIL: String = "With a card drawn by chance"
const REMEMBERED_DETAIL: String = "The wood remembers %s"
const CLOSE_TITLE: String = "Take out the last place"
const CLOSE_DETAIL: String = "Gives its Heartwood back"
const FIXED_TITLE: String = "Not this one"
const FIXED_DETAIL: String = "He only works on plain staffs"
const ANOTHER_WORD: String = "Draw another"
const FILL_WORD: String = "Fill"
const OPEN_WORD: String = "Build in"
const CLOSE_WORD: String = "Take out"
const OPEN_SAYS: Array[String] = ["On every spell it casts, free of mana.", "Each place costs far more than the last."]
const CLOSE_SAYS: Array[String] = ["Comes out clean. Mostly.", "Add it again and the same card is back."]
const FIXED_SAYS: Array[String] = ["\"Somebody already finished that one.\""]


## The rows of `staff`, for a seat with `heartwood` to spend.
static func rows_of(staff: KeptStaff, heartwood: int, smith: Staffsmith, fixed: bool, registry: RegistryScript) -> Array[Dictionary]:
	if fixed or smith == null:
		return [{"key": FIXED, "title": FIXED_TITLE, "detail": FIXED_DETAIL, "word": "", "says": FIXED_SAYS}]
	var rows: Array[Dictionary] = []
	for at in staff.places():
		rows.append(_place_row(staff, at, heartwood, smith, registry))
	rows.append(_open_row(staff, heartwood, smith, registry))
	if staff.places() > 0:
		rows.append({"key": ClosePlaceRow.ID, "title": CLOSE_TITLE, "detail": CLOSE_DETAIL, "price": staff.place_prices[-1], "short": false, "back": true, "word": CLOSE_WORD, "says": CLOSE_SAYS})
	return rows


static func _place_row(staff: KeptStaff, at: int, heartwood: int, smith: Staffsmith, registry: RegistryScript) -> Dictionary:
	var card: SpellComponent = card_of(staff.numbers.built_in[at], registry)
	var price: int = smith.another_price_of(staff, at)
	return {
		"key": StringName(PLACE_KEY % at), "at": at, "card": card, "title": card.display_name if card != null else EMPTY_TITLE,
		"detail": ANOTHER_DETAIL if card != null else FILL_DETAIL, "price": price, "short": price > heartwood,
		"word": ANOTHER_WORD if card != null else FILL_WORD, "about": card.description if card != null else "",
	}


static func _open_row(staff: KeptStaff, heartwood: int, smith: Staffsmith, registry: RegistryScript) -> Dictionary:
	var price: int = smith.price_of(staff.places())
	var card: SpellComponent = card_of(staff.remembered(), registry)
	return {
		"key": OpenPlaceRow.ID, "title": OPEN_TITLE, "detail": OPEN_DETAIL if card == null else REMEMBERED_DETAIL % card.display_name,
		"price": price, "short": price > heartwood, "word": OPEN_WORD, "says": OPEN_SAYS,
	}


static func card_of(id: StringName, registry: RegistryScript) -> SpellComponent:
	return registry.get_resource(&"spells", id) as SpellComponent if registry != null and id != &"" else null
