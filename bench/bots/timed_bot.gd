extends "res://bench/bots/bot.gd"
## A benchmark's bot: it plays as any (bot.gd) and tells `times` how long it thought in each frame.

const BotTimesScript := preload("res://bench/bots/bot_times.gd")

var times: BotTimesScript = null


func fill_frame(frame: InputFrame, delta: float) -> void:
	var since: int = Time.get_ticks_usec()
	super(frame, delta)
	times.add(Engine.get_process_frames(), Time.get_ticks_usec() - since)
