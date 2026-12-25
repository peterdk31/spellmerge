extends RefCounted
## A wizard's card bag as it owns it: what its Inventory holds but the copies the hub lent it
## (`Inventory.lend_cards`, Flow's `HubBag`, meta progression MP9b), so a test of what a build or a run
## gives reads the same in the hub as anywhere.


## `inventory`'s owned card bag as [id, copies] pairs, in bag order (an id left with none is left out).
static func pairs(inventory: Inventory) -> Array:
	var out: Array = []
	var owed: Dictionary = {}
	for stack: ItemStack in inventory.stacks_in(ItemKinds.bag_of(ItemKinds.CARD)):
		if not owed.has(stack.id):
			owed[stack.id] = inventory.lent_of(stack.id)
		var off: int = mini(int(owed[stack.id]), stack.count)
		owed[stack.id] = int(owed[stack.id]) - off
		if stack.count - off > 0:
			out.append([stack.id, stack.count - off])
	return out


## `inventory`'s owned card bag as ids, a copy each, in bag order.
static func ids(inventory: Inventory) -> Array[StringName]:
	var out: Array[StringName] = []
	for pair: Array in pairs(inventory):
		for copy in int(pair[1]):
			out.append(pair[0])
	return out
