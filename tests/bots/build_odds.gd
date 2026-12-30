extends SceneTree
## How easy it is to steer a chamber run into a build (the owner, 2026-12-30): plays only the choices of many chamber
## runs, no fights, and prints how often and how early a player who wants a build gets it, for one who picks the
## doors for it and one who goes through any. Headless; the same arguments give the same figures.
##
##   godot --headless --fixed-fps 60 --path . --script res://tests/bots/build_odds.gd -- --runs=300
##
## `--runs=N` seeds (100), `--seed=N` the first (1), `--players=N` (1), `--builds=a,b` (all: build_targets.gd),
## `--variants=a,b+c` what-ifs beside each other (today: build_variants.gd), `--pool=new` a new save's content (all),
## `--coins=N` the percent of the coins that is picked up (100), `--short` the table of what-ifs only.
##
## What is counted and what is taken for granted: docs/milestones/build-steering.md.

const Targets := preload("res://tests/bots/build_targets.gd")
const Variants := preload("res://tests/bots/build_variants.gd")
const Bench := preload("res://tests/bots/build_bench.gd")
const Tally := preload("res://tests/bots/build_tally.gd")

var _runs: int = 100
var _seed: int = 1
var _players: int = 1
var _builds: PackedStringArray = PackedStringArray()
var _variants: PackedStringArray = PackedStringArray([Variants.TODAY])
var _new_save: bool = false
var _coins: int = 100
var _short: bool = false


func _initialize() -> void:
	await process_frame
	var wrong: String = _read(OS.get_cmdline_user_args())
	if wrong != "":
		printerr("BUILD ODDS: ", wrong)
		quit(1)
		return
	var bench := Bench.new(root, _players)
	bench.coin_share = float(_coins) / 100.0
	var targets: Array[Targets.Target] = Targets.all().filter(func(target: Targets.Target) -> bool: return _builds.is_empty() or _builds.has(target.id))
	var meta: RunMeta = RunMeta.new() if _new_save else RunMeta.everything()
	var cards: Dictionary[StringName, Array] = bench.cards_of(meta)
	var rows := PackedStringArray()
	print("BUILD ODDS: %d seeds from %d, %d builds, %d player(s), %s" % [_runs, _seed, targets.size(), _players, "a new save's content" if _new_save else "everything unlocked"])
	for id: String in _variants:
		var from: int = Time.get_ticks_msec()
		var tally := Tally.new(bench.play(Variants.of(id, bench.world.registry), meta, targets, _seed, _runs))
		rows.append(tally.compare_row(id, cards))
		if not _short:
			print("\n## %s: %s\n%s" % [id, Variants.title_of(id), tally.report(cards)])
		printerr("%s: %d runs in %.1f s" % [id, tally.records.size(), float(Time.get_ticks_msec() - from) / 1000.0])
	print("\n%s\n%s" % [Tally.compare_head(), "\n".join(rows)])
	bench.free_all()
	quit()


## Reads the arguments; what is wrong with them, or nothing.
func _read(args: PackedStringArray) -> String:
	for arg: String in args:
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--runs":
				_runs = maxi(value.to_int(), 1)
			"--seed":
				_seed = value.to_int()
			"--players":
				_players = clampi(value.to_int(), 1, 4)
			"--builds":
				_builds = value.split(",")
			"--variants":
				_variants = value.split(",")
			"--pool":
				_new_save = value == "new"
			"--coins":
				_coins = clampi(value.to_int(), 0, 100)
			"--short":
				_short = true
			_:
				return "no argument '%s'" % arg
	for id: String in _builds:
		if Targets.of(id) == null:
			return "no build '%s'" % id
	for id: String in _variants:
		if not Variants.is_known(id):
			return "no what-if '%s'" % id
	return ""
