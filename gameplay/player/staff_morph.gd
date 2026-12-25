class_name StaffMorph
extends RefCounted
## The morph every staff form shares (the owner, 2026-12-17: "For the bazooka, it should morph the
## whole staff. This is how every morph animation should work"; "Staff reshapes into it"), its
## numbers as core/projectiles/staff_morph.gdshaderinc draws it: as a form's amount rises the staff's
## own art reshapes into the weapon's outline (`shaped`: 0 to SHAPED_BY, eased), then the weapon takes
## over pixel by pixel (`handed`: HAND_FROM to HAND_TO), so a whole form is only the weapon; falling,
## the same back. Each stage ends where the next begins (docs/STYLE.md, "Smooth").
##
## What strikes follows the drawing: a form's `contact` is its weapon's as far as the staff has
## reshaped (`shaped`), so the point a look lands is the point drawn.
##
## A form gives the morph its outline and its haft (`StaffForms.outline`, `StaffForms.haft`: the
## stations its staff reshapes into, the shaft drawn from the grip under its head), and a test fails
## for a form with none (tests/gameplay/player/test_staff_forms.gd).

## View as a whole: the state walk never enters it (core/sim/README.md).
const VIEW_ONLY: bool = true

## The stages (the shader's MORPH_SHAPED_BY, MORPH_HAND_FROM, MORPH_HAND_TO).
const SHAPED_BY: float = 0.5
const HAND_FROM: float = 0.5
const HAND_TO: float = 0.9
## A form's stations at most (the shader's MORPH_STATIONS): `StaffForms.outline` fills them all, the
## last repeated past a form's own.
const STATIONS: int = 8
## A station from the grip (its w), not the tip.
const FROM_GRIP: float = 1.0
## How far the staff's art reaches each way round its grip, at most (a head sheet's frame: 48 world
## units, its grip at (24, 27), stretched by its animation), for the square it is drawn in while it
## reshapes.
const STAFF_EXTENT: float = 48.0


## How far (0 to 1) the staff has reshaped into its form's outline at `amount` of the way formed.
static func shaped(amount: float) -> float:
	return smoothstep(0.0, SHAPED_BY, amount)


## How far (0 to 1) the weapon has taken over the reshaped staff at `amount` of the way formed.
static func handed(amount: float) -> float:
	return clampf((amount - HAND_FROM) / (HAND_TO - HAND_FROM), 0.0, 1.0)


## A station `along` world units past the tip (behind it below 0), its middle `offset` across, `half`
## wide each way.
static func past_tip(along: float, half: float, offset: float = 0.0) -> Vector4:
	return Vector4(along, offset, half, 0.0)


## A station `along` world units from the grip (behind it below 0), its middle `offset` across, `half`
## wide each way.
static func from_grip(along: float, half: float, offset: float = 0.0) -> Vector4:
	return Vector4(along, offset, half, FROM_GRIP)


## `into` made STATIONS long (nothing allocated when it is), for a form to write its stations in.
static func room(into: PackedVector4Array) -> void:
	if into.size() != STATIONS:
		into.resize(STATIONS)


## The stations of `into` from `count` on as its last one (a form with fewer than STATIONS).
static func close(into: PackedVector4Array, count: int) -> void:
	for i in range(count, STATIONS):
		into[i] = into[count - 1]


## Where station `station` is along from the grip, for a staff whose tip is `reach` out.
static func along(station: Vector4, reach: float) -> float:
	return station.x if station.w >= FROM_GRIP * 0.5 else reach + station.x


## The staff's own outline, scanned from its art (`profile`): its span across, every PROFILE_STEP
## world units along from PROFILE_FROM (from the grip, along the frame's column), PROFILE_SAMPLES of
## them, two to a Vector4 (lo, hi, lo, hi; lo above hi where its art has none), looked for
## PROFILE_ACROSS each way. So the morph stretches the staff's own outline, an off-centre head and
## all, onto the weapon's (the shader's `staff_morph_staff_span`).
const PROFILE_SAMPLES: int = 16
const PROFILE_TEXELS: int = PROFILE_SAMPLES / 2
const PROFILE_FROM: float = -12.0
const PROFILE_STEP: float = 2.25
const PROFILE_ACROSS: float = 24.0
## An empty sample's span.
const PROFILE_NONE: Vector2 = Vector2(1.0, -1.0)

## Not state, as every look: each sheet's frames' outlines, scanned the first time one is drawn
## (sheet → frame → PackedVector4Array), and the sheets' images they are scanned from.
static var _profiles: Dictionary = {}
static var _images: Dictionary = {}


## The outline of the art `sprite` shows now (its sheet's frame, its grip where the sprite's origin
## is), PROFILE_TEXELS long: scanned once a sheet's frame and kept, so a frame after allocates nothing.
static func profile(sprite: Sprite2D) -> PackedVector4Array:
	var sheet: Texture2D = sprite.texture
	if not _profiles.has(sheet):
		_profiles[sheet] = {}
	var frames: Dictionary = _profiles[sheet]
	if not frames.has(sprite.frame):
		frames[sprite.frame] = _scan(sprite)
	return frames[sprite.frame]


## The outline of `sprite`'s frame, from its sheet's pixels.
static func _scan(sprite: Sprite2D) -> PackedVector4Array:
	var spans := PackedVector4Array()
	spans.resize(PROFILE_TEXELS)
	var image: Image = _images.get(sprite.texture, null)
	if image == null:
		image = sprite.texture.get_image()
		if image != null and image.is_compressed():
			image.decompress()
		_images[sprite.texture] = image
	var detail: float = float(ArtDetail.of(sprite.texture))
	var hframes: int = maxi(sprite.hframes, 1)
	var vframes: int = maxi(sprite.vframes, 1)
	var size := Vector2i(sprite.texture.get_width() / hframes, sprite.texture.get_height() / vframes)
	var corner := Vector2i(sprite.frame_coords.x * size.x, sprite.frame_coords.y * size.y)
	# The grip, in the frame's art pixels: the sprite's origin.
	var grip: Vector2 = Vector2(size) * 0.5 - sprite.offset if sprite.centered else -sprite.offset
	var dir: Vector2 = Vector2.RIGHT.rotated(float(sprite.frame_coords.x) * TAU / float(hframes))
	var across := Vector2(-dir.y, dir.x)
	var half_step: float = PROFILE_STEP * 0.5
	for k in PROFILE_SAMPLES:
		var span: Vector2 = PROFILE_NONE
		var along: float = PROFILE_FROM + PROFILE_STEP * k
		if image != null:
			var t: float = -PROFILE_ACROSS
			while t <= PROFILE_ACROSS:
				var s: float = along - half_step
				while s <= along + half_step:
					var art: Vector2 = grip + (dir * s + across * t) * detail
					var px := Vector2i(floori(art.x), floori(art.y))
					if px.x >= 0 and px.y >= 0 and px.x < size.x and px.y < size.y and image.get_pixelv(corner + px).a > 0.5:
						span = Vector2(minf(span.x, t), maxf(span.y, t)) if span.x <= span.y else Vector2(t, t)
					s += 0.5
				t += 0.5
		var at: int = k / 2
		var pair: Vector4 = spans[at]
		if k % 2 == 0:
			pair.x = span.x
			pair.y = span.y
		else:
			pair.z = span.x
			pair.w = span.y
		spans[at] = pair
	return spans
