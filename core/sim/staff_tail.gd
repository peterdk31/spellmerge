class_name StaffTail
extends RefCounted
## The end of a rolled staff's bytes, the same wherever one is written (`PlayerLoadout`'s ROLLED, `GroundLoadout`'s item,
## `RunMeta`'s rack): its name (a byte of length, then letters and spaces) and, when the Staffsmith built cards into it
## (`StaffNumbers.built_in`), a count and each one's id (a byte of length, 0 for a place with none, then its letters).
## Whether there are any is the name's length byte's highest bit, which no name's length needs, so a staff without is
## the bytes it always was. Static only; read as strictly as a frame.

const HOLDS_CARDS: int = 0x80


## The bytes `numbers` takes past its name's byte of length.
static func bytes_of(numbers: StaffNumbers) -> int:
	var size: int = numbers.name.length()
	if not numbers.built_in.is_empty():
		size += 1
		for card: StringName in numbers.built_in:
			size += 1 + String(card).length()
	return size


static func put(out: PackedByteArray, numbers: StaffNumbers) -> void:
	var text: PackedByteArray = numbers.name.to_ascii_buffer()
	out.append(text.size() | (0 if numbers.built_in.is_empty() else HOLDS_CARDS))
	out.append_array(text)
	if numbers.built_in.is_empty():
		return
	out.append(numbers.built_in.size())
	for card: StringName in numbers.built_in:
		var id: PackedByteArray = String(card).to_ascii_buffer()
		out.append(id.size())
		out.append_array(id)


## Reads what `put` wrote at `at` in `bytes[:end]` into the new `numbers`: where it ends, or -1 when it is cut short or
## not plain.
static func read(bytes: PackedByteArray, at: int, end: int, numbers: StaffNumbers) -> int:
	if at >= end:
		return -1
	var length: int = bytes[at] & ~HOLDS_CARDS
	var holds: bool = bytes[at] & HOLDS_CARDS != 0
	at += 1
	if length > StaffNumbers.MOST_NAME or at + length > end:
		return -1
	var text: PackedByteArray = bytes.slice(at, at + length)
	for byte in text:
		# Letters and spaces only, checked before it is read as text.
		if not ((byte >= 65 and byte <= 90) or (byte >= 97 and byte <= 122) or byte == 32):
			return -1
	numbers.name = text.get_string_from_ascii()
	at += length
	if not holds:
		return at
	if at >= end or bytes[at] < 1 or bytes[at] > StaffNumbers.MOST_BUILT_IN:
		return -1
	var count: int = bytes[at]
	at += 1
	for card in count:
		if at >= end or at + 1 + bytes[at] > end:
			return -1
		var id: PackedByteArray = bytes.slice(at + 1, at + 1 + bytes[at])
		at += 1 + id.size()
		for byte in id:
			if not ((byte >= 97 and byte <= 122) or (byte >= 65 and byte <= 90) or (byte >= 48 and byte <= 57) or byte == 95):
				return -1
		if not id.is_empty() and not InputFrame.is_id(id.get_string_from_ascii()):
			return -1
		numbers.built_in.append(StringName(id.get_string_from_ascii()))
	return at
