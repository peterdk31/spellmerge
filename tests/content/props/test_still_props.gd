extends "res://tests/support/suite.gd"
## Props that only stand there (graveyard GY5): the three states files in content/props/base that any
## prop may name, and that every prop naming one is what the file says. `decor_states`: walked over
## and shot through (a broken staff, an open grave). `barrier_states`: stops feet, not shots (a fence).
## `post_states`: stops both and never breaks (a tree). Found by folder.
const Fixture := preload("res://tests/gameplay/actor/actor_fixture.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
## Each file: whether it blocks feet, whether hits land.
const KINDS: Dictionary[String, Array] = {
	"res://content/props/base/decor_states.tres": [false, false],
	"res://content/props/base/barrier_states.tres": [true, false],
	"res://content/props/base/post_states.tres": [true, true],
}

var _world: Fixture


func before_each() -> void:
	_world = Fixture.new(root)


func after_each() -> void:
	_world.free_all()


func test_each_blocks_what_its_kind_says_and_never_breaks() -> void:
	var met: Dictionary[String, int] = {}
	for item: Variant in _world.registry.call("get_all", "props"):
		var data := item as PropBase
		if data == null or data.states == null or not KINDS.has(data.states.resource_path):
			continue
		var kind: Array = KINDS[data.states.resource_path]
		met[data.states.resource_path] = met.get(data.states.resource_path, 0) + 1
		var body: Actor = _world.add(PropBody.make(data), Vector2(200.0, 200.0))
		check_equal(body.footprint.solid, kind[0], "%s: stops feet" % data.id)
		check_equal(body.hurtbox.is_on(), kind[1], "%s: is hit" % data.id)
		check(data.invincible and not data.swallowable(), "%s: nothing breaks or swallows it" % data.id)
		if kind[1]:
			_world.combat.hit(ActorsScript.NONE, body, 1000.0)
			check(not body.is_dying() and body.health.health > 0.0, "%s: stands after any hit" % data.id)
		if kind[0]:
			check(data.has_footprint(), "%s: ground of its own" % data.id)
		body.free()
	check_equal(met.size(), KINDS.size(), "a prop of each kind is found: %s" % met)
