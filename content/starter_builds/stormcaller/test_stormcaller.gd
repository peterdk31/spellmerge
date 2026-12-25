extends "res://tests/support/starter_checks.gd"
## The Stormcaller (content/starter_builds/stormcaller): one of the Armory's starter builds (run loop RL8). The
## checks every build runs are tests/support/starter_checks.gd's: sound, no card wasted, a dash, fair
## staffs, no cast that can hit its own caster, and its loadout.
const BUILD: StarterBuild = preload("res://content/starter_builds/stormcaller/stormcaller.tres")


func build() -> StarterBuild:
	return BUILD
