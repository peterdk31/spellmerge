class_name StaffBase
extends Resource
## A staff (docs/milestones/M2-staffs.md, "Staffs"): a row of card slots and the numbers of
## how it casts, and its look (living staffs H3, docs/milestones/M2-living-staffs.md): the head a
## player's floating body shows while it is on this staff, where its tip is, and the personality
## (face style and resting brows) that comes with it. Every player holds four, one per button. A staff is a `.tres` in its own
## folder under `content/wizard/staffs/`; the registry finds it under `wizard` by `id`.
## Which cards sit in the slots is the player's, not the staff's: a staff is shared,
## read-only data, like a card. The mana a staff holds now is its holder's (`Caster.mana_of`);
## the staff sets the pool's size and regen.

## Unique name, also the folder name.
@export var id: StringName = &""
## Name shown in the builder.
@export var display_name: String = ""
## Number of card slots.
@export var slots: int = 4
## Carriers one cast wants (the group size before multicast cards add to it).
@export var draw: int = 1
## Seconds every cast of this staff winds up before it leaves, on top of its cards' (an enemy's
## telegraph; docs/milestones/cast-timing.md).
@export var wind_up: float = 0.0
## The cue a cast of this staff plays while it winds up (`CueBase`, content/cues; props W6: a
## barrel's fuse), in place of its carrier card's `wind_cue`; empty: the card's (a tree's slam staff
## winds up with the slam's).
@export var wind_cue: StringName = &""
## Cues of this staff's own moments (boss plan OB15; `CueBase`, content/cues; empty: none), each
## played besides what its cards show, so a boss's Sweep sounds as only it does while the dash card
## stays everyone's: `cast_cue` as a cast of it leaves (`cast_left`: from where the caster holds it,
## along its aim), `move_cue` as each move of it sets off (`carrier_shown` of a carrier that runs its
## caster along, `CarrierTraits.TRAVEL`: a dash, a payload's dash too; its `held` parts last
## until that move ends, `carrier_ended`, as a `stream` part does) and `wall_cue` where a
## move of it is stopped by a wall (`caster_move_finished` walled, boss plan OB12). Feel plays them
## (drawn only).
@export var cast_cue: StringName = &""
## Rests after its row as a sleeper (`cooldown`; the Favourite's 3 seconds): its head sinks and its eyes shut, and it
## wakes as it is ready again (`StaffNap`), with a cue of each (empty: silent). Drawn only: the rest is the cooldown's.
@export var nods_off: bool = false
@export var nod_cue: StringName = &""
@export var wake_cue: StringName = &""
## How far ahead along the aim `cast_cue` plays (px): where a blow that strikes ahead lands.
@export_range(0.0, 200.0, 1.0) var cast_cue_ahead: float = 0.0
@export var move_cue: StringName = &""
@export var wall_cue: StringName = &""
## Seconds the staff waits after the last cast of its cycle, after that cast's wind-down, before
## it starts over (docs/milestones/cast-timing.md).
@export var cooldown: float = 0.5
## Seconds a body that enters play holding this staff waits before its first cast of it (boss plan
## OB14: the Big Sweep is not a boss's first move); 0: ready at once. A boss's phase's staffs start
## ready whatever this is (`Caster.replace_staffs`).
@export var first_wait: float = 0.0
## Degrees a shot may leave off its line, either side, at random (seeded per cast); 0 aims true.
## The carriers of a multicast leave along one aim, so only this sets them apart.
@export var spread: float = 0.0
## The staff's own mana pool, full when its holder enters play, and the mana it gets back a
## second (owner, 2026-11-01: every staff has its own pool; a cast of this staff pays from it
## alone, its sustained cards hold part of it, siphon on its shots refills it).
@export var max_mana: float = 100.0
@export var mana_regen: float = 10.0
## Every second cast's circling spells (Orbit) go round the other way: the first cast turns as the card
## does, the next back, and so on. For an enemy's staff, whose telegraph shows which way
## (`gameplay/feel/lanes.gd`); off, every cast turns as the card does.
@export var orbit_turns_back: bool = false
## How far each cast's ring (Nova) stands turned on from the last one's, as a share of the gap between two
## of its ways. The default never lines two casts up; a small step makes rings in quick succession the
## arms of a turning wheel, and one below 0 turns it the other way.
@export var ring_turn: float = SpellLimits.RING_STEP
## Held on, it pours: only a new press winds the staff up (`wind_up`), and the casts that follow on from it
## leave as the staff is ready again, so an enemy's stream is warned of once, before it starts. Its cards'
## own wind-up stays.
@export var pours: bool = false
## What every spell cast from it deals, as a factor (the owner, 2026-12-07: "a per staff base
## damage"): applied as the staff is compiled, beside each card's own factors (`StaffCompiler`), so
## a hit, its blast, zap, echo and heal all follow it. 1 as the cards say. No cap but above 0
## (`ranges()`); the rolls of biome 1 keep it within 0.5 to 2 (content/staff_rolls).
@export var damage_mult: float = 1.0
## How much more every spell cast from it deals for each of its slots with no card in it, as a share (the owner's Good
## Leg: 0.25), beside `damage_mult`: known as the staff is compiled, so a card put in or taken out tells at once.
@export_range(0.0, 2.0, 0.01) var empty_slot_damage: float = 0.0
## A staff that copies (`SigilBase.copies`): what one cast of the spell it copied may take of one body at the most, in
## points of its health, and so that the spell is fair to those it was copied from (`CopyRules`: cards that are no
## foe's to cast left out, so many shots, so fast). 0: it casts what it copied as the cards say.
@export_range(0.0, 100.0) var copies_at_most: float = 0.0
## Seconds a spell it copied stays on it at least, so there is time to see which one it is.
@export_range(1.0, 10.0) var copies_for: float = 1.0
## Its shots are clods of earth (a spade's): brown, with grass on them, breaking as they land. A look only, and a card
## that infuses them still colours them; with void in them they are balls of black smoke, a violet rim round each and an
## ember in it (a snuffer's), with fire in them the flames of candles, streaming out behind (what the snuffer took).
@export var throws_clods: bool = false
## Its shots are orbs (the Wizard's): a clear body as big as what it hits with, a bright core in it and a dark rim round
## it, so a room full of them is read at a glance; with void in them a star of four points. A look only: what its
## modifiers give off is left out, an element still colours them.
@export var throws_orbs: bool = false
## Its orbs are clipped leaves (the Shears'): a leaf that turns as it flies, across its narrow way as wide as an orb, a pale edge
## and a dark rim round it so that it never passes for a hedge's own. With `throws_orbs`; an infused shot stays an orb.
@export var throws_leaves: bool = false
## Its orbs are fish (the Fishing Rod's), silver or coral: each swims the way it flies, its back up, a dark rim round it,
## and drips. With `throws_orbs`, not with `throws_leaves`; an infused shot stays an orb.
@export_enum("none", "silver", "coral") var throws_fish: int = 0
## Its hits hurt what its holder dug itself too (`Health.spared_by`), which the holder's others spare.
@export var breaks_own: bool = false
## Its hits hurt neither its holder nor the props of the room: they end there and take nothing. For a pattern that goes
## on for long (`AttackPlan.stays`), which would else wear both down by itself.
@export var spares_own: bool = false
## What it casts is weather, not its holder's lightning: standing apart (`AttackPlan.stays`) by a body the storm charges
## (`SkyCall`), no prop takes it, no feather stands for it (`ShedFeather`) and that body's fences go on.
@export var rains: bool = false
## Its hits are as its own numbers say wherever its holder is met: no place of a run makes them harder (`PlaceHarm`),
## as `EnemyBase.own_harm` does for a body's every hit. For the one attack made as strong as it may be.
@export var own_harm: bool = false
## Its hits cut what can be cut (`PropTrigger.When.CUT`: a garden hedge), whatever they hurt. Only a staff that says so
## does, so no card and no other body cuts anything.
@export var cuts: bool = false
## Its cast cue is its hammers' landing (a body that strikes with itself): their card's own end cue is not played.
@export var lands_itself: bool = false
## Its swings are two blades that shut (shears): each strikes only the wedge between them as they stand open
## (`SpellLimits.SNIP_ARC` degrees at most), its warning is that wedge, and it is drawn as two edges that meet.
@export var snips: bool = false
## A hammer it swings (`CarrierHammer`) strikes along its whole length, from its hand to its head: whoever stands
## close is hit by the shaft (a staff that is its own hammer).
@export var strikes_along: bool = false
## What its hammer strikes is thrown back over its hand, not outward from where it lands (a staff that whips up from
## under somebody).
@export var flings_over: bool = false

## The body while this staff is shown (a player's floating staff): a sheet of 48x48 frames, one
## column per direction (16, clockwise from pointing right), one row per ramp (the player
## colour, 0-3), the grip at (24, 27) of each frame. A sheet drawn at 2x detail (`head@2x.png`,
## ArtDetail) has 96x96 frames, the grip at (48, 54), and is drawn at half its size. None: the body
## keeps its own look.
@export var head: Texture2D = null
## Pixels from the grip to where shots leave, along the aim; 0 keeps the actor's own reach.
@export var tip: float = 0.0
## Pixels the drawn staff runs on behind the grip, against the aim, to its lower end (every head
## sheet's shaft today: 9-10 px). A moment over the whole staff (the swap's cue, S6 item 9) covers
## it from there to the tip.
@export var butt: float = 10.0
## The personality: the face's eye style and resting brows (gameplay/actor/face.gd, Face.Style and
## Face.Mood, in that order).
@export_enum("cheer", "eager", "sleepy", "stern", "stray", "stray_one") var face_style: int = 0
@export_enum("neutral", "raised", "angry", "furious", "worried") var resting_mood: int = 0
## Face sheets of its own (`FaceArt`, in its folder), worn while it is shown, in place of the shared
## eyes' `face_style` row and brows (a head redrawn at 2x detail wears eyes drawn as finely: the
## curl's). None: the shared sheets. Its `face_style` still sets the face's habits.
@export var face: FaceArt = null

## How far from the grip along the staff its face sits, on a head of its own (px; the Favourite's, in its curl): the
## face goes where that head goes and stays level. 0: it floats beside the staff, as every other's.
@export_range(0.0, 32.0, 0.1) var face_at: float = 0.0
## Its sheet as it is shown where no face is drawn over it (menus, the ground, a plinth): with its eyes on it for a
## staff whose face rides its head (`face_at`), its glass full for one that shows its mana (`store`). None: `head`.
@export var still: Texture2D = null

## The deed (`DeedRule`) that must be done on the save before this staff can be found (empty: none). A staff with one is
## no roll's head: it lies in chests by itself, where a fabled staff would (`StaffFinds`), and is fabled.
@export var deed: StringName = &""

## Its rarity tier of its own (`LootTier`), whatever its numbers trade; -1: from its numbers (`StaffRoll.tier_of`).
@export_range(-1, 4) var rarity: int = -1

## A unique staff: it is what it was found as, and cannot be upgraded (the owner, 2027-01-01).
@export var unique: bool = false
## The boss (an id of content/bosses) whose fall hangs it straight on the save's rack, where it has a hook of its own (the
## owner, 2027-01-01: "Straight home"): no boss leaves it in a pick. Empty: it is found as others are.
@export var home_from: StringName = &""
## The cards it has built in (docs/milestones/kept-staffs.md, "Unique staffs"): every spell it casts has them, in no
## slot and free of mana but for the shots they add, and nobody takes them out. Read by the compiler as a relic's are (`StaffCompiler`).
@export var built_in: Array[CardGraft] = []

## The mana in the glass of its head (`StaffStore`, which says how the sheet is laid out): its holder's look fills the
## glass as high as the staff has mana left. Its `head` is drawn with the glass empty, its `still` with it full.
## None: it has no glass.
@export var store: Texture2D = null
## How far from the grip along the staff the glass's middle is (px).
@export_range(0.0, 32.0, 0.1) var store_at: float = 0.0

## Drawn only (core/sim/README.md, "Steps"): a staff made in the game is walked with the state, and its
## face sheets are no part of it (the state hash and snapshots never read them).
const VIEW: Array[StringName] = [&"face", &"store"]


## Its sheet for a picture of it with no face drawn over it (`still`).
func still_head() -> Texture2D:
	return still if still != null else head


## Its sheet for a body that wears a face but shows no mana (a soul of it, a wisp): the glass of one that has one full.
func worn_head() -> Texture2D:
	return still_head() if store != null else head


## The name shown: its own, else its id (items I6: a staff lying on the ground).
func shown_name() -> String:
	return display_name if display_name != "" else String(id)


## The least damage factor a staff may have: above 0, as small as a factor is worth writing.
const DAMAGE_LEAST: float = 0.01


## The allowed range of each number field, as {field name: Vector2(min, max)}, both ends
## included, the same shape as `SpellComponent.ranges()`.
func ranges() -> Dictionary:
	return {
		"slots": Vector2(1, 64),
		"draw": Vector2(1, 4),
		"wind_up": Vector2(0.0, 2.0),
		"cooldown": Vector2(0.0, 60.0),
		"first_wait": Vector2(0.0, 60.0),
		"spread": Vector2(0.0, 45.0),
		"ring_turn": Vector2(-1.0, 1.0),
		"tip": Vector2(0.0, 32.0),
		"max_mana": Vector2(0.0, 1000000.0),
		"mana_regen": Vector2(0.0, 1000000.0),
		# Above 0, with no cap in practice (the owner, 2026-12-07: "no limit").
		"damage_mult": Vector2(DAMAGE_LEAST, 1000000.0),
	}


## Which way each number of `ranges()` is better (items I7: the inventory's arrows between two
## staffs): 1 when more is better, -1 when less is, 0 when neither (a look, not a strength).
## `tests/core/test_staff_base.gd` checks it names every number `ranges()` does.
const BETTER: Dictionary = {
	"slots": 1, "draw": 1, "wind_up": -1, "cooldown": -1, "first_wait": -1, "spread": -1, "ring_turn": 0, "tip": 0, "max_mana": 1, "mana_regen": 1, "damage_mult": 1,
}


## Whether staff `other`'s `field` (one of `ranges()`) is better than this staff's: 1 better, -1
## worse, 0 the same or neither way (`BETTER`).
func compared(other: StaffBase, field: String) -> int:
	var a: float = float(get(field))
	var b: float = float(other.get(field))
	if is_equal_approx(a, b):
		return 0
	return int(BETTER.get(field, 0)) * (1 if b > a else -1)


## One line per field whose value is outside ranges(), as "field: value is outside
## [min, max]". Empty when every number is in range.
func range_problems() -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var limits: Dictionary = ranges()
	for field: String in limits:
		var bounds: Vector2 = limits[field]
		var value: float = float(get(field))
		if is_nan(value) or value < bounds.x or value > bounds.y:
			problems.append("%s: %s is outside [%s, %s]" % [field, str(get(field)), str(bounds.x), str(bounds.y)])
	return problems
