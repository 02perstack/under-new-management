extends RefCounted
## #317: the one list of what the player is trying to do now. Guided steps, the Casual Factory challenge, a workshop
## case's objective and the shift goals all become goal dictionaries of the shape ShiftGoals uses
## ({id,text,args,progress,target,state}) plus an optional short `reason` for a missed goal. Read-only: it never
## writes to the model, so it cannot change balance, saves or determinism.

const ShiftGoals=preload("res://game/sim/shift_goals.gd")
const TeachingNotes=preload("res://game/sim/teaching_notes.gd")
const L=preload("res://game/ui/localization.gd")

## The five guided steps in the player's words (the foreman says the same on the floor).
const GUIDE_GOALS=["Click a machine to see how it is doing","Save a copy to compare against","Move Assembly closer to Cutting","Run both plans","Compare the results in Business, then Review"]

static var case_files: Dictionary={}

static func goal(id: String, text: String, args: Array, progress: int, target: int, state: String, reason: String="") -> Dictionary:
	var made: Dictionary=ShiftGoals.goal(id,text,args,progress,target,state)
	if not reason.is_empty(): made.reason=reason
	return made

## Workshop scenario file for a workplace name (cached): the case's teaching note is keyed by that file.
static func case_file(name: String) -> String:
	if case_files.is_empty():
		for file in DirAccess.get_files_at("res://Training"):
			if not file.ends_with(".json"): continue
			var data=JSON.parse_string(FileAccess.get_file_as_string("res://Training/"+file))
			if data is Dictionary and data.get("name") is String and not case_files.has(data.name): case_files[data.name]=file
	return str(case_files.get(name,""))

## `guide_step` is -1 outside the guided shift; the callbacks take a Casual Factory challenge name.
static func objectives(model, guide_step: int, casual_goal: Callable, casual_goal_met: Callable) -> Array:
	var out: Array=[]
	if guide_step>=0:
		for step in GUIDE_GOALS.size():
			out.append(goal("guide_%d" % step,GUIDE_GOALS[step],[],0,0,"met" if guide_step>step else "active"))
	var workplace: String=str(model.s.get("workplace",{}).get("name",""))
	if model.s.get("casual_factory",false):
		var challenge: String="First Workshop" if workplace=="Casual Factory" else workplace.trim_prefix("Casual Factory / ")
		var done: bool=casual_goal_met.call(challenge)
		var finished: int=int(model.s.completed)
		out.append(goal("casual","%s"%casual_goal.call(challenge),[],mini(finished,3),3,"met" if done else ("missed" if finished>=3 else "active"),
			"" if finished<3 or done else "3 delivered, but the goal is not reached"))
	elif not workplace.is_empty():
		var file: String=case_file(workplace)
		var note: Dictionary=TeachingNotes.for_scenario(file) if not file.is_empty() else {}
		if not note.is_empty(): out.append(goal("case",str(note.objective),[],0,0,"active"))
	out.append_array(ShiftGoals.goals(model))
	for entry in out:
		if entry.state=="missed" and not entry.has("reason"): entry.reason=missed_reason(entry)
	return out

## A few words on why a shift goal was missed.
static func missed_reason(entry: Dictionary) -> String:
	if entry.id=="no_late_after_mid": return L.f("%d late",entry.progress)
	return L.f("%d of %d done",[entry.progress,entry.target])

## One ticket line: a tick box, then the goal, a stamp when met, the reason when missed.
static func line(entry: Dictionary) -> String:
	var text: String=L.f(entry.text,entry.args) if not entry.args.is_empty() else L.dynamic(entry.text)
	match entry.state:
		"met": return "[x] "+L.f("DONE · %s",text)
		"missed": return "[!] "+L.f("MISSED · %s",text)+(" — %s" % L.dynamic(entry.reason) if entry.has("reason") else "")
	return "[ ] "+text+(" · %d/%d" % [entry.progress,entry.target] if entry.target>1 else "")
