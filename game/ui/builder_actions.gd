extends RefCounted
## What a builder does with the things on a plan or a floor: each action with its key and its button text, and what is
## selected now. It knows nothing about scenarios, money or a running shift; its owner carries the action out (#1898).
## The site designer uses it; the running floor follows with #1910.

const ACTIONS={
	"add":{"key":KEY_A,"text":"Select several"},
	"box":{"key":KEY_B,"text":"Select a box"},
	"take":{"key":KEY_I,"text":"Pick up a copy"},
	"turn":{"key":KEY_R,"text":"Turn"},
	"move":{"key":KEY_M,"text":"Move"},
	"copy":{"key":KEY_C,"text":"Copy"},
	"remove":{"key":KEY_DELETE,"text":"Remove"},
	"undo":{"key":KEY_Z,"control":true,"text":"Undo edit"},
	"redo":{"key":KEY_Y,"control":true,"text":"Redo edit"},
}
## These change what is selected; each needs a button beside the selection.
const ON_SELECTION=["turn","move","copy","remove"]

## These work on the plan or the floor itself, with or without a selection.
const ON_PLAN=["add","box","take"]

## What is selected, as [kind, id] pairs. The kinds and ids belong to the owner.
var items: Array=[]

static func action_for(event: InputEventKey) -> String:
	var control: bool=event.is_command_or_control_pressed()
	if control and event.shift_pressed and event.keycode==KEY_Z: return "redo"
	for action in ACTIONS:
		if ACTIONS[action].key==event.keycode and ACTIONS[action].get("control",false)==control: return action
	return ""

func has(kind: String, id) -> bool: return [kind,id] in items

## The one selected thing, or empty when there is none or a group.
func single() -> Array: return items[0] if items.size()==1 else []

## Adds these, or takes them out when all of them are already selected.
func toggle(pairs: Array) -> void:
	var all: bool=pairs.all(func(pair): return pair in items)
	items=items.filter(func(pair): return pair not in pairs)
	if not all: items+=pairs
