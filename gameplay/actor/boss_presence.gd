class_name BossPresence
extends ActorLook
## A boss in play, told to the HUD (boss plan OB16, docs/milestones/boss-old-broom.md, "HUD: the
## boss bar and the entrance"). The actor adds one itself when its data is a boss's
## (`EnemyBase.boss`, `Actor._apply_data`), as it adds a boss's `Phases`, so a boss is still data with
## no scene of its own. A foe that is no boss but shows a bar (`EnemyBase.shows_bar`) has one too, and
## sends `bar_shown` (its id, name and marks) in place of `boss_shown`: no banner, no entrance cue.
##
## It draws nothing and is never stepped. As its body is in play (ready with its id open, and again
## each time it comes back into the tree) it sends `boss_shown` on the bus (its id, its name, its
## lore line, a mark at each phase's health share and whether it has an intro, `EnemyBase.boss_intro`),
## then `boss_health_changed`; each change of its
## Health follows (`boss_health_waits` as it stops at a mark and goes on; `Health.changed`: a hit, a heal, a player joining or leaving); and `boss_hidden`
## once when it dies or its body leaves the tree. After a snapshot (`sync`) the health is told again,
## the boss is not shown again (the HUD still shows it). The HUD keeps the bar and plays the banner;
## Feel plays the `boss_intro` cue. With each show it says what the body resists and is weak to
## (`boss_elements_told`), and with the first hit that feels it, an element each, that it was struck there
## (`boss_element_struck`; docs/milestones/resistances.md): the bar shows only the signs found out. A boss that is still on its way in (`BossEntrance`) is told only once
## it stands. View only, as every look.

const ActorsScript := preload("res://core/actors/actors.gd")

## True between a `boss_shown` and its `boss_hidden`.
var _shown: bool = false
## The id it was shown under (its body's id is closed before it leaves the tree).
var _shown_id: int = ActorsScript.NONE
## The elements told struck since it was shown (ward bits).
var _struck: int = 0


func setup(owner_actor: Actor) -> void:
	super.setup(owner_actor)
	if actor.health != null and not actor.health.changed.is_connected(_on_health_changed):
		actor.health.changed.connect(_on_health_changed)
	if actor.health != null and not actor.health.waits_changed.is_connected(_on_waits_changed):
		actor.health.waits_changed.connect(_on_waits_changed)
	# As a view (`ViewLater`): told after the tick's steps, with what the hit's own number is told by.
	ViewLater.hear_at(actor.damaged, _on_damaged, _damaged_moment)
	if not actor.died.is_connected(_on_died):
		actor.died.connect(_on_died)
	if not actor.landed.is_connected(show_boss):
		actor.landed.connect(show_boss)
	if not actor.tree_exiting.is_connected(hide_boss):
		actor.tree_exiting.connect(hide_boss)
	if not actor.tree_entered.is_connected(show_boss):
		# Back in the tree (its id opened again by its `_enter_tree`).
		actor.tree_entered.connect(show_boss)
	if not actor.ready.is_connected(show_boss):
		# Set up in the actor's `_ready` (added by its `_apply_data`), which opens its id after its
		# looks, or a snapshot gave it one already: shown once it is ready either way.
		actor.ready.connect(show_boss, CONNECT_ONE_SHOT)


## Tell the boss shown (nothing while it is already, without an id, or out of the tree).
func show_boss() -> void:
	if actor != null and actor.is_resting():
		# Back from resting (`Actor.unrest`, dormant pieces): shown as it was, nothing told again.
		return
	if _shown or actor == null or actor.is_spawning() or actor.events == null or actor.id == ActorsScript.NONE or not TreeLater.in_play(actor):
		return
	_shown = true
	_shown_id = actor.id
	_struck = 0
	if actor.data != null and not actor.data.boss:
		# A bar only (`EnemyBase.shows_bar`): no banner, no entrance cue.
		actor.events.bar_shown.emit(actor.id, actor.data.shown_name(), marks_of(actor.data))
		_tell_elements()
		_tell_health()
		return
	actor.events.boss_shown.emit(actor.id, actor.data.shown_name() if actor.data != null else "", actor.data.lore if actor.data != null else "", marks_of(actor.data), actor.data != null and actor.data.boss_intro != null)
	_tell_elements()
	_tell_health()


## Tell the boss gone (once for each show).
func hide_boss() -> void:
	if not _shown or (actor != null and actor.is_resting()):
		# Going to rest (`Actor.rest`): still shown, as its id stays open.
		return
	_shown = false
	if actor.events != null and is_instance_valid(actor.events):
		actor.events.boss_hidden.emit(_shown_id)
	_shown_id = ActorsScript.NONE


## True between a `boss_shown` and its `boss_hidden`.
func is_shown() -> bool:
	return _shown


func sync() -> void:
	if actor != null and actor.is_spawning():
		# The snapshot is of before it stood.
		hide_boss()
		return
	show_boss()
	_tell_health()


## A mark for each phase of `data` that starts by health: its share of the most health, between 0
## and 1, largest first (a phase by time only has none).
static func marks_of(data: EnemyBase) -> PackedFloat32Array:
	var marks := PackedFloat32Array()
	if data == null:
		return marks
	for phase in data.phases:
		if phase != null and phase.health_below > 0.0 and phase.health_below < 1.0 and not marks.has(phase.health_below):
			marks.append(phase.health_below)
	marks.sort()
	marks.reverse()
	return marks


func _tell_elements() -> void:
	var stats: Stats = actor.stats
	if actor.data != null and stats != null:
		actor.events.boss_elements_told.emit(_shown_id, actor.data.id, stats.elements())


## The moment of the actor's `damaged` (`ViewLater.hear_at`): its id and the elements of the hit it
## resists or is weak to (`Stats.told_elements`). Null (nothing to tell) for a hit of none.
func _damaged_moment(_args: Array) -> Variant:
	var stats: Stats = actor.stats
	if stats == null or stats.told_elements == 0 or actor.data == null:
		return null
	return [actor.id, actor.data.id, stats.told_elements]


func _on_damaged(_by: int, _amount: float, _element: StringName, id: int, foe: StringName, elements: int) -> void:
	var fresh: int = elements & ~_struck
	if fresh == 0 or actor.events == null or not is_instance_valid(actor.events):
		return
	_struck |= fresh
	for at in ActorStats.ELEMENTS.size():
		if fresh & (1 << at) != 0:
			actor.events.boss_element_struck.emit(id, foe, ActorStats.ELEMENTS[at])


func _tell_health() -> void:
	if _shown and actor.health != null and actor.events != null:
		actor.events.boss_health_changed.emit(_shown_id, actor.health.health, actor.health.max_health)
		actor.events.boss_health_waits.emit(_shown_id, actor.health.waiting)


func _on_health_changed(health: float, max_health: float) -> void:
	if _shown and actor.events != null:
		actor.events.boss_health_changed.emit(_shown_id, health, max_health)


func _on_waits_changed(waits: bool) -> void:
	if _shown and actor.events != null:
		actor.events.boss_health_waits.emit(_shown_id, waits)


func _on_died(_killer: int) -> void:
	hide_boss()
