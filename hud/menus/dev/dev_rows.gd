extends RefCounted
## The developer menu's rows (the owner, 2026-12-09), pure: what each tab and section lists, found in
## the registry by folder (AGENTS.md: content is discovered by folder), so a new card, relic, staff,
## enemy or boss is listed with no list to edit.
##
## - **Give** (`GIVE`): a section a bag (`ItemKinds.BAGS`, in its order), each listing every kind that
##   bag holds (`ItemKinds.kinds_in`: the currency's coins, keys and rerolls together); after the
##   staffs, the rolled staffs, one row a roll tier (`content/staff_rolls`, `DevGifts.ROLLED`). A staff
##   section lists the premade staffs with their cards (`ItemKinds.premade_of`), then the plain ones.
##   Each row has the item's name, icon (a staff its head) and rarity tier (`LootTier`; a card's at
##   the menu's level).
## - **Spawn** (`SPAWN`): a section a folder of `EnemyBase.FOLDERS` (enemies, then bosses and mini
##   bosses), each enemy with a scene, its tag BOSS or MINI BOSS.
##
## - **Tools** (`TOOLS`): the overlays (`OVERLAYS_SECTION`), a row a developer's readout it
##   switches (the performance overlay, `PERF_TOOL`; the owner, 2026-12-16: reachable from a gamepad)
##   or works (its report measured and copied, `MEASURE_TOOL`, `COPY_TOOL`; the owner, 2026-12-23),
##   its tag ON or OFF as the `flags` say, and whether late frames run their ticks in a row
##   (`ROW_TOOL`, `TickRow.on`, for this session: to feel the difference by); and the trial runs (`TRIALS_SECTION`; BJ1), a row a run on
##   trial (`RunDefinition.trial`), its tag IN HUB: they start from the hub alone; and the journey
##   (`JOURNEY_SECTION`, hud/panels/journey/journey_try.gd): its style, and every way of it shown at once.
##
## - **Sounds** (`SOUNDS`; the owner, 2026-12-26: to listen in the game itself): what Feel lists as the tab is first opened
##   (`sounds_listed`), a section a way of playing after the new ones, its tag NEW, MENDED or PLAYING (`sound_rows`).
##
## A row is a Dictionary: `kind`, `id`, `name`, `tier`, `icon` (Texture2D or null), `head` (a staff's
## head or null), `level`, `tag`. `give_of` and `spawn_of` say the command a row sends.

const SpellsScript := preload("res://core/spells/spells.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

const GIVE: int = 0
const SPAWN: int = 1
const TOOLS: int = 2
const SOUNDS: int = 3
const TABS: Array[String] = ["Give", "Spawn", "Tools", "Sounds"]
## The kind of a sound's row, the Sounds tab's sections (Feel's, `sounds_listed`), and the tag of the one that goes on.
const SOUND: StringName = &"sound"
const SOUND_SECTIONS: Array[StringName] = [&"new_sounds", &"music", &"rooms", &"effects", &"held", &"menus"]
const PLAYING_TAG: String = "PLAYING"
## The kind of a tool's row, its section, and the performance overlay's id (a `flags` key too).
const TOOL: StringName = &"tool"
const OVERLAYS_SECTION: StringName = &"overlays"
## The trial runs' section, the kind of their rows, and their tag.
const TRIALS_SECTION: StringName = &"trials"
## What of the journey may be tried (`JourneyTry`'s rows, in `flags` under this name; none: no journey here).
const JOURNEY_SECTION: StringName = &"journey"
const JOURNEY: StringName = &"journey"
const TRIAL: StringName = &"trial_run"
const TRIAL_TAG: String = "IN HUB"
const RUN_FOLDER: StringName = &"runs"
const PERF_TOOL: StringName = &"perf_overlay"
## The rows that measure for the overlay's report and copy it as text (its F6 and F7, from a gamepad).
const MEASURE_TOOL: StringName = &"perf_measure"
const COPY_TOOL: StringName = &"perf_copy"
const ROW_TOOL: StringName = &"ticks_in_a_row"
const ON_TAG: String = "ON"
const OFF_TAG: String = "OFF"
## The kind of a rolled staff's row (`DevGifts.ROLLED`: the Rewards area's word for it).
const ROLLED: StringName = &"staff_roll"
## The registry folder of the roll tiers.
const ROLL_FOLDER: StringName = &"staff_rolls"
## A rolled staff's section, after the staffs' bag.
const ROLLED_SECTION: StringName = &"rolled"
const SECTION_WORDS: Dictionary = {
	&"staffs": "Staffs", &"rolled": "Rolled staffs", &"cards": "Cards", &"relics": "Relics",
	&"potions": "Potions", &"sigils": "Sigils", &"currency": "Currency",
	&"enemies": "Enemies", &"bosses": "Bosses", &"overlays": "Overlays", &"trials": "Trial runs", &"journey": "Journey",
	&"new_sounds": "New", &"music": "Music", &"rooms": "Rooms", &"effects": "Effects", &"held": "Held", &"menus": "Menus",
}
const BOSS_TAG: String = "BOSS"
const MINI_BOSS_TAG: String = "MINI BOSS"
const MINI_BOSS_STAGGER: StringName = &"mini_boss"


## The sections of tab `tab`, in order.
static func sections(tab: int) -> Array[StringName]:
	var out: Array[StringName] = []
	if tab == SOUNDS:
		return SOUND_SECTIONS.duplicate()
	if tab == TOOLS:
		out.append(OVERLAYS_SECTION)
		out.append(TRIALS_SECTION)
		out.append(JOURNEY_SECTION)
		return out
	if tab == SPAWN:
		for folder: StringName in EnemyBase.FOLDERS:
			out.append(folder)
		return out
	for bag: StringName in ItemKinds.BAGS:
		out.append(bag)
		if bag == ItemKinds.bag_of(ItemKinds.STAFF):
			out.append(ROLLED_SECTION)
	return out


## A section's word.
static func word_of(section: StringName) -> String:
	return String(SECTION_WORDS.get(section, String(section).capitalize()))


## The rows of `section` of tab `tab`, a card at `level`; `flags` says which tools are on (by id).
static func rows(tab: int, section: StringName, registry: RegistryScript, spells: SpellsScript, level: int = CardLevels.FIRST, flags: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if tab == TOOLS and section == TRIALS_SECTION:
		_trial_rows(registry, out)
		return out
	if tab == TOOLS and section == JOURNEY_SECTION:
		for row: Dictionary in flags.get(JOURNEY_SECTION, []):
			out.append(_row(JOURNEY, StringName(row["id"]), String(row["name"]), LootTier.COMMON, null, null, CardLevels.FIRST, String(row["tag"])))
		return out
	if tab == TOOLS:
		out.append(_row(TOOL, PERF_TOOL, "Performance overlay", LootTier.COMMON, null, null, CardLevels.FIRST, ON_TAG if bool(flags.get(PERF_TOOL, false)) else OFF_TAG))
		out.append(_row(TOOL, MEASURE_TOOL, "Measure performance", LootTier.COMMON))
		out.append(_row(TOOL, COPY_TOOL, "Copy performance report", LootTier.COMMON))
		out.append(_row(TOOL, ROW_TOOL, "Smooth late frames", LootTier.COMMON, null, null, CardLevels.FIRST, ON_TAG if TickRow.on else OFF_TAG))
		return out
	if registry == null:
		return out
	if tab == SPAWN:
		_enemy_rows(section, registry, out)
	elif section == ROLLED_SECTION:
		_rolled_rows(registry, out)
	else:
		for kind: StringName in ItemKinds.kinds_in(section):
			if kind == ItemKinds.STAFF:
				_premade_rows(registry, spells, out)
			_content_rows(kind, registry, spells, level, out)
	return out


## The rows of the Sounds tab's `section`, of the sounds `listed` by Feel; `trying` is the one that goes on.
static func sound_rows(section: StringName, listed: Array[Dictionary], trying: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for sound in listed:
		if StringName(sound["section"]) == section:
			var id := StringName(sound["id"])
			out.append(_row(SOUND, id, String(id), LootTier.COMMON, null, null, CardLevels.FIRST, PLAYING_TAG if id == trying else String(sound["tag"])))
	return out


## The command a Give row sends: `kind`, `id` and `level` (`dev_give_requested`).
static func give_of(row: Dictionary) -> Dictionary:
	return {"kind": StringName(row.get("kind", &"")), "id": StringName(row.get("id", &"")), "level": int(row.get("level", CardLevels.FIRST))}


## The id a Spawn row stands (`dev_spawn_requested`).
static func spawn_of(row: Dictionary) -> StringName:
	return StringName(row.get("id", &""))


## A key naming `row`, to keep the pick on it as the rows are made again.
static func key_of(row: Dictionary) -> String:
	return "%s/%s" % [row.get("kind", &""), row.get("id", &"")]


static func _row(kind: StringName, id: StringName, name: String, tier: int, icon: Texture2D = null, head: Texture2D = null, level: int = CardLevels.FIRST, tag: String = "") -> Dictionary:
	return {"kind": kind, "id": id, "name": name, "tier": tier, "icon": icon, "head": head, "level": level, "tag": tag}


static func _content_rows(kind: StringName, registry: RegistryScript, spells: SpellsScript, level: int, out: Array[Dictionary]) -> void:
	var lv: int = CardLevels.clamp_level(level) if kind == ItemKinds.CARD else CardLevels.FIRST
	for folder: StringName in ItemKinds.content_of(kind):
		for id: StringName in registry.get_ids(folder):
			var content: Resource = registry.get_resource(folder, id)
			if not ItemKinds.is_content(kind, content):
				continue
			if kind == ItemKinds.STAFF:
				var base := content as StaffBase
				var stack: ItemStack = ItemStack.of_staff(base)
				out.append(_row(kind, id, base.shown_name(), LootTier.of(stack, registry, spells), null, base.still_head()))
				continue
			var look: Dictionary = ItemLooks.of(kind, id, registry, spells)
			var small: Texture2D = look.get("icon_small") as Texture2D
			var icon: Texture2D = small if small != null else look.get("icon") as Texture2D
			out.append(_row(kind, id, String(look["name"]), LootTier.of_item(kind, id, registry, spells, lv), icon, null, lv))


static func _premade_rows(registry: RegistryScript, spells: SpellsScript, out: Array[Dictionary]) -> void:
	for folder: StringName in ItemKinds.premade_of(ItemKinds.STAFF):
		for id: StringName in registry.get_ids(folder):
			var premade: Resource = registry.get_resource(folder, id)
			if ItemKinds.kind_of(premade) != ItemKinds.STAFF:
				continue
			var stack: ItemStack = ItemKinds.stack_of(premade)
			var name: String = str(premade.call(&"shown_name")) if premade.has_method(&"shown_name") else ""
			if name == "":
				name = String(id).capitalize()
			out.append(_row(ItemKinds.STAFF, id, name, LootTier.of(stack, registry, spells), null, stack.staff.still_head() if stack.staff != null else null))


static func _rolled_rows(registry: RegistryScript, out: Array[Dictionary]) -> void:
	for tier in LootTier.TIERS.size():
		var id: StringName = LootTier.TIERS[tier]
		if registry.get_resource(ROLL_FOLDER, id) == null:
			continue
		out.append(_row(ROLLED, id, "%s staff" % LootTier.name_of(tier), tier))
	# A roll tier of no rarity's name (a later biome's rules) comes after them.
	for id: StringName in registry.get_ids(ROLL_FOLDER):
		if not LootTier.TIERS.has(id):
			out.append(_row(ROLLED, id, "%s staff" % String(id).capitalize(), LootTier.COMMON))


static func _trial_rows(registry: RegistryScript, out: Array[Dictionary]) -> void:
	if registry == null:
		return
	for id: StringName in registry.get_ids(RUN_FOLDER):
		var run := registry.get_resource(RUN_FOLDER, id) as RunDefinition
		if run != null and run.trial:
			out.append(_row(TRIAL, id, run.shown_name(), LootTier.COMMON, null, null, CardLevels.FIRST, TRIAL_TAG))


static func _enemy_rows(folder: StringName, registry: RegistryScript, out: Array[Dictionary]) -> void:
	for id: StringName in registry.get_ids(folder):
		var data := registry.get_resource(folder, id) as EnemyBase
		if data == null or data.scene == null:
			continue
		var tag: String = MINI_BOSS_TAG if data.stagger == MINI_BOSS_STAGGER else (BOSS_TAG if data.boss else "")
		out.append(_row(&"enemy", id, data.shown_name(), LootTier.COMMON, null, null, CardLevels.FIRST, tag))
