class_name WanderSection
extends RulingSection
## The `wanderers` section of a run's `MetaRuling` (`WanderEffect`): by enemy, the rule it wanders by this run in
## place of its own (`EnemyBase.wanders`). Read by Flow as a room is first entered (`Wanderers`).

const ID: StringName = &"wanderers"

var rules: Dictionary[StringName, WanderRule] = {}


func id() -> StringName:
	return ID


## The rule `enemy` wanders by under `ruling`: its own, or the one an effect gave it (null: it does not wander).
static func rule_of(ruling: MetaRuling, enemy: EnemyBase) -> WanderRule:
	var found: WanderSection = ruling.section(ID) as WanderSection if ruling != null else null
	return found.rules.get(enemy.id, enemy.wanders) if found != null else enemy.wanders
