class_name PartyTold
extends RefCounted
## What a host's start screen shows, for the machines whose players choose there too (docs/milestones/online-runs.md,
## step 7): the four spots, who stands on each, and the saved wizards as far as they are drawn. The start screen makes
## one as something changes (`online_party_told`), net/ sends it to each friend's machine with that machine's own
## players named, and the start screen there shows it (`online_party_shown`). It reads nothing of a save and holds
## nothing of one but what is drawn: a wizard's staffs by id, its health.
##
## As bytes it is read strictly (`decode`): it comes from another machine. The build and the content come first, so a
## machine with another version of the game says that, and reads nothing more.

const SPOTS: int = 4
## `picked`: nobody on the spot, a player who still chooses, a new wizard; else the wizard, by its seat.
const AWAY: int = -1
const CHOOSING: int = -2
const NEW: int = -3
## `holders`: no player of the machine told.
const NOBODY: int = 255
## `machines`: the host's own.
const HOST: int = 0
## The staffs of a wizard that are shown.
const MAX_STAFFS: int = 4
const MAX_NAME: int = 64
const MAX_HEALTH: float = 1.0e6
## A wizard is there, and is down.
const _THERE: int = 1
const _DOWN: int = 2
const MAX_BYTES: int = 1 + Replay.MAX_BUILD + 8 + 1 + SPOTS * (3 + 2 + 8 + MAX_STAFFS * (1 + MAX_NAME))

## What a player on another machine does here (`online_party_acted`, `online_party_act_requested`): it presses to join,
## looks at a wizard, picks one (both name it, so the one meant is taken or none), goes back a step, is off
## its spot. Starting is not among them: only the host's own players start. GONE is net's own word: its whole machine is gone, never sent by one.
enum Act { JOIN, LOOK, PICK, BACK, LEAVE, GONE }

## The version of the game and a hash of its content (net/ fills them in).
var build: String = ""
var content: int = 0
## Whether a saved run goes on (else everybody starts in the hub), and whether it starts now.
var has_run: bool = false
var starting: bool = false
## By spot: what its player picked, the wizard its picker shows (-1: none), and which of the told machine's players
## stands there.
var picked: PackedInt32Array = PackedInt32Array([AWAY, AWAY, AWAY, AWAY])
var shown: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var holders: PackedByteArray = PackedByteArray([NOBODY, NOBODY, NOBODY, NOBODY])
## By seat, the saved wizards as they are drawn (null: none).
var wizards: Array[KeptWizard] = [null, null, null, null]

## For the host's net/ alone, never sent. By spot: the machine its player is on (its number; HOST), which of that
## machine's players it is, and as it starts the seat it plays from (-1: nobody).
var machines: PackedInt32Array = PackedInt32Array([HOST, HOST, HOST, HOST])
var locals: PackedInt32Array = PackedInt32Array([0, 0, 0, 0])
var seats: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])


## `holders` as machine `machine` is told them.
func hold_for(machine: int) -> void:
	for spot in SPOTS:
		holders[spot] = locals[spot] if picked[spot] != AWAY and machines[spot] == machine else NOBODY


func encode() -> PackedByteArray:
	var out := PackedByteArray()
	_add_name(out, build.left(Replay.MAX_BUILD))
	var at: int = out.size()
	out.resize(at + 9)
	out.encode_s64(at, content)
	out[at + 8] = (1 if has_run else 0) | (2 if starting else 0)
	for spot in SPOTS:
		out.append_array(PackedByteArray([picked[spot] - NEW, shown[spot] + 1, holders[spot]]))
	for wizard: KeptWizard in wizards:
		if wizard == null:
			out.append(0)
			continue
		out.append(_THERE | (_DOWN if wizard.down else 0))
		at = out.size()
		out.resize(at + 8)
		out.encode_float(at, clampf(wizard.health, 0.0, MAX_HEALTH))
		out.encode_float(at + 4, clampf(wizard.max_health, 0.0, MAX_HEALTH))
		var staffs: Array[StringName] = _staffs_of(wizard)
		out.append(staffs.size())
		for id: StringName in staffs:
			_add_name(out, String(id))
	return out


## Reads `bytes`: "" when they are a start screen's, or another version's (`is_of` then says so, and only the version
## was read); else why not.
func decode(bytes: PackedByteArray, own_build: String, own_content: int) -> String:
	if bytes.size() > MAX_BYTES:
		return "a start screen of %d bytes" % bytes.size()
	var end: int = _name_end(bytes, 0, Replay.MAX_BUILD)
	if end < 0 or end + 8 > bytes.size():
		return "a start screen of no version"
	build = bytes.slice(1, end).get_string_from_ascii()
	content = bytes.decode_s64(end)
	if not is_of(own_build, own_content):
		return ""
	var at: int = end + 8
	if at + 1 + SPOTS * 3 > bytes.size() or bytes[at] > 3:
		return "a start screen cut short"
	has_run = bytes[at] & 1 != 0
	starting = bytes[at] & 2 != 0
	at += 1
	for spot in SPOTS:
		if bytes[at] > SPOTS - 1 - NEW or bytes[at + 1] > SPOTS or (bytes[at + 2] >= SPOTS and bytes[at + 2] != NOBODY):
			return "spot %d holds what there is not" % spot
		picked[spot] = bytes[at] + NEW
		shown[spot] = bytes[at + 1] - 1
		holders[spot] = bytes[at + 2]
		if holders[spot] != NOBODY and (picked[spot] == AWAY or holders.find(holders[spot]) != spot):
			return "player %d on no spot, or on two" % holders[spot]
		at += 3
	for seat in SPOTS:
		at = _read_wizard(bytes, at, seat)
		if at < 0:
			return "wizard %d is none" % seat
	if at != bytes.size():
		return "%d bytes left over" % (bytes.size() - at)
	for spot in SPOTS:
		if (picked[spot] >= 0 and (wizards[picked[spot]] == null or picked.find(picked[spot]) != spot)) or (shown[spot] >= 0 and wizards[shown[spot]] == null):
			return "a wizard picked that is not there, or twice"
	return ""


## Whether it is of the game of version `own_build` with content `own_content`.
func is_of(own_build: String, own_content: int) -> bool:
	return build == own_build and content == own_content


## The wizard at `at`; where the next begins, or -1.
func _read_wizard(bytes: PackedByteArray, at: int, seat: int) -> int:
	if at >= bytes.size() or bytes[at] > (_THERE | _DOWN) or bytes[at] == _DOWN:
		return -1
	if bytes[at] == 0:
		return at + 1
	if at + 10 > bytes.size() or bytes[at + 9] > MAX_STAFFS:
		return -1
	var wizard := KeptWizard.new()
	wizard.down = bytes[at] & _DOWN != 0
	wizard.health = bytes.decode_float(at + 1)
	wizard.max_health = bytes.decode_float(at + 5)
	# Not a number is in no range.
	if not (wizard.health >= 0.0 and wizard.health <= MAX_HEALTH and wizard.max_health >= 0.0 and wizard.max_health <= MAX_HEALTH):
		return -1
	var many: int = bytes[at + 9]
	at += 10
	for number in many:
		var end: int = _name_end(bytes, at, MAX_NAME)
		var id: String = bytes.slice(at + 1, end).get_string_from_ascii() if end > 0 else ""
		if not InputFrame.is_id(id) or id == "":
			return -1
		var staff := ItemStack.new()
		staff.kind = ItemKinds.STAFF
		staff.id = StringName(id)
		staff.number = number
		wizard.staffs.append(staff)
		at = end
	wizards[seat] = wizard
	return at


## The ids of the staffs `wizard` is shown with, those in its hands first.
static func _staffs_of(wizard: KeptWizard) -> Array[StringName]:
	var out: Array[StringName] = []
	for staff: ItemStack in wizard.staffs_in_order():
		var id: String = String(staff.id)
		if out.size() < MAX_STAFFS and id != "" and InputFrame.is_id(id) and id.length() <= MAX_NAME:
			out.append(staff.id)
	return out


static func _add_name(out: PackedByteArray, name: String) -> void:
	var text: PackedByteArray = name.to_ascii_buffer()
	out.append(text.size())
	out.append_array(text)


## Where the name at `at` (its length, then its text) ends, or -1: none, longer than `most`, or no plain text.
static func _name_end(bytes: PackedByteArray, at: int, most: int) -> int:
	if at >= bytes.size() or bytes[at] == 0 or bytes[at] > most or at + 1 + bytes[at] > bytes.size():
		return -1
	for byte in bytes.slice(at + 1, at + 1 + bytes[at]):
		if byte < 32 or byte > 126:
			return -1
	return at + 1 + bytes[at]
