class_name TelegraphLanes
extends RefCounted
## The "Enemy telegraphs" and "Boss telegraphs" settings (the owner, 2026-12-07): whether the lane
## (a cue's `lane` part: the line or ring a wind-up draws on the floor) shows for regular enemies,
## and for bosses. They hide only that drawing: the wind-up pose, the sounds and the game are as
## they were, and nothing in the simulation reads them. One choice covers the whole screen. Its
## numbers live in core, so the pause menu that sets them (hud) and feel that uses them (gameplay)
## read the same ones and neither reads the other.

## Enemies' lanes are off by default, bosses' are on.
const DEFAULT_ENEMIES: bool = false
const DEFAULT_BOSSES: bool = true
## The stagger kinds (`EnemyBase.stagger`, `Actor.stagger_kind`) whose lanes are a boss's.
const BOSS_KINDS: Array[StringName] = [&"boss", &"mini_boss"]


## True when a body of stagger kind `kind` is a boss for its lane.
static func is_boss_kind(kind: StringName) -> bool:
	return BOSS_KINDS.has(kind)
