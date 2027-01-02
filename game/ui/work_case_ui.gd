extends RefCounted
## #1681: the form with ten questions, the page that looks for names before the case is saved, and the end of such a case. It is played on
## the page of the dilemmas (role_day_ui.gd). The game keeps no case: only the file that the player saves stays.
const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const WorkCase=preload("res://game/sim/work_case.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const End=preload("res://game/ui/role_day_end.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const HOME="A case from your own work"

static var draft: Dictionary={} # the ten answers as typed; closing the game forgets them
static var invented: Array=[] # the words that the writer says are invented

static func head(game, words: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("ROLE DAYS")
	game.session_panels.directory=true
	game.session_panels.other_floor=true
	game.session_panels.report_header.text=L.t(HOME).to_upper()
	game.report_text.text=words
	game.report_text.set_meta("story",true)
	game.report_scroll.set_deferred("scroll_vertical",0)

static func show_form(game) -> void:
	head(game,L.t("Ten short answers become a case: others decide first, and then read what you did. Use invented names from the start. Your answers stay here until you close the game, and nothing is sent."))
	game.report_link(L.t("Play a case from a file…"),func(): Exchange.open_json(game,WorkCase.Pack.MAX_BYTES,func(file: Dictionary): open_file(game,file)))
	var fields: Dictionary={}
	for index in WorkCase.QUESTIONS.size():
		var key: String=WorkCase.QUESTIONS[index][0]
		var field: LineEdit=ProjectPanel.add_input(game.report_links,"Case_"+key,"%d. %s" % [index+1,L.t(WorkCase.QUESTIONS[index][2])])
		field.max_length=int(WorkCase.QUESTIONS[index][1])
		field.text=draft.get(key,"")
		field.text_changed.connect(func(words: String): draft[key]=words)
		field.text_submitted.connect(func(_words: String): # Enter goes on, as Tab does
			var following: Control=field.find_next_valid_focus()
			if following!=null: following.grab_focus())
		fields[key]=field
	game.report_link(L.t("Go on: look for names"),func():
		var made: Dictionary=WorkCase.ready(draft)
		if made.has("id"):
			game.inspector_history.step(game,"WORK CASE",func(): show_form(game),func(): show_names(game,made.id))
			return
		fields[made.key].grab_focus()
		game.set_status(L.t(made.error)+" "+fields[made.key].accessibility_name))
	game.report_link(L.t("Empty all ten answers"),func(): replace(game,{}))
	game.report_link(L.t("All role days"),func(): game.inspector_history.up(game,"ROLE DAYS",func(): Days.show_list(game)))
	game.open_detail_report()

## The form, one step under the days without a question, whatever pages were open in between.
static func to_form(game) -> void:
	var entries: Array=game.inspector_history.entries
	var at: int=entries.rfind_custom(func(entry): return entry.get("page","")=="ROLE AREA")
	if at>=0: entries.resize(at+1)
	show_form(game)

## Other answers take the place of those in the form, which are lost when no file holds them.
static func replace(game, answers: Dictionary) -> void:
	var go:=func():
		draft=answers.duplicate()
		invented=[]
		to_form(game)
	if draft==answers or draft.values().all(func(words): return words.strip_edges().is_empty()): go.call()
	else: game.shell.confirm_discard(L.t("Replace your ten answers?"),go,L.t("The answers in the form are lost unless you saved them to a file."))

static func open_file(game, file: Dictionary) -> void:
	var found: Dictionary=file if file.has("error") else WorkCase.parse(str(file.get("text","")))
	if found.has("error"): game.set_status(L.t(found.error))
	else: play(game,found.id,func(): show_form(game))

## `back` shows the page that the case was opened from.
static func play(game, id: String, back: Callable) -> void:
	game.inspector_history.step(game,"DILEMMAS",back,func(): Days.show_day(game,id,[],func(): game.inspector_history.up(game,"DILEMMAS",back),HOME))

static func show_names(game, id: String) -> void:
	var answers: Dictionary=RoleDay.written[id].answers
	var found: Array=WorkCase.names(answers)
	head(game,"\n\n".join([L.t("Before anybody else plays it, change the names of people, companies, customers, products and places, and every detail by which somebody could be recognised."),
		L.t("No word in your answers looks like a name.") if found.is_empty() else L.t("The words below look like names or contact details. Change them, or tick each one that is invented."),
		L.t("This check can miss names, above all at the start of a sentence and in small letters. Read your answers once more yourself."),
		L.t("The game sends nothing. You save one file and decide who gets it. They open it on this page with Play a case from a file.")]))
	for word in found:
		var tick:=CheckBox.new()
		tick.text=L.t("This is invented:")+" "+word.left(60)
		tick.accessibility_name=tick.text
		tick.custom_minimum_size.y=UiTheme.TARGET
		tick.button_pressed=word in invented
		tick.toggled.connect(func(on: bool):
			invented.erase(word)
			if on: invented.append(word))
		game.report_links.add_child(tick)
	game.report_link(L.t("Change the answers"),func(): to_form(game))
	game.report_link(L.t("Play it yourself first"),func(): play(game,id,func(): show_names(game,id)))
	game.report_link(L.t("Save the case to a file"),func():
		var left: Array=found.filter(func(word): return word not in invented)
		if not left.is_empty():
			game.set_status(L.t("Not saved yet. Change these words, or tick each one that is invented:")+" "+", ".join(left))
			return
		Exchange.save_json(game,"case_from_work.json",WorkCase.to_text(answers),func(outcome: Dictionary): game.set_status(L.t("File saved." if outcome.get("saved",false) else "The file could not be saved."))))
	game.open_detail_report()

## After the choice: both answers with what came of them, and what the writer says about it. Nothing is counted as right.
static func result(ctx: Dictionary) -> void:
	var game=ctx.game
	var answers: Dictionary=ctx.role.answers
	var own: String=str(ctx.get("own",{}).get(0,""))
	End.begin(ctx,[L.t(WorkCase.MARK),
		L.t("You chose:")+" "+str(ctx.role.moments[0].options[int(ctx.picks[0])].text)+("" if own.is_empty() else "\n"+L.t("In your own words, before you saw the answers:")+" "+own),
		L.t("What the writer did:")+" "+answers.did+"\n   → "+answers.did_led,
		L.t("The other answer:")+" "+answers.other+"\n   → "+answers.other_led+"\n"+L.t("Nobody tried it. This is what the writer thinks would have come of it."),
		L.t("What worked, and what the writer would do today:")+"\n"+answers.today,
		L.t("The game does not know which answer was right. Only people who were there can say, and this is what one of them says."),
		L.t("Talk about it")+"\n"+L.t("What would you have asked before you decided?")])
	game.report_link(L.t("Play the case again"),func(): Days.show_day(game,ctx.id,[],ctx.back,ctx.home))
	game.report_link(L.t("Write your own version of this case"),func(): replace(game,answers))
	game.report_link(L.t(HOME),ctx.back)
	End.finish(ctx,func(): result(ctx),false)
