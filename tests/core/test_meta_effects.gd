extends "res://tests/support/suite.gd"
## The meta's effects (core/base: `MetaEffect`, `RulingSection`, `MetaRuling`, `StatEffect`,
## `RuleEffect`, `StarterCardEffect`, `WizardEffect`, `MetaEffects.of`; meta progression MP3b, docs/milestones/meta-progression.md, "An
## unlock or an upgrade is one folder"): each effect writes itself into its kind's section once per
## rank built, the sections made by the effects (none for the abstract base), so the ruling knows no
## kind; a meta of nothing rules nothing; a built id that is no entry holds nothing; the rules section
## changes a copy of a run's definition, never the registry's, and says its run-stat changes; each
## effect checks itself; the Tick works the ruling out at a run's start from the run's meta
## (`Sim.meta_ruling`), and a restore works it out again from the restored meta (derived, never
## stored).

const FramesScript := preload("res://core/sim/frames.gd")
const TickScript := preload("res://core/sim/tick.gd")
const RegistryScript := preload("res://core/registry/registry.gd")


## A stand-in for the registry: the hub entries by id, and no other content.
class Content:
	extends RefCounted
	var entries: Dictionary = {}

	func get_resource(folder: StringName, id: StringName) -> Resource:
		return entries.get(id, null) as Resource if folder == ContentPool.ENTRY_FOLDER else null

	func get_all(_folder: StringName) -> Array[Resource]:
		return []


## The ruling of `meta` with its entries found in `content` (through the run's pool, as the sim makes it).
func _ruled(meta: RunMeta, content: Object) -> MetaRuling:
	return MetaEffects.of(meta, ContentPool.of(content, meta) if content != null else null)


func _stat(stat: StringName, amount: float, how: StatChange.How = StatChange.How.ADD) -> StatEffect:
	var made := StatEffect.new()
	made.change = StatChange.make(stat, amount, how)
	return made


func _rule(change: RunRuleChange) -> RuleEffect:
	var made := RuleEffect.new()
	made.change = change
	return made


func _entry(id: StringName, effects: Array[MetaEffect]) -> MetaEntry:
	var made := MetaEntry.new()
	made.id = id
	made.ranks = 3
	made.effects = effects
	return made


func test_each_effect_writes_its_section_once_a_rank() -> void:
	var content := Content.new()
	var coins: StatEffect = _stat(&"start_coins", 15.0)
	var harder := RunRuleChange.make(&"", RunRuleChange.Target.SCALE_PLAYER_END, 0.5, RunRuleChange.How.ADD)
	content.entries[&"purse"] = _entry(&"purse", [coins, _rule(harder)] as Array[MetaEffect])
	content.entries[&"choices"] = _entry(&"choices", [_stat(&"reward_choices", 1.0)] as Array[MetaEffect])
	var meta := RunMeta.new()
	meta.set_rank(&"purse", 2)
	meta.set_rank(&"choices", 1)
	meta.set_rank(&"gone", 1)
	var ruling: MetaRuling = _ruled(meta, content)
	var stats: Array[StatChange] = StatsSection.changes_of(ruling)
	# The entries in id order (`RunMeta.built`), each effect once a rank.
	check_equal(stats.size(), 3, "one stats section for both entries: a change a rank")
	check(stats[0].stat == &"reward_choices" and stats[1] == coins.change and stats[2] == coins.change, "in the entries' id order, Full Purse's twice for its two ranks")
	check_equal(RunStats.whole_of(&"start_coins", stats), 30, "two ranks of +15 starting coins")
	check_equal(RunStats.whole_of(&"reward_choices", stats), 4, "and one more choice")
	var rules: RulesSection = RulesSection.of(ruling)
	check_equal(rules.changes.size(), 2, "the rule change twice, in its own section")
	check(ruling.section(&"wizard") == null, "a kind no effect wrote has no section")
	(content.entries[&"choices"] as MetaEntry).ranks = 1
	meta.set_rank(&"choices", 4)
	check_equal(RunStats.whole_of(&"reward_choices", StatsSection.changes_of(_ruled(meta, content))), 4, "a rank past the entry's ranks (an old save's) counts as its last")


func test_nothing_rules_nothing() -> void:
	var content := Content.new()
	content.entries[&"purse"] = _entry(&"purse", [_stat(&"start_coins", 15.0)] as Array[MetaEffect])
	check(_ruled(RunMeta.everything(), content).is_empty(), "a meta of nothing built (the tests' and bots') rules nothing")
	check(_ruled(null, content).is_empty(), "nor no meta")
	var meta := RunMeta.new()
	meta.set_rank(&"purse", 1)
	check(_ruled(meta, null).is_empty(), "nor no content")
	check(StatsSection.changes_of(null).is_empty() and RulesSection.of(null).changes.is_empty(), "a reader of no ruling reads nothing")
	check_equal(ContentPool.ENTRY_FOLDER, RegistryScript.META_FOLDER, "the entries are looked up in the registry's meta folder")
	var ruling := MetaRuling.new()
	MetaEffects.apply_all([MetaEffect.new()] as Array[MetaEffect], 3, ruling)
	check(ruling.is_empty(), "the abstract effect makes no section and writes nothing")
	MetaEffects.apply_all([_stat(&"start_coins", 1.0)] as Array[MetaEffect], 0, ruling)
	check(ruling.is_empty(), "a rank of 0 applies nothing")


func test_the_rules_section_changes_a_copy() -> void:
	var registry: RegistryScript = own(RegistryScript.new()) as RegistryScript
	registry.scan()
	var definition: RunDefinition = registry.get_resource(&"runs", &"crypt") as RunDefinition
	check(definition != null, "the crypt run")
	if definition == null:
		return
	var before: int = SimHash.of(definition)
	var section := RulesSection.new()
	check(section.applied_to(definition) == definition, "no change: the definition itself")
	section.changes.append(RunRuleChange.make(&"", RunRuleChange.Target.SCALE_PLAYER_END, 0.5, RunRuleChange.How.ADD))
	section.changes.append(RunRuleChange.make(&"", RunRuleChange.Target.SCALE_PLAYER_END, 0.5, RunRuleChange.How.ADD))
	var stat := RunRuleChange.make(&"", RunRuleChange.Target.RUN_STAT, 2.0, RunRuleChange.How.ADD)
	stat.stat = &"map_reveal"
	section.changes.append(stat)
	var played: RunDefinition = section.applied_to(definition)
	check(played != definition, "a copy")
	var end_before: float = definition.scaling.per_player.end if definition.scaling != null and definition.scaling.per_player != null else 1.0
	check(is_equal_approx(played.scaling.per_player.end, end_before + 1.0), "both changes applied, in order")
	check(played.changes.is_empty(), "the rules played are final")
	check_equal(SimHash.of(definition), before, "the registry's definition never changes")
	var stats: Array[StatChange] = section.stat_changes()
	check(stats.size() == 1 and stats[0].stat == &"map_reveal" and is_equal_approx(stats[0].amount, 2.0), "the run-stat change said as a stat change")


func test_each_effect_checks_itself() -> void:
	check(not StatEffect.new().problems("X").is_empty(), "a stat effect with no change")
	check(not _stat(&"no_such_row", 1.0).problems("X").is_empty(), "or a row RunStats has not")
	check(_stat(&"start_coins", 15.0).problems("X").is_empty(), "a row's change is well")
	check(not RuleEffect.new().problems("X").is_empty(), "a rule effect with no change")
	check(not _rule(RunRuleChange.make(&"some_flag", RunRuleChange.Target.ROOMS_MIN, 1.0)).problems("X").is_empty(), "or one naming a save flag")
	var stat := RunRuleChange.make(&"", RunRuleChange.Target.RUN_STAT, 1.0)
	stat.stat = &"no_such_row"
	check(not _rule(stat).problems("X").is_empty(), "or a run stat no row has")
	check(_rule(RunRuleChange.make(&"", RunRuleChange.Target.ROOMS_MIN, 1.0, RunRuleChange.How.ADD)).problems("X").is_empty(), "a plain rule change is well")
	var entry := _entry(&"broken", [StatEffect.new()] as Array[MetaEffect])
	check(not entry.problems().is_empty(), "an entry says its effects' problems")
	var none := StarterCardEffect.new()
	none.cards = 0
	check(not none.problems("X").is_empty(), "a starter card effect that adds nothing")
	check(StarterCardEffect.new().problems("X").is_empty(), "one that adds a card is well")
	check(not WizardEffect.new().problems("X").is_empty(), "a wizard effect naming no stat")
	check(not _wizard(&"no_such_stat", 500).problems("X").is_empty(), "or one the wizard has not")
	check(not _wizard(WizardSection.POWER, 0).problems("X").is_empty(), "or a share that adds nothing")
	check(_wizard(WizardSection.POWER, 300).problems("X").is_empty(), "a stat's share is well")


## The Armory's ranks (MP11): a starter card effect writes the `starter` section, its cards a rank
## added, two entries' together; an entry's share at a rank is worked out alone (`cards_at`).
func test_the_starter_section_counts_each_builds_rank_cards() -> void:
	var content := Content.new()
	var two := StarterCardEffect.new()
	two.cards = 2
	content.entries[&"kit"] = _entry(&"kit", [StarterCardEffect.new()] as Array[MetaEffect])
	content.entries[&"crate"] = _entry(&"crate", [two] as Array[MetaEffect])
	var meta := RunMeta.new()
	check_equal(StarterSection.cards_of(_ruled(meta, content)), 0, "none built: the builds as they are")
	check(_ruled(meta, content).section(StarterSection.ID) == null, "and no section")
	meta.set_rank(&"kit", 2)
	check_equal(StarterSection.cards_of(_ruled(meta, content)), 2, "a card a rank")
	meta.set_rank(&"crate", 1)
	check_equal(StarterSection.cards_of(_ruled(meta, content)), 4, "two entries' added")
	check_equal(StarterSection.cards_of(null), 0, "no ruling: none")
	var kit: MetaEntry = content.entries[&"kit"]
	check_equal([StarterSection.cards_at(kit.effects, 0), StarterSection.cards_at(kit.effects, 1), StarterSection.cards_at(kit.effects, 3)], [0, 1, 3], "an entry's share by rank")
	check_equal(StarterSection.cards_at([_stat(&"start_coins", 1.0)] as Array[MetaEffect], 2), 0, "another kind's: none")


func _wizard(stat: StringName, bp: int) -> WizardEffect:
	var made := WizardEffect.new()
	made.stat = stat
	made.share_bp = bp
	return made


## The tome (MP10): a wizard effect writes the `wizard` section, its share a rank added by stat, two
## entries of one stat together; an entry's shares at a rank are worked out alone (`shares_at`); a
## share is a multiplier (`times`).
func test_the_wizard_section_adds_each_stat_s_shares() -> void:
	var content := Content.new()
	content.entries[&"vigour"] = _entry(&"vigour", [_wizard(WizardSection.MOST_HEALTH, 500)] as Array[MetaEffect])
	content.entries[&"heart"] = _entry(&"heart", [_wizard(WizardSection.MOST_HEALTH, 200), _wizard(WizardSection.MOVE_SPEED, 300)] as Array[MetaEffect])
	var meta := RunMeta.new()
	check_equal(WizardSection.shares_of(_ruled(meta, content)), {} as Dictionary[StringName, int], "none built: the wizards as they are")
	meta.set_rank(&"vigour", 3)
	check_equal(WizardSection.shares_of(_ruled(meta, content)), {WizardSection.MOST_HEALTH: 1500} as Dictionary[StringName, int], "a share a rank")
	meta.set_rank(&"heart", 1)
	check_equal(WizardSection.shares_of(_ruled(meta, content)), {WizardSection.MOST_HEALTH: 1700, WizardSection.MOVE_SPEED: 300} as Dictionary[StringName, int], "two entries' added, by stat")
	check_equal(WizardSection.shares_of(null), {} as Dictionary[StringName, int], "no ruling: none")
	var vigour: MetaEntry = content.entries[&"vigour"]
	check_equal(WizardSection.shares_at(vigour.effects, 0), {} as Dictionary[StringName, int], "an entry's share at rank 0: none")
	check_equal(WizardSection.shares_at(vigour.effects, 2), {WizardSection.MOST_HEALTH: 1000} as Dictionary[StringName, int], "and at rank 2")
	check_equal(WizardSection.shares_at([_wizard(&"no_such_stat", 500)] as Array[MetaEffect], 1), {} as Dictionary[StringName, int], "a stat the wizard has not: nothing")
	check_equal([WizardSection.times(0), WizardSection.times(1500)], [1.0, 1.15], "a share is a multiplier")


func test_the_tick_rules_the_run_s_meta_at_its_start() -> void:
	var frames: FramesScript = root.get_node("Frames") as FramesScript
	var tick: TickScript = root.get_node("Tick") as TickScript
	var meta := RunMeta.new()
	meta.set_rank(&"full_purse", 2)
	frames.hold_meta(meta)
	tick.begin_run()
	check_equal(RunStats.whole_of(&"start_coins", StatsSection.changes_of(tick.sim.meta_ruling)), 30, "Full Purse built twice: 30 starting coins in the run's ruling")
	frames.hold_meta(null)
	tick.begin_run()
	check(tick.sim.meta_ruling.is_empty(), "the next run's meta (everything, nothing built) rules nothing")


func test_a_restore_rules_the_restored_meta_again() -> void:
	var tick: TickScript = root.get_node("Tick") as TickScript
	var sim := Sim.new()
	sim.meta_content = tick.registry
	sim.meta = RunMeta.new()
	sim.meta.set_rank(&"full_purse", 3)
	sim.rule_meta()
	var snapshot: Snapshot = Snapshot.take({"Sim": sim})
	check(snapshot.problems.is_empty(), "the sim's snapshot has no problems: %s" % [snapshot.problems])
	var before: int = SimHash.of(sim)
	sim.meta = RunMeta.everything()
	sim.rule_meta()
	check(sim.meta_ruling.is_empty(), "another meta, another ruling")
	snapshot.restore({"Sim": sim})
	check_equal(sim.meta.rank_of(&"full_purse"), 3, "the meta restored")
	check_equal(RunStats.whole_of(&"start_coins", StatsSection.changes_of(sim.meta_ruling)), 45, "and its ruling worked out again (rebuild_derived)")
	check_equal(SimHash.of(sim), before, "the ruling is no part of the hash")
	sim.meta_ruling = MetaRuling.new()
	check_equal(SimHash.of(sim), before, "whatever it holds")
