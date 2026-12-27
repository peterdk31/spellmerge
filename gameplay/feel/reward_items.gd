extends Node2D
## The players' reward chests on the floor (the owner's ask of 2026-11-19: a present player's reward
## lies in the cleared room's middle, and that player opens its pick with A at it; the owner,
## 2026-12-23: "The reward chests are very bad looking"). Each one the Rewards area says lies somewhere
## (`reward_item_changed`) is drawn there, under the bodies, from one sheet (`chest_art.gd`,
## tools/chest_art.py) as it moves (`chest_motion.gd`).
##
## **What it says by its look:**
## - whose it is: its straps and its lock's jewel in its player's colour (their wizard's own ramp), its
##   seat's pips (one to four, as the HUD's) under the jewel, and a soft pool of that colour round it;
## - what it holds: its kind (`ChestArt.KIND_OF`, by its reward table): the shape of its lid, what it
##   is made of, its crest, and the light within it;
## - how rare its best is (`LootLooks`' tier, `RewardOffer.tier`): the fittings on its corners, a
##   richer shape a tier, and the shaft of light over it.
##
## **Its life:** it falls in and lands in a puff of dust; it rattles now and then, light showing under
## its lid; the lid lifts a crack as its owner comes near, and further in reach, where it is outlined;
## it crouches and flings open for its reward menu (`reward_menu_shown`), its offers rising out of it
## in its light, and shuts again if nothing is picked; picked, it bursts (`burst`: Feel plays the
## tier's sound, flash and shake) and what was picked flies to its owner; then its light goes out, and
## it stands open and empty a moment before it sinks away. One gone without being picked (the tier
## `GONE_QUIETLY`: lost with its world, or dropped by a restore) and a forgetting (offer -1) not said
## again fade away, with no burst. Every change eases from what is drawn (docs/STYLE.md, "Smooth").
##
## It draws in three passes (what lies under the chests, the chests, their light), so chests side by
## side never lie under each other's glow, and each pass reads one texture. A lamp hangs in each (`BodyLamp`), so its light falls on it and the floor.
##
## A child of Feel, in world space. View only, on real time: never state, nothing in the game reads
## it. It allocates only as chests come and go.

const EventsScript := preload("res://core/events/events.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const UnseenMaskScript := preload("res://gameplay/feel/unseen_mask.gd")
const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const PlaceItemsScript := preload("res://gameplay/feel/place_items.gd")
const LootLooksScript := preload("res://gameplay/feel/loot_looks.gd")
const ChestArt := preload("res://gameplay/feel/chest_art.gd")
const Chest := preload("res://gameplay/feel/chest_motion.gd")
const GLOW: Texture2D = preload("res://gameplay/feel/wind_glow.tres")

## A chest of `tier` burst open at `at` (world pixels): its sound, flash and shake are Feel's
## (`loot_landings.gd`).
signal burst(tier: int, at: Vector2)

## Under the bodies, as the items on the ground.
const Z: int = 0
## How near its owner is noticed (world pixels), and how far they must go to be forgotten again.
const NOTICES: float = 60.0
const FORGETS: float = 68.0
## The players' ramps, by number.
const PLAYER_MATERIALS: Array[StringName] = [&"player_1", &"player_2", &"player_3", &"player_4"]
## The glow's upper half (a shaft standing on its foot), in its own pixels.
const GLOW_WHOLE: Rect2 = Rect2(0.0, 0.0, 32.0, 32.0)
const GLOW_TOP: Rect2 = Rect2(0.0, 0.0, 32.0, 16.0)
## The pool of its player's colour round its foot, its shadow, and its shaft of light (world pixels; the
## shaft's height is its tier's, `LootLooks.PILLAR_CELLS`).
const POOL: Vector2 = Vector2(46.0, 18.0)
const POOL_ALPHA: float = 0.5
const SHADOW: Color = Color(0.05, 0.04, 0.08, 0.6)
const SHADOW_SIZE: Vector2 = Vector2(38.0, 10.0)
const SHAFT_WIDE: float = 15.0
const SHAFT_ALPHA: float = 0.34
const SHAFT_CORE: float = 0.42
const SHAFT_REACH: float = 1.3
## Where its mouth is over its foot, and the light in it and up out of it (world pixels).
const MOUTH: float = 14.0
const MOUTH_SIZE: Vector2 = Vector2(27.0, 11.0)
const RAYS: Vector2 = Vector2(44.0, 60.0)
## The light it sheds on itself and the floor round it, so it stands out of a dark room (`BodyLamp`):
## from how high over its foot, how far, how bright shut and how much more open, and how pale; lit only
## while a wizard is this near (world pixels), so chests left behind hold no lamp.
const LAMP_UP: float = 10.0
const LAMP_REACH: float = 50.0
const LAMP_STRENGTH: float = 0.95
const LAMP_SHUT: float = 0.62
const LAMP_PALE: float = 0.55
const LAMP_NEAR: float = 640.0
## Its offers over it: how big an icon is drawn, where the first row's middle is, a row's and a
## column's step.
const ICON: Vector2 = Vector2(16.0, 16.0)
const OFFERS_UP: float = 38.0
const OFFERS_STEP: Vector2 = Vector2(17.0, 17.0)
## What was picked goes this far over its owner's feet, rising on its way there by this much.
const TAKEN_UP: float = 18.0
const TAKEN_ARC: float = 16.0
## The dust of its landing: how many puffs, how far they roll and how big they get.
const PUFFS: int = 8
## How far it sinks as it goes, spent (world pixels).
const SINKS: float = 3.0
const PUFF_REACH: float = 20.0
const PUFF_SIZE: float = 17.0
## The sparks of its burst: how many, and a tier's more; how fast they fly and fall.
const SPARKS: int = 12
const SPARKS_A_TIER: int = 3
const SPARK_SPEED: float = 95.0
const SPARK_FALL: float = 190.0
## The motes up the shaft of a rich one, how high they rise and how fast (a rise a second).
const MOTES_RISE: float = 46.0
const MOTES_RATE: float = 0.4
## How long the fabled light takes from one hue to the next.
const FABLED_HUE_SECONDS: float = 0.5

## Where nothing is drawn because nobody has seen it yet (Feel's `UnseenDark.mask`; null: drawn
## everywhere): what lies there is left out, and drawn as it stands from the room's reveal
## (near a view each is drawn again every frame).
var unseen: UnseenMaskScript = null
## Feel's view boxes, for its passes: what is far from every view is not drawn again.
var view_boxes: ViewBoxesScript:
	get:
		return _passes[0].view_boxes
	set(value):
		_passes[0].view_boxes = value
		_passes[1].view_boxes = value
		_passes[2].view_boxes = value
## Its three passes, an item of its own for each chest in each, the first under the next.
var _passes: Array[PlaceItemsScript] = [
	PlaceItemsScript.new(&"Under", _on_draw_under),
	PlaceItemsScript.new(&"Chests", _on_draw_chest),
	PlaceItemsScript.new(&"Lights", _on_draw_light),
]
## By offer number.
var _chests: Dictionary[int, Chest] = {}
## By offer number: whose it is and its choices' icons (`rewards_waiting_changed`), for its menu.
var _icons: Dictionary[int, Array] = {}
var _icons_player: Dictionary[int, int] = {}
## Each chest's lamp, by offer number.
var _lamps: Dictionary[int, BodyLamp] = {}
## By seat: the chest in reach (-1: none), where its wizard stands (INF: none) and its ramp.
var _reach: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var _stands: PackedVector2Array = PackedVector2Array([Vector2.INF, Vector2.INF, Vector2.INF, Vector2.INF])
var _ramps: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
var _clock: float = 0.0
## Each kind's light and each player's (shadow, base, light), read once.
var _lights: Array[PackedColorArray] = []
var _players: Array[PackedColorArray] = []
var _dust: PackedColorArray = Palette.shades_of(&"bone")
## Scratch: the chests gone this frame (reused, no allocation a frame).
var _gone: Array[int] = []


func _init() -> void:
	for drawn: PlaceItemsScript in _passes:
		add_child(drawn)
	for material: StringName in ChestArt.LIGHTS:
		_lights.append(Palette.shades_of(material))
	for material: StringName in PLAYER_MATERIALS:
		_players.append(Palette.shades_of(material))


func _ready() -> void:
	z_index = Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func bind(events: EventsScript) -> void:
	if events != null:
		ViewLater.hear(events.reward_item_changed, _on_reward_item_changed)
		ViewLater.hear(events.reward_near_changed, _on_reward_near_changed)
		ViewLater.hear(events.reward_menu_shown, _on_reward_menu_shown)
		ViewLater.hear(events.rewards_waiting_changed, _on_rewards_waiting_changed)
		ViewLater.hear(events.reward_taken, _on_reward_taken)


## Where each seat's wizard stands and which ramp is theirs, from the table's view (Feel's, once a
## frame); read only while a chest is drawn.
func see(actor_table: ActorsScript) -> void:
	if _chests.is_empty() or actor_table == null:
		return
	var table: ActorsView = actor_table.view
	for seat in ActorsScript.SEATS:
		var home: int = table.home_of_seat(seat)
		if home != ActorsScript.NONE:
			_ramps[seat] = clampi(table.ramp_of(home), 0, ActorsScript.SEATS - 1)
		var body := table.node_of(table.shown_of_seat(seat)) as Node2D
		_stands[seat] = table.place_of(body) if body != null else Vector2.INF


# --- Told ---------------------------------------------------------------------------------------------


func _on_reward_item_changed(player: int, offer: int, at: Vector2, lying: bool, tier: int, table: StringName) -> void:
	if offer < 0 or player < 0:
		# Forgotten (a restore says each again): those not said again by the next frame go, quietly.
		for number: int in _chests:
			if offer < 0 or number == offer:
				_chests[number].forgotten = _chests[number].picked_for < 0.0
		return
	var chest: Chest = _chests.get(offer, null)
	if lying:
		if chest == null:
			chest = Chest.new(offer)
			_chests[offer] = chest
			_hang_lamp(offer)
		chest.lie()
		chest.at = at
		chest.player = clampi(player, 0, ActorsScript.SEATS - 1)
		chest.tier = LootLooksScript.tier_of(tier)
		chest.kind = ChestArt.kind_of(table)
		_give_icons(offer)
	elif chest != null and chest.lying:
		if tier == EventsScript.GONE_QUIETLY:
			chest.lying = false
		else:
			chest.pick()
	_redraw()


## The chest each seat's body has in reach (-1: none): the one outlined (the owner, 2026-12-03).
func _on_reward_near_changed(player: int, offer: int, _at: Vector2) -> void:
	if player >= 0 and player < _reach.size():
		_reach[player] = offer


func _on_reward_menu_shown(_player: int, offer: int, open: bool) -> void:
	if _chests.has(offer):
		_chests[offer].menu = open


func _on_rewards_waiting_changed(player: int, offers: Array[Dictionary]) -> void:
	for number: int in _icons_player.keys():
		if _icons_player[number] == player:
			_icons_player.erase(number)
			_icons.erase(number)
	for offer: Dictionary in offers:
		var number: int = int(offer.get("offer", -1))
		var icons: Array[Texture2D] = []
		for choice: Dictionary in offer.get("choices", []):
			icons.append(choice.get("icon", null) as Texture2D)
		_icons[number] = icons
		_icons_player[number] = player
		_give_icons(number)


func _give_icons(number: int) -> void:
	if _chests.has(number) and _icons.has(number):
		_chests[number].icons_told.assign(_icons[number])


func _on_reward_taken(_player: int, offer: int, choice: int, reward: Dictionary) -> void:
	var chest: Chest = _chests.get(offer, null)
	if chest == null or chest.picked_for < 0.0:
		return
	var icon := reward.get("icon", null) as Texture2D
	if choice < 0 or choice >= chest.icons.size():
		# Its offers were never drawn (its menu was not seen open): what was picked comes out alone.
		chest.icons.assign([icon])
		chest.icons_told.assign(chest.icons)
		choice = 0
	chest.choice = choice


# --- A frame ------------------------------------------------------------------------------------------


func _process(delta: float) -> void:
	if _chests.is_empty():
		return
	_clock += delta
	_gone.clear()
	for number: int in _chests:
		var chest: Chest = _chests[number]
		if chest.forgotten:
			chest.forgotten = false
			chest.lying = false
		var far: float = _stands[chest.player].distance_to(chest.at) if _stands[chest.player].is_finite() else INF
		chest.near = far <= (FORGETS if chest.near else NOTICES)
		chest.in_reach = _reach[chest.player] == number
		chest.outline = LootLooksScript.outline_progress(chest.outline, chest.in_reach and chest.lying, delta * 60.0)
		if chest.step(delta):
			burst.emit(chest.tier, chest.at)
		_shine(_lamps[number], chest)
		if chest.gone():
			_gone.append(number)
	for number: int in _gone:
		_chests.erase(number)
		_lamps[number].queue_free()
		_lamps.erase(number)
	_redraw()


func _hang_lamp(number: int) -> void:
	var lamp := BodyLamp.new()
	lamp.reach = LAMP_REACH
	lamp.strength = LAMP_STRENGTH
	lamp.flicker = 0.0
	lamp.ground = Vector2(0.0, LAMP_UP)
	lamp.level = 0.0
	add_child(lamp)
	_lamps[number] = lamp


## `chest`'s lamp as the chest stands now: dark while it falls, lit as it lies, full as it is open, out
## as it is spent.
func _shine(lamp: BodyLamp, chest: Chest) -> void:
	lamp.position = chest.at - Vector2(0.0, LAMP_UP)
	lamp.tint = _lights[chest.kind][2].lerp(Color.WHITE, LAMP_PALE)
	lamp.level = chest.alpha() * maxf(LAMP_SHUT * chest.shaft, chest.light)
	var seen: bool = false
	for stands: Vector2 in _stands:
		seen = seen or stands.is_finite() and stands.distance_to(chest.at) <= LAMP_NEAR
	lamp.visible = seen and _shown(chest)


# --- Drawing ------------------------------------------------------------------------------------------


func _redraw() -> void:
	for drawn: PlaceItemsScript in _passes:
		drawn.begin()
		for number: int in _chests:
			# What was picked flies to its owner, wherever they have gone.
			drawn.say(number, _chests[number].at, _chests[number].picked_for >= 0.0)
		drawn.end()


func _on_draw_under(number: int, on: Node2D) -> void:
	if _chests.has(number) and _shown(_chests[number]):
		_draw_under(on, _chests[number], number)


func _on_draw_chest(number: int, on: Node2D) -> void:
	if _chests.has(number) and _shown(_chests[number]):
		_draw_chest(on, _chests[number])


func _on_draw_light(number: int, on: Node2D) -> void:
	if _chests.has(number) and _shown(_chests[number]):
		_draw_light(on, _chests[number], number)


func _shown(chest: Chest) -> bool:
	return unseen == null or not unseen.hides(chest.at.round())


## A soft light `size` big round `middle`.
func _glow(on: Node2D, middle: Vector2, size: Vector2, colour: Color) -> void:
	on.draw_texture_rect_region(GLOW, Rect2(middle - size * 0.5, size), GLOW_WHOLE, colour)


## A soft light standing on `foot`, `size` big.
func _shaft(on: Node2D, foot: Vector2, size: Vector2, colour: Color) -> void:
	on.draw_texture_rect_region(GLOW, Rect2(foot - Vector2(size.x * 0.5, size.y), size), GLOW_TOP, colour)


## What lies under the chests: the pool of its player's colour, its shaft of light with its motes, its
## shadow and the dust of its landing.
func _draw_under(on: Node2D, chest: Chest, number: int) -> void:
	var at: Vector2 = chest.at
	var alpha: float = chest.alpha()
	var player: PackedColorArray = _players[_ramps[chest.player]]
	var breath: float = 0.85 + 0.15 * sin(_clock * 1.7 + float(number))
	_glow(on, at, POOL, Color(player[1], POOL_ALPHA * alpha * breath * chest.shaft))
	if chest.shaft > 0.0:
		var light: Color = _light_of(chest)
		var cells: float = lerpf(LootLooksScript.PILLAR_CELLS[chest.tier_from], LootLooksScript.PILLAR_CELLS[chest.tier_drawn], chest.tier_turn)
		var tall: float = maxf(cells, LootLooksScript.CHEST_PILLAR_CELLS) * LootLooksScript.CELL * SHAFT_REACH * ease(chest.shaft, 0.4)
		_shaft(on, at, Vector2(SHAFT_WIDE, tall), Color(light, SHAFT_ALPHA * chest.shaft * alpha))
		_shaft(on, at, Vector2(SHAFT_WIDE * 0.3, tall * 0.8), Color(light, SHAFT_CORE * chest.shaft * alpha))
		var motes: int = LootLooksScript.PILLAR_MOTES[chest.tier_drawn]
		var motes_from: int = LootLooksScript.PILLAR_MOTES[chest.tier_from] if chest.tier_turn < 1.0 else motes
		for mote in maxi(motes, motes_from):
			var there: float = 1.0 if mote < mini(motes, motes_from) else (chest.tier_turn if mote < motes else 1.0 - chest.tier_turn)
			var rise: float = fposmod(_clock * MOTES_RATE + float(mote) * 0.381 + float(number) * 0.17, 1.0)
			var side: float = sin(_clock * 1.6 + float(mote) * 2.4) * 6.0
			on.draw_rect(Rect2(at + Vector2(side, -20.0 - rise * MOTES_RISE), Vector2.ONE), Color(light, sin(rise * PI) * chest.shaft * alpha * there))
	# Its shadow gathers under it as it falls.
	var over: float = chest.lift() / Chest.DROP
	_glow(on, at, SHADOW_SIZE * (1.0 - 0.5 * over), Color(SHADOW, SHADOW.a * alpha * (1.0 - 0.6 * over)))
	var since: float = (chest.age - Chest.FALL_SECONDS) / Chest.DUST_SECONDS
	if since >= 0.0 and since < 1.0:
		var rolled: float = 1.0 - (1.0 - since) * (1.0 - since)
		for puff in PUFFS:
			# Pressed out from under it to both sides, low along the floor.
			var way := Vector2((1.0 if puff % 2 == 0 else -1.0) * (0.45 + 0.55 * _odd(puff + 7, number)), 0.5 * _odd(puff + 19, number) - 0.2)
			var size: float = PUFF_SIZE * (0.5 + 0.5 * rolled) * (0.8 + 0.4 * _odd(puff, number))
			_glow(on, at + way * (11.0 + PUFF_REACH * rolled) - Vector2(0.0, 3.0 * rolled), Vector2(size, size * 0.8), Color(_dust[0], 0.75 * (1.0 - since)))


## The chest itself: its outline while in reach, its box and lid, its tier's fittings, its pips.
func _draw_chest(on: Node2D, chest: Chest) -> void:
	var alpha := Color(1.0, 1.0, 1.0, chest.alpha())
	var column: int = ChestArt.column_of(chest.lid)
	on.draw_set_transform(chest.at.round() + Vector2(0.0, SINKS * chest.sunk - chest.lift()), 0.0, Vector2(1.0 + chest.squash * 0.7, 1.0 - chest.squash))
	var box := Rect2(-ChestArt.FOOT, ChestArt.SIZE)
	var look: int = LootLooksScript.outline_look(chest.outline)
	if look > 0:
		var width: float = lerpf(LootLooksScript.OUTLINE_PX[chest.tier_from], LootLooksScript.OUTLINE_PX[chest.tier_drawn], chest.tier_turn)
		var line: Color = _line_of(chest.tier_from).lerp(_line_of(chest.tier_drawn), chest.tier_turn)
		line.a = alpha.a
		var shape: Rect2 = ChestArt.silhouette(chest.kind, column)
		for way in LootLooksScript.OUTLINE_WAYS_BY_LOOK[look]:
			on.draw_texture_rect_region(ChestArt.SHEET, Rect2(box.position + LootLooksScript.OUTLINE_WAYS[way] * width, box.size), shape, line)
	on.draw_texture_rect_region(ChestArt.SHEET, box, ChestArt.chest(chest.kind, _ramps[chest.player], column), alpha)
	# A reroll's other fittings come over the ones before.
	var fitted: bool = ChestArt.wears_fittings(chest.kind)
	if fitted and chest.tier_from > LootLooksScript.COMMON and chest.tier_turn < 1.0:
		on.draw_texture_rect_region(ChestArt.SHEET, box, ChestArt.fittings(chest.tier_from), Color(1.0, 1.0, 1.0, alpha.a * (1.0 - chest.tier_turn)))
	if fitted and chest.tier_drawn > LootLooksScript.COMMON:
		on.draw_texture_rect_region(ChestArt.SHEET, box, ChestArt.fittings(chest.tier_drawn), Color(1.0, 1.0, 1.0, alpha.a * chest.tier_turn))
	on.draw_texture_rect_region(ChestArt.SHEET, box, ChestArt.pips(chest.player), alpha)
	on.draw_set_transform(Vector2.ZERO)


## Its light: in its mouth and up out of it as far as its lid is open, the sparks of its burst, and its
## offers over it.
func _draw_light(on: Node2D, chest: Chest, number: int) -> void:
	var tones: PackedColorArray = _lights[chest.kind]
	var alpha: float = chest.alpha()
	var open: float = clampf(chest.lid, 0.0, 1.0)
	var mouth: Vector2 = chest.at + Vector2(0.0, -MOUTH - chest.lift())
	# A rattle lets a little out too.
	var lit: float = maxf(chest.light, minf(open * 4.0, 0.35) * chest.shaft) * alpha
	if lit > 0.0 and open > 0.0:
		var seam: float = minf(open * 6.0, 1.0)
		_glow(on, mouth - Vector2(0.0, 2.0 * open), Vector2(MOUTH_SIZE.x, 4.0 + (MOUTH_SIZE.y - 4.0) * open), Color(tones[2], lit * seam))
		_glow(on, mouth - Vector2(0.0, 7.0 * open), Vector2(MOUTH_SIZE.x + 6.0, 22.0 * open), Color(tones[2], 0.75 * lit * open))
		_glow(on, mouth - Vector2(0.0, 3.0 * open), Vector2(MOUTH_SIZE.x * 0.6, 3.0 + 5.0 * open), Color(Palette.WHITE_HOT, 0.8 * lit * seam * open))
		_shaft(on, mouth + Vector2(0.0, 3.0), Vector2(RAYS.x, RAYS.y * open), Color(tones[2], 0.65 * lit * open))
	var since: float = chest.picked_for - Chest.BURST_AT
	if since >= 0.0 and since < Chest.BURST_SECONDS:
		_draw_burst(on, chest, number, mouth, tones, since)
	_draw_offers(on, chest, mouth)


func _draw_burst(on: Node2D, chest: Chest, number: int, mouth: Vector2, tones: PackedColorArray, since: float) -> void:
	var share: float = since / Chest.BURST_SECONDS
	var left: float = (1.0 - share) * (1.0 - share)
	_glow(on, mouth, Vector2(80.0, 60.0) * (0.5 + 0.5 * sqrt(share)), Color(tones[2], 0.7 * left))
	var light: Color = _light_of(chest)
	for spark in SPARKS + SPARKS_A_TIER * chest.tier:
		var way: Vector2 = Vector2.from_angle(-PI * (0.12 + 0.76 * _odd(spark, number)))
		var speed: float = SPARK_SPEED * (0.55 + 0.6 * _odd(spark + 31, number))
		var place: Vector2 = mouth + way * speed * since + Vector2(0.0, SPARK_FALL * since * since * 0.5)
		var size: float = 2.0 * (1.0 - share) + 0.5
		on.draw_rect(Rect2(place - Vector2.ONE * size * 0.5, Vector2.ONE * size), Color(light if spark % 2 == 0 else tones[2], minf(3.0 * (1.0 - share), 1.0)))


## Its offers, risen out of its mouth in rows of two, the odd one on top; the one picked grows bright,
## then flies to its owner.
func _draw_offers(on: Node2D, chest: Chest, mouth: Vector2) -> void:
	var count: int = chest.icons.size()
	for at in count:
		var icon: Texture2D = chest.icons[at]
		if icon == null:
			continue
		var share: float = smoothstep(0.0, 1.0, chest.offered)
		var place: Vector2 = chest.at + _offer_place(at, count) + Vector2(0.0, sin(_clock * 2.2 + float(at) * 1.3) * 1.5)
		var size: float = 0.4 + 0.6 * share
		if at == chest.choice:
			share = chest.prize()
			size = 0.4 + 0.6 * share + 0.25 * sin(clampf(chest.prize_age() / Chest.PRIZE_LEAVES, 0.0, 1.0) * PI)
			var way: float = clampf((chest.prize_age() - Chest.PRIZE_LEAVES) / (Chest.PRIZE_THERE - Chest.PRIZE_LEAVES), 0.0, 1.0)
			if way >= 1.0:
				continue
			place = mouth.lerp(place, share)
			var owner_at: Vector2 = _stands[chest.player]
			if owner_at.is_finite():
				place = place.lerp(owner_at - Vector2(0.0, TAKEN_UP), way * way) - Vector2(0.0, sin(way * PI) * TAKEN_ARC)
			size *= 1.0 - 0.6 * way * way
			share *= (1.0 - way * way * way) * chest.prize_seen()
			_glow(on, place, ICON * 2.2 * size, Color(_lights[chest.kind][2], 0.7 * share))
		else:
			place = mouth.lerp(place, share)
		if share > 0.0:
			on.draw_texture_rect(icon, Rect2(place - ICON * size * 0.5, ICON * size), false, Color(1.0, 1.0, 1.0, share))


## Where offer `at` of `count` hovers from its chest's foot.
static func _offer_place(at: int, count: int) -> Vector2:
	@warning_ignore("integer_division")
	var row: int = at / 2
	var alone: bool = at == count - 1 and count % 2 == 1
	return Vector2(0.0 if alone else (float(at % 2) - 0.5) * OFFERS_STEP.x, -OFFERS_UP - float(row) * OFFERS_STEP.y)


## A share (0 to 1) of its own for thing `at` of chest `number`: the view's scatter, never the game's chance.
static func _odd(at: int, number: int) -> float:
	return fposmod(sin(float(at) * 12.9898 + float(number) * 4.1414) * 43758.547, 1.0)


## `chest`'s tier's light now, one tier's running over into another's as a reroll changes it.
func _light_of(chest: Chest) -> Color:
	return tier_light(chest.tier_from, _clock).lerp(tier_light(chest.tier_drawn, _clock), chest.tier_turn)


## Its outline's colour for `tier`.
func _line_of(tier: int) -> Color:
	return LootLooksScript.OUTLINE_COMMON if tier == LootLooksScript.COMMON else tier_light(tier, _clock)


## `tier`'s light at `clock`: its ramp's, the fabled's running smoothly round the spell hues.
static func tier_light(tier: int, clock: float) -> Color:
	if tier < LootLooksScript.FABLED:
		return LootLooksScript.RAMPS[tier * 3 + 2]
	var turn: float = fposmod(clock / FABLED_HUE_SECONDS, float(LootLooksScript.HUES))
	var hue: int = floori(turn)
	return LootLooksScript.FABLED_HUES[hue * 3 + 2].lerp(LootLooksScript.FABLED_HUES[((hue + 1) % LootLooksScript.HUES) * 3 + 2], turn - float(hue))



# --- Read ---------------------------------------------------------------------------------------------


## Every chest still lying: its offer number into `offers`, where it lies into `places`, its tier into
## `tiers` and its player into `players` (sized up as needed; no allocation once large enough). The
## markers and the map read it.
func spots(offers: PackedInt32Array, places: PackedVector2Array, tiers: PackedInt32Array, players: PackedInt32Array) -> int:
	var found: int = 0
	offers.resize(maxi(offers.size(), _chests.size()))
	places.resize(maxi(places.size(), _chests.size()))
	tiers.resize(maxi(tiers.size(), _chests.size()))
	players.resize(maxi(players.size(), _chests.size()))
	for number: int in _chests:
		var chest: Chest = _chests[number]
		if not chest.lying:
			continue
		offers[found] = number
		places[found] = chest.at
		tiers[found] = chest.tier
		players[found] = chest.player
		found += 1
	return found


## How many chests it draws, going ones too, how many of them lie there, and chest `offer` as it moves (null: not drawn), for tests.
func count() -> int:
	return _chests.size()


func lying() -> int:
	var found: int = 0
	for number: int in _chests:
		if _chests[number].lying:
			found += 1
	return found


func chest_of(offer: int) -> Chest:
	return _chests.get(offer, null)
