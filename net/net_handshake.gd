class_name NetHandshake
extends RefCounted
## How two machines come to hold a link (netcode spike S4, docs/milestones/netcode-spike.md): each
## hands the other one code, by the players' copy and paste, and then a `NetLink` is there. Host
## and Join (`NetPlay`) know only this; what the codes are and what carries the link is a
## handshake's own: WebRTC (`NetRtc`), or two ends in one process (the tests').
##
## - **The host** calls `offer`, waits for `code()` (its code, for the other player), then `take`s
##   the code that comes back.
## - **The joining machine** `take`s the host's code and waits for `code()`: its own, to send back.
## - Both call `poll` every physics step until `link()` is there (open) or `problem()` says why it
##   never will be. A handshake has no clock or thread of its own.
##
## A code given to `take` is untrusted text: a handshake checks it before using it and says why
## when it refuses one (the player may paste another).
##
## **Why something did not work is a `NetWhy`** (online lobby L5b): one of `OnlineWhy`'s names with
## its few facts, never a sentence for the screen, so every kind of handshake fails by the same
## names and whoever holds one passes the name on unread. null: nothing is wrong.
##
## What carries the codes and the link is never known past this seam: by hand (`NetRtc`), a room
## server (`NetSignalHandshake`), or later a platform's own lobbies and relay.

## True once `next_link` handed the one link over.
var _handed: bool = false


## The host's start: its code is being made. null when it began, else why it cannot.
func offer() -> NetWhy:
	return NetWhy.new(OnlineWhy.CANNOT_LINK, "this build cannot link two machines")


## Whether what a joining player typed or pasted (`typed`) is this kind of handshake's to take:
## whoever offers several ways in asks each, and never looks at the text itself.
func takes(_typed: String) -> bool:
	return true


## The other machine's code. null when it was taken, else why it was not. Nothing changes then,
## unless `problem()` says so after: the handshake itself failed on it.
func take(_code: String) -> NetWhy:
	return NetWhy.new(OnlineWhy.CANNOT_LINK, "this build cannot link two machines")


## This machine's code for the other player, "" while it is not made yet.
func code() -> String:
	return ""


## The seconds its code still works, by this machine's clock; -1: it has no end, or none was made yet. More than
## before: it was renewed (a room's by every machine that joins).
func left_s() -> int:
	return -1


## Move on: called every physics step by whoever holds it.
func poll() -> void:
	pass


## The link once the machines found each other (open), else null.
func link() -> NetLink:
	return null


## A host that takes more than one other machine: its next link not handed over yet, or null
## (one for each machine, in the order they were found). A handshake of two machines hands over
## its one link once. Whoever holds several machines asks this, never which handshake it holds.
func next_link() -> NetLink:
	if _handed or link() == null:
		return null
	_handed = true
	return link()


## Why no link will come (null while one still may, or is there).
func problem() -> NetWhy:
	return null


## Give up: nothing more is made or looked for. A link already handed over is its holder's.
func close() -> void:
	pass
