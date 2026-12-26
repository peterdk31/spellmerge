extends "res://tests/screenshots/shot_look_round.gd"
## Throwaway: what a look costs. LOOK=wax|floor|trial. No foes, the same player, few and all lit in turns.
func _picture(_me: Actor, look: String, _lit: String) -> void:
	_set_drawing(true)
	for turn in 3:
		for lit: String in ["few", "all"]:
			_light(lit, look)
			await settle(60)
			var took: Array[float] = []
			for i in 120:
				var from: int = Time.get_ticks_usec()
				await RenderingServer.frame_post_draw
				took.append(float(Time.get_ticks_usec() - from) / 1000.0)
			took.sort()
			print("SHOT cost %s %s: middle %.1f ms, calls %d, video memory %.1f MB" % [look, lit, took[60], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
