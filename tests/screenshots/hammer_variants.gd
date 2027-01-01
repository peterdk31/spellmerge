extends RefCounted
## WORK BRANCH ONLY: the hammer's candidate moves for a wizard, put on the loaded card (`use`).
static var CARD: CarrierCard = load("res://content/spells/carriers/hammer/hammer.tres")
const PAUSE: float = 0.7


static func use(name: String) -> void:
	CARD.wizard_move = null
	match name:
		"march":
			_combo([_slam(18.0, 2.0, 3.5, 0.18, 0.25, 260.0, 1), _slam(31.0, 2.0, 4.0, 0.18, 0.25, 300.0, 2), _slam(46.0, 2.6, 7.5, 0.36, 0.6, 480.0, 0)])
		"swings":
			_combo([_side(1.0, 2.0, 3.5, 0.16, 0.26, 170.0, 1), _side(-1.0, 2.0, 3.5, 0.16, 0.26, 170.0, 2), _slam(36.0, 2.6, 8.0, 0.36, 0.63, 420.0, 0)])
		"grow":
			_combo([_slam(18.0, 1.5, 3.0, 0.16, 0.22, 90.0, 1), _slam(24.0, 2.2, 4.5, 0.2, 0.28, 130.0, 2), _slam(32.0, 3.3, 7.5, 0.38, 0.6, 420.0, 0)])
		"size15":
			_combo([_slam(32.0, 1.5, 5.0, 0.25, 0.35, 240.0, 3)])
		"size20":
			_combo([_slam(32.0, 2.0, 5.0, 0.25, 0.35, 240.0, 3)])
		"size25":
			_combo([_slam(32.0, 2.5, 5.0, 0.25, 0.35, 240.0, 3)])


static func _combo(cards: Array) -> void:
	var first: CarrierCard = cards[0]
	first.combo_pause = PAUSE
	for n in range(1, cards.size()):
		first.blows.append(cards[n])
	CARD.wizard_move = first


static func _plain(reach: float, size: float, damage: float, wind: float, down: float, knock: float) -> CarrierCard:
	var card: CarrierCard = CARD.duplicate() as CarrierCard
	card.wizard_move = null
	card.blows = [] as Array[CarrierCard]
	card.ray_length = reach
	card.weapon_size = size
	card.base_damage = damage
	card.wind_up = wind
	card.wind_down = down
	card.knockback = knock
	return card


## An overhead slam; `next` says how the staff waits after it: 1 half up, 2 high up and glowing, 0 and 3 at rest.
static func _slam(reach: float, size: float, damage: float, wind: float, down: float, knock: float, next: int) -> CarrierCard:
	var card: CarrierCard = _plain(reach, size, damage, wind, down, knock)
	card.staff_pose = CARD.staff_pose.duplicate(true)
	if next == 0:
		# The heavy one lies there a moment.
		card.staff_pose[6]["at"] = 0.2
		card.staff_pose[7]["at"] = 0.5
	card.staff_pose = _wait(card.staff_pose, next, down)
	return card


## The head swung round low from one side (`way` 1) or back from the other (-1).
static func _side(way: float, size: float, damage: float, wind: float, down: float, knock: float, next: int) -> CarrierCard:
	var card: CarrierCard = _plain(27.0, size, damage, wind, down, knock)
	card.lifetime = 0.16
	card.arc = 210.0 * way
	var t: float = 105.0 * way
	card.staff_pose = _wait([
		{"phase": "wind", "at": 0.7, "turn": -t - 12.0 * way, "push": 2, "glow": 0.5, "form": 1.0, "ease": "out", "mood": "angry"},
		{"phase": "wind", "at": 1.0, "turn": -t, "push": 4, "glow": 0.7, "form": 1.0},
		{"phase": "strike", "at": 1.0, "turn": t, "push": 4, "glow": 0.9, "form": 1.0},
		{"phase": "after", "at": 0.1, "turn": t + 14.0 * way, "push": 3, "glow": 0.4, "form": 1.0, "ease": "out"},
		{"phase": "after", "at": 0.26, "turn": t, "push": 2, "form": 1.0}] as Array[Dictionary], next, down, t)
	return card


static func _wait(keys: Array[Dictionary], next: int, down: float, turn: float = -30.0) -> Array[Dictionary]:
	if next == 0 or next == 3:
		return keys
	keys.remove_at(keys.size() - 1)
	var held: Dictionary = {"turn": turn, "lift": 4, "push": -2, "glow": 0.25, "form": 0.8}
	if next == 2 and turn == -30.0:
		held = {"turn": -62.0, "lift": 12, "push": -5, "glow": 0.7, "form": 1.0}
	elif next == 2:
		held = {"turn": turn * 0.6, "lift": 9, "push": -3, "glow": 0.7, "form": 1.0}
	for at: float in [0.26, down + PAUSE - 0.1]:
		var key: Dictionary = held.duplicate()
		key["phase"] = "ready"
		key["at"] = at
		keys.append(key)
	keys.append({"phase": "ready", "at": down + PAUSE + 0.15})
	return keys
