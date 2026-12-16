extends "res://tests/support/suite.gd"
## The hub's Runedust counter (meta progression MP5d, hud/widgets/runedust_count.gd, wired by
## hud/panels/panels.gd): the pile's icon and the save's balance, shown only in the hub with a save in
## play, never in a run; right on landing (a quit run's Runedust too); a change rolls to its new number
## and the counter fades in and out, never jumping (docs/STYLE.md, "Smooth").

const CountScript := preload("res://hud/widgets/runedust_count.gd")
const EventsScript := preload("res://core/events/events.gd")
const UIFocusScript := preload("res://core/ui_focus/ui_focus.gd")
const HudScript := preload("res://hud/panels/panels.gd")
const HUD_SCENE_PATH: String = "res://hud/panels/panels.tscn"
const NO_SAVE: String = "user://test_no_save.cfg"
const PREFIX: String = "user://test_runedust_count_slot_"
const FRAME: float = 1.0 / 60.0


func _count() -> CountScript:
	var count := CountScript.new()
	root.add_child(own(count))
	return count


func test_it_fades_in_and_out_never_popping() -> void:
	var count := _count()
	check(not count.visible, "hidden at first")
	count.set_shown(true)
	count.step(FRAME)
	check(count.visible and count.alpha() > 0.0 and count.alpha() < 1.0, "fading in over frames (%s)" % count.alpha())
	for frame in 30:
		count.step(FRAME)
	check_equal(count.alpha(), 1.0, "then whole")
	count.set_shown(false)
	count.step(FRAME)
	check(count.visible and count.alpha() < 1.0 and count.alpha() > 0.0, "fading out over frames")
	for frame in 30:
		count.step(FRAME)
	check(not count.visible, "then hidden")


func test_a_change_rolls_to_its_number_and_landing_shows_it_at_once() -> void:
	var count := _count()
	count.set_balance(40, true)
	check_equal(count.shown_balance(), 40, "told at once: drawn as it stands")
	count.set_shown(true)
	count.set_balance(70)
	check_equal(count.shown_balance(), 40, "a change does not jump")
	var seen: Array[int] = []
	for frame in 40:
		count.step(FRAME)
		if seen.is_empty() or seen.back() != count.shown_balance():
			seen.append(count.shown_balance())
	check(seen.size() > 3 and seen.front() > 40 and seen.back() == 70, "it rolls up through whole numbers to 70 (%s)" % [seen])
	check(count.size.x > 0.0 and count.size.y >= 18.0, "a chip as tall as the icon's heap at 2x detail")


func test_the_hud_shows_the_save_s_balance_only_in_the_hub() -> void:
	var slots := SaveSlots.new(PREFIX)
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
	slots.create(0)
	slots.open(0).add_runedust(25)
	var bus := own(EventsScript.new()) as EventsScript
	var hud := (load(HUD_SCENE_PATH) as PackedScene).instantiate() as HudScript
	hud.events = bus
	hud.settings = SettingsFile.new(NO_SAVE)
	hud.ui_focus = own(UIFocusScript.new()) as UIFocusScript
	hud.slots = slots
	root.add_child(own(hud))
	var count := hud.find_child("RunedustCount", true, false) as CountScript
	check(count != null, "the HUD has the counter")
	bus.save_slot_chosen.emit(0)
	check(not count.is_wanted(), "not shown before the hub stands")
	bus.hub_changed.emit(true)
	check(count.is_wanted() and count.shown_balance() == 25, "in the hub: the save's balance at once")
	# A quit run's piles were the save's as each was taken: the hub it lands in shows them.
	bus.hub_changed.emit(false)
	check(not count.is_wanted(), "never in a run")
	bus.currency_changed.emit(&"runedust", 15)
	bus.hub_changed.emit(true)
	check_equal(count.shown_balance(), 40, "landing: right at once")
	bus.currency_changed.emit(&"runedust", -10)
	check_equal(count.balance(), 30, "a change in the hub (a payment) is told")
	for slot in SaveSlots.COUNT:
		slots.delete(slot)
