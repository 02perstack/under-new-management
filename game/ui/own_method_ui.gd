extends RefCounted
## #1586: write a one-page method, let another person follow it one step at a time, and read where they stopped (own_method.gd).
const L=preload("res://game/ui/localization.gd")
const Own=preload("res://game/sim/own_method.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const SharedCaseUi=preload("res://game/ui/shared_case_ui.gd")
const SAVED="Saved in your practice journal"

static func begin(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILES")
	game.session_panels.report_header.text=L.t("A method for somebody else").to_upper()
	game.report_text.set_meta("story",true) # read before doing, so a small window never folds it away

static func finish(game, lines: Array) -> void:
	game.report_text.text="\n\n".join(lines.filter(func(line): return line!=""))
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func link(game, text: String, key: String, action: Callable) -> Button:
	var made: Button=game.report_link(text,action)
	made.text=text # as typed
	made.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # the name of a method may be a word of the game
	made.name=key
	made.alignment=HORIZONTAL_ALIGNMENT_LEFT
	return made

static func deeper(game, action: Callable) -> void:
	game.inspector_history.step(game,"OWN METHODS",func(): show(game),action)

## A sentence of the game around the words of a person, which stay as they were typed: L.f would turn a $ or a minute in them into something else.
static func with(sentence: String, values: Array) -> String:
	return L.t(sentence) % values

static func name_of(row: Dictionary) -> String:
	return row.task if row.task!="" else L.t("A method without a task yet")

static func show(game) -> void:
	begin(game)
	link(game,L.t("Write a method"),"NewMethod",func(): deeper(game,func(): page(game,"")))
	var rows: Array=Own.list()
	rows.reverse()
	for row in rows:
		var id: String=row.id
		link(game,name_of(row)+"\n"+(L.t("Nobody has tried it yet") if row.tries.is_empty() else L.f("Tries so far: %d",[row.tries.size()])),"Method_"+id,func(): deeper(game,func(): page(game,id)))
	finish(game,[L.t("You know how to do something. Write it down on one page, so that another person can do it without you. Then let somebody who does not know the task follow the page, word by word, while you say nothing. You see where your page failed them."),
		L.t("Any task will do that the other person can really try: something in this game, at your workplace or at home. Nothing where a wrong step could hurt somebody."),
		L.t("The methods are in the practice journal on this device. Everybody who uses the game here can read and follow them, and no export contains them.")])

## The page itself: the form for its writer, the words alone for anybody else. Above it stands what happened when somebody followed it.
static func page(game, id: String, problem: String="") -> void:
	begin(game)
	var row: Dictionary=Own.found(id)
	if row.is_empty(): row={"id":"","task":"","need":"","steps":[],"result":"","tries":[]}
	var own: bool=id=="" or Own.Rules.mine(row)
	var lines: Array=[L.t(problem) if problem!="" else ""]
	var save: Callable=func() -> String: return ""
	var now:={"id":row.id}
	if own: save=form(game,row,now)
	else: lines.append_array([L.t("This was written with another learner record, so it can be followed here but not changed."),words(row)])
	# Every button keeps what was typed before it does its own work.
	var after:=func(action: Callable):
		var refused: String=save.call()
		if refused!="": game.refuse(refused)
		else: action.call()
	if own: link(game,L.t("Save"),"SaveMethod",func(): after.call(func():
		page(game,now.id)
		game.set_status(L.t(SAVED))))
	var open: Dictionary=Own.open_try(row)
	if not open.is_empty(): link(game,L.f("Go on at step %d",[int(open.step)+1]) if int(open.step)<open.steps.size() else L.t("Go on at the last question"),"GoOnFollowing",func(): after.call(func(): follow(game,now.id)))
	link(game,L.t("Let somebody follow it"),"Follow",func(): after.call(func():
		var fresh: Dictionary=Own.found(now.id)
		var refused: String="Before somebody can follow it, the page needs the task." if fresh.is_empty() else Own.missing(fresh)
		if refused=="": refused=Own.begin(now.id)
		if refused=="": follow(game,now.id)
		else:
			page(game,now.id,refused)
			game.refuse(refused)))
	if id!="":
		var remove: Button=link(game,L.t("Delete"),"DeleteMethod",func(): pass)
		remove.pressed.connect(func(): if ProjectPanel.confirmed(remove):
			now.id="gone"
			var refused: String=Own.delete(id)
			if refused!="": game.refuse(refused)
			show(game))
	if row.tries.is_empty(): lines.append(L.t("Write for somebody who is tired and has never done it. One action in each step, in the order of the work, with the word for each thing that they will see."))
	else:
		var tries: Array=row.tries.map(func(one): return try_text(row,one))
		tries.reverse()
		lines.append(L.t("Where the page stopped them")+"\n"+"\n\n".join(tries))
		if own: lines.append(L.t("Change the page, not the person. Then let somebody new follow it: who has done it once knows too much."))
	finish(game,lines)

static func words(row: Dictionary) -> String:
	var lines: Array=[name_of(row)]
	if row.need!="": lines.append(with("You need: %s",[row.need]))
	for index in row.steps.size(): lines.append("%d. %s" % [index+1,row.steps[index]])
	if row.result!="": lines.append(with("It worked when: %s",[row.result]))
	return "\n".join(lines)

## The four fields. Each keeps its words when the page is left; the answer saves them all at once. `now.id` is the method they go to.
static func form(game, row: Dictionary, now: Dictionary) -> Callable:
	var links: Node=game.report_links
	var task: LineEdit=ProjectPanel.add_input(links,"Task",L.t("The task"))
	var need: LineEdit=ProjectPanel.add_input(links,"Need",L.t("What they need before they start"))
	ProjectPanel.add_label(links,L.t("The steps, one on each line"))
	var steps: TextEdit=SharedCaseUi.named(links,SharedCaseUi.text_box(),"Steps",L.t("The steps, one on each line"))
	steps.custom_minimum_size=Vector2(0,200)
	steps.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var result: LineEdit=ProjectPanel.add_input(links,"Result",L.t("How they see that it worked"))
	for field in [task,need,result]: field.max_length=0 # nothing that is pasted is cut
	task.text=row.task
	need.text=row.need
	steps.text="\n".join(row.steps)
	result.text=row.result
	var save:=func() -> String:
		var page_now: Dictionary={"task":task.text.strip_edges(),"need":need.text.strip_edges(),"steps":Own.steps_of(steps.text),"result":result.text.strip_edges()}
		var kept: Dictionary=Own.found(now.id)
		if not kept.is_empty() and Own.same_page(kept,page_now): return ""
		var done: Dictionary=Own.put(now.id,page_now)
		now.id=done.id
		return done.problem
	for field in [task,need,steps,result]: ProjectPanel.keep_typed(field,func(_text): game.answer(save.call(),L.t(SAVED)))
	return save

static func step_name(one: Dictionary, step: int) -> String:
	return with("step %d, “%s”",[step+1,one.steps[step]]) if step<one.steps.size() else L.t("the result")

static func try_text(row: Dictionary, one: Dictionary) -> String:
	var lines: Array=[]
	var when: String=one.at.replace("T"," ").left(16)
	match one.get("end",""):
		"reached": lines.append(with("%s: they reached the result.",[when]))
		"missed": lines.append(with("%s: they did every step, but the result was not there.",[when]))
		"left": lines.append(with("%s: they ended it at %s.",[when,step_name(one,int(one.step))]))
		_: lines.append(with("%s: not finished. They are at %s.",[when,step_name(one,int(one.step))]))
	for note in one.notes:
		var place: String=step_name(one,int(note.step))
		lines.append("• "+(with("Stopped at %s.",[place]) if note.stopped else with("Went on, but wrote at %s.",[place]))+("" if note.why=="" else " "+with("Their words: %s",[note.why])))
	if one.notes.is_empty(): lines.append("• "+L.t("No step stopped them."))
	if not Own.same_page(row,one): lines.append("• "+L.t("You have changed the page since then."))
	return "\n".join(lines)

## One step for the follower, and nothing of what comes after it.
static func follow(game, id: String) -> void:
	var row: Dictionary=Own.found(id)
	var one: Dictionary=Own.open_try(row) if not row.is_empty() else {}
	if one.is_empty(): return page(game,id)
	begin(game)
	var step: int=int(one.step)
	var which: int=row.tries.size()-1
	var asking: bool=step>=one.steps.size()
	var old: Dictionary=Own.note_at(one,step)
	var lines: Array=[one.task]
	if step==0:
		lines.append(L.t("Give the computer to the other person now. To the person who follows: do exactly what the page says, and nothing that it does not say. To the writer: watch, and say nothing."))
		if one.need!="": lines.append(with("You need: %s",[one.need]))
	if asking: lines.append_array([L.t("That was the last step."),with("It worked when: %s",[one.result]),L.t("Is it so?")])
	else: lines.append_array([L.f("Step %d of %d",[step+1,one.steps.size()]),one.steps[step]])
	if old.get("stopped",false): lines.append(L.t("The stop is noted. Now the writer may help. Whatever they have to say is missing on the page."))
	var why: LineEdit=ProjectPanel.add_input(game.report_links,"Why",L.t("What is missing or unclear here? You can leave it empty."))
	why.max_length=0
	why.text=old.get("why","")
	ProjectPanel.keep_typed(why,func(text: String): game.answer(Own.note(id,which,step,text),L.t(SAVED)))
	var then:=func(stopped: bool, action: Callable, next: Callable):
		var refused: String=Own.note(id,which,step,why.text,stopped) if stopped or why.text!=old.get("why","") else ""
		if refused=="": refused=action.call()
		if refused!="": game.refuse(refused)
		else: next.call()
	var on:=func(): follow(game,id)
	var back:=func(): page(game,id)
	var nothing:=func() -> String: return ""
	if asking:
		link(game,L.t("Yes, it is so"),"Reached",func(): then.call(false,func(): return Own.finish(id,"reached"),back))
		link(game,L.t("No, it is not"),"Missed",func(): then.call(true,func(): return Own.finish(id,"missed"),back))
	else:
		link(game,L.t("Done, next step"),"NextStep",func(): then.call(false,func(): return Own.go_on(id,step+1),on))
		if not old.get("stopped",false): link(game,L.t("I cannot go on"),"CannotGoOn",func(): then.call(true,nothing,on))
	if step>0: link(game,L.t("The step before"),"StepBefore",func(): then.call(false,func(): return Own.go_on(id,step-1),on))
	link(game,L.t("End here"),"EndTry",func(): then.call(false,func(): return Own.finish(id,"left"),back))
	finish(game,lines)
