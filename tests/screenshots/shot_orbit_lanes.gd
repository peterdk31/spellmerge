extends "res://tests/support/screenshot.gd"
## The telegraph of a beam that goes round its caster, and what the beam hits as it turns (Orbit;
## the owner, 2026-12-22), in the hub:
##
## - `orbit_lanes_<cards>` (`mirror`, `nova`): an enemy winds up, a lane for each copy from the staff's tip
##   out, each arrow the way it will turn. `orbit_lanes_<cards>_back`: its staff's second cast, which
##   turns the other way (`StaffBase.orbit_turns_back`); `orbit_lanes_<cards>_cast`: the beams just out.
## - `orbit_sweep_<n>`: a wizard's one beam turns through a ring of training dummies.

const IMP := preload("res://content/enemies/ember_imp/ember_imp.tres")
const DUMMY := preload("res://content/enemies/training_dummy/training_dummy.tres")
const STAFF := preload("res://content/wizard/staffs/dev/dev.tres")
const ROWS: Dictionary = {
	"mirror": [&"mirror", &"orbit", &"beam"],
	"nova": [&"nova", &"orbit", &"beam"],
}
## The frames waited into a wind-up of WIND seconds before its picture.
const INTO: int = 34
const WIND: float = 0.9
const HALF := Vector2i(300, 176)
## The ring of dummies round the wizard, and the stills of the turn, EVERY frames apart.
const RING: float = 120.0
const DUMMIES: int = 16
const STILLS: int = 4
const EVERY: int = 40
## The hub's open floor below the stone.
const START := Vector2(880.0, 640.0)


func take() -> void:
	if not need(["PlayerInput", "Flow", "Events", "Feel", "Spells"]):
		return
	var flow: Node = root.get_node("Flow")
	root.get_node("PlayerInput").call("add_virtual_device", 0)
	EventBus.of(root).emit_signal("hub_requested", 0)
	if not await wait_for(func() -> bool: return flow.get("mode") == &"hub" and flow.call("get_wizard", 0) != null):
		fail("the hub did not start")
		return
	var wizard: Actor = flow.call("get_wizard", 0) as Actor
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", true)
	for row: String in ROWS:
		await _lanes(wizard, row)
	EventBus.of(root).emit_signal("enemy_telegraphs_changed", false)
	await _sweep(wizard)


## An enemy with the cards of `row` winds up twice, its second cast the other way round.
func _lanes(wizard: Actor, row: String) -> void:
	var staff: StaffBase = IMP.staffs[0].staff.duplicate() as StaffBase
	staff.slots = 4
	staff.wind_up = WIND
	staff.spread = 0.0
	staff.max_mana = 1000.0
	staff.orbit_turns_back = true
	var entry := StaffCards.new()
	entry.staff = staff
	entry.cards.assign(ROWS[row])
	var data: EnemyBase = IMP.duplicate() as EnemyBase
	data.staffs = [entry]
	data.move_speed = 0.0
	Actor.set_place_of(wizard, START + Vector2(110.0, 0.0))
	var body: Actor = _stray(data, START)
	for ending: String in ["", "_back"]:
		if not await wait_for(func() -> bool: return body.caster.is_winding(0), 600):
			fail("%s%s: it did not wind up" % [row, ending])
			return
		await settle(INTO)
		await snap(body.global_position, "orbit_lanes_%s%s" % [row, ending], HALF, 2)
		if not await wait_for(func() -> bool: return not body.caster.is_winding(0), 200):
			fail("%s%s: its cast did not leave" % [row, ending])
			return
		if ending == "":
			await settle(6)
			await snap(body.global_position, "orbit_lanes_%s_cast" % row, HALF, 2)
	body.queue_free()
	await settle(240)


func _sweep(wizard: Actor) -> void:
	var spells: Node = root.get_node("Spells")
	Actor.set_place_of(wizard, START)
	for n in DUMMIES:
		_stray(DUMMY, START + Vector2.RIGHT.rotated(TAU * (float(n) + 0.5) / float(DUMMIES)) * RING)
	var cards: Array[StringName] = [&"fire", &"orbit", &"beam"]
	spells.call("install_staff", wizard.id, 3, spells.call("compile_staff", cards, STAFF))
	await settle(40)
	spells.call("cast_staff", wizard.id, 3, wizard.global_position, Vector2.RIGHT, 100.0)
	for still in STILLS:
		await settle(EVERY)
		await snap(wizard.global_position, "orbit_sweep_%d" % still, HALF, 2)


## The enemy `data` at `at` in the hub, playing by its own profile.
func _stray(data: EnemyBase, at: Vector2) -> Actor:
	var body := data.scene.instantiate() as Actor
	body.data = data
	(body.get_node(^"AIController") as AIController).profile = data.profile
	root.add_child(body)
	body.set_place(at)
	return body
