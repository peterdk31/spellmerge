extends "res://tests/support/screenshot.gd"
## Every boss against players who keep far away with a strong staff: how much of the fight asks nothing of them. Not run
## in the build. (far_bot.gd plays, strong_builds.gd holds, threat_reader.gd says what threatens, far_tally.gd counts.)
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/far_fights.gd -- --boss=castaway
##
## Each boss stands in its own room with the health, the aim and the adds of its row in a chamber run (`Chambers`: the
## run players play), whoever plays it. The players cannot fall: what they lose is counted, and given back at once.
##
## **Several players keep `ThreatReader.APART` px apart** (since 2026-12-29, after #1898). Before, they stood in a heap
## most of the time, so one blow struck all of them: four players' figures from before do not compare with those since;
## one player's do. The new ones to compare with are in tests/bots/README.md, "A boss from far away".
##
## `--boss=a,b` (all), `--players=1,4`, `--builds=lance,seeker`, `--seeds=1-2`, `--limit=S` (180: the most seconds of a
## fight), `--phase=S` (45: after so long in one phase the boss's health is set to the next one's mark, so every phase
## of a boss that is hardly hurt is seen; the table says how often), `--rounds` (they go round a front that stops their
## shots, as somebody does who knows it; without it they strafe as if there were none), `--place=N` (the builds of place
## N in place of the boss's own), `--part=1/4` (the first of four parts of the fights, to play them at the same time),
## `--table` (plays nothing). Under `xvfb-run`, without `--headless` and with Godot's `--write-movie`, it is filmed.
##
## Each fight is kept as `user://far_fights/<boss>_<players>_<build>_<seed>.json` (`_nodash`, `_rounds`, `_place<N>` after the seed), and the tables are made of all of the
## bosses asked for that lie there: play the parts, then ask for `--table`. Clear the folder after a boss is changed.

const FarBot := preload("res://tests/bots/far_bot.gd")
const Strong := preload("res://tests/bots/strong_builds.gd")
const Tally := preload("res://tests/bots/far_tally.gd")
const ThreatReader := preload("res://tests/support/threat_reader.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const CHAMBERS: RunDefinition = preload("res://content/runs/chambers.tres")
const KEPT: String = "user://far_fights"
const ALONE: String = "far_fight_"

## Where a boss is met: its place in the run (from 0), the kind of the row it has there (`&""`: the mini boss's, and
## `&"boss"` the last row), and the run it stands alone in, or the room.
const BOSSES: Dictionary[StringName, Array] = {
	&"bound_three": [0, &"", &"", &"crypt_lair"],
	&"old_broom": [0, &"boss", &"", &"boss_broom"],
	&"spade": [1, &"", &"", &"grave_dug"],
	&"last_mourner": [1, &"boss", &"", &"boss_mourner"],
	&"fishing_rod": [2, &"", &"rod_trial", &""],
	&"castaway": [2, &"boss", &"castaway_trial", &""],
	&"rake": [3, &"", &"rake_trial", &""],
	&"shears": [3, &"boss", &"shears_trial", &""],
	&"crutch": [4, &"boss_first", &"duo_trial", &""],
	&"snuffer": [4, &"", &"snuffer_trial", &""],
	&"lightning_rod": [4, &"boss_second", &"roof_trial", &""],
	&"favourite": [4, &"boss", &"king_trial", &""],
	&"wizard": [4, &"boss", &"wizard_trial", &""],
}
## Their most health so many times over, so no one blow fells them.
const STURDY: float = 20.0
## A hit within so many ticks of a threat was one a player could see.
const SEEN_BEFORE: int = 30
const ACTING: Array[AIBrain.State] = [AIBrain.State.ATTACK, AIBrain.State.WINDUP, AIBrain.State.CHANNEL, AIBrain.State.LIE]

var _flow: Node = null
var _registry: Node = null
var _events: EventBus = null
var _bots: Array[FarBot] = []
var _wizards: Array[Actor] = []
var _boss: Actor = null
## The boss's bodies that stand (partners, halves, pieces), and everybody who stands against the players.
var _own: Array[Actor] = []
var _foes: Array[Actor] = []
var _tally: Tally = null
var _reader: ThreatReader = null
var _phase: int = 0
var _last_phase: int = 0
var _limit: float = 180.0
var _most_phase: float = 45.0
var _place: int = 0
var _rounds: bool = false
## `--no-dash`: they never dash.
var _dashes: bool = true
var _tick: int = 0
var _threatened_at := PackedInt32Array()
## By body: the attack it is in (its name; none: ""), and the ticks since the last of them ended, until the next winds up.
var _in_attack: Dictionary[int, String] = {}
## By body: the last attack it was in.
var _last_attack: Dictionary[int, String] = {}
var _rested: int = -1


func _init() -> void:
	pin_room = false
	warm_first = false


func take() -> void:
	# (`--write-movie` films the fight, sound and all: every frame is drawn.)
	if OS.has_feature("movie"):
		draw_between = true
		_set_drawing(true)
	if not need(["Registry", "Flow", "PlayerInput", "Events", "Projectiles", "Actors", "Combat"]):
		return
	_flow = root.get_node("Flow")
	_registry = root.get_node("Registry")
	_events = EventBus.of(root)
	var bosses: PackedStringArray = PackedStringArray(BOSSES.keys())
	var players: PackedStringArray = ["1", "4"]
	var builds: PackedStringArray = PackedStringArray(Strong.names())
	var seeds := Vector2i(1, 2)
	var part := Vector2i(1, 1)
	var only_table: bool = false
	for arg: String in OS.get_cmdline_user_args():
		var value: String = arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--boss": bosses = value.split(",")
			"--players": players = value.split(",")
			"--builds": builds = value.split(",")
			"--seeds": seeds = Vector2i(value.get_slice("-", 0).to_int(), value.get_slice("-", value.get_slice_count("-") - 1).to_int())
			"--limit": _limit = value.to_float()
			"--phase": _most_phase = value.to_float()
			"--place": _place = value.to_int()
			"--rounds": _rounds = true
			"--no-dash": _dashes = false
			"--part": part = Vector2i(value.get_slice("/", 0).to_int(), value.get_slice("/", 1).to_int())
			"--table": only_table = true
	for boss in bosses:
		if not BOSSES.has(StringName(boss)):
			fail("no boss '%s'; there are %s" % [boss, ", ".join(PackedStringArray(BOSSES.keys()))])
			return
	if not only_table:
		_hear()
		SessionRules.machine().boss_intros = 0
		var number: int = 0
		for boss in bosses:
			for count in players:
				for build in builds:
					for dice in range(seeds.x, seeds.y + 1):
						number += 1
						if number % part.y == part.x % part.y:
							if not await _play(StringName(boss), clampi(count.to_int(), 1, 4), StringName(build), dice):
								return
	if part.y == 1:
		print("\n".join(Tally.tables(_kept(bosses, players, builds, seeds))))


## The fights asked for that lie in the folder, played this way (`_way`).
func _kept(bosses: PackedStringArray, players: PackedStringArray, builds: PackedStringArray, seeds: Vector2i) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for name: String in DirAccess.get_files_at(KEPT):
		var one: Variant = JSON.parse_string(FileAccess.get_file_as_string(KEPT.path_join(name)))
		if one is Dictionary and bosses.has(one["boss"]) and players.has(str(int(one["players"]))) and builds.has(one["build"]) and int(one["seed"]) >= seeds.x and int(one["seed"]) <= seeds.y and name.ends_with("_%d%s.json" % [int(one["seed"]), _way()]):
			out.append(one)
	return out


## How much harder its row is than the run's first: (with `players` players, with one).
static func scale_of(boss: StringName, players: int) -> Vector2:
	var level: int = BOSSES[boss][0]
	var rules: ChamberRules = CHAMBERS.chambers[level]
	var kind: StringName = BOSSES[boss][1]
	var row: int = rules.rows - 1 if kind == &"boss" else rules.mini_boss_row
	for breather: BreatherRow in rules.breather_rows:
		if breather.kinds.has(kind):
			row = breather.row
	var depth: int = row
	for before in level:
		depth += CHAMBERS.chambers[before].rows
	return Vector2(CHAMBERS.biome_room_scale(rules.rules, depth, players) * rules.row_scale(row, players), CHAMBERS.biome_room_scale(rules.rules, depth, 1))


## The same scale at every depth of a run of `players`, whose one place's foes hit as `harm` says (null: as their data does).
static func scaling_of(scale: Vector2, players: int, harm: PlaceHarm = null) -> RunScaling:
	var made := RunScaling.new()
	made.per_depth = ScaleCurve.make(scale.y, scale.y)
	var most: int = RunScaling.MOST_PLAYERS - 1
	made.per_player = ScaleCurve.make(1.0, 1.0 + (scale.x / scale.y - 1.0) * most / maxi(players - 1, 1))
	if harm != null:
		made.per_place = [harm] as Array[PlaceHarm]
	return made


func _play(boss: StringName, players: int, build: StringName, dice: int) -> bool:
	for index in players:
		var bot := FarBot.new()
		if not bot.join(index, FarBot.Mode.FIGHTER, root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return false
		_bots.append(bot)
	var data := _registry.call("get_resource", &"bosses", boss) as EnemyBase
	var run: StringName = BOSSES[boss][2]
	if run == &"":
		# (A biome of its own: a room draws its boss from its biome's.)
		var alone := StringName(ALONE + boss)
		data.biomes = [alone] as Array[StringName]
		data.min_depth = 0
		run = PinnedRun.pin(_registry, _registry.call("get_resource", &"rooms", BOSSES[boss][3]) as RoomBase, alone, RoomKind.FILL_MINI_BOSS if data.is_mini_boss() else RoomKind.FILL_BOSS)
	(_registry.call("get_resource", &"runs", run) as RunDefinition).scaling = scaling_of(scale_of(boss, players), players, CHAMBERS.scaling.per_place[BOSSES[boss][0]])
	_flow.set(&"run_id_to_play", run)
	seed(dice)
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", players - 1) != null and _find(boss), 900):
		fail("%s did not come" % boss)
		return false
	for bot in _bots:
		var wizard := _flow.call("get_wizard", bot.player) as Actor
		_wizards.append(wizard)
		if not Strong.hold(wizard, build, _place if _place > 0 else int(BOSSES[boss][0]) + 1, players):
			fail("P%d does not hold %s" % [bot.player + 1, build])
			return false
	if not await wait_for(func() -> bool: return not _boss.is_spawning(), 3600):
		fail("%s did not rise" % boss)
		return false
	await _fight(boss, players, build, dice)
	for bot in _bots:
		bot.leave()
	_bots.clear()
	_wizards.clear()
	_flow.call("stop_run")
	await settle(10)
	return true


## Whether `boss` is there; the one who comes only once another has fallen is called by that one's fall.
func _find(boss: StringName) -> bool:
	for body: Variant in (_flow.get(&"_enemies") as Array) + Array(_flow.get(&"contents").bodies):
		var one: Actor = body as Actor if is_instance_valid(body) else null
		if one == null or one.data == null:
			continue
		if one.data.id == boss:
			_boss = one
			return true
		if boss == &"wizard" and one.data.boss and not one.is_spawning() and not one.is_dying():
			_events.crumble_requested.emit(one.id)
	return false


func _fight(boss: StringName, players: int, build: StringName, dice: int) -> void:
	_reader = ThreatReader.new()
	_reader.rounds = _rounds
	_tally = Tally.new()
	var health: float = _boss.health.max_health
	for partner: Actor in _boss.partners:
		health += partner.health.max_health
	_tally.begin(boss, players, build, dice, health)
	_threatened_at.resize(players)
	_threatened_at.fill(-SEEN_BEFORE)
	_in_attack.clear()
	_last_attack.clear()
	_rested = -1
	_phase = 0
	# (A partner stands among the pieces too: only a body that bursts has them for its last phase.)
	_last_phase = _boss.data.phases.size() if not _boss.data.phases.is_empty() and _boss.data.phases[-1].bursts else 0
	_tick = 0
	var grid: RoomGrid = _boss.projectiles.grid()
	for seat in players:
		var wizard: Actor = _wizards[seat]
		wizard.health.max_health *= STURDY
		wizard.health.health = wizard.health.max_health
		var bot: FarBot = _bots[seat]
		bot.reader = _reader
		bot.dashes = _dashes
		bot.wizard = wizard
		bot.party = _wizards
		bot.grid = grid
		bot.floor_box = grid.place_rect(grid.place_at(_boss.place())).grow(-40.0)
	while _tick < _limit * 60.0 and _look_round():
		_tick += 1
		if _own.is_empty():
			await physics_frame
			continue
		_watch_attacks()
		_reader.look_all(_boss, _foes, _own)
		_phase = _phase_now()
		_tally.tick(_phase, 1.0 / 60.0, _is_open())
		for seat in players:
			var wizard: Actor = _wizards[seat]
			_bots[seat].foe = _nearest(wizard)
			var by: PackedInt32Array = _reader.threats(wizard.place() + wizard.body_offset, wizard.hurtbox.outer_radius())
			if not by.is_empty():
				_threatened_at[seat] = _tick
			var lost: float = wizard.health.max_health - wizard.health.health
			_tally.seat_tick(_phase, 1.0 / 60.0, seat, by, lost)
			if lost > 0.0:
				wizard.health.heal(lost)
		_push_on()
		await physics_frame
	var fell: bool = not _look_round()
	_tally.record["fell"] = fell
	_keep(_tally.record)
	print("FAR %s, %d with %s, seed %d: %s after %.0f s, %.0f damage to its %.0f health" % [boss, players, build, dice, "it fell" if fell else "it stands", _tick / 60.0, _tally.record["damage"], _tally.record["health"]])
	_tally = null
	_own.clear()


## A phase that has lasted long enough ends as if its boss had been hurt enough (the last one goes on).
func _push_on() -> void:
	var phases: Phases = _boss.phases
	if phases == null or _tally.phase(_phase)["seconds"] < _most_phase or phases.current + 1 >= _boss.data.phases.size():
		return
	var next: EnemyPhase = _boss.data.phases[phases.current + 1]
	if next.partner_falls:
		if _boss.partners_fallen > 0:
			return
		# It is one of the two who ends it: whichever is hurt the most falls.
		var worst: Actor = _boss
		for partner: Actor in _boss.partners:
			if partner.health.health / partner.health.max_health < worst.health.health / worst.health.max_health:
				worst = partner
		_tally.record["pushed"] += 1
		root.get_node("Combat").call("hit", -1, worst, worst.health.max_health * 10.0)
		return
	var mark: float = _boss.health.max_health * next.health_below
	if _boss.health.health > mark:
		_boss.health.health = mark
		_tally.record["pushed"] += 1


## What tells fights played with `--no-dash`, `--rounds` or `--place` apart in the folder.
func _way() -> String:
	return ("" if _dashes else "_nodash") + ("_rounds" if _rounds else "") + ("_place%d" % _place if _place > 0 else "")


func _keep(record: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(KEPT)
	FileAccess.open("%s/%s_%d_%s_%d%s.json" % [KEPT, record["boss"], record["players"], record["build"], record["seed"], _way()], FileAccess.WRITE).store_string(JSON.stringify(record))


## Everybody who stands against the players now, and of them the boss's own bodies; false once none of those is left (a
## piece of one that burst may still be rising: then none stands yet).
func _look_round() -> bool:
	_foes.clear()
	var actors := root.get_node("Actors") as ActorsScript
	var ids := PackedInt32Array()
	ids.resize(ActorsScript.ACTORS)
	for at in actors.open_ids(ids):
		var body := actors.node_of(ids[at]) as Actor
		if body != null and body.data != null and actors.team_of(ids[at]) != ActorsScript.TEAM_WIZARDS and not body.is_dying() and not body.is_spawning():
			_foes.append(body)
	var whole: Array = Array(_own) + Array((_flow.get(&"bursts") as BurstLines).pieces)
	if is_instance_valid(_boss):
		whole.append(_boss)
		for partner in _boss.partners:
			whole.append(partner)
	whole = whole.filter(func(body: Variant) -> bool: return is_instance_valid(body) and not (body as Actor).is_dying())
	_own.assign(_foes.filter(func(body: Actor) -> bool: return whole.has(body) or is_instance_valid(body.half_of) and whole.has(body.half_of)))
	if not _own.is_empty() and (not is_instance_valid(_boss) or not _own.has(_boss)):
		_boss = _own[0]
	return not whole.is_empty()


func _phase_now() -> int:
	# (The pieces of one that burst are its last phase.)
	var burst: bool = not (_flow.get(&"bursts") as BurstLines).pieces.is_empty()
	var most: int = maxi(_phase, _last_phase) if burst else _phase
	for body in _own:
		if body.phases != null:
			most = maxi(most, body.phases.current + 1)
	return most


func _is_open() -> bool:
	return _own.all(func(body: Actor) -> bool: return float(root.get_node("Combat").call("dazed_left", body)) > 0.0 or (_brain(body) != null and _brain(body).state == AIBrain.State.OPEN))


func _nearest(wizard: Actor) -> Actor:
	var best: Actor = _own[0]
	for body in _own:
		if body.place().distance_squared_to(wizard.place()) < best.place().distance_squared_to(wizard.place()):
			best = body
	return best


static func _brain(body: Actor) -> AIBrain:
	return (body.controller as AIController).brain if body.controller is AIController else null


## What `body`'s attack under way is called: its staffs' names (none: "").
static func _attack_of(body: Actor) -> String:
	var brain: AIBrain = _brain(body)
	if brain == null or not ACTING.has(brain.state):
		return ""
	var plan: AttackPlan = AIAttackPlans.current(brain)
	if plan == null:
		return _staff_name(body, brain.telegraph_staff()) if brain.telegraph_staff() >= 0 else ""
	var names := PackedStringArray()
	for at in plan.staffs:
		var entries: Array = body.staff_entries()
		if plan.by_circle:
			names.append("its adds' %d" % (at + 1))
		elif at < entries.size():
			names.append((entries[at] as StaffCards).staff.display_name)
	return " + ".join(names) if not names.is_empty() else "%s %d" % [body.data.id, brain.attack_next + 1]


static func _staff_name(body: Actor, hand: int) -> String:
	var staff: StaffBase = body.caster.staff_of(hand)
	return staff.display_name if staff != null else ""


func _watch_attacks() -> void:
	var acts: bool = false
	for body in _own:
		var now: String = _attack_of(body)
		if now != "" and now != _in_attack.get(body.id, ""):
			_reader.attack = _tally.attack(_phase, now)
		_in_attack[body.id] = now
		if now != "":
			_last_attack[body.id] = now
		acts = acts or now != ""
	if _rested >= 0:
		_rested += 1
	elif not acts and _reader.attack >= 0:
		_rested = 0


func _hear() -> void:
	_events.cast_winding.connect(_on_winding)
	_events.projectile_hit.connect(_on_projectile_hit)
	_events.projectile_impact.connect(func(caster: int, target: Node, _at: Vector2, _way: Vector2) -> void:
		if target == null and _is_ours(caster):
			_tally.shot(_phase, &"wall")
			_tally.shot(_phase, &"missed", -1))
	_events.projectile_expired.connect(func(caster: int, _at: Vector2, _tag: int, _shot: int) -> void:
		if _is_ours(caster):
			_tally.shot(_phase, &"missed"))
	_events.shot_blocked.connect(_on_blocked)
	_events.hit_landed.connect(_on_hit)


func _is_ours(caster: int) -> bool:
	return _tally != null and _wizards.any(func(wizard: Actor) -> bool: return is_instance_valid(wizard) and wizard.id == caster)


func _on_winding(caster: int, staff: int, _card: StringName, _origin: Vector2, _direction: Vector2, seconds: float, _tint: Color, _look: int, _tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
	if _tally == null:
		return
	for body in _own:
		if is_instance_valid(body) and body.id == caster:
			var name: String = _attack_of(body)
			_tally.wound(_phase, name if name != "" else _staff_name(body, staff), seconds)
			if _rested >= 0:
				_tally.gap(_phase, _rested / 60.0)
				_rested = -1


func _on_projectile_hit(caster: int, target: Node, _at: Vector2, _tag: int, shot: int) -> void:
	if shot < 0 or not _is_ours(caster):
		return
	var count: int = root.get_node("Projectiles").get("impact_count")
	var body := target as Actor
	if not _own.has(body):
		_tally.shot(_phase, &"others", count)
	elif body.health.invincible or body.health.is_protected():
		_tally.shot(_phase, &"shut", count)
	else:
		_tally.shot(_phase, &"hit", count)


## (What a body stops itself, its front or a parry, names no shot; what its shots stop names them.)
func _on_blocked(by: int, _at: Vector2, _tag: int, shot: int) -> void:
	if _tally != null and _foes.any(func(body: Variant) -> bool: return is_instance_valid(body) and (body as Actor).id == by):
		_tally.shot(_phase, &"front" if shot < 0 else &"others")


## What a hit takes of a wizard as it is in play: a fall takes a share of its most health, which is `STURDY` times over here.
static func taken(amount: float, kind: StringName) -> float:
	return amount / STURDY if kind == CombatScript.KIND_FALL else amount


## What a hit is told as: the attack its shot came of (one of no shot: its caster's under way, or its last), or the foe
## that is not the boss, or the room; then the hit's kind and its card.
func _what_struck(caster: int, kind: StringName, shot: int, card: StringName) -> String:
	var from: String = "the room"
	var body := (root.get_node("Actors") as ActorsScript).node_of(caster) as Actor if caster >= 0 else null
	if body != null and _own.has(body):
		from = _tally.name_of(_reader.attack_of(shot)) if shot >= 0 else ""
		if from == "":
			from = _last_attack.get(caster, String(body.data.id))
	elif body != null and body.data != null:
		from = String(body.data.id)
	return "%s (%s)" % [from, " ".join([kind, card]).strip_edges()]


func _on_hit(caster: int, target: Node, amount: float, _at: Vector2, kind: StringName, shot: int, card: StringName) -> void:
	if _tally == null or amount <= 0.0 or kind == &"heal":
		return
	if _is_ours(caster) and _own.has(target):
		_tally.record["damage"] += amount
	var seat: int = _wizards.find(target)
	if seat >= 0 and not _is_ours(caster) and kind != &"status":
		var seen: bool = _tick - _threatened_at[seat] <= SEEN_BEFORE
		var took: float = taken(amount, kind)
		if took < amount:
			# (What it lost is read from its health each tick.)
			_wizards[seat].health.heal(amount - took)
		_tally.struck(seen, took, _what_struck(caster, kind, shot, card))
		if not seen:
			print("  not read: %s %s in %s" % [kind, card, _in_attack.values()])
