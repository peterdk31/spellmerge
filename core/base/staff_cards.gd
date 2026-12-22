class_name StaffCards
extends Resource
## A staff and the cards in it, as an enemy holds it (docs/milestones/M2-enemy-ai.md, "The enemy's
## data"): one entry of `EnemyBase.staffs` or of a phase's staffs. The AI reads what each staff
## casts next (`CastSense`); `uses` may say what the staff is for, and with none the AI decides.

## When the AI may press the staff (graveyard GY10).
enum When {
	## Whenever its cast serves.
	ANY,
	## Only at its profile's resting place (`AIProfile.rest_at`), wherever its target is: a pattern for
	## the whole room. As it comes ready the body goes there, and it stays while the cast is out.
	AT_REST,
	## Only while no beam, swing or burst of its own is out (`Spells.in_hand`).
	BETWEEN,
	## Only while one is out.
	MEANWHILE,
}

## The staff (`StaffBase`: its slots, draw, delay and mana pool).
@export var staff: StaffBase = null
## Card ids by slot (`&""` for an empty slot); no more than the staff's slots.
@export var cards: Array[StringName] = []
## Sigils on the staff (staff-language L4): it casts by itself while one holds, along the body's aim,
## at its cooldown and mana. At most `SigilBase.MOST_A_STAFF`, no two the same, and only on a staff
## that winds up (its telegraph warns before every cast it makes by itself).
@export var sigils: Array[SigilBase] = []
## What the AI may use the staff for (the owner, 2026-12-01; `StaffUses`: `&"fight"`, `&"hop"`,
## `&"close_in"`, `&"run_up"`, `&"dodge"`, `&"evade"`, `&"guard"`, `&"heal_ally"`, `&"open"`). It
## only restricts: a behaviour presses the staff when this is empty or names it, and the cast can do
## that job from where it stands. Empty: the AI decides (every enemy before this).
@export var uses: Array[StringName] = []
@export var when: When = When.ANY


## `uses` as a mask (`StaffUses.mask`), worked out once: the entry is content, made whole before play.
var _use_mask: int = -1


## The mask of `uses` (`StaffUses` bits); 0 for no list: any use.
func use_mask() -> int:
	if _use_mask < 0:
		_use_mask = StaffUses.mask(uses)
	return _use_mask


## A new entry of `staff` holding `cards`.
static func make(of_staff: StaffBase, of_cards: Array[StringName]) -> StaffCards:
	var made := StaffCards.new()
	made.staff = of_staff
	made.cards = of_cards.duplicate()
	return made


## What is wrong with the entry, one line each (empty when it is fine): no staff, more cards than
## slots (the extra ones would be cut off silently), no card at all.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if staff == null:
		found.append("It has no staff.")
		return found
	if cards.size() > staff.slots:
		found.append("It has %d cards but the staff has %d slots, so %s would be cut off." % [cards.size(), staff.slots, ", ".join(PackedStringArray(cards.slice(staff.slots)))])
	var any: bool = false
	for card: StringName in cards:
		if card != &"":
			any = true
	if not any:
		found.append("It has no card.")
	found.append_array(StaffUses.problems(uses))
	if not sigils.is_empty():
		if staff.wind_up <= 0.0:
			found.append("It has sigils but its staff has no wind-up, so it would cast by itself without a warning.")
		if sigils.size() > SigilBase.MOST_A_STAFF:
			found.append("It has %d sigils; at most %d." % [sigils.size(), SigilBase.MOST_A_STAFF])
		var seen: Array[StringName] = []
		for sigil: SigilBase in sigils:
			if sigil == null:
				found.append("It has an empty sigil.")
			elif seen.has(sigil.id):
				found.append("It has the sigil %s twice." % sigil.id)
			else:
				seen.append(sigil.id)
	return found


## What is wrong with a body's list of staffs (an enemy's, a prop's), one line each, each line after
## `owner`: more than `most`, an empty entry, an entry's own problems. Staffs are numbered from
## `first` (an enemy's from 0, a prop's from 1, as its triggers name them).
static func list_problems(owner: String, entries: Array[StaffCards], most: int, first: int = 0) -> PackedStringArray:
	var found := PackedStringArray()
	if entries.size() > most:
		found.append("%s has %d staffs; at most %d." % [owner, entries.size(), most])
	for at in entries.size():
		if entries[at] == null:
			found.append("%s: staff %d is empty." % [owner, at + first])
			continue
		for line: String in entries[at].problems():
			found.append("%s: staff %d: %s" % [owner, at + first, line])
	return found
