extends RefCounted
## #2219: the clock of the terminal. What will happen stands in one list, sorted so that the LAST entry is the next one:
## taking it off the end costs the same in a small and in a large yard. An event is {time, kind, who}: whole seconds since
## the shift began, one of ORDER and a whole number.

## What goes first when two things happen in the same second. A lift that ends at the cut-off still counts, and the
## shift ends after everything else.
const ORDER=["lift_ends","train_in","truck_in","driver_leaves","cut_off","train_out","shift_ends"]

static func later(a: Dictionary, b: Dictionary) -> bool:
	if a.time!=b.time: return a.time>b.time
	if a.kind!=b.kind: return ORDER.find(a.kind)>ORDER.find(b.kind)
	return a.who>b.who

static func add(events: Array, time: int, kind: String, who: int) -> void:
	assert(kind in ORDER)
	var event: Dictionary={"time":time,"kind":kind,"who":who}
	events.insert(events.bsearch_custom(event,later),event)

## The next event up to this second, or an empty one. It is off the list then.
static func take(events: Array, until: int) -> Dictionary:
	return {} if events.is_empty() or events.back().time>until else events.pop_back()
