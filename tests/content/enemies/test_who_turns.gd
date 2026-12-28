extends "res://tests/support/suite.gd"
## Only the Shepherd turns players into sheep (the owner, 2026-12-28): nothing any other enemy or boss, or what it
## calls, or a prop of a room throws holds a card that turns whom it hits (`CarrierCard.turns_into`), and no elite's
## staff can be rolled with one. A new enemy is checked by itself.
const SHEPHERD: StringName = &"shepherd"

var _turning: Array[StringName] = []


func before_each() -> void:
	_turning.clear()
	for card: Resource in _registry().call("get_all", &"spells"):
		if card is CarrierCard and (card as CarrierCard).turns_into != null:
			_turning.append((card as CarrierCard).id)


func _registry() -> Node:
	return root.get_node("Registry")


func test_the_shepherd_does() -> void:
	check(_turning.has(&"polymorph"), "there is a card that turns: %s" % [_turning])
	var shepherd := _registry().call("get_resource", &"enemies", SHEPHERD) as EnemyBase
	check(shepherd != null and _turns(shepherd.staffs), "the Shepherd throws it")


func test_no_other_enemy_or_boss_does() -> void:
	var seen: int = 0
	for folder: StringName in EnemyBase.FOLDERS:
		for item: Resource in _registry().call("get_all", folder):
			var data := item as EnemyBase
			if data == null or data.id == SHEPHERD:
				continue
			seen += 1
			var held: Array[StaffCards] = data.staffs.duplicate()
			for phase: EnemyPhase in data.phases:
				held.append_array(phase.staffs)
				for add: EnemyAdds in phase.adds:
					held.append_array(add.staffs)
			check(not _turns(held), "%s holds none" % data.id)
	check(seen > 30, "%d looked at" % seen)


func test_no_elite_and_no_prop_can() -> void:
	var content := _registry().call("run_content") as RunContent
	for card: StringName in content.cards.for_elites().ids:
		check(not _turning.has(card), "no elite's staff is rolled with %s" % card)
	for item: Resource in _registry().call("get_all", &"props"):
		check(not _turns(_held_by(item)), "%s casts none" % item.resource_path)


## Every `StaffCards` a prop's data holds, in whatever states it has.
func _held_by(item: Resource, seen: Array[Resource] = []) -> Array[StaffCards]:
	var found: Array[StaffCards] = []
	if item == null or seen.has(item):
		return found
	seen.append(item)
	for property: Dictionary in item.get_property_list():
		if int(property["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = item.get(StringName(property["name"]))
		for one: Variant in (value if value is Array else [value]) as Array:
			if one is StaffCards:
				found.append(one as StaffCards)
			elif one is Resource and (one as Resource).get_script() != null and not one is CarrierCard and not one is EnemyBase:
				found.append_array(_held_by(one as Resource, seen))
	return found


func _turns(held: Array[StaffCards]) -> bool:
	return held.any(func(entry: StaffCards) -> bool: return entry != null and entry.cards.any(func(card: StringName) -> bool: return _turning.has(card)))
