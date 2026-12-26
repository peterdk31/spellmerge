extends "res://tests/bots/wizard_fight.gd"
## The wizard's whole fight with bots that read the shots and shoot back, for its length and what it costs. Not run in
## the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/wizard_bots.gd -- --players=2 --step=4 --undying
##
## `--step=0-4` how far their builds have grown (bench/bots/grown_builds.gd: the bosses of a run), `--strong=` one of
## STRONG instead, for all of them; `--undying`: they are healed after every hit, so the whole fight is seen and what it
## costs is counted; `--sturdy=` his health times so much; `--seconds=` the most it may take, `--seed=` its dice.

const GrownScript := preload("res://bench/bots/grown_builds.gd")
const Elites := preload("res://tests/bots/elite_fights.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
## Builds far past what a run gives, on a staff that never runs dry: for what his answer turns back.
const STRONG: Dictionary[StringName, Array] = {
	&"shots": [&"overcharge", &"overcharge", &"bigger", &"plus_three", &"homing", &"bolt"],
	&"fire": [&"overcharge", &"plus_three", &"fire", &"plus_two", &"bolt"],
	&"heavy": [&"overcharge", &"overcharge", &"overcharge", &"bigger", &"bigger", &"bolt"],
	&"beam": [&"overcharge", &"overcharge", &"bigger", &"beam"],
	&"blade": [&"overcharge", &"overcharge", &"bigger", &"katana"],
}

var _step: int = 4
var _strong: StringName = &""
var _undying: bool = false
var _seed: int = 1
var _sturdy: float = 1.0
## By phase: the seconds in it and what they took; by what hurt them; the most the answer gave back to one of them.
var _in := PackedFloat32Array()
var _took := PackedFloat32Array()
var _by: Dictionary[String, float] = {}
var _back := PackedFloat32Array()
var _back_from := PackedInt32Array()
var _most_back: float = 0.0
var _downs: int = 0


func read_arg(name: String, value: String) -> void:
	super.read_arg(name, value)
	match name:
		"--step": _step = value.to_int()
		"--strong": _strong = StringName(value)
		"--undying": _undying = true
		"--sturdy": _sturdy = value.to_float()
		"--seed": _seed = value.to_int()


func make_bot() -> BotScript:
	return Elites.Reading.new()


func bot_mode() -> BotScript.Mode:
	return BotScript.Mode.FIGHTER


func stand() -> bool:
	seed(_seed)
	return await super.stand()


func play() -> void:
	var reader := ReaderScript.new()
	var grid: RoomGrid = _boss.projectiles.grid()
	_in.resize(_boss.data.phases.size() + 1)
	_took.resize(_in.size())
	_back.resize(_players)
	_back_from.resize(_players)
	for seat in _players:
		var bot: Elites.Reading = _bots[seat]
		if _strong != &"":
			var staff := StaffBase.new()
			staff.id = &"strong"
			staff.slots = 8
			staff.cooldown = 0.15
			staff.mana_regen = 1000.0
			staff.max_mana = 1000.0
			_wizards[seat].caster.replace_staffs([staff] as Array[StaffBase], [Array(STRONG[_strong], TYPE_STRING_NAME, &"", null)])
		elif not bot.draw(_players) or not GrownScript.grow(_wizards[seat], bot.build, _step):
			fail("P%d has no build" % (seat + 1))
		bot.reader = reader
		bot.foe = _boss
		bot.wizard = _wizards[seat]
		bot.floor_box = grid.place_rect(grid.place_at(_boss.place())).grow(-40.0)
	EventBus.of(root).damage_dealt.connect(_on_dealt)
	EventBus.of(root).player_downed.connect(func(_seat: int) -> void: _downs += 1)
	_boss.health.max_health *= _sturdy
	_boss.health.health *= _sturdy
	var most: float = _boss.health.max_health
	var ticks: int = 0
	while is_instance_valid(_boss) and not _boss.is_dying() and ticks < _seconds * 60.0 and _somebody():
		await physics_frame
		ticks += 1
		_tick = ticks
		if is_instance_valid(_boss) and not _boss.is_dying():
			reader.look(_boss.projectiles, _boss.spells, _boss)
			_in[_boss.phases.current + 1] += 1.0 / 60.0
	var fell: bool = not is_instance_valid(_boss) or _boss.is_dying()
	var phases := PackedStringArray()
	for at in _in.size():
		phases.append("%.0fs/%.0f" % [_in[at], _took[at]])
	print("WIZARD %d players %s seed %d: %s after %.0f s, his health %.0f of %.0f, %d downs; by phase (seconds/taken) %s" % [_players, _strong if _strong != &"" else "step %d" % _step, _seed, "HE FELL" if fell else "he stands", ticks / 60.0, 0.0 if fell else _boss.health.health, most, _downs, ", ".join(phases)])
	print("  by %s; the most turned back at one in an answer %.1f" % [_by, _most_back])


func _somebody() -> bool:
	return _wizards.any(func(wizard: Actor) -> bool: return is_instance_valid(wizard) and not wizard.is_down())


func _on_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	var seat: int = _wizards.find(target)
	if seat < 0 or not is_instance_valid(_boss) or amount <= 0.0:
		return
	if caster == _boss.id:
		_took[_boss.phases.current + 1] += amount
	if _undying:
		_wizards[seat].health.heal(1000.0)


func _on_hit(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, _shot: int, card: StringName) -> void:
	var seat: int = _wizards.find(target)
	if seat < 0 or by != _boss.id or amount <= 0.0:
		return
	var brain: AIBrain = (_boss.controller as AIController).brain
	var plan: AttackPlan = AIAttackPlans.current(brain) if brain.state == AIBrain.State.ATTACK else null
	var what: String = "%s %s" % [kind, card]
	_by[what] = snappedf(_by.get(what, 0.0) + amount, 0.1)
	if plan != null and kind == &"shot" and _boss.phases.current == 1 and brain.attack_next == 5:
		if _tick - _back_from[seat] > 240:
			_back_from[seat] = _tick
			_back[seat] = 0.0
		_back[seat] += amount
		_most_back = maxf(_most_back, _back[seat])
