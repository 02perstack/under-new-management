extends "res://game/ui/emergency_rehearsal_ui.gd"
## #1730: a case about measuring people. The crew negotiates three limits as a talk (conversation.gd), then each is broken.
## Opened from the Culture page. The texts are drafts in Training/cases/watch-agreement.json. Changes nothing in the factory.
## shortcut: the answers are not saved; keep them in the save once a debrief or record needs them.

const FILE="res://Training/cases/watch-agreement.json"
const Conversation=preload("res://game/sim/conversation.gd")

static var picks: Array=[] # the option ids so far
static var played: int=0 # the model they belong to

var back: Callable

static func case_file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

func desk_title() -> String:
	return ""

func open() -> void:
	if played!=model().get_instance_id():
		played=model().get_instance_id()
		picks=[]
	var file: Dictionary=case_file()
	var task: Dictionary=file.talk
	var now: Dictionary=Conversation.play(task,picks)
	begin(words(file.title),"watch_agreement")
	var lines: Array=[words(file.draft),""]
	if picks.is_empty(): lines.append_array([words(task.open),""])
	else:
		var last: Dictionary=now.steps.back()
		lines.append_array(["→ "+words(last.option.say),"%s: %s" % [words(last.reply.who),words(last.reply.text)],words(last.why),""])
	if now.done:
		var found: Dictionary=Conversation.check(task,picks,"es" if L.spanish() else "en")
		lines.append(words(file.happened))
		for line in found.talk.after: lines.append(str(line))
		for goal in task.goals:
			var ok: bool=found.metrics["ok."+str(goal.id)]
			lines.append("  %s · %s" % [words(file.met if ok else file.missed),words(goal.text)])
			if not ok: lines.append("    "+words(goal.why))
		for figure in found.talk.figures: lines.append("%s: %d → %d" % [L.t(figure.name),figure.from,figure.to])
		lines.append_array(["",words(file.broken)])
		if "nothing" in now.flags: lines.append(words(file.nobreak))
		else: for one in file.breaks: lines.append("  • "+words(one.text if Conversation.holds(one["if"],now.flags,now.now) else one.none))
		once(words(file.again),"Again",func():
			picks=[]
			open())
	else:
		lines.append(words(now.next.ask))
		for option in now.options: once(words(option.say),"Pick_"+str(option.id),func():
			picks.append(str(option.id))
			open())
	link(L.t("All measures"),back)
	finish(lines)
