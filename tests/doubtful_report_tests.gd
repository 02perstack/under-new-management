extends "res://tests/test_case.gd"
## #1593 (ACC-6110): one report of a role day may be late, empty or wrong without a word on the page. A second source always has the
## true figure, and the explanation lists each decision at which the page and the truth differed.
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const L=preload("res://game/ui/localization.gd")
const NEVER=["concerns","broken","quality_held","learner_skills","can_cut","can_inspect","time_agreed","dock_limit","floor_lead","refunds"]
var game

func press(text: String) -> void:
	for node in game.report_links.get_children():
		if node is Button and not node.is_queued_for_deletion() and node.text==text:
			node.pressed.emit()
			return
	check(false,"no button: "+text)

func best(role: Dictionary) -> Array: return role.play_best.map(func(pick): return int(pick))

func rules() -> void:
	var facts: Dictionary=RoleDay._file(RoleDay.REPORTS).facts
	for fact in facts:
		check(RoleDay.facts().has(fact) and fact not in NEVER,"a report that may fail is a figure of the game and says nothing about danger or people: "+fact)
		check(RoleDay._both(facts[fact].source) and not facts[fact].how.is_empty() and facts[fact].how.all(func(how): return how in ["late","empty","wrong"]),"it has a second source in both languages: "+fact)
	check(RoleDay.misread("$9,000")=="$7,200" and RoleDay.misread("5")=="4" and RoleDay.misread("0")=="1" and RoleDay.misread("Cedar · 150 · $650")=="Cedar · 120 · $650" and RoleDay.misread("")=="","a wrong figure is near the true one")

## Every day, played once with its best course: the fault begins after the first decision, and the second source never fails.
func every_day() -> void:
	var seen: Dictionary={}
	var visible: int=0
	for id in RoleDay.roles():
		var role: Dictionary=RoleDay.entry_for(id)
		var fault: Dictionary=RoleDay.report_fault(id,role)
		check(fault.is_empty()==RoleDay.checkable(id,role).is_empty(),id+": a day fails one report exactly when it has one that may")
		if fault.is_empty(): continue
		seen[fault.how]=true
		var day: Dictionary=RoleDay.play(id,best(role))
		check(day.doubt.rows.size()==role.moments.size() and range(int(fault.from)).all(func(at): return day.doubt.rows[at].shown==day.doubt.rows[at].truth),id+": the figure is true until the fault begins")
		var differs: Array=range(role.moments.size()).filter(func(at): return day.doubt.rows[at].shown!=day.doubt.rows[at].truth)
		visible+=int(not differs.is_empty())
		var at: int=differs[0] if not differs.is_empty() else int(fault.from)
		var page: Dictionary=RoleDay.play(id,best(role).slice(0,at))
		check(page.view.sees.filter(func(row): return row.id==fault.fact)[0].value==day.doubt.rows[at].shown,id+": the page shows what the report says")
		check(page.sources.filter(func(row): return row.id==fault.fact)[0].value==day.doubt.rows[at].truth,id+": the second source has the true figure")
		for row in page.sources: if row.id!=fault.fact: check(page.view.sees.filter(func(seen_row): return seen_row.id==row.id)[0].value==row.value,id+": no other report fails: "+row.id)
	check(seen.size()==3,"late, empty and wrong reports all occur: "+str(seen.keys()))
	check(visible>=20,"most of these days have a decision at which a careful player could notice: %d" % visible)
	for spared in ["production_operator","worker_safety_representative","safety_adviser"]: check(RoleDay.report_fault(spared,RoleDay.entry_for(spared)).is_empty(),"a day about danger has no failing report: "+spared)
	var versions: Dictionary={}
	for number in range(RoleDay.VERSIONS+1): versions[str(RoleDay.report_fault("maintenance_manager",RoleDay.entry_for("maintenance_manager"),number))]=true
	check(versions.size()>1,"another version of a day fails another way")
	check(RoleDay.play("a-suppliers-gift",[]).sources.is_empty(),"a dilemma has no failing report")

## A day whose page and truth differ at a decision, on the screen: check there, and read it in the explanation.
func on_screen(locale: String, size: Vector2i) -> void:
	game.shell.settings.set_value("accessibility","locale",locale)
	game.shell.apply_settings()
	root.size=size
	await process_frame
	var spanish: bool=locale=="es"
	var id: String=RoleDay.roles().keys().filter(func(each):
		var fault: Dictionary=RoleDay.report_fault(each,RoleDay.entry_for(each))
		if fault.is_empty() or RoleDay.versions(RoleDay.entry_for(each))>0: return false
		return RoleDay.play(each,best(RoleDay.entry_for(each))).doubt.rows.any(func(row): return row.shown!=row.truth))[0]
	var role: Dictionary=RoleDay.entry_for(id)
	var picks: Array=best(role)
	var doubt: Dictionary=RoleDay.play(id,picks,spanish).doubt
	var at: int=range(doubt.rows.size()).filter(func(index): return doubt.rows[index].shown!=doubt.rows[index].truth)[0]
	Days.unfolded=true
	Days.show_day(game,id,[])
	for index in picks.size():
		await process_frame
		var box: Control=game.session_panels.story.find_child("SecondSource",true,false)
		check(box!=null and box.is_visible_in_tree(),"a second source is offered at decision %d" % (index+1))
		if index==at:
			check(not (game.report_text.text+game.session_panels.story.get_child(1).text).contains(L.t("When a report could be doubted")),"the page does not announce the failed report")
			var asks: Array=box.get_children().filter(func(node): return node is Button)
			check(asks.size()==RoleDay.play(id,picks.slice(0,index)).sources.size() and asks.all(func(node): return node.focus_mode==Control.FOCUS_ALL),"every figure that may fail has a button, and the keyboard reaches it")
			asks.filter(func(node): return node.text==L.f("Check: %s",[doubt.label]))[0].grab_focus()
			var enter:=InputEventAction.new()
			enter.action="ui_accept"
			enter.pressed=true
			root.push_input(enter)
			await process_frame
			enter=enter.duplicate()
			enter.pressed=false
			root.push_input(enter)
			for frame in 2: await process_frame
			var finding: Label=box.find_child("Finding",true,false)
			check(finding!=null and finding.text.contains(Days.seen(doubt.rows[at].truth)),"the second source answers with the true figure: "+locale)
			check(not box.get_children().any(func(node): return node is Button and not node.is_queued_for_deletion()),"one check for each decision")
			check(game.get_viewport().gui_get_focus_owner()!=null,"the keyboard keeps its place")
		press(RoleDay.text(role.moments[index].options[picks[index]].text,spanish))
	await process_frame
	press(L.t("Skip this question"))
	await process_frame
	var said: String=game.report_text.text
	for part in [L.t("When a report could be doubted"),L.t("You checked it there."),L.f("This source had the true figure all day: %s.",[doubt.source])]: check(said.contains(part),"the explanation says: "+part)
	check(said.count(L.t("You checked it there."))==1,"only the decision with a check counts as checked")
	if spanish: check(not said.contains("the page said") and not said.contains("One report"),"no English is left: "+said.left(300))

func run() -> void:
	L.install()
	L.select_locale("en")
	rules()
	every_day()
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 4: await process_frame
	await on_screen("en",Vector2i(1440,900))
	await on_screen("es",Vector2i(960,600))
	await on_screen("en",Vector2i(1920,1080))
	L.select_locale("en")
	for failure in failures: printerr(failure)
	print(("PASS: doubtful report %d checks: ACC-6110" % checks) if failures.is_empty() else ("FAIL: doubtful report %d of %d checks failed" % [failures.size(),checks]))
	quit(0 if failures.is_empty() else 1)
