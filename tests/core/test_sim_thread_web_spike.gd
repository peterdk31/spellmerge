extends "res://tests/support/suite.gd"
## The web spike's test-only argument (docs/milestones/perf-t4-11.md section 4, "Web spike";
## core/sim/tick_thread.gd, "The web"): the tick's thread may start on the web only for
## `--sim-thread-web` in a build that has the tests (the Web Test export), never in a player's page
## (no arguments) or the shipped Web build (no tests), and the setting's menu line stays the
## desktop's alone.

const ARG: String = TickThread.WEB_SPIKE_ARGUMENT


func test_the_web_spike_needs_the_web_threads_the_argument_and_the_tests() -> void:
	var asked := PackedStringArray(["--storm", ARG])
	check(TickThread.web_spike_of(true, true, asked, true), "the Web Test export with the argument")
	check(not TickThread.web_spike_of(true, true, PackedStringArray(), true), "not a page with no arguments (a player's)")
	check(not TickThread.web_spike_of(true, true, PackedStringArray(["--storm"]), true), "not without the argument")
	check(not TickThread.web_spike_of(true, true, asked, false), "not in a build without the tests (the shipped Web build)")
	check(not TickThread.web_spike_of(true, false, asked, true), "not in a web build without threads")
	check(not TickThread.web_spike_of(false, true, asked, true), "not on the desktop (its own setting is `--sim-thread`)")


func test_the_desktop_argument_is_not_the_web_spike() -> void:
	check(not TickThread.web_spike_of(true, true, PackedStringArray([SimThreadSetting.ARGUMENT]), true), "--sim-thread does not start the web's thread")
	check(not SimThreadSetting.chosen(PackedStringArray([ARG]), false), "--sim-thread-web is not the desktop setting's argument")


func test_this_desktop_run_is_no_web_spike_and_keeps_its_menu_line() -> void:
	check(not TickThread.web_spike(), "a desktop run is never the web spike")
	check_equal(SimThreadSetting.shown(), TickThread.on_desktop(), "the menu's line is the desktop's alone")
	check_equal(TickThread.available(), TickThread.on_desktop(), "on the desktop the thread is as before")
