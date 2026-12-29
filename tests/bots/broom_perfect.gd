extends "res://tests/bots/wizard_perfect.gd"
## Whether the Old Broom's fight has a way out at all times (docs/milestones/boss-old-broom-2.md, "Swept Rows"): the
## wizard's search (wizard_perfect.gd, its arguments too) in the broom's own hall: a walk in which nobody is hit once,
## with no dash. Not run in the build.
##
##     godot --headless --fixed-fps 60 --path . --script res://tests/bots/broom_perfect.gd -- --phase=0 --seconds=12
##
## `--phase=N`: 0 its first, 1 and 2 the later ones.

## The boss and its hall (another boss's: castaway_perfect.gd).
var boss_id: StringName = &"old_broom"
var hall: StringName = &"boss_broom"


## In its hall, awake, at the phase asked for, everybody near enough to have woken it.
func stand() -> bool:
	for index in _players:
		var bot: BotScript = make_bot()
		if not bot.join(index, bot_mode(), root.get_node("PlayerInput"), _flow):
			fail("bot %d could not join" % (index + 1))
			return false
		_bots.append(bot)
	SessionRules.machine().boss_intros = 0
	var lair := StringName("perfect_%s_lair" % boss_id)
	var registry: Node = root.get_node("Registry")
	var data := registry.call("get_resource", &"bosses", boss_id) as EnemyBase
	data.biomes = [lair] as Array[StringName]
	# (A run of one room is at the first depth.)
	data.min_depth = 0
	var room := registry.call("get_resource", &"rooms", hall) as RoomBase
	_flow.set(&"run_id_to_play", PinnedRun.pin(registry, room, lair, RoomKind.FILL_MINI_BOSS if data.is_mini_boss() else RoomKind.FILL_BOSS))
	if not _flow.call("start_run", 0) or not await wait_for(func() -> bool: return _flow.call("get_wizard", _players - 1) != null and _first() != null):
		fail("its hall did not come")
		return false
	_boss = _first()
	for seat in _players:
		_wizards.append(_flow.call("get_wizard", seat) as Actor)
		_wizards[seat].set_place(_boss.place() + Vector2(30.0 * (seat - (_players - 1) * 0.5), 90.0))
	_wizard = _wizards[0]
	if not await wait_for(func() -> bool: return not _boss.is_spawning(), 1200):
		fail("it did not rise")
		return false
	if _phase > 0:
		_boss.health.health = _boss.health.max_health * _boss.data.phases[_phase - 1].health_below
		_boss.phases.begin(_phase - 1)
	return true
