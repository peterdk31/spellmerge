extends RefCounted
## The start screen's one press (hud/menus/party/party_screen.gd: it comes after every choice of a save), for tests
## that go from the main menu into the game: whoever chose the save has joined and starts.

const InputManagerScript := preload("res://core/input/input_manager.gd")
const PartyScript := preload("res://hud/menus/party/party_screen.gd")


## The keyboard's Enter on the start screen of `menu`; false when it is not open or did not start.
static func start(menu: Control) -> bool:
	var party: PartyScript = menu.get("party") as PartyScript
	if not party.visible:
		return false
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ENTER
		event.pressed = down
		party.input.handle_event(event)
		party.step(1.0 / 60.0)
	return not party.visible
