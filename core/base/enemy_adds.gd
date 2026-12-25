class_name EnemyAdds
extends Resource
## The adds a phase brings (boss plan OB13, docs/milestones/boss-old-broom.md, "Phase adds and
## player-count scaling"): enemies the body calls when its phase starts, then in waves while the
## phase lasts, so a boss's adds come with the boss (decision 17), never with the room. Any enemy may
## have them (an elite calling strays at half health). The `Phases` component asks for them on the
## bus (`adds_requested`); Flow stands them and lets them crumble when the body that called them
## dies (unless they `stay`). Each "per player" is for every player in play after the first, as `EnemyBase.health_per_player`.
##
## More an entry may say, each by itself (graveyard GY11, content/bosses/README.md, "Adds"): its adds
## wake props (`At.PROPS`), come one after another (`gap`), call again so long after the last fell
## (`after_last`), have numbers of their own (`health`, `staffs`), lend their caller an element
## (`lends`), hold it unhurt (`holds`), daze it as they fall (`dazes`) and circle it (`circle_radius`).
## A field left alone changes nothing.

## Where they stand.
enum At {
	## A ring round the body that calls them, each slid out from its middle against the walls.
	RING,
	## The room's enemy spawns, in turn (a ring when the room has none).
	SPAWNS,
	## At the caller's room's props of `prop_roles`, the nearest to the caller first: each add takes
	## the prop's place and the prop goes. With none left the rest stand on the ring.
	PROPS,
}

## The least a circling add slides over the pace of its place on the circle, so it catches up.
const SLIDE_OVER: float = 1.25

## The enemy they are (an id of `EnemyBase.FOLDERS`' enemies; not a boss).
@export var enemy: StringName = &""
## How many stand as the phase starts, and how many more for each player after the first.
@export_range(0, 64) var count: int = 0
@export_range(0, 64) var per_player: int = 0
## The fewest players in play for it to call anybody (1: always).
@export_range(1, 4) var least_players: int = 1
## Seconds between waves while the phase lasts (0: none), and each wave's size, as above.
@export var every: float = 0.0
@export_range(0, 64) var wave_count: int = 0
@export_range(0, 64) var wave_per_player: int = 0
## At most this many of them alive at once (0: no cap), and that many more for each player after
## the first.
@export_range(0, 256) var cap: int = 0
@export_range(0, 64) var cap_per_player: int = 0
@export var at: At = At.RING
## They stay when the body that called them dies (the pieces of a body that bursts,
## `EnemyPhase.bursts`): from then on plain enemies of the room, never crumbling, so the room is
## cleared only once they are down. False: they crumble with their caller.
@export var stays: bool = false

@export_group("Waking props")
## The roles (`PropBase.role`) of the props `At.PROPS` wakes.
@export var prop_roles: Array[StringName] = []
## What a prop of one of those roles wakes as, by its role, where that is not `enemy` (the entry's numbers
## are for them all): so one call, on one circle, wakes several kinds.
@export var prop_enemies: Dictionary[StringName, StringName] = {}
## Every prop of those roles in the room wakes, however few the call names (the cap still holds).
@export var every_prop: bool = false
## Only props in the state they start in wake, not those broken or trodden down since.
@export var whole_only: bool = false
## An add that woke a prop leaves that prop where it falls, in its state `leaves_state` (empty: the
## state it starts in), to be woken again.
@export var leaves_prop: bool = false
@export var leaves_state: StringName = &""

@export_group("Their time")
## Seconds between one add of a call and the next (0: all at once); the first stands at once.
@export var gap: float = 0.0
## Seconds after the last of them fell until the next wave, instead of `every`'s clock (0: none).
@export var after_last: float = 0.0
## `after_last` counts from the fall of the last add of all the phase's entries, not of this one's.
@export var after_all: bool = false
## Seconds from a call to its first add (0: at once), so several entries' come one after another.
@export var wait: float = 0.0

@export_group("Their own numbers")
## Their most health with one player, in place of their enemy's (0: the enemy's own).
@export var health: float = 0.0
## The share of it more for each player after the first (-1: the enemy's own).
@export var health_per_player: float = -1.0
## The staffs and cards they hold, in place of their enemy's (none: the enemy's own).
@export var staffs: Array[StaffCards] = []

@export_group("What they do for their caller")
## They hold their caller: it can't be hurt from its phase's start while one of them lives or is still
## to come, for `EnemyPhase.held_most` seconds at the most (several entries may hold it together).
@export var holds: bool = false
## Their caller is dazed as the last of them falls, as its phase says (`EnemyPhase.daze_seconds`); of
## several such entries, as the last of them all does. Again each time a wave of them is broken.
@export var dazes: bool = false
## The element card their caller's staffs take on while one of them lives (none: nothing). Several
## alive lend together, each its own (`RoomAdds.lent_to`, `Caster.lend`).
@export var lends: StringName = &""
## They circle their caller at this many pixels (0: they move by themselves), turning
## `circle_speed` degrees a second (below 0: the other way), and slide to their place on it at
## `circle_slide` pixels a second.
@export var circle_radius: float = 0.0
@export var circle_speed: float = 0.0
@export var circle_slide: float = 120.0

## It is the other half of its caller, which came apart: it stands in its caller's place, not spawning in, and the two are
## flung so fast apart (px a second, to the right and to the left; 0: no half). They have one health, the caller's: what
## hurts the half hurts its caller, it falls only with it or when its caller lets go of it, and they fight beside each
## other as partners do (`Actor.half_of`). One add, called once.
@export_range(0.0, 1000.0) var halves: float = 0.0

@export_group("Their sounds")
## The moments (content/cues; none: nothing more than any add's coming shows): as each call of theirs begins,
## shown on their caller, and as each that lends or holds stands and its thread is tied, shown on it (a half: as it
## comes off, shown on its caller).
@export var called_cue: StringName = &""
@export var tied_cue: StringName = &""
## The sound held on their caller while they circle it, from when all have reached their places until none
## is left (Feel, heard only; a held sound's id).
@export var circle_sound: StringName = &""


## How many the phase's start calls with `players` in play (1 at least).
func burst_for(players: int) -> int:
	return count + per_player * _extra(players) if maxi(players, 1) >= least_players else 0


## How many a wave calls with `players` in play.
func wave_for(players: int) -> int:
	return wave_count + wave_per_player * _extra(players) if maxi(players, 1) >= least_players else 0


## The most alive at once with `players` in play; -1 for no cap.
func cap_for(players: int) -> int:
	return cap + cap_per_player * _extra(players) if cap > 0 else -1


## How many of `wanted` may stand with `alive` of them up and `players` in play (the cap's room).
func allowed(wanted: int, alive: int, players: int) -> int:
	var most: int = cap_for(players)
	return maxi(0, wanted if most < 0 else mini(wanted, most - alive))


## True when it calls waves.
func has_waves() -> bool:
	return wave_wait() > 0.0 and (wave_count > 0 or wave_per_player > 0)


## Seconds a wave waits: by the clock (`every`), or since the last add fell (`after_last`).
func wave_wait() -> float:
	return after_last if after_last > 0.0 else every


## The most health of one of its adds, an enemy of `data`, with `players` in play at the room's `scale`.
func health_for(data: EnemyBase, players: int, scale: float = 1.0) -> float:
	var most: float = health if health > 0.0 else data.max_health
	var share: float = health_per_player if health_per_player >= 0.0 else data.health_per_player
	return EnemyBase.scaled_health(most, share, players, scale)


## True when its adds circle their caller.
func circles() -> bool:
	return circle_radius > 0.0


## True when each of its adds is tied to their caller by a thread.
func ties() -> bool:
	return holds or lends != &""


## How many places its circle has with `players` in play: the most it may have alive.
func places_for(players: int) -> int:
	var most: int = cap_for(players)
	return maxi(1, most if most > 0 else maxi(burst_for(players), wave_for(players)))


## How many places the circle of a call of `of` adds has: as many as may be alive, or its own where each wave
## comes after the last one fell, so a smaller wave stands evenly round too.
func circle_places(of: int, players: int) -> int:
	return maxi(1, of) if after_last > 0.0 and cap == 0 else maxi(of, places_for(players))


## The enemy (its id) a prop of `role` wakes as.
func woken_from(role: StringName) -> StringName:
	return prop_enemies.get(role, enemy)


## What is wrong with it, one line each (empty when it is fine): no enemy, nothing called, a wave
## size with no time between waves, a time that is not a number, or a field of one piece without the
## rest of it.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if enemy == &"":
		found.append("its enemy is not named.")
	if not is_finite(every) or every < 0.0:
		found.append("every is %s; 0 or more seconds." % every)
	if count + per_player == 0 and not has_waves():
		found.append("it calls nobody: no count and no waves.")
	if (wave_count > 0 or wave_per_player > 0) and not (wave_wait() > 0.0):
		found.append("a wave of %d (+%d a player) with no time between waves (every)." % [wave_count, wave_per_player])
	if not is_finite(gap) or gap < 0.0:
		found.append("gap is %s; 0 or more seconds." % gap)
	if not is_finite(wait) or wait < 0.0:
		found.append("wait is %s; 0 or more seconds." % wait)
	if after_all and not (after_last > 0.0):
		found.append("after_all with no after_last.")
	if least_players > 1 and holds:
		found.append("it holds its caller, but nobody stands with one player: least_players is %d." % least_players)
	if not is_finite(after_last) or after_last < 0.0:
		found.append("after_last is %s; 0 or more seconds." % after_last)
	if every > 0.0 and after_last > 0.0:
		found.append("its waves come by the clock (every) or after the last fell (after_last), not both.")
	if after_last > 0.0 and not has_waves():
		found.append("after_last with no wave size.")
	found.append_array(_prop_problems())
	if not is_finite(health) or health < 0.0:
		found.append("health is %s; 0 (the enemy's own) or more." % health)
	if not is_finite(health_per_player) or (health_per_player < 0.0 and health_per_player != -1.0):
		found.append("health_per_player is %s; -1 (the enemy's own), or 0 or more." % health_per_player)
	found.append_array(StaffCards.list_problems("its adds", staffs, EnemyBase.MAX_STAFFS))
	found.append_array(_circle_problems())
	found.append_array(_hold_problems())
	if tied_cue != &"" and not ties() and halves == 0.0:
		found.append("tied_cue '%s', but its adds neither lend nor hold, so none is tied." % tied_cue)
	if circle_sound != &"" and not circles():
		found.append("circle_sound '%s' with no circle_radius." % circle_sound)
	return found


func _hold_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if holds and has_waves():
		found.append("it holds its caller, which it does from the phase's start: no waves.")
	if holds and count == 0:
		found.append("it holds its caller, but nobody stands with one player: give it a count.")
	if halves > 0.0 and (stays or holds or dazes or has_waves() or count != 1 or per_player != 0 or circles() or at != At.RING or least_players > 1):
		found.append("it is its caller's other half: one add, called once, in its place, that goes with it.")
	if stays and (holds or dazes):
		found.append("it stays when its caller dies, so it neither holds nor dazes it.")
	return found


func _prop_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if at == At.PROPS and (prop_roles.is_empty() or prop_roles.has(&"")):
		found.append("it wakes props of no role: name their prop_roles.")
	if at != At.PROPS and (not prop_roles.is_empty() or every_prop or whole_only or leaves_prop):
		found.append("prop_roles, every_prop, whole_only and leaves_prop are for adds that wake props (at PROPS).")
	for role: StringName in prop_enemies:
		if not prop_roles.has(role) or prop_enemies[role] == &"":
			found.append("prop_enemies names '%s' for the role '%s'; an enemy, for one of its prop_roles." % [prop_enemies[role], role])
	if leaves_state != &"" and not leaves_prop:
		found.append("leaves_state '%s' with no leaves_prop." % leaves_state)
	return found


func _circle_problems() -> PackedStringArray:
	var found := PackedStringArray()
	if not (is_finite(circle_radius) and is_finite(circle_speed) and is_finite(circle_slide)) or circle_radius < 0.0:
		found.append("its circle is %s px at %s degrees a second, slid to at %s px a second; numbers, the radius 0 or more." % [circle_radius, circle_speed, circle_slide])
	elif circles() and circle_slide <= 0.0:
		found.append("circle_slide is %s; above 0, or its adds never reach their circle." % circle_slide)
	elif circles() and circle_slide < circle_radius * absf(deg_to_rad(circle_speed)) * SLIDE_OVER:
		found.append("circle_slide %s is too slow to keep up with its circle's %s px a second." % [circle_slide, circle_radius * absf(deg_to_rad(circle_speed))])
	elif not circles() and circle_speed != 0.0:
		found.append("circle_speed with no circle_radius.")
	return found


func _extra(players: int) -> int:
	return maxi(players, 1) - 1
