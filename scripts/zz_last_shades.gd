extends "res://tests/screenshots/shot_room_shade.gd"
## Scratch: `--stand=x,y;..` foes in room places, `--candles=0,3` (which burn; `all`, `none`), `--wiz=x,y;..` places.

func _start(players: int) -> bool:
	var ok: bool = await super(players)
	if not ok:
		return false
	var sticks: Array[Actor] = []
	for node: Node in root.find_children("*", "", true, false):
		var prop := node as Actor
		if prop != null and prop.prop != null and prop.state_triggers != null and String(prop.prop.id).begins_with("castle_stick"):
			sticks.append(prop)
	var want: String = _args.get("candles", "none")
	if want != "asis":
		for n in sticks.size():
			var on: bool = want == "all" or str(n) in Array(want.split(","))
			sticks[n].state_triggers.enter(&"lit" if on else &"unlit")
	var origin: Vector2 = (_flow.get("biome").room_rect(0) as Rect2).position
	if _args.has("wiz"):
		var at: PackedStringArray = _args["wiz"].split(";")
		for seat in players:
			var p: String = at[seat % at.size()]
			(_flow.call("get_wizard", seat) as Actor).set_place(origin + Vector2(float(p.get_slice(",", 0)), float(p.get_slice(",", 1))))
	return true


func _crowd() -> void:
	var origin: Vector2 = (_flow.get("biome").room_rect(0) as Rect2).position
	var kinds: PackedStringArray = str(_args.get("foes", "torch")).split(",")
	var n: int = 0
	for p: String in str(_args["stand"]).split(";"):
		var data := (_flow.call("_enemy_data_of", StringName(kinds[n % kinds.size()])) as EnemyBase).duplicate() as EnemyBase
		data.max_health = 100000.0
		_flow.call("_stand_enemy", (_flow.call("get_wizard", 0) as Node).get_parent(), data, origin + Vector2(float(p.get_slice(",", 0)), float(p.get_slice(",", 1))))
		n += 1
	for seat in 4:
		var wizard := _flow.call("get_wizard", seat) as Actor
		if wizard != null:
			wizard.health.invincible = true
