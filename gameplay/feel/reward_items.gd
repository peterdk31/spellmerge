extends Node2D
## The players' reward items on the floor (the owner's ask of 2026-11-19: a present player's reward
## lies as an item in the cleared room's middle, and that player opens its pick with A at it): each
## one the Rewards area says lies somewhere (`reward_item_changed`) is drawn there, under the bodies,
## as a chest about a cell across (docs/milestones/run-loop.md, RL1; the owner, 2026-12-02: "Reward
## chests are difficult to spot."): its body and lid in its player's colours (their ramp from
## docs/STYLE.md, so whose it is reads at a glance, with the hint's words for its owner), banded and
## trimmed in its tier's colour (`LootLooks`: its best choice's tier, `RewardOffer.tier`; common's
## gold), with its tier's outline, ring and pillar of light, a shadow, bobbing a pixel, a glint
## twinkling over its lid.
##
## **Smooth** (docs/STYLE.md): it comes in by STAGES (a sliver, half, whole), STAGE_FRAMES frames
## each. Taken (said not lying), it **bursts open**: its lid lifts through OPEN_STAGES looks (light
## spilling out between), its tier's burst flies, it says so (`burst`: Feel plays the tier's sound,
## flash and shake), it holds open BURST_FRAMES, then goes back down its STAGES. One gone
## without being picked (the tier `GONE_QUIETLY`: lost with its world, or dropped by a restore) and a
## forgetting (offer -1) not said again go quietly, with no burst. The glint runs through its 3
## frames and rests. Whole pixels, never a fade. After a restore the Rewards area says gone each it
## no longer holds and each lying one again; one said again keeps how far it had come in.
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as items come and go.

const EventsScript := preload("res://core/events/events.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")

## A chest of `tier` burst open at `at` (world pixels): its sound, flash and shake are Feel's
## (`loot_landings.gd`).
signal burst(tier: int, at: Vector2)

## Under the bodies, as the items on the ground.
const Z: int = 0
## The share of its height drawn by stage, coming in (the last its whole look), and frames a stage.
const STAGES: PackedFloat32Array = [0.34, 0.67, 1.0]
const STAGE_FRAMES: float = 3.0
## The chest's size (about a cell across: world pixels, its lid's height among it), how high it
## floats over its shadow, how far it bobs and how fast.
const CHEST: Vector2 = Vector2(26.0, 20.0)
const LID: float = 7.0
const LIFT: float = 3.0
const BOB: float = 1.0
const BOB_RATE: float = 1.2
## The glint's frames (a dot, a small cross, a big cross) and how long each is held, then the rest
## between twinkles (seconds).
const GLINT_FRAME: float = 0.08
const GLINT_REST: float = 1.2
## The players' ramps (docs/STYLE.md: shadow, base, light; three a seat), the spark's gold, the outline, a shadow.
const PLAYER_RAMPS: PackedColorArray = [
	Color("1d3a6b"), Color("3b73c9"), Color("7fc0f0"),
	Color("7a2347"), Color("d9477a"), Color("f59ab8"),
	Color("1f4a3a"), Color("3f8f4f"), Color("8fd46a"),
	Color("4a2a6b"), Color("8a4fc4"), Color("c99af0"),
]
const GOLD: PackedColorArray = [Color("b8801f"), Color("f2c230"), Color("fff3a6")]
const OUTLINE: Color = Color("14121f")
## Bursting open: the lid's looks as it lifts (how far up, world pixels, and how much of its height
## shows as it tips back), STAGE_FRAMES frames each, then the frames it holds open while its burst
## flies before it goes; and its ring's half size.
const OPEN_LIFT: PackedFloat32Array = [2.0, 5.0, 8.0]
const OPEN_LID: PackedFloat32Array = [6.0, 4.0, 3.0]
const BURST_FRAMES: float = 24.0
const RING_HALF: Vector2 = Vector2(17.0, 5.0)
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.35)

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal (Feel
## draws this again whenever the mask changes).
var unseen: UnseenMaskScript = null
## By offer number: [where, its player, frames come in, going, forgotten, its tier, frames bursting
## open (-1: not opening), frames since it came, its outline's progress (`LootLooks.outline_progress`)].
var _items: Dictionary = {}
## By seat: the chest in reach (-1: none).
var _near: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _clock: float = 0.0
## Scratch: the items gone this frame (reused, no allocation a frame).
var _gone: Array[int] = []


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.reward_item_changed, _on_reward_item_changed)
		ViewLater.hear(events.reward_near_changed, _on_reward_near_changed)


## The chest each seat's body has in reach (-1: none): the one outlined (the owner, 2026-12-03).
func _on_reward_near_changed(player: int, offer: int, _at: Vector2) -> void:
	if player >= 0 and player < _near.size():
		_near[player] = offer


## Chest `offer`'s outline look now, 0 .. LootLooks.OUTLINE_STEPS (for tests).
func outline_of(offer: int) -> int:
	return LootLooksScript.outline_look(float((_items[offer] as Array)[8])) if _items.has(offer) else 0


## How many reward items it draws, going ones too (for tests).
func count() -> int:
	return _items.size()


## How many it draws that still lie there (for tests).
func lying() -> int:
	var found: int = 0
	for offer: int in _items:
		if not bool((_items[offer] as Array)[3]):
			found += 1
	return found


## How far item `offer` has come in, in frames (-1: not drawn; for tests).
func frames_of(offer: int) -> float:
	return float((_items[offer] as Array)[2]) if _items.has(offer) else -1.0


## Item `offer`'s tier as drawn (-1: not drawn; for tests).
func tier_of(offer: int) -> int:
	return int((_items[offer] as Array)[5]) if _items.has(offer) else -1


## How far item `offer` has burst open, in frames (-1: not opening, or not drawn; for tests).
func open_frames_of(offer: int) -> float:
	return float((_items[offer] as Array)[6]) if _items.has(offer) else -1.0


## Every chest still lying: its offer number into `offers`, where it lies into `places`, its tier into
## `tiers` and its player into `players` (sized up as needed; no allocation once large enough). The
## markers and the map read it.
func spots(offers: PackedInt32Array, places: PackedVector2Array, tiers: PackedInt32Array, players: PackedInt32Array) -> int:
	var found: int = 0
	offers.resize(maxi(offers.size(), _items.size()))
	places.resize(maxi(places.size(), _items.size()))
	tiers.resize(maxi(tiers.size(), _items.size()))
	players.resize(maxi(players.size(), _items.size()))
	for offer: int in _items:
		var row: Array = _items[offer]
		if bool(row[3]):
			continue
		offers[found] = offer
		places[found] = row[0]
		tiers[found] = row[5]
		players[found] = row[1]
		found += 1
	return found


func _on_reward_item_changed(player: int, offer: int, at: Vector2, lying: bool, tier: int) -> void:
	if offer < 0:
		# Forgotten (a restore says each again): those not said again by the next frame go, quietly.
		for kept: int in _items:
			(_items[kept] as Array)[4] = true
		return
	var at_tier: int = LootLooksScript.tier_of(tier)
	if lying:
		if _items.has(offer):
			var row: Array = _items[offer]
			row[0] = at
			row[1] = player
			row[3] = false
			row[4] = false
			row[5] = at_tier
			row[6] = -1.0
		else:
			_items[offer] = [at, player, 0.0, false, false, at_tier, -1.0, 0.0, 0.0]
	elif _items.has(offer):
		var row: Array = _items[offer]
		if not bool(row[3]):
			row[3] = true
			# Opened only when picked (`GONE_QUIETLY`: lost with its world or forgotten, it just goes)
			# and once whole (one taken while still coming in just goes back down).
			row[6] = 0.0 if tier != EventsScript.GONE_QUIETLY and float(row[2]) >= _whole_frames() else -1.0
	queue_redraw()


func _whole_frames() -> float:
	return STAGE_FRAMES * float(STAGES.size())


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	_clock += delta
	var frames: float = delta * 60.0
	_gone.clear()
	for offer: int in _items:
		var row: Array = _items[offer]
		row[7] = float(row[7]) + frames
		row[8] = LootLooksScript.outline_progress(float(row[8]), _near.has(offer) and not bool(row[3]), frames)
		if bool(row[4]):
			row[4] = false
			if not bool(row[3]):
				# Forgotten and not said again: it goes quietly (one already bursting open finishes).
				row[3] = true
				row[6] = -1.0
		if bool(row[3]):
			var opening: float = float(row[6])
			if opening >= 0.0 and opening < _open_frames() + BURST_FRAMES:
				# Bursting open: the lid lifts by its looks; as it is fully open its burst flies.
				var before: float = opening
				row[6] = opening + frames
				if before < _open_frames() and float(row[6]) >= _open_frames():
					burst.emit(int(row[5]), row[0] as Vector2)
				continue
			row[2] = float(row[2]) - frames
			if float(row[2]) < 0.0:
				_gone.append(offer)
		else:
			row[2] = minf(float(row[2]) + frames, _whole_frames())
	for offer: int in _gone:
		_items.erase(offer)
	queue_redraw()


func _open_frames() -> float:
	return STAGE_FRAMES * float(OPEN_LIFT.size())


func _draw() -> void:
	for offer: int in _items:
		_draw_item(offer, _items[offer])


func _draw_item(offer: int, row: Array) -> void:
	var at: Vector2 = (row[0] as Vector2).round()
	if unseen != null and unseen.hides(at):
		return
	var first: int = clampi(int(row[1]), 0, 3) * 3
	var tier: int = int(row[5])
	var share: float = STAGES[clampi(floori(float(row[2]) / STAGE_FRAMES), 0, STAGES.size() - 1)]
	var opening: float = float(row[6])
	var bob: float = roundf(sin((_clock * BOB_RATE + float(offer) * 0.37) * PI) * BOB) if opening < 0.0 else 0.0
	# Its pillar (standing while it lies, rising by stages as it comes in) and its ring on the floor.
	if not bool(row[3]):
		var seconds: float = float(row[7]) / 60.0
		LootLooksScript.draw_pillar(self, at, tier, _clock, LootLooksScript.pillar_share(LootLooksScript.FABLED, seconds), offer, LootLooksScript.CHEST_PILLAR_CELLS)
	if share >= 1.0:
		LootLooksScript.draw_ring(self, at + Vector2(0.0, 1.0), RING_HALF, tier, _clock)
	draw_rect(Rect2(at + Vector2(-13.0, 0.0), Vector2(27.0, 3.0)), SHADOW)
	# The chest, coming in from its bottom up by stages.
	var height: float = maxf(roundf(CHEST.y * share), 1.0)
	var bottom: Vector2 = at + Vector2(-CHEST.x * 0.5, -LIFT + bob)
	var box := Rect2(bottom - Vector2(0.0, height), Vector2(CHEST.x, height))
	var trim: PackedColorArray = GOLD if tier == LootLooksScript.COMMON else LootLooksScript.ramp(tier, _clock)
	if share < 1.0:
		draw_rect(box.grow(1.0), OUTLINE)
		draw_rect(box, PLAYER_RAMPS[first + 1])
		draw_rect(Rect2(box.position, Vector2(box.size.x, 1.0)), PLAYER_RAMPS[first + 2])
		return
	var stage: int = clampi(floori(opening / STAGE_FRAMES), 0, OPEN_LIFT.size() - 1) if opening >= 0.0 else -1
	var body := Rect2(box.position + Vector2(0.0, LID), Vector2(box.size.x, box.size.y - LID))
	var lid := Rect2(box.position, Vector2(box.size.x, LID))
	if stage >= 0:
		lid = Rect2(lid.position + Vector2(0.0, LID - OPEN_LID[stage] - OPEN_LIFT[stage]), Vector2(lid.size.x, OPEN_LID[stage]))
	LootLooksScript.draw_outline(self, Rect2(lid.position, Vector2(box.size.x, body.end.y - lid.position.y)).grow(1.0), tier, _clock, LootLooksScript.outline_look(float(row[8])))
	# The body: outlined, lit along its top, shaded along its bottom, two bands and corners in the trim.
	draw_rect(body.grow(1.0), OUTLINE)
	draw_rect(body, PLAYER_RAMPS[first + 1])
	draw_rect(Rect2(body.position, Vector2(body.size.x, 1.0)), PLAYER_RAMPS[first + 2])
	draw_rect(Rect2(body.position + Vector2(0.0, body.size.y - 2.0), Vector2(body.size.x, 2.0)), PLAYER_RAMPS[first])
	for band in 2:
		var band_x: float = 5.0 if band == 0 else body.size.x - 7.0
		draw_rect(Rect2(body.position + Vector2(band_x, 0.0), Vector2(2.0, body.size.y)), trim[1])
		draw_rect(Rect2(body.position + Vector2(band_x, 0.0), Vector2(1.0, body.size.y)), trim[2])
	if stage >= 0:
		# Open: its inside dark, light spilling up out of it in its tier's colour.
		draw_rect(Rect2(Vector2(body.position.x + 1.0, lid.end.y), Vector2(body.size.x - 2.0, body.position.y - lid.end.y + 2.0)), OUTLINE)
		var spill: float = float(stage + 1) * 4.0
		draw_rect(Rect2(Vector2(at.x - 8.0, body.position.y - spill), Vector2(16.0, spill + 1.0)), Color(trim[2], LootLooksScript.PILLAR_CORE_ALPHA))
		draw_rect(Rect2(Vector2(at.x - 3.0, body.position.y - spill - 4.0), Vector2(6.0, spill + 5.0)), Color(trim[2], LootLooksScript.PILLAR_CORE_ALPHA))
	# The lid: outlined, its top corners cut by a pixel, lit along its top, its trim's edge and clasp.
	draw_rect(Rect2(lid.position + Vector2(0.0, -1.0), Vector2(lid.size.x, lid.size.y + 2.0)), OUTLINE)
	draw_rect(Rect2(lid.position + Vector2(-1.0, 0.0), Vector2(lid.size.x + 2.0, lid.size.y)), OUTLINE)
	draw_rect(lid, PLAYER_RAMPS[first + 1])
	draw_rect(Rect2(lid.position, Vector2(lid.size.x, 2.0)), PLAYER_RAMPS[first + 2])
	draw_rect(Rect2(lid.position + Vector2(0.0, lid.size.y - 1.0), Vector2(lid.size.x, 1.0)), trim[1])
	for band in 2:
		var band_x: float = 5.0 if band == 0 else lid.size.x - 7.0
		draw_rect(Rect2(lid.position + Vector2(band_x, 0.0), Vector2(2.0, lid.size.y)), trim[1])
	if stage < 0:
		var clasp := Rect2(Vector2(at.x - 2.0, body.position.y - 2.0), Vector2(4.0, 5.0))
		draw_rect(clasp.grow(1.0), OUTLINE)
		draw_rect(clasp, trim[1])
		draw_rect(Rect2(clasp.position, Vector2(clasp.size.x, 1.0)), trim[2])
	else:
		# Its burst flies once the lid is fully up.
		LootLooksScript.draw_burst(self, Vector2(at.x, body.position.y), tier, _clock, (opening - _open_frames()) / 60.0)
		return
	# The glint over the lid: a dot, a small cross, a big cross, then a rest.
	var period: float = GLINT_FRAME * 3.0 + GLINT_REST
	var phase: float = fmod(_clock + float(offer) * 0.41, period)
	if phase < GLINT_FRAME * 3.0:
		var frame: int = floori(phase / GLINT_FRAME)
		var spot: Vector2 = lid.position + Vector2(lid.size.x - 5.0, -2.0)
		draw_rect(Rect2(spot, Vector2.ONE), trim[2])
		for arm in frame:
			var reach: float = float(arm + 1)
			draw_rect(Rect2(spot + Vector2(-reach, 0.0), Vector2.ONE), trim[1])
			draw_rect(Rect2(spot + Vector2(reach, 0.0), Vector2.ONE), trim[1])
			draw_rect(Rect2(spot + Vector2(0.0, -reach), Vector2.ONE), trim[1])
			draw_rect(Rect2(spot + Vector2(0.0, reach), Vector2.ONE), trim[1])
