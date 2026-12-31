extends RefCounted
## The words for playing online (online lobby L5b, docs/milestones/online-lobby.md): what
## `online_changed` says as a reason's name and its facts (`OnlineWhy`), and the facts of
## `online_line_changed`, as sentences for a player. The one place they are worded: whatever links
## the machines never writes a sentence for the screen, so another way to link them (a
## platform's own lobbies) says the same names and the words stay here.
##
## A name with no words here still says something (`UNKNOWN`), and a fact that is missing or of
## another kind is worded as nothing: what comes over the bus is never trusted to be whole.

const UNKNOWN: String = "That didn't work."

## A sentence for each of `OnlineWhy.ALL`; `%d` and `%s` take the fact named in `FACT_OF`.
const WORDS: Dictionary[StringName, String] = {
	OnlineWhy.CANNOT_LINK: "This version of the game can't be played online.",
	OnlineWhy.NOT_NOW: "You can't do that right now.",
	OnlineWhy.SETUP_FAILED: "Could not start the connection. Restart the game.",
	OnlineWhy.NO_ADDRESS: "No network found. Check your internet connection.",
	OnlineWhy.BAD_CODE: "That code doesn't work. Copy the whole code and paste it again.",
	OnlineWhy.HOSTS_CODE: "That is a host's code. Paste the code the other player sent back to you.",
	OnlineWhy.JOINERS_CODE: "That code is from a player who wants to join. Ask the host for their code.",
	OnlineWhy.BAD_ROOM_CODE: "A room code has %d letters and numbers.",
	OnlineWhy.NO_SERVER: "Could not reach the game's server. Check your internet connection.",
	OnlineWhy.SERVER_FAILED: "The game's server closed the connection.",
	OnlineWhy.NO_ROOM: "There is no room with the code %s. Check it with the host.",
	OnlineWhy.ROOM_FULL: "Room %s is full.",
	OnlineWhy.ROOM_CLOSED: "The room is closed.",
	OnlineWhy.CODE_RAN_OUT: "The code has run out.",
	OnlineWhy.HOST_CODE_REFUSED: "Could not join the host. Check that you both have the same version of the game.",
	OnlineWhy.HOST_NOT_FOUND: "Could not find the host. Check that their game is still open.",
	OnlineWhy.NO_LINK: "Could not connect to the other player.",
	OnlineWhy.LINK_REFUSED: "The connection was closed because the other game sent something this one can't read.",
	OnlineWhy.SILENT: "The connection was lost. The other player was silent for %d seconds.",
	OnlineWhy.OTHER_BUILD: "The host has a different version of the game. You both need the same one.",
	OnlineWhy.FELL_BEHIND: "A player's game was too slow to keep up and was disconnected. They can join again.",
	OnlineWhy.NOT_READY: "The other player's game was not ready after %d seconds.",
	OnlineWhy.LEFT: "The other player left.",
	OnlineWhy.TURNED_AWAY: "Could not join. The host may have left. Try again.",
	OnlineWhy.NOT_LET_IN: "Could not get into the run. Try again.",
	OnlineWhy.NOT_BROUGHT_IN: "Someone tried to join, but could not get into the run. They can try again.",
	OnlineWhy.TOO_SLOW: "This computer is too slow to keep up with your friend's game.",
	OnlineWhy.SEAT_HELD: "Player %d is already playing on this computer.",
	OnlineWhy.GUEST_LEFT: "The other player left. You can keep playing.",
	OnlineWhy.HOST_LEFT: "The host left. You can keep playing on your own.",
	OnlineWhy.PARTY_LEFT_OPEN: "The other players left. The room is still open.",
	OnlineWhy.PARTY_LEFT_CLOSED: "The other players left and the room is closed. You can keep playing.",
}
## The fact a name's sentence takes, and its kind.
const FACT_OF: Dictionary[StringName, StringName] = {
	OnlineWhy.BAD_ROOM_CODE: OnlineWhy.LENGTH,
	OnlineWhy.NO_ROOM: OnlineWhy.ROOM,
	OnlineWhy.ROOM_FULL: OnlineWhy.ROOM,
	OnlineWhy.SILENT: OnlineWhy.SECONDS,
	OnlineWhy.NOT_READY: OnlineWhy.SECONDS,
	OnlineWhy.SEAT_HELD: OnlineWhy.SEAT,
}
## NO_LINK: how it failed, and why as far as the two machines' codes told (`OnlineWhy.CAUSES`).
const NO_LINK_TRIED: String = "Could not connect to the other player"
const NO_LINK_IN_TIME: String = "Connecting to the other player took too long"
const CAUSES: Dictionary[StringName, String] = {
	OnlineWhy.CAUSE_RELAY: "A firewall may be blocking the game. Try another network, or wait a while.",
	OnlineWhy.CAUSE_HIDDEN_HERE: "A firewall on your side may be blocking the game. Try another network.",
	OnlineWhy.CAUSE_HIDDEN_THERE: "A firewall on the other player's side may be blocking the game. They can try another network.",
	OnlineWhy.CAUSE_ONE_NETWORK: "You seem to be on the same network. Use the same browser on both computers, or the downloaded game.",
	OnlineWhy.CAUSE_TWO_NETWORKS: "Your networks can't connect directly. One of you can try another, such as a phone hotspot.",
}
## NO_LINK, when this machine's code was made before its address from outside had come.
const LATE: String = "Your code was made before the game was ready. Make a new code."
## The addresses each side's code held, last of all: nothing for a player, everything for a bug report.
const ADDRESSES: String = " (For a bug report: addresses here %d own, %d outside, %d relay; there %d own, %d outside, %d relay.)"


## The sentence for `reason` with its `facts`; "" for no reason.
static func said(reason: StringName, facts: Dictionary) -> String:
	if reason == &"":
		return ""
	if reason == OnlineWhy.NO_LINK:
		return _no_link(facts)
	var words: String = WORDS.get(reason, UNKNOWN)
	if FACT_OF.has(reason):
		var fact: Variant = facts.get(FACT_OF[reason])
		if words.contains("%d"):
			words = words % _number(fact)
		else:
			words = words % _room(fact)
	# Why the others' link closed, after a run that played on.
	var after: Variant = facts.get(OnlineWhy.AFTER)
	if after is StringName and after != reason and after != &"":
		var rest: Dictionary = facts.duplicate()
		rest.erase(OnlineWhy.AFTER)
		words = "%s (%s)" % [words, said(after, rest)]
	return words


## The online line: what `facts` say of the run (`OnlineWhy`'s LINE_ keys), then its `counters`
## as they came. "" with nothing to say.
static func line(facts: Dictionary, counters: String) -> String:
	var parts: PackedStringArray = PackedStringArray()
	var room: String = _room(facts.get(OnlineWhy.LINE_ROOM))
	if room != "":
		if facts.has(OnlineWhy.LINE_JOINED):
			parts.append("Room %s, %d joined." % [room, _number(facts.get(OnlineWhy.LINE_JOINED))])
		else:
			parts.append("Room code %s. Others can join with it." % room)
	if facts.get(OnlineWhy.LINE_CATCHING_UP) is bool and facts[OnlineWhy.LINE_CATCHING_UP]:
		parts.append("Catching up with the host.")
	if facts.has(OnlineWhy.LINE_PARTED_TICK):
		var areas: Variant = facts.get(OnlineWhy.LINE_PARTED_AREAS)
		var where: String = " (%s)" % ", ".join(areas as PackedStringArray) if areas is PackedStringArray and not (areas as PackedStringArray).is_empty() else ""
		parts.append("The games fell out of step at tick %d%s." % [_number(facts.get(OnlineWhy.LINE_PARTED_TICK)), where])
	if counters != "":
		parts.append(counters)
	return " ".join(parts)


static func _no_link(facts: Dictionary) -> String:
	var in_time: bool = facts.get(OnlineWhy.IN_TIME) is bool and facts[OnlineWhy.IN_TIME]
	var words: String = NO_LINK_IN_TIME if in_time else NO_LINK_TRIED
	var cause: Variant = facts.get(OnlineWhy.CAUSE)
	words += "."
	if cause is StringName and CAUSES.has(cause):
		words += " " + CAUSES[cause]
	# Only where no address from outside is in this machine's code: one that came in time is.
	if facts.get(OnlineWhy.LATE) is bool and facts[OnlineWhy.LATE] and _number(facts.get(OnlineWhy.MINE_OUTSIDE)) == 0:
		words += " " + LATE
	if facts.has(OnlineWhy.MINE_OWN):
		words += ADDRESSES % [
			_number(facts.get(OnlineWhy.MINE_OWN)), _number(facts.get(OnlineWhy.MINE_OUTSIDE)), _number(facts.get(OnlineWhy.MINE_RELAY)),
			_number(facts.get(OnlineWhy.THEIRS_OWN)), _number(facts.get(OnlineWhy.THEIRS_OUTSIDE)), _number(facts.get(OnlineWhy.THEIRS_RELAY)),
		]
	return words


static func _number(fact: Variant) -> int:
	return fact if fact is int else 0


## A room's code as it may be shown (`OnlineWhy.room_code`).
static func _room(fact: Variant) -> String:
	return OnlineWhy.room_code(fact)
