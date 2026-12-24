class_name FeelStatuses
extends Object
## Feel's statuses and names: a status shown on its character until it ends (a following flash,
## its card's glow and motes), an element reaction's cue and rising name, a discharge's arc and a
## downed wizard's note. Methods working on Feel (`feel`), whose members hold all of it.

const FeelScript := preload("res://gameplay/feel/feel.gd")
const ProjectileManagerScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const ElementSoundsScript := preload("res://gameplay/feel/element_sounds.gd")

## Not Feel's own: Feel, the other jobs this one calls and Feel's containers it works on, each
## Feel's own (shared, never a copy), linked by `link`.
const LINKED: Array[StringName] = [&"feel", &"_job_cues", &"_job_flashes", &"_rng", &"_labels", &"_label_left", &"_label_total", &"_label_start", &"_status_enemies", &"_status_effect", &"_status_age", &"_status_shown", &"_status_next_poll", &"_status_cards", &"_reaction_cues", &"_reaction_names", &"_flash_kind", &"_flash_seconds", &"_flash_follow", &"_flash_core", &"_reaction_heard", &"_label_id", &"_element_sounds"]

var feel: FeelScript = null
var _job_cues: FeelCues = null
var _job_flashes: FeelFlashes = null
var _rng: RandomNumberGenerator
var _labels: Array[Label]
var _label_left: PackedFloat32Array
var _label_total: PackedFloat32Array
var _label_start: PackedVector2Array
var _status_enemies: PackedInt64Array
var _status_effect: PackedInt32Array
var _status_age: PackedFloat32Array
var _status_shown: Array[StringName]
var _status_next_poll: PackedFloat32Array
var _status_cards: Dictionary
var _reaction_cues: Dictionary
var _reaction_names: Dictionary
var _flash_kind: PackedInt32Array
var _flash_seconds: PackedFloat32Array
var _flash_core: PackedColorArray
var _flash_follow: Array[Node2D]
var _reaction_heard: Dictionary
var _label_id: Array[StringName]
var _element_sounds: ElementSoundsScript


## Takes Feel and its containers and jobs, by the names in LINKED (`Feel._link_jobs`).
func link(owner: FeelScript) -> void:
	feel = owner
	for name: StringName in LINKED:
		if name != &"feel":
			set(name, owner.get(name))


## A line of text rising from `position` for `seconds`, in a label slot of the reactions.
func _show_note(text: String, position: Vector2, tint: Color, seconds: float) -> void:
	var slot: int = feel._next_reaction
	feel._next_reaction = (feel._next_reaction + 1) % FeelScript.REACTION_SLOTS
	var label: Label = _labels[slot]
	label.text = text
	label.modulate = feel.letters_at(tint, position)
	_label_start[slot] = position + Vector2(-label.get_minimum_size().x * 0.5, -22.0)
	label.global_position = _label_start[slot]
	label.visible = true
	_label_left[slot] = seconds
	_label_total[slot] = seconds
	_label_id[slot] = &"note"


## An element reaction fired at `position`: its cue (`reaction_<id>`, else `reaction`;
## content/cues: a puff, a ring and a ring of the reacting shot's motes in the reaction's own
## colour, a hold, shake and its sound, as strong as its `power`), and its name rising from the spot
## in that colour. The cue's weight (hold, shake, sound) comes at most every `CueBase.REACTION_REPEAT` seconds
## per reaction, its looks every time. The same for every player; it changes nothing in the fight.
## A reaction Combat wrote as a row of the hit table (`HitTable.ROW_REACTION`, perf plan H3d) is
## shown when the rows are read (`reaction`); one sent by hand (a test's) is shown as it is heard,
## with its shot's spell `tag` and `look` bits as it was sent (`_reaction_moment`).
func _on_reaction_triggered(caster: int, reaction_id: StringName, position: Vector2, shot: int, tag: int, look: int) -> void:
	reaction(caster, reaction_id, position, tag, look, shot)


## The moment of a `reaction_triggered` (a row's is left): its shot's spell tag and look bits (0
## for no shot).
func _reaction_moment(args: Array) -> Variant:
	if feel._job_hits._told():
		return null
	var shot: int = args[3] as int
	if feel.projectiles == null or shot < 0:
		return [0, 0]
	return [feel.projectiles.get_tag_of(shot), feel.projectiles.get_look_of(shot)]


## A reaction's look (see `_on_reaction_triggered`): `tag` and `look` are its shot `shot`'s spell
## tag and look bits, read while it was told (the shot may be gone, or its slot another's, by now).
func reaction(caster: int, reaction_id: StringName, position: Vector2, tag: int, look: int, shot: int) -> void:
	if not _reaction_names.has(reaction_id):
		_reaction_names[reaction_id] = String(reaction_id).capitalize()
	if not _reaction_cues.has(reaction_id) and feel.registry != null:
		_reaction_cues[reaction_id] = CueBase.reaction_cue(reaction_id, _job_cues.cue_of)
	var id: StringName = _reaction_cues.get(reaction_id, CueBase.REACTION_CUE) as StringName
	var heard: bool = feel._clock - (_reaction_heard.get(reaction_id, -CueBase.REACTION_REPEAT) as float) < CueBase.REACTION_REPEAT
	if not heard:
		_reaction_heard[reaction_id] = feel._clock
	# The reaction's own hit (kind `reaction`) holds its target by the plain rule; a hold only ever
	# lengthens, so whichever of the two comes first, the caster is held for the longer one.
	# The cue takes the tag read then, never the slot's now (a shot of no tag: none).
	_job_cues.play_cue(id, caster, position, Vector2.ZERO, 0.0, Color.WHITE, look, ActorsScript.NONE, shot if tag != 0 else -1, -1, tag, not heard)
	if _label_showing(reaction_id, position):
		return
	var cue: CueBase = _job_cues.cue_of(id)
	var slot: int = feel._next_reaction
	feel._next_reaction = (feel._next_reaction + 1) % FeelScript.REACTION_SLOTS
	var label: Label = _labels[slot]
	var shown: String = _reaction_names[reaction_id] as String
	if label.text != shown:
		label.text = shown
	var tint: Color = cue.color if cue != null and cue.color.a > 0.0 else Color.WHITE
	label.modulate = feel.letters_at(tint, position)
	_label_start[slot] = position + Vector2(-label.get_minimum_size().x * 0.5, -18.0)
	label.global_position = _label_start[slot]
	label.visible = true
	_label_left[slot] = FeelScript.REACTION_NAME_SECONDS
	_label_total[slot] = 0.0
	_label_id[slot] = reaction_id


## A discharge jumped from `from` to `to`: the cue `discharge_arc` from the one to the other, as
## long as the gap (a jagged line of lightning in the discharge's colour that burns out; its `arc`
## part, KIND_ARC).
## An arc Combat wrote as a row (`HitTable.ROW_ARC`) is shown when the rows are read (`arc`): its
## moment leaves it (`FeelHits._untold_moment`).
func _on_discharge_arc(caster: int, from: Vector2, to: Vector2) -> void:
	arc(caster, from, to)


## A discharge's arc's look (see `_on_discharge_arc`).
func arc(caster: int, from: Vector2, to: Vector2) -> void:
	_job_cues.play_cue(FeelScript.DISCHARGE_ARC, caster, from, to - from, from.distance_to(to))


## A character got a status: show it until combat says it has ended. `status` is the one it shows
## as the event was sent (`_status_moment`). (`target` is a Variant: a kept call may come after its
## body was freed.)
func _on_status_applied(_player: int, target: Variant, _status_id: StringName, status: StringName) -> void:
	if not is_instance_valid(target) or not target is Node or feel.combat == null:
		return
	var id: int = target.get_instance_id()
	var known: int = _status_enemies.find(id)
	if known >= 0:
		# A new status on a shown character (a chill that froze it) changes the look at once.
		_status_shown[known] = status
		_pose_status(known)
		return
	if not target is Node2D or _status_enemies.size() >= FeelScript.STATUS_SLOTS:
		return
	_status_enemies.append(id)
	_status_effect.append(-1)
	_status_age.append(0.0)
	_status_shown.append(status)
	_status_next_poll.append(FeelScript.STATUS_POLL)
	_pose_status(_status_enemies.size() - 1)


## A full stagger meter dazed the actor `actor` (`actor_dazed`, gameplay/combat/README.md,
## "Stagger"): the `dazed` cue plays over its body as it was then; the daze itself is drawn while it
## lasts by the stagger bars (`StaggerBars`, from Combat's view).
func _on_actor_dazed(actor: int, seconds: float, body: int, place: Vector2, anchor: Vector2) -> void:
	if not place.is_finite():
		return
	var table: ActorsView = feel._actor_view()
	var follow: Node2D = table.node_of(actor) as Node2D if table != null else null
	_job_cues.begin_moment(actor, body, place, anchor)
	_job_cues.play_cue(FeelScript.DAZED_CUE, actor, place, Vector2.UP, seconds, Color.WHITE, 0, ActorsScript.NONE, -1, -1, 0, true, FeelScript.NO_BODY, feel._ramp_of(actor), follow)
	_job_cues.end_moment()


## The moment of a `status_applied` (`ViewLater.hear_at`, read as it is sent: a reaction later in
## the steps may take the status off): the status its character shows then (`_status_of`).
func _status_moment(args: Array) -> Array:
	var target: Node = args[1] as Node
	if target == null or not is_instance_valid(target) or feel.combat == null:
		return [&""]
	return [_status_of(target, feel.combat, feel.preset.status_order)]


## Read the statuses now and then; end the flash of a status that ended.
func _step_statuses(real_delta: float) -> void:
	var at: int = _status_enemies.size() - 1
	while at >= 0:
		_status_age[at] += real_delta
		var enemy := instance_from_id(_status_enemies[at]) as Node
		var keep: bool = enemy != null and feel.combat != null
		if keep:
			if _status_age[at] >= _status_next_poll[at]:
				_status_next_poll[at] = _status_age[at] + FeelScript.STATUS_POLL
				var shown: StringName = _status_of(enemy, _combat_seen(), feel.preset.status_order)
				if shown != _status_shown[at]:
					_status_shown[at] = shown
					_end_status_effect(at)
			keep = _status_shown[at] != &""
		if keep:
			_pose_status(at)
		else:
			_end_status_effect(at)
			var last: int = _status_enemies.size() - 1
			_status_enemies[at] = _status_enemies[last]
			_status_effect[at] = _status_effect[last]
			_status_age[at] = _status_age[last]
			_status_shown[at] = _status_shown[last]
			_status_next_poll[at] = _status_next_poll[last]
			_status_enemies.resize(last)
			_status_effect.resize(last)
			_status_age.resize(last)
			_status_shown.resize(last)
			_status_next_poll.resize(last)
		at -= 1


## What answers `status_left` in a frame: Combat's view (its member `view`,
## gameplay/combat/combat_view.gd: Combat's rows today, a copy handed over at the tick's end for a
## tick on a thread of its own, perf plan T4-10f), else what Feel holds itself (a test's stand-in,
## which answers by the same name); null for none. By name: Feel names no other area.
func _combat_seen() -> Object:
	var view: Variant = feel.combat.get(&"view") if feel.combat != null else null
	return view as Object if view is Object else feel.combat


## The status to show on `enemy` (the first of `status_order` it has), or empty for none, asked of
## `seen`: Combat itself in a moment (the tick's steps), its view in a frame (`_combat_seen`).
## `order` is the preset's `status_order`. Static: a moment calls it, so it reads nothing of Feel.
static func _status_of(enemy: Node, seen: Object, order: Array[StringName]) -> StringName:
	if not is_instance_valid(enemy) or seen == null:
		return &""
	for id in order:
		if (seen.call("status_left", enemy, id) as float) > 0.0:
			return id
	return &""


## Keep status `at` shown: a flash that follows its character, a glow in its card's colour
## (`status_color`), started again if a crowd of other flashes took its slot. Hidden while the
## character's sprite is. Its motes are `_status_motes`'.
func _pose_status(at: int) -> void:
	var enemy := instance_from_id(_status_enemies[at]) as Node2D
	var card: Array = _status_card(_status_shown[at])
	var sprite: CanvasItem = null
	if enemy != null:
		sprite = enemy.get_node_or_null("Sprite") as CanvasItem
	var body := enemy as Actor
	# A body that fades out (`FadeAway`) takes its status's glow with it, and shows it again as it comes back.
	var shown: float = body.seen.fade_shown() if body != null else 1.0
	if enemy == null or card.is_empty() or shown <= 0.0 or (sprite != null and not sprite.is_visible_in_tree()):
		_end_status_effect(at)
		return
	var slot: int = _status_effect[at]
	if slot >= 0 and slot < feel.effect_slots and _flash_seconds[slot] > 0.0 and _flash_follow[slot] == enemy:
		_flash_core[slot] = _faded_status(at, shown)
		return
	var layer: int = card[ElementBase.STATUS_LOOK_LAYER] as int
	var bits: int = ProjectileManagerScript.pack_look(PackedInt32Array([layer])) if layer > 0 else 0
	_status_effect[at] = _job_flashes._show_flash(FeelScript.KIND_STATUS, BodyView.drawn_of(enemy), Vector2.RIGHT, _faded_status(at, shown), 0, bits | FeelScript.EXACT, FeelScript.STATUS_ZOOM, FeelScript.FOREVER, 0.0, enemy)


## The colour of the shown status `at`'s glow on a body of which `shown` (0 to 1) shows: the glow is
## light, so a darker one is a fainter one.
func _faded_status(at: int, shown: float) -> Color:
	var color: Color = status_color(_status_shown[at])
	return color if shown >= 1.0 else color.darkened(1.0 - shown)


## How status `id` is shown (spell spectacle 2, S6 item 11): the `status_look()` of the element
## card whose status it is, or for a status no element puts on (freeze), of the one whose status it
## deepens from (`FeelPreset.deep_statuses`): [status, tint, look layer, card id], ElementBase's
## STATUS_LOOK_*. Empty for none (an unknown status shows nothing). Found once in the registry's
## cards.
func _status_card(id: StringName) -> Array:
	var from: StringName = feel.preset.deep_statuses.get(id, id) as StringName
	if _status_cards.has(from):
		return _status_cards[from] as Array
	var found: Array = []
	if feel.registry != null and from != &"":
		for card: Resource in feel.registry.get_all(FeelScript.STATUS_CARD_FOLDER):
			if not card is ElementBase:
				continue
			var look: Array = (card as ElementBase).status_look()
			if look[ElementBase.STATUS_LOOK_STATUS] as StringName == from:
				found = look
				break
	_status_cards[from] = found
	return found


## Whether status `id` is shown at full depth (`FeelPreset.deep_statuses`: freeze).
func _status_deep(id: StringName) -> bool:
	return feel.preset.deep_statuses.has(id)


## The colour status `id` glows in and its motes cool from: its card's tint, `status_deep_white` of
## the way to white for a deep one (freeze); white for a status with no card.
func status_color(id: StringName) -> Color:
	var card: Array = _status_card(id)
	if card.is_empty():
		return Color.WHITE
	var tint: Color = card[ElementBase.STATUS_LOOK_TINT] as Color
	tint.a = 1.0
	return tint.lerp(Color.WHITE, feel.preset.status_deep_white) if _status_deep(id) else tint


## The shown statuses' motes over `real_delta` seconds (S6 item 11; the status shader's particles
## until then): each gives off its card's motes round its character, `status_mote_rate` a second
## (`status_deep_motes` times that for a deep one), in its colour.
func _status_motes(real_delta: float) -> void:
	if real_delta <= 0.0 or not feel._spectacle.motes_on():
		return
	for at in _status_enemies.size():
		if _status_effect[at] < 0:
			continue
		var enemy := instance_from_id(_status_enemies[at]) as Node2D
		var id: StringName = _status_shown[at]
		var card: Array = _status_card(id)
		if enemy == null or card.is_empty():
			continue
		var rate: float = feel.preset.status_mote_rate * (feel.preset.status_deep_motes if _status_deep(id) else 1.0)
		var count: int = floori(rate * real_delta + _rng.randf())
		if count > 0:
			feel._spectacle.status_motes(card[ElementBase.STATUS_LOOK_CARD] as StringName, card[ElementBase.STATUS_LOOK_LAYER] as int, BodyView.drawn_of(enemy), 4.0 * FeelScript.STATUS_ZOOM, status_color(id), count, id)


## The shown statuses' loops (`ElementSounds`, one a status for all its bodies): told each body that
## shows one and where it is drawn; `middle` is the world point in the picture's middle.
func _status_sounds(real_delta: float, middle: Vector2) -> void:
	_element_sounds.begin_bodies()
	for at in _status_enemies.size():
		if _status_effect[at] < 0:
			continue
		var enemy := instance_from_id(_status_enemies[at]) as Node2D
		var card: Array = _status_card(_status_shown[at])
		if enemy != null and not card.is_empty():
			_element_sounds.afflicted(card[ElementBase.STATUS_LOOK_CARD] as StringName, BodyView.drawn_of(enemy))
	_element_sounds.end_bodies(real_delta, middle)


## The shown statuses' smoke plumes over `real_delta` seconds (`PlumeKind.statuses`: a burning
## body's smoke), from where each character is drawn.
func _status_plumes(real_delta: float) -> void:
	if real_delta <= 0.0:
		return
	for at in _status_enemies.size():
		if _status_effect[at] < 0:
			continue
		var enemy := instance_from_id(_status_enemies[at]) as Node2D
		if enemy != null:
			feel._spectacle.status_plumes(_status_shown[at], BodyView.drawn_of(enemy), real_delta)


## A falling body's motes (`FallLook`): `count` of them round `at`, the void's, drifting.
func _throw_fall_motes(at: Vector2, count: int) -> void:
	feel._spectacle.status_motes(&"", LookNames.layer_of(&"drift"), at, 6.0, FallLook.MOTE_COLOUR, count)


## End the flash that shows status `at`, if it still shows it.
func _end_status_effect(at: int) -> void:
	var slot: int = _status_effect[at]
	var enemy := instance_from_id(_status_enemies[at]) as Node2D
	if slot >= 0 and slot < feel.effect_slots and _flash_kind[slot] == FeelScript.KIND_STATUS and _flash_follow[slot] == enemy:
		_flash_seconds[slot] = 0.0
		_flash_follow[slot] = null
	_status_effect[at] = -1


## The status shown on `enemy` (empty for none), for tests.
func status_shown(enemy: Node) -> StringName:
	var at: int = _status_enemies.find(enemy.get_instance_id())
	if at < 0 or _status_effect[at] < 0:
		return &""
	return _status_shown[at]


## Statuses showing right now (for tests).
func live_statuses() -> int:
	return _job_flashes._count_flashes(FeelScript.KIND_STATUS)


## Is the name of `reaction_id` already rising near `position`?
func _label_showing(reaction_id: StringName, position: Vector2) -> bool:
	for i in FeelScript.REACTION_SLOTS:
		if _label_left[i] > 0.0 and _label_id[i] == reaction_id \
				and _label_start[i].distance_to(position) < FeelScript.REACTION_LABEL_NEAR:
			return true
	return false


## Raise and fade the reaction names.
func _step_labels(real_delta: float) -> void:
	for i in FeelScript.REACTION_SLOTS:
		if _label_left[i] <= 0.0:
			continue
		_label_left[i] -= real_delta
		var label: Label = _labels[i]
		if _label_left[i] <= 0.0:
			label.visible = false
			continue
		var total: float = _label_total[i] if _label_total[i] > 0.0 else FeelScript.REACTION_NAME_SECONDS
		var t: float = _label_left[i] / total
		label.global_position = _label_start[i] + Vector2(0.0, -FeelScript.REACTION_RISE * (1.0 - t))
		label.modulate.a = minf(t * 2.0, 1.0)


## Reaction names showing right now (for tests).
func live_labels() -> int:
	var count: int = 0
	for i in FeelScript.REACTION_SLOTS:
		if _label_left[i] > 0.0:
			count += 1
	return count


## A seat's wizard went down (`player_downed`): the cue `player_downed`, and the note of whose
## spell did it over the seat's own body as it was downed (`_downed_moment`: `actor`, the seat's
## home actor; `note`; `place`, where its body stood).
func _on_player_downed(_player: int, actor: int, note: String, place: Vector2) -> void:
	# The event names no position, so a downed wizard's cue draws nothing: the game-wide stop,
	# shake and sound only (its point is never used)...
	_job_cues.play_cue(CueBase.DOWNED_CUE, ActorsScript.NONE, Vector2.ZERO)
	# ...and, when their own (or a teammate's) spell did it, a note over them saying so: the
	# seat's own body (its home actor, also while the seat drives another), in its light shade.
	var table: ActorsView = feel._actor_view()
	if actor == ActorsScript.NONE or table == null or note.is_empty() or not place.is_finite():
		return
	_show_note(note, place, ProjectileManagerScript.ramp_light(table.ramp_of(actor)), feel.preset.downed_note_seconds)


## The moment of a `player_downed` (`ViewLater.hear_at`, read as it is sent: its body may move on
## in the steps): the seat's home actor, the note of whose spell downed it (`Combat.downed_note_of`;
## "" for none) and where its body stands (INF for none).
func _downed_moment(args: Array) -> Array:
	# Feel's numbers and services this reads, once (a read through `feel` is a lookup by name).
	var combat: Node = feel.combat
	if combat == null or not combat.has_method("home_actor_of"):
		return [ActorsScript.NONE, "", Vector2.INF]
	var actor: int = combat.home_actor_of(args[0] as int) as int
	var table: ActorsScript = feel._moment_table()
	if actor == ActorsScript.NONE or table == null:
		return [actor, "", Vector2.INF]
	var note: String = combat.downed_note_of(actor) as String
	var wizard: Node2D = table.node_of(actor) as Node2D
	if note.is_empty() or wizard == null:
		return [actor, note, Vector2.INF]
	# Its row's place (its id is open: the table named it), never its node's (perf plan T4-11e).
	return [actor, note, Actor.place_of(wizard)]
