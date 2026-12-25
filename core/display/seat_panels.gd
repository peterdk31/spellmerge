class_name SeatPanels
extends RefCounted
## Where each seat's corner panel lies on this machine's screen (docs/milestones/chamber-runs.md, CH3):
## by seat, its box in the root viewport's pixels, as `ScreenViews` measures. The mirror of `SeatSpots`:
## the HUD is the one writer (`hud/panels/panels.gd`: published as it enters the tree, written every
## frame its panels are placed, taken back as it leaves), and what Feel draws over the picture by the
## screen reads it through `on(viewport)` to keep clear of the panels, so it never reaches into the HUD.
## View only: nothing in the simulation reads it, and nothing is allocated after it is made.

## The seats.
const SEATS: int = 4
## The viewport metadata it is kept under.
const META: StringName = &"seat_panels"

## By seat: its panel's box (no area: none shown).
var boxes: Array[Rect2] = [Rect2(), Rect2(), Rect2(), Rect2()]


## The panels published on `viewport` (`publish`), or null with none.
static func on(viewport: Viewport) -> SeatPanels:
	if viewport == null or not viewport.has_meta(META):
		return null
	return viewport.get_meta(META) as SeatPanels


## Publish `panels` on `viewport` (the HUD, as it enters the tree).
static func publish(viewport: Viewport, panels: SeatPanels) -> void:
	if viewport != null:
		viewport.set_meta(META, panels)


## Nothing published on `viewport` any more, if `panels` is what is (the HUD, as it leaves the tree).
static func withdraw(viewport: Viewport, panels: SeatPanels) -> void:
	if viewport != null and viewport.has_meta(META) and viewport.get_meta(META) == panels:
		viewport.remove_meta(META)
