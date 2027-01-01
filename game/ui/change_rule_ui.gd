extends RefCounted
## #1706: "Change one rule": choose one of ten numbers of a small factory, see one shift before and after, open a machine to see the
## steps that drive it, or play the changed factory. Nothing here is a lesson or a test, and every changed result says that it is one.

const L=preload("res://game/ui/localization.gd")
const Rule=preload("res://game/sim/change_rule.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const MACHINES=["Cutting machine","Assembly bench","Inspection table"]
const MINUTES_OF=["cutting","assembly","inspection"]
const DID=[["work","It works on an order"],["fetch","It is reserved: a person brings an order"],["stopped","It stands still"],["people","An order waits for a person"],["empty","No order waits for it"]]
const PAGE="CHANGE ONE RULE"

static func begin(game, text: String) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style(PAGE)
	game.session_panels.other_floor=true
	game.report_text.text=text
	game.report_text.set_meta("story",true)

static func finish(game) -> void:
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func open(game) -> void:
	begin(game,"\n\n".join([L.t("Here is a small factory: three machines, up to four people and six orders. Choose one rule and change its number. The factory then runs the same shift twice, once with the rule as it was and once with yours."),
		L.t("The factory is invented and simple. It is here to be curious with, not to learn a job from. You can break nothing: your own game stays as it is.")]))
	game.session_panels.directory=true
	for id in Rule.RULES:
		game.report_link(L.t(Rule.RULES[id].name)+"\n"+L.f("It is %d now.",[Rule.RULES[id].usual]),func(): game.inspector_history.step(game,PAGE,func(): open(game),func(): show_rule(game,id,int(Rule.RULES[id].usual))))
	finish(game)

static func changed(id: String, value: int) -> bool:
	return value!=int(Rule.RULES[id].usual)

## What stands wherever a result of this factory is shown.
static func mark(id: String, value: int) -> String:
	if not changed(id,value): return L.t("No rule is changed. This is the factory as it comes.")
	return L.f("CHANGED RULE. %s: %d instead of %d. Do not compare this result with a shift under the usual rules, your own or anybody else's.",[L.t(Rule.RULES[id].name),value,int(Rule.RULES[id].usual)])

## "The assembly bench did less" in one sentence: the reaction, before the figures.
static func reaction(before: Dictionary, after: Dictionary) -> String:
	if before==after: return L.t("Nothing changed. This rule was not what held the factory back.")
	var more: int=after.on_time-before.on_time
	if more!=0: return L.f("%d more orders arrive on time." if more>1 else ("One more order arrives on time." if more==1 else ("One order fewer arrives on time." if more==-1 else "%d orders fewer arrive on time.")),[absi(more)] if absi(more)>1 else [])
	return L.t("As many orders arrive on time as before, but something else moved. Look at the figures.")

static func show_rule(game, id: String, value: int, focus: bool=false) -> void:
	var before: Dictionary=Rule.run()
	var after: Dictionary=Rule.run(id,value) if changed(id,value) else before
	var lead: String=mark(id,value)+" "+(reaction(before,after) if changed(id,value) else L.t("Choose another number and watch what happens."))
	begin(game,lead+"\n\n"+L.t("Everything else in the shift stays the same, so every difference comes from this one number."))
	var pick:=OptionButton.new()
	pick.name="RuleValue"
	pick.accessibility_name=L.t(Rule.RULES[id].name)
	for each in Rule.RULES[id].values:
		pick.add_item(str(each)+(" · "+L.t("as it was") if not changed(id,each) else ""))
		pick.set_item_metadata(pick.item_count-1,each)
		if each==value: pick.select(pick.item_count-1)
	pick.item_selected.connect(func(index): show_rule(game,id,int(pick.get_item_metadata(index)),true))
	game.session_panels.note(game.session_panels.briefing,lead,UiTheme.CREAM)
	game.session_panels.report_lead=lead # the page says it above the figures, so the text below does not say it again
	var choice:=HFlowContainer.new() # above the figures, so that a small window shows the number and what it does together
	game.session_panels.briefing.add_child(choice)
	ProjectPanel.add_label(choice,L.t(Rule.RULES[id].name))
	choice.get_child(0).autowrap_mode=TextServer.AUTOWRAP_OFF
	choice.add_child(pick)
	game.session_panels.briefing.show()
	var rows: Array=[]
	for row in [["on_time","Orders on time"],["delivered","Orders delivered"],["cash","Money at the end"],["steps","Steps the people walked"],["last","Minute of the last delivery"]]:
		rows.append({"name":L.t(row[1]),"values":[before[row[0]],after[row[0]]],"shown":[before[row[0]],after[row[0]]].map(func(figure): return L.money(figure) if row[0]=="cash" else str(figure))})
	if changed(id,value): game.session_panels.add_chart(PageChart.compare(L.t("The factory before and after"),[L.t("Before"),L.t("After")],rows,-1))
	for index in MACHINES.size():
		game.report_link(L.f("Look inside: %s",[L.t(MACHINES[index])]),func(): game.inspector_history.step(game,"ONE RULE",func(): show_rule(game,id,value),func(): show_machine(game,id,value,index)))
	game.report_link(L.t("Play this factory yourself"),func(): game.confirm_session_change("Play this factory?",func(): play(game,id,value)))
	game.report_link(L.t("Choose another rule"),func(): game.inspector_history.up(game,PAGE,func(): open(game)))
	finish(game)
	if focus: pick.grab_focus.call_deferred()

## The steps that drive one machine, with this factory's own numbers, and where its minutes went.
static func show_machine(game, id: String, value: int, index: int) -> void:
	var before: Dictionary=Rule.run().machines[index]
	var after: Dictionary=Rule.run(id,value).machines[index]
	var minutes: int=int(value if id==MINUTES_OF[index] else Rule.RULES[MINUTES_OF[index]].usual)
	var steps: Array=["Every minute the game looks at this machine and goes down this list.",
		"1. Is the machine stopped? Then nothing happens this minute.",
		"2. Is there an order that needs this step? If not, the machine waits.",
		"3. Is somebody free who can do this step? If not, the order waits.",
		"4. That person goes to the order and carries it here, one step a minute.",
		"5. The machine works on it for %d minutes, one after the other.",
		"6. After %d minutes of work in all the machine is worn. Each further order takes 8 minutes more.",
		"7. The order is ready for the next step, and the list begins again."]
	begin(game,"\n\n".join([mark(id,value),"\n".join(steps.map(func(step): return L.f(step,[minutes] if step.begins_with("5.") else ([Rule.Scenario.Model.SERVICE_INTERVAL] if step.begins_with("6.") else []))))]))
	game.session_panels.report_header.text=L.t(MACHINES[index]).to_upper()
	var answers: Array=[L.t("Before"),L.t("After")] if changed(id,value) else [L.t("As it was")]
	var chart=PageChart.compare(L.f("Where its %d minutes went",[Rule.MINUTES]),answers,DID.map(func(row):
		var figures: Array=[before[row[0]],after[row[0]]].slice(0,answers.size())
		return {"name":L.t(row[1]),"values":figures,"shown":figures.map(func(figure): return str(figure))}),-1)
	chart.data.most=Rule.MINUTES
	game.session_panels.add_chart(chart)
	finish(game)

static func play(game, id: String, value: int) -> void:
	var error: String=game.start_workplace_case(JSON.stringify(Rule.factory(id,value) if changed(id,value) else Rule.factory()))
	if not error.is_empty():
		game.refuse(error)
		return
	if changed(id,value):
		game.model.set_record(Rule.KEY,{"id":id,"value":value})
		game.ghost=game.model.copy_model()
		game.opening_shift=game.model.s.duplicate(true)
	game.report_panel.hide()
	game.set_status(note(game.model) if changed(id,value) else mark(id,value))
	game.refresh()

## The mark of the open shift, "" when its rules are the usual ones.
static func note(model) -> String:
	var record: Dictionary=model.s.get(Rule.KEY,{})
	return "" if record.is_empty() else mark(str(record.id),int(record.value))
