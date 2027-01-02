extends "res://game/ui/emergency_rehearsal_ui.gd"
## #1737: three false messages of growing quality, then a person who reports a mistake. Opened from the alert inbox. The texts
## are drafts in Training/cases/false-messages.json. Moves no money or work and changes nothing in the factory.
## shortcut: the answers live on this page and are not saved; keep them in the save once a debrief or record needs them.

const FILE="res://Training/cases/false-messages.json"

var picks: Array=[] # the option id of each step, in order
var shown: bool=false # the result of the last answer stands on the page
var played: int=0 # the model the answers belong to

static func case_file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

func desk_title() -> String:
	return ""

## The first crew member at work now; "" when nobody is.
func reporter() -> String:
	for index in model().s.workers.size():
		if Safety.present(model(),index) and not model().s.workers[index].has("departed"): return str(model().s.workers[index].name)
	return ""

func open() -> void:
	if played!=model().get_instance_id():
		played=model().get_instance_id()
		picks=[]
		shown=false
	var file: Dictionary=case_file()
	var steps: Array=file.messages+[file.report]
	begin(words(file.title),"false_message")
	var lines: Array=[words(file.draft),""]
	var at: int=picks.size()-(1 if shown else 0)
	if at==steps.size():
		var checked: int=picks.slice(0,file.messages.size()).count("check")
		lines.append(words(file.checked) % [checked,file.messages.size()])
		for i in file.messages.size(): lines.append("  • "+words(file.gave) % words(file.messages[i].gave))
		lines.append("  • "+words(file.report.gave))
		once(words(file.again),"Again",func():
			picks=[]
			open())
	else:
		var step: Dictionary=steps[at]
		if picks.is_empty(): lines.append_array([words(file.intro),""])
		if at<file.messages.size(): lines.append_array([words(file.count) % [at+1,file.messages.size()],words(step.from),"","\""+words(step.text)+"\""])
		else: lines.append(words(step.text) % (reporter() if reporter()!="" else words(step.nobody)))
		lines.append("")
		if shown:
			var id: String=picks[at]
			lines.append(words(step.options.filter(func(option): return option.id==id)[0].result))
			if id=="check": lines.append(words(file.warn))
			once(words(file.next),"Next",func():
				shown=false
				open())
		else:
			lines.append(words(file.ask))
			for option in step.options: once(words(option.label),"Pick_"+str(option.id),func():
				picks.append(option.id)
				shown=true
				open())
	link(L.t("Alert inbox"),main.alert_inbox.show_inbox)
	finish(lines)
