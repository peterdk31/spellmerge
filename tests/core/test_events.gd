extends "res://tests/support/suite.gd"
## Tests for core/events: the autoload is registered; every event exists, with the arguments
## listed below, and no signal is left out of the list; an event has its seat (`player`) or actor
## id (`caster`, `actor`, `killer`) first exactly when it is per-player or per-actor; NO_PLAYER is
## outside the seats; and signals reach listeners for all four player indices (on a bus of its
## own, freed after each test).

const EventsScript := preload("res://core/events/events.gd")

## Every event with its arguments in order, as [name, type]. A new signal in
## events.gd must be added here, or the test fails.
const EVENTS: Dictionary = {
	# Player intent from the HUD.
	&"play_requested": [["player", TYPE_INT]],
	&"staff_change_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["slot", TYPE_INT], ["card_id", TYPE_STRING_NAME], ["body", TYPE_INT], ["level", TYPE_INT]],
	&"staff_cards_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["cards", TYPE_ARRAY], ["body", TYPE_INT], ["levels", TYPE_PACKED_INT32_ARRAY]],
	&"reward_pick_requested": [["player", TYPE_INT], ["offer", TYPE_INT], ["choice", TYPE_INT]],
	&"reward_reroll_requested": [["player", TYPE_INT], ["offer", TYPE_INT]],
	&"map_teleport_requested": [["player", TYPE_INT], ["room", TYPE_INT]],
	&"boss_join_requested": [["player", TYPE_INT]],
	&"boss_join_offered": [["player", TYPE_INT], ["room", TYPE_INT], ["seconds", TYPE_FLOAT]],
	&"view_fade_told": [["player", TYPE_INT], ["darkness", TYPE_FLOAT]],
	&"map_pick_changed": [["player", TYPE_INT], ["room", TYPE_INT], ["ways", TYPE_PACKED_INT32_ARRAY]],
	&"map_full_shown": [["player", TYPE_INT], ["open", TYPE_BOOL]],
	&"quick_bind_requested": [["player", TYPE_INT], ["slot", TYPE_INT], ["bag", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["body", TYPE_INT]],
	&"quick_use_requested": [["player", TYPE_INT], ["slot", TYPE_INT]],
	&"sigil_put_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["id", TYPE_STRING_NAME], ["body", TYPE_INT]],
	&"sigil_take_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["id", TYPE_STRING_NAME], ["body", TYPE_INT]],
	&"relic_wear_requested": [["player", TYPE_INT], ["slot", TYPE_INT], ["id", TYPE_STRING_NAME], ["body", TYPE_INT]],
	&"relic_off_requested": [["player", TYPE_INT], ["slot", TYPE_INT], ["body", TYPE_INT]],
	&"map_frame_shown": [["player", TYPE_INT], ["frame", TYPE_RECT2I], ["open", TYPE_BOOL]],
	&"map_pick_shown": [["player", TYPE_INT], ["box", TYPE_RECT2I]],
	&"teleport_rooms_shown": [["player", TYPE_INT], ["rooms", TYPE_PACKED_INT32_ARRAY], ["at", TYPE_PACKED_VECTOR2_ARRAY]],
	&"teleport_reason_shown": [["player", TYPE_INT], ["why", TYPE_STRING_NAME]],
	&"wizard_teleported": [["player", TYPE_INT], ["from", TYPE_VECTOR2], ["to", TYPE_VECTOR2]],
	&"chamber_door_shown": [["door", TYPE_INT], ["area", TYPE_RECT2], ["way", TYPE_VECTOR2], ["kind", TYPE_STRING_NAME], ["lit", TYPE_BOOL], ["seats", TYPE_INT]],
	&"chamber_vote_shown": [["door", TYPE_INT], ["share", TYPE_FLOAT], ["held", TYPE_BOOL]],
	&"chamber_left": [["room", TYPE_INT]],
	&"wizard_choice_told": [["player", TYPE_INT], ["wizards", TYPE_ARRAY]],
	&"seat_move_requested": [["player", TYPE_INT], ["to", TYPE_INT]],
	&"wizard_pick_requested": [["player", TYPE_INT], ["wizard", TYPE_INT]],
	&"run_give_up_requested": [["player", TYPE_INT]],
	&"wizard_keep_requested": [["player", TYPE_INT], ["wizard", TYPE_INT], ["ticks", TYPE_INT]],
	&"door_vote_requested": [["player", TYPE_INT], ["door", TYPE_INT]],
	&"pause_requested": [["player", TYPE_INT], ["on", TYPE_INT]],
	&"hub_requested": [["player", TYPE_INT]],
	&"save_slot_chosen": [["slot", TYPE_INT]],
	&"run_continue_requested": [["player", TYPE_INT]],
	&"run_checkpoint_chosen": [["checkpoint", TYPE_OBJECT]],
	&"saved_run_asked": [["checkpoint", TYPE_OBJECT], ["told", TYPE_OBJECT]],
	&"run_checkpoint_asked": [["checkpoint", TYPE_OBJECT]],
	&"run_checkpoint_told": [["checkpoint", TYPE_OBJECT]],
	&"run_refill_requested": [["room", TYPE_INT], ["players", TYPE_INT]],
	&"run_moved_on": [["place", TYPE_STRING_NAME]],
	&"run_checkpoint_given": [["checkpoint", TYPE_OBJECT]],
	&"run_checkpoint_tried": [["checkpoint", TYPE_OBJECT]],
	&"main_menu_requested": [["player", TYPE_INT]],
	&"seat_leave_requested": [["player", TYPE_INT]],
	&"run_requested": [["player", TYPE_INT]],
	&"effect_slots_changed": [["slots", TYPE_INT]],
	&"screen_shake_changed": [["enabled", TYPE_BOOL]],
	&"screen_flash_changed": [["enabled", TYPE_BOOL]],
	&"split_screen_changed": [["mode", TYPE_INT]],
	&"text_size_changed": [["size", TYPE_INT]],
	&"frame_cap_changed": [["mode", TYPE_INT]],
	&"picture_enlarging_changed": [["mode", TYPE_INT]],
	&"hud_corners_changed": [["corners", TYPE_PACKED_INT32_ARRAY]],
	&"damage_numbers_changed": [["on", TYPE_BOOL]],
	&"projectile_cap_changed": [["cap", TYPE_INT]],
	&"shot_cap_requested": [["player", TYPE_INT], ["cap", TYPE_INT]],
	&"mote_cap_changed": [["cap", TYPE_INT]],
	&"mote_density_changed": [["density", TYPE_FLOAT]],
	&"floor_marks_changed": [["on", TYPE_BOOL]],
	&"enemy_telegraphs_changed": [["on", TYPE_BOOL]],
	&"boss_telegraphs_changed": [["on", TYPE_BOOL]],
	&"dark_halls_dim_changed": [["on", TYPE_BOOL]],
	&"hit_stop_changed": [["on", TYPE_BOOL]],
	&"hit_stop_requested": [["player", TYPE_INT], ["rule", TYPE_INT]],
	&"world_shown_requested": [["player", TYPE_INT]],
	&"place_act_requested": [["player", TYPE_INT], ["place", TYPE_STRING_NAME], ["row", TYPE_STRING_NAME], ["arg", TYPE_INT]],
	&"sim_rate_changed": [["on_30", TYPE_BOOL]],
	&"spell_light_changed": [["on", TYPE_BOOL]],
	&"shadows_changed": [["on", TYPE_BOOL]],
	&"ambient_particles_changed": [["on", TYPE_BOOL]],
	&"fog_changed": [["on", TYPE_BOOL]],
	&"effects_changed": [["mode", TYPE_INT]],
	&"effects_row_changed": [["row", TYPE_INT]],
	&"environment_interaction_changed": [["on", TYPE_BOOL]],
	&"ambience_volume_changed": [["percent", TYPE_INT]],
	&"music_volume_changed": [["percent", TYPE_INT]],
	&"sound_volume_changed": [["percent", TYPE_INT]],
	&"ui_volume_changed": [["percent", TYPE_INT]],
	&"ui_sound_requested": [["id", TYPE_STRING_NAME]],
	&"tailless_motes_changed": [["pool", TYPE_INT]],
	# Playing online.
	&"online_host_requested": [["player", TYPE_INT]],
	&"online_join_requested": [["player", TYPE_INT], ["code", TYPE_STRING]],
	&"online_answer_requested": [["player", TYPE_INT], ["code", TYPE_STRING]],
	&"online_leave_requested": [["player", TYPE_INT]],
	&"online_open_requested": [["player", TYPE_INT]],
	&"online_code_requested": [["player", TYPE_INT]],
	&"online_close_requested": [["player", TYPE_INT]],
	&"online_room_changed": [["state", TYPE_STRING_NAME], ["code", TYPE_STRING], ["left_s", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"play_load_requested": [],
	&"online_changed": [["phase", TYPE_STRING_NAME], ["code", TYPE_STRING], ["reason", TYPE_STRING_NAME], ["facts", TYPE_DICTIONARY]],
	&"online_line_changed": [["facts", TYPE_DICTIONARY], ["counters", TYPE_STRING]],
	# Devices.
	&"device_joined": [["player", TYPE_INT], ["device", TYPE_INT]],
	&"device_left": [["player", TYPE_INT], ["device", TYPE_INT]],
	&"pad_wait_requested": [["player", TYPE_INT], ["on", TYPE_INT]],
	# Items on the ground (items I6).
	&"item_take_requested": [["player", TYPE_INT], ["item", TYPE_INT]],
	&"shelf_buy_requested": [["player", TYPE_INT], ["item", TYPE_INT]],
	&"boss_intro_next_requested": [["player", TYPE_INT], ["page", TYPE_INT]],
	&"journey_walked_requested": [["player", TYPE_INT], ["place", TYPE_INT]],
	&"all_cards_requested": [["player", TYPE_INT]],
	&"dev_give_requested": [["player", TYPE_INT], ["kind", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["level", TYPE_INT]],
	&"dev_spawn_requested": [["player", TYPE_INT], ["id", TYPE_STRING_NAME]],
	&"tide_told": [["room", TYPE_INT], ["tide", TYPE_OBJECT], ["corner", TYPE_VECTOR2], ["inland", TYPE_VECTOR2], ["along", TYPE_VECTOR2], ["reaches", TYPE_PACKED_FLOAT32_ARRAY], ["seconds", TYPE_FLOAT]],
	&"body_washed": [["target", TYPE_OBJECT], ["way", TYPE_VECTOR2], ["speed", TYPE_FLOAT]],
	&"tide_moved": [["room", TYPE_INT], ["seconds", TYPE_FLOAT]],
	&"dev_run_requested": [["player", TYPE_INT], ["id", TYPE_STRING_NAME]],
	&"sounds_requested": [["player", TYPE_INT], ["ui", TYPE_ARRAY]],
	&"sounds_listed": [["rows", TYPE_ARRAY]],
	&"sound_try_requested": [["player", TYPE_INT], ["id", TYPE_STRING_NAME]],
	&"sound_light_requested": [["share", TYPE_FLOAT]],
	&"sound_tried": [["id", TYPE_STRING_NAME]],
	&"room_items_placed": [["room_id", TYPE_STRING_NAME], ["room", TYPE_INT], ["items", TYPE_ARRAY], ["at", TYPE_PACKED_VECTOR2_ARRAY]],
	&"item_drop_requested": [["actor", TYPE_INT], ["stack", TYPE_OBJECT]],
	&"ground_looked": [["actor", TYPE_INT], ["feet", TYPE_VECTOR2], ["reach", TYPE_FLOAT], ["sight", TYPE_OBJECT]],
	&"tide_looked": [["actor", TYPE_INT], ["at", TYPE_VECTOR2], ["look", TYPE_OBJECT]],
	&"cover_danger_looked": [["actor", TYPE_INT], ["at", TYPE_VECTOR2], ["reach", TYPE_FLOAT], ["sight", TYPE_OBJECT]],
	&"hit_room_asked": [["target", TYPE_OBJECT], ["room", TYPE_OBJECT]],
	&"hit_damage_asked": [["tag", TYPE_INT], ["shot", TYPE_INT], ["answer", TYPE_OBJECT]],
	&"actor_take_requested": [["actor", TYPE_INT], ["item", TYPE_INT]],
	&"ground_item_changed": [["item", TYPE_INT], ["at", TYPE_VECTOR2], ["view", TYPE_DICTIONARY]],
	&"item_near_changed": [["player", TYPE_INT], ["item", TYPE_INT], ["at", TYPE_VECTOR2], ["view", TYPE_DICTIONARY]],
	&"item_refused": [["player", TYPE_INT], ["item", TYPE_INT]],
	# The inventory menu (items I7).
	&"staff_hand_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["hand", TYPE_INT], ["body", TYPE_INT]],
	&"staff_equip_moving_requested": [["player", TYPE_INT], ["staff", TYPE_INT], ["hand", TYPE_INT], ["body", TYPE_INT]],
	&"bag_drop_requested": [["player", TYPE_INT], ["bag", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["staff", TYPE_INT], ["body", TYPE_INT], ["level", TYPE_INT]],
	&"bag_use_requested": [["player", TYPE_INT], ["bag", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["body", TYPE_INT]],
	&"inventory_refused": [["player", TYPE_INT], ["reason", TYPE_STRING]],
	&"inventory_announced": [["player", TYPE_INT], ["body", TYPE_INT]],
	&"pad_wait_changed": [["seats", TYPE_INT]],
	# Seats.
	&"seat_joined": [["player", TYPE_INT]],
	&"seat_left": [["player", TYPE_INT]],
	# Spells and combat.
	&"actor_cast": [["caster", TYPE_INT], ["actor", TYPE_OBJECT]],
	&"staff_shown": [["caster", TYPE_INT], ["actor", TYPE_OBJECT], ["staff", TYPE_INT]],
	&"spell_cast": [["player", TYPE_INT], ["spell_id", TYPE_STRING_NAME], ["origin", TYPE_VECTOR2], ["direction", TYPE_VECTOR2]],
	&"projectile_hit": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"walls_struck": [["points", TYPE_PACKED_VECTOR2_ARRAY], ["times", TYPE_PACKED_FLOAT32_ARRAY]],
	&"projectile_impact": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["direction", TYPE_VECTOR2]],
	&"projectile_expired": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"carrier_shown": [["caster", TYPE_INT], ["carrier_card", TYPE_STRING_NAME], ["origin", TYPE_VECTOR2], ["direction", TYPE_VECTOR2], ["length", TYPE_FLOAT], ["tint", TYPE_COLOR], ["look", TYPE_INT]],
	&"carrier_ended": [["caster", TYPE_INT], ["carrier_card", TYPE_STRING_NAME], ["at", TYPE_VECTOR2], ["direction", TYPE_VECTOR2], ["size", TYPE_FLOAT], ["tint", TYPE_COLOR], ["look", TYPE_INT]],
	&"carrier_spell_ended": [["caster", TYPE_INT], ["tag", TYPE_INT]],
	&"cue_shown": [["caster", TYPE_INT], ["cue", TYPE_STRING_NAME], ["at", TYPE_VECTOR2], ["direction", TYPE_VECTOR2], ["size", TYPE_FLOAT], ["tint", TYPE_COLOR], ["look", TYPE_INT]],
	&"build_refused": [["player", TYPE_INT], ["reason", TYPE_STRING]],
	&"bag_changed": [["player", TYPE_INT], ["bag", TYPE_STRING_NAME], ["ids", TYPE_ARRAY], ["counts", TYPE_PACKED_INT32_ARRAY], ["capacity", TYPE_INT], ["levels", TYPE_PACKED_INT32_ARRAY]],
	&"owned_staff_changed": [["player", TYPE_INT], ["staff", TYPE_INT], ["plan", TYPE_DICTIONARY]],
	&"hands_changed": [["player", TYPE_INT], ["hands", TYPE_PACKED_INT32_ARRAY]],
	&"quick_bound": [["player", TYPE_INT], ["slot", TYPE_INT], ["bag", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME]],
	&"relics_worn_changed": [["player", TYPE_INT], ["worn", TYPE_ARRAY]],
	&"item_recharging": [["player", TYPE_INT], ["bag", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["left", TYPE_FLOAT], ["whole", TYPE_FLOAT]],
	&"reaction_triggered": [["caster", TYPE_INT], ["reaction_id", TYPE_STRING_NAME], ["position", TYPE_VECTOR2], ["shot", TYPE_INT]],
	&"combo_cast": [["caster", TYPE_INT], ["combo", TYPE_STRING_NAME]],
	&"discharge_arc": [["caster", TYPE_INT], ["from", TYPE_VECTOR2], ["to", TYPE_VECTOR2]],
	&"damage_dealt": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["amount", TYPE_FLOAT], ["position", TYPE_VECTOR2]],
	&"status_applied": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["status_id", TYPE_STRING_NAME]],
	&"prop_state_changed": [["actor", TYPE_INT], ["state", TYPE_STRING_NAME]],
	&"prop_state_requested": [["actor", TYPE_INT], ["state", TYPE_STRING_NAME]],
	&"status_requested": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["status_id", TYPE_STRING_NAME], ["duration", TYPE_FLOAT], ["strength", TYPE_FLOAT]],
	&"floor_strike_requested": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["element", TYPE_STRING_NAME], ["damage", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"enemy_died": [["killer", TYPE_INT], ["enemy", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["shot", TYPE_INT]],
	&"body_fell": [["actor", TYPE_INT]],
	&"body_returned": [["actor", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"enemy_standing": [["enemy", TYPE_OBJECT]],
	&"adds_dismissed": [["actor", TYPE_INT], ["key", TYPE_INT]],
	&"adds_requested": [["actor", TYPE_INT], ["adds", TYPE_OBJECT], ["key", TYPE_INT], ["wave", TYPE_BOOL]],
	&"crumble_requested": [["actor", TYPE_INT]],
	&"burst_requested": [["actor", TYPE_INT], ["phase", TYPE_INT]],
	&"burst_paid": [["actor", TYPE_INT], ["data", TYPE_OBJECT], ["killer", TYPE_INT], ["position", TYPE_VECTOR2]],
	# Staffs (docs/milestones/M2-staffs.md, "Events").
	&"staff_changed": [["player", TYPE_INT], ["staff", TYPE_INT], ["plan", TYPE_DICTIONARY]],
	&"staff_cast": [["player", TYPE_INT], ["staff", TYPE_INT], ["origin", TYPE_VECTOR2], ["direction", TYPE_VECTOR2]],
	&"caster_move_requested": [["caster", TYPE_INT], ["mode", TYPE_STRING_NAME], ["move", TYPE_VECTOR2], ["seconds", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"caster_move_finished": [["caster", TYPE_INT], ["mode", TYPE_STRING_NAME], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["walled", TYPE_BOOL]],
	&"target_move_requested": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["to", TYPE_VECTOR2]],
	&"entity_spawn_requested": [["caster", TYPE_INT], ["kind", TYPE_STRING_NAME], ["position", TYPE_VECTOR2], ["seconds", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"entity_end_requested": [["caster", TYPE_INT], ["tag", TYPE_INT]],
	&"ghost_requested": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["seconds", TYPE_FLOAT]],
	&"entity_ended": [["caster", TYPE_INT], ["kind", TYPE_STRING_NAME], ["position", TYPE_VECTOR2], ["tag", TYPE_INT]],
	&"mana_refund_requested": [["caster", TYPE_INT], ["staff", TYPE_INT], ["amount", TYPE_FLOAT]],
	&"mana_spend_requested": [["caster", TYPE_INT], ["staff", TYPE_INT], ["amount", TYPE_FLOAT]],
	&"cast_fizzled": [["caster", TYPE_INT], ["staff", TYPE_INT]],
	&"cast_winding": [["caster", TYPE_INT], ["staff", TYPE_INT], ["carrier_card", TYPE_STRING_NAME], ["origin", TYPE_VECTOR2], ["direction", TYPE_VECTOR2], ["seconds", TYPE_FLOAT], ["tint", TYPE_COLOR], ["look", TYPE_INT], ["tag", TYPE_INT], ["cue", TYPE_STRING_NAME], ["look_cards", TYPE_ARRAY], ["look_seconds", TYPE_PACKED_FLOAT32_ARRAY]],
	&"body_pressed": [["actor", TYPE_INT]],
	&"aim_locked": [["caster", TYPE_INT], ["staff", TYPE_INT]],
	&"boss_shown": [["actor", TYPE_INT], ["boss_name", TYPE_STRING], ["lore", TYPE_STRING], ["marks", TYPE_PACKED_FLOAT32_ARRAY], ["has_intro", TYPE_BOOL]],
	&"boss_intro_opened": [["actor", TYPE_INT], ["boss_name", TYPE_STRING], ["lore", TYPE_STRING], ["intro", TYPE_OBJECT], ["page", TYPE_INT], ["fresh", TYPE_BOOL]],
	&"boss_intro_paged": [["page", TYPE_INT]],
	&"boss_intro_closed": [["actor", TYPE_INT]],
	&"boss_health_changed": [["actor", TYPE_INT], ["health", TYPE_FLOAT], ["max_health", TYPE_FLOAT]],
	&"boss_health_waits": [["actor", TYPE_INT], ["waits", TYPE_BOOL]],
	&"boss_hidden": [["actor", TYPE_INT]],
	&"boss_elements_told": [["actor", TYPE_INT], ["foe", TYPE_STRING_NAME], ["resists", TYPE_PACKED_FLOAT32_ARRAY]],
	&"boss_element_struck": [["actor", TYPE_INT], ["foe", TYPE_STRING_NAME], ["element", TYPE_STRING_NAME]],
	&"boss_buried": [["actor", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"bar_shown": [["actor", TYPE_INT], ["bar_name", TYPE_STRING], ["marks", TYPE_PACKED_FLOAT32_ARRAY]],
	&"boss_drawn": [["actor", TYPE_INT], ["box", TYPE_RECT2]],
	&"cast_left": [["caster", TYPE_INT], ["staff", TYPE_INT]],
	&"staff_left_behind": [["caster", TYPE_INT], ["staff", TYPE_INT], ["at", TYPE_VECTOR2], ["aim", TYPE_VECTOR2], ["seconds", TYPE_FLOAT]],
	&"cast_interrupted": [["caster", TYPE_INT], ["staff", TYPE_INT], ["tag", TYPE_INT]],
	&"mana_reserved": [["player", TYPE_INT], ["staff", TYPE_INT], ["amount", TYPE_FLOAT]],
	&"shot_blocked": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"shot_deflected": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"shield_blocked": [["actor", TYPE_INT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT]],
	&"actor_dazed": [["actor", TYPE_INT], ["seconds", TYPE_FLOAT]],
	&"stagger_changed": [["actor", TYPE_INT], ["share", TYPE_FLOAT], ["mark_share", TYPE_FLOAT], ["dazed", TYPE_BOOL]],
	&"barrier_changed": [["actor", TYPE_INT], ["charges", TYPE_INT], ["seconds", TYPE_FLOAT], ["tag", TYPE_INT], ["way", TYPE_VECTOR2], ["radius", TYPE_FLOAT]],
	&"floor_passed": [["casters", TYPE_PACKED_INT32_ARRAY], ["tags", TYPE_PACKED_INT64_ARRAY], ["elements", TYPE_ARRAY], ["at", TYPE_PACKED_VECTOR2_ARRAY]],
	&"floor_drained": [["number", TYPE_INT], ["element", TYPE_STRING_NAME], ["at", TYPE_PACKED_VECTOR2_ARRAY]],
	&"kill_landed": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"actor_hurt": [["actor", TYPE_INT], ["amount", TYPE_FLOAT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["kind", TYPE_STRING_NAME]],
	&"reaction_struck": [["caster", TYPE_INT], ["reaction_id", TYPE_STRING_NAME], ["target", TYPE_OBJECT], ["tag", TYPE_INT]],
	&"reaction_landed": [["caster", TYPE_INT], ["reaction_id", TYPE_STRING_NAME], ["target", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"wizard_shield_requested": [["caster", TYPE_INT], ["charges", TYPE_INT], ["seconds", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"pull_requested": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["radius", TYPE_FLOAT], ["strength", TYPE_FLOAT], ["tag", TYPE_INT], ["to", TYPE_VECTOR2]],
	&"well_pulled": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["reach", TYPE_FLOAT], ["core_strength", TYPE_FLOAT], ["edge_strength", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"well_engulfed": [["caster", TYPE_INT], ["position", TYPE_VECTOR2], ["reach", TYPE_FLOAT], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"prop_dig_requested": [["actor", TYPE_INT], ["dig", TYPE_OBJECT], ["toward", TYPE_VECTOR2]],
	&"props_raise_requested": [["actor", TYPE_INT], ["count", TYPE_INT]],
	&"tides_called": [["actor", TYPE_INT], ["tides", TYPE_ARRAY]],
	&"props_set_requested": [["actor", TYPE_INT], ["props", TYPE_OBJECT], ["phase", TYPE_INT]],
	&"prop_woken": [["actor", TYPE_INT], ["prop", TYPE_OBJECT]],
	&"prop_cut": [["caster", TYPE_INT], ["actor", TYPE_INT], ["direction", TYPE_VECTOR2]],
	&"prop_lopped": [["actor", TYPE_INT], ["picture", TYPE_OBJECT], ["region", TYPE_RECT2], ["at", TYPE_VECTOR2], ["feet", TYPE_FLOAT]],
	&"prop_swallowed": [["caster", TYPE_INT], ["prop", TYPE_OBJECT], ["position", TYPE_VECTOR2], ["health", TYPE_FLOAT], ["tag", TYPE_INT], ["shot", TYPE_INT]],
	&"hub_dark_shown": [["shown", TYPE_BOOL]],
	&"possess_requested": [["caster", TYPE_INT], ["target", TYPE_INT], ["seconds", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"reel_requested": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["strength", TYPE_FLOAT], ["tint", TYPE_COLOR], ["look", TYPE_INT]],
	&"lash_struck": [["caster", TYPE_INT], ["struck", TYPE_OBJECT], ["at", TYPE_VECTOR2]],
	&"carry_ended": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["carrier", TYPE_INT], ["way", TYPE_VECTOR2], ["pinned", TYPE_BOOL], ["tag", TYPE_INT]],
	&"possess_started": [["caster", TYPE_INT], ["actor", TYPE_INT]],
	&"possess_ended": [["caster", TYPE_INT], ["actor", TYPE_INT]],
	&"hit_landed": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["amount", TYPE_FLOAT], ["position", TYPE_VECTOR2], ["kind", TYPE_STRING_NAME], ["shot", TYPE_INT], ["card", TYPE_STRING_NAME]],
	&"heal_dealt": [["caster", TYPE_INT], ["target", TYPE_OBJECT], ["amount", TYPE_FLOAT], ["position", TYPE_VECTOR2]],
	&"damage_number_shown": [["actor", TYPE_INT], ["position", TYPE_VECTOR2], ["amount", TYPE_FLOAT], ["element", TYPE_STRING_NAME], ["kind", TYPE_STRING_NAME], ["rise", TYPE_FLOAT], ["seconds", TYPE_FLOAT], ["size", TYPE_FLOAT]],
	# Players.
	&"player_downed": [["player", TYPE_INT]],
	&"player_revived": [["player", TYPE_INT], ["reviver", TYPE_INT]],
	&"revive_progress": [["player", TYPE_INT], ["progress", TYPE_FLOAT]],
	&"player_stats_changed": [["player", TYPE_INT], ["health", TYPE_FLOAT], ["max_health", TYPE_FLOAT], ["mana", TYPE_FLOAT], ["max_mana", TYPE_FLOAT]],
	&"staffs_shut": [["player", TYPE_INT], ["left", TYPE_FLOAT], ["whole", TYPE_FLOAT]],
	&"staff_mana_changed": [["player", TYPE_INT], ["staff", TYPE_INT], ["mana", TYPE_FLOAT], ["max_mana", TYPE_FLOAT]],
	&"staff_sigils_live": [["player", TYPE_INT], ["staff", TYPE_INT], ["on", TYPE_BOOL]],
	&"player_joined": [["player", TYPE_INT]],
	&"player_left": [["player", TYPE_INT]],
	# Run and rooms.
	&"run_started": [["player_count", TYPE_INT]],
	&"run_ended": [["victory", TYPE_BOOL]],
	&"run_begun": [["run_id", TYPE_STRING_NAME], ["players", TYPE_INT]],
	&"run_foreseen": [["run_id", TYPE_STRING_NAME], ["players", TYPE_INT]],
	&"saved_run_foreseen": [["run_id", TYPE_STRING_NAME]],
	&"run_room_filled": [["room", TYPE_INT], ["enemies", TYPE_ARRAY], ["scale", TYPE_FLOAT], ["group", TYPE_INT], ["refill_at", TYPE_INT], ["stagger", TYPE_FLOAT], ["elites", TYPE_ARRAY], ["elite_staffs", TYPE_ARRAY], ["loot_scale", TYPE_FLOAT]],
	&"run_biome_chosen": [["map", TYPE_OBJECT]],
	&"run_room_scaled": [["scale", TYPE_FLOAT]],
	&"run_room_leveled": [["level", TYPE_FLOAT]],
	&"run_place_told": [["room", TYPE_INT], ["place", TYPE_INT]],
	&"run_place_harmed": [["bosses", TYPE_FLOAT], ["elites", TYPE_FLOAT], ["others", TYPE_FLOAT]],
	&"room_left": [["room", TYPE_INT]],
	&"room_entered": [["room_id", TYPE_STRING_NAME], ["room", TYPE_INT]],
	&"room_built": [["room_id", TYPE_STRING_NAME], ["room", TYPE_INT], ["layout_root", TYPE_OBJECT]],
	&"piece_laid": [["room_id", TYPE_STRING_NAME], ["room", TYPE_INT], ["layout_root", TYPE_OBJECT]],
	&"piece_unlaid": [["room", TYPE_INT]],
	&"world_joins_shown": [["sealed", TYPE_PACKED_INT32_ARRAY], ["mouths", TYPE_ARRAY], ["hidden", TYPE_PACKED_INT32_ARRAY], ["again", TYPE_BOOL]],
	&"last_door_shown": [["room", TYPE_INT], ["mouth", TYPE_RECT2], ["way", TYPE_VECTOR2], ["down", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"pocket_open_requested": [["actor", TYPE_INT], ["place", TYPE_VECTOR2], ["kind", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME]],
	&"pocket_opened": [["source", TYPE_INT], ["place", TYPE_VECTOR2]],
	&"pocket_closed": [["source", TYPE_INT], ["area", TYPE_RECT2]],
	&"pocket_portals_shown": [["sources", TYPE_PACKED_INT32_ARRAY], ["places", TYPE_PACKED_VECTOR2_ARRAY], ["ends", TYPE_PACKED_INT32_ARRAY], ["ready", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"biome_areas_told": [["areas", TYPE_ARRAY]],
	&"last_foe_told": [["who", TYPE_STRING_NAME]],
	&"last_fight_door_shown": [["standing", TYPE_BOOL], ["at", TYPE_VECTOR2]],
	&"floors_touched": [["elements", TYPE_ARRAY], ["points", TYPE_PACKED_VECTOR2_ARRAY], ["radii", TYPE_PACKED_FLOAT32_ARRAY]],
	&"floor_touched": [["caster", TYPE_INT], ["element", TYPE_STRING_NAME], ["at", TYPE_VECTOR2], ["radius", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"floor_shoved": [["caster", TYPE_INT], ["at", TYPE_VECTOR2], ["radius", TYPE_FLOAT], ["pull", TYPE_BOOL], ["tag", TYPE_INT]],
	&"floor_struck": [["caster", TYPE_INT], ["at", TYPE_VECTOR2], ["radius", TYPE_FLOAT], ["tag", TYPE_INT]],
	&"cover_changed": [["room", TYPE_INT], ["cells", TYPE_PACKED_INT32_ARRAY], ["states", TYPE_PACKED_INT32_ARRAY]],
	&"floor_lends_told": [["room", TYPE_INT], ["lends", TYPE_OBJECT]],
	&"element_lent": [["element", TYPE_STRING_NAME], ["at", TYPE_VECTOR2]],
	&"room_cleared": [["room_id", TYPE_STRING_NAME], ["room", TYPE_INT]],
	&"room_rewards_due": [["room", TYPE_INT], ["table", TYPE_STRING_NAME], ["spots", TYPE_PACKED_VECTOR2_ARRAY]],
	&"room_staffs_due": [["room", TYPE_INT], ["spots", TYPE_PACKED_VECTOR2_ARRAY]],
	&"special_room_opened": [["room", TYPE_INT], ["fill", TYPE_STRING_NAME], ["table", TYPE_STRING_NAME], ["area", TYPE_RECT2], ["spots", TYPE_PACKED_VECTOR2_ARRAY], ["board", TYPE_VECTOR2]],
	&"rooms_seen": [["seen", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"rooms_cleared": [["cleared", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"rooms_opened": [["opened", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"gates_shown": [["gates", TYPE_ARRAY], ["needs", TYPE_ARRAY], ["passed", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"gate_band_shown": [["band", TYPE_INT], ["gate", TYPE_STRING_NAME], ["area", TYPE_RECT2], ["way", TYPE_VECTOR2], ["state", TYPE_INT], ["room", TYPE_INT]],
	&"floor_break_requested": [["actor", TYPE_INT], ["how", TYPE_OBJECT]],
	&"floor_breaks_shown": [["room", TYPE_INT], ["how", TYPE_OBJECT], ["at", TYPE_VECTOR2], ["seconds", TYPE_FLOAT]],
	&"isle_shown": [["isle", TYPE_INT], ["room", TYPE_INT], ["kind", TYPE_STRING_NAME], ["stage", TYPE_INT], ["area", TYPE_RECT2], ["middle", TYPE_VECTOR2], ["plate", TYPE_VECTOR2], ["bridge", TYPE_RECT2]],
	&"isle_gifts_due": [["room", TYPE_INT], ["holds", TYPE_STRING_NAME], ["table", TYPE_STRING_NAME], ["spots", TYPE_PACKED_VECTOR2_ARRAY], ["open", TYPE_BOOL]],
	&"isle_bridged": [["room", TYPE_INT]],
	&"item_place_requested": [["stack", TYPE_OBJECT], ["place", TYPE_VECTOR2]],
	&"gate_passed": [["room", TYPE_INT], ["gate", TYPE_STRING_NAME]],
	&"trick_shown": [["room", TYPE_INT], ["trick", TYPE_STRING_NAME], ["middle", TYPE_VECTOR2], ["phase", TYPE_INT], ["seconds", TYPE_FLOAT], ["round_number", TYPE_INT], ["star", TYPE_INT], ["moves", TYPE_PACKED_BYTE_ARRAY], ["picks", TYPE_PACKED_INT32_ARRAY], ["right", TYPE_PACKED_BYTE_ARRAY], ["played", TYPE_PACKED_BYTE_ARRAY]],
	&"scarf_shown": [["room", TYPE_INT], ["places", TYPE_PACKED_VECTOR2_ARRAY], ["knots", TYPE_PACKED_BYTE_ARRAY], ["openers", TYPE_PACKED_INT32_ARRAY]],
	&"trick_rewards_due": [["room", TYPE_INT], ["table", TYPE_STRING_NAME], ["seats", TYPE_INT], ["coins", TYPE_PACKED_INT32_ARRAY], ["spots", TYPE_PACKED_VECTOR2_ARRAY]],
	&"lodger_shown": [["room", TYPE_INT], ["lodger", TYPE_STRING_NAME], ["at", TYPE_VECTOR2], ["seconds", TYPE_FLOAT], ["talk", TYPE_INT]],
	&"lodger_gift_due": [["room", TYPE_INT], ["lodger", TYPE_STRING_NAME], ["player", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"puzzle_shown": [["puzzle", TYPE_INT], ["type", TYPE_STRING_NAME], ["room", TYPE_INT], ["board", TYPE_RECT2], ["cols", TYPE_INT], ["cells", TYPE_PACKED_BYTE_ARRAY], ["path", TYPE_PACKED_VECTOR2_ARRAY], ["lit", TYPE_INT], ["goal", TYPE_PACKED_BYTE_ARRAY], ["spots", TYPE_PACKED_VECTOR2_ARRAY], ["solved", TYPE_BOOL], ["cause", TYPE_INT]],
	&"loading_started": [],
	&"loading_progressed": [["done", TYPE_INT], ["total", TYPE_INT]],
	&"loading_finished": [],
	&"view_settling_changed": [["settling", TYPE_BOOL]],
	&"view_settle_progressed": [["done", TYPE_INT], ["total", TYPE_INT]],
	&"world_waiting_changed": [["waiting", TYPE_BOOL]],
	&"run_restored": [["run_id", TYPE_STRING_NAME], ["room_id", TYPE_STRING_NAME]],
	&"online_party_told": [["told", TYPE_OBJECT]],
	&"online_rejoin_requested": [["player", TYPE_INT]],
	&"online_alone_requested": [["player", TYPE_INT]],
	&"online_way_back_asked": [],
	&"online_way_back_told": [["possible", TYPE_BOOL]],
	&"online_party_acted": [["machine", TYPE_INT], ["local", TYPE_INT], ["what", TYPE_INT], ["wizard", TYPE_INT]],
	&"online_party_shown": [["told", TYPE_OBJECT]],
	&"online_party_act_requested": [["spot", TYPE_INT], ["what", TYPE_INT], ["wizard", TYPE_INT]],
	&"online_coming_in_changed": [["coming", TYPE_BOOL], ["share", TYPE_FLOAT]],
	&"journey_opened": [["places", TYPE_ARRAY], ["from", TYPE_INT], ["to", TYPE_INT], ["fresh", TYPE_BOOL], ["staffs", TYPE_ARRAY]],
	&"journey_closed": [],
	&"start_stone_changed": [["standing", TYPE_INT], ["wizards", TYPE_INT], ["lit", TYPE_BOOL]],
	&"start_stone_placed": [["standing", TYPE_BOOL], ["at", TYPE_VECTOR2]],
	&"run_switch_changed": [["standing", TYPE_BOOL], ["at", TYPE_VECTOR2], ["run", TYPE_STRING_NAME], ["next", TYPE_STRING_NAME]],
	&"gather_door_shown": [["door", TYPE_INT], ["rule", TYPE_STRING_NAME], ["area", TYPE_RECT2], ["gathered", TYPE_INT], ["standing", TYPE_INT], ["held", TYPE_BOOL], ["open", TYPE_BOOL]],
	&"key_door_shown": [["door", TYPE_INT], ["area", TYPE_RECT2], ["open", TYPE_BOOL], ["room", TYPE_INT]],
	&"secret_rock_shown": [["rock", TYPE_INT], ["area", TYPE_RECT2], ["element", TYPE_STRING_NAME], ["broken", TYPE_BOOL], ["room", TYPE_INT]],
	&"secret_rune_shown": [["rune", TYPE_INT], ["at", TYPE_VECTOR2], ["back_at", TYPE_VECTOR2], ["element", TYPE_STRING_NAME], ["found", TYPE_BOOL]],
	&"key_shown": [["key", TYPE_INT], ["at", TYPE_VECTOR2], ["lying", TYPE_BOOL]],
	&"key_needed_shown": [["player", TYPE_INT], ["at", TYPE_VECTOR2], ["needed", TYPE_BOOL]],
	&"hub_changed": [["in_hub", TYPE_BOOL]],
	&"run_departure_changed": [["departing", TYPE_BOOL]],
	&"party_rising": [["rising", TYPE_BOOL]],
	&"door_voted": [["player", TYPE_INT], ["door", TYPE_INT]],
	&"difficulty_changed": [["level", TYPE_FLOAT]],
	# Rewards and progression.
	&"reward_rolled": [["player", TYPE_INT], ["offer", TYPE_INT], ["choices", TYPE_ARRAY], ["here", TYPE_BOOL]],
	&"reward_taken": [["player", TYPE_INT], ["offer", TYPE_INT], ["choice", TYPE_INT], ["reward", TYPE_DICTIONARY]],
	&"reward_refused": [["player", TYPE_INT], ["offer", TYPE_INT]],
	&"reward_rerolled": [["player", TYPE_INT], ["offer", TYPE_INT], ["choices", TYPE_ARRAY]],
	&"reward_reroll_refused": [["player", TYPE_INT], ["offer", TYPE_INT]],
	&"rewards_waiting_changed": [["player", TYPE_INT], ["offers", TYPE_ARRAY]],
	&"coin_changed": [["coin", TYPE_INT], ["at", TYPE_VECTOR2], ["lying", TYPE_BOOL]],
	&"item_picked_up": [["actor", TYPE_INT], ["kind", TYPE_STRING_NAME], ["id", TYPE_STRING_NAME], ["at", TYPE_VECTOR2]],
	&"shelf_changed": [["item", TYPE_INT], ["at", TYPE_VECTOR2], ["choice", TYPE_DICTIONARY], ["price", TYPE_INT], ["lying", TYPE_BOOL]],
	&"reward_item_changed": [["player", TYPE_INT], ["offer", TYPE_INT], ["at", TYPE_VECTOR2], ["lying", TYPE_BOOL], ["tier", TYPE_INT], ["table", TYPE_STRING_NAME]],
	&"reward_near_changed": [["player", TYPE_INT], ["offer", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"reward_menu_shown": [["player", TYPE_INT], ["offer", TYPE_INT], ["open", TYPE_BOOL]],
	&"shelf_near_changed": [["player", TYPE_INT], ["item", TYPE_INT], ["at", TYPE_VECTOR2], ["view", TYPE_DICTIONARY]],
	&"shelf_refused": [["player", TYPE_INT], ["item", TYPE_INT]],
	&"fountain_changed": [["room", TYPE_INT], ["area", TYPE_RECT2], ["left", TYPE_FLOAT], ["most", TYPE_FLOAT]],
	&"rooms_rewards_left": [["left", TYPE_PACKED_BYTE_ARRAY], ["again", TYPE_BOOL]],
	&"run_stats_told": [["player", TYPE_INT], ["stats", TYPE_DICTIONARY]],
	&"run_stats_ruled": [["changes", TYPE_ARRAY]],
	&"health_gift_requested": [["actor", TYPE_INT], ["heal", TYPE_FLOAT], ["more_most", TYPE_FLOAT]],
	&"unlock_gained": [["unlock_id", TYPE_STRING_NAME]],
	&"currency_changed": [["currency_id", TYPE_STRING_NAME], ["amount", TYPE_INT]],
	&"run_runedust_taken": [["run_seed", TYPE_INT], ["total", TYPE_INT]],
	&"deed_done": [["deed_id", TYPE_STRING_NAME]],
	&"meta_built": [["entry_id", TYPE_STRING_NAME], ["rank", TYPE_INT]],
	&"islet_raised": [["islet_id", TYPE_STRING_NAME]],
	&"folk_freed": [["player", TYPE_INT], ["folk_id", TYPE_STRING_NAME], ["position", TYPE_VECTOR2]],
	&"folk_gift_given": [["folk_id", TYPE_STRING_NAME], ["room", TYPE_INT], ["position", TYPE_VECTOR2]],
	&"folk_called": [["folk_id", TYPE_STRING_NAME], ["position", TYPE_VECTOR2]],
	&"folk_rescued": [["player", TYPE_INT], ["folk_id", TYPE_STRING_NAME]],
	&"run_prop_placed": [["room", TYPE_INT], ["prop", TYPE_STRING_NAME]],
	&"place_act_done": [["player", TYPE_INT], ["place", TYPE_STRING_NAME], ["row", TYPE_STRING_NAME], ["why", TYPE_STRING]],
	&"hub_meta_told": [["meta", TYPE_OBJECT]],
	&"pacts_changed": [["pacts", TYPE_ARRAY]],
	&"perks_changed": [["perks", TYPE_ARRAY]],
	&"pact_turned": [["pact_id", TYPE_STRING_NAME], ["on", TYPE_BOOL]],
	&"perk_turned": [["perk_id", TYPE_STRING_NAME], ["on", TYPE_BOOL]],
	&"place_near_changed": [["player", TYPE_INT], ["place", TYPE_STRING_NAME], ["at", TYPE_VECTOR2]],
	&"islet_shown": [["islet_id", TYPE_STRING_NAME], ["stage", TYPE_INT], ["ticks", TYPE_INT], ["socket", TYPE_VECTOR2], ["facing", TYPE_INT], ["bridge", TYPE_RECT2], ["area", TYPE_RECT2]],
	&"meta_told": [["runedust", TYPE_INT], ["deeds", TYPE_ARRAY], ["finds", TYPE_ARRAY], ["heartwood", TYPE_INT]],
	&"boss_beaten": [["run_seed", TYPE_INT], ["boss", TYPE_STRING_NAME], ["before", TYPE_INT], ["heartwood", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"dust_taken": [["player", TYPE_INT], ["amount", TYPE_INT]],
	&"dev_run_marked": [],
	&"dust_pile_changed": [["pile", TYPE_INT], ["at", TYPE_VECTOR2], ["amount", TYPE_INT], ["lying", TYPE_BOOL]],
	&"blueprint_changed": [["sheet", TYPE_INT], ["at", TYPE_VECTOR2], ["item_id", TYPE_STRING_NAME], ["tier", TYPE_INT], ["lying", TYPE_BOOL]],
	&"blueprint_taken": [["player", TYPE_INT], ["item_id", TYPE_STRING_NAME]],
	&"blueprint_kept": [["player", TYPE_INT], ["item_id", TYPE_STRING_NAME]],
	&"find_laid": [["staff_id", TYPE_STRING_NAME]],
	&"find_kept": [["staff_id", TYPE_STRING_NAME]],
	&"room_dust_due": [["room", TYPE_INT], ["dust", TYPE_INT], ["deeper", TYPE_INT]],
	&"rune_shrine_changed": [["room", TYPE_INT], ["at", TYPE_VECTOR2], ["waiting", TYPE_INT], ["shown", TYPE_BOOL]],
	&"room_fight_begun": [["room", TYPE_INT], ["seats", TYPE_PACKED_INT32_ARRAY]],
	&"room_foes_changed": [["room", TYPE_INT], ["foes", TYPE_INT]],
	&"loot_drop_requested": [["stack", TYPE_OBJECT], ["place", TYPE_VECTOR2], ["room", TYPE_INT]],
	&"walk_over_drop_requested": [["stack", TYPE_OBJECT], ["place", TYPE_VECTOR2], ["room", TYPE_INT]],
	&"card_sell_requested": [["player", TYPE_INT], ["card", TYPE_STRING_NAME], ["level", TYPE_INT]],
	&"altar_reroll_requested": [["player", TYPE_INT], ["altar", TYPE_INT]],
	&"altar_rerolled": [["altar", TYPE_INT]],
	&"altar_reroll_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"card_sold": [["player", TYPE_INT], ["card", TYPE_STRING_NAME], ["coins", TYPE_INT]],
	&"card_merge_requested": [["player", TYPE_INT], ["card", TYPE_STRING_NAME], ["level", TYPE_INT]],
	&"card_hat_told": [["room", TYPE_INT], ["middle", TYPE_VECTOR2], ["seats", TYPE_INT]],
	&"card_give_requested": [["player", TYPE_INT], ["card", TYPE_STRING_NAME], ["level", TYPE_INT]],
	&"card_given": [["player", TYPE_INT], ["room", TYPE_INT], ["card", TYPE_STRING_NAME], ["level", TYPE_INT], ["way", TYPE_INT], ["got", TYPE_STRING_NAME], ["got_level", TYPE_INT], ["count", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"card_give_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"card_hat_near_changed": [["player", TYPE_INT], ["near", TYPE_BOOL], ["at", TYPE_VECTOR2], ["cards", TYPE_ARRAY]],
	&"card_merged": [["player", TYPE_INT], ["card", TYPE_STRING_NAME], ["level", TYPE_INT], ["coins", TYPE_INT], ["at", TYPE_VECTOR2]],
	&"card_merge_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"merger_shown": [["room", TYPE_INT], ["at", TYPE_VECTOR2], ["shown", TYPE_BOOL]],
	&"merger_near_changed": [["player", TYPE_INT], ["near", TYPE_BOOL], ["at", TYPE_VECTOR2], ["pairs", TYPE_ARRAY]],
	&"staff_send_requested": [["player", TYPE_INT], ["number", TYPE_INT], ["instead", TYPE_INT]],
	&"staff_given": [["staff", TYPE_OBJECT]],
	&"staff_grown": [["peg", TYPE_INT], ["staff", TYPE_OBJECT]],
	&"staff_sent_home": [["player", TYPE_INT], ["staff", TYPE_OBJECT], ["instead", TYPE_OBJECT], ["at", TYPE_VECTOR2]],
	&"staff_send_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"sendoff_near_changed": [["player", TYPE_INT], ["near", TYPE_BOOL], ["at", TYPE_VECTOR2], ["staffs", TYPE_ARRAY], ["rack", TYPE_ARRAY]],
	&"rack_take_requested": [["player", TYPE_INT], ["peg", TYPE_INT]],
	&"rack_looked": [["player", TYPE_INT], ["peg", TYPE_INT]],
	&"rack_told": [["stands", TYPE_BOOL], ["at", TYPE_VECTOR2], ["staffs", TYPE_ARRAY], ["takes", TYPE_PACKED_INT32_ARRAY]],
	&"rack_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"card_sell_refused": [["player", TYPE_INT], ["reason", TYPE_STRING_NAME]],
	&"relics_changed": [["actor", TYPE_INT], ["effects", TYPE_OBJECT]],
	&"relics_asked": [["actor", TYPE_INT]],
	&"starter_pick_requested": [["player", TYPE_INT], ["build", TYPE_STRING_NAME]],
	&"starter_picked": [["player", TYPE_INT], ["build", TYPE_STRING_NAME]],
	&"armory_shown": [["places", TYPE_PACKED_VECTOR2_ARRAY], ["builds", TYPE_ARRAY]],
	&"armory_near_changed": [["player", TYPE_INT], ["build", TYPE_STRING_NAME], ["at", TYPE_VECTOR2]],
	# The run's end (run loop RL9).
	&"run_outcome_decided": [["victory", TYPE_BOOL]],
	&"run_outcome_reached": [["victory", TYPE_BOOL]],
	&"run_summary_told": [["rows", TYPE_ARRAY]],
	# The run's own ending (the wizard's castle CS9).
	&"run_best_asked": [],
	&"run_best_told": [["seats", TYPE_PACKED_INT32_ARRAY]],
	&"ending_opened": [["seat", TYPE_INT], ["fell_at", TYPE_VECTOR2], ["ticks", TYPE_INT], ["fresh", TYPE_BOOL], ["farewell", TYPE_BOOL]],
	&"ending_beat_told": [["beat", TYPE_INT]],
	&"ending_closed": [],
	&"ending_skip_requested": [["player", TYPE_INT]],
	&"last_foe_called": [["who", TYPE_STRING_NAME]],
	&"waking_told_requested": [["player", TYPE_INT]],
	&"coins_spent": [["player", TYPE_INT], ["coins", TYPE_INT]],
	# The guide's speech and the awakening (hub awakening HA-N).
	&"guide_placed": [["actor", TYPE_INT], ["at", TYPE_VECTOR2], ["lines", TYPE_OBJECT]],
	&"guide_near_changed": [["seats", TYPE_INT]],
	&"awakening_pulsed": [["level", TYPE_INT], ["origin", TYPE_VECTOR2]],
	&"awakening_level": [["level", TYPE_INT]],
	&"speech_changed": [["actor", TYPE_INT], ["line", TYPE_STRING]],
}

## Events about the run, a room or the account, with no seat and no actor.
const NOT_PER_PLAYER: Array[StringName] = [
	&"floor_passed", &"floors_touched", &"walls_struck", &"floor_drained", &"floor_lends_told", &"element_lent", &"save_slot_chosen",
	&"run_checkpoint_chosen", &"saved_run_asked", &"run_checkpoint_asked", &"run_checkpoint_told", &"run_checkpoint_given", &"run_checkpoint_tried", &"run_refill_requested", &"run_moved_on",
	&"run_started", &"run_ended", &"run_begun", &"last_foe_called", &"run_foreseen", &"saved_run_foreseen", &"run_room_filled", &"run_prop_placed", &"run_biome_chosen", &"run_room_scaled", &"run_room_leveled", &"run_place_told", &"run_place_harmed", &"run_stats_ruled", &"coin_changed", &"shelf_changed", &"fountain_changed", &"key_shown", &"room_rewards_due", &"room_staffs_due", &"special_room_opened", &"room_left", &"gather_door_shown", &"chamber_door_shown", &"chamber_vote_shown", &"chamber_left", &"key_door_shown", &"secret_rock_shown", &"secret_rune_shown", &"room_entered", &"room_built", &"piece_laid", &"piece_unlaid", &"biome_areas_told", &"last_foe_told", &"last_fight_door_shown", &"world_joins_shown", &"last_door_shown", &"pocket_opened", &"pocket_closed", &"pocket_portals_shown", &"cover_changed", &"tide_told", &"tide_moved", &"body_washed", &"room_cleared", &"rooms_seen", &"rooms_cleared", &"rooms_opened", &"gates_shown", &"gate_passed", &"gate_band_shown", &"puzzle_shown", &"trick_shown", &"scarf_shown", &"trick_rewards_due", &"lodger_shown", &"lodger_gift_due", &"card_hat_told", &"rooms_rewards_left", &"start_stone_changed", &"start_stone_placed", &"run_switch_changed", &"hub_changed", &"run_departure_changed", &"party_rising", &"pad_wait_changed",
	&"room_items_placed", &"ground_item_changed", &"enemy_standing", &"boss_intro_paged",
	&"dev_run_marked", &"dust_pile_changed", &"blueprint_changed", &"find_laid", &"find_kept", &"boss_beaten", &"meta_built", &"islet_raised", &"islet_shown", &"folk_gift_given", &"folk_called", &"hub_meta_told", &"pacts_changed", &"perks_changed", &"pact_turned", &"perk_turned", &"room_dust_due", &"rune_shrine_changed",
	&"room_fight_begun", &"room_foes_changed", &"loot_drop_requested", &"walk_over_drop_requested", &"altar_rerolled", &"merger_shown", &"armory_shown", &"rack_told", &"staff_given", &"staff_grown", &"run_outcome_decided", &"run_outcome_reached", &"run_summary_told",
	&"sounds_listed", &"sound_light_requested", &"sound_tried",
	&"run_best_asked", &"run_best_told", &"ending_opened", &"ending_beat_told", &"ending_closed",
	&"floor_breaks_shown", &"isle_shown", &"isle_gifts_due", &"isle_bridged", &"item_place_requested",
	&"guide_near_changed", &"awakening_pulsed", &"awakening_level", &"hub_dark_shown",
	&"hit_room_asked", &"hit_damage_asked",
	&"loading_started", &"loading_progressed", &"loading_finished", &"view_settling_changed", &"view_settle_progressed", &"world_waiting_changed", &"run_restored", &"online_coming_in_changed", &"online_party_told", &"online_party_acted", &"online_party_shown", &"online_party_act_requested", &"online_way_back_asked", &"online_way_back_told", &"journey_opened", &"journey_closed",
	&"run_runedust_taken", &"play_load_requested", &"online_changed", &"online_room_changed", &"online_line_changed", &"effect_slots_changed", &"screen_shake_changed", &"screen_flash_changed", &"split_screen_changed", &"text_size_changed", &"frame_cap_changed", &"picture_enlarging_changed", &"hud_corners_changed", &"damage_numbers_changed", &"projectile_cap_changed", &"mote_cap_changed", &"mote_density_changed", &"floor_marks_changed", &"enemy_telegraphs_changed", &"boss_telegraphs_changed", &"dark_halls_dim_changed", &"hit_stop_changed", &"sim_rate_changed", &"spell_light_changed", &"shadows_changed", &"ambient_particles_changed", &"fog_changed", &"effects_changed", &"effects_row_changed", &"environment_interaction_changed", &"ambience_volume_changed", &"music_volume_changed", &"sound_volume_changed", &"ui_volume_changed", &"ui_sound_requested", &"tailless_motes_changed", &"difficulty_changed", &"unlock_gained", &"currency_changed", &"deed_done", &"meta_told",
]

## The names of a first argument that is a seat (`player`) or an actor id (the rest).
const FIRST_KEYS: Array[String] = ["player", "caster", "actor", "killer"]

var received: Array[int] = []


func before_each() -> void:
	received.clear()


func _on_player(player: int) -> void:
	received.append(player)


## The signals events.gd declares, as name -> its argument list.
func _signals() -> Dictionary[StringName, Array]:
	var signals: Dictionary[StringName, Array] = {}
	var script: Script = EventsScript
	for info: Dictionary in script.get_script_signal_list():
		signals[StringName(info["name"])] = info["args"]
	return signals


func test_the_events_autoload_is_registered() -> void:
	var path: String = str(ProjectSettings.get_setting("autoload/Events", ""))
	check_equal(path, "*res://core/events/events_host.gd", "autoload Events is registered")


func test_every_listed_event_exists() -> void:
	var signals: Dictionary[StringName, Array] = _signals()
	for event: StringName in EVENTS:
		check(signals.has(event), "signal %s exists" % event)


func test_every_event_takes_its_listed_arguments() -> void:
	var signals: Dictionary[StringName, Array] = _signals()
	for event: StringName in EVENTS:
		if not signals.has(event):
			continue
		var expected: Array = EVENTS[event]
		var args: Array = signals[event]
		check(args.size() == expected.size(), "%s takes %d arguments, got %d" % [event, expected.size(), args.size()])
		for i in mini(args.size(), expected.size()):
			check(args[i]["name"] == expected[i][0] and args[i]["type"] == expected[i][1],
				"%s argument %d is %s (type %d), got %s (type %d)" % [event, i, expected[i][0], expected[i][1], args[i]["name"], args[i]["type"]])


func test_an_event_has_a_seat_or_actor_first_exactly_when_it_is_per_player() -> void:
	for event: StringName in EVENTS:
		var expected: Array = EVENTS[event]
		var has_player: bool = not NOT_PER_PLAYER.has(event)
		var first: String = "" if expected.is_empty() else expected[0][0]
		check(has_player == FIRST_KEYS.has(first),
			"%s has a seat or an actor id first exactly when it is per-player or per-actor" % event)


func test_every_signal_in_events_is_listed_here() -> void:
	for event: StringName in _signals():
		check(EVENTS.has(event), "signal %s in events.gd is covered by this test" % event)


func test_no_player_is_outside_the_seats_and_actor_ids() -> void:
	check_equal(EventsScript.NO_PLAYER, -1, "NO_PLAYER is -1, outside the seats and the actor ids")


func test_play_requested_reaches_a_listener_for_every_seat() -> void:
	var bus: EventBus = own(EventsScript.new())
	bus.play_requested.connect(_on_player)
	for player in 4:
		bus.play_requested.emit(player)
	check_equal(received, [0, 1, 2, 3] as Array[int], "play_requested reaches the listener for players 0-3")


func test_player_events_keep_the_player_index() -> void:
	var bus: EventBus = own(EventsScript.new())
	bus.player_downed.connect(_on_player)
	bus.player_joined.connect(_on_player)
	for player in 4:
		bus.player_downed.emit(player)
		bus.player_joined.emit(player)
	check_equal(received, [0, 0, 1, 1, 2, 2, 3, 3] as Array[int], "player events keep the player index")
