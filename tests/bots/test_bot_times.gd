extends "res://tests/support/suite.gd"
## The benchmark's bots timed apart from the game (bench/bots/bot_times.gd, timed_bot.gd): each measured
## frame's thinking on its own, the frame the measuring began in with what was thought before it, a frame
## without a tick 0, and none past the end; and a timed bot plays as any and tells its time.
const BotTimesScript := preload("res://bench/bots/bot_times.gd")
const TimedBotScript := preload("res://bench/bots/timed_bot.gd")


func test_each_frame_holds_its_own_thinking() -> void:
	var times := BotTimesScript.new()
	check(times.until(5).is_empty(), "nothing before the count begins")
	times.add(9, 500)
	# Two bots in frame 10, then the measuring begins in it, then a third.
	times.add(10, 30)
	times.add(10, 40)
	times.begin(10)
	times.add(10, 5)
	times.add(12, 7)
	times.add(14, 9)
	check_equal(times.until(14), PackedInt64Array([75, 0, 7, 0]), "10 to 13: 11 and 13 had no tick, 14 is not of it")
	times.begin(20)
	check_equal(times.until(22), PackedInt64Array([0, 0]), "begun again: the last count gone")


func test_a_timed_bot_tells_its_time_and_plays_on() -> void:
	var bot := TimedBotScript.new()
	bot.times = BotTimesScript.new()
	bot.times.begin(Engine.get_process_frames())
	check(bot.join(0, TimedBotScript.Mode.IDLER, root.get_node("PlayerInput"), root.get_node("Flow")), "it joins as any")
	check(root.get_node("Frames").call("source_of", 0) == bot, "and fills its seat's frames")
	var frame := InputFrame.new()
	bot.fill_frame(frame, 1.0 / 60.0)
	check_equal(frame.held_bits, 0, "an idler wants nothing")
	check_equal(bot.times.until(Engine.get_process_frames() + 1).size(), 1, "told of this frame")
	bot.leave()
	check(root.get_node("Frames").call("source_of", 0) == null, "gone as any")
