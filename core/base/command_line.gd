class_name CommandLine
extends RefCounted
## What the game was started with for itself: the one reader of "is this run automated?".
##
## A desktop build is given its own arguments after a `--` (`OS.get_cmdline_user_args()`), the
## engine's before it. The web has no `--`: its page's start config (`args`, which the test pages
## of `smbot.websmoke` fill) reaches the game as `OS.get_cmdline_args()`, and a player's page passes
## none but its GPU's name (WEB_GPU), which is left out here: it says nothing about who plays. So on
## the web those are the game's own arguments too, all but those the engine takes as its own options and
## never hands on (`--benchmark` is one: on the web it never reaches the game).
## A check that read only the user arguments missed every web automation: the web test build took
## its replay runs for a player's, recorded them with boss intros on (`SessionRules.boss_intros`, a rule in the replay's header)
## and so parted from every desktop at tick 0 (the platform compare, tools/platform_hashes.py).

## The GPU's name as the page's own WebGL tells it (ci/build/web_shell.html).
const WEB_GPU: String = "--web-gpu="


## The game's own arguments on this machine.
static func user_arguments() -> PackedStringArray:
	return user_arguments_of(OS.get_cmdline_user_args(), OS.get_cmdline_args(), OS.has_feature("web"))


## The game's own arguments, from the two lists and the platform: the user arguments, and on the
## web the engine's list as well (the page's `args`, but for the GPU's name).
static func user_arguments_of(user: PackedStringArray, engine: PackedStringArray, web: bool) -> PackedStringArray:
	var args := PackedStringArray(user)
	if web:
		for arg in engine:
			if not arg.begins_with(WEB_GPU):
				args.append(arg)
	return args


## The GPU's name the web page passed; empty on a desktop, or where the browser tells none.
static func web_gpu() -> String:
	return web_gpu_of(OS.get_cmdline_args()) if OS.has_feature("web") else ""


static func web_gpu_of(engine: PackedStringArray) -> String:
	for arg in engine:
		if arg.begins_with(WEB_GPU):
			return arg.trim_prefix(WEB_GPU)
	return ""


## True when nobody is there to play: under a test script, or started with arguments of the game's
## own (a test, a bot, a benchmark, a replay run).
static func automated() -> bool:
	return automated_of(scripted(), user_arguments())


## True when a test script is the main loop.
static func scripted() -> bool:
	var tree: MainLoop = Engine.get_main_loop()
	return tree != null and tree.get_script() != null


static func automated_of(under_script: bool, user_args: PackedStringArray) -> bool:
	return under_script or not user_args.is_empty()
