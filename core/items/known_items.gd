class_name KnownItems
extends RefCounted
## The items a saved run names, as this build knows them (run saves RS4, docs/milestones/run-saves.md,
## "Updates"): an item renamed since has its new name (`SaveMeta.RENAMED`), one that is gone is left out.
## Read by whoever puts a saved run back, before anything holds it; changes the records alone.

const RegistryScript := preload("res://core/registry/registry.gd")


## The item `id` of `kind` as `registry` has it now; `&""` for one that is gone (or none).
static func id_of(kind: StringName, id: StringName, registry: RegistryScript) -> StringName:
	for named: StringName in [id, SaveMeta.RENAMED.get(id, &"")]:
		if ItemKinds.content(kind, named, registry) != null:
			return named
	return &""


## The item `id` held in bag `bag` as `registry` has it now; `&""` for one that is gone (or none).
static func id_in(bag: StringName, id: StringName, registry: RegistryScript) -> StringName:
	return id_of(ItemKinds.kind_in(bag, id), id, registry)


## `ids` of `kind` as they are now, a slot each: `&""` where one is gone.
static func slots_of(kind: StringName, ids: Array[StringName], registry: RegistryScript) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in ids:
		out.append(id_of(kind, id, registry))
	return out


## `stack` made what it is now: its own name, a staff's content, cards and sigils. False when it is an item
## that is gone.
static func settle(stack: ItemStack, registry: RegistryScript) -> bool:
	if stack == null:
		return false
	stack.id = id_of(stack.kind, stack.id, registry)
	if stack.id == &"":
		return false
	if stack.kind != ItemKinds.STAFF:
		return true
	stack.cards = slots_of(ItemKinds.CARD, stack.cards, registry)
	for at in mini(stack.cards.size(), stack.levels.size()):
		if stack.cards[at] == &"":
			stack.levels[at] = CardLevels.FIRST
	var sigils: Array[StringName] = []
	for sigil: StringName in slots_of(ItemKinds.SIGIL, stack.sigils, registry):
		if sigil != &"" and not sigils.has(sigil):
			sigils.append(sigil)
	stack.sigils = sigils
	if stack.rolled != null and not stack.rolled.built_in.is_empty():
		stack.rolled = stack.rolled.with_built_in(slots_of(ItemKinds.CARD, stack.rolled.built_in, registry))
	return stack.find_content(registry)
