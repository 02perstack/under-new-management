extends RefCounted
## #1719: a season on the screen: who plays which part, the story before and after each case, the clue that only this player sees, the
## question that needs everybody's clues, and ideas for the makers. The game sends nothing. Players tell each other their clues in their
## own way, and an idea becomes a file that the player passes on.

const L=preload("res://game/ui/localization.gd")
const Season=preload("res://game/sim/season.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const Pack=preload("res://game/sim/content_pack.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const SharedCaseUi=preload("res://game/ui/shared_case_ui.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")

static func say(value) -> String:
	return "" if value==null else RoleDay.text(value,L.spanish())

## The open shift's season, or {}. The pack may have another order since the shift began, so its cases are found by what was played.
static func here(model) -> Dictionary:
	var context: Dictionary=model.s.get(Campaign.KEY,{})
	if context.is_empty(): return {}
	var found: Dictionary=Campaign.find(context.pack,context.name)
	if found.has("error") or not found.pack.has("season"): return {}
	var played: Array=range(int(context.stage)+1).map(func(index): return Campaign.place(found.pack,context,index))
	if played[-1]<0: return {}
	var ids: Array=played.filter(func(at): return at>=0).map(func(at): return found.pack.campaign.stages[at])
	return {"season":found.pack.season,"scenario":ids.pop_back(),"earlier":ids,"pack":found.pack,"player":int(context.get("player",Season.ALONE)),"stage":int(context.stage)}

static func who(player: int) -> String:
	return L.t("I play alone and see every clue") if player==Season.ALONE else L.f("I am player %d",[player])

## Before the first case: the opening, and which player this is. `go` gets the number.
static func ask_player(game, pack: Dictionary, go: Callable) -> void:
	var dialog:=ConfirmationDialog.new()
	dialog.title=L.t(pack.name)
	dialog.ok_button_text=L.t("Start the season")
	var body:=VBoxContainer.new()
	dialog.add_child(body)
	for line in [say(pack.season.get("opening")),L.t("Each player plays every case on a computer of their own and finds other clues. Agree who is which player, then tell each other what you find.")]:
		if not line.is_empty(): label(body,line)
	var pick:=OptionButton.new()
	pick.name="SeasonPlayer"
	pick.accessibility_name=L.t("Which player are you?")
	for player in range(Season.players(pack.season)+1): pick.add_item(who(player))
	body.add_child(pick)
	dialog.confirmed.connect(func():
		dialog.queue_free()
		go.call(pick.selected))
	DialogFit.present(game,dialog,Vector2i(600,260))
	pick.grab_focus.call_deferred()

static func label(parent: Node, text: String) -> Label:
	var line: Label=SharedCaseUi.line(parent,text)
	line.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED # a story is in the language its makers wrote
	return line

static func page(game, text: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("SEASON")
	game.session_panels.directory=true
	game.report_text.text=text
	game.report_text.set_meta("story",true)
	game.report_scroll.set_deferred("scroll_vertical",0)

## The story in front of a case, on a page of its own; the shift stands still behind it.
static func show_before(game) -> void:
	var at: Dictionary=here(game.model)
	if at.is_empty(): return
	var told: Array=[say(at.season.get("opening")) if at.stage==0 else "",say(Season.part(at.season,at.scenario).get("before"))].filter(func(line): return not line.is_empty())
	if told.is_empty(): return
	page(game,"\n\n".join(told))
	game.session_panels.report_header.text=L.dynamic(L.t(game.model.s[Campaign.KEY].name))
	var begin: Button=game.report_link(L.t("To the shift"),func(): game.report_panel.hide(); game.refresh())
	game.open_detail_report()
	begin.grab_focus.call_deferred()

## What the report of a finished case adds: the story, the clue and the question.
static func append_report(game, told: Array[String]) -> void:
	var at: Dictionary=here(game.model)
	if at.is_empty() or not game.session_ended(): return
	var part: Dictionary=Season.part(at.season,at.scenario)
	if part.has("after"): told.append(say(part.after))
	var found: Dictionary=Season.clues(at.season,at.scenario,at.player)
	for player in found: told.append((L.f("Your clue, player %s. Tell the others: %s",[player,say(found[player])]) if at.player!=Season.ALONE else L.f("The clue of player %s: %s",[player,say(found[player])])))
	if found.is_empty() and part.has("clues"): told.append(L.t("This time another player has the clue."))
	if part.has("question"):
		told.append(L.f("A question for all of you: %s",[say(part.question)]))
		if game.model.s[Campaign.KEY].has("solved"): told.append(L.t("You answered it.")+(" "+say(part.solved) if part.has("solved") else ""))
		var ask: Button=game.report_link(L.t("Answer the question of the season"),func(): show_question(game))
		ask.set_meta("lead",true) # the clue stands far down in the details, so the way to it comes first
		game.report_links.move_child(ask,0)
	if not at.season.get("ideas",[]).is_empty(): game.report_link(L.f("What the makers answered (%d)",[at.season.ideas.size()]),func(): show_ideas(game))
	game.report_link(L.t("Write an idea for the makers"),func(): write_idea(game))
	if at.season.has("more") and Campaign.at_end(game.model.s[Campaign.KEY]): told.append(say(at.season.more))

static func show_question(game, said: String="") -> void:
	var at: Dictionary=here(game.model)
	var part: Dictionary=Season.part(at.season,at.scenario)
	game.inspector_history.push(game,game.show_report)
	var clues: Dictionary=Season.clues(at.season,at.scenario,at.player)
	for id in at.earlier: for player in Season.clues(at.season,id,at.player): clues[id+player]=Season.part(at.season,id).clues[player]
	var lines: Array=[say(part.question),L.t("Your clues so far")+"\n"+"\n".join(clues.values().map(func(line): return "• "+say(line)))]
	lines.append(L.t("The question needs the clues of at least two players. There is no limit on tries, and the season goes on without the answer."))
	page(game,"\n\n".join(lines))
	var field: LineEdit=ProjectPanel.add_input(game.report_links,"SeasonAnswer",L.t("Your answer together"))
	field.text=said
	var try=func():
		if field.text.strip_edges().is_empty(): return
		if Season.solves(at.season,at.scenario,field.text):
			# Kept with the shift, not with the computer: the next player and a replay find the question open.
			game.model.set_record(Campaign.KEY,game.model.s[Campaign.KEY].merged({"solved":true}))
			game.inspector_history.back(game)
			game.set_status(L.t("That is the answer."))
		else:
			game.session_panels.show_result(L.t("That is not it. Compare your clues again."))
			field.grab_focus()
			field.select_all()
	field.text_submitted.connect(func(_text): try.call())
	game.report_link(L.t("Try this answer"),try)
	game.open_detail_report()
	field.grab_focus.call_deferred()

static func show_ideas(game) -> void:
	var at: Dictionary=here(game.model)
	game.inspector_history.push(game,game.show_report)
	page(game,"\n\n".join([L.t("What players thought of, and what the makers answered.")]+at.season.ideas.map(func(row): return L.f("Idea: %s",[say(row.idea)])+"\n"+L.f("The makers: %s",[say(row.answer)]))))
	game.open_detail_report()

## An idea leaves the game only as a file that the player saves and gives to the maker.
static func write_idea(game) -> void:
	var at: Dictionary=here(game.model)
	var dialog:=ConfirmationDialog.new()
	dialog.title=L.t("Write an idea for the makers")
	dialog.ok_button_text=L.t("Save as a file…")
	dialog.dialog_hide_on_ok=false
	var body:=VBoxContainer.new()
	dialog.add_child(body)
	label(body,L.t("What did you find, or what should happen next? The game sends nothing: it saves a text file, and you give it to the makers. Leave out names and private things."))
	if at.season.has("ideas_to"): label(body,L.f("The makers say where it can go: %s",[say(at.season.ideas_to)]))
	var box: TextEdit=SharedCaseUi.named(body,SharedCaseUi.text_box(),"SeasonIdea",L.t("Your idea"))
	var feedback: Label=label(body,"")
	dialog.confirmed.connect(func():
		if box.text.strip_edges().is_empty():
			feedback.text=Sound.refused(dialog,L.t("Write your idea first."))
			return
		Exchange.save_text(dialog,at.pack.id+"-idea.txt",idea_text(at,box.text),func(result: Dictionary):
			if result.has("error"): feedback.text=L.dynamic(result.error)
			else:
				dialog.queue_free()
				game.set_status(L.t("Your idea is saved as a file. Nothing was sent."))))
	DialogFit.present(game,dialog,Vector2i(600,300))
	box.grab_focus.call_deferred()

static func idea_text(at: Dictionary, idea: String) -> String:
	return "\n".join([L.t(at.pack.name),L.f("After scenario %d of %d",[at.stage+1,at.pack.campaign.stages.size()]),"",idea.strip_edges().left(4000),""])

# The makers' side: two forms that the campaign builder opens.

static func form(parent: Window, title: String, done: Callable) -> Array:
	var dialog:=ConfirmationDialog.new()
	dialog.title=title
	dialog.ok_button_text="Keep"
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(600,360)
	scroll.follow_focus=true
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	dialog.add_child(scroll)
	var body:=VBoxContainer.new()
	scroll.add_child(body)
	dialog.confirmed.connect(func():
		done.call()
		dialog.queue_free())
	return [dialog,body]

static func field(body: Control, key: String, text: String, value) -> TextEdit:
	SharedCaseUi.line(body,text)
	var box: TextEdit=SharedCaseUi.named(body,SharedCaseUi.text_box(),key,text)
	box.text=say(value)
	return box

## Puts what a box holds into `part`: untouched words stay as they are in both languages, and an empty box leaves nothing behind.
static func keep(part: Dictionary, key: String, box: TextEdit) -> void:
	var words: String=box.text.strip_edges()
	if words.is_empty(): part.erase(key)
	elif words!=say(part.get(key)): part[key]=Pack.worded(part.get(key),words,L.spanish())

## The story of one case. `part` is changed in place when the maker keeps it.
static func edit_case(parent: Window, name: String, part: Dictionary) -> ConfirmationDialog:
	var made: Array=[]
	var texts: Dictionary={}
	var clues: Dictionary={}
	var answers:=LineEdit.new()
	made=form(parent,"Story and clues",func():
		for key in texts: keep(part,key,texts[key])
		var kept: Dictionary=part.get("clues",{})
		for player in clues: keep(kept,player,clues[player])
		part.erase("clues")
		if not kept.is_empty(): part.clues=kept
		var marks: Array=Array(answers.text.split(";",false)).filter(func(words): return not Season.plain(words).is_empty()).map(Season.seal)
		if not marks.is_empty(): part.answers=marks
		elif not part.has("question"): part.erase("answers"))
	var body: VBoxContainer=made[1]
	label(body,name)
	texts.before=field(body,"StoryBefore","The story before this case",part.get("before"))
	texts.after=field(body,"StoryAfter","The story after it",part.get("after"))
	SharedCaseUi.line(body,"Clues, shown after the shift. Give each player another one. A player only sees their own.")
	for player in range(1,Season.PLAYERS+1): clues[str(player)]=field(body,"Clue%d" % player,L.f("Clue of player %d",[player]),part.get("clues",{}).get(str(player)))
	texts.question=field(body,"StoryQuestion","A question that needs the clues of at least two players",part.get("question"))
	SharedCaseUi.line(body,"Accepted answers, with a semicolon between them. They are stored in a form that nobody can read at a glance. To keep the answers you gave before, leave this empty." if part.has("answers") else "Accepted answers, with a semicolon between them. They are stored in a form that nobody can read at a glance.")
	SharedCaseUi.named(body,answers,"StoryAnswers","Accepted answers")
	answers.max_length=400
	texts.solved=field(body,"StorySolved","What they read after the right answer",part.get("solved"))
	DialogFit.present(parent,made[0],Vector2i(640,480))
	texts.before.grab_focus()
	return made[0]

## What belongs to the whole season. Ideas are one line each: the idea, an equals sign, the answer.
static func edit_season(parent: Window, season: Dictionary) -> ConfirmationDialog:
	var texts: Dictionary={}
	var ideas: Array=[]
	var kept: Dictionary={} # the line shown -> the idea with both languages, so a new answer changes only its own line
	for row in season.get("ideas",[]): kept[(say(row.idea)+" = "+say(row.answer)).replace("\n"," ")]=row
	var shown: String="\n".join(kept.keys())
	var made: Array=form(parent,"The season",func():
		for key in texts: keep(season,key,texts[key])
		if ideas[0].text!=shown:
			season.ideas=Array(ideas[0].text.split("\n",false)).filter(func(row): return not row.strip_edges().is_empty()).map(func(row): return kept.get(row,{"idea":row.get_slice("=",0).strip_edges(),"answer":row.substr(row.find("=")+1).strip_edges() if row.contains("=") else ""}))
			if season.ideas.is_empty(): season.erase("ideas"))
	var body: VBoxContainer=made[1]
	texts.opening=field(body,"SeasonOpening","How the story starts, before the first case",season.get("opening"))
	texts.ideas_to=field(body,"SeasonIdeasTo","Where players can send their ideas. The game sends nothing itself, and this is public.",season.get("ideas_to"))
	SharedCaseUi.line(body,"What you answered: one line for each idea, an equals sign, then your answer. Leave out who had the idea, unless they agreed.")
	ideas.append(SharedCaseUi.named(body,SharedCaseUi.text_box(),"SeasonIdeas","What you answered"))
	ideas[0].text=shown
	texts.more=field(body,"SeasonMore","What players read when they reach the end of what is out so far",season.get("more"))
	DialogFit.present(parent,made[0],Vector2i(640,480))
	texts.opening.grab_focus()
	return made[0]
