extends RefCounted
## What the licences page says, section by section: the game's own licences, Godot Engine's in full, the libraries in it
## with who owns them, and the full text of every licence those are under. All but GAME and MODULE is what the
## engine itself holds (`Engine.get_license_text` and its likes), so it is always that of the engine running and no file
## ships with it.

const GAME: String = """Copyright (c) 2026 peterdk31 and Spellmerge contributors

The code is free software: you may share it and change it under the terms of the GNU General Public License, version 3 or (as you choose) any later version. It comes with no warranty.
Its text: gnu.org/licenses/gpl-3.0

The art and the sound are under Creative Commons Attribution-ShareAlike 4.0 International (CC BY-SA 4.0).
Its text: creativecommons.org/licenses/by-sa/4.0

All of the game's source: github.com/peterdk31/spellmerge

The desktop builds play online with the WebRTC extension of the Godot project (MIT). Its licence, and those of the libraries in it, are files in the folder licenses/webrtc-native beside the game."""

## What the native module's libraries hold beside the game's own code (ci/build/native.sh): whoever links in more names it here.
const MODULE: String = """godot-cpp
Copyright (c) 2017-present Godot Engine contributors
Licence: MIT (Expat)

winpthreads (Windows only)
Copyright (c) 2011 mingw-w64 project
Licence: MIT (Expat)
Parts of it: Posix Threads library for Microsoft Windows
(C) 2010 Lockless Inc. All rights reserved.
Licence: BSD-3-clause"""


## [title, text] of each section, top to bottom.
static func sections() -> Array[PackedStringArray]:
	var all: Array[PackedStringArray] = [
		PackedStringArray(["Spellmerge", GAME]),
		PackedStringArray(["Godot Engine", Engine.get_license_text().strip_edges()]),
		PackedStringArray(["In Godot Engine", _libraries()]),
		PackedStringArray(["In the game's own module", MODULE]),
	]
	var texts: Dictionary = Engine.get_license_info()
	for id: String in texts:
		# One of them holds a (c) sign read in the wrong encoding.
		var text: String = String(texts[id]).replace("Â©", "(c)")
		all.append(PackedStringArray([_named(id), text.strip_edges()]))
	return all


## Every library in the engine: its name, who owns which part, and that part's licence.
static func _libraries() -> String:
	var lines: PackedStringArray = PackedStringArray()
	for library: Dictionary in Engine.get_copyright_info():
		lines.append(String(library["name"]))
		for part: Dictionary in library["parts"]:
			for owner: String in part["copyright"]:
				lines.append("(c) " + owner)
			lines.append("Licence: " + _named(String(part["license"])))
		lines.append("")
	return "\n".join(lines).strip_edges()


## A licence as the page names it: "Expat" is what most know as the MIT licence.
static func _named(id: String) -> String:
	return id.replace("Expat", "MIT (Expat)")
