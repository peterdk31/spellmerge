extends "res://tests/support/suite.gd"
## A storm's hit rows read by `FeelHits.read_rows` (perf plan T4-11, 2026-12-02: a row's staff group
## worked out once, a caster's ramp once a run of rows, what an impact leaves for its damage written
## when it is read, the rows before the first reaction, arc or death not walked for them) ask of the
## flashes, the motes, the sounds, the squashes and the shake exactly what the rows asked when each
## was played as a hand-sent event is (`_impact`, `_damage`, `_death_row`, one row at a time: the
## order of work before). Two Feels on buses of their own are handed the same dense frames (several
## ticks a frame; hits on bodies with and without their damage, walls, damage alone, deaths,
## reactions and arcs; more shown hits a frame than the hit flashes' share, staffs thinned by the
## hit shares, more sounds than a frame's), one read the old way and one by `read_rows`, and after
## every drawn frame what each was asked is compared: every flash slot, the mote pool's rows and
## counts, the sounds asked for, the squashes, the shake and what the last impact left.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const AudioScript := preload("res://core/audio/audio.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")

const DT: float = 1.0 / 60.0
const FRAMES: int = 10
## Ticks a drawn frame (the desktop's caps run three).
const TICKS: int = 3
const BODIES: int = 90
## Rows of each sort a tick.
const HITS: int = 110
const WALLS: int = 40
const CARDS: Array[StringName] = [&"", &"bolt", &"rune", &"wall", &"dash", &"no_such_card"]
const KINDS: Array[StringName] = [&"shot", &"shot", &"ray", &"status", &"heal", &"reaction", &""]
const REACTIONS: Array[StringName] = [&"shatter", &"thaw", &"flare", &"discharge"]
const SOUND: StringName = &"hit_sound"


class AskingRegistry:
	extends RegistryScript
	## The sound ids asked for, one per sound that would play.
	var asked: Array[StringName] = []

	func get_sound(id: StringName) -> AudioStream:
		asked.append(id)
		return null


## One side: its bus, manager, Feel, sounds and bodies, and the dice its rows are made by.
class Twin:
	var bus: EventsScript
	var mgr: ManagerScript
	var feel: FeelScript
	var registry: AskingRegistry
	var bodies: Array[Actor] = []
	var dead: Array[Actor] = []
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	## Whether its rows are read the old way (the test's `_read_as_before`).
	var as_before: bool = false
	## The frames whose rows took the hit flashes' whole share (counted on the side read the old way,
	## as its rows are read: Feel's step counts the next frame's from nothing).
	var full_frames: int = 0


var _sides: Array[Twin] = []


func after_each() -> void:
	for side in _sides:
		for body: Actor in side.bodies + side.dead:
			if is_instance_valid(body):
				body.free()
	_sides.clear()


func _side(as_before: bool) -> Twin:
	var side := Twin.new()
	side.as_before = as_before
	side.dice.seed = 20261202
	side.bus = own(EventsScript.new()) as EventsScript
	side.registry = own(AskingRegistry.new()) as AskingRegistry
	side.registry.scan()
	side.mgr = own(ManagerScript.new()) as ManagerScript
	side.mgr.events = side.bus
	side.mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	var actors := own(ActorSeats.table()) as ActorSeats.ActorsScript
	side.feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = SOUND
	side.feel.events = side.bus
	side.feel.registry = side.registry
	var audio: AudioScript = own(AudioScript.new()) as AudioScript
	audio.registry = side.registry
	root.add_child(audio)
	side.feel.audio = audio
	side.feel.actors = actors
	side.feel.drive_engine = false
	side.feel.preset = preset
	side.feel.projectiles = side.mgr
	root.add_child(side.feel)
	for n in BODIES:
		side.bodies.append(_body(actors, n))
	_sides.append(side)
	return side


## A body of its own art and colour, an actor of the enemy ramp.
func _body(actors: ActorSeats.ActorsScript, n: int) -> Actor:
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for x in 4:
		for y in 4:
			image.set_pixel(x, y, Color.from_hsv(float((n + y) % 7) / 7.0, 0.6, 0.4 + 0.15 * float(y)))
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = ImageTexture.create_from_image(image)
	var body := Actor.new()
	body.data = EnemyBase.new()
	body.data.hit_color = Color.from_hsv(float(n % 5) / 5.0, 0.7, 0.9)
	body.id = ActorSeats.enemy(actors)
	body.add_child(sprite)
	root.add_child(body)
	Actor.set_place_of(body, Vector2(20.0 + float((n * 37) % 600), 20.0 + float((n * 23) % 320)))
	return body


## A tick's rows, by the side's dice (the same on both sides): hits on bodies, most with their
## damage after them, walls, damage alone (a status's, a heal, an actor's own spell), and now and
## then a reaction with its arc and a death (its row, then `enemy_died` while it is told).
func _tick(side: Twin, quiet: bool) -> void:
	var table: HitTable = side.mgr.hit_table
	var dice: RandomNumberGenerator = side.dice
	side.mgr.step(DT)
	if quiet:
		return
	for n in HITS + WALLS:
		var caster: int = dice.randi_range(0, 3) if dice.randf() < 0.8 else side.bodies[dice.randi_range(0, side.bodies.size() - 1)].id
		if dice.randf() < 0.02:
			# A hit of no one's.
			caster = ActorsScript.NONE
		# A spell's tag (a caster's staff), an enemy's attack tag, or none.
		var tag: int = SpellTag.make(caster & 3, dice.randi_range(0, 2), dice.randi_range(0, 5), 1) if dice.randf() < 0.7 else dice.randi_range(0, 1) * 1000
		var card: StringName = CARDS[dice.randi_range(0, CARDS.size() - 1)]
		var core: Color = Color.from_hsv(dice.randf(), 0.8, 1.0)
		var look: int = dice.randi_range(0, 31)
		var way: Vector2 = Vector2.RIGHT.rotated(dice.randf() * TAU)
		if dice.randf() < float(WALLS) / float(HITS + WALLS):
			# A shot's end on a wall: a few spots, so most are past their spot's look.
			var spot: Vector2 = Vector2(float(dice.randi_range(0, 9)) * 64.0 + 3.0, float(dice.randi_range(0, 4)) * 64.0 + 5.0)
			table.write(caster, null, spot, way, tag, -1, 1, card, 0, core, look)
			continue
		var body: Actor = side.bodies[dice.randi_range(0, side.bodies.size() - 1)]
		var at: Vector2 = body.global_position - way * 6.0
		table.write(caster, body, at, way, tag, -1, 1, card, 0, core, look)
		var roll: float = dice.randf()
		if roll < 0.6:
			# Its damage, as Combat writes it after the hit (now and then a part of a point).
			table.write_damage(caster, body, body.id, body.global_position, dice.randf_range(0.2, 9.0), KINDS[dice.randi_range(0, 2)], -1, card, body.data.hit_color)
		elif roll < 0.7:
			# Damage alone (no impact of its own), on any body: a status's, a heal, its own spell.
			var other: Actor = side.bodies[dice.randi_range(0, side.bodies.size() - 1)]
			var by: int = other.id if dice.randf() < 0.3 else caster
			table.write_damage(by, other, other.id, other.global_position, 2.0, KINDS[dice.randi_range(0, KINDS.size() - 1)], -1, card, other.data.hit_color)
		elif roll < 0.73:
			var id: StringName = REACTIONS[dice.randi_range(0, REACTIONS.size() - 1)]
			table.write_reaction(caster, id, body.global_position, -1, tag, look)
			if id == &"discharge":
				table.write_arc(caster, body.global_position, side.bodies[dice.randi_range(0, side.bodies.size() - 1)].global_position)
		elif roll < 0.75 and side.bodies.size() > BODIES / 2:
			table.told = table.write_death(caster, body, body.global_position, -1, core, look, body.data.hit_color, tag)
			side.bus.enemy_died.emit(caster, body, body.global_position, -1)
			table.told = -1
			side.bodies.erase(body)
			side.dead.append(body)


## The rows of `table` read as before the fold (the body of `FeelHits.read_rows` as it was, row by
## row through the functions a hand-sent event is shown by), then forgotten.
func _read_as_before(feel: FeelScript, table: HitTable) -> void:
	var hits: FeelHits = feel._job_hits
	var kept: int = 0
	for row in table.rows:
		var what: int = table.kind[row]
		if what == HitTable.ROW_REACTION:
			feel._job_statuses.reaction(table.caster[row], table.reaction[row], table.at[row], table.tag[row], table.look[row], table.shot[row])
		elif what == HitTable.ROW_ARC:
			feel._job_statuses.arc(table.caster[row], table.at[row], table.heading[row])
		elif what == HitTable.ROW_DEATH:
			kept = hits._breaks_kept(kept, table.first + row)
	hits._breaks_kept(kept)
	for row in table.rows:
		var frame: int = FeelHits.ROW_FRAMES + table.tick[row]
		var what: int = table.kind[row]
		if what == HitTable.ROW_HIT or what == HitTable.ROW_WALL:
			hits._impact(table.caster[row], table.target_id[row] if what == HitTable.ROW_HIT else 0, table.at[row], table.heading[row], table.look_tag[row], table.card[row], table.core[row], table.look[row], true, frame)
		elif what == HitTable.ROW_DAMAGE:
			var body: int = table.target_id[row]
			hits._damage(table.caster[row], body, instance_from_id(body) as Node, table.actor[row], table.colour[row], table.amount[row], table.at[row], table.hit_kind[row], table.card[row], frame)
		elif what == HitTable.ROW_DEATH:
			hits._death_row(table, row)
	table.read_done()
	feel._dead_count = 0


## A drawn frame: the tick's end by hand (no Tick steps this manager), then Feel's step, its rows
## read first, the old way on the side that does.
func _frame(side: Twin) -> void:
	side.mgr.hand_views()
	if side.as_before:
		_read_as_before(side.feel, side.mgr.hit_view)
		if side.feel._job_flashes._hit_flashes_full():
			side.full_frames += 1
	side.feel.step(DT)


## The body `id` (an instance id) as its side's actor id: the same on both sides.
func _actor_of(id: int) -> int:
	var body := instance_from_id(id) as Actor if id != 0 else null
	return body.id if body != null else ActorsScript.NONE


## Everything `side`'s Feel was asked to show and sound so far, as lines.
func _asked(side: Twin) -> PackedStringArray:
	var feel: FeelScript = side.feel
	var out: PackedStringArray = PackedStringArray()
	for slot in feel.effect_slots:
		out.append("flash %d: %s" % [slot, str([feel._flash_kind[slot], feel._flash_at[slot], feel._flash_dir[slot], feel._flash_core[slot], feel._flash_ramp[slot], feel._flash_zoom[slot], feel._flash_look[slot], feel._flash_age[slot], feel._flash_seconds[slot], feel._flash_length[slot], feel._flash_light[slot], feel._flash_floor[slot], feel._flash_special[slot]])])
	out.append("flashes: next %d, shown %d, a cue's %d, unlit %s, a death's sound '%s'" % [feel._next_flash, feel._flashes_shown, feel._cue_flash, feel._cue_unlit, feel._sound_instead])
	var pool: Object = feel.motes()
	var buffers: Array = pool.get(&"_buffers")
	for n in buffers.size():
		out.append("motes %d: %d" % [n, hash(buffers[n])])
	out.append("motes: next %d, serial %d, written %d, cut %d, shared out %d" % [pool.get(&"_next"), pool.get(&"_serial"), pool.get(&"written"), pool.get(&"cut"), pool.hits.shared_out])
	out.append("sounds: %s" % str(side.registry.asked))
	out.append("hit sounds %d, voice %d, slot %d, at %s" % [feel._hit_sounds, feel._hit_voice, feel._hit_slot, str(feel._hit_position)])
	out.append("shake: %s %s" % [str(feel._trauma), str(feel.shake_offset)])
	out.append("impact left: %s" % str([_actor_of(feel._impact_target), feel._impact_caster, feel._impact_frame, feel._impact_looked, feel._impact_shown, feel._impact_at, feel._impact_aim, feel._impact_tag]))
	for at in feel._react_count:
		var sprite := instance_from_id(feel._react_sprites[at]) as Sprite2D
		out.append("squash %d: %s" % [at, str([feel._react_actor[at], feel._react_left[at], feel._react_total[at], feel._react_amount[at], feel._react_scale[at], sprite.scale if sprite != null else Vector2.ZERO, sprite != null and sprite.material != null])])
	out.append("juiced: %s %s %s" % [str(feel._juiced_frame), str(feel._juiced_by), str(feel._juiced_kind)])
	out.append("labels: %d" % feel.live_labels())
	return out


func test_dense_frames_of_rows_ask_what_they_asked_row_by_row() -> void:
	var before: Twin = _side(true)
	var after: Twin = _side(false)
	var most_rows: int = 0
	for frame in FRAMES:
		# A frame of no rows among them, and one of a single tick.
		for i in (1 if frame == 6 else TICKS):
			_tick(before, frame == 4)
			_tick(after, frame == 4)
		most_rows = maxi(most_rows, after.mgr.hit_table.rows)
		if frame == 7:
			# The cues read again (a part player changed, a cue file): the cards' kept impact cues too.
			before.feel._job_cues.forget_cues()
			after.feel._job_cues.forget_cues()
		_frame(before)
		_frame(after)
		var was: PackedStringArray = _asked(before)
		var now: PackedStringArray = _asked(after)
		check_equal(now.size(), was.size(), "frame %d: as much asked" % frame)
		for i in mini(was.size(), now.size()):
			if now[i] != was[i]:
				check_equal(now[i], was[i], "frame %d: asked as before" % frame)
				break
		for side: Twin in [before, after]:
			# Half of the dead are freed before the next frame, as the tick frees them.
			while side.dead.size() > 2:
				side.dead.pop_front().free()
	# The frames were dense enough to meet every cap the rows are counted toward.
	check(most_rows >= 100, "a tick wrote a crowd of rows (%d)" % most_rows)
	check(after.mgr.hit_view.first > 0, "rows of earlier frames were forgotten")
	check(before.full_frames > 0, "the hit flashes took their whole share in a frame")
	check(after.feel.motes().hits.shared_out > 0, "staffs' sprays were thinned by the hit shares")
	check(after.feel.motes().written > 0, "motes were written")
	check(after.registry.asked.size() > 0, "sounds were asked for")
	check(after.feel._react_count > 0, "bodies squashed")
	check(after.bodies.size() < BODIES, "bodies died")


## Every spell card's impact cue (and no card's, and an unknown card's), played for a hit whose
## motes do not spray by `FeelCues.play_impact` and by `play_cue` as it was before: the same asked,
## as a body's hit (counted toward the hit flashes' share, up to and past it) and as a wall's.
func test_every_card_s_impact_cue_plays_as_play_cue_plays_it() -> void:
	var before: Twin = _side(true)
	var after: Twin = _side(false)
	var cards: Array[StringName] = [&"", &"no_such_card"]
	cards.append_array(after.registry.get_ids(&"spells"))
	var alone: int = 0
	var whole: int = 0
	for hit_flash: bool in [true, false]:
		for n in cards.size() * 3:
			var card: StringName = cards[n % cards.size()]
			var caster: int = n % 4
			var at: Vector2 = Vector2(40.0 + float(n % 50) * 9.0, 60.0 + float(n % 7) * 30.0)
			var way: Vector2 = Vector2.RIGHT.rotated(float(n))
			var core: Color = Color.from_hsv(float(n % 9) / 9.0, 0.8, 1.0)
			var tag: int = SpellTag.make(caster, n % 3, 1, 1)
			# A wizard's hat ramp, or the enemies'.
			var ramp: int = caster if n % 5 != 0 else ActorsScript.RAMP_ENEMY
			for side: Twin in [before, after]:
				var feel: FeelScript = side.feel
				# A hit framed whose motes do not spray (`Spectacle.begin_hit_of` told no).
				feel.spectacle()._hit_held = true
				feel.spectacle()._hit_on = false
				feel._hit_flash = hit_flash
				if side.as_before:
					var cues: Array = feel._job_cues._carrier_card_cues_of(card)
					feel._job_cues.play_cue(cues[FeelScript.CUE_IMPACT] as StringName, caster, at, way, cues[FeelScript.CUE_RADIUS] as float, core, n % 32, ActorsScript.NONE, -1, -1, tag, true, FeelScript.NO_BODY, ramp)
				else:
					feel._job_cues.play_impact(card, caster, ramp, at, way, core, n % 32, tag, true)
				feel._hit_flash = false
				feel.spectacle().end_hit()
			var was: PackedStringArray = _asked(before)
			var now: PackedStringArray = _asked(after)
			for i in was.size():
				if now[i] != was[i]:
					check_equal(now[i], was[i], "card '%s' (hit flash %s): asked as play_cue asks" % [card, hit_flash])
					return
			if hit_flash and n == cards.size() * 3 - 1:
				check(after.feel._job_flashes._hit_flashes_full(), "the hits' flashes ran past their share")
		before.feel.step(DT)
		after.feel.step(DT)
	for card: StringName in cards:
		if after.feel._impact_looks.has(card):
			if (after.feel._impact_looks[card] as RefCounted).get(&"flashes").is_empty():
				whole += 1
			else:
				alone += 1
	check(alone > 0, "cards' impact cues were played as their flashes alone (%d)" % alone)
	check(whole > 0, "and others whole, by play_cue (%d)" % whole)
