class_name CodexFoes
extends CodexSource
## A codex page's source of foes (meta progression MP12): every enemy and boss of the registry
## (`EnemyBase.FOLDERS`) a run can meet, those that name a biome or wander (`EnemyBase.biomes`, `wanders`: the training
## dummies of the hub do neither, so a page is never left short by one no run holds). Bosses first when
## `bosses_first`, then by name. Each entry's look is its scene's first sprite (its first frame), so an
## unknown foe shows as its silhouette.

## Whether bosses are listed before the others.
@export var bosses_first: bool = true


func kind() -> StringName:
	return FOE


func entries(registry: Object) -> Array[CodexEntry]:
	var found: Array[CodexEntry] = []
	if registry == null:
		return found
	var foes: Array[EnemyBase] = []
	for folder: StringName in EnemyBase.FOLDERS:
		for resource: Resource in registry.call(&"get_all", folder):
			var foe := resource as EnemyBase
			if foe != null and foe.id != &"" and (not foe.biomes.is_empty() or foe.wanders != null):
				foes.append(foe)
	foes.sort_custom(_before)
	for foe: EnemyBase in foes:
		var title: String = foe.display_name if foe.display_name != "" else String(foe.id).capitalize()
		var detail: String = _of_boss(foe) if foe.boss else ("A mini boss" if foe.is_mini_boss() else "Met anywhere, later on" if foe.wanders != null else "Met in the %s" % ", ".join(PackedStringArray(foe.biomes)).capitalize())
		var made: CodexEntry = CodexEntry.make(foe.id, title, detail)
		_look_of(foe.scene, made)
		found.append(made)
	return found


## A boss's line: with what it leaves each time it is beaten again (kept staffs KS6).
static func _of_boss(foe: EnemyBase) -> String:
	return "A boss" if foe.heartwood <= 0 else "A boss. From the second time it is beaten it leaves %d Heartwood" % foe.heartwood


func _before(a: EnemyBase, b: EnemyBase) -> bool:
	if bosses_first and a.boss != b.boss:
		return a.boss
	var a_name: String = a.display_name if a.display_name != "" else String(a.id)
	var b_name: String = b.display_name if b.display_name != "" else String(b.id)
	if a_name != b_name:
		return a_name < b_name
	return String(a.id) < String(b.id)


## The first sprite of `scene` (read from its state, nothing made): its texture and its first frame.
static func _look_of(scene: PackedScene, into: CodexEntry) -> void:
	if scene == null:
		return
	var state: SceneState = scene.get_state()
	for node in state.get_node_count():
		if state.get_node_type(node) != &"Sprite2D":
			continue
		var texture: Texture2D = null
		var frames := Vector2i.ONE
		for at in state.get_node_property_count(node):
			var value: Variant = state.get_node_property_value(node, at)
			match state.get_node_property_name(node, at):
				&"texture":
					texture = value as Texture2D
				&"hframes":
					frames.x = maxi(int(value), 1)
				&"vframes":
					frames.y = maxi(int(value), 1)
		if texture == null:
			continue
		into.look = texture
		var whole := Vector2(texture.get_size())
		into.region = Rect2(Vector2.ZERO, (whole / Vector2(frames)).floor())
		return
