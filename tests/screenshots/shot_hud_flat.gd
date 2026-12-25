extends "res://tests/support/screenshot.gd"
## The flat look's pieces (`hud_flat_sheet`; HudArt's, the owner's decisions of 2026-12-07) over the
## crypt's floor: the four corner panels flush in their corners with their seats' bands, marks and
## pips, a glass menu card with its gold stretch, its tabs' gold underline, a focused row's bar and its
## segmented Off | On choices, the focus ring at three strengths of its fade, hairlines, accent bars
## and word chips. A sheet of the shared pieces, not a screen of the game: each surface moves to them
## in its own change.

const HudArt := preload("res://hud/widgets/hud_art.gd")


class Sheet extends Control:
	func _draw() -> void:
		var font: Font = get_theme_default_font()
		# The corner panels, flush in their corners.
		var size_of := Vector2(124.0, 42.0)
		for seat in 4:
			var right: bool = seat % 2 == 1
			var bottom: bool = seat >= 2
			var at := Vector2(640.0 - size_of.x if right else 0.0, 360.0 - size_of.y if bottom else 0.0)
			HudArt.flush_panel(self, Rect2(at, size_of), seat, seat)
		# A menu card.
		var card := Rect2(180.0, 70.0, 280.0, 150.0)
		HudArt.glass(self, card, HudArt.GLASS_MENU, 0, HudArt.GOLD)
		draw_string(font, card.position + Vector2(12.0, 22.0), "Settings", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HudArt.TEXT)
		var tabs: Array[String] = ["GRAPHICS", "AUDIO", "INTERFACE", "GAMEPLAY"]
		var x: float = card.position.x + 12.0
		for at in tabs.size():
			var width: float = font.get_string_size(tabs[at], HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			if at == 3:
				HudArt.accent_bar(self, Vector2(x, card.position.y + 44.0), width, HudArt.GOLD)
			draw_string(font, Vector2(x, card.position.y + 40.0), tabs[at], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudArt.TEXT if at == 3 else HudArt.TEXT_DIM)
			x += width + 14.0
		HudArt.hairline(self, Vector2(card.position.x + 12.0, card.position.y + 46.0), card.size.x - 24.0, Color(HudArt.TEXT, 0.12))
		for row in 2:
			var line := Rect2(card.position.x + 8.0, card.position.y + 54.0 + row * 20.0, card.size.x - 16.0, 16.0)
			if row == 0:
				draw_rect(line, Color(1.0, 1.0, 1.0, 0.07))
				HudArt.accent_bar(self, line.position, line.size.y, HudArt.GOLD, true)
			draw_string(font, line.position + Vector2(6.0, 11.0), ["Enemy attack warnings", "Boss attack warnings"][row], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudArt.TEXT)
			var off := Rect2(line.end.x - 50.0, line.position.y + 2.0, 24.0, 12.0)
			var on := Rect2(line.end.x - 26.0, line.position.y + 2.0, 24.0, 12.0)
			HudArt.segment(self, off, row == 0, row == 0)
			HudArt.segment(self, on, row == 1, row == 0)
			draw_string(font, off.position + Vector2(6.0, 9.0), "Off", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudArt.TEXT if row == 0 else HudArt.TEXT_DIM)
			draw_string(font, on.position + Vector2(6.0, 9.0), "On", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudArt.TEXT if row == 1 else HudArt.TEXT_DIM)
		# Word chips, plain and active.
		var chip_x: float = card.position.x + 12.0
		for word: String in ["LB", "RB", "Tab", "Esc"]:
			var width: float = ceilf(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 6.0
			var chip := Rect2(chip_x, card.end.y - 22.0, width, 10.0)
			HudArt.chip(self, chip, word == "RB")
			draw_string(font, chip.position + Vector2(3.0, 8.0), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, HudArt.CHIP_TEXT)
			chip_x += width + 6.0
		# The focus ring at three strengths of its fade, round three cells.
		for step in 3:
			var cell := Rect2(480.0 + step * 30.0, 90.0, 22.0, 22.0)
			draw_rect(cell, Color(1.0, 1.0, 1.0, 0.09))
			HudArt.focus_ring(self, cell, [0.33, 0.66, 1.0][step])
		# Hairlines and accent bars, and seat pips both ways.
		for at in 4:
			HudArt.hairline(self, Vector2(480.0, 130.0 + at * 4.0), 82.0, [HudArt.TEXT, HudArt.TEXT_MUTED, HudArt.TEXT_DIM, HudArt.GOLD][at])
		HudArt.accent_bar(self, Vector2(480.0, 150.0), 82.0, HudArt.GOLD)
		for seat in 4:
			HudArt.seat_pips(self, Vector2(480.0, 160.0 + seat * 5.0), seat, HudArt.player_ramp(seat)[HudArt.LIGHT])
			HudArt.seat_pips(self, Vector2(560.0, 160.0 + seat * 5.0), seat, HudArt.player_ramp(seat)[HudArt.LIGHT], true)
		# A corner panel's glass alone, closed on every side, at the corner opacity.
		HudArt.glass(self, Rect2(200.0, 250.0, 240.0, 40.0), HudArt.GLASS_CORNER)


func take() -> void:
	settle_frames = 10
	var floor_tiles := TextureRect.new()
	floor_tiles.texture = FLOOR
	floor_tiles.stretch_mode = TextureRect.STRETCH_TILE
	floor_tiles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_tiles.size = SCREEN * 2.0
	root.add_child(floor_tiles)
	# Laid out in layout pixels and drawn at the picture's scale, as the HUD is: an art pixel is one
	# picture pixel.
	var sheet := Sheet.new()
	sheet.size = SCREEN
	sheet.scale = Vector2(2.0, 2.0)
	root.add_child(sheet)
	await settle()
	save(await grab(), "hud_flat_sheet")
