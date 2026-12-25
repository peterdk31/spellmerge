extends Node2D
## The tops of props cut off by a blade that cuts (`Events.prop_lopped`, `PropState.stump`: a garden hedge the Shears
## snips). Each top is one heavy piece of what stood there, a long one in blocks: thrown up and over along the cut, turning
## slowly, it drops to the floor, bounces once and goes to pieces, so it never hides a warning, and sheds its leaves as it goes (the
## cue `SHEDS`; `LANDS` as it comes down and as it falls apart).
##
## The way it flies is the cut's (`Events.prop_cut`), told just before it; with none it only jumps.
##
## View only: nothing in the game reads it; its dice are its own and it runs on Feel's clock. A pool of MOST blocks (one
## more takes the place of the oldest); nothing allocates after it is made.

const SHEDS: StringName = &"hedge_sheds"
const LANDS: StringName = &"hedge_lands"
const MOST: int = 40
## The widest and tallest block (px of the world): a long hedge comes off in several, each on its own way.
const BLOCK: float = 44.0
## How fast it flies along the cut and up (px/s), how hard it falls (px/s²), its turn (radians a second at most).
const ALONG: float = 74.0
const UP: float = 178.0
const GRAVITY: float = 520.0
const SPIN: float = 3.4
const BOUNCE_KEEP: float = 0.3
const LIE: float = 0.12
const FADE: float = 0.3
## Seconds between two sheddings of a block in the air.
const SHED_EVERY: float = 0.07
const FLY_Z: int = 1
const LIE_Z: int = RoomBase.FLOOR_Z + 2
const DICE_SEED: int = 0x10BB

## One block: its sprite, its place on the floor and how fast that goes, its height and rise, its turn, how often it
## bounced, how long it has lain (below 0: in the air) and to its next shedding.
class Block extends RefCounted:
	var sprite: Sprite2D = null
	var ground: Vector2 = Vector2.ZERO
	var along: Vector2 = Vector2.ZERO
	var height: float = 0.0
	var rise: float = 0.0
	var spin: float = 0.0
	var bounced: bool = false
	var lying: float = 0.0
	var sheds: float = 0.0
	var size: float = 0.0
	var on: bool = false


var _blocks: Array[Block] = []
var _next: int = 0
## The way of the last cut of each prop whose top is not off yet.
var _ways: Dictionary[int, Vector2] = {}
var _rng := FeelDice.made(DICE_SEED)
## (cue: StringName, at: Vector2, way: Vector2, size: float) -> void: plays a cue (Feel's).
var play: Callable = Callable()


func _ready() -> void:
	for i in MOST:
		var block := Block.new()
		block.sprite = Sprite2D.new()
		block.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		block.sprite.region_enabled = true
		block.sprite.visible = false
		add_child(block.sprite)
		_blocks.append(block)


func on_cut(_by: int, actor: int, direction: Vector2) -> void:
	_ways[actor] = direction


func on_lopped(actor: int, picture: Texture2D, region: Rect2, at: Vector2, feet: float) -> void:
	var way: Vector2 = _ways.get(actor, Vector2.ZERO)
	_ways.erase(actor)
	var detail: float = float(ArtDetail.of(picture))
	var across: int = maxi(roundi(region.size.x / detail / BLOCK), 1)
	var down: int = maxi(roundi(region.size.y / detail / BLOCK), 1)
	var size: Vector2 = (region.size / Vector2(across, down)).floor()
	for x in across:
		for y in down:
			var part := Rect2(region.position + Vector2(x, y) * size, size)
			var middle: Vector2 = at + (part.get_center() - region.get_center()) / detail
			# A hedge that runs down the screen: each block stands over its own stretch of it.
			_throw(picture, part, middle, feet - (float(down - 1 - y) * size.y) / detail, way, detail)


func _throw(picture: Texture2D, part: Rect2, middle: Vector2, floor_y: float, way: Vector2, detail: float) -> void:
	var block: Block = _blocks[_next]
	_next = (_next + 1) % MOST
	block.on = true
	block.ground = Vector2(middle.x, floor_y)
	block.height = maxf(floor_y - middle.y, 0.0)
	block.along = way * ALONG * _rng.randf_range(0.6, 1.15) + Vector2(_rng.randf_range(-18.0, 18.0), 0.0)
	block.rise = UP * _rng.randf_range(0.75, 1.1)
	block.spin = (signf(block.along.x) if block.along.x != 0.0 else 1.0) * _rng.randf_range(0.45, 1.0) * SPIN
	block.bounced = false
	block.lying = -1.0
	block.sheds = 0.0
	block.size = part.size.x / detail
	var sprite: Sprite2D = block.sprite
	sprite.texture = picture
	sprite.region_rect = part
	sprite.scale = Vector2.ONE / detail
	sprite.rotation = 0.0
	sprite.modulate = Color.WHITE
	sprite.z_index = FLY_Z
	sprite.visible = true
	sprite.global_position = middle


func step(delta: float) -> void:
	for block: Block in _blocks:
		if block.on:
			_move(block, delta)


func _move(block: Block, delta: float) -> void:
	var sprite: Sprite2D = block.sprite
	if block.lying >= 0.0:
		block.lying += delta
		sprite.modulate.a = 1.0 - smoothstep(LIE, LIE + FADE, block.lying)
		if block.lying >= LIE + FADE:
			block.on = false
			sprite.visible = false
		return
	block.ground += block.along * delta
	block.rise -= GRAVITY * delta
	block.height += block.rise * delta
	sprite.rotation += block.spin * delta
	block.sheds -= delta
	if block.sheds <= 0.0:
		block.sheds = SHED_EVERY
		_play(SHEDS, block)
	if block.height <= 0.0 and block.rise < 0.0:
		block.height = 0.0
		if block.bounced:
			block.lying = 0.0
			_play(LANDS, block)
			sprite.z_index = LIE_Z
		else:
			_play(LANDS, block)
			block.bounced = true
			block.rise *= -BOUNCE_KEEP
			block.along *= BOUNCE_KEEP
			block.spin *= BOUNCE_KEEP
	sprite.global_position = (block.ground - Vector2(0.0, block.height)).round()


func _play(cue: StringName, block: Block) -> void:
	if play.is_valid():
		play.call(cue, block.ground - Vector2(0.0, block.height), block.along.normalized(), block.size * 0.5)


## Every block gone at once (a new room).
func clear() -> void:
	_ways.clear()
	for block: Block in _blocks:
		block.on = false
		block.sprite.visible = false


## How many blocks there are now (for tests).
func count() -> int:
	var many: int = 0
	for block: Block in _blocks:
		many += int(block.on)
	return many
