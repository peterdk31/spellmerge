extends "res://tests/support/suite.gd"
## Nobody of a boss's fight goes for another of it (the owner, 2026-12-29: "Duo bosses should not aggro eachother";
## `Actor.fights_beside`, gameplay/ai/README.md, "Partners"), however they come to hurt or face each other: any
## spell, any element, a homing shot, what is left on the floor, a grudge from before, a possession that ends.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const STEP: float = Fixture.STEP
const HERE := Vector2(100.0, 200.0)
const BETWEEN := Vector2(160.0, 200.0)
const PLAYER := Vector2(230.0, 200.0)
## Spells cast from close by, and from how far; any other is from BY_SHOT.
const CLOSE: Array[StringName] = [&"scythe", &"hammer", &"chakram", &"wisps", &"pulse", &"wall"]
const BY_HAND: float = 30.0
const BY_SHOT: float = 130.0

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)
	fx.players[0].set_place(PLAYER)


func after_each() -> void:
	fx.free_all()


## Data of a body that stands where it is, holding `cards` (none: it only looks).
func _data(cards: Array = []) -> EnemyBase:
	var data: EnemyBase = Fixture.staffed([cards] if not cards.is_empty() else [])
	data.contact_damage = 0
	data.move_speed = 0.0
	data.max_health = 5000
	return data


func _pair(first: Actor, second: Actor) -> void:
	first.partners.append(second)
	second.partners.append(first)


func _brain(body: Actor) -> AIBrain:
	return Fixture.ai(body).brain


func _hit(by: Actor, on: Actor) -> void:
	fx.combat.hit(by.id, on, 1)


## `body` goes for the player, with nothing held against anybody.
func _check_at_player(body: Actor, what: String) -> void:
	check(_brain(body).grudge == null, "%s: no grudge" % what)
	check(_brain(body).target == fx.players[0], "%s: it goes for the player" % what)


## Every way a spell of the one can touch the other, who stands in its line to the player.
func test_no_spell_of_a_partner_turns_it() -> void:
	var spells: Array[Array] = [
		[&"bolt"], [&"reach", &"heavy", &"bolt"], [&"homing", &"bolt"], [&"fire", &"bolt"], [&"frost", &"bolt"], [&"storm", &"bolt"],
		[&"beam"], [&"saw"], [&"on_hit", &"bolt", &"thunderbolt"], [&"on_expire", &"bolt", &"pool"], [&"on_expire", &"bolt", &"rune"],
		[&"scythe"], [&"hammer"], [&"chakram"], [&"wisps"], [&"pulse"], [&"wall"],
	]
	for cards: Array in spells:
		var what: String = " ".join(cards)
		# How far off the player stands: each spell from where it is cast at all, the partner just before them.
		var far: float = BY_HAND if CLOSE.has(cards[-1]) else BY_SHOT
		var behind: Actor = fx.imp(HERE, _data(cards))
		var ahead: Actor = fx.imp(HERE + Vector2(far - 12.0, 0.0), _data())
		fx.players[0].set_place(HERE + Vector2(far, 0.0))
		_pair(behind, ahead)
		var hurt: Array[int] = [0]
		ahead.damaged.connect(func(by: int, amount: float, _element: StringName) -> void: hurt[0] += int(by == behind.id and amount > 0.0))
		var strayed: bool = false
		for i in int(6.0 / STEP):
			fx.players[0].health.heal(1000.0)
			fx.run_all(1)
			for body: Actor in [behind, ahead]:
				strayed = strayed or _brain(body).grudge != null or (_brain(body).target != null and _brain(body).target != fx.players[0])
		check(hurt[0] > 0, "%s: it hits the partner (%d times)" % [what, hurt[0]])
		check(not strayed, "%s: and neither goes for the other" % what)
		for body: Actor in [behind, ahead]:
			fx.enemies.erase(body)
			body.free()


## A boss's adds, what it burst into and what belongs to one of them are no `partners`, and the same holds.
func test_nor_any_two_of_a_boss_s_fight() -> void:
	var boss_data: EnemyBase = _data()
	boss_data.boss = true
	var mini_data: EnemyBase = _data()
	mini_data.stagger = EnemyBase.MINI_BOSS
	var called: Callable = func(body: Actor) -> void: body.is_add = true
	var boss: Actor = fx.imp(HERE, boss_data)
	var mini: Actor = fx.imp(HERE + Vector2(0.0, 40.0), mini_data)
	var add: Actor = fx.enemy(Fixture.ImpData.scene, _data(), BETWEEN, called)
	var other: Actor = fx.enemy(Fixture.ImpData.scene, _data(), BETWEEN + Vector2(0.0, 40.0), called)
	var owned: Actor = fx.imp(BETWEEN + Vector2(0.0, 80.0), _data())
	owned.belongs_to = add.id
	fx.run_all(1)
	for two: Array in [[boss, add], [mini, add], [add, other], [other, owned], [boss, owned]]:
		_hit(two[0], two[1])
		_hit(two[1], two[0])
		fx.run_all(1)
		_check_at_player(two[0], "%s and %s" % two)
		_check_at_player(two[1], "%s and %s" % [two[1], two[0]])
	var stranger: Actor = fx.imp(HERE + Vector2(0.0, 80.0), _data())
	_hit(stranger, add)
	check(_brain(add).grudge == stranger, "a foe of the room's own is answered, as ever")


## What a shot sent back comes to: it is the sender's from then on, so its shooter is hurt by its partner's hand.
func test_a_hit_by_its_partner_s_hand_is_forgiven() -> void:
	var shooter: Actor = fx.imp(HERE, _data([&"bolt"]))
	var sender: Actor = fx.imp(BETWEEN, _data())
	_pair(shooter, sender)
	fx.run_all(1)
	_hit(sender, shooter)
	fx.run_all(1)
	_check_at_player(shooter, "hit by its partner")


## One hurt in the tick before they came apart lets go of it.
func test_a_grudge_from_before_is_let_go() -> void:
	var whole: Actor = fx.imp(HERE, _data())
	var half: Actor = fx.imp(BETWEEN, _data())
	fx.run_all(1)
	_hit(half, whole)
	fx.run_all(1)
	check(_brain(whole).target == half, "two strangers: it is after the other")
	half.become_half(whole)
	fx.run_all(1)
	_check_at_player(whole, "two halves")
	_brain(whole).carry_grudge(half, 4.0)
	check(_brain(whole).grudge == null, "and none is handed to it")


## Possessed by a player it is a player's body, and is fought; given back, it is a partner again.
func test_a_possessed_partner_is_fought_until_it_is_given_back() -> void:
	var first: Actor = fx.imp(HERE, _data())
	var second: Actor = fx.imp(BETWEEN, _data())
	_pair(first, second)
	fx.run_all(1)
	check(first.fights_beside(second) and second.fights_beside(first), "side by side")
	check(Possession.begin(fx.players[0], second, 60.0) != null, "possessed")
	check(not first.fights_beside(second), "a player's now")
	fx.run_all(int(1.0 / STEP))
	check(_brain(first).target == second, "and the nearest to go for")
	_hit(second, first)
	_brain(first)._turn_to = second
	second.possessed_by.end()
	# (The table the nearest foe is found in has its team a tick later.)
	fx.run_all(2)
	_check_at_player(first, "given back")
	_check_at_player(second, "the one given back")


## The last one left holds nothing against what is left of the fight either.
func test_the_last_of_two_and_an_add() -> void:
	var first: Actor = fx.imp(HERE, _data())
	var second: Actor = fx.imp(BETWEEN, _data())
	_pair(first, second)
	var add: Actor = fx.enemy(Fixture.ImpData.scene, _data(), BETWEEN + Vector2(0.0, 40.0), func(body: Actor) -> void: body.is_add = true)
	first.partner_fell(second)
	check(first.partners.is_empty() and first.fights_beside(add), "alone, still of the fight")
	_hit(add, first)
	_hit(first, add)
	fx.run_all(2)
	_check_at_player(first, "the last one, hit by an add")
	_check_at_player(add, "the add, hit by it")
