extends "res://tests/support/suite.gd"
## Loot's looks and sounds by tier (docs/milestones/run-loop.md, RL1; gameplay/feel/loot_looks.gd,
## loot_landings.gd): every table has a row a tier; the colours are the palette's and never a player's;
## the fabled outline steps through the spell hues each held at least 3 frames; a drop is whole pixels,
## higher and longer by tier and over once landed; a pillar rises by stages (each at least 3 frames)
## and an uncommon one sinks again; only the fabled shakes, very rare and up flash; each tier's sound
## is a file the registry finds, plays once a frame, the higher tiers heard from any view and the
## fabled ducking the music.
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const LootLandingsScript := preload("res://gameplay/feel/loot_landings.gd")
const RewardItemsScript := preload("res://gameplay/feel/reward_items.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const SoundBook := preload("res://tests/core/audio/sound_book.gd")
const TIERS: int = 5
## The players' base colours, never a tier's.
const PLAYER_BASES: PackedColorArray = [Color("3b73c9"), Color("d9477a"), Color("3f8f4f"), Color("8a4fc4")]


func test_every_table_has_a_row_a_tier() -> void:
	check_equal(LootLooksScript.RAMPS.size(), TIERS * 3, "a ramp of three a tier")
	check_equal(LootTier.TIERS.size(), TIERS, "as many as LootTier's")
	for table: Variant in [LootLooksScript.OUTLINE_PX, LootLooksScript.HOP_HEIGHT, LootLooksScript.HANG, LootLooksScript.BOUNCES, LootLooksScript.PILLAR_CELLS, LootLooksScript.PILLAR_SECONDS, LootLooksScript.PILLAR_MOTES, LootLooksScript.BURST_MOTES, LootLooksScript.BURST_REACH, LootLooksScript.SOUNDS]:
		check_equal((table as Variant).size(), TIERS, "a row a tier")


func test_the_colours_are_never_a_players() -> void:
	check_equal(LootLooksScript.base(LootLooksScript.RARE, 0.0), Color("4fd6dc"), "rare is Ice's base")
	for tier in TIERS:
		for clock: float in [0.0, 0.2, 0.4, 0.6, 0.8]:
			check(not PLAYER_BASES.has(LootLooksScript.base(tier, clock)), "tier %d is no player's colour" % tier)


func test_the_fabled_outline_steps_through_the_hues_held_three_frames() -> void:
	var seen: Array[Color] = []
	var run: int = 0
	var shortest: int = 999
	var last := Color.TRANSPARENT
	for frame in 120:
		var colour: Color = LootLooksScript.base(LootLooksScript.FABLED, float(frame) / 60.0)
		if colour != last:
			if last != Color.TRANSPARENT and frame > run:
				shortest = mini(shortest, run)
			run = 0
			last = colour
			if not seen.has(colour):
				seen.append(colour)
		run += 1
	check_equal(seen.size(), LootLooksScript.HUES, "every spell hue")
	check(shortest >= 3, "each held at least 3 frames (%d)" % shortest)
	check_equal(LootLooksScript.base(LootLooksScript.RARE, 0.0), LootLooksScript.base(LootLooksScript.RARE, 1.0), "a lower tier keeps its colour")


func test_a_drop_is_whole_pixels_higher_and_longer_by_tier() -> void:
	var highest: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0, 0])
	for tier in TIERS:
		var seconds: float = LootLooksScript.drop_seconds(tier)
		check(LootLooksScript.land_seconds(tier) <= seconds, "it lands before its bounces end")
		for frame in 240:
			var lift: float = LootLooksScript.drop_lift(tier, float(frame) / 60.0)
			check(lift == roundf(lift) and lift >= 0.0, "whole pixels, never under the floor")
			highest[tier] = maxf(highest[tier], lift)
		check_equal(LootLooksScript.drop_lift(tier, seconds + 0.01), 0.0, "tier %d rests once its drop is over" % tier)
		if tier > 0:
			check(highest[tier] > highest[tier - 1], "tier %d rises higher than the one under it (%s)" % [tier, highest])
			check(LootLooksScript.land_seconds(tier) > LootLooksScript.land_seconds(tier - 1), "and lands later")


func test_a_pillar_rises_by_stages_and_an_uncommon_one_sinks() -> void:
	var shares: Array[float] = []
	for frame in 30:
		var share: float = LootLooksScript.pillar_share(LootLooksScript.RARE, float(frame) / 60.0)
		if shares.is_empty() or shares.back() != share:
			shares.append(share)
	check_equal(shares.size(), LootLooksScript.PILLAR_STAGES, "it rises through its stages (%s)" % [shares])
	check_equal(shares.back(), 1.0, "to its whole height")
	check_equal(LootLooksScript.pillar_share(LootLooksScript.RARE, 60.0), 1.0, "a rare one stands until taken")
	check_equal(LootLooksScript.pillar_share(LootLooksScript.UNCOMMON, 60.0), 0.0, "an uncommon one sinks after a few seconds")
	check_equal(LootLooksScript.pillar_share(LootLooksScript.UNCOMMON, INF), 0.0, "and one lying still from the start shows none")
	check_equal(LootLooksScript.pillar_share(LootLooksScript.FABLED, INF), 1.0, "a fabled one lying still stands whole")
	check(LootLooksScript.STAGE_SECONDS >= 3.0 / 60.0 - 0.0001, "each stage held at least 3 frames")


func test_only_the_fabled_shakes_and_very_rare_and_up_flash() -> void:
	check_equal(LootLooksScript.SHAKE_FROM, LootLooksScript.FABLED, "only the fabled shakes (the owner's second answer A)")
	check_equal(LootLooksScript.FLASH_FROM, LootLooksScript.VERY_RARE, "very rare flashes")
	check(LootLooksScript.marked(LootLooksScript.COMMON, true), "a chest is always marked")
	check(not LootLooksScript.marked(LootLooksScript.UNCOMMON, false) and LootLooksScript.marked(LootLooksScript.RARE, false), "loot from rare up")
	check(not LootLooksScript.on_map(LootLooksScript.UNCOMMON, false) and LootLooksScript.on_map(LootLooksScript.RARE, false), "and on the map from rare up")


func test_every_tiers_sound_is_a_file_the_registry_finds() -> void:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	for id: StringName in LootLooksScript.SOUNDS:
		check(registry.get_sound(id) is AudioStreamRandomizer, "%s: its baked variants are found" % id)


func test_a_tiers_sound_plays_once_a_frame_and_the_fabled_ducks_the_music() -> void:
	var book: SoundBook = own(SoundBook.new()) as SoundBook
	var ids: Array[StringName] = []
	ids.assign(LootLooksScript.SOUNDS)
	book.know(ids)
	var audio := AudioScript.new()
	audio.registry = book
	root.add_child(audio)
	var landings := LootLandingsScript.new()
	landings.audio = audio
	audio.ears.heard = func(at: Vector2) -> bool: return at.x < 100.0
	check(landings.land(LootLooksScript.RARE, Vector2(10, 0), 3) >= 0, "a rare landing plays")
	check_equal(landings.land(LootLooksScript.RARE, Vector2(20, 0), 3), -1, "a second that frame does not")
	check_equal(landings.land(LootLooksScript.UNCOMMON, Vector2(400, 0), 3), -1, "an uncommon one where nobody hears is silent")
	check(landings.land(LootLooksScript.UNCOMMON, Vector2(40, 0), 3) >= 0, "and did not use up its frame")
	check(landings.land(LootLooksScript.VERY_RARE, Vector2(4000, 0), 3) >= 0, "a very rare one is heard from any view")
	check(landings.land(LootLooksScript.FABLED, Vector2(4000, 0), 3) >= 0, "and a fabled one")
	audio.buses.step(0.5)
	check(audio.buses.ducked() < 0.0, "the fabled ducks the music")
	audio.clear_world()
	audio.free()
	check_equal(LootLandingsScript.new().land(LootLooksScript.FABLED, Vector2.ZERO, 1), -1, "no Audio: silent")


func test_an_outline_steps_three_frames_a_look_and_follows_the_shape() -> void:
	var progress: float = 0.0
	var looks: Array[int] = []
	for frame in 12:
		progress = LootLooksScript.outline_progress(progress, true, 1.0)
		looks.append(LootLooksScript.outline_look(progress))
	check_equal(looks.slice(0, 3), [1, 1, 1], "the first look is held 3 frames")
	check_equal(looks.back(), LootLooksScript.OUTLINE_STEPS, "it ends fully in")
	check_equal(LootLooksScript.outline_colour(LootTier.COMMON, 0.0), LootLooksScript.OUTLINE_COMMON, "common's is a neutral light one")
	var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	image.set_pixel(1, 1, Color(1, 0, 0, 1))
	var sil: Texture2D = LootLooksScript.silhouette_of(ImageTexture.create_from_image(image))
	var back: Image = sil.get_image()
	check(back.get_pixel(1, 1).a > 0.9 and back.get_pixel(2, 2).a < 0.1, "its silhouette is white where the sprite is solid only")
