class_name ActorServices
extends RefCounted
## The services a body made in the tick's steps is handed by its maker (perf plan change 4, T4-8):
## a body out of the tree finds none itself (`Actor._find_services` asks the tree), so one entering
## play there (`Actor.enter_play`) takes these, each where it has none of its own.

const EventsScript := preload("res://core/events/events.gd")
const CombatScript := preload("res://gameplay/combat/combat.gd")
const ProjectilesScript := preload("res://core/projectiles/projectile_manager.gd")
const SpellsScript := preload("res://core/spells/spells.gd")
const ActorsScript := preload("res://core/actors/actors.gd")
const RegistryScript := preload("res://core/registry/registry.gd")

## Not state: services.
const DERIVED: Array[StringName] = [&"events", &"combat", &"projectiles", &"spells", &"actors", &"registry"]

var events: EventsScript = null
var combat: CombatScript = null
var projectiles: ProjectilesScript = null
var spells: SpellsScript = null
var actors: ActorsScript = null
## The content registry (its Inventory's, for the items' and sigils' content).
var registry: RegistryScript = null


static func of(with_events: EventsScript, with_combat: CombatScript, with_projectiles: ProjectilesScript, with_spells: SpellsScript, with_actors: ActorsScript, with_registry: RegistryScript = null) -> ActorServices:
	var services := ActorServices.new()
	services.events = with_events
	services.combat = with_combat
	services.projectiles = with_projectiles
	services.spells = with_spells
	services.actors = with_actors
	services.registry = with_registry
	return services


## Hands `body` each service it has none of.
func give(body: Actor) -> void:
	if body.events == null:
		body.events = events
	if body.combat == null:
		body.combat = combat
	if body.projectiles == null:
		body.projectiles = projectiles
	if body.spells == null:
		body.spells = spells
	if body.actors == null:
		body.actors = actors
	if body.registry == null:
		body.registry = registry
