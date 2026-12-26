extends RefCounted
## The party's camera, as it is drawn: every drawn frame it finds the box round the wizards of
## this machine's seats (`look`: the actor each seat drives now, `followed_bodies.gd`; the downed
## too, so a body can be found), fits a view round it (CAMERA_MARGIN to spare, zoomed between MAX_ZOOM and MIN_ZOOM and never past
## the camera's limits, the room's) and eases the world's camera towards it on real time, so a
## join or a dodge never jerks the picture.
##
## **Each machine frames its own seats** (owner, 2026-11-13): players on one screen must share it,
## so the camera zooms out to hold them all, but machines playing together online each have a
## screen, and each frames only the wizards played on it. Which seats those are is the frames
## service's to say (`Frames.seats_here`); with none (a recording played, a machine still waiting
## for its seat) it frames everyone. Feel owns it and steps it; it is view only: nothing in the
## simulation reads the camera or knows which machine it runs on.
##
## While it eases it also zooms out as far as needed to keep the party's box in the picture, so
## nobody of this machine leaves it while the camera catches up (the view is fitted for where the
## camera is heading, the box is checked against where it is). Never past MIN_ZOOM: a box too far off
## for that is eased to as it is, and held again once the picture has it.
##
## **A far move is jumped to in the dark** (`hidden_seats`): while every wizard held is one of a seat
## whose view is drawn fully dark (a far move's fade, `ViewFades.dark_seats`), the camera stands on its
## target instead of easing across the world, so the view that lightens is the arrival's.
##
## **Wizards only** (the owner, 2026-11-23): no enemy moves or zooms it. It framed the enemies close
## to its wizards for four days (2026-11-19) and that made the picture jump around; the foes of a
## fight out of view get a marker at the picture's edge instead (`foe_markers.gd`).
##
## **A possession has no leash**: while a seat drives another body, the wizard it left standing is held too as
## long as a picture has room for both (at MIN_ZOOM for one seat; at SHARED_FIT, where the screen would
## split, for more). Past that the picture is the driven body's and the wizard leaves it, until there is
## room again with BACK_ROOM to spare. Before, it showed the middle of the two, and neither.
##
## **A pull-out Feel may ask for a while** (`pull_zoom`; hub awakening HA5: the island revealed,
## seen whole for two seconds): the view zooms out at least that far, eased as any other zoom, and
## still never past MIN_ZOOM's floor or the camera's limits.
##
## **A scene Feel may ask it to hold** (`scene`; the Magician's stage while he plays): the view moves over
## until the scene is in the picture too, as far as the wizards and their margin allow, and never zooms for it.
##
## It keeps to the camera's limits, never showing past them. After `room_entered`, or on another
## camera, it jumps to the view instead of easing. Shake (Feel) moves only the camera's `offset`, so the two do not clash.

const ActorsScript := preload("res://core/actors/actors.gd")
const PictureGridScript := preload("res://core/display/picture_grid.gd")
const FollowedBodiesScript := preload("res://gameplay/feel/followed_bodies.gd")

## Space kept between the outermost wizards and the edge of the view, in pixels.
const CAMERA_MARGIN: float = 48.0
## The view never zooms in past 1 or out past 0.5 (Camera2D zoom: smaller sees more). MAX_ZOOM is
## the game's default zoom, where one wizard or a party standing together is seen: 1, 640 x 360 of
## the world (the owner, 2026-11-25, on ART0: "rest the cameras at zoom 1.0", so every art pixel shows,
## a 64 px art pixel one picture pixel of the 1280 x 720 picture, a 32 px one two; it was 0.8 from
## 2026-11-23, 800 x 450 of the world, where one art pixel in five was left out), and the one home of
## the number: the split's views rest at it too (`SplitCamera.SPLIT_ZOOM`), so nothing changes size
## as the screen splits or merges. It zooms out to hold this machine's wizards, down to
## MIN_ZOOM; the screen splits well before that (SHARED_FIT), so MIN_ZOOM is
## reached only where nothing splits (a lone seat's wizard and the body it possesses, `pull_zoom`). A room
## smaller than the picture is seen closer, never past its edge (`_min_zoom`). Every zoom and margin here is at PictureGrid.SIZE: a picture
## `PictureGrid.scale_of` times bigger draws the camera that many times the zoom (`_grid`), the same
## world, finer.
const MAX_ZOOM: float = 1.0
const MIN_ZOOM: float = 0.5
## The widest a picture several seats share zooms out to hold them (`SplitCamera.SPLIT_FIT`: past it the
## screen splits), and so to hold the wizards they left standing too.
const SHARED_FIT: float = 0.8
## A wizard let out of the picture is held again once it fits this many times over (each way), so the
## picture does not change its mind back and forth at the edge.
const BACK_ROOM: float = 1.15
## How fast the camera eases to its target, per second (higher is snappier).
const FOLLOW_SPEED: float = 6.0
## The same for a picture it is asked to show (`staged`): slower, it is looked at, not played in.
const STAGED_SPEED: float = 2.4
## A camera limit this wide or more counts as "no limit" (Godot's default is 10,000,000).
const LIMIT_UNSET: float = 1000000.0

## Which body each seat's picture follows (Feel hands the split's camera the same one).
var followed: FollowedBodiesScript = FollowedBodiesScript.new()
## The camera being driven (Feel's current one), or null.
var camera: Camera2D = null
## Where the camera is heading, and its zoom there (at PictureGrid.SIZE; MAX_ZOOM: not zoomed out).
var target_position: Vector2 = Vector2.ZERO
var target_zoom: float = MAX_ZOOM
## The most zoomed-in view Feel lets it fit for now (MAX_ZOOM: none asked): a smaller zoom pulls the
## view out to at least it (`hub_dark.gd`'s reveal), eased as the camera eases every zoom. View only.
var pull_zoom: float = MAX_ZOOM
## What the view holds besides the wizards, where it fits (world pixels; no area: nothing).
var scene: Rect2 = Rect2()
## The seats whose view is drawn fully dark this frame (a bit a seat; Feel's, before `step`).
var hidden_seats: int = 0
## The part of the world Feel asks it to show in place of the wizards' (the run's ending; no area: none): eased to as the
## wizards' is, but at STAGED_SPEED, and eased from again once it is let go.
var staged: Rect2 = Rect2()

## The box round this machine's wizards, kept in the picture while it eases; a negative size
## before the first one found.
var _party: Rect2 = Rect2(Vector2.ZERO, -Vector2.ONE)
## The seats asked for whose wizards the box holds (a bit a seat; `look`): none while it holds everyone
## for want of them.
var _held: int = 0
## The box went too far off to hold (past MIN_ZOOM): not held again until the eased picture has it, or the
## zoom would drop at once as it comes within reach.
var _let_go: bool = false
## The wizards left standing by a possession are let out of the picture (`_box_held`).
var _left_out: bool = false
## Jump to the next box found (a new room), instead of easing.
var _snap_next: bool = true

## Drive `node` from now on (the viewport's current camera). Another camera (a new world's) is put
## on the target at once rather than eased from wherever it was made.
func follow(node: Camera2D) -> void:
	if node == camera:
		return
	camera = node
	snap()


## A new room: its first view is jumped to.
func room_entered() -> void:
	_party = Rect2(Vector2.ZERO, -Vector2.ONE)
	_left_out = false
	followed.reset()
	_snap_next = true


## Find this machine's wizards in the actor table `table` and head for the view that holds them.
## `seats` has a bit per seat played here (`Frames.seats_here`); with none of them standing in
## the world (0: nobody plays here; or their wizards are not made yet) everyone is held.
func look(table: ActorsScript, seats: int) -> void:
	if table == null:
		return
	if staged.has_area():
		_held = 0
		_let_go = true
		hold(staged.grow(-CAMERA_MARGIN))
		return
	_held = followed.standing(table, seats)
	var found: int = _held
	if found == 0 and seats != 0:
		# Everyone else's wizards: none of a seat here, whose dark is the only one this picture shows.
		found = followed.standing(table, 0)
	if found != 0:
		hold(_box_held(table, found))


## The box to hold for `seats` (each with a body): round the bodies they drive, and the wizards left standing
## by a possession while a picture has room for them too.
func _box_held(table: ActorsScript, seats: int) -> Rect2:
	var driven: Rect2 = followed.box(table, seats, false)
	var all: Rect2 = followed.box(table, seats, true)
	if all == driven or not _valid():
		_left_out = false
		return all
	var widest: float = MIN_ZOOM if seats & (seats - 1) == 0 else SHARED_FIT
	if _fits(all, widest, BACK_ROOM if _left_out else 1.0):
		# Back in: eased out to, not held at once.
		_let_go = _let_go or _left_out
		_left_out = false
		return all
	_left_out = true
	return driven


## Whether a picture at `zoom` (or the widest the camera's limits allow, where that is closer) holds `box`
## `room` times over, with CAMERA_MARGIN to spare.
func _fits(box: Rect2, zoom: float, room: float) -> bool:
	var need: Vector2 = (box.size + Vector2.ONE * (CAMERA_MARGIN * 2.0)) * (maxf(zoom, _min_zoom()) * room)
	var picture: Vector2 = _picture()
	return need.x <= picture.x and need.y <= picture.y


## Head for the view that holds the box `party` (world pixels).
func hold(party: Rect2) -> void:
	_party = party
	_aim()
	if _snap_next and _valid():
		_snap_next = false
		snap()


## Put the camera on its target at once.
func snap() -> void:
	if not _valid() or _party.size.x < 0.0:
		return
	_aim()
	_let_go = false
	camera.zoom = Vector2.ONE * (target_zoom * _grid())
	camera.position = _clamp_centre(target_position, target_zoom)


## Ease the camera towards its target by `delta` seconds of real time (at once in the dark: `hidden_seats`).
func step(delta: float) -> void:
	if not _valid() or _party.size.x < 0.0 or delta <= 0.0:
		return
	if _held != 0 and _held & ~hidden_seats == 0:
		snap()
		return
	_aim()
	var weight: float = 1.0 - exp(-(STAGED_SPEED if staged.has_area() else FOLLOW_SPEED) * delta)
	var at: Vector2 = camera.position.lerp(target_position, weight)
	var zoom: float = lerpf(camera.zoom.x / _grid(), target_zoom, weight)
	if not staged.has_area():
		zoom = _zoom_to_hold(at, zoom)
	camera.zoom = Vector2.ONE * (zoom * _grid())
	camera.position = _clamp_centre(at, zoom)


## The part of the world the camera shows now (limits applied).
func visible_rect() -> Rect2:
	if not _valid():
		return Rect2()
	var size: Vector2 = _picture() / (camera.zoom.x / _grid())
	var centre: Vector2 = _clamp_centre(camera.position, camera.zoom.x / _grid())
	return Rect2(centre - size * 0.5, size)


## The target from the party's box: zoomed out until the box fits with CAMERA_MARGIN to spare
## (between MAX_ZOOM and MIN_ZOOM, and never a picture bigger than the room), centred on the box
## and pushed in from the room's edge.
func _aim() -> void:
	if not _valid():
		return
	var picture: Vector2 = _picture()
	var need: Vector2 = _party.size + Vector2.ONE * (CAMERA_MARGIN * 2.0)
	var floor_zoom: float = maxf(MIN_ZOOM, _min_zoom())
	target_zoom = clampf(minf(minf(picture.x / need.x, picture.y / need.y), pull_zoom), floor_zoom, maxf(MAX_ZOOM, floor_zoom))
	target_position = _clamp_centre(_leaned(_party.get_center(), picture * (0.5 / target_zoom)), target_zoom)


## `centre` moved over so a view `half` as big each way holds `scene`, but never so far that the wizards'
## box loses its margin.
func _leaned(centre: Vector2, half: Vector2) -> Vector2:
	if not scene.has_area():
		return centre
	var spare: Vector2 = (half - Vector2.ONE * CAMERA_MARGIN).max(_party.size * 0.5)
	return _within(_within(centre, scene.end - half, scene.position + half), _party.end - spare, _party.position + spare)


## `at` between `low` and `high`, each axis the middle of the two where they cross.
static func _within(at: Vector2, low: Vector2, high: Vector2) -> Vector2:
	var x: float = clampf(at.x, low.x, high.x) if low.x <= high.x else (low.x + high.x) * 0.5
	var y: float = clampf(at.y, low.y, high.y) if low.y <= high.y else (low.y + high.y) * 0.5
	return Vector2(x, y)


## The middle of the wizards' box (INF: none found yet).
func party_middle() -> Vector2:
	return _party.get_center() if _party.size.x >= 0.0 else Vector2.INF


## `zoom`, lowered if needed so the party's box is inside a picture centred on `at`; as it is where that
## takes a picture wider than MIN_ZOOM's (a wizard moved far at once).
func _zoom_to_hold(at: Vector2, zoom: float) -> float:
	var half: Vector2 = _picture() * 0.5
	var gap: Vector2 = (_party.position - at).abs().max((_party.end - at).abs())
	var fit: float = zoom
	if gap.x > 0.0:
		fit = minf(fit, half.x / gap.x * 0.999)
	if gap.y > 0.0:
		fit = minf(fit, half.y / gap.y * 0.999)
	if fit >= zoom:
		_let_go = false
	elif fit < maxf(MIN_ZOOM, _min_zoom()):
		_let_go = true
	return maxf(zoom if _let_go else fit, _min_zoom())


## The smallest zoom the camera's limits allow: never a picture bigger than the room (0 for none).
func _min_zoom() -> float:
	var width: float = float(camera.limit_right - camera.limit_left)
	var height: float = float(camera.limit_bottom - camera.limit_top)
	if width <= 0.0 or height <= 0.0 or width >= LIMIT_UNSET or height >= LIMIT_UNSET:
		return 0.0
	var picture: Vector2 = _picture()
	return maxf(picture.x / width, picture.y / height)


## Move a camera centre so a picture at `zoom` stays inside the camera's limits, as Godot does when
## drawing (so the position kept is the one on screen).
func _clamp_centre(centre: Vector2, zoom: float) -> Vector2:
	var half: Vector2 = _picture() * (0.5 / zoom)
	var low := Vector2(camera.limit_left + half.x, camera.limit_top + half.y)
	var high := Vector2(camera.limit_right - half.x, camera.limit_bottom - half.y)
	return _within(centre, low, high)


## The picture's size at zoom 1 in PictureGrid.SIZE's pixels: what the camera's viewport shows (out of
## the tree, the project's), over `_grid`.
func _picture() -> Vector2:
	return _screen() / _grid()


## The camera's viewport's size (px; out of the tree, the project's).
func _screen() -> Vector2:
	if camera.is_inside_tree():
		return camera.get_viewport_rect().size
	return Vector2(ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height"))


## How many times bigger than PictureGrid.SIZE the camera's picture is.
func _grid() -> float:
	return float(PictureGridScript.scale_of(_screen()))


func _valid() -> bool:
	return camera != null and is_instance_valid(camera)
