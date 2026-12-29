extends "res://tests/support/suite.gd"
## Every boss does what it is seen to do (content/bosses/README.md): each attack of each phase of each boss is set going, and
## where a staff of it or its dig winds up under a cue its body has a gesture for (`StaffBase.wind_cue`,
## `PropDig.wind_cue`, `CreatureLook.gestures`), that gesture is done and no other attack's, whether the staff is in its hand
## or planted (`AttackPlan.plants`). What casts on by itself (`AttackPlan.stays`) does not move the body in its next attacks
## either, which its AI chooses. (Not here: attacks its adds play for it, and staffs that copy.) Shared code picks the gesture, so a change of it is caught
## here, whichever boss it was made for.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const ROOM := Rect2(0.0, 0.0, 832.0, 544.0)
## Seconds an attack is watched beyond its own.
const BEYOND: float = 1.0
const BEYOND_STAND: float = 4.0

var fx: Fixture
## The ticks a next attack wound up while the last one's staffs cast on.
var _alone: int = 0


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.projectiles.set_bounds(ROOM)


func after_each() -> void:
	fx.free_all()


func test_every_attack_with_a_gesture_shows_it() -> void:
	var shown: int = 0
	var planted: int = 0
	for data: EnemyBase in fx.registry.call("get_all", &"bosses"):
		var cues: Array[StringName] = _cues_of(data)
		if cues.is_empty():
			continue
		for phase in range(-1, data.phases.size()):
			var count: int = _profile_of(data, phase).attack_plans.size()
			for at in count:
				var wanted: Array[StringName] = _wanted(data, phase, at, cues)
				if wanted.is_empty():
					continue
				var name: String = "%s, phase %d, attack %d" % [data.id, phase, at]
				var done: Array[StringName] = _watch(data, phase, at, name)
				for cue in wanted:
					check(cue in done, "%s: its body does \"%s\" (it did %s)" % [name, cue, done])
				shown += 1
				planted += int(_profile_of(data, phase).attack_plans[at].plants != null)
	check(shown >= 60 and planted >= 6, "the bosses' attacks were found, %d and %d of them planted" % [shown, planted])
	check(_alone > 0, "some cast on under a next attack (%d)" % _alone)


## The gestures `data`'s body did in the attack `at` of its phase `phase` (-1: before its first), begun as its AI does.
func _watch(data: EnemyBase, phase: int, at: int, name: String) -> Array[StringName]:
	var done: Array[StringName] = []
	fx.players[0].set_local_place(ROOM.get_center() + Vector2(90.0, 60.0))
	fx.players[0].health.invincible = true
	var body: Actor = fx.enemy(data.scene, data, ROOM.get_center())
	body.health.invincible = true
	var look: CreatureLook = Fixture.look(body)
	var brain: AIBrain = Fixture.ai(body).brain
	fx.run(body, 2)
	if phase >= 0:
		body.phases.begin(phase)
	brain.profile = _profile_of(data, phase)
	AIAttackPlans.restart(brain)
	brain.target = fx.players[0]
	var plan: AttackPlan = brain.profile.attack_plans[at]
	brain.attack_next = at
	for staff: int in plan.staffs:
		AIAttackPlans._take_up(brain, plan, staff)
	if plan.plants != null:
		AIAttackPlans._plant(brain, plan)
	brain.begin_attack(plan.seconds)
	var was: Array[StringName] = []
	for n in ceili((plan.seconds + (BEYOND_STAND if plan.stays > 0.0 else BEYOND)) / STEP):
		fx.run(body, 1)
		var acting: BodyGesture = look.body().acting
		if brain.state != AIBrain.State.ATTACK or not body.seen.is_telegraphing():
			continue
		var hand_now: int = brain.telegraph_staff()
		if body.spells.is_standing(body.id, hand_now) and body.caster.is_winding(hand_now):
			check(look._way_of_stand() == body.spells.cast_way_of(body.id, hand_now), "%s: it goes the way of the staff that winds up" % name)
		# (The body was drawn before this tick's casts left: one that is out goes on for its last picture.)
		if acting != null and look.body().struck <= 0.0 and n > 0:
			var its: Array[StringName] = _cues_in(brain, body)
			check(acting.cue in its or acting.cue in was, "%s: \"%s\" is not of the attack under way (%d: %s)" % [name, acting.cue, brain.attack_next, its])
		was = _cues_in(brain, body)
		if brain.attack_next == at and acting != null and acting.cue not in done:
			done.append(acting.cue)
		if brain.attack_next != at and range(body.caster.staff_count).any(func(hand: int) -> bool: return AIStands.goes_on(brain, hand)):
			_alone += 1
	fx.enemies.erase(body)
	body.free()
	return done


## The cues the staffs of that attack wind up under that its body has a gesture for.
func _wanted(data: EnemyBase, phase: int, at: int, cues: Array[StringName]) -> Array[StringName]:
	var found: Array[StringName] = []
	var plan: AttackPlan = _profile_of(data, phase).attack_plans[at]
	if plan.by_circle:
		return found
	if plan.digs != null and plan.staffs.is_empty() and plan.digs.wind_cue in cues:
		found.append(plan.digs.wind_cue)
	var entries: Array[StaffCards] = data.staffs
	for n in phase + 1:
		if not data.phases[n].staffs.is_empty():
			entries = data.phases[n].staffs
	# (What it casts as it lies in wait it casts lying down, with no gesture: only its blow, the first, has one.)
	for staff: int in plan.staffs if plan.lies == null else plan.staffs.slice(0, 1):
		var cue: StringName = entries[staff].staff.wind_cue
		# (One that copies holds no spell yet, so it winds up nothing.)
		if entries[staff].staff.copies_at_most > 0.0:
			continue
		if cue != &"" and cue in cues and cue not in found:
			found.append(cue)
	return found


## The cues of the attack under way.
func _cues_in(brain: AIBrain, body: Actor) -> Array[StringName]:
	var plan: AttackPlan = AIAttackPlans.current(brain)
	var found: Array[StringName] = []
	if plan.digs != null:
		found.append(plan.digs.wind_cue)
	for staff: int in plan.staffs:
		var hand: int = AIAttackPlans.hand_of(brain, staff)
		if hand >= 0:
			found.append(body.caster.staff_of(hand).wind_cue)
	return found


func _profile_of(data: EnemyBase, phase: int) -> AIProfile:
	for n in range(phase, -1, -1):
		if data.phases[n].profile != null:
			return data.phases[n].profile
	return data.profile


func _cues_of(data: EnemyBase) -> Array[StringName]:
	var found: Array[StringName] = []
	var scene: Node = own(data.scene.instantiate()) as Node
	var look := scene.get_node_or_null(^"CreatureLook") as CreatureLook
	if look != null:
		for one: BodyGesture in look.gestures:
			found.append(one.cue)
	return found
