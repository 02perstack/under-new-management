extends "res://game/ui/emergency_rehearsal_ui.gd"
## #1725: six suggestions of a planning program, shown with the facts it used; the one it never had costs one of two looks.
## Opened from the alert inbox. The texts are drafts in Training/cases/automatic-suggestions.json. Changes nothing in the factory.
## shortcut: the answers live on this page and are not saved; keep them in the save once a debrief or record needs them.

const FILE="res://Training/cases/automatic-suggestions.json"
const LOOKS=2

var picks: Array=[] # "follow" or "aside", one a suggestion
var looked: Array=[] # the suggestions looked into
var shown: bool=false # the result of the last answer stands on the page
var played: int=0 # the model the answers belong to

static func case_file() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FILE))

func desk_title() -> String:
	return ""

## {blind: wrong ones followed, doubt: good ones set aside, wrong, good}
static func counts(all: Array, decided: Array) -> Dictionary:
	var out: Dictionary={"blind":0,"doubt":0,"wrong":0,"good":0}
	for at in decided.size():
		var good: bool=all[at].good
		out["good" if good else "wrong"]+=1
		if good and decided[at]=="aside": out.doubt+=1
		if not good and decided[at]=="follow": out.blind+=1
	return out

func open() -> void:
	if played!=model().get_instance_id():
		played=model().get_instance_id()
		picks=[]
		looked=[]
		shown=false
	var file: Dictionary=case_file()
	var all: Array=file.suggestions
	var at: int=picks.size()-(1 if shown else 0)
	begin(words(file.title),"suggestion_check")
	var lines: Array=[words(file.draft),""]
	if at==all.size():
		var found: Dictionary=counts(all,picks)
		lines.append_array([words(file.blind) % [found.blind,found.wrong],words(file.doubt) % [found.doubt,found.good],words(file.looks) % [looked.size(),LOOKS],""])
		for i in all.size():
			lines.append("  • "+words(file.row) % [words(all[i].name),words(file.followed if picks[i]=="follow" else file.left),words(file.right if all[i].good else file.wrong)])
			lines.append("    "+words(file.never) % words(all[i].unseen))
		once(words(file.again),"Again",func():
			picks=[]
			looked=[]
			open())
	else:
		var step: Dictionary=all[at]
		if picks.is_empty() and looked.is_empty(): lines.append_array([words(file.intro),""])
		lines.append_array([words(file.count) % [at+1,all.size(),int(step.sure)],words(step.says),"",words(file.used)])
		for fact in step.used: lines.append("  • "+words(fact))
		lines.append("")
		if at in looked: lines.append(words(file.found) % words(step.unseen))
		if shown:
			lines.append(words(step[picks[at]]))
			if at not in looked: lines.append(words(file.never) % words(step.unseen))
			once(words(file.next),"Next",func():
				shown=false
				open())
		else:
			lines.append(words(file.ask))
			for answer in ["follow","aside"]: once(words(file["do_"+answer]),"Pick_"+answer,func():
				picks.append(answer)
				shown=true
				open())
			if at not in looked:
				if looked.size()<LOOKS: once(words(file.do_look) % (LOOKS-looked.size()),"Look",func():
					looked.append(at)
					open())
				else: lines.append(words(file.no_looks))
	link(L.t("Alert inbox"),main.alert_inbox.show_inbox)
	finish(lines)
