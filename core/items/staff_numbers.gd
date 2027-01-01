class_name StaffNumbers
extends RefCounted
## A staff's numbers (run loop RL5a, docs/milestones/run-loop.md, "Rolled staffs"): how many slots it
## has and how it casts, apart from its look. A rolled staff carries its own on its stack
## (`ItemStack.rolled`, made by `StaffRoll.roll`); a premade or content staff's are its `StaffBase`'s
## (`of_base`). Every reader of a staff's numbers asks the stack (`ItemStack.numbers()`), so the Caster,
## the builder, the HUD and the AI see a rolled staff as any other.
##
## **Made once:** every field is set as it is made (`of_base`, the roll, a loadout read) and never
## changed after (FROZEN: one leaf in the state hash, kept as itself in a snapshot). Its numbers are
## whole steps (`StaffRoll.STEPS`), so a loadout carries them exactly.
##
##     var numbers: StaffNumbers = stack.numbers()
##     numbers.cooldown      # seconds
##     numbers.applied_to(stack.staff)   # the StaffBase a Caster casts (`ItemStack.as_staff`)

## Never changed after it is made (core/sim/README.md, "Made once, or waiting").
const FROZEN: bool = true
## Its numbers, in the order a loadout writes them and the builder shows them (each a `StaffBase`
## field of the same name: `ranges()`, `BETTER`).
## `damage_mult` came last (2026-12-07), so a row or loadout from before it is these less the last,
## and reads its damage as 1.
const FIELDS: Array[StringName] = [&"slots", &"max_mana", &"mana_regen", &"cooldown", &"wind_up", &"first_wait", &"spread", &"damage_mult"]
## The longest name a staff is given (a loadout's limit too): letters and spaces only (`is_name`).
const MOST_NAME: int = 40
## The most cards the Staffsmith's places hold, for what is read of a staff: the price of a place passes the most
## Heartwood there can be long before it (`Staffsmith.price_of`), so it is no limit on a staff.
const MOST_BUILT_IN: int = 32

## A saved run keeps (`RunKeep`): all of it.
const SAVED: Array[StringName] = [&"slots", &"max_mana", &"mana_regen", &"cooldown", &"wind_up", &"first_wait", &"spread", &"damage_mult", &"name", &"built_in"]

## Card slots.
var slots: int = 4
## Its pool's size and the mana it gets back a second.
var max_mana: float = 100.0
var mana_regen: float = 10.0
## Seconds it waits after its cycle's last cast, seconds each cast winds up (on top of its cards'),
## seconds before its first cast (the cast delay) and degrees a shot may leave off its line.
var cooldown: float = 0.5
var wind_up: float = 0.0
var first_wait: float = 0.0
var spread: float = 0.0
## What every spell cast from it deals, as a factor (`StaffBase.damage_mult`): 1 as the cards say.
var damage_mult: float = 1.0
## Its name as shown ("Quick Curl staff"): the roll's words (`StaffRoll`); empty for a staff's own
## numbers (its `StaffBase`'s name is shown).
var name: String = ""
## The cards the Staffsmith built into it, by place, after those its `StaffBase` has of its own (docs/milestones/
## staffsmith.md): ids; empty for a place whose card the game has no more.
var built_in: Array[StringName] = []


## What is wrong with the numbers a saved run gave (`RunKeep`), or "".
func saved_problem() -> String:
	var wrong: PackedStringArray = problems()
	return "" if wrong.is_empty() else wrong[0]


## The numbers of `base` (none: StaffBase's defaults).
static func of_base(base: StaffBase) -> StaffNumbers:
	var made := StaffNumbers.new()
	if base == null:
		return made
	made.slots = base.slots
	made.max_mana = base.max_mana
	made.mana_regen = base.mana_regen
	made.cooldown = base.cooldown
	made.wind_up = base.wind_up
	made.first_wait = base.first_wait
	made.spread = base.spread
	made.damage_mult = base.damage_mult
	return made


## These numbers and name with `mult` for its damage: a new one (this one is never changed).
func with_damage(mult: float) -> StaffNumbers:
	return with_value(&"damage_mult", mult)


## These numbers and name with `value` for the number `changed` (one of FIELDS): a new one.
func with_value(changed: StringName, value: float) -> StaffNumbers:
	var made := StaffNumbers.new()
	for field: StringName in FIELDS:
		made.set(field, get(field))
	made.name = name
	made.built_in = built_in.duplicate()
	made.set(changed, int(value) if changed == &"slots" else value)
	return made


## These numbers and name with `cards` for its built-in cards: a new one.
func with_built_in(cards: Array[StringName]) -> StaffNumbers:
	var made: StaffNumbers = with_damage(damage_mult)
	made.built_in = cards.duplicate()
	return made


## Its number `field` (one of FIELDS) as a float.
func value_of(field: StringName) -> float:
	return float(get(field))


## Puts each of its numbers into `view`, a plain view of a staff for the HUD, by its field's name.
func put_in(view: Dictionary) -> void:
	for field: StringName in FIELDS:
		view[String(field)] = get(field)


## A copy of `base` with these numbers, its built-in cards (after `base`'s own) and, when it has one, this name: the
## staff a Caster casts and the HUD shows (its look, cues and draw are `base`'s). A new resource each call: hold it, as
## `ItemStack.as_staff` does.
func applied_to(base: StaffBase) -> StaffBase:
	var made: StaffBase = base.duplicate() as StaffBase if base != null else StaffBase.new()
	for field: StringName in FIELDS:
		made.set(field, get(field))
	if name != "":
		made.display_name = name
	if not built_in.is_empty():
		# A list of its own: `base` is shared content.
		made.built_in = made.built_in.duplicate()
		for card: StringName in built_in:
			if card != &"":
				made.built_in.append(CardGraft.every(card))
	return made


## Whether it holds the same numbers, name and built-in cards as `other`.
func same_as(other: StaffNumbers) -> bool:
	if other == null or other.name != name or other.built_in != built_in:
		return false
	for field: StringName in FIELDS:
		if other.value_of(field) != value_of(field):
			return false
	return true


## One line a number out of `StaffBase.ranges()` (or a name that is not one), as
## `StaffBase.range_problems`. Empty when all is well: what a loadout read refuses.
func problems() -> PackedStringArray:
	var out := PackedStringArray()
	var limits: Dictionary = StaffBase.new().ranges()
	for field: StringName in FIELDS:
		var value: float = value_of(field)
		var bounds: Vector2 = limits[String(field)]
		if is_nan(value) or is_inf(value) or value < bounds.x or value > bounds.y:
			out.append("%s: %s is outside [%s, %s]" % [field, str(value), str(bounds.x), str(bounds.y)])
	if name != "" and not is_name(name):
		out.append("name: '%s' is not letters and spaces, at most %d" % [name, MOST_NAME])
	if built_in.size() > MOST_BUILT_IN:
		out.append("built_in: %d cards, at most %d" % [built_in.size(), MOST_BUILT_IN])
	for card: StringName in built_in:
		if card != &"" and not InputFrame.is_id(String(card)):
			out.append("built_in: '%s' is no card's id" % card)
	return out


## The numbers as the builder shows them, short lines that fit its info panel: "12 slots, 300 mana",
## "+40/s, cooldown 1.2s", then its damage when not as the cards say ("Damage 80%"), then the
## wind-up, the cast delay and the spread, each only when not 0 ("Wind-up 0.45s", "Delay 0.5s,
## spread 3.5°"). `without`: a number (one of FIELDS) left out, told elsewhere (`words_of`).
func lines(without: StringName = &"") -> PackedStringArray:
	var rows: Array[Array] = [
		[[&"slots", "%d slots" % slots], [&"max_mana", "%s mana" % short(max_mana)]],
		[[&"mana_regen", "+%s/s" % short(mana_regen)], [&"cooldown", "cooldown %ss" % short(cooldown)]],
		[[&"damage_mult", "damage %s%%" % short(damage_mult * 100.0) if damage_mult != 1.0 else ""]],
		[[&"wind_up", "wind-up %ss" % short(wind_up) if wind_up > 0.0 else ""]],
		[[&"first_wait", "delay %ss" % short(first_wait) if first_wait > 0.0 else ""], [&"spread", "spread %s°" % short(spread) if spread > 0.0 else ""]],
	]
	var out := PackedStringArray()
	for row: Array in rows:
		var said := PackedStringArray()
		for part: Array in row:
			if part[0] != without and part[1] != "":
				said.append(part[1])
		if not said.is_empty():
			out.append(_capital(", ".join(said)))
	return out


## Its number `field` (one of FIELDS) said by itself: "16 slots", "+60 mana/s", "Damage 260%", "No wind-up".
func words_of(field: StringName) -> String:
	match field:
		&"slots":
			return "%d slots" % slots
		&"max_mana":
			return "%s mana" % short(max_mana)
		&"mana_regen":
			return "+%s mana/s" % short(mana_regen)
		&"damage_mult":
			return "Damage %s%%" % short(damage_mult * 100.0)
		&"cooldown":
			return "Cooldown %ss" % short(cooldown)
		&"wind_up":
			return "Wind-up %ss" % short(wind_up) if wind_up > 0.0 else "No wind-up"
		&"first_wait":
			return "Delay %ss" % short(first_wait) if first_wait > 0.0 else "No delay"
		&"spread":
			return "Spread %s°" % short(spread) if spread > 0.0 else "No spread"
	return ""


## True for a staff's name: 1 to MOST_NAME letters and spaces.
static func is_name(text: String) -> bool:
	if text.is_empty() or text.length() > MOST_NAME:
		return false
	for at in text.length():
		var code: int = text.unicode_at(at)
		if not ((code >= 65 and code <= 90) or (code >= 97 and code <= 122) or code == 32):
			return false
	return true


## `text` with its first letter a capital.
static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## A number as shown: whole when it is, else to two places at most ("0.4", "12", "0.15").
static func short(value: float) -> String:
	var stepped: float = snappedf(value, 0.01)
	if is_equal_approx(stepped, roundf(stepped)):
		return str(int(roundf(stepped)))
	return String.num(stepped, 2)


func _to_string() -> String:
	return "StaffNumbers(%s: %d slots, %s mana +%s, cd %s, wind %s, wait %s, spread %s, damage x%s)" % [name, slots, max_mana, mana_regen, cooldown, wind_up, first_wait, spread, damage_mult]
