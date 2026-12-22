class_name HitTable
extends RefCounted
## The hits the projectile manager sent since its last step began (perf plan, change 3, H1;
## docs/milestones/perf-plan.md): one row for each hit on a body, in the order they were sent. A
## row is a hit pass's merged hit (`HitBatch`: a caster's spell on one body, `count` hits) or one
## ray's or sweep's hit (`count` 1, no shot), with its first shot's look (carrier card, body, core,
## look bits).
##
## The manager writes a row (`write`), sends its `projectile_impact` and `projectile_hit` as before,
## then hands it to the table's applier (`apply`): Combat's `apply_hit_row`, so Combat applies every
## hit the manager sends in one function, in the order it is sent, and after the hit's other
## listeners (Spells' first, as today). While a row's `projectile_hit` goes out, `sending` names it,
## so the applier's own listener on that event leaves it to `apply` (a hit sent by hand, a test's,
## is heard there alone).
##
## The table also keeps what the hits looked like, for the drawing (perf plan H2): an impact on no
## body (a shot's end on a wall, a ray's spark at a wall it met: `ROW_WALL`, never applied), and the
## damage and deaths Combat deals (`ROW_DAMAGE`, `ROW_DEATH`, `write_damage`, `write_death`), and
## its element reactions and their arcs (`ROW_REACTION`, `ROW_ARC`, `write_reaction`, `write_arc`;
## perf plan H3d), each a row in the order sent, between the hits that dealt them. A row says what
## its look needs from the
## moment it was sent (the body's instance id, actor id and own colour; the impact's look tag), so
## it is read after the tick, when its body may be gone. While a row's own events go out, `told`
## names it, so a reader that also listens to those events (for the ones sent by hand) leaves them.
##
## Two tables (perf plan T4-10b): the tick's, which the simulation writes (the manager's
## `hit_table`), and the view's, which the drawing reads (the manager's `hit_view`, the tick's
## table's `view`). The tick's rows are forgotten when a tick begins (`begin_tick`, the manager's
## step, the tick's first). A reader (Feel) holds the view's table (`hold`), and the tick's rows are
## then handed to it (`hand`) at the tick's end, and before any are forgotten: put after the rows
## of earlier ticks not yet read, every tick's when a frame runs several. The reader reads the
## view's table once a drawn frame and forgets its rows (`read_done`); it never reads or writes
## the tick's. `tick` stamps each row with the ticks begun so far, so the reader tells one tick's
## rows from the next. At most MOST_HELD rows wait for a reader that never reads (a frame that
## never comes): past that, the next hand-over (and a tick's start, stepped by hand) forgets the
## view's rows. With no reader nothing is handed over. In a Tick's steps the tick's start hands
## nothing (`begin_tick`): the hand-over is the close's, on the main thread (perf plan T4-11h, R3).
##
## A row keeps its number through the hand-over: `first` is the number of a table's row 0 among all
## the rows ever written (`number_of`), so a reader that heard of a row as it was sent (a death,
## `told`) finds it in the view's table, whichever tick wrote it and whatever was forgotten since.
##
## Sized once: `FIRST_ROWS` rows to start, doubled when a tick sends more, never shrunk (no
## per-tick allocation once the crowd has been met). A hand-over to a view with no rows waiting (a
## frame a tick) swaps the two tables' columns and copies nothing; to one with rows waiting it
## copies row by row. Not state (core/sim/README.md): the game reads rows only while they are sent,
## the drawing after, from its own table; the manager's DERIVED `hit_table` and `hit_view`.

const FIRST_ROWS: int = 256
## The elements of a plain hit.
const NO_ELEMENTS: Array[StringName] = []
## The most rows kept for a reader that has not read them (see the class doc).
const MOST_HELD: int = 8192
## `write`'s `shown_tag` when the impact is drawn with the row's own spell tag.
const SPELL_TAG: int = -1
## What a row is: a hit on a body (applied), an impact on no body, a body's damage, a death, an
## element reaction, a discharge's arc.
const ROW_HIT: int = 0
const ROW_WALL: int = 1
const ROW_DAMAGE: int = 2
const ROW_DEATH: int = 3
const ROW_REACTION: int = 4
const ROW_ARC: int = 5
## Not state: the rows are read only while they are sent (and by the drawing), and the applier is
## set up by Combat.
const DERIVED: Array[StringName] = [&"rows", &"kind", &"tick", &"caster", &"target", &"target_id", &"actor", &"at", &"heading", &"tag", &"look_tag", &"shot", &"count", &"amount", &"hit_kind", &"reaction", &"card", &"body", &"core", &"look", &"colour", &"elements", &"sending", &"told", &"applier", &"ticks", &"held", &"first", &"view"]

## The rows written since the last `empty`.
var rows: int = 0
## Each row's kind (ROW_*) and the tick it was sent in (`ticks` then). A column a row's kind does
## not write holds an older row's value: read only those of its kind.
var kind: PackedByteArray = PackedByteArray()
var tick: PackedInt32Array = PackedInt32Array()
## Each row's caster (the attacker of a damage, the killer of a death), body (null for none; read
## only while it is sent, as it may be freed after), that body's instance id (0 for none) and actor
## id (Actors.NONE for no actor), point, heading, spell tag, the tag its impact is drawn with (the
## manager's `impact_tag` while it is sent: a ray's is 0), shot (the manager's slot; -1 for a ray's
## hit, or a slot taken since), hits it stands for, damage dealt, hit kind (Combat's `KIND_*`, a
## damage's), and its look: carrier card, shot body, core colour and look bits (a death's: its
## killing shot's, with that shot's spell tag in `tag`); and a damage's or a death's body's own colour (its data's `hit_color`).
var caster: PackedInt32Array = PackedInt32Array()
var target: Array[Node] = []
var target_id: PackedInt64Array = PackedInt64Array()
var actor: PackedInt32Array = PackedInt32Array()
var at: PackedVector2Array = PackedVector2Array()
var heading: PackedVector2Array = PackedVector2Array()
var tag: PackedInt64Array = PackedInt64Array()
var look_tag: PackedInt64Array = PackedInt64Array()
var shot: PackedInt32Array = PackedInt32Array()
var count: PackedInt32Array = PackedInt32Array()
var amount: PackedFloat32Array = PackedFloat32Array()
var hit_kind: Array[StringName] = []
## A reaction row's reaction id.
var reaction: Array[StringName] = []
var card: Array[StringName] = []
var body: PackedInt32Array = PackedInt32Array()
var core: PackedColorArray = PackedColorArray()
var look: PackedInt32Array = PackedInt32Array()
var colour: PackedColorArray = PackedColorArray()
## A damage row's elements in order (its hit profile's `element_ids`, shared and never written after
## it is made; empty for a plain hit), so the drawing sounds a hit in its elements.
var elements: Array[Array] = []
## The row whose own events are being sent (its impact, its damage's, its death's), -1 when none (a
## nested one gives the outer back): a reader that listens to them for hand-sent ones leaves these
## to the rows.
var told: int = -1
## The ticks begun (`begin_tick`), and whether a reader keeps the rows until it has read them (the
## view's table).
var ticks: int = 0
var held: bool = false
## The number of row 0 among every row ever written to the tick's table (see the class doc): a
## table's row `row` is the row `first + row` (`number_of`), in the tick's table and the view's.
var first: int = 0
## The view's table, which the rows are handed to (`hand`); null for none (and in the view's own).
var view: HitTable = null
## The row whose `projectile_hit` is being sent, -1 when none (a nested send keeps the outer one's
## and gives it back).
var sending: int = -1
## Called with (table, row) once a row's `projectile_hit` has been heard (`apply`); none by default.
var applier: Callable = Callable()


func _init() -> void:
	_fit(FIRST_ROWS)


## Every row forgotten (a reader has read them, or a test's): the next row's number goes on.
func empty() -> void:
	first += rows
	rows = 0


## A tick begins (the manager's step, the tick's first): the rows are forgotten, handed to the
## view's table first if a reader holds it (`hand`: those written since the tick's end). A view's
## table that waits with MOST_HELD rows or more forgets them. In a Tick's steps (`hands` false,
## perf plan T4-11h, R3) the view's table is the frame's and the step touches nothing of it: rows
## written since the tick's end (outside a tick, a test's) are kept for a reader that holds the
## view's table, and the close hands them with the tick's own (`hand`).
func begin_tick(hands: bool = true) -> void:
	if not hands:
		ticks += 1
		if view == null or not view.held:
			empty()
		return
	hand()
	ticks += 1
	empty()
	if view != null and view.rows >= MOST_HELD:
		view.empty()


## A reader keeps the rows handed to this table (`on`; the view's) until it has read them
## (`read_done`), or no longer: its rows are forgotten, and no more are handed to it.
func hold(on: bool) -> void:
	held = on
	if not on:
		empty()


## The reader has read every row: they are forgotten.
func read_done() -> void:
	empty()


## The number of the row `row` among every row ever written (`first`).
func number_of(row: int) -> int:
	return first + row


## The rows handed to the view's table, after those it holds, and forgotten here: at the tick's end
## (`ProjectileManager.hand_hits`), and before a tick's start forgets them (rows written
## outside a tick; the reader hands none over). Nothing with no view, a view nobody holds, no rows, or a row
## being sent (`told`, `sending`: it is handed once sent). Every column but `target` (a body is
## named by `target_id` after the tick; the view's `target` is never written).
func hand() -> void:
	assert(not SimDoors.watched or SimDoors.handed(&"HitTable.hand"))
	var to: HitTable = view
	if rows == 0 or to == null or not to.held or told >= 0 or sending >= 0:
		return
	if to.rows >= MOST_HELD:
		# No frame read them (see the class doc): the view's table is bounded here too, since a tick's
		# start leaves it alone in a Tick's steps (`begin_tick`).
		to.empty()
	if to.rows > 0 and to.first + to.rows != first:
		# Rows between its last and these were forgotten unhanded (`empty`, a test's): its own would
		# be numbered wrong, so they are forgotten too.
		to.empty()
	if to.rows == 0:
		to.first = first
		to.rows = rows
		_swap_columns(to)
	else:
		_append_to(to)
	empty()


## This table's columns and `to`'s change places (but `target`): no row is copied. Every column of
## `_fit` but `target` is here and in `_append_to`: a new column joins all three
## (tests/core/test_hit_table.gd holds the sizes alike).
func _swap_columns(to: HitTable) -> void:
	var bytes: PackedByteArray = kind
	kind = to.kind
	to.kind = bytes
	var ints: PackedInt32Array = tick
	tick = to.tick
	to.tick = ints
	ints = caster
	caster = to.caster
	to.caster = ints
	ints = actor
	actor = to.actor
	to.actor = ints
	ints = shot
	shot = to.shot
	to.shot = ints
	ints = count
	count = to.count
	to.count = ints
	ints = body
	body = to.body
	to.body = ints
	ints = look
	look = to.look
	to.look = ints
	var longs: PackedInt64Array = target_id
	target_id = to.target_id
	to.target_id = longs
	longs = tag
	tag = to.tag
	to.tag = longs
	longs = look_tag
	look_tag = to.look_tag
	to.look_tag = longs
	var points: PackedVector2Array = at
	at = to.at
	to.at = points
	points = heading
	heading = to.heading
	to.heading = points
	var floats: PackedFloat32Array = amount
	amount = to.amount
	to.amount = floats
	var colours: PackedColorArray = core
	core = to.core
	to.core = colours
	colours = colour
	colour = to.colour
	to.colour = colours
	var names: Array[StringName] = hit_kind
	hit_kind = to.hit_kind
	to.hit_kind = names
	names = reaction
	reaction = to.reaction
	to.reaction = names
	names = card
	card = to.card
	to.card = names
	var lists: Array[Array] = elements
	elements = to.elements
	to.elements = lists
	# Each table's own `target` as long as the columns it took.
	if target.size() < caster.size():
		target.resize(caster.size())
	if to.target.size() < to.caster.size():
		to.target.resize(to.caster.size())


## This table's rows copied after `to`'s (every column but `target`), `to` grown to hold them.
func _append_to(to: HitTable) -> void:
	var size: int = to.caster.size()
	if to.rows + rows > size:
		while size < to.rows + rows:
			size *= 2
		to._fit(size)
	var at_row: int = to.rows
	for row in rows:
		to.kind[at_row] = kind[row]
		to.tick[at_row] = tick[row]
		to.caster[at_row] = caster[row]
		to.target_id[at_row] = target_id[row]
		to.actor[at_row] = actor[row]
		to.at[at_row] = at[row]
		to.heading[at_row] = heading[row]
		to.tag[at_row] = tag[row]
		to.look_tag[at_row] = look_tag[row]
		to.shot[at_row] = shot[row]
		to.count[at_row] = count[row]
		to.amount[at_row] = amount[row]
		to.hit_kind[at_row] = hit_kind[row]
		to.reaction[at_row] = reaction[row]
		to.card[at_row] = card[row]
		to.body[at_row] = body[row]
		to.core[at_row] = core[row]
		to.look[at_row] = look[row]
		to.colour[at_row] = colour[row]
		to.elements[at_row] = elements[row]
		at_row += 1
	to.rows = at_row


## A new row, returned: `count` hits of `who`'s spell `spell` on `node` at `point` going `way`, by
## the shot in `slot` (-1 for none), with that shot's look; its impact drawn with `shown_tag` (the
## manager's `impact_tag` as it sends it). `node` null is an impact on no body (ROW_WALL).
func write(who: int, node: Node, point: Vector2, way: Vector2, spell: int, slot: int, hits: int, carrier_card: StringName, shot_body: int, colour: Color, look_bits: int, shown_tag: int = SPELL_TAG) -> int:
	var row: int = _next(ROW_HIT if node != null else ROW_WALL, who, node, point)
	heading[row] = way
	tag[row] = spell
	look_tag[row] = spell if shown_tag == SPELL_TAG else shown_tag
	shot[row] = slot
	count[row] = hits
	card[row] = carrier_card
	body[row] = shot_body
	core[row] = colour
	look[row] = look_bits
	return row


## A damage row, returned: `by` dealt `dealt` to `node` (actor `id`, its own colour `own`) at
## `point`, a hit of kind `what` by the shot `slot` (-1 for none) of the carrier card `carrier_card`,
## in the elements `of` (kept as it is, not copied).
func write_damage(by: int, node: Node, id: int, point: Vector2, dealt: float, what: StringName, slot: int, carrier_card: StringName, own: Color, of: Array[StringName] = NO_ELEMENTS) -> int:
	var row: int = _next(ROW_DAMAGE, by, node, point)
	actor[row] = id
	amount[row] = dealt
	hit_kind[row] = what
	shot[row] = slot
	card[row] = carrier_card
	colour[row] = own
	elements[row] = of
	return row


## A death row, returned: `killer` killed `node` (its own colour `own`) at `point`, by the shot
## `slot` (-1 for none) whose look was `shot_core` and `look_bits` (white and none for no shot) and
## whose spell tag was `spell` (0 for no shot), read as the row is written: the slot may be another
## shot's when the row is read.
func write_death(killer: int, node: Node, point: Vector2, slot: int, shot_core: Color, look_bits: int, own: Color, spell: int = 0) -> int:
	var row: int = _next(ROW_DEATH, killer, node, point)
	tag[row] = spell
	shot[row] = slot
	core[row] = shot_core
	look[row] = look_bits
	colour[row] = own
	return row


## A reaction row, returned: `who` set off the reaction `reaction_id` at `point`, by the shot `slot`
## (-1 for none) whose spell tag and look bits were `spell` and `look_bits` (0 for no shot).
func write_reaction(who: int, reaction_id: StringName, point: Vector2, slot: int, spell: int, look_bits: int) -> int:
	var row: int = _next(ROW_REACTION, who, null, point)
	reaction[row] = reaction_id
	shot[row] = slot
	tag[row] = spell
	look[row] = look_bits
	return row


## An arc row, returned: `who`'s discharge jumped from `from` to `to` (its `heading`).
func write_arc(who: int, from: Vector2, to: Vector2) -> int:
	var row: int = _next(ROW_ARC, who, null, from)
	heading[row] = to
	return row


## The next row, of kind `what`, by `who` on `node` at `point`; its other columns are the writer's.
func _next(what: int, who: int, node: Node, point: Vector2) -> int:
	if rows == caster.size():
		_fit(rows * 2)
	var row: int = rows
	rows += 1
	kind[row] = what
	tick[row] = ticks
	caster[row] = who
	target[row] = node
	target_id[row] = node.get_instance_id() if node != null else 0
	at[row] = point
	return row


## Whether `listener`'s object is the table's applier, so its `projectile_hit` listener leaves the
## row being sent to `apply`.
func applied_by(listener: Object) -> bool:
	return sending >= 0 and applier.is_valid() and applier.get_object() == listener


## The row `row` handed to the applier, if it has one.
func apply(row: int) -> void:
	if applier.is_valid():
		applier.call(self, row)


func _fit(size: int) -> void:
	kind.resize(size)
	tick.resize(size)
	caster.resize(size)
	target.resize(size)
	target_id.resize(size)
	actor.resize(size)
	look_tag.resize(size)
	amount.resize(size)
	hit_kind.resize(size)
	reaction.resize(size)
	colour.resize(size)
	elements.resize(size)
	at.resize(size)
	heading.resize(size)
	tag.resize(size)
	shot.resize(size)
	count.resize(size)
	card.resize(size)
	body.resize(size)
	core.resize(size)
	look.resize(size)
