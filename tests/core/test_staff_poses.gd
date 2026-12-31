extends "res://tests/support/suite.gd"
## Staff animations (`CarrierCard.staff_pose`, played by `Spells.poses().staff_pose` and the rest): keys in
## the carrier's own time (wind-up, strike, a hold that repeats while the strike lasts, after),
## every channel, the strike ending with the carrier's last shot, a new cast starting from where
## the staff is, and the aim it turns from. Every real carrier has one. Cards are made in code and
## played in the combo arena with the real runtime.
const ArenaScript := preload("res://tests/content/spells/combo_arena.gd")

var arena: ArenaScript


func before_each() -> void:
	arena = ArenaScript.new(root)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)


func after_each() -> void:
	arena.free_all()


## A carrier card of the carrier `carrier` with `keys` as its staff animation, in the registry as `id`;
## its staff waits `wind_down` after it (long enough by default that its keys play at their own pace:
## `StaffPoses.leave_rate`).
func _card(id: StringName, carrier: StringName, keys: Array[Dictionary], lifetime: float = 0.3, wind_down: float = 1.0) -> CarrierCard:
	var carrier_card := CarrierCard.new()
	carrier_card.id = id
	carrier_card.display_name = String(id)
	carrier_card.complexity = 1
	carrier_card.carrier = carrier
	carrier_card.base_damage = 1
	carrier_card.speed = 100.0
	carrier_card.ray_length = 100.0
	carrier_card.lifetime = lifetime
	carrier_card.wind_down = wind_down
	carrier_card.staff_pose = keys
	arena.registry.call("get_ids", &"spells")  # the spells loaded (a folder loads when first asked for)
	(arena.registry.get("_resources")[&"spells"] as Dictionary)[id] = carrier_card
	return carrier_card


func _cast(id: StringName) -> void:
	arena.install_cards(0, 0, [id])
	check(arena.cast(0, 0), "%s is cast" % id)
	# The cast's carrier is launched on the next step.
	arena.run(1.0 / 60.0)


func test_every_channel_follows_its_keys_and_it_ends_on_the_aim() -> void:
	_card(&"posed", &"atom", [{"phase": "after", "at": 0.1, "turn": -40, "lift": 4, "push": -3, "glow": 0.5, "stretch": 0.3, "shake": 1.0, "ease": "out", "mood": "raised"}, {"phase": "after", "at": 0.3}] as Array[Dictionary])
	_cast(&"posed")
	arena.run(0.1)
	var pose: Vector3 = arena.spells.poses().staff_pose(0)
	check(absf(rad_to_deg(pose.x) + 40.0) < 4.0 and absf(pose.y - 4.0) < 0.5 and absf(pose.z + 3.0) < 0.5, "at its first key: %s" % pose)
	check(absf(arena.spells.poses().staff_glow(0) - 0.5) < 0.05, "glowing")
	check(absf(arena.spells.poses().staff_stretch(0) - 0.3) < 0.03, "stretched")
	check(absf(arena.spells.poses().staff_shake(0) - 1.0) < 0.1, "shaking")
	check_equal(arena.spells.poses().staff_mood(0), &"raised", "with its mood")
	arena.run(0.3)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "then over")
	check_equal(arena.spells.poses().staff_glow(0), 0.0, "and dark")


func test_a_hold_repeats_while_a_held_beam_lasts_and_ends_with_it() -> void:
	_card(&"held", &"beam", [{"phase": "hold", "at": 0.1, "glow": 1.0}, {"phase": "hold", "at": 0.2, "glow": 0.0}, {"phase": "after", "at": 0.1}] as Array[Dictionary], 1.0)
	_cast(&"held")
	var glows: Array[float] = []
	for n in 50:
		arena.run(1.0 / 60.0)
		glows.append(arena.spells.poses().staff_glow(0))
	var peaks: int = 0
	for n in range(1, glows.size() - 1):
		if glows[n] > 0.9 and glows[n] >= glows[n - 1] and glows[n] >= glows[n + 1]:
			peaks += 1
	check(peaks >= 3, "it pulses round and round through the beam's life: %d peaks" % peaks)
	arena.run(1.0)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "and is over after the beam")


func test_a_new_cast_starts_from_where_the_staff_is() -> void:
	_card(&"up", &"atom", [{"phase": "after", "at": 0.1, "lift": 10}, {"phase": "after", "at": 0.5, "lift": 10}, {"phase": "after", "at": 0.6}] as Array[Dictionary])
	_card(&"down", &"atom", [{"phase": "after", "at": 0.2, "lift": -4}, {"phase": "after", "at": 0.4}] as Array[Dictionary])
	_cast(&"up")
	arena.run(0.2)
	check(absf(arena.spells.poses().staff_pose(0).y - 10.0) < 0.5, "up")
	arena.install_cards(0, 1, [&"down"])
	arena.cast(0, 1)
	arena.run(1.0 / 60.0)
	check(arena.spells.poses().staff_pose(0).y > 8.0, "the next cast starts from up there, no jump: %s" % arena.spells.poses().staff_pose(0))


func test_it_turns_with_the_live_aim_unless_its_carrier_locks_the_aim_as_it_leaves() -> void:
	_card(&"loose", &"atom", [{"phase": "after", "at": 0.4, "lift": 2}, {"phase": "after", "at": 0.5}] as Array[Dictionary])
	_cast(&"loose")
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.DOWN)
	arena.run(0.1)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.DOWN, "a bolt's staff follows the aim")
	# (A foe's katana: a wizard's, a storm, goes on turning with the aim.)
	arena.install_cards(0, 1, [&"katana"], 0.0, true)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.cast(0, 1)
	arena.run(1.0 / 60.0)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.DOWN)
	arena.run(1.0 / 60.0)
	check(arena.spells.poses().staff_pose_dir(0).is_equal_approx(Vector2.DOWN), "a swing's wind-up turns with the aim (docs/milestones/cast-timing.md)")
	arena.run(0.12)
	arena.spells.set_aim(0, Vector2.ZERO, Vector2.RIGHT)
	arena.run(1.0 / 60.0)
	check(arena.spells.poses().staff_pose_dir(0).is_equal_approx(Vector2.DOWN), "and once it has left it keeps the aim it left with")


func test_every_carrier_moves_the_staff() -> void:
	for id: StringName in arena.registry.call("get_ids", &"spells"):
		var card: Resource = arena.registry.call("get_resource", &"spells", id)
		if card is CarrierCard:
			check(not (card as CarrierCard).staff_pose.is_empty(), "%s has a staff animation" % id)


## A broken cast (`StaffPoses.settle`, a stagger's interrupt) stops its animation where the staff is
## and eases it back to rest over SETTLE_SECONDS: no jump as it begins, between the two halfway, over
## once it is there. Another cast's tag changes nothing.
func test_a_broken_cast_eases_the_staff_back_to_rest() -> void:
	var card: CarrierCard = _card(&"broken", &"atom", [{"phase": "wind", "at": 0.1, "mood": "angry"}, {"phase": "wind", "at": 1.0, "turn": 60, "lift": 6, "glow": 1.0}, {"phase": "after", "at": 0.2}] as Array[Dictionary])
	card.wind_up = 1.0
	_cast(&"broken")
	arena.run(0.5)
	var poses: StaffPoses = arena.spells.poses()
	var before: Vector3 = poses.staff_pose(0)
	check(before.y > 1.0 and poses.staff_glow(0) > 0.2, "it winds up: %s" % before)
	var tag: int = int(poses.get("_pose_tag")[0])
	poses.settle(tag + 1)
	check_equal(poses.staff_pose(0), before, "another cast's tag changes nothing")
	poses.settle(tag)
	check_equal(poses.staff_mood(0), &"angry", "the mood does not drop at once")
	check(poses.staff_pose(0).is_equal_approx(before), "settling starts where the staff was, no jump: %s" % poses.staff_pose(0))
	arena.run(StaffPoses.SETTLE_SECONDS * 0.5)
	var half: Vector3 = poses.staff_pose(0)
	check(half.y > 0.05 and half.y < before.y and absf(half.x) < absf(before.x), "halfway back: %s" % half)
	check(poses.staff_glow(0) < 1.0, "its glow fading")
	check_equal(poses.staff_mood(0), &"angry", "its face keeps the cast's mood on the way")
	arena.run(StaffPoses.SETTLE_SECONDS)
	check_equal(poses.staff_pose_dir(0), Vector2.ZERO, "then at rest, over")


## A finished animation is known to be over (`StaffPoses._pose_ended`, so its looks stop walking its
## keys each step): a new cast plays again, and a snapshot that gives back an earlier clock plays it
## where that clock has it.
func test_an_animation_known_over_plays_again_when_cast_again_and_after_a_restore() -> void:
	_card(&"posed_again", &"atom", [{"phase": "after", "at": 0.1, "lift": 4}, {"phase": "after", "at": 0.3}] as Array[Dictionary], 0.3, 0.3)
	_cast(&"posed_again")
	arena.run(0.1)
	var during: float = float(arena.spells.get("_clock"))
	var lift: float = arena.spells.poses().staff_pose(0).y
	check(lift > 1.0, "it lifts while it plays: %s" % lift)
	arena.run(0.4)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "then it is over")
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "and stays over when asked again")
	# As a snapshot restore does: the state's clock back to while it played, then rebuild_derived.
	var after: float = float(arena.spells.get("_clock"))
	arena.spells.set("_clock", during)
	arena.spells.poses().rebuild_derived()
	check_equal(arena.spells.poses().staff_pose(0).y, lift, "a restore to an earlier clock shows it where it was")
	arena.spells.set("_clock", after)
	check_equal(arena.spells.poses().staff_pose_dir(0), Vector2.ZERO, "over again at the later clock")
	_cast(&"posed_again")
	arena.run(0.1)
	check(arena.spells.poses().staff_pose(0).y > 1.0, "cast again, it plays again")


## `read_look`, the one call a look makes every drawn frame, reads what every getter reads, at every
## step of an animation (a turning, lifting, glowing, stretched, shaking one with a mood), and false
## once it is over; `may_play` is false only when it surely plays none (performance, 2026-11-28).
func test_read_look_reads_what_the_getters_read() -> void:
	_card(&"posed", &"atom", [{"phase": "wind", "at": 0.5, "turn": 30, "lift": 2}, {"phase": "after", "at": 0.1, "turn": -40, "lift": 4, "push": -3, "glow": 0.5, "stretch": 0.3, "shake": 1.0, "ease": "out", "mood": "raised"}, {"phase": "after", "at": 0.3}] as Array[Dictionary])
	var poses: StaffPoses = arena.spells.poses()
	var out := PackedFloat32Array()
	out.resize(StaffPoses.Look.SIZE)
	check(not poses.may_play(0) and not poses.read_look(0, out), "none before its cast")
	_cast(&"posed")
	var played: int = 0
	for n in 40:
		arena.run(1.0 / 60.0)
		var playing: bool = poses.read_look(0, out)
		check(poses.may_play(0) or not playing, "may play while it plays (step %d)" % n)
		if not playing:
			check_equal(poses.staff_pose_dir(0), Vector2.ZERO, "over when it reads none (step %d)" % n)
			continue
		played += 1
		var pose: Vector3 = poses.staff_pose(0)
		var tint: Color = poses.staff_glow_tint(0)
		var mood: StringName = poses.staff_mood(0)
		var read: Array = [Vector2(out[StaffPoses.Look.DIR_X], out[StaffPoses.Look.DIR_Y]), Vector3(out[StaffPoses.Look.TURN], out[StaffPoses.Look.LIFT], out[StaffPoses.Look.PUSH]), out[StaffPoses.Look.GLOW], out[StaffPoses.Look.STRETCH], out[StaffPoses.Look.SHAKE], CarrierCard.POSE_MOODS[int(out[StaffPoses.Look.MOOD]) - 1] if out[StaffPoses.Look.MOOD] > 0.0 else &"", Color(out[StaffPoses.Look.TINT_R], out[StaffPoses.Look.TINT_G], out[StaffPoses.Look.TINT_B], out[StaffPoses.Look.TINT_A])]
		var got: Array = [poses.staff_pose_dir(0), pose, poses.staff_glow(0), poses.staff_stretch(0), poses.staff_shake(0), mood, tint]
		# Each as the 32-bit float its getter's number is stored as.
		for i in got.size():
			var want: Variant = got[i]
			if want is float:
				want = PackedFloat32Array([want])[0]
			check_equal(read[i], want, "part %d at step %d" % [i, n])
	check(played > 10, "it played for its after keys (%d steps)" % played)
	check(not poses.read_look(0, out) and not poses.may_play(0), "and is known over after")


## The looks' pass (perf plan F4): `begin_looks` reads every listed actor's animation into its row of
## `look_rows` as `read_look` reads it, and the native module's `BodyKernel.pose_looks` writes the
## bits `gd_read_looks` writes (the rows, which play, which are known over), at every step of
## animations in every phase (wind keys with a blow, a hold run round and round, after keys, each
## ease), on actors whose copies start at other times, turn to another side, lock their aim or not.
func test_the_looks_pass_reads_what_read_look_reads_native_and_twin_alike() -> void:
	var native_on: bool = WallSlide.kernel() != null and WallSlide.kernel().has_method(&"pose_looks")
	if not native_on and OS.get_environment("SPELLMERGE_NATIVE") == "required":
		check(false, "SPELLMERGE_NATIVE=required, but the native module is not loaded (ci/build/native.sh)")
	_card(&"wound", &"atom", [{"phase": "wind", "at": 0.3, "turn": 20, "lift": 1}, {"phase": "wind", "at": 1.0, "turn": 60, "lift": 3, "ease": "slam"}, {"phase": "after", "at": 0.1, "turn": -40, "push": -3, "glow": 0.5, "ease": "in", "mood": "angry"}, {"phase": "after", "at": 0.3, "stretch": 0.2, "ease": "out"}] as Array[Dictionary])
	_card(&"held", &"beam", [{"phase": "hold", "at": 0.1, "glow": 1.0, "shake": 0.5, "mood": "furious"}, {"phase": "hold", "at": 0.2, "glow": 0.0, "ease": "in"}, {"phase": "after", "at": 0.1}] as Array[Dictionary], 0.6)
	var poses: StaffPoses = arena.spells.poses()
	var ids := PackedInt32Array()
	for actor in 8:
		ids.append(actor)
	ids.append(-1)
	ids.append(SpellRuntime.ACTORS + 3)
	var one := PackedFloat32Array()
	one.resize(StaffPoses.Look.SIZE)
	var compared: int = 0
	var playing_seen: int = 0
	for card: StringName in [&"wound", &"held"]:
		_cast(card)
		for n in 70:
			# The live aim turning (an animation that turns with it reads it).
			arena.spells.set_aim(0, Vector2.ZERO, Vector2.from_angle(0.13 * n))
			arena.run(1.0 / 60.0)
			# Copies of actor 0's animation on actors 1-7, each started later, some turned the other way
			# and some locked to their cast's aim.
			for k in range(1, 8):
				poses._pose_start[k] = poses._pose_start[0] + 0.04 * k if is_finite(poses._pose_start[0]) else INF
				for name: String in ["_pose_wind", "_pose_strike", "_pose_lead", "_pose_blow", "_pose_dir", "_pose_tint", "_pose_turned", "_pose_tag"]:
					var column: Variant = poses.get(name)
					column[k] = column[0]
					poses.set(name, column)
				poses._pose_keys[k] = poses._pose_keys[0]
				poses._pose_spell[k] = poses._pose_spell[0]
				poses._pose_side[k] = -1 if k % 2 == 1 else 1
				poses._pose_lock[k] = 1 if k % 3 == 0 else 0
				for c in StaffPoses.POSE_CHANNELS:
					poses._pose_from[k * StaffPoses.POSE_CHANNELS + c] = poses._pose_from[c] + 0.5 * k
				poses._pose_ended[k] = 0
			var ended_before: PackedByteArray = poses._pose_ended.duplicate()
			var runs: Array[Array] = []
			for native: bool in ([true, false] if native_on else [false]):
				poses._pose_ended = ended_before.duplicate()
				poses.look_rows.fill(0.0)
				StaffPoses.looks_native = native
				poses.begin_looks(ids, ids.size())
				var rows: Array = []
				for actor in 8:
					var at: int = poses.look_row(actor)
					rows.append(var_to_bytes(poses.look_rows.slice(actor * StaffPoses.Look.SIZE, (actor + 1) * StaffPoses.Look.SIZE)) if at >= 0 else PackedByteArray())
				poses.end_looks()
				runs.append([rows, poses._pose_ended.duplicate()])
			StaffPoses.looks_native = true
			if native_on:
				check_equal(runs[0], runs[1], "%s step %d: the kernel's rows are the twin's" % [card, n])
			# The reference: each actor read alone, as a look outside a pass reads it.
			poses._pose_ended = ended_before.duplicate()
			for actor in 8:
				var playing: bool = poses.may_play(actor) and poses.read_look(actor, one)
				var want: PackedByteArray = var_to_bytes(one) if playing else PackedByteArray()
				check_equal(runs[0][0][actor], want, "%s step %d actor %d: the pass's row is read_look's" % [card, n, actor])
				compared += 1
				if playing:
					playing_seen += 1
	check(compared > 1000 and playing_seen > 200, "compared %d rows, %d playing" % [compared, playing_seen])


## A cast's staff animation is over by the time its staff may cast again (the owner, 2026-12-17:
## "the animations should play faster, so they still animate fully"): a ranged carrier's short pose
## whose `after` keys outlast its staff's delay plays them faster, reaching its last key as the next
## cast comes, each time, never cut short.
func test_cast_as_fast_as_it_can_a_ranged_pose_animates_fully_each_time() -> void:
	_card(&"recoil", &"atom", [{"phase": "after", "at": 0.06, "lift": 10, "push": -6}, {"phase": "after", "at": 0.24}] as Array[Dictionary], 0.3, 0.1)
	arena.install_cards(0, 0, [&"recoil"])
	var poses: StaffPoses = arena.spells.poses()
	for n in 3:
		check(arena.cast(0, 0), "cast %d" % n)
		arena.run(1.0 / 60.0)
		check(poses.staff_pose(0).y > 1.0 or n > 0, "it lifts as it plays: %s" % poses.staff_pose(0))
		check(arena.run_until_ready(0, 0), "its staff is ready again")
		var pose: Vector3 = poses.staff_pose(0)
		check(absf(pose.y) < 0.1 and absf(pose.z) < 0.1, "cast %d's pose is at its last key as the next is cast: %s" % [n, pose])


## The rates (`StaffPoses.rates_for`): none while all of it fits before the next cast; then its
## `after` keys faster first, its strike keeping its card's pace; then, up to their most, a strike
## that follows the animation too (a flail's whirl); never a strike that is its carrier's own working
## time (a beam's), and never slower than its keys.
func test_the_rates_fit_the_animation_before_the_next_cast() -> void:
	var keys: PackedFloat32Array = _packed([{"phase": "strike", "at": 1.0, "lift": 2}, {"phase": "after", "at": 0.4}] as Array[Dictionary])
	check(is_equal_approx(StaffPoses.after_of(keys), 0.4), "its after keys take 0.4 s")
	check_equal(StaffPoses.rates_for(keys, 0.1, 1.0, true), Vector2.ONE, "it fits: its own pace")
	check_equal(StaffPoses.rates_for(keys, 0.1, INF, true), Vector2.ONE, "no next cast known: its own pace")
	var after_only: Vector2 = StaffPoses.rates_for(keys, 0.1, 0.3, true)
	check(is_equal_approx(after_only.x, 1.0) and is_equal_approx(after_only.y, 2.0), "its after keys twice as fast, its strike at its pace: %s" % after_only)
	var both: Vector2 = StaffPoses.rates_for(keys, 1.0, 0.5, true)
	check(is_equal_approx(both.y, StaffPoses.AFTER_MOST) and is_equal_approx(1.0 / both.x + 0.4 / both.y, 0.5), "a long strike that follows goes faster too, all of it in the gap: %s" % both)
	var working: Vector2 = StaffPoses.rates_for(keys, 0.2, 0.25, false)
	check(is_equal_approx(working.x, 1.0) and is_equal_approx(working.y, StaffPoses.AFTER_MOST), "a strike that is its carrier's working time keeps its time, its after keys as fast as they go: %s" % working)
	check_equal(StaffPoses.rates_for(keys, 1.0, 0.5, false), Vector2.ONE, "a carrier still working when its staff casts again (a held beam): its own pace")
	check(StaffPoses.rates_for(keys, 1.0, 0.0, true).y >= StaffPoses.rates_for(keys, 1.0, 0.01, true).y, "a staff that may cast again at once: as fast as it goes")
	check(StaffPoses.rates_for(keys, 1.0, 0.0001, true).x <= StaffPoses.STRIKE_MOST, "at most STRIKE_MOST")
	check_equal(StaffPoses.faster(keys, 1.0), keys, "a rate of 1 plays its keys as they are")
	check(is_equal_approx(StaffPoses.after_of(StaffPoses.faster(keys, 2.0)), 0.2), "its after keys twice as soon")


## `keys` packed as a card packs its `staff_pose`.
func _packed(keys: Array[Dictionary]) -> PackedFloat32Array:
	var carrier_card := CarrierCard.new()
	carrier_card.staff_pose = keys
	return carrier_card.packed_pose()
