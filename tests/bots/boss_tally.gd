extends RefCounted
## What each boss fight of a playtest took (tests/bots/playtest.gd): the boss's health as it stood, how
## long it took, the damage the wizards did to it and to its adds, and what each wizard had been given by
## then beyond what it came with (cards by copies, their levels above the first, staffs, relics). A bot
## never puts a card it is given on a staff, so its damage says nothing of a grown build; what it was
## given does, beside another run's. And, by the boss's phase, how long it lasted and what the wizards lost to
## it (its burns too, and either half of one cut in two) and to what fought with it (their own and each
## other's spells left out).
##
##     tally.begin(wizards)                  # as the run starts
##     tally.hear(events, actors, wounds)
##     for line in tally.enter(wizards): ... # the party enters a boss's room
##     tally.step()                          # each tick of a fight, its intro over
##     tally.down(seconds)                   # the line once it is down (or the run ended there)

const ActorsScript := preload("res://core/actors/actors.gd")
const WoundsScript := preload("res://tests/bots/wounds.gd")
const ShopScript := preload("res://bench/bots/bot_shop.gd")

## By seat: what it held as the run began.
var _had: Array[Dictionary] = []
var _boss: Actor = null
var _health: float = 0.0
var _on_boss: float = 0.0
var _on_adds: float = 0.0
var _on: bool = false
## By the boss's phase, its first at 0: the ticks it lasted, and what the wizards lost to the boss and to the rest.
var _phase_ticks: PackedInt32Array = PackedInt32Array()
var _by_boss: PackedFloat32Array = PackedFloat32Array()
var _by_rest: PackedFloat32Array = PackedFloat32Array()
## The phase last seen: what still burns or fights once the boss is gone counts there.
var _last_phase: int = 0
var _actors: ActorsScript = null


func hear(events: EventBus, actors: ActorsScript, wounds: WoundsScript) -> void:
	_actors = actors
	events.enemy_standing.connect(_on_enemy_standing)
	events.damage_dealt.connect(_on_damage_dealt)
	wounds.lost.connect(_on_lost)


func begin(wizards: Array[Actor]) -> void:
	_had.clear()
	for wizard in wizards:
		_had.append(held_by(wizard))


## The party enters a boss's room: a line a wizard of what it was given so far.
func enter(wizards: Array[Actor]) -> PackedStringArray:
	_on = true
	_health = 0.0
	_on_boss = 0.0
	_on_adds = 0.0
	_last_phase = 0
	_phase_ticks.clear()
	_by_boss.clear()
	_by_rest.clear()
	var lines := PackedStringArray()
	for seat in wizards.size():
		var now: Dictionary = held_by(wizards[seat])
		var had: Dictionary = _had[seat] if seat < _had.size() else {}
		var parts := PackedStringArray()
		for what: String in now:
			parts.append("%s %d" % [what, int(now[what]) - int(had.get(what, 0))])
		lines.append("given by the boss: P%d %s" % [seat + 1, ", ".join(parts)])
	return lines


## A tick of the fight, which goes on when the boss is down before those beside it.
func step() -> void:
	if _on:
		_phase_ticks[_phase()] += 1


## What the wizards lost in each phase, a line each; empty when no fight was entered.
func phase_lines() -> PackedStringArray:
	var out := PackedStringArray()
	for phase in _phase_ticks.size():
		var minutes: float = maxf(float(_phase_ticks[phase]) / 3600.0, 1.0 / 60.0)
		out.append("boss phase %d: %.0f s, the wizards lost %.0f to it (%.0f a minute), %.0f to the rest (%.0f a minute)" % [
			phase + 1, minutes * 60.0, _by_boss[phase], _by_boss[phase] / minutes, _by_rest[phase], _by_rest[phase] / minutes])
	return out


## The boss's phase now, with a place for it in the counts.
func _phase() -> int:
	if is_instance_valid(_boss):
		var phases: Phases = _whole(_boss).phases
		_last_phase = phases.current + 1 if phases != null else 0
	while _phase_ticks.size() <= _last_phase:
		_phase_ticks.append(0)
		_by_boss.append(0.0)
		_by_rest.append(0.0)
	return _last_phase


## The body `body` is a half of, or itself (`Actor.half_of`: the Shears cut in two).
static func _whole(body: Actor) -> Actor:
	return body.half_of if is_instance_valid(body.half_of) else body


## Whether `body` is the boss, or a half of it.
func _is_boss(body: Actor) -> bool:
	return body != null and is_instance_valid(_boss) and _whole(body) == _whole(_boss)


## The boss's line after `seconds` of its fight; empty when none was under way.
func down(seconds: float) -> String:
	if not _on:
		return ""
	_on = false
	return "boss fight: %.0f s, its health %.0f, %.0f damage to it (%.1f a second), %.0f to its adds" % [seconds, _health, _on_boss, _on_boss / maxf(seconds, 1.0), _on_adds]


## What `wizard` holds: card copies, their levels above the first, staffs, relics.
static func held_by(wizard: Actor) -> Dictionary:
	var out: Dictionary = {"cards": 0, "levels": 0, "staffs": 0, "relics": 0}
	if wizard == null or wizard.inventory == null:
		return out
	var copies: Dictionary = ShopScript.copies_of(wizard.inventory)
	for key: String in copies:
		out["cards"] += int(copies[key])
	var grown: Dictionary = ShopScript.growth_of(wizard)
	out["levels"] = grown["levels"]
	out["relics"] = grown["relics"]
	out["staffs"] = wizard.inventory.copies(ItemKinds.bag_of(ItemKinds.STAFF))
	return out


## A boss stands. A half that came off it is called as an add (`Actor.is_add`) and gone before the fight is over,
## so the body it came off stays the boss.
func _on_enemy_standing(enemy: Node) -> void:
	var body := enemy as Actor
	if body != null and not body.is_add and body.data != null and body.data.stagger == &"boss":
		_boss = body


func _on_damage_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	var body := target as Actor
	if not _on or body == null or _actors == null:
		return
	var by := _actors.node_of(caster) as Actor if caster >= 0 else null
	# The wizards' side's (a soul's and a totem's too), on a foe.
	if by == null or by.own_team() != ActorsScript.TEAM_WIZARDS or body.own_team() == ActorsScript.TEAM_WIZARDS:
		return
	if _is_boss(body):
		_health = maxf(_health, body.health.max_health)
		_on_boss += amount
	else:
		_on_adds += amount


func _on_lost(_wizard: Actor, amount: float, by: Actor, _burnt: bool) -> void:
	if not _on or (by != null and by.own_team() == ActorsScript.TEAM_WIZARDS):
		return
	# The phase first: it makes the counts long enough.
	var phase: int = _phase()
	if _is_boss(by):
		_by_boss[phase] += amount
	else:
		_by_rest[phase] += amount
