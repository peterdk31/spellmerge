class_name CardLook
extends RefCounted
## A carrier card's look as the area that draws it reads it (docs/milestones/card-looks.md): its
## own shader (null: the area's plain one) and its still look. Spells hands these out
## (`Spells.look_of`), one per card, made once and shared, so an area that draws a card never reads
## the card itself. Read only: never change one you are
## given.

## Not state: `PLAIN` is a shared constant look, never changed (core/sim/README.md, "Steps").
const DERIVED: Array[StringName] = [&"PLAIN"]

## The shader that draws it, or null for the drawing area's plain one.
var shader: Shader = null
## The streams of motes its still shots give off while they stand (`CarrierCard.look_motes`, one
## `CardMoteStream` each; empty for none), in its `shape`. Shared with the card: never change them.
var motes: Array[CardMoteStream] = []
## The shape of its still look, in its hit size as drawn (`CarrierCard.look_shape`), and the seconds
## it takes to open and the seconds of its end it fades over (`look_open`, `look_fade`): what its
## shader draws by (`ProjectileManager.set_body_shape`) and its motes leave by. Its card's, from
## `from_card` (the card holds the defaults); nothing for a look of no card, which has no motes.
var shape: Vector2 = Vector2.ZERO
var open: float = 0.0
var fade: float = 0.0
## Whether its still look lies on the floor, under the bodies, and whether its overlapping shots
## are drawn as one (`CarrierCard.look_on_floor`, `look_merges`; `ProjectileManager.set_body_ground`).
var on_floor: bool = false
var merges: bool = false
## Whether its still shots are holes in the world (`CarrierCard.look_hole`): Feel draws the floor in
## round each and motes spiralling into it (gameplay/feel/hole_looks.gd).
var hole: bool = false
## The palette material of the first infusion its still shots light the floor with, and how brightly
## (`CarrierCard.look_glow`, `look_glow_strength`, `look_glow_from`; gameplay/feel/ground_glow.gd).
var glow: StringName = &""
var glow_strength: float = 0.0
var glow_from: float = 0.0

## The look of a card with none of its own, or of an id that is no carrier card: drawn plain.
## Shared.
static var PLAIN: CardLook = CardLook.new()


## The whole look of the carrier card `card`, made in one piece (Spells makes one per card and
## shares it): nothing is set on it after.
static func from_card(card: CarrierCard) -> CardLook:
	var look := of(card.look_shader)
	look.motes = card.look_motes
	look.shape = card.look_shape
	look.open = card.look_open
	look.fade = card.look_fade
	look.on_floor = card.look_on_floor
	look.merges = card.look_merges
	look.hole = card.look_hole
	look.glow = card.look_glow
	look.glow_strength = card.look_glow_strength
	look.glow_from = card.look_glow_from
	return look


## A look of a shader only (no still motes; a test's stand-in for a card's).
static func of(look_shader: Shader) -> CardLook:
	var look := CardLook.new()
	look.shader = look_shader
	return look
