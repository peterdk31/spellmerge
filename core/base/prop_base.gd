@tool
class_name PropBase
extends Resource
## A prop (props W6, docs/milestones/props.md): a thing in the world that stands, blocks, takes hits
## and reacts, as data. One content folder each, `content/props/<id>/<id>.tres`; the registry finds
## it under `props` by `id`. Its body is its `scene`, for every prop the one shared body
## (`content/props/base/prop.tscn`: an actor with no controller), filled in from this by
## `PropBody.make` (gameplay/actor), so a new prop is data and art only.
##
## It is an actor's data the way an `EnemyBase` is, for a body that does not walk: its health and
## hurt shape, its ground, 1-4 staffs (what its triggers and a possessor cast), and its states (a
## `PropStates` of their own: what fires when, `PropState`, `PropTrigger`).

## Unique name of the prop, also its folder name.
## No element asked for (`put_out_by`).
const ANY_ELEMENT: Array[StringName] = []

@export var id: StringName = &""
## Its name for people; empty: its id in words.
@export var display_name: String = ""
## Its body: the shared prop scene (`content/props/base/prop.tscn`), as an enemy names its own.
@export var scene: PackedScene = null

@export var max_health: float = 10.0
## True for a prop no hit hurts (the hub's): hits still land and show, its health stays.
@export var invincible: bool = false
## What it is to the game's rules (props W8c; self-contained: a thing says what it is, a room only
## places it): empty for a prop the rules know nothing of (most; every one of them stands in the
## hub's prop yard), else a name the rules read (`run_start`: the teleporter stone the hub's rules
## light and start a run from).
## A prop with a role never stands in the yard, so a new role is added with the rule that reads it.
## `guide` (ROLE_GUIDE): the hub's Runekeeper, whose pulses wake the island and who talks
## (docs/milestones/hub-awakening.md).
@export var role: StringName = &""
## What it says, for a prop of the role `guide` (hub awakening HA-N: a `GuideLines` file of its own
## under `content/story/`, checked by the story validator, `StoryValidator.check_guide`); null for a
## prop that never talks. Words only: the HUD's speech box shows them, nothing in the game reads them.
@export var lines: GuideLines = null
## The hub place it keeps (meta progression MP6, docs/milestones/meta-progression.md, "The hub's
## places": `runekeeper`, and later a folk's place), its place zone `place_reach` round its feet: a
## seat's wizard standing within it may open that place's menu (A there; the HUD's, per seat). Empty:
## it keeps none. Read by the hub's rules (Flow's `HubRules`, `place_near_changed`); the menu's rows are
## the place's own (`PlaceRow`), never the prop's.
@export var place: StringName = &""
@export_range(8.0, 256.0, 1.0) var place_reach: float = 40.0
## Where standing on it counts (props W8c), a box `area_size` across round `area_offset` from its
## feet, apart from the ground that blocks (`footprint_*`): the stone's slab is stood on. It is also
## where a body walking into it touches it (a `touched` trigger, boss plan OB5: a dust heap), so a
## prop that blocks and hears touches has an area a little beyond its ground. Zero: none.
@export var area_size: Vector2 = Vector2.ZERO
@export var area_offset: Vector2 = Vector2.ZERO

## The body it stands as, all its height: a circle of `radius`, or a box `size` across, round `offset`
## from the feet. Hits meet it whole, but for a tall box with a ground of its own (`hurt_rect`).
@export var radius: float = 8.0
@export var size: Vector2 = Vector2.ZERO
@export var offset: Vector2 = Vector2(0.0, -8.0)
## How high over the far edge of its own ground (`footprint_size`) a tall box still meets hits, in pixels
## (the owner, 2026-12-24: "tall props like the pillars should not be hit, when hit at the top. Bullets
## should go through the top, like a player can walk through"): what flies does so SHOT_HEIGHT over the
## ground, so it is stopped about where feet are and passes behind the rest. A box that rises no higher
## than this, or has no ground of its own, is met whole.
@export_range(0.0, 128.0, 1.0) var hit_height: float = SHOT_HEIGHT

## The ground it stands on (`Footprint`): a circle of `footprint_radius` or a box `footprint_size`
## across, round `footprint_offset` from the feet. Both zero: the base of its hurt box, or the
## kit's default circle (`Actor._find_components`). Whether it blocks is its state's (`blocks`).
@export var footprint_radius: float = 0.0
@export var footprint_size: Vector2 = Vector2.ZERO
@export var footprint_offset: Vector2 = Vector2.ZERO
## A piece of a wall (a hedge): in a room laid mirrored up and down its ground's box is mirrored, so pieces that
## met still meet and a way between them stays as wide. False: its feet are, as anything that stands alone.
@export var mirrors_ground: bool = false
## Whether it stops spell light while its ground blocks (docs/milestones/atmosphere.md, C: a tall
## thing, the crypt's pillars): its ground's box blocks the light and its shaft (below) is the column
## drawn over it, lit as the floor in front of its base (gameplay/feel/light_blockers.gd). False:
## light passes it (most props, low enough to see over). View only.
@export var blocks_light: bool = false
## How much of a light it holds back while it does (1: all of it, the crypt's pillars; less: its shadow is half
## dark, and its front still shows by a light behind it). View only.
@export_range(0.05, 1.0, 0.05) var light_held: float = 1.0
## Whether a status on it is drawn small, as the weaker ones on a crowded body (gameplay/feel/status_looks.gd): for a
## thing so big that its flames would hide what stands behind it. View only.
@export var statuses_small: bool = false
## Whether a status on it is drawn at all: false for a thing whose own states show what an element did to it (a candle
## that void puts out just goes out). View only.
@export var statuses_shown: bool = true
## Whether pale light may be drawn out of the ground at it (a grave, a tombstone, a broken staff): a
## boss that comes in by gathering light takes it from these (`BossEntrance.lent_in`). View only.
@export var lends_light: bool = false
## The shaft drawn over a prop that blocks light: the box round its standing art, `shaft_size`
## across round `shaft_offset` from the feet (its first look's opaque pixels; a crumble brings its top
## down with the light's fade). Zero: its hurt box. View only.
@export var shaft_size: Vector2 = Vector2.ZERO
@export var shaft_offset: Vector2 = Vector2.ZERO

## Its staffs (1-4, as an enemy's: `EnemyBase.staffs`), the cards its triggers and a possessor
## cast; a trigger names one by number (1-4). A staff's wind-up is a fuse. Empty: it casts nothing.
@export var staffs: Array[StaffCards] = []
## Whether a boss casts through it: its wind-ups' lanes then show as that boss's do (the "Boss attack warnings"
## setting, `TelegraphLanes`), else as a regular enemy's. View only.
@export var warns_for_boss: bool = false
## Its stats (boss plan OB7: the power of its casts, its mass, its spells' size, its resists; null:
## every default), copied into the body's own `Stats` as it is made.
@export var stats: ActorStats = null
## Its states and their triggers, a file of their own (`<id>_states.tres`; two props may share one).
@export var states: PropStates = null
## What it looks like in its states (props W7: `PropStateLook`, art layers, motes, a light, a cue),
## one a state by `state_id`, an empty `state_id` for every state with none of its own. On the prop,
## not its states, so props sharing a states file look as each wants. View only.
@export var looks: Array[PropStateLook] = []
## True for a prop whatever stands it draws (a knot of the Magician's scarf, drawn with its cloth): it has no
## looks of its own.
@export var drawn_elsewhere: bool = false

## How high over the ground under it a shot flies at most: the hand of a body (`Actor.hand_offset`, 12)
## and half a bolt.
const SHOT_HEIGHT: float = 14.0
## The most staffs a prop holds (the staff buttons), as an enemy.
const MAX_STAFFS: int = EnemyBase.MAX_STAFFS
## What the role of a prop that adds may wake starts with (`EnemyAdds.prop_roles`, graveyard GY8): the
## rest says which of them it is (`wakes_crook`: a stuck broken staff with a crook's head). No rule of
## the game reads it but the call that names it.
const ROLE_WAKES: String = "wakes_"
## The role of the prop that guides the staffs that land (hub awakening HA2: the Runekeeper): its
## pulses wake the hub, and it talks to each seat near it.
const ROLE_GUIDE: StringName = &"guide"
## The hub's rack of the staffs the save keeps, and the hub place it keeps (kept staffs KS4, gameplay/flow/staff_rack.gd).
const ROLE_STAFF_RACK: StringName = &"staff_rack"
const PLACE_STAFF_RACK: StringName = &"staff_rack"


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).replace("_", " ").capitalize()


## Whether it gives light in its state `now`, and a hit of one of `elements` (none: any) takes it into one that gives
## none: what an AI asks to put a light out.
func put_out_by(now: PropState, elements: Array[StringName]) -> bool:
	return put_out_state(now, elements) != &""


## The state such a hit takes it into (empty: none does).
func put_out_state(now: PropState, elements: Array[StringName]) -> StringName:
	if now == null or not now.hittable or not _shines(now.state_id):
		return &""
	for row in now.triggers:
		if row != null and row.when == PropTrigger.When.ELEMENT_HIT and row.then != &"" and (elements.is_empty() or elements.has(row.element)) and not _shines(row.then):
			return row.then
	return &""


## Whether it is a light that can be put out, burning now or not.
func is_light() -> bool:
	return _burning() != null


## Where its flame is while it burns, from its foot (no light: the foot).
func flame_at() -> Vector2:
	var look: PropStateLook = _burning()
	return look.light_at if look != null else Vector2.ZERO


## Its look while it burns, for one that can be put out (else null).
func _burning() -> PropStateLook:
	if states != null:
		for state in states.list:
			if put_out_by(state, ANY_ELEMENT):
				return look_of(state.state_id)
	return null


func _shines(state_id: StringName) -> bool:
	var look: PropStateLook = look_of(state_id)
	return look != null and look.light_reach > 0.0


## The look of the state `state_id`: its own (in the guise `guise` that one's first), else the one for every state, else null.
func look_of(state_id: StringName, guise: StringName = &"") -> PropStateLook:
	var every: PropStateLook = null
	if guise != &"":
		for look in looks:
			if look != null and look.guise == guise and look.state_id == state_id:
				return look
	for look in looks:
		if look == null or look.guise != &"":
			continue
		if look.state_id == state_id:
			return look
		if look.state_id == &"" and every == null:
			every = look
	return every


## True when one of its looks is a guise's (`PropStateLook.guise`): the only props whose look hears of guises.
func has_guises() -> bool:
	return looks.any(func(look: PropStateLook) -> bool: return look != null and look.guise != &"")


## True when one of its looks, or of the ways into them, talks (`PropStateLook.talks`): the only props
## whose look hears the speech box.
func talks() -> bool:
	for look in looks:
		if look == null:
			continue
		if look.talks():
			return true
		for k in look.passages.size():
			var passage: PropStateLook = look.passage_at(k)
			if passage != null and passage.talks():
				return true
	return false


## True when a black hole swallows it (docs/milestones/black-hole-carrier.md H8): a breakable prop, one
## hits hurt (not `invincible`) and the game's rules know nothing of (no `role`): a crate, a jar, a
## barrel, a pillar that crumbles. The fountain, the hub's stones and every invincible prop stay.
func swallowable() -> bool:
	return not invincible and role == &""


## True when its own data sets a footprint (else the kit's default).
func has_footprint() -> bool:
	return footprint_radius > 0.0 or (footprint_size.x > 0.0 and footprint_size.y > 0.0)


## The box it takes up round its feet, in pixels (the hub's prop yard spaces props by it): its whole
## body and its own footprint together, each where its offset puts it. Its art may reach past it.
func extent() -> Rect2:
	var box: Rect2 = body_rect()
	return box.merge(ground_rect()) if has_footprint() else box


## True when its body is a box (`size`), not a circle.
func is_box() -> bool:
	return size.x > 0.0 and size.y > 0.0


## The box of its whole body from its feet, its top included: a box `size` across, or its circle's
## bounds, round `offset`.
func body_rect() -> Rect2:
	var half: Vector2 = size * 0.5 if is_box() else Vector2(radius, radius)
	return Rect2(offset - half, half * 2.0)


## Its hurt shape's box from its feet (`Hurtbox`), what a hit can meet: its body, a tall box's only up
## to `hit_height` over the far edge of its ground.
func hurt_rect() -> Rect2:
	var box: Rect2 = body_rect()
	if not is_box() or not has_footprint():
		return box
	var top: float = clampf(ground_rect().position.y - hit_height, box.position.y, box.end.y)
	return Rect2(box.position.x, top, box.size.x, box.end.y - top)


## True for a tall prop: what flies passes behind its upper part (`hurt_rect`).
func is_tall() -> bool:
	return hurt_rect().size.y < body_rect().size.y


## Where standing on it counts, from its feet (`area_size` round `area_offset`); empty when none.
func area_rect() -> Rect2:
	if area_size.x <= 0.0 or area_size.y <= 0.0:
		return Rect2()
	return Rect2(area_offset - area_size * 0.5, area_size)


## Its ground's box from its feet when its own data sets one (`has_footprint`): a box
## `footprint_size` across, or its circle's bounds, round `footprint_offset`. Empty when it sets
## none (the kit fits one as it makes the body, `PropBody`).
func ground_rect() -> Rect2:
	if not has_footprint():
		return Rect2()
	var half: Vector2 = footprint_size * 0.5 if footprint_size.x > 0.0 and footprint_size.y > 0.0 else Vector2(footprint_radius, footprint_radius)
	return Rect2(footprint_offset - half, half * 2.0)


## What is wrong with the prop's data, one line each (empty when it is fine): no scene, no states,
## its health, its stats' problems (`ActorStats.problems`), too many staffs or a staff's own problems, and its states' problems
## (`PropStates.problems`, with the names the game knows: `known`).
func problems(known: Dictionary = {}) -> PackedStringArray:
	var found := PackedStringArray()
	if scene == null:
		found.append("%s has no scene (the shared content/props/base/prop.tscn)." % id)
	if max_health <= 0.0:
		found.append("%s: max_health is %s; above 0." % [id, max_health])
	if stats != null:
		for line: String in stats.problems():
			found.append("%s: stats: %s" % [id, line])
	# Numbered from 1, as its triggers name them.
	found.append_array(StaffCards.list_problems(String(id), staffs, MAX_STAFFS, 1))
	if states == null:
		found.append("%s has no states." % id)
	else:
		found.append_array(states.problems(String(id), mini(staffs.size(), MAX_STAFFS), known))
		if states.hears_touch() and not area_rect().has_area():
			found.append("%s has a touched or leaned trigger but no area (area_size) to be touched in." % id)
		found.append_array(_touch_problems())
	found.append_array(look_problems())
	return found


## A state whose `touched` rows cast but none of them leaves it: a touch is told every tick a body
## overlaps, so it would cast every tick (a prop that hears it once moves on with a `then`).
func _touch_problems() -> PackedStringArray:
	var found := PackedStringArray()
	for state in states.list:
		if state == null:
			continue
		var casts: bool = false
		var leaves: bool = false
		for row in state.triggers:
			if row != null and row.when == PropTrigger.When.TOUCHED:
				casts = casts or row.cast > 0
				leaves = leaves or (row.then != &"" and row.then != state.state_id)
		if casts and not leaves:
			found.append("%s: the state '%s' casts on touched but never leaves it, so it would cast every tick a body stands in its area." % [id, state.state_id])
	return found


## What is wrong with its looks, one line each (empty when they are fine): a look's own problems, two
## for one state, one for a state it does not have, and a state with no look at all.
func look_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if drawn_elsewhere:
		if not looks.is_empty():
			found.append("%s is drawn elsewhere, so it has no looks." % id)
		return found
	# By guise and state.
	var seen: Dictionary[Array, bool] = {}
	for look in looks:
		if look == null:
			found.append("%s: a look is empty." % id)
			continue
		var place: Array[StringName] = [look.guise, look.state_id]
		if seen.has(place):
			found.append("%s: two looks for %s." % [id, look.state_id if look.state_id != &"" else "every state"])
		seen[place] = true
		if look.guise != &"" and look.state_id == &"":
			found.append("%s: a look of the guise '%s' names no state." % [id, look.guise])
		if look.state_id != &"" and states != null and states.state_at(look.state_id) < 0:
			found.append("%s: a look for the state '%s', which it does not have." % [id, look.state_id])
		for k in look.passages.size():
			var passage: PropStateLook = look.passage_at(k)
			if passage != null and passage.state_id != &"" and states != null and states.state_at(passage.state_id) < 0:
				found.append("%s: a way into '%s' from '%s', which it does not have." % [id, look.state_id, passage.state_id])
		found.append_array(look.problems(String(id)))
	if states != null:
		for state in states.list:
			if state != null and look_of(state.state_id) == null:
				found.append("%s: the state '%s' has no look (nor is there one for every state)." % [id, state.state_id])
	return found
