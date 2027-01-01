extends "res://bench/biome_frames_runner.gd"
## The frames of a run as it is played, not stressed (the owner's report of 2026-11-21: "I'm
## noticing worse performance in the game now"): the biome frames' crypt biome of seed 11, its
## measures and its `BENCH:` lines (biome_frames_runner.gd), with the load a room walked through
## or fought in has, not the stress crowd and the shot cap: 1 to 4 players, no filler shots.
##
## Each at the desktop's defaults, and the one wizard's also at the web's ("web": the web build's
## mote ring, `MoteCap.DEFAULT_WEB`, and shot cap), where the owner plays:
##  - **1p near**: one wizard standing in a fight room with no foe, the camera at its own zoom (the
##    room, the void round it and the rooms not yet entered on screen);
##  - **1p start web** and **1p start** (the desktop's): one wizard standing where the run puts it (the start room, the rooms round it
##    not yet entered and the void on screen);
##  - **1p small far web**: one wizard fighting a few foes in the smallest fight room, the rooms
##    and the void round it on screen;
##  - **1p far**: one wizard fighting a few foes round it, the camera on the wizard at its own
##    zoom (the name is from 2026-11-19 to 2026-11-23, when the camera zoomed out to hold close
##    foes, #872, down to 0.5; the rows keep their names, the shipped benchmark's keys);
##  - **Np together** (2 to 4): the party in one fight room among a few foes, one picture;
##  - **Np apart dynamic / equal**: each wizard in a fight room of its own with a few foes, the
##    split screen in each mode; the web's four (**4p apart equal web**) on a map of FOUR_ROOMS alone, in
##    the first four, so its rooms stay the same as the crypt gains more;
##  - **1p beds web**: one wizard fighting a few foes in the gardens' trial room, over its flower beds, and
##    **1p beds off web**, the same with the spells told of no bed: what the beds cost (CG1,
##    docs/milestones/castle-gardens.md); asked by name alone (`--only=`);
##  - **4p garden foes web**: four wizards in that room against forty of the gardens' own four foes, and **4p garden
##    imps web** against as many of the plain rows' one, for what the four cost beside it; by name alone;
##  - **4p castle foes web**: the same against forty of the castle's own five, in its dark hall;
##  - **4p ghosts web**: four wizards with their eight ghosts (the Second Chance card, gameplay/ai/README.md, "Ghosts")
##    beside eight foes; **4p ghosts living web**, the same with eight living foes in the ghosts' stead, and
##    **4p ghosts off web**, with neither; by name alone;
##  - **4p suns web**: four wizards there who fire Bolts with five Bigger, a sun each; by name alone;
##  - **4p edges web**: four wizards there who cut with Katanas whose edges fly (the sigil Flying Edge), one, two and three a
##    burst; **4p edges off web**, the same without the sigil; by name alone;
##  - **4p beach web**: four wizards fighting on the beach's trial sand, with its waves (docs/milestones/third-place.md);
##  - **4p oil fire web**: four wizards fighting in a crypt room round wide slicks of oil that burn all through (floor_work.gd);
##  - **4p gardens web**: four wizards fighting in the castle gardens' room that costs a frame most (`GARDENS`);
##  - **4p chains web**: the same four in the same room, each hand the wizard's staff (the Favourite, a player's) with the
##    largest chain a full one pays for (`CHAIN`, 3,456 spells), its mana back in 3 seconds and not in 65, so that chains
##    overlap all through: worse than any fight; by name alone;
##  - **1p** and **4p wellspring shots web** and **wellspring chains web**: one or four wizards in the gardens' trial room
##    against forty foes ("4p garden foes web"), each with the Wellspring at its best roll and a full row of cards, its
##    own mana and no more; **late shots** and **late chains**, the same with a late place's best plain staff; without the
##    "web", at the desktop's limits; by name alone;
##  - **1p last word web**: one wizard against those forty foes, each felled by one hit, whose every kill casts its spell
##    again (content/sigils/last_word); **1p last word off web**, the same staff without that; by name alone;
##  - **4p roof web**: four wizards at the Lightning Rod in its last phase, under the storm of its roof;
##  - **4p shears halves web** and **4p shears last web**: four wizards at the Shears in two, and whole again;
##  - **4p broom web**: four wizards at the Old Broom in its last phase, in its hall: the oldest boss, what the newer
##    fights' cost is told by;
##  - **4p snuffer web**: four wizards at the Snuffer in its round, its twelve candles and its clock lit;
##  - **4p king web**: four wizards at the Favourite in its last phase, in the wizard's room;
##  - **4p wizard night web**, **4p wizard everyone web**: the same four at the wizard himself, in his last two phases;
##  - **1p hub web**: one wizard standing where the hub puts it, at the web's settings: what a run
##    adds over the hub (the owner's report of 2026-12-14: 120 fps in the hub, about 30 in a run);
##  - **4p hall** (and web): the party fighting a crowd in the castle's dark hall (`castle_trial`,
##    docs/milestones/wizards-castle.md, CS1). `--hall=lit` lights every candle, `--hall=plain` plays the
##    same room as one that is no dark hall, `--hall=lit,plain` both;
##  - **4p corridor web, 4p kitchen web, 4p wax web, 4p post web**: the same party and crowd in the castle's
##    Corridor, Kitchen (CS2), Wax Room and Post Room (CS4a), every candle lit: the most light those halls have; in the
##    Corridor the wizard walks past;
##  - **4p table web, 4p library web**: the same in the castle's lit rooms with a fight in them (CS4b).
##
## `--off=a,b` switches those parts of the picture off for every scenario: the developer's view's
## parts (`DevView`, core/display/dev_view.gd: Feel's `light`, `shadows`, `dark`, `motes`, `mist`,
## `spectacle`, `cover`, `ground`, `bakes`, `particles`, `marks`, the HUD's `hud`; the performance
## overlay's switches), or a Feel setting (`spell-light`, `air`, `fog`), told in a `BENCH:` line.
##
## Started by `play_frames.gd` (it needs a window: a GPU, or `xvfb-run`, where llvmpipe draws).

const FloorWorkScript := preload("res://bench/floor_work.gd")
const BossStandScript := preload("res://bench/boss_stand.gd")

const PLAY_SEED: int = 11
## The foes a room's fight holds (each room the wizards stand in gets its share of these).
const FOES_A_ROOM: int = 12
## The gardens' own foes, by turns, and how many stand at once in their row.
const GARDEN_FOES: Array[StringName] = [&"dibber", &"hoe", &"watering_can", &"topiary"]
const GARDEN_CROWD: int = 40
## The castle's own, as many, in theirs.
const CASTLE_FOES: Array[StringName] = [&"candelabra", &"feather_duster", &"door_knocker", &"latchkey", &"snow_globe"]
## The map of the web's four apart, whatever the crypt gains (the web budget's row, tools/web_budget.py): the
## wizards' rooms first, those seed 11 gave them as its budget was set, then their neighbours, for the rooms laid
## round a wizard cost a frame too (four rooms with none about them: 40 ms, in the crypt 58, 2026-12-24).
const FOUR_ROOMS: Array[StringName] = [
	&"arena_19", &"arena_05", &"arena_09", &"arena_10",
	&"arena_01", &"arena_02", &"arena_03", &"arena_04", &"arena_06", &"arena_07", &"arena_08", &"arena_11",
	&"arena_12", &"arena_13", &"arena_14", &"arena_15", &"arena_16", &"arena_17", &"arena_18", &"arena_20",
]
## The hands of "4p suns web" by element: a player's biggest Bolts (docs/CARRIERS.md, "Size").
const SUNS: Array[StringName] = [&"fire", &"frost", &"void"]
## The largest chain a full Favourite pays for (394 of its 400 mana, `ChainPrice`; "4p chains web").
const CHAIN: Array[StringName] = [&"on_expire", &"nova", &"plus_two", &"bolt", &"on_expire", &"nova", &"plus_two", &"bolt", &"plus_two", &"plus_two", &"fire", &"homing", &"bolt"]
const CHAIN_STAFF: StringName = &"favourite_staff"
## The hands of "4p edges web": Katanas that send one edge, one that homes, bounces and burns, and three a burst.
const EDGES: Array[Array] = [[&"katana"], [&"homing", &"bounce", &"fire", &"katana"], [&"plus_two", &"frost", &"katana"]]
## The staffs of `_late_rows`: each its kind, its numbers at the best a late place rolls, and the heaviest rows of cards it
## fires on and on with its own mana. "late" is a plain one, what the Wellspring's rows are told by.
const LATE_STAFFS: Dictionary[String, Dictionary] = {
	"wellspring": {
		"staff": &"wellspring", "numbers": {&"slots": 24.0, &"max_mana": 900.0, &"mana_regen": 700.0, &"cooldown": 0.05},
		"shots": [&"faster_casting", &"faster_casting", &"faster_casting", &"faster_casting", &"plus_three", &"plus_three", &"plus_three", &"plus_three", &"plus_three", &"plus_three", &"plus_two", &"plus_two", &"plus_two", &"plus_two", &"plus_two", &"plus_two", &"overcharge", &"overcharge", &"overcharge", &"bolt"],
		"chains": [&"faster_casting", &"on_expire", &"nova", &"plus_two", &"bolt", &"on_expire", &"nova", &"plus_two", &"bolt", &"plus_three", &"plus_three", &"plus_two", &"fire", &"homing", &"bolt"],
	},
	"late": {
		"staff": &"curl", "numbers": {&"slots": 14.0, &"max_mana": 400.0, &"mana_regen": 50.0, &"cooldown": 0.2},
		"shots": [&"faster_casting", &"faster_casting", &"faster_casting", &"plus_three", &"plus_three", &"plus_three", &"plus_three", &"plus_two", &"plus_two", &"plus_two", &"plus_two", &"overcharge", &"overcharge", &"bolt"],
		"chains": CHAIN,
	},
}
## The room of the "4p gardens web" row: the most beds and draw calls (the avenue, the most props, takes as long; 2026-12-25).
const GARDENS: StringName = &"gardens_kitchen"
## The living foes of the "4p ghosts" rows, and how long a ghost is asked for: past the measuring.
const GHOST_FOES: int = 8
const GHOST_SECONDS: float = 600.0
## The dark hall's run (and its room), and the light `--hall=plain` gives that room.
const HALL: StringName = &"castle_trial"
## The runs whose start rooms are the castle's halls and lit rooms with a row of their own.
const CASTLE_HALLS: Dictionary[String, StringName] = {
	"4p corridor web": &"corridor_trial", "4p kitchen web": &"kitchen_trial", "4p wax web": &"wax_trial", "4p post web": &"post_trial",
	"4p table web": &"table_trial", "4p library web": &"library_trial",
}
## The one of them the wizard walks past in.
const CORRIDOR: StringName = &"corridor_trial"
## A row's word that every candle of its hall is lit.
const LIT: String = "lit"
## A row's word that the wizard walks past in its hall as it is measured, if he does there (gameplay/feel/passers.gd),
## and how long he has been on his way as it begins (seconds): in the picture, his light and his shadow on the floor.
const WALKS: String = "walks"
const WALKS_FOR: float = 14.0
const PLAIN_AMBIENT: float = 0.62
## `--off=` names that are a Feel setting (not a part of the developer's view), and its setter.
const EffectsQualityScript := preload("res://gameplay/feel/effects_quality.gd")
const PASS_SETTERS: Dictionary[String, StringName] = {"spell-light": &"set_spell_light", "air": &"set_ambient_particles", "fog": &"set_fog"}


## The rows' words for `--quality=` and each one's fixed "Effects" mode (`EffectsSetting`).
const QUALITY_MODES: Dictionary[String, int] = {"low": EffectsSetting.LOW, "medium": EffectsSetting.MEDIUM, "high": EffectsSetting.HIGH}


## The row each scenario's effects were drawn at, by label ("Low", "Medium", "High"; the shipped
## benchmark's table shows it).
var effects_drawn: Dictionary[String, String] = {}
## How many of a row's own kinds were made, and each kind's data with a crowd's health.
var _foes_made: int = 0
## The ghosts that stood when last told ("ghosts").
var _ghosts_up: int = 0
var _tough: Dictionary[StringName, EnemyBase] = {}
## A row's word that slicks of oil burn in its room all through (floor_work.gd).
const OIL_FIRE: String = "oil_fire"

## `--lake`: a big lake beside each wizard (the floor's look, docs/milestones/floor-look.md), cycling wet, live and spent.
var _lake: bool = false
var _floor: FloorWorkScript = null
## The boss of a row that measures one of its phases (null: none), and the warm-up of a row without (`_wake_boss`).
var _boss: BossStandScript = null
var _own_warm_up: float = NAN
## The middle of the slicks (INF: not laid yet).
var _slick_at: Vector2 = Vector2.INF


func _init() -> void:
	super()
	rows = with_quality(play_rows(), quality_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args()))
	scenarios = []
	for index in rows.size():
		scenarios.append(index)
	result_word = "PLAY FRAMES"


## Every scenario: one wizard near and far, then 2 to 4 players together and apart in each split.
static func play_rows() -> Array[Dictionary]:
	var cap: int = ProjectileManagerScript.DEFAULT_CAP_DESKTOP
	var out: Array[Dictionary] = []
	out.append(_row("1p near web", 1, 0, true, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB))
	out.append(_row("1p far web", 1, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB))
	var start: Dictionary = _row("1p start web", 1, 0, true, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	start["room"] = "start"
	out.append(start)
	var small: Dictionary = _row("1p small far web", 1, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	small["room"] = "smallest"
	out.append(small)
	for label: String in ["1p beds web", "1p beds off web"]:
		var beds: Dictionary = _row(label, 1, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
		beds["run"] = &"gardens_trial"
		beds["room"] = "start"
		beds["beds_off"] = label == "1p beds off web"
		out.append(beds)
	var foes_row: Dictionary = _row("4p garden foes web", 4, GARDEN_CROWD, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	foes_row["run"] = &"gardens_trial"
	foes_row["room"] = "start"
	foes_row["foes"] = GARDEN_FOES
	out.append(foes_row)
	var castle_row: Dictionary = foes_row.duplicate()
	castle_row["label"] = "4p castle foes web"
	castle_row["run"] = HALL
	castle_row["foes"] = CASTLE_FOES
	out.append(castle_row)
	var imps: Dictionary = foes_row.duplicate()
	imps["label"] = "4p garden imps web"
	imps["foes"] = [] as Array[StringName]
	out.append(imps)
	out.append_array(_late_rows(foes_row, cap))
	out.append_array(_kill_rows(foes_row))
	var start_desktop: Dictionary = _row("1p start", 1, 0, true, "together", SplitScreenSetting.DYNAMIC, cap)
	start_desktop["room"] = "start"
	out.append(start_desktop)
	out.append(_row("1p near", 1, 0, true, "together", SplitScreenSetting.DYNAMIC, cap))
	out.append(_row("1p far", 1, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, cap))
	for players: int in [2, 3, 4]:
		out.append(_row("%dp together" % players, players, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, cap))
		out.append(_row("%dp apart dynamic" % players, players, FOES_A_ROOM * players, false, "apart", SplitScreenSetting.DYNAMIC, cap))
		out.append(_row("%dp apart equal" % players, players, FOES_A_ROOM * players, false, "apart", SplitScreenSetting.EQUAL, cap))
	# The shipped benchmark's split rows at the web's settings (bench/benchmark.gd, `WEB_LABELS`).
	out.append(_row("2p apart dynamic web", 2, FOES_A_ROOM * 2, false, "apart", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB))
	var four: Dictionary = _row("4p apart equal web", 4, FOES_A_ROOM * 4, false, "apart", SplitScreenSetting.EQUAL, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	four["pinned"] = FOUR_ROOMS
	out.append(four)
	for on: Array in [["4p hall", cap, MoteCap.DEFAULT_DESKTOP], ["4p hall web", ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB]]:
		var hall: Dictionary = _row(String(on[0]), 4, FOES_A_ROOM * 2, false, "together", SplitScreenSetting.DYNAMIC, int(on[1]), int(on[2]))
		hall["run"] = HALL
		hall["room"] = "start"
		out.append(hall)
	for label: String in CASTLE_HALLS:
		var hall: Dictionary = _row(label, 4, FOES_A_ROOM * 2, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
		hall["run"] = CASTLE_HALLS[label]
		if CASTLE_HALLS[label] == CORRIDOR:
			hall[WALKS] = true
		hall["room"] = "start"
		hall[LIT] = true
		out.append(hall)
	for on: Array in [["4p ghosts web", GHOST_FOES, true], ["4p ghosts living web", GHOST_FOES * 2, false], ["4p ghosts off web", GHOST_FOES, false]]:
		var ghosts: Dictionary = _row(String(on[0]), 4, int(on[1]), false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
		ghosts["ghosts"] = bool(on[2])
		out.append(ghosts)
	var beach: Dictionary = _row("4p beach web", 4, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	beach["run"] = &"shore_trial"
	beach["room"] = "start"
	out.append(beach)
	# The floor's dearest look, in the crypt's fight room: oil that burns all through.
	var oil: Dictionary = _row("4p oil fire web", 4, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	oil[OIL_FIRE] = true
	out.append(oil)
	# The gardens' dearest room, alone (`_pin_alone`), whatever run it is in one day.
	var gardens: Dictionary = _row("4p gardens web", 4, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	gardens["room"] = "start"
	gardens["alone"] = GARDENS
	out.append(gardens)
	var chains: Dictionary = gardens.duplicate()
	chains["label"] = "4p chains web"
	chains["chain"] = CHAIN
	out.append(chains)
	# Four in the crypt's fight room as "4p oil fire web"'s, every hand firing the biggest Bolts, an element each.
	var suns: Dictionary = _row("4p suns web", 4, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	var hands: Array[Array] = []
	for element: StringName in SUNS:
		hands.append([&"bigger", &"bigger", &"bigger", &"bigger", &"bigger", element, &"bolt"] as Array[StringName])
	suns["chain"] = hands[0]
	suns["hands"] = hands
	out.append(suns)
	for sigils: Array in [[&"flying_edge"], []]:
		var edges: Dictionary = _row("4p edges web" if not sigils.is_empty() else "4p edges off web", 4, FOES_A_ROOM, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
		edges["hands"] = EDGES.map(func(cards: Array) -> Array: return Array(cards, TYPE_STRING_NAME, &"", null))
		edges["chain"] = (edges["hands"] as Array)[0]
		edges["sigils"] = sigils
		out.append(edges)
	# A boss's hall alone, four in it: a phase of its data each, never fought out of it (`_wake_boss`).
	out.append(_boss_row("4p castaway jungle web", &"castaway_trial", 0))
	out.append(_boss_row("4p castaway tide web", &"castaway_trial", 1))
	out.append(_boss_row("4p shears halves web", &"shears_trial", 0))
	out.append(_boss_row("4p shears last web", &"shears_trial", 1))
	out.append(_boss_row("4p snuffer web", &"snuffer_trial", 0))
	# A mini boss with no trial run of its own, in its lair alone (`_pin_lair`): its second half, all its staffs.
	var spade: Dictionary = _row("4p spade web", 4, 0, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	spade["lair"] = &"grave_dug"
	spade["mini_boss"] = &"spade"
	spade["room"] = "start"
	spade["boss_phase"] = 0
	out.append(spade)
	# Another by its trial run, on its own lawn: two Combs at once, the furrows, and a body that lies and creeps.
	var rake: Dictionary = _row("4p rake web", 4, 0, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	rake["run"] = &"rake_trial"
	rake["room"] = "start"
	rake["boss_phase"] = 0
	out.append(rake)
	# The first boss's last phase, in its own hall (`_pin_lair`): the yardstick of the others.
	var broom: Dictionary = _boss_row("4p broom web", &"", 1)
	broom["lair"] = &"boss_broom"
	out.append(broom)
	# The Lightning Rod's last phase on its roof, under its storm.
	out.append(_boss_row("4p roof web", &"roof_trial", 1))
	# The Favourite's last phase, in the wizard's room.
	out.append(_boss_row("4p king web", &"king_trial", 1))
	out.append(_boss_row("4p duo web", &"duo_trial", 0))
	# The wizard himself, in the king's place at once: his night, and Everyone at the end of it.
	out.append(_wizard_row("4p wizard night web", "the wizard: the night"))
	out.append(_wizard_row("4p wizard everyone web", "the wizard: Everyone"))
	var hub: Dictionary = _row("1p hub web", 1, 0, true, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	hub["hub"] = true
	out.append(hub)
	return out


## Four wizards at the web's settings in the trial run `run`, at its boss in phase `phase` of its data.
static func _boss_row(label: String, run: StringName, phase: int) -> Dictionary:
	var out: Dictionary = _row(label, 4, 0, false, "together", SplitScreenSetting.DYNAMIC, ProjectileManagerScript.DEFAULT_CAP_WEB, MoteCap.DEFAULT_WEB)
	out["run"] = run
	out["room"] = "start"
	out["boss_phase"] = phase
	return out


## Four at the wizard himself, held in the phase of his data whose profile is named `named` (its number moves as he gets
## another; one that is not there ends at -1, which tests/benchmark/test_wizard_rows.gd tells).
static func _wizard_row(label: String, named: String) -> Dictionary:
	var him := load("res://content/bosses/wizard/wizard.tres") as EnemyBase
	var phase: int = him.phases.find_custom(func(one: EnemyPhase) -> bool: return one.profile.name == named)
	var out: Dictionary = _boss_row(label, &"wizard_trial", phase)
	out["first_foe"] = &"wizard"
	return out


## The rows of a late staff that never stops, in the room and against the crowd of `garden`, a web's row: of each kind in
## LATE_STAFFS, one wizard and four, with each of its rows of cards, at the web's limits and the desktop's.
static func _late_rows(garden: Dictionary, desktop_cap: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for name: String in LATE_STAFFS:
		var held: Dictionary = LATE_STAFFS[name]
		for cards: String in ["shots", "chains"]:
			for players: int in [1, 4]:
				var row: Dictionary = garden.duplicate()
				row["label"] = "%dp %s %s web" % [players, name, cards]
				row["players"] = players
				row["chain"] = Array(held[cards], TYPE_STRING_NAME, &"", null)
				row["staff"] = held["staff"]
				row["numbers"] = held["numbers"]
				out.append(row)
				var desktop: Dictionary = row.duplicate()
				desktop["label"] = "%dp %s %s" % [players, name, cards]
				desktop["shots"] = desktop_cap
				desktop["motes"] = MoteCap.DEFAULT_DESKTOP
				out.append(desktop)
	return out


## One wizard whose every kill casts its spell again (the Last Word), against the crowd of `garden`, each foe felled by
## one hit and another in its place at once, with a mana that never ends; and the same staff without that sigil.
static func _kill_rows(garden: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for label: String in ["1p last word web", "1p last word off web"]:
		var row: Dictionary = garden.duplicate()
		row["label"] = label
		row["players"] = 1
		row["chain"] = [&"plus_three", &"fire", &"bolt"] as Array[StringName]
		row["staff"] = &"last_word"
		row["numbers"] = {&"max_mana": 100000.0, &"mana_regen": 100000.0}
		if label == "1p last word web":
			row["sigils"] = [&"last_word"] as Array[StringName]
		row["foe_health"] = 1.0
		out.append(row)
	return out


static func _row(label: String, players: int, enemies: int, idle: bool, spread: String, split: int, cap: int, motes: int = MoteCap.DEFAULT_DESKTOP) -> Dictionary:
	return {"label": label, "players": players, "enemies": enemies, "shots": cap, "fill": 0, "idle": idle, "seed": PLAY_SEED, "spread": spread, "split": split, "motes": motes}


## The next of its scenario's own kinds in turn (`foes`), else the one of every row; as hard to kill as that.
func _next_enemy_data() -> EnemyBase:
	var kinds: Array = rows[scenarios[_current]].get("foes", [])
	if kinds.is_empty():
		return super._next_enemy_data()
	var kind: StringName = kinds[_foes_made % kinds.size()]
	_foes_made += 1
	if not _tough.has(kind):
		var data := get_tree().root.get_node(^"Registry").call("get_resource", &"enemies", kind).duplicate() as EnemyBase
		_tough[kind] = data
	_tough[kind].max_health = float(rows[scenarios[_current]].get("foe_health", ENEMY_HEALTH))
	return _tough[kind]


## The effects' rows `--quality=` asks for in `args`: low, medium or high alone, or each of them
## (`--quality=each`); high when it names none.
static func quality_asked(args: PackedStringArray) -> PackedStringArray:
	for arg in args:
		if arg.begins_with("--quality="):
			var asked: String = arg.trim_prefix("--quality=")
			if asked == "each":
				return PackedStringArray(QUALITY_MODES.keys())
			if QUALITY_MODES.has(asked):
				return PackedStringArray([asked])
	return PackedStringArray(["high"])


## `scenarios` at each row of `qualities` (its "quality"); with more than one, each label says its row
## ("1p near low"), so `--only=` names them so.
static func with_quality(scenarios: Array[Dictionary], qualities: PackedStringArray) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for scenario: Dictionary in scenarios:
		for quality: String in qualities:
			var row: Dictionary = scenario.duplicate()
			row["quality"] = quality
			if qualities.size() > 1:
				row["label"] = "%s %s" % [scenario["label"], quality]
			out.append(row)
	return out


## The scenario's mote ring (the "Particles" setting) taken before its run starts, and the parts
## `--off=` names switched off (the developer's view's parts, else Feel's settings `spell-light`, `air`,
## `fog`: `set_spell_light`, `set_ambient_particles`, `set_fog`), to tell what each costs; the effects drawn
## at the scenario's fixed row (its "quality", `--quality=`: Feel's `set_effects_mode`,
## gameplay/feel/effects_quality.gd; never Auto, whose row follows the machine), told in a `BENCH:` line.
func _start_play(scenario: Dictionary) -> void:
	_boss = null
	if is_nan(_own_warm_up):
		_own_warm_up = warm_up
	warm_up = _own_warm_up
	var quality: String = String(scenario.get("quality", "high"))
	if _feel != null and _feel.has_method(&"set_effects_mode"):
		_feel.call(&"set_effects_mode", QUALITY_MODES.get(quality, EffectsSetting.HIGH))
		var drawn: int = int(((_feel.call(&"spectacle") as Object).get(&"quality") as Object).get(&"level"))
		effects_drawn[String(scenario["label"])] = String(EffectsQualityScript.Level.keys()[drawn]).capitalize()
		print("BENCH: play frames %s: effects at %s" % [scenario["label"], String(EffectsQualityScript.Level.keys()[drawn]).to_lower()])
	_switch_off(scenario, off_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args()))
	_lake = (OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("--lake")
	_floor = FloorWorkScript.new()
	_slick_at = Vector2.INF
	if _lake:
		print("BENCH: play frames %s: a lake beside each wizard" % scenario["label"])
	if _feel != null and _feel.has_method(&"set_mote_cap"):
		var taken: int = int(_feel.call(&"set_mote_cap", int(scenario.get("motes", MoteCap.DEFAULT_DESKTOP))))
		print("BENCH: play frames %s: mote ring %d rows" % [scenario["label"], taken])
	_hold_biomes(scenario)
	_pin_lair(scenario)
	_put_first(scenario)
	_pin_alone(scenario)
	_pin_rooms(scenario)
	_plain_hall(scenario)
	if bool(scenario.get("hub", false)):
		_start_hub(scenario)
		return
	super(scenario)


## The names `--off=a,b` gives in `args` (none without it).
static func off_asked(args: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for arg in args:
		if arg.begins_with("--off="):
			for part in arg.trim_prefix("--off=").split(",", false):
				out.append(part.strip_edges())
	return out


## Every part of the developer's view drawn, then `names` switched off (a part, else a Feel setting),
## each told; a name that is neither is told too.
func _switch_off(scenario: Dictionary, names: PackedStringArray) -> void:
	var view: DevView = DevView.main()
	view.all_on()
	for part in names:
		if view.set_on(StringName(part), false):
			print("BENCH: play frames %s: %s off (%s)" % [scenario["label"], part, view.part_label(StringName(part))])
			continue
		var setter: StringName = PASS_SETTERS.get(part, &"")
		if setter != &"" and _feel != null and _feel.has_method(setter):
			_feel.call(setter, false)
			print("BENCH: play frames %s: %s off (setting)" % [scenario["label"], part])
		else:
			print("BENCH: play frames %s: %s is no part (%s)" % [scenario["label"], part, ", ".join(view.parts())])


## A hub row: the hub as a player's Hub button starts it, recorded with the row's seed (as the biome
## rows' runs, `_record_run`), the split screen in the row's mode.
func _start_hub(scenario: Dictionary) -> void:
	_frames_service = get_tree().root.get_node_or_null("Frames")
	_spot_turn = 0
	_replay_seed = int(scenario.get("seed", PLAY_SEED))
	if _feel != null and _feel.has_method(&"set_split_mode"):
		_feel.call(&"set_split_mode", int(scenario.get("split", SplitScreenSetting.DYNAMIC)))
	if _frames_service == null:
		_events.emit_signal("hub_requested", 0)
		return
	_frames_service.call(&"record", &"hub_requested", 0, _replay_seed)


## A hub row's wizard stays where the hub put it (no biome map, no rooms to fight in); a run's row
## is placed as the biome frames place it.
func _scenario_started(scenario: Dictionary) -> void:
	if bool(scenario.get("beds_off", false)):
		_events.emit_signal("floor_lends_told", 0, null)
	if not bool(scenario.get("hub", false)):
		super(scenario)
		_light_hall(scenario)
		_wake_boss(scenario)
		_hand_chains(scenario)
		return
	_rooms = PackedInt32Array()
	_room_rects.clear()
	print("BENCH: biome frames %s map: the hub, replay seed %d, the wizard where the hub puts it" % [scenario["label"], _replay_seed])
	_scenario_ready(scenario)


## A row with a "chain": every hand of its wizards holds CHAIN_STAFF with those cards (or each its own of "hands"), its
## pool full again in 3 seconds; or the row's own "staff", with its "numbers" and its own mana, and its "sigils".
func _hand_chains(scenario: Dictionary) -> void:
	if not scenario.has("chain"):
		return
	var kind: StringName = scenario.get("staff", CHAIN_STAFF)
	var staff := (get_tree().root.get_node(^"Registry").call("get_resource", &"wizard", kind) as StaffBase).duplicate() as StaffBase
	if scenario.has("numbers"):
		var numbers: Dictionary = scenario["numbers"]
		for field: StringName in numbers:
			staff.set(field, numbers[field])
	else:
		staff.mana_regen = staff.max_mana / staff.cooldown
	var chain: Array[StringName] = scenario["chain"]
	var hands: Array = scenario.get("hands", [chain, chain, chain])
	for wizard: Actor in _wizards:
		wizard.caster.replace_staffs([staff, staff, staff] as Array[StaffBase], hands)
		var sigils: Array[SigilBase] = []
		for id: StringName in scenario.get("sigils", []):
			sigils.append(get_tree().root.get_node(^"Registry").call("get_resource", &"sigils", id) as SigilBase)
		for hand in 3:
			wizard.caster.set_sigils(hand, sigils)


## A row with a "lair": its run is that room alone (`PinnedRun`), its "mini_boss" in it, which for this process
## stands at any depth, or with none named the biome's boss.
func _pin_lair(scenario: Dictionary) -> void:
	if not scenario.has("lair"):
		return
	var registry: Node = get_tree().root.get_node("Registry")
	var fill: StringName = RoomKind.FILL_BOSS
	if scenario.has("mini_boss"):
		(registry.call("get_resource", &"bosses", scenario["mini_boss"]) as EnemyBase).min_depth = 0
		fill = RoomKind.FILL_MINI_BOSS
	scenario["run"] = PinnedRun.pin(registry, registry.call("get_resource", &"rooms", scenario["lair"]) as RoomBase, &"", fill)


## A row with a "first_foe": that boss stands in its run's one room from the start (`put_first`).
func _put_first(scenario: Dictionary) -> void:
	if scenario.has("first_foe"):
		put_first(get_tree().root.get_node("Registry").call("get_resource", &"runs", scenario["run"]) as RunDefinition, scenario["first_foe"])


## `foe` in the one room of `run` whoever would stand there, to stay: nobody after it, and it does not fall by itself, as
## a trial's bosses may (`RunDefinition.bosses_fall`). It stays so for this process: every row of that run wants it.
static func put_first(run: RunDefinition, foe: StringName) -> void:
	run.biomes[0].kinds[0].foes = [foe] as Array[StringName]
	run.last_foe = &""
	run.bosses_fall = false


## A row with a room "alone": its run is that room (`PinnedRun`), with the row's own foes in it.
func _pin_alone(scenario: Dictionary) -> void:
	if not scenario.has("alone"):
		return
	scenario["run"] = alone_run(get_tree().root.get_node("Registry"), scenario["alone"])


## The run of the room `id` alone, nobody in it by itself.
static func alone_run(registry: Node, id: StringName) -> StringName:
	return PinnedRun.pin(registry, registry.call("get_resource", &"rooms", id) as RoomBase, &"", RoomKind.FILL_NONE)


## A row with "pinned" rooms: its run's map is those alone past the start room (`PinnedRun.pin_rooms`), a wizard
## in each of the first.
func _pin_rooms(scenario: Dictionary) -> void:
	if not scenario.has("pinned"):
		return
	var registry: Node = get_tree().root.get_node("Registry")
	var rooms: Array[RoomBase] = []
	var ids: Array[StringName] = []
	for id: StringName in scenario["pinned"]:
		rooms.append(registry.call("get_resource", &"rooms", id) as RoomBase)
		ids.append(PinnedRun.room_id(rooms[-1]))
	scenario["run"] = PinnedRun.pin_rooms(registry, &"four", rooms)
	scenario["room_ids"] = ids.slice(0, int(scenario["players"]))


## A row with a "boss_phase": the run's boss stands at once in that phase of its data and is watched there
## (`boss_stand.gd`); the row warms up for as long as ever once the change into the phase is over.
func _wake_boss(scenario: Dictionary) -> void:
	if not scenario.has("boss_phase"):
		return
	_boss = BossStandScript.new()
	if _boss.stand(get_tree().root.find_children("*", "Actor", true, false), scenario["label"], int(scenario["boss_phase"])) == 0:
		# (An error ends the run as failed: else the row would measure another phase and say nothing.)
		push_error("play frames %s: no boss stands to put into its phase" % scenario["label"])
	warm_up += _boss.changes_for


func _report_more(label: String) -> void:
	super(label)
	if _boss != null:
		_boss.report()


## `--biomes=N`: the crypt run's world holds N of its listed biomes (`WorldRules.biomes_held`, on the
## run's definition as the registry keeps it, for this process alone), so the same rows are measured in
## a world of more or fewer rooms (dormant pieces, gameplay/flow/README.md: a far room costs nothing a
## frame, so the frame's times stay flat as the world grows).
func _hold_biomes(scenario: Dictionary) -> void:
	for arg in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if not arg.begins_with("--biomes=") or not arg.trim_prefix("--biomes=").is_valid_int():
			continue
		var registry: Node = get_tree().root.get_node_or_null("Registry")
		var crypt := registry.call(&"get_resource", &"runs", &"crypt") as RunDefinition if registry != null else null
		if crypt != null and crypt.world != null:
			crypt.world.biomes_held = maxi(arg.trim_prefix("--biomes=").to_int(), 1)
			print("BENCH: play frames %s: the world holds %d of %d biomes" % [scenario["label"], crypt.world.held(crypt.biomes.size()), crypt.biomes.size()])


## `--hall=`: how a row in the dark hall is played (`play_rows`), the words asked for.
static func hall_asked(args: PackedStringArray) -> PackedStringArray:
	for arg in args:
		if arg.begins_with("--hall="):
			return arg.trim_prefix("--hall=").split(",", false)
	return PackedStringArray()


## `--hall=plain`: the hall as a room that is no dark hall, on the room as the registry keeps it, for this
## process alone.
func _plain_hall(scenario: Dictionary) -> void:
	if _run_of(scenario) != HALL or not hall_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("plain"):
		return
	var registry: Node = get_tree().root.get_node_or_null("Registry")
	var room := registry.call(&"get_resource", &"rooms", HALL) as RoomBase if registry != null else null
	if room != null:
		room.dark_hall = false
		room.ambient = PLAIN_AMBIENT
		print("BENCH: play frames %s: the hall is no dark one" % scenario["label"])


## `--hall=lit`, and a row that says LIT: every candle of the hall lit.
func _light_hall(scenario: Dictionary) -> void:
	var asked: bool = _run_of(scenario) == HALL and hall_asked(OS.get_cmdline_user_args() + OS.get_cmdline_args()).has("lit")
	if not asked and not scenario.get(LIT, false):
		return
	var lit: int = 0
	for body: Node in (_flow.get(&"contents") as Object).get(&"bodies"):
		var prop := body as Actor
		if prop != null and prop.prop != null and prop.prop.states != null and prop.prop.states.on_entry == LIT:
			prop.state_triggers.enter(&"lit")
			lit += 1
	print("BENCH: play frames %s: %d candles lit" % [scenario["label"], lit])
	if scenario.get(WALKS, false):
		_send_him_past()


## The wizard behind the hall's arches is well on his way (WALKS).
func _send_him_past() -> void:
	var passers: Object = get_tree().root.get_node(^"Feel").get(&"_passers")
	for him: Object in passers.call(&"standing"):
		var passing: Object = him.get(&"passing")
		passing.call(&"set_off", 1.0)
		for i in roundi(WALKS_FOR * 10.0):
			passing.call(&"step", 0.1)


## The ghosts kept up, the lakes and the burning slicks kept so (`delta` seconds on): a frame's work
## on the game (stress_runner.gd's `_frame_work`: with the steps parked in the threaded mode).
func _frame_work(delta: float) -> void:
	super(delta)
	if _active and bool(rows[scenarios[_current]].get("ghosts", false)):
		_raise_ghosts()
	var events: EventBus = EventBus.of(get_tree().root)
	if _active and events != null:
		work_floor(events, delta)
	if _active and _boss != null:
		_boss.hold_halves()
		if _measuring:
			_boss.watch()


## What the row does to the floor in a frame `delta` real seconds long: the lakes asked for, and the oil of a row that burns.
func work_floor(events: EventBus, delta: float) -> void:
	if _lake:
		_floor.lake(events, _wizards, floor_seconds(delta))
	if bool(rows[scenarios[_current]].get(OIL_FIRE, false)):
		if _slick_at == Vector2.INF:
			_slick_at = _party_middle()
		_floor.oil_fire(events, _slick_at, floor_seconds(delta))


## How far the floor's work goes on in a frame `delta` real seconds long: on the fixed clock a frame's game time, or a
## slower machine would pour and light at other moments and play another fight.
func floor_seconds(delta: float) -> float:
	return FixedStepsScript.FRAME if fixed_frames else delta


## The middle of where the wizards stand.
func _party_middle() -> Vector2:
	var sum := Vector2.ZERO
	var count: int = 0
	for each in _wizards:
		if is_instance_valid(each):
			sum += (each as Node2D).global_position
			count += 1
	return sum / maxf(count, 1.0)


## A row with "ghosts": each wizard's two kept up, got up from its scenario's own foes, which live on.
func _raise_ghosts() -> void:
	var entities: Node = get_tree().root.get_node_or_null(^"Entities")
	var events: EventBus = EventBus.of(get_tree().root)
	if entities == null or events == null or _enemies.is_empty():
		return
	var up: int = 0
	for n in _wizards.size():
		var wizard := _wizards[n] as Actor
		var foe := _enemies[n % _enemies.size()] as Actor
		if not is_instance_valid(wizard) or not is_instance_valid(foe):
			continue
		var standing: int = (entities.call(&"ghosts_of", wizard.id) as Array[Actor]).size()
		up += standing
		if standing < Risen.MOST:
			events.emit_signal(&"ghost_requested", wizard.id, foe, foe.place(), GHOST_SECONDS)
	if up != _ghosts_up:
		_ghosts_up = up
		print("BENCH: play frames %s: %d ghosts up" % [String(rows[scenarios[_current]]["label"]), up])
