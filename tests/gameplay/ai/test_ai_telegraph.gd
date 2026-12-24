extends "res://tests/support/suite.gd"
## The imp's telegraph and poses (gameplay/ai's CreatureLook, reading its AIController;
## content/enemies/ember_imp, the Cinder Rod): the warning comes before the shot for as long as
## its staff winds up (docs/milestones/cast-timing.md), the aim follows the target, the line, lane and arrowhead show where the shot goes and how close it is, and the
## windup and hurt poses never change when damage lands. The strays' faces carry their mood
## (living staffs H5), so no stray has pose strips; the poses are tested on strips made in code.
## Enemies telegraph, allies don't (owner, 2026-11-01): the same AI on the players' team casts the
## step its staff is ready, with no telegraph and no furious face.

const Fixture := preload("res://tests/gameplay/ai/ai_fixture.gd")
const EventsScript := preload("res://core/events/events.gd")

const BODY_ART: Texture2D = preload("res://content/enemies/training_dummy/dummy@2x.png")

var fx: Fixture


func before_each() -> void:
	fx = Fixture.new(root, 1)


func after_each() -> void:
	fx.free_all()


## A plain strip of `frames` 32 px frames.
func _strip(frames: int) -> Texture2D:
	return ImageTexture.create_from_image(Image.create(32 * frames, 32, false, Image.FORMAT_RGBA8))


## An imp of one sprite (loose parts have no poses) facing the player, its look given a two-frame
## windup strip and a one-frame hurt pose.
func _posed_imp() -> Actor:
	fx.players[0].set_local_place(Vector2(80.0, 0.0))
	var imp: Actor = fx.enemy(Fixture.one_sprite(BODY_ART), Fixture.ImpData)
	Fixture.look(imp).windup_texture = _strip(2)
	Fixture.look(imp).hurt_texture = _strip(1)
	return imp


func test_windup_starts_in_range_without_a_shot() -> void:
	var imp: Actor = fx.imp_facing_player()
	check(not Fixture.ai(imp).is_telegraphing() and Fixture.ai(imp).telegraph_progress() == 0.0, "not telegraphing before it sees a player")
	imp.step(Fixture.STEP)
	check(Fixture.ai(imp).is_telegraphing(), "in range, the windup starts")
	check_equal(fx.projectiles.get_count(), 0, "no shot at the start of the windup")


func test_shot_leaves_exactly_when_the_telegraph_ends() -> void:
	var imp: Actor = fx.imp_facing_player()
	imp.step(Fixture.STEP)
	var steps: int = int(Fixture.ai(imp).windup_time / Fixture.STEP)
	fx.run(imp, steps - 2)
	check(Fixture.ai(imp).is_telegraphing() and fx.projectiles.get_count() == 0, "still telegraphing, still no shot, just before the end")
	check(Fixture.ai(imp).telegraph_progress() > 0.7 and Fixture.ai(imp).telegraph_progress() < 1.0, "progress is near the end")
	var guard: int = 0
	while Fixture.ai(imp).is_telegraphing() and guard < 10:
		check_equal(fx.projectiles.get_count(), 0, "no shot while it telegraphs")
		fx.run(imp, 1)
		guard += 1
	check(not Fixture.ai(imp).is_telegraphing(), "the telegraph ended")
	check_equal(fx.projectiles.get_count(), 1, "exactly one shot left as it ended")


func test_imp_stands_still_and_its_aim_follows() -> void:
	# docs/milestones/cast-timing.md (owner, 2026-11-06): the AI aims through its wind-up, as a
	# player's aim follows the stick.
	var imp: Actor = fx.imp_facing_player(60.0)
	imp.step(Fixture.STEP)
	check(imp.aim.is_equal_approx(Vector2.RIGHT), "the aim points at the player")
	var at: Vector2 = imp.position
	fx.players[0].set_local_place(Vector2(0.0, 60.0))
	fx.run(imp, 4)
	check(imp.position == at and imp.velocity == Vector2.ZERO, "the imp stands still")
	check(imp.aim.dot(Vector2.DOWN) > 0.9, "the aim follows the player: %s" % imp.aim)


func test_a_wizard_who_steps_aside_once_the_shot_left_is_not_hit() -> void:
	var imp: Actor = fx.imp_facing_player(60.0)
	imp.step(Fixture.STEP)
	while Fixture.ai(imp).is_telegraphing():
		fx.run(imp, 1)
	fx.players[0].set_local_place(Vector2(60.0, 40.0))
	fx.run(imp, 20)
	check_equal(fx.players[0].health.health, fx.players[0].health.max_health, "the shot missed")


func test_a_wizard_who_stays_is_hit() -> void:
	var imp: Actor = fx.imp_facing_player(60.0)
	imp.step(Fixture.STEP)
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) + 20)
	check(fx.players[0].health.health < fx.players[0].health.max_health, "the shot hit")


## The lane of an imp (Feel's `lane` cue part, the card's `wind_cue`; docs/milestones/cast-timing.md,
## T6b), or null while it shows none.
func _lane(imp: Actor) -> Sprite2D:
	return fx.lanes().call("sprite_of", imp.id) as Sprite2D


func test_line_is_hidden_outside_the_windup() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel()
	check(_lane(imp) == null, "no lane before the windup")
	fx.run(imp, 1)
	check(_lane(imp) != null and _lane(imp).visible, "a lane while it winds up")
	while Fixture.ai(imp).is_telegraphing():
		fx.run(imp, 1)
	fx.run(imp, 1)
	check(_lane(imp) == null, "gone once the shot left")
	fx.run(imp, 10)
	check(imp.get_node("Sprite").modulate.is_equal_approx(Color.WHITE), "the sprite fades back to white after the shot")


func test_a_staff_that_names_its_own_wind_cue_plays_it_in_place_of_the_cards() -> void:
	# props W6 (`StaffBase.wind_cue`: a barrel's fuse): the staff's cue, here one with no lane.
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel()
	var staff: StaffBase = imp.caster.staff_of(0)
	staff.wind_cue = &"hit"
	fx.run(imp, 1)
	var winding: bool = imp.caster.is_winding(0)
	var lane: Sprite2D = _lane(imp)
	# The imp's staff is shared content: put it back before anything is checked.
	staff.wind_cue = &""
	check(winding, "it winds up")
	check(lane == null, "with its staff's own cue, not the card's lane")


func test_line_is_as_long_as_the_shot_flies() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel()
	# Once it has opened ("Smooth": `test_a_lane_opens_from_its_caster_s_end_over_frames`).
	fx.run(imp, 6)
	var bolt: CarrierCard = fx.registry.call("get_resource", &"spells", &"bolt") as CarrierCard
	var reach: float = bolt.speed * bolt.lifetime
	check(is_equal_approx(float(fx.lanes().call("reach_of", imp.id)), reach), "the far end is the real reach of its bolt (%.1f)" % float(fx.lanes().call("reach_of", imp.id)))
	var line: Sprite2D = _lane(imp)
	check(line.offset.x + line.region_rect.size.x == reach, "the lane and its arrowhead end where the bolt ends")
	var material: ShaderMaterial = line.material as ShaderMaterial
	check(float(material.get_shader_parameter(&"telegraph_lane")) >= bolt.radius, "the lane is at least as wide as the bolt")
	check_equal(material.get_shader_parameter(&"telegraph_lane_end"), material.get_shader_parameter(&"telegraph_lane"), "and as wide at its far end: only a cone widens (a spray's)")
	check_equal(line.region_rect.size.y, 32.0, "its sprite as tall as ever")
	check(line.z_as_relative and line.z_index == 0, "over the bodies, at the lanes' own z: only a move's lane lies on the floor")


func test_line_follows_the_aim() -> void:
	var imp: Actor = fx.imp_facing_player(60.0)
	fx.with_feel()
	fx.run(imp, 1)
	check(is_equal_approx(_lane(imp).rotation, imp.aim.angle()), "the lane shows, turned to the aim")
	fx.players[0].set_local_place(Vector2(0.0, 60.0))
	fx.run(imp, 3)
	check(is_equal_approx(_lane(imp).rotation, imp.aim.angle()) and imp.aim.dot(Vector2.DOWN) > 0.9, "and turns as the aim follows the player")


func test_its_gathering_ring_stays_on_the_staff_tip_as_the_aim_turns() -> void:
	# Regression: the wind cue's ring sat where the staff tip was at the press, moved only with the
	# body, so as the aim followed the player it stayed behind while the tip and the lane turned.
	var imp: Actor = fx.imp_facing_player(60.0)
	# A staff with a length, so its tip swings round the hand as the aim turns.
	imp.staff_reach = 10.0
	var feel: Node = fx.with_feel()
	fx.run(imp, 1)
	var ring: Dictionary = feel.call("flash_info", &"ring_in")
	check(not ring.is_empty(), "a ring gathers as it winds up")
	var pressed: Vector2 = fx.spells.call("aim_origin_of", imp.id)
	fx.players[0].set_local_place(Vector2(0.0, 60.0))
	fx.run(imp, 3)
	var tip: Vector2 = fx.spells.call("aim_origin_of", imp.id)
	ring = feel.call("flash_info", &"ring_in")
	check(not tip.is_equal_approx(pressed), "the staff tip moved as the aim turned: %s to %s" % [pressed, tip])
	# (Drawn at the head of a staff as tall as an imp's: gameplay/ai/creature_look.gd, `cast_rise`.)
	var drawn: Vector2 = tip + imp.seen.cast_rise()
	check(drawn.y < tip.y - 10.0, "drawn well over the hand: %s, the tip %s" % [drawn, tip])
	check(not ring.is_empty() and (ring["at"] as Vector2).distance_to(drawn) <= 1.0, "the ring is where the tip is drawn now: %s, the tip %s" % [ring.get("at"), drawn])
	# What gathers into it does so at the same spot.
	var gathers: Object = feel.get("_wind_gathers")
	check(gathers != null and (gathers.call("tip_of", imp.id, 0) as Vector2).distance_to(drawn) <= 1.0, "its motes and its glow gather there too")


func test_telegraph_grows_brighter_and_bigger() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel()
	fx.run(imp, 1)
	var material: ShaderMaterial = _lane(imp).material as ShaderMaterial
	var early: float = material.get_shader_parameter(&"telegraph_progress")
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) - 4)
	check(float(material.get_shader_parameter(&"telegraph_progress")) > early + 0.5, "the shader is told the shot is near: dashes on, arrowhead bigger, brighter")
	check_equal(material.shader.resource_path, "res://gameplay/feel/telegraph.gdshader", "drawn by the telegraph's own shader, not the shot shader (its cost in a crowd)")
	var base: Color = material.get_shader_parameter(&"ramp_base")
	check(base.r > base.b, "in the cast's colour: the imp's fire bolt is warm (%s)" % base)


func test_windup_pose_has_two_frames_and_idle_returns() -> void:
	var imp: Actor = _posed_imp()
	var sprite: Sprite2D = imp.get_node("Sprite")
	var idle_texture: Texture2D = sprite.texture
	check(Fixture.look(imp).windup_texture != null and Fixture.look(imp).windup_texture != idle_texture, "the windup is its own art")
	fx.run(imp, 1)
	check(sprite.texture == Fixture.look(imp).windup_texture and sprite.hframes == 2, "the windup pose shows two frames")
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) + 2)
	check(sprite.texture == idle_texture, "after the shot the idle strip is back")


func test_windup_frames_flip_faster_toward_the_shot() -> void:
	var imp: Actor = _posed_imp()
	var sprite: Sprite2D = imp.get_node("Sprite")
	fx.run(imp, 1)
	var flips: Array[int] = []
	var last: int = sprite.frame
	for i in int(Fixture.ai(imp).windup_time / Fixture.STEP) - 1:
		fx.run(imp, 1)
		if sprite.frame != last:
			flips.append(i)
			last = sprite.frame
	check(flips.size() >= 3, "the frame flips several times (%d)" % flips.size())
	if flips.size() >= 3:
		check(flips[flips.size() - 1] - flips[flips.size() - 2] < flips[0] + 1, "the flips speed up")
	check_equal(sprite.frame, sprite.hframes - 1, "the bright frame is held for the last part")


func test_sprite_is_brighter_in_the_last_part_of_the_windup() -> void:
	var imp: Actor = fx.imp_facing_player()
	var sprite: Sprite2D = imp.get_node("Sprite")
	fx.run(imp, 1)
	var early: Color = sprite.modulate
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) - 2)
	check(sprite.modulate != early and sprite.modulate.v > early.v, "the sprite is brighter near the shot")


func test_hit_on_another_enemy_does_not_hurt_this_one() -> void:
	var imp: Actor = fx.imp_facing_player()
	var other: Actor = fx.imp(Vector2(500.0, 0.0))
	fx.run(imp, 3)
	other.damaged.emit(0, 1, &"")
	check(not Fixture.look(imp).is_hurt(), "only a hit on this imp shows its hurt pose")


func test_hit_shows_the_hurt_pose_at_once_and_it_ends() -> void:
	var imp: Actor = _posed_imp()
	var sprite: Sprite2D = imp.get_node("Sprite")
	fx.run(imp, 3)
	imp.damaged.emit(0, 1, &"")
	check(Fixture.look(imp).is_hurt() and sprite.texture == Fixture.look(imp).hurt_texture and sprite.hframes == 1, "the hurt pose shows at once")
	fx.run(imp, int(CreatureLook.HURT_TIME / Fixture.STEP) + 1)
	check(not Fixture.look(imp).is_hurt() and sprite.texture == Fixture.look(imp).windup_texture, "the windup pose comes back")


func test_hit_does_not_cancel_the_windup_or_delay_the_shot() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.run(imp, 3)
	imp.damaged.emit(0, 1, &"")
	fx.run(imp, 1)
	check(Fixture.ai(imp).is_telegraphing(), "still winding up, still telegraphing")
	# Four frames have run; the shot leaves the frame the windup ends, before it can reach anyone.
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) - 3)
	check_equal(fx.projectiles.get_count(), 1, "the shot still came on time")


func test_hurt_pose_also_shows_while_recovering() -> void:
	var imp: Actor = _posed_imp()
	var sprite: Sprite2D = imp.get_node("Sprite")
	var idle_texture: Texture2D = sprite.texture
	fx.run(imp, int(Fixture.ai(imp).windup_time / Fixture.STEP) + 2)
	imp.damaged.emit(0, 1, &"")
	fx.run(imp, 1)
	check(sprite.texture == Fixture.look(imp).hurt_texture, "a hit while recovering shows the hurt pose")
	fx.run(imp, int(CreatureLook.HURT_TIME / Fixture.STEP) + 1)
	check(sprite.texture == idle_texture, "afterwards the idle body is back")


# --- Enemies telegraph, allies don't (owner, 2026-11-01) --------------------------------------


## An imp body holding `rows` (big pools) at `at`, its own AI (exact profile) playing for `team`;
## its casts counted in `casts`.
func _imp_of(team: int, rows: Array, at: Vector2, casts: PackedInt32Array) -> Actor:
	var body: Actor = Fixture.ImpData.scene.instantiate() as Actor
	Fixture.ai(body).team = team
	body.data = Fixture.staffed(rows)
	body.set_local_place(at)
	fx.wire(body)
	root.add_child(body)
	body.ticking = false
	fx.enemies.append(body)
	body.caster.cast_done.connect(func(staff: int, _o: Vector2, _d: Vector2) -> void: casts[staff] += 1)
	return body


func _face(body: Actor) -> Face:
	for child in body.get_children():
		if child is Face:
			return child as Face
	return null


## Cast timing (docs/milestones/cast-timing.md): a cast winds up as long as its staff says, whoever
## holds it; only an enemy shows it (the telegraph, the furious face).
func test_an_ally_casts_the_step_its_staff_is_ready_with_no_warning() -> void:
	var casts := PackedInt32Array([0, 0, 0, 0])
	fx.with_feel()
	var foe: Actor = fx.imp(Vector2(80.0, 0.0), Fixture.staffed([]))
	var ally: Actor = _imp_of(Fixture.ActorsScript.TEAM_WIZARDS, [["fire", "bolt"]], Vector2.ZERO, casts)
	var mind: AIController = Fixture.ai(ally)
	var face: Face = _face(ally)
	check(face != null, "the imp has a face")
	check_equal(mind.brain.windup_for(0), Fixture.WIND_UP, "an ally's cast winds up as its staff says")
	fx.run(ally, 1)
	check(mind.target == foe, "it fights the enemy")
	check_equal(casts[0], 1, "and starts its cast the first step its staff is ready")
	var warned: bool = false
	var furious: bool = false
	for i in 30:
		fx.run(ally, 1)
		warned = warned or mind.is_telegraphing() or fx.lanes().call("sprite_of", ally.id) != null
		furious = furious or (face != null and face.mood() == Face.Mood.FURIOUS)
	check(casts[0] > 1, "it goes on casting: %s" % casts)
	check(not warned, "never a telegraph")
	check(not furious, "never a furious face")


func test_the_same_ai_on_the_enemies_team_telegraphs() -> void:
	var casts := PackedInt32Array([0, 0, 0, 0])
	fx.with_feel()
	fx.players[0].set_local_place(Vector2(80.0, 0.0))
	var enemy: Actor = _imp_of(Fixture.ActorsScript.TEAM_ENEMIES, [["fire", "bolt"]], Vector2.ZERO, casts)
	var mind: AIController = Fixture.ai(enemy)
	check_equal(mind.brain.windup_for(0), Fixture.WIND_UP, "an enemy's cast winds up as its staff says")
	fx.run(enemy, 1)
	check(mind.is_telegraphing() and fx.lanes().call("sprite_of", enemy.id) != null, "it telegraphs first, its lane shown")
	check(_face(enemy).mood() == Face.Mood.FURIOUS, "with a furious face")
	check_equal(fx.projectiles.get_count(), 0, "and nothing has left yet")
	fx.run(enemy, ceili(mind.windup_time / Fixture.STEP) + 1)
	check(fx.projectiles.get_count() > 0, "then its cast leaves")


# --- A leap's landing ring (the owner, 2026-11-30) -------------------------------------------------

## An enemy whose one staff is a Leap, with the first wizard `distance` px to its right.
func _leaper(distance: float = 90.0) -> Actor:
	fx.players[0].set_local_place(Vector2(distance, 0.0))
	return fx.staffed_enemy([[&"leap"]])


func test_a_leap_s_telegraph_is_a_ring_on_the_floor_where_it_will_land() -> void:
	var card: CarrierCard = load("res://content/spells/carriers/leap/leap.tres") as CarrierCard
	var leaper: Actor = _leaper()
	fx.with_feel()
	check_equal(fx.lanes().call("ring_of", leaper.id), Vector3.ZERO, "no ring before the wind-up")
	fx.run(leaper, 2)
	check(fx.spells.call("is_winding", leaper.id, 0), "it winds its leap up")
	var ring: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check_equal(ring.z, card.radius, "a ring as wide as its landing strikes")
	var feet: Vector2 = fx.projectiles.get_anchor(leaper.id)
	check(Vector2(ring.x, ring.y).distance_to(feet + leaper.aim * card.ray_length) <= 1.0, "its jump's distance along its aim from where it stands: %s, feet %s" % [ring, feet])
	var sprite: Sprite2D = _lane(leaper)
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	check_equal(material.shader.resource_path, "res://gameplay/feel/telegraph_ring.gdshader", "drawn by the ring's own shader")
	# Once it has opened ("Smooth": `test_a_ring_opens_from_its_middle_over_frames`).
	fx.run(leaper, 4)
	check(fx.spells.call("is_winding", leaper.id, 0), "still winding up")
	check_equal(float(material.get_shader_parameter(&"ring_radius")), card.radius, "which is told how wide")
	check(not sprite.z_as_relative and sprite.z_index == int(fx.lanes().get("floor_z")), "on the floor, under the bodies")


func test_the_ring_follows_the_aim_and_stays_until_the_leaper_lands() -> void:
	var leaper: Actor = _leaper()
	fx.with_feel()
	fx.run(leaper, 2)
	var first: Vector3 = fx.lanes().call("ring_of", leaper.id)
	fx.players[0].set_local_place(Vector2(0.0, 90.0))
	fx.run(leaper, 6)
	var turned: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check(turned.y > first.y + 20.0, "it turned with the aim: %s to %s" % [first, turned])
	var guard: int = 0
	while fx.spells.call("is_winding", leaper.id, 0) and guard < 200:
		fx.run(leaper, 1)
		guard += 1
	check(leaper.is_airborne(), "the cast left: it is in the air")
	var flying: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check(flying.z > 0.0, "the ring is still there while it flies")
	check_equal(float((_lane(leaper).material as ShaderMaterial).get_shader_parameter(&"telegraph_progress")), 1.0, "whole")
	guard = 0
	while leaper.is_airborne() and guard < 200:
		fx.run(leaper, 1)
		guard += 1
	check(Vector2(flying.x, flying.y).distance_to(fx.projectiles.get_anchor(leaper.id)) <= 2.0, "it landed on the ring: %s, feet %s" % [flying, fx.projectiles.get_anchor(leaper.id)])
	fx.run(leaper, 1)
	check_equal(fx.lanes().call("ring_of", leaper.id), Vector3.ZERO, "and the ring is gone once it has landed")


func test_a_wizard_s_own_leap_shows_no_ring() -> void:
	fx.with_feel()
	var wizard: Actor = fx.players[0]
	fx.spells.call("install_staff", wizard.id, 0, fx.spells.call("compile_staff", [&"leap"] as Array[StringName], Fixture.staff_entry([&"leap"]).staff))
	fx.spells.call("cast_staff", wizard.id, 0, wizard.global_position, Vector2.RIGHT, 1000.0)
	fx.run(wizard, 3)
	check_equal(fx.lanes().call("ring_of", wizard.id), Vector3.ZERO, "only an enemy's cast is telegraphed")


const Lanes := preload("res://gameplay/feel/lanes.gd")


# --- A homing leap's ring (the owner, 2026-12-02) --------------------------------------------------

## An enemy whose one staff is a homing Leap, with the first wizard `at` (nearer than the leap is
## long, so the landing Homing picks is not the leap's length along the aim).
func _homing_leaper(at: Vector2 = Vector2(70.0, 0.0)) -> Actor:
	fx.players[0].set_local_place(at)
	return fx.staffed_enemy([[&"homing", &"leap"]])


## The regression of the Tomb Cudgel's false ring: a homing leap picks its landing only as it leaves,
## so through its wind-up the ring must mark none: not its leap's length along its aim, where it sat.
func test_a_homing_leap_s_wind_up_marks_no_landing() -> void:
	var card: CarrierCard = load("res://content/spells/carriers/leap/leap.tres") as CarrierCard
	var leaper: Actor = _homing_leaper()
	fx.with_feel()
	fx.run(leaper, 2)
	check(fx.spells.call("is_winding", leaper.id, 0), "it winds its homing leap up")
	var steps: int = 0
	while fx.spells.call("is_winding", leaper.id, 0) and steps < 200:
		var feet: Vector2 = fx.projectiles.get_anchor(leaper.id)
		var along: Vector2 = feet + leaper.aim * card.ray_length
		var drawn: Vector2 = _lane(leaper).global_position
		if fx.lanes().call("ring_of", leaper.id) != Vector3.ZERO or drawn.distance_to(along) < card.ray_length * 0.5 or drawn.distance_to(feet) > 1.0:
			check(false, "step %d of the wind-up: no landing is marked, the ring is round its feet %s, not a leap along its aim %s: drawn at %s" % [steps, feet, along, drawn])
			return
		fx.run(leaper, 1)
		steps += 1
	check(steps >= 3, "through the whole wind-up (%d steps)" % steps)


func test_a_homing_leap_s_ring_is_round_its_feet_then_runs_to_the_true_landing() -> void:
	var card: CarrierCard = load("res://content/spells/carriers/leap/leap.tres") as CarrierCard
	var leaper: Actor = _homing_leaper()
	fx.with_feel()
	var tags: Array[int] = [0]
	fx.bus.cast_winding.connect(func(caster: int, _staff: int, _card: StringName, _origin: Vector2, _aim: Vector2, _seconds: float, _tint: Color, _look: int, tag: int, _cue: StringName, _look_cards: Array[StringName], _look_seconds: PackedFloat32Array) -> void:
		if caster == leaper.id:
			tags[0] = tag)
	fx.run(leaper, 2)
	var round_feet: Vector3 = fx.lanes().call("feet_ring_of", leaper.id)
	check_equal(round_feet.z, card.radius, "the same ring, as wide as its landing strikes")
	var material: ShaderMaterial = _lane(leaper).material as ShaderMaterial
	check_equal(material.shader.resource_path, "res://gameplay/feel/telegraph_ring.gdshader", "drawn by the ring's shader")
	fx.run(leaper, 4)
	var progress: float = float(material.get_shader_parameter(&"telegraph_progress"))
	check(progress > 0.0 and progress < 1.0, "closing as its wind-up runs out (%.2f)" % progress)
	var guard: int = 0
	var from: Vector2 = _lane(leaper).global_position
	while fx.spells.call("is_winding", leaper.id, 0) and guard < 200:
		from = _lane(leaper).global_position
		fx.run(leaper, 1)
		guard += 1
	check(leaper.is_airborne(), "the cast left: it is in the air")
	# The change-over: the frames between the feet and the landing, by whole pixels.
	var landing: Vector3 = fx.spells.call("carrier_landing", tags[0], leaper.id)
	var goal := Vector2(landing.x, landing.y)
	check(goal.distance_to(from) > 30.0 and goal.distance_to(fx.players[0].global_position) < card.radius, "its landing is on the wizard, %0.f px from its feet" % goal.distance_to(from))
	var between: int = 0
	var last: Vector2 = from
	var smooth: bool = true
	guard = 0
	while leaper.is_airborne() and guard < 200:
		var mark: Vector3 = fx.lanes().call("ring_of", leaper.id)
		var drawn: Vector2 = _lane(leaper).global_position
		check(mark.z == card.radius and fx.lanes().call("feet_ring_of", leaper.id) == Vector3.ZERO, "once it has left the ring marks its landing")
		smooth = smooth and drawn == drawn.round() and drawn.distance_to(last) <= from.distance_to(goal) / float(Lanes.CHANGE_FRAMES) + 1.0
		if drawn.distance_to(goal) > 1.0:
			between += 1
		last = drawn
		fx.run(leaper, 1)
		guard += 1
	check(between >= 3, "at least three frames between the two (%d)" % between)
	check(smooth, "each a whole-pixel step of no more than its share of the way")
	check(last.distance_to(goal) <= 1.0, "and it is on the true landing before its caster comes down: %s of %s" % [last, goal])
	check(last.distance_to(fx.projectiles.get_anchor(leaper.id)) <= 2.0, "where it lands")
	fx.run(leaper, 1)
	check_equal(fx.lanes().call("ring_of", leaper.id), Vector3.ZERO, "and the ring is gone once it has landed")


# --- A ring's end (the owner, 2026-12-02: "Smooth") --------------------------------------------------

## The ring sprites on screen now.
func _rings_shown() -> Array[Sprite2D]:
	var shown: Array[Sprite2D] = []
	for child: Node in fx.lanes().get_children():
		var sprite: Sprite2D = child as Sprite2D
		if sprite != null and sprite.visible and (sprite.material as ShaderMaterial).shader.resource_path == "res://gameplay/feel/telegraph_ring.gdshader":
			shown.append(sprite)
	return shown


## Steps `body` until its closing ring is gone, checking each frame of it: drawn where it was, at
## `at`, by whole pixels, narrower than the frame before (and than `wide`). The frames it was drawn.
func _closing_frames(body: Actor, at: Vector2, wide: float, what: String, id: int = -1) -> int:
	id = body.id if id < 0 else id
	var frames: int = 0
	var last: float = wide
	var guard: int = 0
	while guard < 60:
		var closing: Vector3 = fx.lanes().call("closing_ring_of", id)
		if closing == Vector3.ZERO:
			break
		var shown: Array[Sprite2D] = _rings_shown()
		var drawn: float = float((shown[0].material as ShaderMaterial).get_shader_parameter(&"ring_radius")) if shown.size() == 1 else -1.0
		if shown.size() != 1 or drawn != closing.z or drawn != roundf(drawn) or drawn >= last or drawn < float(Lanes.END_LEAST) or Vector2(closing.x, closing.y) != at or shown[0].global_position != at.round():
			check(false, "%s: frame %d of its end is the one ring at %s, a whole pixel or more narrower than %.1f: %s, drawn %.1f, %d shown" % [what, frames, at, last, closing, drawn, shown.size()])
			return frames
		last = drawn
		frames += 1
		fx.run(body, 1)
		guard += 1
	check(frames >= 3, "%s: the ring closes over at least three frames (%d)" % [what, frames])
	check(frames >= Lanes.END_FRAMES, "%s: and no fewer than the lanes' own count (%d of %d)" % [what, frames, Lanes.END_FRAMES])
	check(last <= wide * 0.5, "%s: down to its middle (%.1f of %.1f)" % [what, last, wide])
	check(_rings_shown().is_empty() and int(fx.lanes().get("count")) == 0, "%s: and then it is gone" % what)
	return frames


## The regression of the ring that went in one frame as its caster landed.
func test_a_leap_s_ring_closes_over_frames_when_its_caster_lands() -> void:
	for cards: Array in [[&"leap"], [&"homing", &"leap"]]:
		fx.players[0].set_local_place(Vector2(90.0 if cards.size() == 1 else 70.0, 0.0))
		var leaper: Actor = fx.staffed_enemy([cards])
		fx.with_feel()
		fx.run(leaper, 2)
		var guard: int = 0
		var whole: Vector3 = Vector3.ZERO
		while (fx.spells.call("is_winding", leaper.id, 0) or leaper.is_airborne()) and guard < 400:
			whole = fx.lanes().call("ring_of", leaper.id)
			fx.run(leaper, 1)
			guard += 1
		check(whole.z > 0.0 and not leaper.is_airborne(), "%s: the ring was whole the frame before its caster came down: %s" % [cards, whole])
		check_equal(fx.lanes().call("ring_of", leaper.id), Vector3.ZERO, "%s: landed, it marks no landing any more" % [cards])
		check(_lane(leaper) == null, "%s: and is no lane of its caster's" % [cards])
		_closing_frames(leaper, Vector2(whole.x, whole.y), whole.z, str(cards))
		fx.enemies.erase(leaper)
		leaper.queue_free()
		fx.run(fx.players[0], 1)


## A lane cut short: the cast cancelled in its wind-up, and its caster freed in the air.
func test_a_ring_cut_short_closes_too() -> void:
	var leaper: Actor = _leaper()
	fx.with_feel()
	fx.run(leaper, 6)
	var winding: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check(winding.z > 0.0 and fx.spells.call("is_winding", leaper.id, 0), "a ring while it winds up")
	fx.spells.call("cancel_wind", leaper.id, 0)
	fx.feel.call("step", Fixture.STEP)
	check_equal(fx.lanes().call("ring_of", leaper.id), Vector3.ZERO, "cancelled: no landing is marked any more")
	_closing_frames(fx.players[0], Vector2(winding.x, winding.y), winding.z, "cancelled", leaper.id)
	# In the air: its caster is closed (it died), and the ring it left closes where it was.
	var guard: int = 0
	while not leaper.is_airborne() and guard < 400:
		fx.run(leaper, 1)
		guard += 1
	fx.run(leaper, 3)
	var flying: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check(leaper.is_airborne() and flying.z > 0.0, "a ring while it is in the air")
	var id: int = leaper.id
	fx.spells.call("close_caster", id)
	fx.feel.call("step", Fixture.STEP)
	check_equal(fx.lanes().call("ring_of", id), Vector3.ZERO, "its caster gone: no landing is marked any more")
	var closing: Vector3 = fx.lanes().call("closing_ring_of", id)
	check(closing.z > 0.0 and closing.z < flying.z and _rings_shown().size() == 1, "and its ring closes, still drawn: %s" % closing)
	fx.enemies.erase(leaper)
	leaper.free()
	_closing_frames(fx.players[0], Vector2(flying.x, flying.y), closing.z + 1.0, "its caster freed", id)


## Two leaps in a row of one staff (the Tomb Cudgel's hops): the first's ring is not taken over in
## one frame by the second's wind-up; it closes while the new one opens.
func test_a_second_ring_of_the_same_staff_opens_while_the_first_closes() -> void:
	var leaper: Actor = _leaper()
	fx.with_feel()
	fx.run(leaper, 7)
	var first: Vector3 = fx.lanes().call("ring_of", leaper.id)
	check(first.z > 0.0 and float(fx.lanes().call("shown_of", leaper.id)) == first.z, "the first ring, whole")
	var tag: int = fx.spells.call("current_tag", leaper.id, 0)
	fx.lanes().call("play", leaper.id, tag, 0.5, Color.WHITE, 1.0)
	check_equal(fx.lanes().call("ring_of", leaper.id), first, "the second ring is its caster's now")
	check(float((_lane(leaper).material as ShaderMaterial).get_shader_parameter(&"ring_radius")) <= float(Lanes.END_LEAST), "opening from its middle")
	check_equal(_rings_shown().size(), 2, "and the first is still drawn")
	check_equal(fx.lanes().call("closing_ring_of", leaper.id), first, "whole until the next frame")
	var frames: int = 0
	var last: float = first.z
	var opened: float = float(fx.lanes().call("shown_of", leaper.id))
	while frames < 60:
		fx.feel.call("step", Fixture.STEP)
		var closing: Vector3 = fx.lanes().call("closing_ring_of", leaper.id)
		if closing == Vector3.ZERO:
			break
		check(closing.z < last and Vector2(closing.x, closing.y) == Vector2(first.x, first.y), "frame %d: narrower, where it was: %s" % [frames, closing])
		check(fx.lanes().call("ring_of", leaper.id) != Vector3.ZERO, "frame %d: beside its caster's new ring" % frames)
		var wider: float = float(fx.lanes().call("shown_of", leaper.id))
		check(wider > opened or wider == first.z, "frame %d: which opens: %.1f after %.1f" % [frames, wider, opened])
		opened = wider
		last = closing.z
		frames += 1
	check(frames >= 3, "it closes over at least three frames (%d)" % frames)
	check_equal(_rings_shown().size(), 1, "and only the new ring is left")


## The rule is the spell's, not an enemy's: a wizard's wind-up shows no telegraph (the owner,
## 2026-11-01), but a lane played for a wizard's homing leap is round its feet as an enemy's is.
func test_the_rule_is_the_spell_s_whoever_casts_it() -> void:
	fx.with_feel()
	var wizard: Actor = fx.players[0]
	var foe: Actor = fx.imp(Vector2(60.0, 0.0))
	for cards: Array in [[&"homing", &"leap"], [&"leap"]]:
		var names: Array[StringName] = []
		names.assign(cards)
		fx.spells.call("install_staff", wizard.id, 0, fx.spells.call("compile_staff", names, Fixture.staff_entry(cards).staff))
		var tag: int = fx.spells.call("current_tag", wizard.id, 0)
		var homing: bool = cards.has(&"homing")
		check_equal(SpellsView.of(fx.spells).carrier_lands_on_target(tag), homing, "%s: its landing is picked as it leaves: %s" % [cards, homing])
		fx.spells.call("cast_staff", wizard.id, 0, wizard.global_position, Vector2.RIGHT, 1000.0)
		fx.run(wizard, 1)
		check(fx.spells.call("is_winding", wizard.id, 0), "%s: the wizard winds it up" % [cards])
		fx.lanes().call("play", wizard.id, tag, 0.5, Color.WHITE, 1.0)
		var feet: Vector2 = fx.projectiles.get_anchor(wizard.id)
		var round_feet: Vector3 = fx.lanes().call("feet_ring_of", wizard.id)
		var mark: Vector3 = fx.lanes().call("ring_of", wizard.id)
		if homing:
			check(mark == Vector3.ZERO and round_feet.z > 0.0 and Vector2(round_feet.x, round_feet.y).distance_to(feet) <= 1.0, "a homing leap: round its feet %s, no landing marked: %s, %s" % [feet, round_feet, mark])
		else:
			check(round_feet == Vector3.ZERO and mark.z > 0.0 and Vector2(mark.x, mark.y).distance_to(feet) > 60.0, "a plain leap: its landing along its aim, as ever: %s" % mark)
		var guard: int = 0
		while (fx.spells.call("is_winding", wizard.id, 0) or wizard.is_airborne()) and guard < 200:
			fx.run(wizard, 1)
			guard += 1
		fx.run(wizard, 2)
	check(is_instance_valid(foe), "the foe it homed on stood by")


## A Teleport has no ring and no lane (it strikes no wider than it lands, `Carrier.landing_radius`
## 0, and has no reach along its aim), so a homing one's wind-up marks no false place either.
func test_a_homing_teleport_s_wind_up_marks_no_place() -> void:
	fx.players[0].set_local_place(Vector2(70.0, 0.0))
	var blinker: Actor = fx.staffed_enemy([[&"homing", &"teleport"]])
	fx.with_feel()
	fx.run(blinker, 2)
	check(fx.spells.call("is_winding", blinker.id, 0), "it winds its homing teleport up")
	check(_lane(blinker) == null and int(fx.lanes().get("count")) == 0, "with no lane and no ring")


# --- A lane's start and end (the owner, 2026-12-02: "Smooth") ---------------------------------------

const RING_SHADER_PATH: String = "res://gameplay/feel/telegraph_ring.gdshader"
const LANE_SHADER_PATH: String = "res://gameplay/feel/telegraph.gdshader"

## The lane sprites (not rings) on screen now.
func _lanes_shown() -> Array[Sprite2D]:
	var shown: Array[Sprite2D] = []
	for child: Node in fx.lanes().get_children():
		var sprite: Sprite2D = child as Sprite2D
		if sprite != null and sprite.visible and (sprite.material as ShaderMaterial).shader.resource_path == LANE_SHADER_PATH:
			shown.append(sprite)
	return shown


func _number(sprite: Sprite2D, name: StringName) -> float:
	return float((sprite.material as ShaderMaterial).get_shader_parameter(name))


## Steps `body` from before its wind-up until its warning is whole, checking each frame of its
## opening: the one shape, in the same place, by whole pixels, larger than the frame before; a lane
## from its caster's end. The frames it was drawn smaller than whole.
func _opening_frames(body: Actor, what: String) -> int:
	var frames: int = 0
	var last: float = 0.0
	var at: Vector2 = Vector2.INF
	var guard: int = 0
	while guard < 40:
		fx.run(body, 1)
		guard += 1
		var sprite: Sprite2D = _lane(body)
		if sprite == null:
			continue
		var ring: bool = (sprite.material as ShaderMaterial).shader.resource_path == RING_SHADER_PATH
		var marked: Vector3 = fx.lanes().call("ring_of", body.id)
		var feet: Vector3 = fx.lanes().call("feet_ring_of", body.id)
		var whole: float = maxf(marked.z, feet.z) if ring else float(fx.lanes().call("reach_of", body.id)) - float(Lanes.START)
		var drawn: float = _number(sprite, &"ring_radius") if ring else sprite.region_rect.size.x
		var ok: bool = sprite.visible and _rings_shown().size() + _lanes_shown().size() == 1
		ok = ok and drawn == float(fx.lanes().call("shown_of", body.id)) and drawn > last and drawn <= whole and (drawn == roundf(drawn) or drawn == whole)
		ok = ok and (at == Vector2.INF or sprite.global_position.is_equal_approx(at))
		if ring:
			ok = ok and sprite.global_position == (Vector2(marked.x, marked.y) if marked.z > 0.0 else Vector2(feet.x, feet.y)).round()
		else:
			ok = ok and sprite.offset.x == float(Lanes.START) and _number(sprite, &"beam_length") == drawn
			ok = ok and _number(sprite, &"telegraph_lane_end") >= _number(sprite, &"telegraph_lane")
		if not ok:
			check(false, "%s: frame %d of its opening is the one shape where it was (%s), a whole pixel or more larger than %.1f: drawn %.1f of %.1f at %s" % [what, frames, at, last, drawn, whole, sprite.global_position])
			return frames
		at = sprite.global_position
		last = drawn
		if drawn >= whole:
			break
		frames += 1
	check(frames >= 3, "%s: it opens over at least three frames (%d)" % [what, frames])
	check(frames + 1 >= Lanes.END_FRAMES, "%s: in no fewer steps than the lanes' own count (%d of %d)" % [what, frames + 1, Lanes.END_FRAMES])
	check(last > 0.0 and last == float(fx.lanes().call("shown_of", body.id)), "%s: and then it is whole (%.1f)" % [what, last])
	check(fx.spells.call("is_winding", body.id, 0), "%s: well before its wind-up has run out" % what)
	return frames


func test_a_ring_opens_from_its_middle_over_frames() -> void:
	for cards: Array in [[&"leap"], [&"homing", &"leap"]]:
		fx.players[0].set_local_place(Vector2(90.0 if cards.size() == 1 else 70.0, 0.0))
		var leaper: Actor = fx.staffed_enemy([cards])
		fx.with_feel()
		_opening_frames(leaper, str(cards))
		var sprite: Sprite2D = _lane(leaper)
		check(_number(sprite, &"telegraph_progress") > 0.0 and _number(sprite, &"telegraph_progress") < 1.0, "%s: the ring that closes as the wind-up runs out is told how far all the while" % [cards])
		fx.enemies.erase(leaper)
		leaper.free()
		fx.lanes().call("clear")


## What a lane's ending is checked against: the lane as it was, whole or as far as it had opened.
func _lane_as_it_is(sprite: Sprite2D) -> Dictionary:
	return {
		"at": sprite.global_position, "turn": sprite.rotation, "length": sprite.region_rect.size.x,
		"head": sprite.offset.x + sprite.region_rect.size.x, "near": _number(sprite, &"telegraph_lane"),
		"far": _number(sprite, &"telegraph_lane_end"), "progress": _number(sprite, &"telegraph_progress"),
	}


## Steps `body` until the lane `sprite` its caster `id` left behind is gone, checking each frame of
## its ending against `was` (`_lane_as_it_is`): drawn where it was, its arrowhead where it was, its
## tail `Lanes.DOT` pixels or more further along, its edges as wide there as the whole lane's were.
## The frames.
func _lane_ending_frames(body: Actor, sprite: Sprite2D, id: int, was: Dictionary, what: String) -> int:
	var frames: int = 0
	var last: float = was["length"]
	var guard: int = 0
	while guard < 60:
		var closing: Vector2 = fx.lanes().call("closing_lane_of", id)
		if closing == Vector2.ZERO:
			break
		var length: float = sprite.region_rect.size.x
		var from: float = sprite.offset.x - float(Lanes.START)
		var ok: bool = sprite.visible and _lanes_shown().has(sprite) and sprite.global_position == was["at"] and sprite.rotation == was["turn"]
		ok = ok and is_equal_approx(sprite.offset.x + length, was["head"]) and closing == Vector2(from, from + length)
		ok = ok and length < last and length >= float(Lanes.END_LEAST) and is_equal_approx(fmod(from, float(Lanes.DOT)), 0.0)
		ok = ok and _number(sprite, &"beam_length") == length and _number(sprite, &"telegraph_progress") == was["progress"]
		ok = ok and is_equal_approx(_number(sprite, &"telegraph_lane_end"), was["far"])
		ok = ok and is_equal_approx(_number(sprite, &"telegraph_lane"), lerpf(was["near"], was["far"], from / float(was["length"])))
		if not ok:
			check(false, "%s: frame %d of its end is the lane where it was (%s), its head at %.1f, shorter than %.1f from its caster's end: %s, at %s, offset %.1f, length %.1f" % [what, frames, was, was["head"], last, closing, sprite.global_position, sprite.offset.x, length])
			return frames
		last = length
		frames += 1
		fx.run(body, 1)
		guard += 1
	check(frames >= 3, "%s: the lane ends over at least three frames (%d)" % [what, frames])
	check(frames >= Lanes.END_FRAMES, "%s: and no fewer than the lanes' own count (%d of %d)" % [what, frames, Lanes.END_FRAMES])
	check(last <= float(was["length"]) * 0.5, "%s: down to its arrowhead (%.1f of %.1f)" % [what, last, float(was["length"])])
	return frames


## An enemy whose one staff is `cards`, the first wizard `distance` px to its right, its lane whole.
func _winding(cards: Array, distance: float = 60.0) -> Actor:
	fx.players[0].set_local_place(Vector2(distance, 0.0))
	var body: Actor = fx.staffed_enemy([cards])
	fx.with_feel()
	fx.run(body, 6)
	var sprite: Sprite2D = _lane(body)
	check(sprite != null and fx.spells.call("is_winding", body.id, 0) and sprite.region_rect.size.x == float(fx.lanes().call("shown_of", body.id)), "%s: a lane, whole, while it winds up" % [cards])
	return body


## A shot's lane, a cone's and a dash's pass each open from the caster's end to the head.
func test_a_lane_opens_from_its_caster_s_end_over_frames() -> void:
	for cards: Array in [[&"bolt"], [&"spray"], [&"dash"]]:
		fx.players[0].set_local_place(Vector2(80.0, 0.0))
		var body: Actor = fx.staffed_enemy([cards])
		fx.with_feel()
		_opening_frames(body, str(cards))
		var sprite: Sprite2D = _lane(body)
		check_equal(sprite.offset.x + sprite.region_rect.size.x, float(fx.lanes().call("reach_of", body.id)), "%s: whole, it ends where its cast reaches" % [cards])
		if cards[0] == &"spray":
			check(_number(sprite, &"telegraph_lane_end") > _number(sprite, &"telegraph_lane"), "the cone widens to its far end")
		fx.enemies.erase(body)
		body.free()
		fx.lanes().call("clear")


## The regression of the lane that went in one frame as its cast left: a shot's, a cone's, a dash's.
func test_a_lane_s_tail_runs_into_its_arrowhead_when_its_cast_leaves() -> void:
	for cards: Array in [[&"bolt"], [&"spray"], [&"dash"]]:
		var body: Actor = _winding(cards)
		var sprite: Sprite2D = _lane(body)
		var was: Dictionary = {}
		var guard: int = 0
		while fx.lanes().call("closing_lane_of", body.id) == Vector2.ZERO and guard < 200:
			was = _lane_as_it_is(sprite)
			fx.run(body, 1)
			guard += 1
		check(_lane(body) != sprite, "%s: and the lane it left is no lane of its caster's any more" % [cards])
		_lane_ending_frames(body, sprite, body.id, was, str(cards))
		fx.enemies.erase(body)
		body.free()
		fx.lanes().call("clear")


## A lane cut short ends the same way: its wind-up cancelled, its caster freed, the runtime cleared.
func test_a_lane_cut_short_ends_over_frames_too() -> void:
	for how: String in ["cancelled", "its caster freed", "the runtime cleared"]:
		var body: Actor = _winding([&"bolt"])
		var id: int = body.id
		var sprite: Sprite2D = _lane(body)
		var was: Dictionary = _lane_as_it_is(sprite)
		match how:
			"cancelled":
				fx.spells.call("cancel_wind", id, 0)
			"its caster freed":
				fx.spells.call("close_caster", id)
				fx.enemies.erase(body)
				body.free()
			_:
				fx.spells.call("clear")
		fx.feel.call("step", Fixture.STEP)
		check(fx.lanes().call("sprite_of", id) == null, "%s: no lane of its caster's any more" % how)
		var closing: Vector2 = fx.lanes().call("closing_lane_of", id)
		check(closing.x > 0.0 and closing.y == float(was["length"]) and sprite.visible, "%s: and it ends, still drawn: %s" % [how, closing])
		_lane_ending_frames(fx.players[0], sprite, id, was, how)
		check_equal(int(fx.lanes().get("count")), 0, "%s: and then it is gone" % how)
		if is_instance_valid(body):
			fx.enemies.erase(body)
			body.free()
		fx.lanes().call("clear")


## A second cast of the same staff: the first lane is not taken over in one frame; it ends while the
## new one opens beside it.
func test_a_second_lane_of_the_same_staff_opens_while_the_first_ends() -> void:
	var body: Actor = _winding([&"bolt"])
	var first: Sprite2D = _lane(body)
	var was: Dictionary = _lane_as_it_is(first)
	var tag: int = fx.spells.call("current_tag", body.id, 0)
	fx.lanes().call("play", body.id, tag, 0.5, Color.WHITE, 1.0)
	var second: Sprite2D = _lane(body)
	check(second != null and second != first and first.visible and _lanes_shown().size() == 2, "two lanes drawn: the new one is its caster's")
	check(second.region_rect.size.x <= float(Lanes.END_LEAST), "the new one opening from its caster's end (%.1f)" % second.region_rect.size.x)
	check_equal(fx.lanes().call("closing_lane_of", body.id), Vector2(0.0, was["length"]), "the first whole until the next frame")
	var frames: int = 0
	var last: float = was["length"]
	var opened: float = second.region_rect.size.x
	while frames < 60:
		fx.feel.call("step", Fixture.STEP)
		var closing: Vector2 = fx.lanes().call("closing_lane_of", body.id)
		if closing == Vector2.ZERO:
			break
		check(closing.y - closing.x < last and closing.y == float(was["length"]) and first.global_position == was["at"], "frame %d: shorter, its head where it was: %s" % [frames, closing])
		check(_lane(body) == second and second.region_rect.size.x > opened, "frame %d: beside its caster's new lane, which opens: %.1f after %.1f" % [frames, second.region_rect.size.x, opened])
		opened = second.region_rect.size.x
		last = closing.y - closing.x
		frames += 1
	check(frames >= 3, "it ends over at least three frames (%d)" % frames)
	check(_lanes_shown().size() == 1 and _lanes_shown()[0] == second, "and only the new lane is left")


## A lane or a ring whose cast is cancelled while it still opens never shows whole: it ends from as
## far as it had opened.
func test_a_lane_cut_short_while_it_opens_ends_from_what_it_reached() -> void:
	for cards: Array in [[&"bolt"], [&"leap"]]:
		fx.players[0].set_local_place(Vector2(90.0, 0.0))
		var body: Actor = fx.staffed_enemy([cards])
		fx.with_feel()
		var guard: int = 0
		while _lane(body) == null and guard < 20:
			fx.run(body, 1)
			guard += 1
		fx.run(body, 1)
		var reached: float = float(fx.lanes().call("shown_of", body.id))
		var ring: bool = cards[0] == &"leap"
		var whole: float = (fx.lanes().call("ring_of", body.id) as Vector3).z if ring else float(fx.lanes().call("reach_of", body.id)) - float(Lanes.START)
		check(reached > float(Lanes.END_LEAST) and reached < whole, "%s: still opening: %.1f of %.1f" % [cards, reached, whole])
		fx.spells.call("cancel_wind", body.id, 0)
		var last: float = reached
		var frames: int = 0
		while frames < 60:
			fx.feel.call("step", Fixture.STEP)
			var left: float = (fx.lanes().call("closing_ring_of", body.id) as Vector3).z
			if not ring:
				var closing: Vector2 = fx.lanes().call("closing_lane_of", body.id)
				left = closing.y - closing.x
				check((closing == Vector2.ZERO and frames > 0) or closing.y == reached, "%s: frame %d: its head where it had reached (%s)" % [cards, frames, closing])
			if left <= 0.0:
				break
			check(left < last, "%s: frame %d: smaller than it was, never whole: %.1f after %.1f" % [cards, frames, left, last])
			last = left
			frames += 1
		check(frames >= 3, "%s: it ends over at least three frames (%d)" % [cards, frames])
		check_equal(int(fx.lanes().get("count")), 0, "%s: and then it is gone" % [cards])
		fx.enemies.erase(body)
		body.free()


## A new world: what the lanes marked is gone, and nothing covers the picture, so Feel stops them at
## once (a run's first room entered, the menu asked for), ending or not.
func test_a_new_world_stops_every_lane_at_once() -> void:
	for how: String in ["a run's first room", "the menu"]:
		var body: Actor = _winding([&"bolt"])
		var tag: int = fx.spells.call("current_tag", body.id, 0)
		fx.lanes().call("play", body.id, tag, 0.5, Color.WHITE, 1.0)
		check_equal(_lanes_shown().size(), 2, "%s: a lane that ends and one that opens" % how)
		if how == "the menu":
			fx.bus.main_menu_requested.emit(0)
		else:
			fx.bus.room_entered.emit(&"", EventsScript.FIRST_ROOM)
		check(_lanes_shown().is_empty() and int(fx.lanes().get("count")) == 0, "%s: none is drawn any more" % how)
		fx.enemies.erase(body)
		body.free()


## A wind-up broken by a stagger (gameplay/combat/README.md, "Stagger"; the owner's decision of
## 2026-12-07): its lane stays where it is and breaks apart over frames (`telegraph_break` rising,
## never in one jump), then goes; nothing of it answers for its caster any more.
func test_a_broken_wind_up_s_lane_breaks_apart_over_frames() -> void:
	var body: Actor = _winding([&"bolt"])
	var id: int = body.id
	var sprite: Sprite2D = _lane(body)
	var was: Dictionary = _lane_as_it_is(sprite)
	var interrupted: Array = []
	fx.bus.cast_interrupted.connect(func(caster: int, _staff: int, _tag: int) -> void: interrupted.append(caster))
	fx.combat.call("hit", EventsScript.NO_PLAYER, body, float(fx.combat.get("stagger").call("mark_of", id)))
	check_equal(interrupted, [id], "the hit past its mark broke its wind-up")
	check(not bool(fx.spells.call("is_winding", id, 0)), "it winds up no more")
	var frames: int = 0
	var last: float = 0.0
	var guard: int = 0
	while guard < 60:
		fx.feel.call("step", Fixture.STEP)
		if not bool(fx.lanes().call("is_breaking", id)):
			break
		var broken: float = _number(sprite, &"telegraph_break")
		check(broken > last or frames == 0, "frame %d: it breaks further (%.2f after %.2f)" % [frames, broken, last])
		check(sprite.global_position == was["at"] and sprite.rotation == was["turn"], "frame %d: where it was" % frames)
		check(is_equal_approx(sprite.region_rect.size.x, float(was["length"])), "frame %d: whole, not run into its head" % frames)
		last = broken
		frames += 1
		guard += 1
	check(frames >= Lanes.END_FRAMES, "it breaks apart over at least %d frames (%d)" % [Lanes.END_FRAMES, frames])
	check(fx.lanes().call("sprite_of", id) == null, "no lane of its caster's")
	fx.enemies.erase(body)
	body.free()
	fx.lanes().call("clear")


## "Enemy attack warnings" off (the owner, 2026-12-07): an imp winds up and shoots the same, with no lane.
func test_enemy_telegraphs_off_draws_no_lane_but_the_shot_is_the_same() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel().call(&"set_enemy_telegraphs", false)
	imp.step(Fixture.STEP)
	fx.run(imp, 3)
	check(Fixture.ai(imp).is_telegraphing(), "it still winds up")
	check(_lane(imp) == null, "no lane with enemy telegraphs off")
	var steps: int = int(Fixture.ai(imp).windup_time / Fixture.STEP)
	fx.run(imp, steps)
	check_equal(fx.projectiles.get_count(), 1, "its shot leaves as it does with the lane")


## Turning them off while a lane is up ends it as lanes end (a close, not a pop), and on shows the next.
func test_enemy_telegraphs_off_while_a_lane_is_up_ends_it_smoothly() -> void:
	var imp: Actor = fx.imp_facing_player()
	fx.with_feel()
	imp.step(Fixture.STEP)
	fx.run(imp, 3)
	var lane: Sprite2D = _lane(imp)
	check(lane != null and lane.visible, "a lane is up")
	fx.feel.call(&"set_enemy_telegraphs", false)
	check(lane.visible, "it is still drawn the frame it is switched off: it closes, no pop")
	fx.run(imp, 20)
	check(not lane.visible, "and it has gone a few frames on")


## The two settings are told apart by the caster's data (its stagger kind), not an id: the same imp
## with `boss` data keeps its lane while the enemies' are off, and loses it when the bosses' go.
func test_a_boss_kind_follows_the_boss_setting() -> void:
	var boss_data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	boss_data.stagger = &"boss"
	fx.players[0].set_local_place(Vector2(80.0, 0.0))
	var boss: Actor = fx.imp(Vector2.ZERO, boss_data)
	fx.with_feel().call(&"set_enemy_telegraphs", false)
	boss.step(Fixture.STEP)
	fx.run(boss, 3)
	check(_lane(boss) != null and _lane(boss).visible, "a boss's lane shows with enemy telegraphs off")
	fx.feel.call(&"set_boss_telegraphs", false)
	fx.run(boss, 20)
	check(_lane(boss) == null, "and ends with boss telegraphs off")


## An enemy whose data `shows_lanes` keeps its lane with both settings off, up or yet to come.
func test_a_foe_that_shows_its_lanes_follows_no_setting() -> void:
	var data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	data.shows_lanes = true
	fx.players[0].set_local_place(Vector2(80.0, 0.0))
	var foe: Actor = fx.imp(Vector2.ZERO, data)
	fx.with_feel().call(&"set_enemy_telegraphs", false)
	fx.feel.call(&"set_boss_telegraphs", false)
	foe.step(Fixture.STEP)
	fx.run(foe, 3)
	check(_lane(foe) != null and _lane(foe).visible, "its lane shows with both settings off")
	fx.feel.call(&"set_enemy_telegraphs", false)
	fx.feel.call(&"set_boss_telegraphs", false)
	fx.run(foe, 5)
	check(_lane(foe) != null and _lane(foe).visible, "and turning them off ends it not")


func test_boss_kinds_and_mixed_lanes_turn_off_apart() -> void:
	check(TelegraphLanes.is_boss_kind(&"boss") and TelegraphLanes.is_boss_kind(&"mini_boss"), "boss and mini boss are boss kinds")
	check(not TelegraphLanes.is_boss_kind(&"enemy") and not TelegraphLanes.is_boss_kind(&"elite"), "enemy and elite are not")
	var boss_data: EnemyBase = Fixture.ImpData.duplicate() as EnemyBase
	boss_data.stagger = &"boss"
	fx.players[0].set_local_place(Vector2(80.0, 0.0))
	var boss: Actor = fx.imp(Vector2.ZERO, boss_data)
	var imp: Actor = fx.imp(Vector2(0.0, 24.0))
	fx.with_feel()
	boss.step(Fixture.STEP)
	imp.step(Fixture.STEP)
	fx.run_all(3)
	check(_lane(boss) != null and _lane(imp) != null, "both lanes are up")
	fx.feel.call(&"set_enemy_telegraphs", false)
	fx.run_all(20)
	check(_lane(imp) == null and _lane(boss) != null, "enemies' off leaves the boss's lane")
	fx.feel.call(&"set_enemy_telegraphs", true)
	check(fx.lanes().get(&"show_enemies") == true, "turned on again, the next wind-up shows")
