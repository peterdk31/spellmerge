extends "res://tests/support/suite.gd"
## A swing's trail in gameplay/feel (melee I4; docs/milestones/M2-staffs.md, "Phase I: melee", "The
## look"): Feel draws every live swing of core/spells as a mesh of small quads by
## `shot_swing.gdshader`, one row of that shader's batch a trail (the owner, 2026-12-17: "melee
## trails in one batch"), round the swing's hand, in its caster's ramp and its cards, kept in step
## with the sweep, and keeps it TRAIL_SECONDS past the sweep's end, after the swing itself is over.
## Its sparks and card particles are motes given off as its tip passes (spell spectacle 2, S6 item
## 10): births of its spell (`gameplay/feel/births.gd`).

const EventsScript := preload("res://core/events/events.gd")
const FeelScript := preload("res://gameplay/feel/feel.gd")
const FeelPresetScript := preload("res://gameplay/feel/presets/feel_preset.gd")
const SwingTrailsScript := preload("res://gameplay/feel/swing_trails.gd")
const BirthsScript := preload("res://gameplay/feel/births.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const ActorSeats := preload("res://tests/support/actor_seats.gd")
const ShaderSource := preload("res://tests/support/shader_source.gd")
const GettersView := preload("res://tests/support/getters_view.gd")

const FIRE: Color = Color("e0592f")


## Stands in for core/spells' live swings: `rows` rows, the ones in `on` live, each born as its
## row + 10 * `generation`, of the actor in seat 1 (ramp 1), round (40, 20), aimed down,
## turning back (-1), 0.05 s into its 0.12 s wind-up of a 0.06 s sweep.
class FakeSwings:
	extends Node
	var rows: int = 2
	var on: Array[int] = [1]
	var generation: int = 0
	var age: float = 0.05
	var origin: Vector2 = Vector2(40.0, 20.0)
	## How far it has turned (radians, its own turning): waiting at the start of its wind-up.
	var turned: float = -deg_to_rad(45.0 + SpellLimits.SWING_LEAN)
	var look: int = 1

	## As the runtime hands Feel its swings (its view's rows, `SpellsView.swings`): read from these
	## getters as Feel asks (tests/support/getters_view.gd).
	var view: SpellsView = GettersView.new(self)

	func swing_slots() -> int:
		return rows

	func swing_on(at: int) -> bool:
		return on.has(at)

	func swing_born(at: int) -> int:
		return at + 10 * generation

	func swing_actor(_at: int) -> int:
		return 1

	func swing_origin(_at: int) -> Vector2:
		return origin

	func swing_dir(_at: int) -> Vector2:
		return Vector2.DOWN

	func swing_side(_at: int) -> int:
		return -1

	func swing_arc(_at: int) -> float:
		return 90.0

	func swing_reach(_at: int) -> float:
		return 24.0

	func swing_age(_at: int) -> float:
		return age

	func swing_wind(_at: int) -> float:
		return 0.12

	func swing_sweep(_at: int) -> float:
		return 0.06

	func swing_tint(_at: int) -> Color:
		return FIRE

	func swing_look(_at: int) -> int:
		return look

	func swing_turned(_at: int) -> float:
		return turned

	func swing_tag(_at: int) -> int:
		return 77

	## The card each swing is (`swing_carrier_card`), and the looks Spells would answer for a card id
	## drawn as a swing trail (`look_of`): none by default, every trail plain.
	var carrier_card: StringName = &"swing"
	var trail_shaders: Dictionary = {}

	func swing_carrier_card(_at: int) -> StringName:
		return carrier_card

	func look_of(id: StringName, drawer: int) -> CardLook:
		if drawer != Carrier.LOOK_SWING or not trail_shaders.has(id):
			return CardLook.PLAIN
		return CardLook.of(trail_shaders[id] as Shader)


var bus: EventsScript
var feel: FeelScript
var swings: FakeSwings


func before_each() -> void:
	bus = own(EventsScript.new()) as EventsScript
	feel = own(FeelScript.new()) as FeelScript
	feel.events = bus
	feel.actors = own(ActorSeats.table(4)) as ActorSeats.ActorsScript
	feel.drive_engine = false
	feel.preset = FeelPresetScript.new()
	swings = own(FakeSwings.new()) as FakeSwings
	feel.spells = swings
	root.add_child(feel)


func _trails() -> SwingTrailsScript:
	return feel.swing_trails()


func test_a_live_swing_gets_a_trail_round_its_hand_in_its_look() -> void:
	feel.step(0.016)
	check_equal(_trails().live(), 1, "one trail on screen")
	var trail: Dictionary = _trails().trail_of(1)
	check_equal(trail[&"origin"], Vector2(40.0, 20.0), "round the swing's hand")
	check(Vector2.DOWN.is_equal_approx(trail[&"dir"]), "from its locked aim")
	check_equal(trail[&"side"], -1.0, "turning its way")
	check(is_equal_approx(trail[&"half"] as float, deg_to_rad(45.0)), "over half its arc each side")
	check(is_equal_approx(trail[&"reach"] as float, 24.0), "at its reach")
	check(is_equal_approx(trail[&"sweep"] as float, 0.06), "over its sweep")
	check_equal(trail[&"ramp"], 1, "in its caster's ramp")
	check_equal(trail[&"look"], 1, "with its cards")
	var core: Color = trail[&"core"]
	check(core.is_equal_approx(Color(FIRE.r, FIRE.g, FIRE.b, 1.0)), "and its infusion's colour")
	check(is_equal_approx((_trails().batches()[0].material as ShaderMaterial).get_shader_parameter(&"swing_lean_past") as float, deg_to_rad(SpellLimits.SWING_LEAN)), "the tip leans past the arc, as the swing turns")


func test_its_sweep_starts_on_feels_clock_where_the_swings_does() -> void:
	feel.step(0.016)
	# 0.05 s into a 0.12 s wind-up: the sweep starts 0.07 s from now.
	check(is_equal_approx(_trails().trail_of(1)[&"since"] as float, -0.07), "the sweep starts 0.07 s from now")
	# A local stop holds the swing while Feel's clock runs on: the start moves with it.
	feel.step(0.05)
	check(is_equal_approx(_trails().trail_of(1)[&"since"] as float, -0.07), "kept in step with the swing")
	# Once the swing is over, its trail's time runs on with Feel's clock.
	swings.on.clear()
	feel.step(0.1)
	check(is_equal_approx(_trails().trail_of(1)[&"since"] as float, 0.03), "animated by Feel's clock: %.3f" % (_trails().trail_of(1)[&"since"] as float))


func test_it_follows_the_hand_while_the_swing_lives() -> void:
	feel.step(0.016)
	swings.origin = Vector2(50.0, 20.0)
	feel.step(0.016)
	check_equal(_trails().trail_of(1)[&"origin"], Vector2(50.0, 20.0), "moved with the hand")


func test_it_stays_past_the_swing_then_goes() -> void:
	swings.age = 0.18
	feel.step(0.016)
	swings.on.clear()
	feel.step(SwingTrailsScript.TRAIL_SECONDS - 0.1)
	check_equal(_trails().live(), 1, "the sparks still fly after the swing is over")
	feel.step(0.2)
	check_equal(_trails().live(), 0, "then it is gone")


## A trail gone folds its row away (all zero: no reach, nothing drawn), and its batch draws no
## further than its last trail left.
func test_a_gone_trail_folds_its_row_away() -> void:
	swings.age = 0.18
	feel.step(0.016)
	swings.on.clear()
	feel.step(SwingTrailsScript.TRAIL_SECONDS + 0.1)
	check_equal(_trails().live(), 0, "gone")
	var batch: MultiMeshInstance2D = _trails().batches()[0]
	check_equal(batch.multimesh.visible_instance_count, 0, "its batch draws nothing")
	for at in SwingTrailsScript.STRIDE:
		check_equal(_trails()._batches[0].rows[at], 0.0, "its row folded: float %d" % at)


func test_a_new_swing_in_a_row_used_again_gets_a_trail_of_its_own() -> void:
	swings.age = 0.18
	feel.step(0.016)
	swings.generation = 1
	swings.age = 0.0
	feel.step(0.016)
	check_equal(_trails().live(), 2, "the old trail keeps flying and the new one starts")


func test_many_swings_at_once_all_show() -> void:
	swings.rows = SwingTrailsScript.TRAILS_START + 4
	swings.on.clear()
	for at in swings.rows:
		swings.on.append(at)
	feel.step(0.016)
	check_equal(_trails().live(), swings.rows, "no swing goes without its trail")
	check_equal(_trails().batches().size(), 1, "all in one batch")
	var multimesh: MultiMesh = _trails().batches()[0].multimesh
	check(multimesh.instance_count >= swings.rows and multimesh.visible_instance_count == swings.rows, "a row a trail: %d of %d" % [multimesh.visible_instance_count, multimesh.instance_count])
	for at in swings.rows:
		check_equal(_trails().trail_of(at)[&"origin"], swings.origin, "each with its swing")


func test_a_trail_is_one_mesh_of_small_quads_never_culled() -> void:
	var mesh: ArrayMesh = FeelScript.swing_mesh()
	var quads: int = 0
	for entry: Vector3i in SwingTrailsScript.SWING_QUADS:
		quads += entry.y
	check_equal(mesh.surface_get_array_len(0), quads * 4, "four corners a quad")
	check(mesh.custom_aabb.size.x >= 100000.0 and mesh.custom_aabb.size.y >= 100000.0, "its box is the whole world")
	check(feel.swing_mesh() == FeelScript.swing_mesh(), "made once")


func test_the_shader_is_warmed_before_play() -> void:
	check(preload("res://core/projectiles/shader_warmup.gd").shaders().has(SwingTrailsScript.SHADER), "compiled behind the loading screen")


## The births a whole sweep of `swings` gives off, turned in `steps` even steps from the lean
## before its arc to the lean past it, through a trail of its own: each frame's births, appended.
func _sweep(steps: int) -> Array[PackedFloat32Array]:
	var trails := SwingTrailsScript.new(FeelScript.swing_mesh())
	own(trails)
	var births := BirthsScript.new(5)
	var lean: float = deg_to_rad(45.0 + SpellLimits.SWING_LEAN)
	var frames: Array[PackedFloat32Array] = []
	var ramp_of: Callable = func(_actor: int) -> int: return 1
	for n in steps + 1:
		swings.turned = lerpf(-lean, lean, float(n) / float(steps))
		births.clear()
		trails.step(swings.view.swings(), 0.016 * n, ramp_of, 1.0, births)
		frames.append(births.rows.slice(0, births.count * BirthsScript.STRIDE))
	return frames


func test_a_sweep_gives_off_its_sparks_and_card_particles_as_motes() -> void:
	var sparks: int = 0
	var particles: int = 0
	var infused: int = 0
	var stride: int = BirthsScript.STRIDE
	for frame: PackedFloat32Array in _sweep(8):
		for b in range(0, frame.size(), stride):
			var at: Vector2 = Vector2(frame[b + ProjectilesScript.SPARK_X], frame[b + ProjectilesScript.SPARK_Y])
			var way: Vector2 = Vector2(frame[b + ProjectilesScript.SPARK_BACK_X], frame[b + ProjectilesScript.SPARK_BACK_Y])
			var out: Vector2 = (at - swings.origin).normalized()
			var off: float = rad_to_deg(absf(Vector2.DOWN.angle_to(out)))
			check(off <= 45.0 + 0.01, "only where it hits, within its 90 degree arc: %.1f off its aim" % off)
			check(absf(at.distance_to(swings.origin) - (24.0 - SwingTrailsScript.LINE_IN)) <= 1.01, "from the line at its reach: %.2f" % at.distance_to(swings.origin))
			check_equal(int(frame[b + ProjectilesScript.SPARK_RAMP]), 1, "in its caster's ramp")
			check_equal(ProjectilesScript.spark_tag(frame, b), 77, "of its spell, so they take its cards' motes")
			if int(frame[b + ProjectilesScript.SPARK_KIND]) == 0:
				sparks += 1
				check(way.dot(out) > 0.99, "a spark flung outward")
				if Color(frame[b + ProjectilesScript.SPARK_CORE], frame[b + ProjectilesScript.SPARK_CORE + 1], frame[b + ProjectilesScript.SPARK_CORE + 2]) != Color.WHITE:
					infused += 1
			else:
				particles += 1
				check_equal(int(frame[b + ProjectilesScript.SPARK_KIND]), ProjectilesScript.LOOK_EMBERS, "a card particle of its look's kind (fire's embers)")
				check(absf(way.dot(out)) < 0.01, "given off along the arc, back the way the tip came")
	check(absf(float(sparks) - SwingTrailsScript.SPARKS) <= 6.0, "about SPARKS sparks a sweep: %d" % sparks)
	check(infused > 0 and infused < sparks / 2, "a share in the infusion's ramp, the rest in the player's: %d of %d" % [infused, sparks])
	check(particles >= 3 and particles <= 10, "about 6 card particles (4, 2 more a card kind): %d" % particles)


func test_a_swing_with_no_cards_gives_off_only_sparks_and_none_with_motes_off() -> void:
	swings.look = 0
	for frame: PackedFloat32Array in _sweep(4):
		for b in range(0, frame.size(), BirthsScript.STRIDE):
			check_equal(int(frame[b + ProjectilesScript.SPARK_KIND]), 0, "sparks only")
	var trails := SwingTrailsScript.new(FeelScript.swing_mesh())
	own(trails)
	var ramp_of: Callable = func(_actor: int) -> int: return 1
	swings.turned = -1.0
	trails.step(swings.view.swings(), 0.0, ramp_of, 1.0, null)
	swings.turned = 1.0
	trails.step(swings.view.swings(), 0.016, ramp_of, 1.0, null)
	check_equal(trails.live(), 1, "with motes off (no births) it still draws its line, giving off nothing")


func test_the_shader_draws_only_the_line_and_its_light() -> void:
	var code: String = ShaderSource.of(SwingTrailsScript.SHADER)
	check(not code.contains("shot_particle") and not code.contains("Q_SPARK") and not code.contains("Q_PARTICLE"), "its sparks and card particles are motes (S6 item 10)")
	check_equal(SwingTrailsScript.SWING_QUADS.size(), 2, "two quads: the light and the line")


## A swing card's own look (docs/milestones/card-looks.md, phase 2): its trail is drawn by the shader
## Spells answers for its card (`look_of`, as a swing trail), in that shader's batch; a card that
## names none, or that another area draws, trails with the plain shader, in the plain batch.
func test_a_swing_trails_with_its_cards_own_shader() -> void:
	var own_look: Shader = preload("res://content/spells/carriers/katana/katana.gdshader")
	swings.trail_shaders[&"swing"] = own_look
	feel.step(0.016)
	check_equal(_trails().trail_of(1)[&"shader"], own_look, "drawn by its card's shader")
	check(is_equal_approx(_trails().trail_of(1)[&"reach"] as float, 24.0), "with its own row, as a plain trail's")
	# A new swing of a card with no look of its own takes a trail drawn plain.
	swings.carrier_card = &"bolt"
	swings.generation = 1
	feel.step(0.016)
	check_equal(_trails().trail_of(11)[&"shader"], SwingTrailsScript.SHADER, "the other swing's trail is plain")
	var batches: Array[MultiMeshInstance2D] = _trails().batches()
	check_equal(batches.size(), 2, "a batch a shader")
	for batch in batches:
		check_equal(batch.multimesh.visible_instance_count, 1 if (batch.material as ShaderMaterial).shader == own_look else 2, "each draws as far as its last trail (the other's row folded away)")
		check(batch.multimesh.custom_aabb.size.x >= 100000.0, "never culled (Batches.multimesh)")


## The claws' rakes are trails too (their claw marks, the owner, 2026-12-17): a second view of swing
## rows (`SpellsView.rakes`), drawn in the same batch as a swing of the same shader, each rake a trail
## of its own at its own reach (`SwingView.far`), known apart from a swing of the same `born`, and
## giving off no motes.
func test_a_claws_rake_trails_beside_a_swing_in_its_shaders_batch() -> void:
	var marks: Shader = preload("res://content/spells/carriers/claws/claws.gdshader")
	var trails: SwingTrailsScript = own(SwingTrailsScript.new(FeelScript.swing_mesh())) as SwingTrailsScript
	root.add_child(trails)
	var births := BirthsScript.new()
	var rakes := SwingView.new()
	rakes.hold_own()
	rakes.hold(1)
	var spell := CompiledSpell.new()
	spell.arc = 70.0
	spell.ray_length = 30.0
	spell.lifetime = 0.27
	spell.carrier_card_id = &"claws"
	rakes.on[0] = 1
	rakes.born[0] = 1
	rakes.actor[0] = 1
	rakes.origin[0] = Vector2(40.0, 20.0)
	rakes.dir[0] = Vector2.RIGHT
	rakes.side[0] = -1
	rakes.age[0] = 0.15
	rakes.wind[0] = 0.09
	rakes.life[0] = 0.09
	rakes.spell[0] = spell
	rakes.far.append(1.2)
	var swing_rows := SwingView.new()
	swing_rows.hold_own()
	GettersView.fill_swings(swing_rows, swings)
	var shader_of: Callable = func(card: StringName) -> Shader: return marks if card == &"claws" else SwingTrailsScript.SHADER
	trails.step(swing_rows, 1.0, func(_actor: int) -> int: return 1, 1.0, births, shader_of, rakes)
	check_equal(trails.live(), 2, "the swing's trail and the rake's")
	var mark: Dictionary = trails.trail_of(1, SwingTrailsScript.FROM_RAKES)
	check_equal(mark[&"shader"], marks, "the rake drawn by the claws' marks")
	check(is_equal_approx(mark[&"reach"] as float, 36.0), "at its own rake's reach: %s" % mark[&"reach"])
	check_equal(mark[&"side"], -1.0, "turning its rake's way")
	check(is_equal_approx(mark[&"since"] as float, 0.06), "its rake 0.06 s in")
	check_equal(trails.trail_of(1)[&"shader"], SwingTrailsScript.SHADER, "the swing of the same born its own trail")
	# Its tip turns through its arc: no motes given off for it.
	rakes.turned[0] = 0.5
	trails.step(swing_rows, 1.008, func(_actor: int) -> int: return 1, 1.0, births, shader_of, rakes)
	check_equal(births.count, 0, "no motes from a rake's marks (its cue has its own)")
	# The next rake is a trail of its own; the last stays on its time.
	rakes.born[0] = 2
	rakes.wind[0] = 0.18
	rakes.age[0] = 0.19
	trails.step(swing_rows, 1.016, func(_actor: int) -> int: return 1, 1.0, births, shader_of, rakes)
	check_equal(trails.live(), 3, "the last rake's marks stay as the next is made")
	check_equal(trails.batches().size(), 2, "a batch a shader, not a node a trail")
	# Its marks fade fast: a rake's trail goes RAKE_SECONDS past its rake, a swing's stays on.
	rakes.on[0] = 0
	trails.step(swing_rows, 1.016 + 0.09 + SwingTrailsScript.RAKE_SECONDS + 0.05, func(_actor: int) -> int: return 1, 1.0, births, shader_of, rakes)
	check(trails.trail_of(2, SwingTrailsScript.FROM_RAKES).is_empty(), "the rake's marks gone")
	check(not trails.trail_of(1).is_empty(), "the swing's trail still on")


## The claws' marks are thin slashes that fade (Smooth): they fade in and out, never pop.
func test_the_claws_marks_fade_and_are_three_slashes() -> void:
	var code: String = ShaderSource.of(preload("res://content/spells/carriers/claws/claws.gdshader"))
	check(code.contains("FADE_IN") and code.contains("smoothstep(0.55, 1.0, u)"), "fades in and out")
	check(code.contains("swing_row.gdshaderinc"), "reads its rake from its row in the batch")
	check(code.contains("clamp(floor((line_r - r) / GAP + 0.5), 0.0, 2.0)"), "three slashes, GAP apart")
