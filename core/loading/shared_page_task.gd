extends "res://core/loading/load_task.gd"
## The shared texture pages built behind the loading screen before the first play (the drawing
## audit's follow-up, 2026-12-14; core/base/texture_page.gd, "The shared pages"): a page a place (the
## hub, each biome of a run), holding the small art of all that may stand there: the rooms it may hold
## (their decals and props), the foes that fight there (`PlaceContent`), and every foe and prop no place's
## content names, which may turn up anywhere. So the y-sorted bodies, props and decals side by side read
## one texture and batch into one draw call, however many places the game has.
## Its steps, one a frame: the gathering, the pixels read READ_A_UNIT textures a step, then a place packed
## a step. Built once a session (`built`): the pages are kept, as the textures they copy are, since a
## run's world holds several places at once. View only: nothing of the game reads the pages.

## How the paths begin of what only a floor's bake draws (`FloorBake`), never anything among the bodies, so it is
## left off: the ground art, what lies on the shore, and the gardens' wide flat pictures (windows' light, thickets, beds' soil, raked lines). And the
## graveyard's last light: its strips and shades are the bake's, and the wood behind its rooms is one sheet of its own; its
## giants are as big as four foes and stand one in a few rooms, so each is its own draw call there and no place's page holds it. And the
## castle's walls with what hangs on them and its front door: as wide as a room, each met once; so too what the wax room's and the
## post room's own walls and heaps are drawn of, which no other room has, and the wizard's things as big as four foes that one
## room of a castle has (his boots, his pot, his plates, his case, the shade of his hand).
const SKIP_DIRS: PackedStringArray = [
	"res://art/grounds/", "res://content/rooms/gardens/night/", "res://content/rooms/gardens/lying/rake", "res://art/tilesets/gardens/bed_",
	"res://content/rooms/shore/lying/", "res://content/rooms/shore/wrecks/", "res://content/rooms/shore/places/",
	"res://content/rooms/graveyard/dusk/", "res://content/props/giant_",
	"res://content/rooms/castle/lying/", "res://content/rooms/castle/wall/", "res://content/rooms/castle/door/",
	"res://content/rooms/castle/wax/", "res://content/rooms/castle/post/",
	"res://content/props/castle_boots/", "res://content/props/castle_pot/", "res://content/props/castle_plates/", "res://content/props/castle_case/", "res://art/castle/hand_shade",
]
## Textures read a unit (a frame of the loading screen).
const READ_A_UNIT: int = 16

## True once the pages are built this session.
static var built: bool = false

## The units the loading bar counts it as (fixed before it starts, as `Loading.run` adds them up then):
## the gathering, the reading, the packing of each place.
const UNITS: int = 8

var _registry: Node = null
var _build: TexturePage.SharedBuild = null
## Whether every texture's pixels are read.
var _read: bool = false
## Steps taken, and the steps it will take (known once gathered).
var _steps: int = 0
var _units: int = 2
## The microseconds its units took, all together (told once as it ends: the web's load time).
var _usec: int = 0


func units() -> int:
	return UNITS


## Its steps so far as a share of UNITS, the last only once it is built.
func units_done() -> int:
	if built:
		return UNITS
	return mini(UNITS - 1, _steps * UNITS / maxi(_units, 1))


func begin(host: Node) -> void:
	_registry = host.get_node_or_null(^"/root/Registry")
	_build = TexturePage.SharedBuild.new()
	_build.skip_dirs = SKIP_DIRS


func step() -> void:
	if is_done():
		return
	var began: int = Time.get_ticks_usec()
	_step()
	_steps += 1
	_usec += Time.get_ticks_usec() - began
	if built:
		var rows := PackedStringArray()
		for place: StringName in TexturePage.shared_places():
			for page: Texture2D in TexturePage.pages_of(place):
				rows.append("%s %d" % [place, page.get_height()])
		print("Shared texture pages: %d textures on %d pages in %.1f ms (%d steps; rows of %d: %s)" % [TexturePage.shared_count(), TexturePage.shared_pages.size(), _usec / 1000.0, _steps, TexturePage.SHARED_SIDE, ", ".join(rows)])


func _step() -> void:
	if _steps == 0:
		if _registry != null:
			var content: PlaceContent = PlaceContent.of(_registry)
			gather(_build, content)
			# What stands alone in a kind of room is drawn with its own art; its shade is read in play as any prop's.
			for prop: Resource in content.alone:
				_build.keep(prop)
			# The wizards' staffs and the bosses are measured and broken in play as the foes are.
			for folder: StringName in [&"wizard", &"bosses"]:
				for item: Resource in _registry.call(&"get_all", folder):
					_build.keep(item)
		_units = 1 + ceili(float(_build.count()) / float(READ_A_UNIT)) + _build.places()
	elif not _read:
		_read = _build.read(READ_A_UNIT)
	else:
		built = _build.seal_next()


## Gathers into `build` what `content` says may stand in each place, and in every place what no place's
## content holds; the foes first (`SharedBuild.FOES`).
static func gather(build: TexturePage.SharedBuild, content: PlaceContent) -> void:
	for place: StringName in content.places():
		_gather_in(build, place, content.of_place[place])
	var anywhere: Array = content.loose.filter(func(item: Resource) -> bool: return not build.met(item))
	for place: StringName in content.places():
		_gather_in(build, place, anywhere)


static func _gather_in(build: TexturePage.SharedBuild, place: StringName, items: Array) -> void:
	build.begin_place(place, TexturePage.SharedBuild.FOES)
	build.gather(items.filter(func(item: Resource) -> bool: return item is EnemyBase))
	build.begin_place(place, TexturePage.SharedBuild.REST)
	build.gather(items.filter(func(item: Resource) -> bool: return not (item is EnemyBase)))


func is_done() -> bool:
	return built


func end() -> void:
	_build = null


## Builds the pages at once, unless built (what a scripted run, which has no loading screen, calls to
## draw as a player's game does: the benchmarks, a screenshot).
static func build_now(host: Node) -> void:
	if built:
		return
	var task := new()
	task.begin(host)
	var guard: int = 0
	while not task.is_done() and guard < 100000:
		task.step()
		guard += 1
	task.end()
