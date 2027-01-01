extends RefCounted
## What a builder does with the things on a plan or a floor: each action with its key and its button text, and what is
## selected now. It knows nothing about scenarios, money or a running shift; its owner carries the action out (#1898).
## The site designer and the running floor both use it (#1910).

const L=preload("res://game/ui/localization.gd")

const ACTIONS={
	"add":{"key":KEY_A,"text":"Select several"},
	"box":{"key":KEY_L,"text":"Select a box"},
	"take":{"key":KEY_I,"text":"Pick up a copy"},
	"turn":{"key":KEY_R,"text":"Turn"},
	"move":{"key":KEY_M,"text":"Move"},
	"copy":{"key":KEY_C,"control":true,"text":"Copy"},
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

static func action_of(key: int, control: bool, shift: bool) -> String:
	if control and shift and key==KEY_Z: return "redo"
	for action in ACTIONS:
		if ACTIONS[action].key==key and ACTIONS[action].get("control",false)==control: return action
	return ""

## How the key of an action is written on a button. `key` is another key that the player chose for it.
static func key_text(action: String, key: int=0) -> String:
	return ("Ctrl+" if ACTIONS[action].get("control",false) else "")+L.t(OS.get_keycode_string(key if key!=0 else ACTIONS[action].key))

## What a button says about its key; nothing when the player gave that key to something else (0).
static func key_hint(action: String, key: int) -> String: return L.f("Key: %s",[key_text(action,key)]) if key!=0 else ""

func has(kind: String, id) -> bool: return [kind,id] in items

## The one selected thing, or empty when there is none or a group.
func single() -> Array: return items[0] if items.size()==1 else []

## The id of the one selected thing when it is of this kind, else -1.
func only(kind: String) -> int: return items[0][1] if items.size()==1 and items[0][0]==kind else -1

## Selects one thing alone, or with -1 nothing of this kind any more.
func choose(kind: String, id: int) -> void:
	items=[[kind,id]] if id>=0 else items.filter(func(pair): return pair[0]!=kind)

## Adds these, or takes them out when all of them are already selected.
func toggle(pairs: Array) -> void:
	var all: bool=pairs.all(func(pair): return pair in items)
	items=items.filter(func(pair): return pair not in pairs)
	if not all: items+=pairs
