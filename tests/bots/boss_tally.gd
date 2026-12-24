extends RefCounted
## What each boss fight of a playtest took (tests/bots/playtest.gd): the boss's health as it stood, how
## long it took, the damage the wizards did to it and to its adds, and what each wizard had been given by
## then beyond what it came with (cards by copies, their levels above the first, staffs, relics). A bot
## never puts a card it is given on a staff, so its damage says nothing of a grown build; what it was
## given does, beside another run's.
##
##     tally.begin(wizards)                  # as the run starts
##     tally.hear(events, actors)
##     for line in tally.enter(wizards): ... # the party enters a boss's room
##     tally.down(seconds)                   # the line once it is down (or the run ended there)

const ActorsScript := preload("res://core/actors/actors.gd")
const ShopScript := preload("res://bench/bots/bot_shop.gd")

## By seat: what it held as the run began.
var _had: Array[Dictionary] = []
var _boss: Actor = null
var _health: float = 0.0
var _on_boss: float = 0.0
var _on_adds: float = 0.0
var _on: bool = false
var _actors: ActorsScript = null


func hear(events: EventBus, actors: ActorsScript) -> void:
	_actors = actors
	events.enemy_standing.connect(_on_enemy_standing)
	events.damage_dealt.connect(_on_damage_dealt)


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
	var lines := PackedStringArray()
	for seat in wizards.size():
		var now: Dictionary = held_by(wizards[seat])
		var had: Dictionary = _had[seat] if seat < _had.size() else {}
		var parts := PackedStringArray()
		for what: String in now:
			parts.append("%s %d" % [what, int(now[what]) - int(had.get(what, 0))])
		lines.append("given by the boss: P%d %s" % [seat + 1, ", ".join(parts)])
	return lines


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


func _on_enemy_standing(enemy: Node) -> void:
	var body := enemy as Actor
	if body != null and body.data != null and body.data.stagger == &"boss":
		_boss = body


func _on_damage_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	var body := target as Actor
	if not _on or body == null or _actors == null:
		return
	# The wizards' side's (a soul's and a totem's too), on a foe.
	var by := _actors.node_of(caster) as Actor if caster >= 0 else null
	if by == null or by.own_team() != ActorsScript.TEAM_WIZARDS or body.own_team() == ActorsScript.TEAM_WIZARDS:
		return
	if is_instance_valid(_boss) and body == _boss:
		_health = maxf(_health, body.health.max_health)
		_on_boss += amount
	else:
		_on_adds += amount
