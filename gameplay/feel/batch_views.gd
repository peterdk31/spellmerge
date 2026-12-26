extends RefCounted
## Which of this machine's views draw a batch (docs: gameplay/feel/README.md, "Statuses on bodies"). A batch's
## box is the world (`Batches.multimesh`), so while the screen is split every view drew it whole: a flame on one
## body was a draw call in each of four views, three of them for nothing. A batch whose rows stand on few bodies
## is put on the visibility layers of the views that see a row of it (`layers_of`) instead of the world's, and is
## left out of the others: the same picture for fewer draw calls (the web, 2026-12-26: 30 of 290 a frame were the
## statuses').
##
## - **A view's SubViewport draws its own layer** (`layer_of`), beside those of `ViewReaders.view_mask`; the root,
##   which draws the one picture, keeps every layer, and none of these while split (the split screen sets both).
## - These are not the light's readers' layers (`ViewReaders.view_layer`): there the first two views share one.
## - Worked out anew each frame from the rows as they are handed over, so never stale.
##
## View only. Allocates nothing.

const ViewBoxesScript := preload("res://gameplay/feel/view_boxes.gd")
const ViewReadersScript := preload("res://gameplay/feel/view_readers.gd")

## The first view's layer's bit, past the readers' own.
const FIRST_BIT: int = 8
## Every view's layer together.
const ALL: int = ((1 << ViewBoxesScript.MOST) - 1) << FIRST_BIT


## The visibility layer that view `view` (0 to `ViewBoxes.MOST` - 1) alone draws.
static func layer_of(view: int) -> int:
	return 1 << (FIRST_BIT + clampi(view, 0, ViewBoxesScript.MOST - 1))


## The layers for a batch of the first `count` of `rows` (a 2D MultiMesh's, `stride` floats each, its mesh a quad
## of 1 by 1 about its middle, never turned): those of the views of `views` within `margin` (px) of a row's
## quad, every view's when none is (a row just past them all may still show in a twin's part of the screen, which
## is in no box). With one picture, or no view known, the world's.
static func layers_of(rows: PackedFloat32Array, count: int, stride: int, views: ViewBoxesScript, margin: float) -> int:
	if views == null or views.count < 2 or views.is_empty():
		return ViewReadersScript.WORLD_LAYER
	var layers: int = 0
	for view in views.count:
		if not views.boxes[view].has_area():
			continue
		var box: Rect2 = views.boxes[view].grow(margin)
		for n in count:
			var at: int = n * stride
			var size := Vector2(rows[at], rows[at + 5])
			if box.intersects(Rect2(Vector2(rows[at + 3], rows[at + 7]) - size * 0.5, size)):
				layers |= layer_of(view)
				break
	return layers if layers != 0 else ALL
