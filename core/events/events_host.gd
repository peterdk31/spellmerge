extends Node
## The autoload "Events": makes and holds the event bus (`events.gd`, a RefCounted, not a Node: its
## signals may be sent from the tick's thread) and hands it out through `EventBus.of(node)`.
## It does nothing else.

## The game's one bus, made with the host.
var bus: EventBus = EventBus.new()
