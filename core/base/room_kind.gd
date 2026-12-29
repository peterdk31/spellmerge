class_name RoomKind
extends Resource
## A kind of room a run's map places (run generation RG1, docs/milestones/run-generation.md, "The
## model"): what a room of that kind is for the game, how it is filled and what ends it. One file
## per kind, `content/room_kinds/<id>.tres`, found by the registry under `room_kinds`; a room template
## says which kinds it can host (`RoomBase.kinds`) and a run's map rules where each kind may stand
## (`KindRule`). Today: `fight`, `boss`, `start` (a biome's start room) and connected biomes CB11's
## special rooms (`shop`, `fountain`, `treasure`, `secret`, `challenge`), run loop RL6b's
## `spellmerger`, the mini boss's `lair` (2026-12-08) and open-world OW6's `puzzle`. A new kind is a
## new file, and a new way of filling or of entering is engine work (one more of `FILLS` or `DOORS`,
## and the behaviour it names), never a change to the generator.

## How a room of the kind is filled: an enemy budget spent on the biome's enemy pool (`RunContent.enemy_pool`).
const FILL_ENEMIES: StringName = &"enemies"
## How a room of the kind is filled: one boss of the biome's boss pool (`RunContent.boss_pool`).
const FILL_BOSS: StringName = &"boss"
## How a room of the kind is filled: with nothing, a safe room (a biome's start room, connected
## biomes CB5; a treasure room and a secret room, CB11, whose clear on entering rolls
## each player's reward from the kind's `rewards`).
const FILL_NONE: StringName = &"none"
## How a room of the kind is filled: as `FILL_ENEMIES`, every enemy an elite (a challenge room,
## connected biomes CB11, decision 23: more health, one extra card from the biome's
## `MapRules.elite_cards`, an outline).
const FILL_ELITES: StringName = &"elites"
## How a room of the kind is filled: a shop's shelf (decision 19), one of each item rolled from the
## kind's `shelf` table, each bought (A) by the first wizard at it with its price in their own coins
## (the Rewards area's; coins are an inventory item).
const FILL_SHOP: StringName = &"shop"
## How a room of the kind is filled: a fountain (decision 20), a shared pool of healing that every
## hurt wizard standing in it draws on until it runs dry (the Rewards area's).
const FILL_FOUNTAIN: StringName = &"fountain"
## How a room of the kind is filled: a Spellmerger's stone at its middle (docs/milestones/run-loop.md,
## RL6b, decision 4), where each wizard merges two copies of a card into one a level up, for coins
## (the Rewards area's). No foes.
const FILL_MERGER: StringName = &"merger"
## How a room of the kind is filled: one mini boss of the biome's mini boss pool
## (`RunContent.mini_boss_pool`: the enemies whose `stagger` is `mini_boss`), scaled as a boss is (the
## owner, 2026-12-08: the mini boss lair). Its fight seals the room as any fight does, and ends when
## the mini boss and all it brought are down.
const FILL_MINI_BOSS: StringName = &"mini_boss"
## How a room of the kind is filled: one puzzle in its template's puzzle zone, rolled by the kind's
## `puzzle` rules (open-world OW6, the owner, 2026-12-10: a beam and mirrors, a rune grid; Flow's
## `PuzzleRooms`). No foes, never sealed; it is cleared when its puzzle is solved (`END_SOLVED`), and
## its clear rolls each player's reward from the kind's `rewards`.
const FILL_PUZZLE: StringName = &"puzzle"
## How a room of the kind is filled: the Magician's stage and one of his tricks, of the kind's `tricks`
## (docs/milestones/magician.md; Flow's `TrickRooms`). No enemies, never sealed; it is cleared when the
## trick is over (`END_TRICK`), which pays each player by how they did (`trick_rewards_due`).
const FILL_TRICK: StringName = &"trick"
## Every way of filling the game knows.
const FILLS: Array[StringName] = [FILL_ENEMIES, FILL_BOSS, FILL_NONE, FILL_ELITES, FILL_SHOP, FILL_FOUNTAIN, FILL_MERGER, FILL_MINI_BOSS, FILL_PUZZLE, FILL_TRICK]
## What ends a room of the kind: every enemy in it down.
const END_ENEMIES_DOWN: StringName = &"enemies_down"
## What ends a room of the kind: its puzzle solved (`FILL_PUZZLE`).
const END_SOLVED: StringName = &"solved"
## What ends a room of the kind: its trick played (`FILL_TRICK`).
const END_TRICK: StringName = &"trick"
## The fills a kind may hold besides its own (`holds`): a shop's shelf, a fountain's pool (the rest
## room's campfire) and a Spellmerger's stone, the fills a room is opened for as it is first entered.
const SPECIAL_FILLS: Array[StringName] = [FILL_SHOP, FILL_FOUNTAIN, FILL_MERGER]
## Every way of ending the game knows.
const ENDS: Array[StringName] = [END_ENEMIES_DOWN, END_SOLVED, END_TRICK]
## How a room of the kind is entered in a biome (connected biomes CB7, decisions 23 and 25): freely
## (none: its mouths open as any room's).
const DOOR_NONE: StringName = &""
## By a gather door (a challenge room, decision 23): its mouths stay shut until every standing wizard
## is at one of them (on its bridge); then it opens and they come in together, onto its player spawns.
const DOOR_GATHER: StringName = &"gather"
## By the gate (the boss's room, decision 25): a gather door that also stays shut while any sealed
## fight holds a wizard, downed or standing; when it opens everyone comes, downed or far away.
const DOOR_GATE: StringName = &"gate"
## By a secret (a secret room, CB11, decision 22): reached by a hidden way (a hidden bridge, a seam, a
## rune; `MapRules.secret_ways`), behind a cracked rock that opens it (a gate by rule since open-world
## OW4: `MapRules.gates` puts a sure rock before every such kind, `GateRule.GATE_ROCK`). A key door is
## no kind's door any more: it is a gate by rule too (`GateRule.GATE_KEY`).
const DOOR_SECRET: StringName = &"secret"
## Not a kind's door: the name the view is told the portal home by (`gather_door_shown`, CB7).
const DOOR_PORTAL_HOME: StringName = &"portal"
## Every way in the game knows.
const DOORS: Array[StringName] = [DOOR_NONE, DOOR_GATHER, DOOR_GATE, DOOR_SECRET]
## The layout metadata a biome's laid room may carry its kind's id under (`room_built`'s layout;
## connected biomes CB12): what the view reads a room's kind by. Without it the view takes the first
## kind its template hosts (`RoomBase.kinds`).
const LAYOUT_META: StringName = &"room_kind"

## Unique name of the kind, also its file name; room templates and kind rules name it by this.
@export var id: StringName = &""
## Its name for people (an exit shows what lies behind it, the run's map); empty: its id in words.
@export var display_name: String = ""
## How a room of the kind is filled (one of `FILLS`).
@export var fill: StringName = FILL_ENEMIES
## A mini boss's room (`FILL_MINI_BOSS`) that takes the biome's own mini boss before one that stands in
## (`EnemyBase.home_biome`; the owner, 2026-12-24: the room halfway through a chamber run's level).
## False: any that fights in the biome, by chance (the lair). Read for no other fill.
@export var home_first: bool = false
## What ends a room of the kind (one of `ENDS`).
@export var ends: StringName = END_ENEMIES_DOWN
## How a room of the kind is entered in a biome (one of `DOORS`; connected biomes CB7). A row run
## reads none of it.
@export var door: StringName = DOOR_NONE
## True when a room of the kind, cleared, opens the portal home (connected biomes CB7, decision 7):
## a gather door in it that ends the run, back to the hub, once every standing wizard is in it.
@export var portal_home: bool = false
## The kind whose room templates a room of the kind stands in (docs/milestones/chamber-runs.md,
## "Rewards"): a chamber run's `chamber_*` kinds are fights told apart by their reward, so they stand in
## the `fight` templates with no template naming them; a place's earlier bosses (`boss_first`,
## `boss_second`) stand in the `boss` halls (`RunContent.host_kind`), but where a biome holds a room that lists the
## kind itself (`MapRules.hosted_by`: the castle's front hall). Empty: the templates that list the kind itself (`RoomBase.kinds`).
@export var hosted_as: StringName = &""
## The chest table (`RewardTable` id, content/rewards) a room of the kind rolls each player's chest
## from as it is cleared (connected biomes CB11; decision 16, rule 3; docs/milestones/run-loop.md,
## RL3b): a treasure room's `treasure`, the boss's `boss`, ... Empty: its clear rewards nobody (the
## start room, a shop, an ordinary fight, whose foes' drops are its reward).
@export var rewards: StringName = &""
## True where each player picks a staff beside that chest (the owner, 2026-12-29, of a boss: "Everyone picks 1 of
## 3, empty"; `BossStaffs`), but where the run ends in the room.
@export var staff_pick: bool = false
## The Runedust a cleared room of the kind offers each seat at its rune shrine, beside two power
## rewards from its `rewards` table (meta progression MP5c, docs/milestones/meta-progression.md, "Where
## it comes from", 1: the Rune Hollow's 20), in the first biome of the world: grown by
## `MetaRules.dust_per_biome_bp` for each biome deeper, then scaled as every shrine's pile is
## (`MetaRules.shrine_pile`: the Rewards area's `RuneShrines.pile_for`, then the seat's streak as it is
## shown and taken). 0: no shrine, a chest as before.
@export_range(0, 1000) var dust: int = 0
## What a room of the kind holds besides its fill (open-world OW11, the owner, 2026-12-11: the rest
## room's campfire, a fountain's pool), each one of `SPECIAL_FILLS`, laid as in a room of that fill (its
## template's zones: `SpecialPlaces`) and kept by the Rewards area as any such room's. Its own
## `fill` stays what fills it (the rest room's `none`: no foes). Empty: nothing more.
@export var holds: Array[StringName] = []
## A shop's shelf (`FILL_SHOP`, or a kind that `holds` one): the reward table its items are rolled
## from, each line's `price` what it costs. Read for no other fill.
@export var shelf: StringName = &""
## A puzzle room's difficulty (`FILL_PUZZLE`; open-world OW6): how its puzzles are rolled. Read for no
## other fill.
@export var puzzle: PuzzleRules = null
## The tricks played in it (`FILL_TRICK`), `TrickBase` ids (content/tricks): a run's first such room has one of
## them by the run's seed, a further one the next. Read for no other fill.
@export var tricks: Array[StringName] = []
## In what share of the runs whose levels list the kind one of them keeps its line, picked by the run's
## seed (`RunDefinition.for_sim`); it stands there if the map has a place for it. The Magician, met now
## and then. Only for a kind every map can do without. 0: every level's own rules say.
@export_range(0.0, 1.0) var run_share: float = 0.0
## The run stat (`RunStats`) that, above 0, puts every room of the kind on the party's map from a
## biome's start (meta progression MP14: a special room's `special_reveal`, the perk Cartographer; the
## Rune Hollow's `hollow_reveal`, the perk Dowsing Rod). Read by Flow as the biome is laid. Empty: the
## kind is seen only as the map reveals rooms near those entered.
@export var shown_by: StringName = &""

@export_group("Look and sound")
## What a room of the kind brings to how it looks and sounds (connected biomes CB12, decision 30;
## drawn and heard only, nothing in the game reads it). Each is optional: unset, the room's own.
## Its air: the bed and accents heard while the music follows a room of the kind, in place of the
## room's own (`RoomBase.ambience`).
@export var air: Ambience = null
## Its music: played while the music follows a room of the kind, in place of the room's own
## (`RoomBase.music`; a living boss's still comes first).
@export var music: MusicTrack = null
## Its light: the palette material (docs/STYLE.md) the mouths into a room of the kind shimmer in, and
## its seals' runes glow in (empty: the spark's), and that its room's own light is tinted toward
## (`light_tint`; CB12b).
@export var light: StringName = &""
## How far a room of the kind's own light takes on its light's colour (connected biomes CB12b): 0 not
## at all, 1 wholly. Its dark and every light falling in it lean toward the light's base shade by this
## share (the spell light's apply pass, `gameplay/feel/room_tints.gd`); read only while dynamic
## lighting is on.
@export_range(0.0, LIGHT_TINT_MOST, 0.01) var light_tint: float = 0.0
## Its air motes (connected biomes CB12b): what drifts in a room of the kind's air besides its
## template's (`RoomBase.air`), given off over that room alone (`gameplay/feel/kind_air.gd`), as a
## room's air is (its `rate` for every `RoomBase.AIR_AREA` of the room in view). Null: none.
@export var air_motes: MoteSource = null
## Its symbol (connected biomes CB9): what a bridge's mouth into a room of the kind tells of what lies
## behind it, and what the held map shows on the room. A picture of SYMBOL_SIDE rows of SYMBOL_SIDE
## pixels as text, a row a line: `#` its light's lit shade, `+` its base shade, `.` none (drawn with a
## dark edge round its pixels). Empty: nothing is told (a room meant to be found, a secret one).
@export_multiline var symbol: String = ""
## Its icon: what a chamber run's door into a room of the kind shows, and its Y map: a picture on the
## icons' sheet (tools/kind_icon_art.py). Every kind a chamber run can lay has one
## (`tests/content/room_kinds/test_kind_icons.gd`); null: a kind only a world run lays.
@export var icon: Texture2D = null
## Its icon says itself that there is a fight (a boss's skull): its door's sign wears no mark of one.
@export var icon_shows_fight: bool = false

## The most `light_tint` may be: a room keeps its own colours under its kind's light.
const LIGHT_TINT_MOST: float = 0.5
## A symbol's side, in pixels.
const SYMBOL_SIDE: int = 7
## A symbol pixel's values (`symbol_pixels`).
const SYMBOL_NONE: int = 0
const SYMBOL_BASE: int = 1
const SYMBOL_LIT: int = 2


## True when a room of the kind is filled with enemies, elites or not (a fight, a challenge room).
func fills_with_enemies() -> bool:
	return fill == FILL_ENEMIES or fill == FILL_ELITES


## True when a room of the kind holds a fight that clears it (enemies, elites, a boss, a mini boss).
func holds_fight() -> bool:
	return fills_with_enemies() or fill == FILL_BOSS or fill == FILL_MINI_BOSS


## The special fills a room of the kind is opened with as it is first entered, in order: its own
## fill when it is one of `SPECIAL_FILLS`, then what it `holds` (each once).
func special_fills() -> Array[StringName]:
	var out: Array[StringName] = []
	if SPECIAL_FILLS.has(fill):
		out.append(fill)
	for held: StringName in holds:
		if SPECIAL_FILLS.has(held) and not out.has(held):
			out.append(held)
	return out


## True when a room of the kind is opened with `special` (one of `SPECIAL_FILLS`): its fill, or held.
func has_special(special: StringName) -> bool:
	return fill == special or holds.has(special)


## Its name for people: `display_name`, else its id in words.
func shown_name() -> String:
	return display_name if display_name != "" else String(id).capitalize()


## The symbol's pixels, row by row (SYMBOL_SIDE × SYMBOL_SIDE of SYMBOL_NONE, SYMBOL_BASE, SYMBOL_LIT),
## or empty when it has none or it is not a whole picture (`problems` says why).
func symbol_pixels() -> PackedByteArray:
	var out := PackedByteArray()
	if symbol_problem() != "" or symbol.strip_edges() == "":
		return out
	for line in symbol.strip_edges().split("\n"):
		for at in SYMBOL_SIDE:
			var pixel: String = line.strip_edges()[at]
			out.append(SYMBOL_LIT if pixel == "#" else (SYMBOL_BASE if pixel == "+" else SYMBOL_NONE))
	return out


## What is wrong with the symbol (empty: nothing, or no symbol): not SYMBOL_SIDE rows of SYMBOL_SIDE
## pixels, or a pixel none of `#`, `+` and `.`.
func symbol_problem() -> String:
	var text: String = symbol.strip_edges()
	if text == "":
		return ""
	var lines: PackedStringArray = text.split("\n")
	if lines.size() != SYMBOL_SIDE:
		return "%s: its symbol has %d rows, not %d." % [id, lines.size(), SYMBOL_SIDE]
	for line in lines:
		var row: String = line.strip_edges()
		if row.length() != SYMBOL_SIDE:
			return "%s: a row of its symbol is %d pixels, not %d." % [id, row.length(), SYMBOL_SIDE]
		for pixel in row:
			if pixel != "#" and pixel != "+" and pixel != ".":
				return "%s: its symbol has '%s', none of #, + and ." % [id, pixel]
	return ""


## What is wrong with the kind, one line each (empty when it is fine): no id, a fill or an end the
## game does not know.
func problems() -> PackedStringArray:
	var found := PackedStringArray()
	if id == &"":
		found.append("A room kind has no id.")
	if not FILLS.has(fill):
		found.append("%s: fill '%s' is none of %s." % [id, fill, FILLS])
	if not ENDS.has(ends):
		found.append("%s: ends '%s' is none of %s." % [id, ends, ENDS])
	if not DOORS.has(door):
		found.append("%s: door '%s' is none of %s." % [id, door, DOORS])
	for held: StringName in holds:
		if not SPECIAL_FILLS.has(held):
			found.append("%s: holds '%s', none of %s." % [id, held, SPECIAL_FILLS])
		elif held == fill or holds.count(held) > 1:
			found.append("%s: holds '%s' twice (its fill, or listed again)." % [id, held])
	if shown_by != &"" and not RunStats.has(shown_by):
		found.append("%s: shown_by '%s' is no run stat (RunStats.ROWS)." % [id, shown_by])
	if hosted_as != &"" and hosted_as == id:
		found.append("%s: hosted_as names the kind itself: leave it empty." % id)
	if dust < 0:
		found.append("%s: dust %d is below 0." % [id, dust])
	elif dust > 0 and rewards == &"":
		found.append("%s: a shrine of dust names no rewards table for its power picks (rewards)." % id)
	if staff_pick and rewards == &"":
		found.append("%s: a staff pick lies beside a chest, but it names no rewards table (rewards)." % id)
	if has_special(FILL_SHOP) and shelf == &"":
		found.append("%s: a shop names no shelf table (shelf)." % id)
	if (fill == FILL_PUZZLE) != (ends == END_SOLVED):
		found.append("%s: a puzzle room, and only one, ends when solved (fill '%s', ends '%s')." % [id, fill, ends])
	if fill == FILL_PUZZLE:
		if puzzle == null:
			found.append("%s: a puzzle room names no puzzle rules (puzzle)." % id)
		else:
			for problem in puzzle.problems():
				found.append("%s's puzzle: %s" % [id, problem])
	if (fill == FILL_TRICK) != (ends == END_TRICK) or (fill == FILL_TRICK) == tricks.is_empty():
		found.append("%s: a trick room, and only one, ends with its trick and names one at least (fill '%s', ends '%s', tricks %s)." % [id, fill, ends, tricks])
	if fill == FILL_TRICK and rewards != &"":
		found.append("%s: a trick pays what it gives (`TrickBase.rewards`); its room has no rewards of its own." % id)
	if light != &"" and (not Palette.has(light) or Palette.OWNED.has(light)):
		found.append("%s: light '%s' is not a palette material the world may use." % [id, light])
	if light_tint < 0.0 or light_tint > LIGHT_TINT_MOST:
		found.append("%s: light_tint %.2f is outside 0 to %.2f." % [id, light_tint, LIGHT_TINT_MOST])
	for problem in RoomBase.problems_of_air(air_motes):
		found.append("%s's air motes: %s" % [id, problem])
	if music != null:
		found.append_array(music.problems(String(id)))
	if symbol_problem() != "":
		found.append(symbol_problem())
	return found
