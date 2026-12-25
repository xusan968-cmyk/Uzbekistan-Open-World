extends RefCounted
## Limits expensive perception, not movement/collision. Separate budgets avoid starvation.
static var frame := -1
static var spent: Dictionary = {}

static func permit(channel: StringName, limit: int) -> bool:
	var current := Engine.get_physics_frames()
	if frame != current:
		frame = current
		spent.clear()
	var count := int(spent.get(channel, 0))
	if count >= limit: return false
	spent[channel] = count + 1
	return true
