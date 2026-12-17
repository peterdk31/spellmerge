class_name StaffForm
extends Node2D
## What a staff turns into while its animation's `form` channel is above 0 (`CarrierCard.staff_form`:
## a slam's hammer, `StaffHammer`; a javelin's spear, `StaffSpear`; a scythe's blade,
## `StaffScythe`; a whip's lash, `StaffWhip`; the claws' talons, `StaffClaws`): a node drawn over the staff's sprite, placed and leaned as the sprite is. Each form is its own script on this base, and
## `StaffForms` makes the one a card names, so every look that draws a staff (the wizard's
## `StaffLook`, a soul's `SoulLook`) draws every form the same way, and a new form is its script
## (drawn by a shader, its drawing in an include, or by lines as the lash) and one line in
## `StaffForms`. Feel's stand-ins draw the forms in a batch of their own (gameplay/feel/stand_in_ghosts.gd:
## a shader form's include, from its numbers; a lash's strokes, `StaffWhip.lay`): a new shader form
## is a kind there too, and a branch in core/projectiles/staff_ghost.gdshader.

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## Where the form's head is out at, away from the staff, in its parent's frame (where the staff's
## sprite is placed): the point its staff's animation strikes (`StaffPoses.staff_land_point`, from
## the hand), which a flail's head whirls out to on its chain (`StaffFlail`) and a whip's lash ends
## on (`StaffWhip`: its reach, or the body it struck); INF for none. Set by
## `StaffForms.reach_to` before each show; a form whose head never leaves the staff ignores it.
var reach: Vector2 = Vector2.INF


## Shows the form on the staff drawn by `sprite` (placed and leaned as it is, never scaled with it),
## whose drawn tip is `tip` from the grip: `amount` (0 to 1) of the way formed, hidden at 0; `size`
## times its size (as its cards grew the spell); squashed by `squash` (0 to 0.5: the staff's squash
## as it lands); glowing `glow` in `colour`; its spell's `infusions` (their colours, in slot order).
func show_on(_sprite: Sprite2D, _tip: Vector2, _amount: float, _size: float, _squash: float, _colour: Color, _glow: float, _infusions: PackedColorArray) -> void:
	pass


## The share of the staff's drawn tip (from the grip) past which the staff's own sprite is not drawn
## while this form shows (a chakram's head become a ring: `StaffChakram`); INF, the default, for none.
## Each look that draws a staff cuts its sprite by it (`StaffForms.cut_sprite`).
func cut_share() -> float:
	return INF


## Shows it `amount` of the way formed where it was last shown (a stand-in going: its form shrinking
## back into the staff), hidden at 0.
func fade(amount: float) -> void:
	visible = amount > 0.0
