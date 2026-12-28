class_name EnemyBase
extends Resource
## An enemy: its body's numbers, its scene, its staffs, how it plays them and a boss's phases, and its
## health by the players in play (`health_per_player`, boss plan OB13).

## Unique name of the enemy, also its folder name; the registry finds it by this.
@export var id: StringName = &""
## Its name for people (the enemy arena's picker); empty: its id.
@export var display_name: String = ""
@export var max_health: float = 1.0
## True for a body to practise on, which is not meant to fall (the training dummy): a room with one is won without it.
@export var for_practice: bool = false
## The share of `max_health` each player in play after the first adds (boss plan OB13; 0: the same for
## any number). Counted from the wizards in play when the body stands; one joining or leaving later
## changes its most and its current health by the same share (`Actor.count_players`).
@export_range(0.0, 4.0) var health_per_player: float = 0.0
## Pixels per second.
@export var move_speed: float = 0.0
## The relics it wears (ids of content/relics; the owner, 2026-12-22), a copy an entry: put in its own
## Inventory as it enters play, where they work as on a wizard (`RelicEffects`): its spells are shaped,
## it is warded, it hovers. An active one waits for whoever drives it to use it. Which an enemy may wear
## is `RelicBase.foe_problems`' to say.
@export var relics: Array[StringName] = []
## Damage a player takes from touching the enemy.
@export var contact_damage: int = 0
@export var scene: PackedScene
## Its scene as an elite, where that has a look of its own (null: `scene`, as most): the same body but for its look.
@export var elite_scene: PackedScene = null
## True for a boss: its death stops the whole game for a moment (Feel); other kills hold only the
## bodies in them.
@export var boss: bool = false
## True for a body that is no boss but shows a health bar with its name in the HUD's bars, as a boss
## does, with no banner and no entrance cue (`bar_shown`): the pieces a boss bursts into, or any foe
## worth a bar. A boss always shows one.
@export var shows_bar: bool = false
## The enemies (ids) that stand beside this boss as its fight starts, a fight against several at once
## (content/bosses/README.md, "Partners"): each a body of its own, no boss, with no partners of its own. They
## know each other (`Actor.partners`), and the payoff of the fight waits for the last of them.
@export var partners: Array[StringName] = []
## Its line of lore for people (boss OB3; the boss's entrance banner shows it, OB16): why it fights,
## one line of at most `StoryValidator.MAX_LORE_CHARS` characters, checked with the other words of the
## game (`Registry.validate_story`). A boss has one; a stray may leave it empty.
@export var lore: String = ""
## Its music while it lives (boss plan OB15, `MusicTrack`; null: the room's plays on): it overrides
## the room's (`RoomBase.music`), and its phases raise its intensity (`EnemyPhase.intensity`). A
## sub-resource of its data, so the music comes with the boss (decision 17).
@export var music: MusicTrack = null
## The intensity its music starts at, before any phase (1: the first layer; `MusicTrack`): the pieces a
## body bursts into (`EnemyPhase.bursts`) wear their caller's track where the burst left it, so the
## music goes on as it was.
@export_range(1, 4) var music_from: int = 1
## The sound its death plays in place of its death cue's (`enemy_death`, `boss_death`; empty: the
## cue's own), so a boss splinters as only it does while the cue stays everyone's.
@export var death_sound: StringName = &""
## A cue of its own its body's breaking plays besides its death's (content/cues; empty: none): the dust an old
## broom goes up in.
@export var death_cue: StringName = &""
## The props of its room it sets into a state as it dies, one after another (`PhaseProps`; `every` 0): the lights it put
## out, lit again.
@export var death_props: Array[PhaseProps] = []
## A boss's: how what it still has in the air breaks as it falls (null: as any boss's, gameplay/flow `ClearedAir`).
@export var shatter: ShotShatter = null
## Its intro (docs/milestones/boss-intro.md, `BossIntro`; null: none, the entrance banner): the
## overlay that stops the game as its fight starts, its portrait, lines, accent and cues. A
## sub-resource of its data, as its music is.
@export var boss_intro: BossIntro = null
## How it comes into its fight (`BossEntrance`; null: it stands as the fight starts): asleep in the
## ground until a player is near, then a stage at a time. A boss's only.
@export var entrance: BossEntrance = null
## How it goes when it dies (`BossBurial`; null: it breaks apart as any body does): into the ground.
## Only a body of parts (`BodyPart`) is buried.
@export var burial: BossBurial = null

## The body's scale (1: as drawn); a boss is bigger.
@export var size: float = 1.0
## Its stats (boss plan OB7: power, mass, spell scale, resists; null: every default, the game as it
## is). Copied into the body's own `Stats` as it enters play.
@export var stats: ActorStats = null
## The element it is weak to (a Topiary's fire): a spell's hit with it does `weak_takes` times its harm
## (`Health.weak_to`). Empty: none.
@export var weak_to: StringName = &""
@export_range(1.0, 10.0) var weak_takes: float = 2.0
## Its kind of stagger meter (the owner's decision of 2026-12-07, gameplay/combat/README.md,
## "Stagger"): a row of `gameplay/combat/stagger_rules.tres` by its id. `enemy` for a regular enemy
## (an elite takes `elite` in its place), `boss` for a boss and `mini_boss` for a mini boss, whose
## rows daze on a full meter; a kind with no row plays as the rules' fallback.
@export var stagger: StringName = &"enemy"

## Its own colour when hit (Feel): the spray of a hit on its body and its death's puff, in the
## palette ramp nearest it; not its spell's colours (those are its shots'). Ember for every enemy so
## far, and for a body with no enemy data (a stand-in).
const DEFAULT_HIT_COLOR: Color = Color("e0592f")
@export var hit_color: Color = DEFAULT_HIT_COLOR
## True for one whose wind-ups always draw their lane on the floor, whatever the telegraph settings
## say (`TelegraphLanes`): a foe whose whole choice is where that is. Drawing only.
@export var shows_lanes: bool = false

# Enemy AI (docs/milestones/M2-enemy-ai.md, "The enemy's data"): an enemy holds 1-4 staffs of
# player cards and casts them like a wizard, paying each staff's own mana. The AI reads what each
# staff casts next (`CastSense`), so a new enemy type is a sprite and staffs, with no code. Without
# a staff it only chases and hurts by touch.

## Its staffs, one per button (at most 4); empty for an enemy that only chases.
@export var staffs: Array[StaffCards] = []
## One more staff that only an elite of it holds, after `staffs` (null: none, as most): a trick for
## one at a time, so of its elites up in one room only one holds it (`Actor.has_elite_staff`, given by Flow).
@export var elite_staff: StaffCards = null
## How it plays them (null: `AIProfile.fallback()`).
@export var profile: AIProfile = null
## A boss's phases, in order (empty: one phase).
@export var phases: Array[EnemyPhase] = []

# Where it fights (run generation RG1, docs/milestones/run-generation.md, "The model"): a biome's
# enemy pool is every enemy that names the biome, a boss pool every boss that does (`RunContent`),
# so an enemy joins runs by its own data and deleting it touches no other file.

## The biomes it fights in (`RoomBase.biome`). Empty: no run's (the dummies). A mini boss's first is its
## home (`home_biome`).
@export var biomes: Array[StringName] = []
## How it spawns in (spawn styles AS2, docs/milestones/spawn-styles.md): a style's id
## (content/spawn_styles), which wins over its room's biome's (`SpawnStyle.pick`). Empty: its room's.
@export var spawn_style: StringName = &""
## What it costs of a room's enemy budget (at least 1): the tougher, the more.
@export_range(1, 100) var cost: int = 1
## The most of it a fight room is filled with (`RoomFill`), however much its budget holds. 0: no limit.
@export_range(0, 32) var most_in_room: int = 0
## The first row of a run's map it may stand in (0: the first room on).
@export_range(0, 32) var min_depth: int = 0
## The most `min_depth` may be (its editor range): a pool asked at this depth holds every enemy of
## its biome.
const MOST_MIN_DEPTH: int = 32
## The coins it carries (the owner, 2026-11-19): they are in its own currency bag from the start (a seat
## possessing it sees them and may spend them in a shop), `coins` of them, or with `coins_most` above
## `coins` a whole number from `coins` to `coins_most` rolled by the run's chance as it comes
## (`Actor.COINS_PURPOSE`, keyed by its actor key). An add another body called carries none.
@export_range(0, 100) var coins: int = 1
## The most coins it may carry (0, or not above `coins`: exactly `coins`).
@export_range(0, 100) var coins_most: int = 0
## The chance that its coins drop as it dies (the Rewards area rolls it, `Rewards.DROP_PURPOSE`):
## each one a coin on the floor that anyone may take, adding one to every player's coins (connected
## biomes decision 18). A boss's go straight to every player instead (decision 25), always:
## a boss ignores this chance (the owner, 2026-11-19); an add's never drop. 1: always; 0: never.
@export_range(0.0, 1.0) var coin_drop_chance: float = 1.0
## The chance that the keys it carries (taken while a seat possessed it) are laid where it dies, as
## items (a roll of its own, `Rewards.KEY_DROP_PURPOSE`; the owner, 2026-11-25: "Drop by chance", a
## half); lost with it otherwise. An add rolls as any foe; a boss's are always laid.
@export_range(0.0, 1.0) var key_drop_chance: float = 0.5
## The relics it may lay where it dies, for whoever takes them (the owner, 2026-12-22), on top of all else
## it gives: each one it wears (`relics`) with its own chance, above 0 and at most 1. Each is a roll of
## its own (`Rewards.RELIC_DROP_PURPOSE`), a boss's too; an add's never are, and one it no longer holds is not.
@export var relic_drops: Dictionary[StringName, float] = {}
## The moments (content/cues) as it starts to fade away and as it comes back (`FadeAway`, a relic's; none:
## only what is seen).
@export var vanish_cue: StringName = &""
@export var appear_cue: StringName = &""

## The most staffs an enemy may hold (the staff buttons).
const MAX_STAFFS: int = 4
## The most in the list of a body whose attacks take them onto its hands (`AttackPlan`): only so a list stays one that
## somebody can read, for no more than MAX_STAFFS are ever on its hands. (The wizard's second phase has 17.)
const MAX_LISTED: int = 20
## The registry folders an enemy's data is found in: the enemies, then the bosses (content/bosses;
## boss OB2: a run's map stands both).
const FOLDERS: Array[StringName] = [&"enemies", &"bosses"]

## `elite_staffs`, made once: the data is content, whole before play.
var _elite_staffs: Array[StaffCards] = []


## The fewest and the most coins it carries (`coins`, `coins_most`): [fewest, most].
func coin_range() -> Vector2i:
	return Vector2i(coins, maxi(coins, coins_most))


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).replace("_", " ").capitalize()


## Its most health with `players` in play (1 at least) at the room's scale `scale` (`Actor.stat_scale`).
func health_for(players: int, scale: float = 1.0) -> float:
	return scaled_health(max_health, health_per_player, players, scale)


## `most` health with one player, and `share` of it more for each player after the first, at `scale`.
static func scaled_health(most: float, share: float, players: int, scale: float) -> float:
	return most * scale * (1.0 + share * float(maxi(players, 1) - 1))


## The stagger kind that makes an enemy a mini boss (`stagger`): it fights only in a mini boss's room
## (a lair, a chamber level's middle room: `RoomKind.FILL_MINI_BOSS`, `RunContent.mini_boss_pool`), never in a fight's budget or the boss's
## room, whatever its `boss`.
const MINI_BOSS: StringName = &"mini_boss"


## True for a mini boss (its `stagger` is MINI_BOSS): a mini boss's room's foe, kept out of the enemy and boss
## pools (`RunContent`).
func is_mini_boss() -> bool:
	return stagger == MINI_BOSS


## The biome it belongs to, the first it names (empty: none). In a room that takes the biome's own
## (`RoomKind.home_first`) a mini boss stands in for a biome it names later only where none of that
## biome's own fights yet; no two mini bosses share a home.
func home_biome() -> StringName:
	return biomes[0] if not biomes.is_empty() else &""


## True when it shows a bar in the HUD: a boss, or a foe that `shows_bar`.
func has_bar() -> bool:
	return boss or shows_bar


## True when it fights in biome `biome` in row `depth` of a run's map (0 the first room).
func fights_in(biome: StringName, depth: int) -> bool:
	return biomes.has(biome) and depth >= min_depth


## True when it holds at least one staff with a card.
func has_staffs() -> bool:
	for entry: StaffCards in staffs:
		if entry != null and entry.staff != null and not entry.cards.is_empty():
			return true
	return false


## What is wrong with the relics it wears (`relics`), one line each, `known` the relics there are by id
## (`Registry.validate_enemy_relics`): one there is none of, one no enemy can wear, or one it
## may lay (`relic_drops`) but does not wear.
func relic_problems(known: Dictionary[StringName, RelicBase]) -> PackedStringArray:
	var found := PackedStringArray()
	for relic: StringName in relics:
		if not known.has(relic):
			found.append("%s wears the relic '%s', which is not in content/relics." % [id, relic])
			continue
		for line: String in known[relic].foe_problems(has_staffs()):
			found.append("%s cannot wear a relic: %s" % [id, line])
	for relic: StringName in relic_drops:
		if not relics.has(relic):
			found.append("%s may lay the relic '%s' (relic_drops), which it does not wear (relics)." % [id, relic])
		if not (relic_drops[relic] > 0.0 and relic_drops[relic] <= 1.0):
			found.append("%s lays the relic '%s' at a chance of %s; above 0, at most 1." % [id, relic, relic_drops[relic]])
	return found


## Every profile it plays by, its own and its phases'.
func profiles() -> Array[AIProfile]:
	var found: Array[AIProfile] = []
	for one: AIProfile in [profile] + phases.map(func(phase: EnemyPhase) -> AIProfile: return phase.profile if phase != null else null):
		if one != null:
			found.append(one)
	return found


## The profile it plays by.
func profile_or_fallback() -> AIProfile:
	return profile if profile != null else AIProfile.fallback()


## The staff entry of its data that is the staff `staff` on hand `at` in the phase `phase` (-1: before
## the first): the entry of the latest phase up to that one that has staffs (a phase with none keeps
## the staffs before it, and a phase's staffs take the hands in the same order), else its own; null
## when the staff on that hand is not that entry's (one it took off the ground). What says what a
## staff it holds is for (`StaffCards.uses`). `own`: the staffs it came with (`Actor.own_staffs`).
func entry_of(at: int, staff: StaffBase, phase: int = -1, own: Array[StaffCards] = staffs) -> StaffCards:
	if at < 0 or staff == null:
		return null
	return entry_in(entries_in(phase, own), at, staff)


## `staffs` and its `elite_staff`: what an elite that holds that came with. The same list each time.
func elite_staffs() -> Array[StaffCards]:
	if _elite_staffs.is_empty() and elite_staff != null:
		_elite_staffs.assign(staffs + ([elite_staff] as Array[StaffCards]))
	return _elite_staffs


## The entry of the list `entries` whose staff is `staff`, on hand `at`: that hand's own first, else the
## one an attack took up, in a list longer than its hands (`AttackPlan`); null for a staff that is no entry's.
static func entry_in(entries: Array[StaffCards], at: int, staff: StaffBase) -> StaffCards:
	if at >= 0 and at < entries.size() and entries[at] != null and entries[at].staff == staff:
		return entries[at]
	for index in entries.size() if entries.size() > MAX_STAFFS else 0:
		if entries[index] != null and entries[index].staff == staff:
			return entries[index]
	return null


## The list of staffs it plays with in phase `phase` (-1: before any): the last begun phase's that has
## staffs, else its own (`own`, `Actor.own_staffs`).
func entries_in(phase: int = -1, own: Array[StaffCards] = staffs) -> Array[StaffCards]:
	for index in range(mini(phase, phases.size() - 1), -1, -1):
		if phases[index] != null and not phases[index].staffs.is_empty():
			return phases[index].staffs
	return own


## What is wrong with the enemy's data, one line each (empty when it is fine): too many staffs,
## a staff entry's problems, a phase without a condition or with too many staffs, its stats' or a
## phase's stats' problems (`ActorStats.problems`), a phase's props' (`PhaseProps.problems`) and adds' problems (`EnemyAdds.problems`:
## whether the enemy is in the registry is `Registry`'s to know, checked by the enemy data's test), a
## health per player that is not a number, a cost below 1, a depth below 0, a biome twice, or a
## phase that bursts (`EnemyPhase.bursts`) but is not the last, leaves nothing that stays or names waves.
func problems() -> PackedStringArray:
	var found: PackedStringArray = StaffCards.list_problems(String(id), staffs, _most_staffs(profile))
	if elite_staff != null:
		# On a hand of its own, always (an attack's longer list has none to spare).
		found.append_array(StaffCards.list_problems("%s as an elite" % id, elite_staffs(), MAX_STAFFS))
		if not phases.is_empty():
			found.append("%s: it has phases, whose staffs leave no room for an elite_staff." % id)
	if stats != null:
		for line: String in stats.problems():
			found.append("%s: stats: %s" % [id, line])
	if profile != null:
		for line: String in profile.relic_plan_problems(relics) + profile.place_problems(move_speed) + profile.attack_plan_problems(staffs, MAX_STAFFS):
			found.append("%s: %s" % [id, line])
	if profiles().any(func(one: AIProfile) -> bool: return one.burrows_any()):
		if move_speed <= 0.0:
			found.append("%s: an attack of it goes under at a door, but it does not walk to one." % id)
		if not profiles().any(func(one: AIProfile) -> bool: return one.digs_any()):
			found.append("%s: an attack of it goes under the ground, but none digs a door." % id)
	if move_speed > 0.0:
		# Only a body that does not walk hops (gameplay/ai/README.md, "Moves"): on one that walks
		# the use would never be asked, and a staff for nothing else would never be pressed.
		for at in staffs.size():
			if staffs[at] != null and staffs[at].uses.has(StaffUses.HOP):
				found.append("%s: staff %d is for %s, but it walks (move_speed %s); only a body of move_speed 0 hops." % [id, at, StaffUses.HOP, move_speed])
	if music != null:
		found.append_array(music.problems(String(id)))
	if boss_intro != null:
		found.append_array(boss_intro.problems(String(id)))
	for k in death_props.size():
		for line: String in (death_props[k].problems() if death_props[k] != null else PackedStringArray(["empty."])):
			found.append("%s: death_props %d: %s" % [id, k, line])
		if death_props[k] != null and death_props[k].every > 0.0:
			found.append("%s: death_props %d: every %s, but nobody is left to end it." % [id, k, death_props[k].every])
	if entrance != null:
		found.append_array(entrance.problems(String(id)))
		if not boss:
			found.append("%s: it has an entrance but is no boss; a foe has a spawn_style." % id)
	if not partners.is_empty() and (not boss or entrance != null or burial != null or partners.has(id)):
		found.append("%s: it has partners, so it is a boss, with no entrance and no burial, and none of them is itself." % id)
	if burial != null:
		found.append_array(burial.problems(String(id)))
		if not boss:
			found.append("%s: it has a burial but is no boss." % id)
		if phases.any(func(phase: EnemyPhase) -> bool: return phase != null and phase.bursts):
			found.append("%s: it has a burial but bursts into pieces: nothing is left to bury." % id)
	if shatter != null:
		if not boss:
			found.append("%s: it has a shatter but is no boss." % id)
		for problem: String in shatter.problems():
			found.append("%s: its shatter: %s" % [id, problem])
	if not is_finite(health_per_player) or health_per_player < 0.0:
		found.append("%s: its health_per_player is %s; 0 or more." % [id, health_per_player])
	if cost < 1:
		found.append("%s: its cost is %d; at least 1." % [id, cost])
	if most_in_room < 0:
		found.append("%s: its most_in_room is %d; at least 0 (no limit)." % [id, most_in_room])
	if min_depth < 0:
		found.append("%s: its min_depth is %d; at least 0." % [id, min_depth])
	if is_mini_boss() and not boss:
		found.append("%s: a mini boss (stagger mini_boss) stands at once with its health bar, as a boss does: set boss." % id)
	if is_mini_boss() and biomes.is_empty():
		found.append("%s: a mini boss names no biome, so no lair ever picks it: set biomes." % id)
	for at in biomes.size():
		if biomes.find(biomes[at]) != at:
			found.append("%s: biome '%s' twice." % [id, biomes[at]])
	for at in phases.size():
		var phase: EnemyPhase = phases[at]
		if phase == null:
			found.append("%s: phase %d is empty." % [id, at])
			continue
		for line: String in phase.wait_problems():
			found.append("%s: phase %d: %s" % [id, at, line])
		if not phase.has_condition():
			found.append("%s: phase %d has no condition (health_below, after_seconds or partner_falls)." % [id, at])
		if phase.stats != null:
			for line: String in phase.stats.problems():
				found.append("%s: phase %d stats: %s" % [id, at, line])
		if phase.profile != null:
			found.append_array(_loose_staffs(at, phase.profile))
			for line: String in phase.profile.relic_plan_problems(relics) + phase.profile.place_problems(move_speed) + phase.profile.attack_plan_problems(entries_in(at), MAX_STAFFS, phase.circle_staffs()):
				found.append("%s: phase %d: %s" % [id, at, line])
		if phase.adds.size() > Phases.ADDS_MOST:
			found.append("%s: phase %d has %d adds entries; at most %d." % [id, at, phase.adds.size(), Phases.ADDS_MOST])
		for k in phase.adds.size():
			if phase.adds[k] == null:
				found.append("%s: phase %d adds %d are empty." % [id, at, k])
				continue
			for line: String in phase.adds[k].problems():
				found.append("%s: phase %d adds %d: %s" % [id, at, k, line])
		for k in phase.tides.size():
			for line: String in (phase.tides[k].problems("tide %d" % k) if phase.tides[k] != null else PackedStringArray(["tide %d is empty." % k])):
				found.append("%s: phase %d: %s" % [id, at, line])
		if phase.look != null and phase.look.shatter != null:
			for line: String in phase.look.shatter.problems():
				found.append("%s: phase %d's shots breaking: %s" % [id, at, line])
			if not phase.clears_air:
				found.append("%s: phase %d breaks its shots and does not clear the air." % [id, at])
		for line: String in (phase.breaks.problems() if phase.breaks != null else PackedStringArray()):
			found.append("%s: phase %d's floor: %s" % [id, at, line])
		for k in phase.props.size():
			for line: String in (phase.props[k].problems() if phase.props[k] != null else PackedStringArray(["empty."])):
				found.append("%s: phase %d props %d: %s" % [id, at, k, line])
		if phase.bursts and at != phases.size() - 1:
			found.append("%s: phase %d bursts, but phases come after it; only the last phase may burst." % [id, at])
		if phase.bursts and not phase.bursts_into_any():
			found.append("%s: phase %d bursts into nothing: give it an adds entry that stays, with a count." % [id, at])
		if phase.bursts:
			for entry: EnemyAdds in phase.adds:
				if entry != null and entry.has_waves():
					found.append("%s: phase %d bursts, so its adds '%s' never call waves (the body is gone); take the waves out." % [id, at, entry.enemy])
				if entry != null and (entry.gap > 0.0 or entry.wait > 0.0 or entry.least_players > 1 or entry.circles() or entry.lends != &""):
					found.append("%s: phase %d bursts, so its adds '%s' stand at once and have no caller, however few play: no gap, wait, least_players, circle or lends." % [id, at, entry.enemy])
		for line: String in phase.hold_problems():
			found.append("%s: phase %d: %s" % [id, at, line])
		var most: int = _most_staffs(phase.profile)
		if phase.staffs.size() > most:
			found.append("%s: phase %d has %d staffs; at most %d." % [id, at, phase.staffs.size(), most])
		for k in phase.staffs.size():
			if phase.staffs[k] == null:
				found.append("%s: phase %d staff %d is empty." % [id, at, k])
				continue
			for line: String in phase.staffs[k].problems():
				found.append("%s: phase %d staff %d: %s" % [id, at, k, line])
	return found


## The most staffs a list may have beside `by`, the profile that plays them.
static func _most_staffs(by: AIProfile) -> int:
	return MAX_LISTED if by != null and not by.attack_plans.is_empty() else MAX_STAFFS


## The staffs the attacks of phase `at` (its `later` profile) have that its body holds before then with attacks of
## its own that do not: a behaviour would cast them till then, in no attack. Such a staff comes with its phase.
func _loose_staffs(at: int, later: AIProfile) -> PackedStringArray:
	var found := PackedStringArray()
	if profile == null or profile.attack_plans.is_empty():
		return found
	var then: Array[StaffCards] = entries_in(at)
	for n in staffs.size():
		var there: int = then.find(staffs[n])
		if profile.planned_staffs() & (1 << n) == 0 and there >= 0 and later.planned_staffs() & (1 << there) != 0:
			found.append("%s: staff %d is in the attacks of phase %d but in none before it, so it is cast by itself till then: list it in the phase's staffs only." % [id, n, at])
	return found
