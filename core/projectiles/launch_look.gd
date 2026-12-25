class_name LaunchLook
extends RefCounted
## What every shot of one launch is drawn as, handed to the projectile manager in one piece
## (`ProjectileManager.set_looks`): its core colour, its packed look kinds (`pack_look`), the card it
## is (its impacts are told as it) and the card body it is drawn by (`register_body`; 0 for its
## motion's own). Spells fills one and reuses it for every
## launch, so a launch allocates nothing; the manager copies what it needs into its slots.

## The core colour (a shot's first infusion's tint; white for a plain shot).
var core: Color = Color.WHITE
## The packed look kinds (`ProjectileManager.pack_look`; 0 for none).
var look: int = 0
## The id of the card it is (`&""` for none).
var carrier_card: StringName = &""
## The card body it is drawn by (`ProjectileManager.register_body`; 0 for its motion's own).
var body: int = 0
