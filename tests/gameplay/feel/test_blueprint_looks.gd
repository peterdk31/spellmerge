extends "res://tests/support/suite.gd"
## The blueprints' look and the islets' places' looks (meta progression MP9; gameplay/feel/blueprints.gd,
## place_looks.gd): a blueprint said laid is drawn in its tier's art (one a tier, 32 × 24 art pixels at
## 2x detail), coming in over frames; taken, it is marked kept (it rises and says so) and is gone after;
## gone otherwise it fades. The blueprint table's look stands at the Wright's place once its islet is up,
## not before, and goes with the hub.

const EventsScript := preload("res://core/events/events.gd")
const BlueprintsScript := preload("res://gameplay/feel/blueprints.gd")
const PlaceLooksScript := preload("res://gameplay/feel/place_looks.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")


func test_a_blueprint_comes_in_in_its_tier_and_goes_kept() -> void:
	for tier in LootTier.TIERS.size():
		check_equal(BlueprintsScript.art_of(tier).get_size(), Vector2(32, 24), "%s's art: 16 × 12 world pixels at 2x detail" % LootTier.NAMES[tier])
	check(BlueprintsScript.art_of(0) != BlueprintsScript.art_of(4), "each tier its own")
	var bus := own(EventsScript.new()) as EventsScript
	var look := BlueprintsScript.new()
	root.add_child(look)
	own(look)
	look.bind(bus)
	bus.blueprint_changed.emit(3, Vector2(40, 30), &"frost", LootTier.RARE, true)
	bus.blueprint_changed.emit(4, Vector2(60, 30), &"spray", LootTier.FABLED, true)
	check_equal(look.tiers_lying(), PackedInt32Array([LootTier.RARE, LootTier.FABLED]), "drawn in their tiers")
	look._process(1.0 / 60.0)
	var come: float = float((look._sheets[3] as Array)[2])
	check(come > 0.0 and come < 1.0, "it comes in over frames (%s)" % come)
	bus.blueprint_changed.emit(3, Vector2(40, 30), &"frost", LootTier.RARE, false)
	bus.blueprint_taken.emit(0, &"frost")
	check_equal(int((look._sheets[3] as Array)[3]), 1, "taken: kept, rising and saying so")
	bus.blueprint_changed.emit(4, Vector2(60, 30), &"spray", LootTier.FABLED, false)
	check_equal(int((look._sheets[4] as Array)[3]), 2, "gone otherwise: fading where it lies")
	check_equal(look.lying(), 0, "none lies")
	for frame in 30:
		look._process(1.0 / 60.0)
	check_equal(look.count(), 1, "the gone one is gone; the kept one still says so")
	for frame in 90:
		look._process(1.0 / 60.0)
	check_equal(look.count(), 0, "then no more")


func test_the_table_stands_at_the_wright_s_place_once_its_islet_is_up() -> void:
	var registry: RegistryScript = root.get_node("Registry") as RegistryScript
	var bus := own(EventsScript.new()) as EventsScript
	var look := PlaceLooksScript.new()
	root.add_child(look)
	own(look)
	look.setup(registry)
	look.bind(bus)
	var islet := registry.get_resource(&"islets", &"wright_islet") as IsletBase
	var socket := Vector2(100, 200)
	bus.islet_shown.emit(islet.id, IsletBase.Stage.READY, 0, socket, 3, Rect2(), Rect2())
	check(look.shown().is_empty(), "ready: no table yet")
	bus.islet_shown.emit(islet.id, IsletBase.Stage.UP, 0, socket, 3, Rect2(), Rect2())
	var table := PlaceLooksScript.source_of(registry, islet.place)
	var at: Vector2 = CoastSocket.islet_origin(socket, 3, islet.bridge, islet.landing) + islet.place_at + table.look_at
	check_equal(look.shown(), {&"blueprint_table": at}, "up: the table at the Wright's place")
	bus.place_act_done.emit(0, &"blueprint_table", &"frost", "")
	check(float((look._looks[&"blueprint_table"] as Array)[4]) >= 0.0, "a blueprint built lights it")
	bus.guide_placed.emit(ActorsScript.NONE, Vector2.ZERO, null)
	check(look.shown().is_empty(), "the hub left: gone")
