extends "res://tests/support/suite.gd"
## The light's readers' views' materials in a real game (gameplay/feel/view_readers.gd; the perf
## plan's F2b): the split map played split three and four ways, Dynamic and Equal, blasts thrown in
## each view (motes, stirs, the light's grid moving), and after every drawn frame's `follow` every
## view's material of every reader holds, uniform by uniform and exactly, what the read-back before
## F2b left there: its item material's value of every uniform but its own (`light_view_id` its view,
## `light_views_shared` off), which is all the read-back did. So what the third and fourth views draw
## from is the same as before F2b, whatever the pixels of a run do.
const FlowScript := preload("res://gameplay/flow/flow.gd")
const TickScript := preload("res://core/sim/tick.gd")
const BiomeMaps := preload("res://tests/support/biome_maps.gd")
const SpellLightScript := preload("res://gameplay/feel/spell_light.gd")
const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")

## Drawn frames a split is played and checked.
const FRAMES: int = 90
const TINTS: Array[Color] = [Color("e0592f"), Color("4fd6dc"), Color("9be05a"), Color("e0c84f")]

var flow: FlowScript
var tick: TickScript
var input: Node
var registry: Node
var feel: Node
var _light_was: bool = false


func before_each() -> void:
	flow = root.get_node("Flow") as FlowScript
	tick = root.get_node("Tick") as TickScript
	input = root.get_node("PlayerInput")
	registry = root.get_node("Registry")
	feel = root.get_node("Feel")
	flow.world_parent = own(Node.new()) as Node
	root.add_child(flow.world_parent)
	_light_was = _light() != null
	feel.call(&"set_spell_light", true)


func after_each() -> void:
	feel.call(&"set_split_mode", SplitScreenSetting.DYNAMIC)
	feel.call(&"set_spell_light", _light_was)
	flow.stop_run()
	flow.world_parent = null
	flow.mode = FlowScript.MODE_RUN
	for seat in 4:
		input.leave(seat)
	tick.begin_run()


func _light() -> SpellLightScript:
	return (feel.call(&"spectacle") as Object).get(&"light") as SpellLightScript


## `players` seats parted into the split map's rooms, split as `mode` says.
func _play_apart(players: int, mode: int) -> void:
	feel.call(&"set_split_mode", mode)
	var map: BiomeMap = BiomeMaps.split(registry)
	for seat in players:
		input.add_virtual_device(seat)
	check(flow.start_biome(0, map, [RoomFight.new(), RoomFight.new(), RoomFight.new()] as Array[RoomFight]), "the biome starts")
	var west: Vector2 = BiomeMaps.socket_point(registry, map, 1, RoomSocket.Facing.EAST)
	var east: Vector2 = BiomeMaps.socket_point(registry, map, 2, RoomSocket.Facing.WEST)
	var nave_west: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.WEST)
	var nave_east: Vector2 = BiomeMaps.socket_point(registry, map, 0, RoomSocket.Facing.EAST)
	var apart: Array[Vector2] = [west - Vector2(120.0, 0.0), east + Vector2(120.0, 0.0), (nave_west + nave_east) * 0.5 + Vector2(0.0, 40.0), nave_west + Vector2(60.0, -60.0)]
	await process_frame
	for seat in players:
		var wizard := flow.get_wizard(seat) as Node2D
		if wizard != null:
			wizard.global_position = apart[seat]


## How many uniforms of the views' materials differ from what the read-back before F2b left (the
## item material's every uniform but the view's own two), and how many it compared, after one
## drawn frame's `follow`.
func _check_frame(light: SpellLightScript, compared: PackedInt32Array) -> int:
	var readers: ViewReadersScript = light.readers
	var own_keys: Array[StringName] = [ViewReadersScript.VIEW_ID, ViewReadersScript.SHARED_ON]
	own_keys.append_array(ViewReadersScript.SHARED_KEYS)
	own_keys.append_array(ViewReadersScript.SHARED_SIZES)
	var wrong: int = 0
	for item: CanvasItem in readers.items():
		if not is_instance_valid(item):
			continue
		var material := item.material as ShaderMaterial
		for view in range(ViewReadersScript.SHARED, ViewReadersScript.VIEWS_MOST):
			var copy: CanvasItem = readers.copy_of(item, view)
			if copy == null or not copy.visible:
				continue
			var drawn := copy.material as ShaderMaterial
			if drawn == null or drawn == material:
				wrong += 1
				continue
			if int(drawn.get_shader_parameter(ViewReadersScript.VIEW_ID)) != view or bool(drawn.get_shader_parameter(ViewReadersScript.SHARED_ON)):
				wrong += 1
			for uniform: Dictionary in material.shader.get_shader_uniform_list(true):
				var named := StringName(String(uniform.get("name", "")))
				if int(uniform.get("type", TYPE_NIL)) == TYPE_NIL or named == &"" or own_keys.has(named):
					continue
				var want: Variant = material.get_shader_parameter(named)
				var got: Variant = drawn.get_shader_parameter(named)
				compared[0] += 1
				if typeof(want) != typeof(got) or want != got:
					wrong += 1
					if wrong <= 5:
						check(false, "%s, view %d: %s is %s, the read-back left %s" % [item.name, view, named, str(got), str(want)])
	return wrong


## The split played FRAMES drawn frames, a blast in each view now and then; every frame checked.
func _play_and_check(players: int, mode: int) -> void:
	await _play_apart(players, mode)
	var light: SpellLightScript = _light()
	check(light != null, "the light is on")
	if light == null:
		return
	var compared := PackedInt32Array([0])
	var wrong: int = 0
	var most_views: int = 0
	for frame in FRAMES:
		await process_frame
		if frame % 15 == 5:
			for seat in players:
				var wizard := flow.get_wizard(seat) as Node2D
				if wizard != null:
					feel.call(&"play_cue", &"blast", seat, wizard.global_position + Vector2(24.0, 0.0), Vector2.RIGHT, 30.0, TINTS[seat], 1 << seat)
		# The frame's draw: the light's follow, as just before every draw.
		light.follow()
		most_views = maxi(most_views, light.readers.views)
		wrong += _check_frame(light, compared)
	check(most_views >= 3, "%d players apart are drawn in three views or more (%d)" % [players, most_views])
	check(compared[0] > 0, "views' materials compared (%d uniforms)" % compared[0])
	check_equal(wrong, 0, "every view's material as the read-back left it, %d frames" % FRAMES)
	check_equal(light.readers.unhanded(), 0, "and nothing set past set_uniform")


func test_three_apart_dynamic_draw_the_third_view_from_the_same_numbers() -> void:
	await _play_and_check(3, SplitScreenSetting.DYNAMIC)


func test_four_apart_dynamic_draw_the_third_and_fourth_from_the_same_numbers() -> void:
	await _play_and_check(4, SplitScreenSetting.DYNAMIC)


func test_four_apart_equal_draw_the_third_and_fourth_from_the_same_numbers() -> void:
	await _play_and_check(4, SplitScreenSetting.EQUAL)


func test_three_apart_equal_with_the_void_quarter_draw_from_the_same_numbers() -> void:
	await _play_and_check(3, SplitScreenSetting.EQUAL)
