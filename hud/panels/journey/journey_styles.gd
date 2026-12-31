class_name JourneyStyles
extends RefCounted
## The styles the journey can be drawn in, and whose turn it is. The owner tries two and will keep one (2026-12-31: "Can
## we try both out?"): a new run takes the next in ALL, a run gone on with keeps the last. Which was last is a setting of
## this machine alone (`SettingsFile`), nothing the game or the other players know of. The developer menu may pin one.
##
## **To drop a style:** delete its line here, `hud/panels/journey/<id>/`, `art/journey/<id>/`, `audio/sfx/journey_<id>_*`
## and `tools/journey_art/<id>/`.

const ALL: Dictionary[StringName, GDScript] = {
	&"painting": preload("res://hud/panels/journey/painting/painting_style.gd"),
	&"ink": preload("res://hud/panels/journey/ink/ink_style.gd"),
}
const NAMES: Dictionary[StringName, String] = {&"painting": "The painting", &"ink": "The wizard's map"}
const LAST_KEY: StringName = &"journey_style_last"
const PIN_KEY: StringName = &"journey_style_pinned"


## The style `turn` will give, nothing written down: what may be loaded before the run is there.
static func coming(settings: SettingsFile, fresh: bool) -> StringName:
	var pin: StringName = pinned(settings)
	if pin != &"":
		return pin
	var ids: Array[StringName] = ALL.keys()
	var last: int = ids.find(StringName(settings.get_setting(LAST_KEY, "")))
	if not fresh:
		return ids[maxi(last, 0)]
	return ids[(last + 1) % ids.size()]


## The style of a run that begins now (`fresh`), or goes on; a new run's turn is written down.
static func turn(settings: SettingsFile, fresh: bool) -> StringName:
	var id: StringName = coming(settings, fresh)
	if fresh and pinned(settings) == &"":
		settings.set_setting(LAST_KEY, String(id))
	return id


## The one always shown (&"": they take turns).
static func pinned(settings: SettingsFile) -> StringName:
	var pin := StringName(settings.get_setting(PIN_KEY, ""))
	return pin if ALL.has(pin) else &""


## Pin the next one: none, then each of ALL, then none again. The pin now.
static func pin_next(settings: SettingsFile) -> StringName:
	var ids: Array[StringName] = ALL.keys()
	var at: int = ids.find(pinned(settings)) + 1
	var pin: StringName = ids[at] if at < ids.size() else &""
	settings.set_setting(PIN_KEY, String(pin))
	return pin


## Every style's shaders asked for, as the HUD is made: either may show in this session.
static func warm() -> void:
	for id: StringName in ALL:
		ALL[id].call(&"warm")


static func made(id: StringName) -> JourneyStyle:
	return ALL[id].new() as JourneyStyle


## The sounds of every style.
static func sounds() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ALL:
		var style: JourneyStyle = made(id)
		for moment: StringName in JourneyStyle.MOMENTS:
			out.append(style.sound_of(moment))
		style.free()
	return out


static func name_of(id: StringName) -> String:
	return NAMES.get(id, "They take turns")
