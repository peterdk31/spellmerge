extends "res://tests/bots/wizard_fight.gd"
## The wizard's whole fight with bots that read the shots and shoot back, for its length and what it costs. Not run in
## the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/wizard_bots.gd -- --players=2 --step=4 --undying
##
## `--step=0-4` how far their builds have grown (bench/bots/grown_builds.gd: the bosses of a run), `--strong=` one of
## STRONG instead, for all of them; `--undying`: they are healed after every hit, so the whole fight is seen and what it
## costs is counted; `--times=` a strong build's damage so much; `--blind`: they read no blow, only shots; `--sturdy=` his health times so much; `--seconds=` the most it may take, `--seed=` its dice.

const GrownScript := preload("res://bench/bots/grown_builds.gd")
const Elites := preload("res://tests/bots/elite_fights.gd")
const ReaderScript := preload("res://tests/support/pattern_reader.gd")
## What reaches from him farther than the first and no farther than the second is a blow (his shots reach over the room).
const WAY_OFF: float = 30.0
const BLOWS_REACH: float = 120.0
## A shot this near a player's middle passed it (px); so many in the room are a pattern.
const PASSES: float = 60.0
## A player this far from the middle of the room both ways, as shares of it from its edge, is in a corner of it.
const CORNER := Vector2(0.27, 0.35)
const PATTERN: int = 12
## Builds far past what a run gives, on a staff that never runs dry: for what his answer turns back.
const STRONG: Dictionary[StringName, Array] = {
	&"shots": [&"overcharge", &"overcharge", &"bigger", &"plus_three", &"homing", &"bolt"],
	&"fire": [&"overcharge", &"plus_three", &"fire", &"plus_two", &"bolt"],
	&"heavy": [&"overcharge", &"overcharge", &"overcharge", &"bigger", &"bigger", &"bolt"],
	&"beam": [&"overcharge", &"overcharge", &"bigger", &"beam"],
	&"blade": [&"overcharge", &"overcharge", &"bigger", &"katana"],
}

## A bot that reads the shots, and steps out of a blow it has been shown, REACTS seconds after its warning began: away from
## him, or in under a blow that comes down farther out.
class Stepping extends Elites.Reading:
	const REACTS: float = 0.2
	const WIDE: float = 14.0
	## How near it walks up to strike, for a build that only strikes near.
	const STRIKES: float = 60.0
	## It turns aside only for what comes this near within so many ticks.
	const NEAR_MISS: float = 6.0
	const SOON: Array[int] = [6, 14, 22]

	var walks_up: bool = false

	## The blow it was shown: from how near and how far it strikes, and the seconds since and to it.
	var near: float = 0.0
	var far: float = 0.0
	var since: float = 0.0
	var left: float = 0.0

	func _threatened() -> bool:
		var at: Vector2 = wizard.place() + wizard.body_offset
		for ticks in SOON:
			if reader._gap_at(at, ticks) - wizard.hurtbox.outer_radius() < NEAR_MISS:
				return true
		return false

	func shown(sense: CastSense, seconds: float) -> void:
		near = sense.strikes_from
		far = sense.close_reach
		since = 0.0
		left = seconds + 0.1

	func fill_frame(frame: InputFrame, delta: float) -> void:
		super.fill_frame(frame, delta)
		if not is_instance_valid(foe) or not is_instance_valid(wizard):
			return
		left -= delta
		since += delta
		var out: Vector2 = wizard.place() - foe.place()
		if walks_up and not _threatened():
			frame.set_move(-out.normalized() if out.length() > STRIKES else Vector2.ZERO)
		if left <= 0.0:
			return
		var off: float = out.length()
		if since < REACTS or off > far + WIDE or off < near - WIDE:
			return
		var goes_in: bool = near > WIDE and off - near < far - off
		frame.set_move((-out if goes_in else out).normalized())


var _step: int = 4
var _blind: bool = false
var _times: float = 1.0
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
## By phase: the shots that passed a player, and the seconds a pattern was in the air; the shots near a player now; the
## most shots in the room at once, everybody's.
var _passed := PackedFloat32Array()
var _sounds := PackedFloat32Array()
var _cornered := PackedFloat32Array()
var _near_now: Array[Dictionary] = []
var _most_shots: int = 0


func read_arg(name: String, value: String) -> void:
	super.read_arg(name, value)
	match name:
		"--step": _step = value.to_int()
		"--strong": _strong = StringName(value)
		"--undying": _undying = true
		"--blind": _blind = true
		"--times": _times = value.to_float()
		"--sturdy": _sturdy = value.to_float()
		"--seed": _seed = value.to_int()


func make_bot() -> BotScript:
	return Stepping.new()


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
	_passed.resize(_in.size())
	_cornered.resize(_in.size())
	_sounds.resize(_in.size())
	_back.resize(_players)
	_back_from.resize(_players)
	for seat in _players:
		_near_now.append({})
		var bot: Elites.Reading = _bots[seat]
		if _strong != &"":
			var staff: StaffBase = StaffBase.new()
			staff.id = &"strong"
			staff.slots = 8
			staff.cooldown = 0.15
			staff.mana_regen = 1000.0
			staff.max_mana = 1000.0
			staff.damage_mult = _times
			_wizards[seat].caster.replace_staffs([staff] as Array[StaffBase], [Array(STRONG[_strong], TYPE_STRING_NAME, &"", null)])
		elif not bot.draw(_players) or not GrownScript.grow(_wizards[seat], bot.build, _step):
			fail("P%d has no build" % (seat + 1))
		bot.reader = reader
		bot.foe = _boss
		bot.wizard = _wizards[seat]
		(bot as Stepping).walks_up = _strong == &"blade"
		bot.floor_box = grid.place_rect(grid.place_at(_boss.place())).grow(-40.0)
	EventBus.of(root).damage_dealt.connect(_on_dealt)
	if not _blind:
		EventBus.of(root).cast_winding.connect(_on_winding)
	EventBus.of(root).player_downed.connect(func(_seat: int) -> void: _downs += 1)
	_boss.health.max_health *= _sturdy
	_boss.health.health *= _sturdy
	var most: float = _boss.health.max_health
	var ticks: int = 0
	while is_instance_valid(_boss) and not _boss.is_dying() and ticks < _seconds * 60.0 and _somebody():
		await _next_tick()
		ticks += 1
		if is_instance_valid(_boss) and not _boss.is_dying():
			reader.look(_boss.projectiles, _boss.spells, _boss)
			_in[_boss.phases.current + 1] += 1.0 / 60.0
			_count_passes(reader.shots)
	var fell: bool = not is_instance_valid(_boss) or _boss.is_dying()
	var phases := PackedStringArray()
	for at in _in.size():
		phases.append("%.0fs/%.0f" % [_in[at], _took[at]])
	print("WIZARD %d players %s seed %d: %s after %.0f s, his health %.0f of %.0f, %d downs; by phase (seconds/taken) %s" % [_players, _strong if _strong != &"" else "step %d" % _step, _seed, "HE FELL" if fell else "he stands", ticks / 60.0, 0.0 if fell else _boss.health.health, most, _downs, ", ".join(phases)])
	var passes := PackedStringArray()
	for at in _in.size():
		passes.append("%.1f/%.0f%%/%.0f%%" % [_passed[at] / maxf(_in[at] * _players, 1.0), 100.0 * _sounds[at] / maxf(_in[at], 1.0), 100.0 * _cornered[at] / maxf(_in[at] * _players, 1.0)])
	print("  by phase (shots within %.0f px of a player a second/time with a pattern in the air/time a player is in a corner) %s; %d shots at most" % [PASSES, ", ".join(passes), _most_shots])
	print("  by %s; the most turned back at one in an answer %.1f" % [_by, _most_back])


func _count_passes(shots: Dictionary[int, Vector3]) -> void:
	var phase: int = _boss.phases.current + 1
	_most_shots = maxi(_most_shots, _boss.projectiles.get_count())
	if shots.size() >= PATTERN:
		_sounds[phase] += 1.0 / 60.0
	for seat in _players:
		var middle: Vector2 = _wizards[seat].place() + _wizards[seat].body_offset
		var grid: RoomGrid = _boss.projectiles.grid()
		var room: Rect2 = grid.place_rect(grid.place_at(_boss.place()))
		var part: Vector2 = (_wizards[seat].place() - room.position) / room.size
		if minf(part.x, 1.0 - part.x) < CORNER.x and minf(part.y, 1.0 - part.y) < CORNER.y:
			_cornered[phase] += 1.0 / 60.0
		var near: Dictionary = {}
		for slot: int in shots:
			if Vector2(shots[slot].x, shots[slot].y).distance_squared_to(middle) < PASSES * PASSES:
				near[slot] = true
				if not _near_now[seat].has(slot):
					_passed[phase] += 1.0
		_near_now[seat] = near


func _on_winding(caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
	if not is_instance_valid(_boss) or caster != _boss.id:
		return
	var sense: CastSense = _boss.caster.next_cast_sense(staff)
	if sense == null or sense.close_reach <= WAY_OFF or sense.close_reach > BLOWS_REACH or sense.reach <= 0.0:
		return
	for bot: Stepping in _bots:
		bot.shown(sense, seconds)


func _somebody() -> bool:
	return _wizards.any(func(wizard: Actor) -> bool: return is_instance_valid(wizard) and not wizard.is_downed())


func _on_dealt(caster: int, target: Node, amount: float, _at: Vector2) -> void:
	var seat: int = _wizards.find(target)
	if seat < 0 or not is_instance_valid(_boss) or amount <= 0.0:
		return
	if caster == _boss.id:
		_took[_boss.phases.current + 1] += amount
	if _undying:
		_wizards[seat].health.heal(1000.0)


func _on_hit(by: int, target: Node, amount: float, _at: Vector2, kind: StringName, shot: int, card: StringName) -> void:
	var seat: int = _wizards.find(target)
	if seat < 0 or by != _boss.id or amount <= 0.0:
		return
	var what: String = "%s %s" % [kind, card]
	_by[what] = snappedf(_by.get(what, 0.0) + amount, 0.1)
	var tag: int = _boss.projectiles.get_tag_of(shot)
	if SpellTag.is_spell_tag(tag) and SpellTag.caster_of(tag) != by:
		# It keeps the tag of who cast it first.
		if _tick - _back_from[seat] > 240:
			_back_from[seat] = _tick
			_back[seat] = 0.0
		_back[seat] += amount
		_most_back = maxf(_most_back, _back[seat])
