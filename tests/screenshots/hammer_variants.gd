extends RefCounted
## WORK BRANCH ONLY: the hammer's candidate moves for a wizard, put on the loaded card (`use`): `today`, `a` (today's pace),
## `b` (half again as slow and as strong), `size20` (today's with the head twice as big).
static var CARD: CarrierCard = load("res://content/spells/carriers/hammer/hammer.tres")


static func use(name: String) -> void:
	CARD.wizard_move = null
	match name:
		"a":
			CARD.wizard_move = _heavy(5.0, 0.25, 0.35, 0.12, 0.1, 300.0, &"hammer_slam", 0.46, 0.89, 0.06)
		"b":
			CARD.wizard_move = _heavy(7.5, 0.45, 0.53, 0.16, 0.22, 420.0, &"hammer_slam_b", 0.42, 0.93, 0.14)
		"size20":
			var card: CarrierCard = CARD.duplicate() as CarrierCard
			card.weapon_size = 2.0
			CARD.wizard_move = card


## `raised`: the share of the wind-up it is up by; `falls`: where it lets go; `stuck`: seconds it lies there past its strike.
static func _heavy(damage: float, wind: float, down: float, life: float, crush: float, knock: float, cue: StringName, raised: float, falls: float, stuck: float) -> CarrierCard:
	var card: CarrierCard = CARD.duplicate() as CarrierCard
	card.wizard_move = null
	card.weapon_size = 2.0
	card.ray_length = 30.0
	card.base_damage = damage
	card.wind_up = wind
	card.wind_down = down
	card.lifetime = life
	card.crush = crush
	card.knockback = knock
	card.lands_cue = cue
	card.misses_cue = &"hammer_thud"
	card.hit_sound = &"hammer_crush"
	card.staff_pose = [
		{"phase": "wind", "at": raised, "turn": -64, "lift": 12, "push": -6, "glow": 0.5, "shake": 0.2, "form": 1.0, "ease": "out", "mood": "angry"},
		{"phase": "wind", "at": falls, "turn": -74, "lift": 15, "push": -8, "glow": 1.0, "shake": 1.0, "stretch": -0.08, "form": 1.0, "ease": "inout", "mood": "furious"},
		{"phase": "wind", "at": 1.0, "turn": 35, "push": 6, "land": 1.0, "glow": 0.3, "stretch": 0.3, "form": 1.0, "ease": "in"},
		{"phase": "strike", "at": 0.15, "turn": 35, "push": 6, "land": 1.0, "stretch": -0.34, "form": 1.0, "ease": "out"},
		{"phase": "strike", "at": 0.7, "turn": 35, "push": 6, "land": 1.0, "stretch": -0.3, "form": 1.0},
		{"phase": "strike", "at": 1.0, "turn": 35, "push": 6, "land": 1.0, "stretch": -0.06, "form": 1.0, "ease": "inout"},
		{"phase": "after", "at": stuck, "turn": 35, "push": 5, "land": 1.0, "shake": 0.5, "form": 1.0},
		{"phase": "after", "at": stuck + 0.06, "turn": 30, "push": 2, "land": 0.9, "shake": 1.0, "stretch": 0.1, "form": 1.0, "ease": "in"},
		{"phase": "after", "at": stuck + 0.24, "ease": "out"}] as Array[Dictionary]
	return card
