extends "res://tests/support/suite.gd"
## The hit table a drawn frame reads is not the one a tick writes (perf plan T4-10b): the tick's
## rows are handed to the manager's view's table (`hit_view`) at the tick's end, after the rows of
## earlier ticks not yet read, and Feel reads and forgets only those. So the next tick's rows, a
## slot's next shot and a freed body change nothing of what a frame shows, a death heard as it was
## sent finds its row in the view's table by its number (`HitTable.number_of`), whichever tick wrote
## it, and a view's table no frame reads stays bounded (`HitTable.MOST_HELD`). The ticks are played
## by hand as the Tick plays them: the manager's step, the rows and their events, `hand_hits`.

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const RegistryScript := preload("res://core/registry/registry.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const MotesScript := preload("res://gameplay/feel/mote.gd")
const TickScript := preload("res://core/sim/tick.gd")

const DT: float = 1.0 / 60.0
## A drawn frame short enough that nothing shown in it ends.
const FRAME: float = 0.001
const RED: Color = Color("d93b3b")
const BLUE: Color = Color("3b9bd9")
const GREEN: Color = Color("3bd96a")

var registry: RegistryScript
var bus: EventsScript
var feel: FeelScript
var mgr: ManagerScript
var actors: ActorSeats.ActorsScript
var bodies: int = 0


func before_each() -> void:
	registry = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	bus = own(EventsScript.new()) as EventsScript
	mgr = own(ManagerScript.new()) as ManagerScript
	mgr.events = bus
	mgr.set_bounds(Rect2(0.0, 0.0, 640.0, 360.0))
	feel = own(FeelScript.new()) as FeelScript
	var preset := FeelPresetScript.new()
	preset.hit_sound = &""
	feel.events = bus
	feel.registry = registry
	actors = own(ActorSeats.table()) as ActorSeats.ActorsScript
	feel.actors = actors
	feel.drive_engine = false
	feel.preset = preset
	feel.projectiles = mgr
	root.add_child(feel)
	bodies = 0


## An enemy of its own colour and its own art (so its death's motes have a colour source of their
## own), an actor of the enemy ramp, not owned (a test frees it, as a tick frees its dead).
func _enemy(at: Vector2, colour: Color) -> Actor:
	bodies += 1
	var image := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	for x in 4:
		for y in 4:
			image.set_pixel(x, y, Color.from_hsv(float((bodies + y) % 7) / 7.0, 0.6, 0.4 + 0.15 * float(y)))
	var sprite := Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = ImageTexture.create_from_image(image)
	var enemy := Actor.new()
	enemy.data = EnemyBase.new()
	enemy.data.hit_color = colour
	enemy.id = ActorSeats.enemy(actors)
	enemy.add_child(sprite)
	root.add_child(enemy)
	Actor.set_place_of(enemy, at)
	return enemy


## A shot's hit on `target` as the manager and Combat send it: its row and impact, then its damage's
## row and events.
func _hit(caster: int, target: Actor, at: Vector2, way: Vector2, damage: float) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write(caster, target, at, way, 0, -1, 1, &"", 0, Color.WHITE, 0)
	bus.projectile_impact.emit(caster, target, at, way)
	table.told = table.write_damage(caster, target, target.id, target.global_position, damage, &"shot", -1, &"", target.data.hit_color)
	bus.hit_landed.emit(caster, target, damage, target.global_position, &"shot", -1, &"")
	bus.damage_dealt.emit(caster, target, damage, target.global_position)
	table.told = -1


## Its death as Combat sends it, by the shot `slot` (-1 for none): its row with that shot's spell
## tag, then `enemy_died` while it is told.
func _death(killer: int, enemy: Actor, slot: int = -1) -> void:
	var table: HitTable = mgr.hit_table
	table.told = table.write_death(killer, enemy, enemy.global_position, slot, Color.WHITE, 0, enemy.data.hit_color, mgr.get_tag_of(slot))
	bus.enemy_died.emit(killer, enemy, enemy.global_position, slot)
	table.told = -1


## Every column of the tick's table written over, as later ticks would: nothing a frame shows may
## come from it.
func _scribble() -> void:
	var table: HitTable = mgr.hit_table
	table.kind.fill(HitTable.ROW_ARC)
	table.tick.fill(-7)
	table.caster.fill(3)
	table.target_id.fill(1)
	table.actor.fill(0)
	table.at.fill(Vector2(-999.0, -999.0))
	table.heading.fill(Vector2.UP)
	table.tag.fill(99)
	table.look_tag.fill(99)
	table.shot.fill(5)
	table.amount.fill(77.0)
	table.core.fill(GREEN)
	table.look.fill(255)
	table.colour.fill(GREEN)
	table.hit_kind.fill(&"heal")
	table.card.fill(&"beam")
	table.reaction.fill(&"thaw")


## The live sprays in the order shown: [where, core colour] each.
func _sprays() -> Array:
	var out: Array = []
	var spray: int = int(feel._job_flashes._flash_codes.get(&"spray", -1))
	for slot in feel.effect_slots:
		if feel._flash_seconds[slot] > 0.0 and feel._flash_kind[slot] == spray:
			out.append([feel._flash_at[slot], feel._flash_core[slot]])
	return out


func test_the_frame_shows_each_tick_s_rows_as_they_were_handed_over() -> void:
	var a: Actor = _enemy(Vector2(100.0, 50.0), RED)
	var b: Actor = _enemy(Vector2(300.0, 50.0), BLUE)
	var c: Actor = _enemy(Vector2(500.0, 50.0), GREEN)
	# The first tick: its rows, handed over at its end.
	mgr.step(DT)
	_hit(0, a, Vector2(92.0, 50.0), Vector2.RIGHT, 5.0)
	mgr.hand_hits()
	check_equal(mgr.hit_view.rows, 2, "the first tick's rows are the view's")
	check_equal(mgr.hit_table.rows, 0, "and no longer the tick's")
	# The second tick of the frame writes the same rows of the tick's table.
	mgr.step(DT)
	check_equal(mgr.hit_view.rows, 2, "a tick's start forgets nothing of the view's")
	_hit(1, b, Vector2(308.0, 50.0), Vector2.LEFT, 5.0)
	check_equal(mgr.hit_view.target_id[0], a.get_instance_id(), "the view's rows are untouched by the tick's writing")
	check(mgr.hit_view.at[0] == Vector2(92.0, 50.0) and mgr.hit_view.colour[1] == RED, "as they were")
	mgr.hand_hits()
	check_equal(mgr.hit_view.rows, 4, "the second tick's rows after the first's")
	check_equal(mgr.hit_view.tick[2], mgr.hit_view.tick[0] + 1, "each stamped with its tick")
	# A third tick begins and writes before the frame; its rows are not handed over yet (the frame
	# comes before its end), and the tick's table is written all over.
	mgr.step(DT)
	_scribble()
	a.free()
	b.free()
	check_equal(feel.flashes_of(&"spray"), 0, "nothing shown in the ticks")
	feel.step(FRAME)
	var sprays: Array = _sprays()
	check_equal(sprays.size(), 2, "both ticks' hits sprayed")
	if sprays.size() == 2:
		check_equal(sprays[0], [Vector2(92.0, 50.0), RED], "the first tick's first, as it was sent")
		check_equal(sprays[1], [Vector2(308.0, 50.0), BLUE], "then the second's")
	check_equal(mgr.hit_view.rows, 0, "the view's rows forgotten once read")
	# The third tick's own rows come at the next frame, after its end.
	_hit(2, c, Vector2(492.0, 50.0), Vector2.RIGHT, 5.0)
	mgr.hand_hits()
	feel.step(FRAME)
	sprays = _sprays()
	check_equal(sprays.size(), 3, "the third tick's hit at the next frame")
	if sprays.size() == 3:
		check_equal(sprays[2], [Vector2(492.0, 50.0), GREEN], "as it was sent")
	c.free()


func test_a_view_with_no_reader_is_handed_nothing() -> void:
	mgr.hit_view.hold(false)
	var a: Actor = _enemy(Vector2(100.0, 50.0), RED)
	mgr.step(DT)
	mgr.hit_table.write(0, a, Vector2(92.0, 50.0), Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	mgr.hand_hits()
	check_equal(mgr.hit_view.rows, 0, "nothing handed to a table nobody reads")
	check_equal(mgr.hit_table.rows, 1, "the row stays the tick's")
	mgr.step(DT)
	check_equal(mgr.hit_table.rows, 0, "until the next tick forgets it")
	a.free()


func test_a_row_being_sent_is_not_handed_over() -> void:
	var a: Actor = _enemy(Vector2(100.0, 50.0), RED)
	var table: HitTable = mgr.hit_table
	table.told = table.write(0, a, Vector2(92.0, 50.0), Vector2.RIGHT, 0, -1, 1, &"", 0, Color.WHITE, 0)
	mgr.hand_hits()
	check_equal(table.rows, 1, "the row named `told` stays where its number is read")
	table.told = -1
	mgr.hand_hits()
	check_equal(mgr.hit_view.rows, 1, "handed over once it is sent")
	a.free()


## Three ticks in one frame, a death in each at the same row of the tick's table: each kept death
## (read from its body after its event, `_keep_dead`) names its own row of the view's table, and its
## row finds it.
func test_a_death_finds_its_row_through_the_hand_over_with_several_ticks_a_frame() -> void:
	# An earlier frame, so a row's number is neither its row in the tick's table nor in the view's.
	var first: Actor = _enemy(Vector2(40.0, 200.0), RED)
	mgr.step(DT)
	_hit(0, first, Vector2(32.0, 200.0), Vector2.RIGHT, 1.0)
	mgr.hand_hits()
	feel.step(FRAME)
	first.free()
	check(mgr.hit_view.first > 0 and mgr.hit_table.first > 0, "rows were written and read before")
	var view: HitTable = mgr.hit_view
	var dead: Array[int] = []
	for tick in 3:
		mgr.step(DT)
		var body: Actor = _enemy(Vector2(100.0 + 150.0 * float(tick), 50.0), [RED, BLUE, GREEN][tick])
		_hit(tick, body, body.global_position + Vector2(-8.0, 0.0), Vector2.RIGHT, 5.0)
		check_equal(mgr.hit_table.rows, 2, "tick %d: its death is row 2 of the tick's table" % tick)
		_death(tick, body)
		dead.append(body.get_instance_id())
		mgr.hand_hits()
		# The tick frees its dead.
		body.free()
	_scribble()
	check_equal(view.rows, 9, "three ticks' rows wait for the frame")
	check_equal(feel._dead_count, 3, "three deaths kept, each read from its body")
	var sources: Array[int] = []
	for at in feel._dead_count:
		var row: int = feel._dead_row[at] - view.first
		check_equal(row, 3 * at + 2, "death %d names its own row of the view's table" % at)
		if row >= 0 and row < view.rows:
			check_equal(view.kind[row], HitTable.ROW_DEATH, "a death's row")
			check_equal(view.target_id[row], dead[at], "of its own body")
			check_equal(view.colour[row], [RED, BLUE, GREEN][at], "in its own colour")
		sources.append(feel._dead_source[at])
	check(sources[2] >= 0 and sources[2] != sources[0] and sources[2] != sources[1], "each body's art its own colour source")
	feel.step(FRAME)
	check_equal(feel.flashes_of(&"puff"), 3, "each death's cue shown")
	# The last cue played is the last tick's death's: with its own body's colour source, so its row
	# found the death kept for it and no other.
	check_equal(feel._job_cues._cue_contexts[0].surface, sources[2], "the last death's row found what its body gave")
	check_equal(feel._job_cues._cue_contexts[0].body, GREEN, "in its body's colour")
	check_equal(feel._dead_count, 0, "and the kept deaths forgotten")


## The killing shot's spell tag is the death row's, read as the death is sent: its slot is another
## shot's by the frame.
func test_a_death_s_cue_takes_its_shot_s_tag_from_its_row() -> void:
	var enemy: Actor = _enemy(Vector2(100.0, 50.0), RED)
	mgr.step(DT)
	var slot: int = mgr.spawn(0, Vector2(90.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 11)
	_death(0, enemy, slot)
	mgr.hand_hits()
	enemy.free()
	# The next tick ends the shot and another spell's takes its slot.
	mgr.step(DT)
	mgr.clear()
	var next: int = mgr.spawn(1, Vector2(300.0, 50.0), Vector2(60.0, 0.0), 5.0, 4.0, ManagerScript.LAYER_ENEMY, 0, 22)
	check_equal(next, slot, "the slot is another shot's")
	check_equal(mgr.get_tag_of(slot), 22, "of another spell")
	feel.step(FRAME)
	check_equal(feel.flashes_of(&"puff"), 1, "the death's cue shown")
	check_equal(feel._job_cues._cue_contexts[0].tag, 11, "of the spell that killed it, not its slot's now")


## No frame reads: the view's table forgets its rows at the tick's start once MOST_HELD wait, and a
## death written after is still found by its number.
func test_a_view_no_frame_reads_stays_bounded_and_later_deaths_still_match() -> void:
	var view: HitTable = mgr.hit_view
	var table: HitTable = mgr.hit_table
	var a_tick: int = 600
	# A death early on, whose row is forgotten before any frame.
	var early: Actor = _enemy(Vector2(100.0, 50.0), RED)
	mgr.step(DT)
	_death(0, early)
	mgr.hand_hits()
	early.free()
	var most: int = 0
	var forgot: bool = false
	for tick in 40:
		mgr.step(DT)
		forgot = forgot or view.rows == 0
		for i in a_tick:
			table.write(0, null, Vector2(float(i), 10.0), Vector2.DOWN, 0, -1, 0, &"", 0, Color.WHITE, 0)
		mgr.hand_hits()
		most = maxi(most, view.rows)
	check(forgot, "the view's rows were forgotten with no frame to read them")
	check(most >= HitTable.MOST_HELD and most < HitTable.MOST_HELD + a_tick, "never more than MOST_HELD and a tick's rows (most %d)" % most)
	check(view.caster.size() >= HitTable.MOST_HELD, "the view's table grew to hold them")
	check_equal(feel._dead_count, 1, "the early death still kept")
	# A death now, at the same row of the tick's table as the early one's.
	mgr.step(DT)
	var late: Actor = _enemy(Vector2(300.0, 50.0), BLUE)
	_death(1, late)
	mgr.hand_hits()
	late.free()
	check_equal(feel._dead_count, 2, "both kept")
	var row: int = feel._dead_row[1] - view.first
	check(row >= 0 and row < view.rows and view.kind[row] == HitTable.ROW_DEATH and view.colour[row] == BLUE, "the late death names its row of the view's table")
	check(feel._dead_row[0] < view.first, "the early one's row is gone")
	var source: int = feel._dead_source[1]
	check(source >= 0 and source != feel._dead_source[0], "each body's art its own colour source")
	feel.step(FRAME)
	check_equal(feel.flashes_of(&"puff"), 1, "one death's cue: the row that is left")
	check_equal(feel._job_cues._cue_contexts[0].surface, source, "with what its own body gave")
	check_equal(feel._dead_count, 0, "and both kept deaths forgotten")


## The kind of each mote written from the mote row `from` on.
func _mote_kinds(from: int) -> Array[int]:
	var out: Array[int] = []
	var motes: MotesScript = feel.motes()
	for row in range(from, motes.next_row()):
		out.append(roundi(motes.row_data(row)[MotesScript.ROW_KIND] * MotesScript.KIND_CODE))
	return out


## A death's break is given off in the order sent among the reactions (perf plan H3d2), by its
## row's number: before a reaction sent after it, in a later frame than the table's first too.
func test_a_death_s_break_keeps_its_place_among_the_reactions_by_its_row_s_number() -> void:
	var motes: MotesScript = feel.motes()
	check(motes != null, "Feel has motes")
	if motes == null:
		return
	# A frame of a death alone, then one of a reaction alone: the kind of each one's first mote.
	var alone: Actor = _enemy(Vector2(100.0, 50.0), RED)
	mgr.step(DT)
	_death(0, alone)
	mgr.hand_hits()
	alone.free()
	var start: int = motes.next_row()
	feel.step(FRAME)
	var of_break: Array[int] = _mote_kinds(start)
	mgr.step(DT)
	mgr.hit_table.told = mgr.hit_table.write_reaction(0, &"thaw", Vector2(400.0, 200.0), -1, 0, 0)
	bus.reaction_triggered.emit(0, &"thaw", Vector2(400.0, 200.0), -1)
	mgr.hit_table.told = -1
	mgr.hand_hits()
	start = motes.next_row()
	# (Long enough that the reaction's cue is due again below.)
	feel.step(1.0)
	var of_reaction: Array[int] = _mote_kinds(start)
	check(not of_break.is_empty() and not of_reaction.is_empty(), "each gives off motes")
	if of_break.is_empty() or of_reaction.is_empty():
		return
	check(of_break[0] != of_reaction[0], "of kinds of their own")
	# Now a death, then a reaction sent after it, in one tick.
	var body: Actor = _enemy(Vector2(100.0, 50.0), BLUE)
	mgr.step(DT)
	_death(0, body)
	mgr.hit_table.told = mgr.hit_table.write_reaction(0, &"thaw", Vector2(400.0, 200.0), -1, 0, 0)
	bus.reaction_triggered.emit(0, &"thaw", Vector2(400.0, 200.0), -1)
	mgr.hit_table.told = -1
	mgr.hand_hits()
	body.free()
	start = motes.next_row()
	feel.step(FRAME)
	var both: Array[int] = _mote_kinds(start)
	check(both.size() > of_break.size(), "the break's motes and the reaction's")
	if not both.is_empty():
		check_equal(both[0], of_break[0], "the break's first, as it was sent before the reaction")


## Under a Tick the manager hands its rows over itself, at each tick's end (`SimArea.hands_views`,
## as its `_ready` joins the game's): three ticks in a frame, each writing rows in a later step,
## and the frame shows them all with no hand-over of its own.
func test_a_tick_hands_its_rows_over_at_its_end() -> void:
	root.add_child(mgr)
	var tick := own(TickScript.new()) as TickScript
	var foes: Array[Actor] = [_enemy(Vector2(100.0, 50.0), RED), _enemy(Vector2(300.0, 50.0), BLUE), _enemy(Vector2(500.0, 50.0), GREEN)]
	var ran: Array[int] = [0]
	# Combat's step, after the manager's: a hit on this tick's body.
	var later := func(_delta: float) -> void:
		var foe: Actor = foes[ran[0]]
		_hit(ran[0], foe, foe.global_position + Vector2(-8.0, 0.0), Vector2.RIGHT, 5.0)
		ran[0] += 1
	tick.add_area(&"Projectiles", mgr).steps(&"Projectiles", mgr.step).steps(&"Combat", later).fresh_because("a test's").hands_views(mgr.hand_hits)
	for i in 3:
		tick.run(TickScript.DT)
		check_equal(mgr.hit_table.rows, 0, "tick %d: no row left in the tick's table at its end" % i)
		check_equal(mgr.hit_view.rows, 2 * (i + 1), "tick %d: its rows after the earlier ticks' in the view's" % i)
	_scribble()
	var first: int = mgr.hit_table.first
	feel.step(FRAME)
	check_equal(mgr.hit_table.first, first, "the frame's read took nothing from the tick's table")
	var sprays: Array = _sprays()
	check_equal(sprays.size(), 3, "every tick's hit sprayed")
	if sprays.size() == 3:
		check_equal([sprays[0][1], sprays[1][1], sprays[2][1]], [RED, BLUE, GREEN], "in the order of the ticks")
	for foe in foes:
		foe.free()
