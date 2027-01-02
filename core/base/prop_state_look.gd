@tool
class_name PropStateLook
extends Resource
## What a prop looks like in one of its states (props W7, docs/milestones/props.md, "W7: the look"):
## its art layers and the motes they give off, a light, and the cue played as the state is entered.
## A row of `PropBase.looks`, found by `state_id` (empty: the look of every state with none of its
## own). Looks live on the prop, not on its states, so two props of one states file (a small and a
## big exploding barrel) look as each wants. View only: nothing in the game reads it. It has no
## `id`, so the registry never takes it for content.
##
## Its first layer is the body: the prop's `Sprite`, which a hit flashes and squashes as any
## body's; so it is drawn among the bodies or on the floor (a slab), never over them nor hidden. A mask (`MoteSource.From.MASK`) is read
## once, as its layer is drawn when the state is entered, so it is never on the body's layer (a hit
## squashes it) nor on a layer of several frames: a mask is a layer of its own, as
## `tools/pixel_grid.py` writes one.

## The pictures only read for the shape they throw (ShadePictures), never drawn: the places' shared pages keep their
## pixels beside them and give them no room (TexturePage.SharedBuild).
const PAGE_BESIDE: Array[StringName] = [&"casts_art", &"casts_others"]

## The state it is the look of (`PropState.state_id`); empty: every state with no look of its own.
@export var state_id: StringName = &""
## The guise it is the look of (`Events.prop_guise_changed`: the great rune circle as it starts the world run); empty: the
## prop as it is. In a guise a state with no look of its own there shows its plain one. A change of guise cross-fades as a
## change of state does (`fade`), with no cue.
@export var guise: StringName = &""
## Its layers, drawn in order (the first is the body, see above).
@export var layers: Array[PropLayer] = []
## Its light (Feel's spell light, as a torch's: core/base/light_spot.gd): how far it reaches
## (0: none), from where (from the feet), how bright, how much it flickers, in the colour of which
## layer's art (`light_layer`) unless `light_tint` is set (its alpha above 0).
@export_range(0.0, 256.0, 1.0) var light_reach: float = 0.0
@export var light_at: Vector2 = Vector2(0.0, -8.0)
@export_range(0.0, 1.0, 0.05) var light_strength: float = LightSpot.DEFAULT_STRENGTH
@export_range(0.0, 1.0, 0.05) var light_flicker: float = LightSpot.DEFAULT_FLICKER
## Whether its light is a flame's, with a soft halo in the air round it (`LightSpot.FLAME`).
@export var light_flame: bool = false
@export var light_layer: int = 0
@export var light_tint: Color = Color(0, 0, 0, 0)
## When its light shines, on the look's clock from when its state is entered: from `light_after`
## seconds, until `light_until` (0: for as long as the look shows), so a light comes and goes with
## its art (a gate's veil full, then drained) rather than as the state changes. A look only shown
## (set up, a snapshot's state given back) is at rest: its light shines unless it has an end.
@export_range(0.0, 10.0, 0.05) var light_after: float = 0.0
@export_range(0.0, 10.0, 0.05) var light_until: float = 0.0
## How long (s) the look before it takes to fade out over it as its state is entered, while its own
## layers past the body fade in (docs/STYLE.md, "Smooth": a cross-fade, eased; 0: at once). A layer
## that runs on from the look before (`PropLook`) neither fades out nor in. A look only shown (set up,
## a snapshot's state given back) shows whole at once.
@export_range(0.0, 2.0, 0.05) var fade: float = 0.0
## How high it stands for the long shade it casts away from its room's low light (px; 0: none; `ShadeLight`),
## drawn live and eased to this as its state is entered (`CastShade`; over `fade`, or with none as long as
## its strips take to rest; a passage leaves it as it was).
@export_range(0.0, 512.0, 1.0) var casts: float = 0.0
## True: the shade is its own shape, its first layer's picture at rest laid over from its feet; false: its
## ground's box.
@export var casts_shape: bool = false
## A simpler picture whose shape it throws in place of its art, its bottom middle on the feet (null: its art).
@export var casts_art: Texture2D = null
## The shapes its first layer's other drawings (`PropLayer.others`) throw, in the same order and as high as `casts_art`'s
## (empty: all of them throw that one).
@export var casts_others: Array[Texture2D] = []
## How much of that picture (px of height) lies under the feet, toward the light: the shade of a wide foot begins
## before its middle. The picture is `casts` and this high.
@export_range(0.0, 128.0, 0.5) var casts_below: float = 0.0
## The cue (`content/cues/<cue>.tres`) played where the prop stands as the state is entered (not
## the state it starts in): a barrel's blast is its staff's, a crate's splinters are its broken
## state's. Empty: none.
@export var cue: StringName = &""
## The looks played on the way into this state from another (hub awakening HA3, the great rune
## circle: a circle lit while still asleep wakes on the way, and one left sinks its column of light
## before it rests): a row's `state_id` names the state it comes from, its layers are the frames
## between the two looks (each a strip played once, held on its last frame) and its `cue` plays as
## it starts; once its layers rest, this look shows as entered (its own cue too). A look entered
## from a state no row names shows at once, as it always did. View only, as the rest.
##
## Typed `Resource`, not `PropStateLook`: a script whose member is a typed array of its own class
## holds itself, so Godot never frees it (and the scripts it names, `PropLayer` and `MoteSource`)
## and every process ends with "resources still in use at exit". Each row is a `PropStateLook`
## (`problems` names any other); read them through `passage_at` and `passage_from`.
@export var passages: Array[Resource] = []
## Its answer to a hit (hub awakening HA3, the owner, 2026-12-03: "the circle always reacts"): a strip
## played once over the look each time a hit lands on the prop in this state, from its first frame
## again on each hit, its last frame clear, so it ends where the look at rest is (null: none, and
## Feel flashes and squashes the body as any). A look only: no state changes. With one, Feel's
## flash and squash leave the body alone (`PropLook.OWN_HIT`).
@export var flare: PropLayer = null
## The cue played at the top of its body each time a hit lands on it in this state (dust falling from a
## pillar that is hit, docs/milestones/crypt-looks.md): beside Feel's flash and squash, which it leaves
## alone. A cue's own `every` keeps a stream of hits from playing it at each. Empty: none.
@export var hit_cue: StringName = &""
## Its talking frames (hub awakening HA-N, the Runekeeper): a strip of the body's own size that loops in
## place of the body's layer while the speech box is open on the prop (`speech_changed`), from
## its first frame each time it starts talking, the body's layer again once the box shuts (null:
## it keeps its look while talked to). A look only, as the rest.
@export var talk: PropLayer = null
## The cue played where the prop stands as each line it says shows in the speech box (`speech_changed`:
## a soft mumble a line), while this look shows (a look with a cue and no `talk` mumbles and keeps its
## frames: the Runekeeper's pulses, as it says its stir lines). Empty: none.
@export var talk_cue: StringName = &""


## True when it answers the speech box: talking frames, or a cue a line.
func talks() -> bool:
	return talk != null or talk_cue != &""


## The row `i` of `passages` (null: none, or not a look).
func passage_at(i: int) -> PropStateLook:
	return passages[i] as PropStateLook if i >= 0 and i < passages.size() else null


## The row of `passages` played on the way in from the state `from` (null: none).
func passage_from(from: StringName) -> PropStateLook:
	if from == &"":
		return null
	for i in passages.size():
		var passage: PropStateLook = passage_at(i)
		if passage != null and passage.state_id == from:
			return passage
	return null


## When, on its clock from when it is shown, every one of its layers has come to rest (s): how long a
## passage plays before the look it leads into shows.
func settle_seconds() -> float:
	var most: float = 0.0
	for layer in layers:
		if layer != null:
			most = maxf(most, layer.settle_seconds())
	return most


## What is wrong with it, one line each after `owner` (empty when nothing is): no layers, a first
## layer that is hidden or drawn over the bodies, a mask on the body's layer or on one of several
## frames, each layer's problems, a light whose layer is not there or whose numbers are out of
## range.
func problems(owner: String) -> PackedStringArray:
	var found := PackedStringArray()
	var name: String = "%s: the look of %s" % [owner, state_id if state_id != &"" else "every state"]
	if layers.is_empty():
		found.append("%s has no layers." % name)
	elif layers[0] != null and layers[0].drawn in [PropLayer.Drawn.HIDDEN, PropLayer.Drawn.OVER_BODIES]:
		found.append("%s: its first layer is the body; it is neither hidden nor over the bodies." % name)
	elif layers[0] != null and (layers[0].burns > 0.0 or layers[0].smoulders):
		found.append("%s: its first layer is the body; what burns or smoulders is a layer over it." % name)
	for i in layers.size():
		if layers[i] == null:
			found.append("%s: layer %d is empty." % [name, i])
			continue
		found.append_array(layers[i].problems("%s, layer %d" % [name, i]))
		if layers[i].on_body and (i == 0 or fade > 0.0):
			found.append("%s, layer %d: on the body, so not the body's own (layer 0) nor in a look that fades." % [name, i])
		if layers[i].has_mask() and (i == 0 or layers[i].frames > 1):
			found.append("%s, layer %d: a mask is read once, so it is a still layer of its own, never the body's (layer 0) nor one of several frames." % [name, i])
	if fade < 0.0:
		found.append("%s: fade is %s; 0 (at once) or more." % [name, fade])
	if casts < 0.0:
		found.append("%s: casts is %s; 0 (no shade) or more." % [name, casts])
	if casts_art != null and not casts_shape:
		found.append("%s: casts_art is thrown only with casts_shape." % name)
	if not casts_others.is_empty() and (casts_art == null or layers.is_empty() or layers[0] == null or casts_others.size() != layers[0].others.size() or casts_others.has(null)):
		found.append("%s: casts_others has one picture for each of the first layer's others, beside a casts_art." % name)
	if casts_below < 0.0 or (casts_below > 0.0 and (casts_art == null or casts <= 0.0)):
		found.append("%s: casts_below is %s; 0 or more, of a casts_art that is thrown." % [name, casts_below])
	if light_reach < 0.0:
		found.append("%s: light_reach is %s; 0 (none) or more." % [name, light_reach])
	if light_reach > 0.0:
		if light_strength < 0.0 or light_strength > 1.0 or light_flicker < 0.0 or light_flicker > 1.0:
			found.append("%s: light_strength and light_flicker are 0 to 1 (%s, %s)." % [name, light_strength, light_flicker])
		if light_until > 0.0 and light_until <= light_after:
			found.append("%s: its light ends (%s s) before it starts (%s s)." % [name, light_until, light_after])
		if light_tint.a <= 0.0 and (light_layer < 0 or light_layer >= layers.size()):
			found.append("%s: its light takes its colour from layer %d, which it does not have." % [name, light_layer])
	if flare != null:
		found.append_array(flare.problems("%s, its flare" % name))
		if not flare.is_animated() or flare.rest_frame() != flare.frames - 1:
			found.append("%s, its flare: a strip played once that holds its last frame (loop_from the last), so it ends." % name)
		if flare.has_mask() or flare.drawn == PropLayer.Drawn.HIDDEN:
			found.append("%s, its flare: drawn, and no mask." % name)
	if talk != null:
		found.append_array(talk.problems("%s, its talking frames" % name))
		if not talk.is_animated() or talk.rest_frame() == talk.frames - 1:
			found.append("%s, its talking frames: a strip that loops (several frames, a speed, loop_from before the last)." % name)
		if talk.has_mask() or talk.drawn != PropLayer.Drawn.AMONG_BODIES:
			found.append("%s, its talking frames: in the body's place, so drawn among the bodies, and no mask." % name)
	var froms: Dictionary[StringName, bool] = {}
	for i in passages.size():
		var passage: PropStateLook = passage_at(i)
		if passage == null:
			found.append("%s: a passage is empty, or not a look." % name)
			continue
		var way: String = "%s, the way in from %s" % [name, passage.state_id]
		if passage.state_id == &"" or passage.state_id == state_id:
			found.append("%s: a passage names the state it comes from, another than its own." % way)
		elif froms.has(passage.state_id):
			found.append("%s: two passages from one state." % way)
		froms[passage.state_id] = true
		if not passage.passages.is_empty():
			found.append("%s: a passage has no passages of its own." % way)
		var ends: bool = false
		for layer in passage.layers:
			if layer != null and layer.is_animated() and layer.rest_frame() == layer.frames - 1:
				ends = true
		if not ends:
			found.append("%s: no layer plays once and holds its last frame (loop_from the last), so it has no end to wait for." % way)
		found.append_array(passage.problems("%s, the way into %s" % [owner, state_id]))
	return found
