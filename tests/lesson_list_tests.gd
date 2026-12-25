extends "res://tests/test_case.gd"
## ACC-4820 to ACC-4824: the list of method lessons says the draft notice once, folds its topics, shows what the player did,
## and has a first lesson for every job.
const L=preload("res://game/ui/localization.gd")
const List=preload("res://game/ui/lesson_list.gd")
const Player=preload("res://game/ui/module_player.gd")
const Module=preload("res://game/sim/method_module.gd")
const Modules=preload("res://game/sim/method_modules.gd")
const Rubric=preload("res://game/sim/rubric_engine.gd")
const Journal=preload("res://game/sim/practice_journal.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const Model=preload("res://game/sim/simulation.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const SAFETY=3

var game

func _initialize(): if preload("res://game/automation_profile.gd").check(self): call_deferred("run")

func link(node_name: String): return game.report_links.find_child(node_name,true,false)

func next_step() -> Button: return game.session_panels.primary_action

func settle() -> void:
	for frame in 4: await process_frame

func shown() -> Array:
	return game.report_links.get_children().filter(func(b): return b.visible and not b.is_queued_for_deletion())

func run() -> void:
	L.install()
	L.select_locale("en")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Journal.PATH))
	var all: Array=List.lessons()
	table_checks(all)
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	game.launch_business(1)
	await settle()
	Player.show_list(game)
	await settle()
	await new_player(all)
	await player_with_work(all)
	await passed_is_kept()
	await jobs_on_a_phone()
	await report_offer()
	if failures.is_empty(): print("PASS: lesson list %d checks: ACC-4820 ACC-4821 ACC-4822 ACC-4823 ACC-4824" % checks)
	game.queue_free()
	await settle()
	quit(0 if failures.is_empty() else 1)

func table_checks(all: Array) -> void:
	for m in all: check(List.topic(m.method_id)>=0,"every lesson has a topic: "+m.id)
	var families:=RegEx.create_from_string("(?m)^\\| *([A-Z]{2})\\d+ *\\|").search_all(FileAccess.get_file_as_string("res://docs/planning/method-tiers.md"))
	check(families.size()>300,"the method catalogue is read")
	for found in families: check(List.topic(found.get_string(1)+"999")>=0,"a coming lesson has a topic: "+found.get_string(1))
	for area in RoleDayUi.AREAS:
		for job in area[1]:
			var first: Array=all.filter(func(m): return m.id==List.FIRST.get(job,""))
			check(first.size()==1 and List.builds_on(first[0],all).is_empty(),"a first lesson that needs no other lesson: "+job)
	check(List.topic("HP9")==1 and List.topic("HP5")==4 and List.topic("HP12")==6,"a full method number wins over its family")
	for m in all: for lang in ["en","es"]:
		L.select_locale(lang)
		var title: String=List.short_title(m)
		check(not title.contains("not reviewed") and not title.contains("sin revisar") and not title.contains("()") and title.length()>4,"a plain title: "+title)
	L.select_locale("en")
	var titles: Array=all.map(func(m): return List.short_title(m))
	for want in ["Overall equipment effectiveness (OEE)","Union organizing: a decision case (US, National Labor Relations Act)","Safety-II: adapting to delays and capacity limits","Reliability-Centred Maintenance"]: check(want in titles,"only the number and the notice go: "+want)
	for m in all: check(titles.count(List.short_title(m))==1,"no two lessons look the same: "+m.id)
	# A lesson whose state differs from the notice at the top says so itself.
	var fresh: Dictionary={"passed":false,"tried":0,"total":4,"last":""}
	var known: Dictionary=all[0].duplicate(true)
	check(List.row_text(known,fresh)==List.short_title(known),"an untouched lesson is only its name")
	known.sources=[]
	check(List.row_text(known,fresh).contains("sources not yet recorded"),"a lesson without sources keeps its own label")

func new_player(all: Array) -> void:
	var page: String=" ".join(game.report_panel.find_children("*","Label",true,false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return l.text))
	check(page.count(Module.DRAFT_LABEL.en)==1,"the draft notice stands once: %d" % page.count(Module.DRAFT_LABEL.en))
	check(shown().size()<=10 and not shown().any(func(b): return b.name.begins_with("Lesson_")),"a new player sees topics, not %d rows: %d" % [all.size(),shown().size()])
	check(next_step().visible and next_step().text=="Start here: "+List.short_title(all.filter(func(m): return m.id==List.SAFETY_FIRST[0])[0]) and not link("Continue").visible and not link("StartHere").visible,"a new player has one place to start")
	check(next_step().has_focus(),"a keyboard or controller starts on it: "+str(root.gui_get_focus_owner()))
	check(link("JobPicker").text=="Your job: New starter" and link("JobPicker").accessibility_name=="Your job","the job is asked, with its name for a screen reader")
	var head: Button=link("Topic%d" % SAFETY)
	check(head.text=="Safety: %d lessons" % all.filter(func(m): return List.topic(m.method_id)==SAFETY).size() and head.accessibility_name.ends_with("Folded"),"a topic says what it holds: "+head.text)
	# The keyboard: from the picker down to a topic, unfold it, and on to its first lesson.
	head.grab_focus()
	await tap(KEY_ENTER)
	check(link("Lesson_sa1-hierarchy-of-controls").visible and head.accessibility_name.ends_with("Unfolded") and head.has_focus(),"Enter unfolds a topic and stays on it")
	await tap(KEY_TAB)
	check(link("Lesson_sa1-hierarchy-of-controls").has_focus(),"Tab goes on to its lessons, and the hierarchy of controls is the first of Safety")
	check(game.report_links.get_children().filter(func(b): return b.name.begins_with("Lesson_")).size()==all.size(),"every lesson is in one topic")
	# The choice of a job.
	var picker: OptionButton=link("JobPicker")
	for i in picker.item_count:
		if picker.get_item_metadata(i)=="maintenance_manager":
			picker.select(i)
			picker.item_selected.emit(i)
	check(next_step().text=="Start here: Asset Criticality Analysis" and picker.text=="Your job: Maintenance manager","another job starts elsewhere: "+next_step().text)
	Player.show_list(game)
	await settle()
	check(link("JobPicker").text=="Your job: Maintenance manager" and link("Lesson_sa1-hierarchy-of-controls").visible,"the job and the open topic are kept")

func player_with_work(all: Array) -> void:
	game.model.s[Modules.KEY]={"su1-reorder-eoq":{"attempts":[{"n":1,"scenario":"s1","metrics":{},"minute":0}]}}
	set_practised({"su1-reorder-eoq/s1":"2026-01-05","sa2-risk-matrix/s1":"2026-01-02","ma1-asset-criticality/passed":"2026-01-04"})
	Player.show_list(game)
	await settle()
	check(next_step().text=="Continue: "+List.short_title(all.filter(func(m): return m.id=="su1-reorder-eoq")[0]),"the lesson of the latest day goes on: "+next_step().text)
	check(link("Lesson_su1-reorder-eoq").text.contains(" · 1 of 5 scenarios tried · Last practised"),"a started lesson says how far: "+link("Lesson_su1-reorder-eoq").text)
	check(link("Lesson_sa2-risk-matrix").text.contains("Last practised") and not link("Lesson_sa2-risk-matrix").text.contains("tried"),"work in another factory shows only its day")
	check(link("Lesson_ma1-asset-criticality").text.begins_with("Asset Criticality Analysis · passed") and link("Topic1").text.contains(": 1 of "),"a passed lesson counts in every factory: "+link("Topic1").text)
	check(link("StartHere").visible and link("StartHere").text.begins_with("Next: ") and link("StartHere").get_meta("lesson").begins_with("ma"),"after the first lesson the next one that builds on nothing open: "+link("StartHere").text)
	var done: Dictionary={}
	for m in all: done[m.id]={"passed":List.topic(m.method_id)==1}
	check(List.next_lesson("maintenance_manager",all,done).is_empty(),"nothing is offered when a topic is finished")
	for m in all: done[m.id]={"passed":m.id=="su1-reorder-eoq"}
	done.clear()
	for id in List.SAFETY_FIRST: # T-024: safety first, and in this order
		check(List.builds_on(all.filter(func(m): return m.id==id)[0],all).all(func(other): return done.get(other.id,{"passed":false}).passed),"ACC-5735: %s comes after the lessons it builds on" % id)
		for m in all: done[m.id]=done.get(m.id,{"passed":false})
		check(List.next_lesson("new_starter",all,done).id==id,"ACC-5735: a new starter gets %s next, not %s" % [id,List.next_lesson("new_starter",all,done).id])
		done[id]={"passed":true}
	for m in all: done[m.id]={"passed":m.id=="su1-reorder-eoq"}
	check(List.next_lesson("storeperson",all,done).id.begins_with("su"),"the next lesson stays with its own family of methods: "+List.next_lesson("storeperson",all,done).id)
	# The list follows the work done in a lesson that was opened from it.
	link("Lesson_sa2-risk-matrix").pressed.emit()
	await settle()
	var dialog: AcceptDialog=game.find_child("ModulePlayer",true,false)
	check(dialog!=null and " ".join(dialog.find_children("*","Label",true,false).map(func(l): return l.text)).contains(Module.DRAFT_LABEL.en),"the label stands on the lesson's own page")
	set_practised({"sa2-risk-matrix/passed":Journal.today(),"ma1-asset-criticality/passed":"2026-01-04"})
	dialog.queue_free()
	await settle()
	check(link("Lesson_sa2-risk-matrix").text=="Risk matrix and risk assessment · passed · Last practised today","the row is up to date after the lesson closes: "+link("Lesson_sa2-risk-matrix").text)
	var icons: Array=["ma1-asset-criticality","su1-reorder-eoq","le2-eight-wastes"].map(func(id): return link("Lesson_"+id).icon)
	check(icons[0]!=icons[1] and icons[1]!=icons[2] and icons[0]!=icons[2],"passed, started and new have marks of their own")
	L.select_locale("es")
	Player.show_list(game)
	await settle()
	check(next_step().text.begins_with("Continuar: ") and link("StartHere").text.begins_with("Siguiente: ") and link("Topic%d" % SAFETY).text.begins_with("Seguridad: 1 de ") and link("JobPicker").text.begins_with("Tu puesto: ") and game.report_text.text.begins_with(Module.DRAFT_LABEL.es),"Spanish")
	L.select_locale("en")

## Passing a lesson on screen is remembered on this device, beside the days of its scenarios.
func passed_is_kept() -> void:
	var id: String="framework-example"
	var book: Dictionary=Rubric.new_book()
	for row in [["s2",{"ok.availability":true}],["s3",{"rank_consistent":true,"rank_ok":true,"complete":true}],["f1",{"ok.mtbf":true}]]: Rubric.record(book,row[0],row[1],0)
	game.model.s[Modules.KEY]={id:book}
	var dialog: AcceptDialog=Player.open(game,id)
	await settle()
	for value in ["300","900"]:
		dialog.find_child("item_mtbf",true,false).text=value
		dialog.find_child("CheckButton",true,false).pressed.emit()
		await settle()
		check(Journal.read().practised.has(id+"/passed")==(value=="900"),"only a passed lesson is kept as passed: "+value)
	dialog.queue_free()
	await settle()

## The list of jobs scrolls at any size, so on a phone it keeps the text and the row height of the page around it.
func jobs_on_a_phone() -> void:
	root.size=Vector2i(844,390)
	Player.show_list(game)
	await settle()
	var jobs: PopupMenu=link("JobPicker").get_popup()
	link("JobPicker").show_popup()
	await settle()
	var pixels: Vector2i=UiTheme.window_pixels(root)
	var words: int=jobs.get_theme_font_size("font_size")
	check(words==UiTheme.body_size(pixels) and words>UiTheme.BODY_SIZE,"the jobs are as large as other text: %d" % words)
	check(jobs.get_theme_font("font").get_height(words)+jobs.get_theme_constant("v_separation")>=UiTheme.on_screen(UiTheme.TARGET,pixels)-2,"a job is as tall as a finger")
	jobs.hide()
	# A menu that can show all its rows still shrinks its text to do so.
	var short:=PopupMenu.new()
	for i in 24: short.add_item(str(i))
	game.add_child(short)
	short.popup()
	await settle()
	check(short.get_theme_font_size("font_size")<words,"24 rows fit the screen: %d" % short.get_theme_font_size("font_size"))
	short.queue_free()
	root.size=Vector2i(1440,900)
	await settle()

## The report offers one lesson, and it is the lesson for the cause the report names.
func report_offer() -> void:
	set_practised({})
	for kind in List.FOR_CAUSE: for id in List.FOR_CAUSE[kind]:
		check(id=="pr11-wip-limits" or id in Module.list(),"an offered lesson exists: "+id) # pr11 comes with its own branch
	check(List.first_open(game.model,["no-such-lesson"]).is_empty() and List.first_open(game.model,["no-such-lesson","le2-eight-wastes"]).id=="le2-eight-wastes","a lesson that is not installed is passed over")
	check(List.for_cause(game.model,"").is_empty() and List.for_cause(game.model,"missing").is_empty(),"no lesson is made up for a cause without one")
	var model=game.model
	var job: Dictionary=model.s.jobs[0]
	var kind: int=Model.ASSEMBLY
	job.status="Waiting"
	job.stage=kind
	job.due=10
	var stations: Array=model.s.stations.filter(func(station): return station.kind==kind)
	game.show_report()
	check(link("CauseLesson")==null,"nothing is offered while the shift runs")
	model.s.minute=model.shift_limit()
	game.ghost=null
	for station in stations: station.broken=true
	model.s.supply.spares=0
	check(Insights.cause_kind(model)=="breakdown" and Insights.cause(model).contains("broken down"),"the word and the report name the same cause: "+Insights.cause_kind(model))
	game.show_report()
	await settle()
	check(link("CauseLesson").text=="Lesson on this cause: MTBF, MTTR and failure rate","a breakdown offers the breakdown lesson")
	link("CauseLesson").pressed.emit()
	await settle()
	var dialog: AcceptDialog=game.find_child("ModulePlayer",true,false)
	check(dialog!=null and game.report_panel.visible,"it opens over the report, which stays")
	dialog.queue_free()
	await settle()
	set_practised({"ma12-mtbf-mttr/passed":"2026-12-01"})
	check(List.for_cause(model,"breakdown").id=="hp9-operator-early-fault-finding","a passed lesson makes way for the next")
	set_practised({"ma12-mtbf-mttr/passed":"2026-12-01","hp9-operator-early-fault-finding/passed":"2026-12-01"})
	check(List.for_cause(model,"breakdown").is_empty(),"nothing is offered when all are passed")
	check(List.for_cause(model,"wait").id=="le2-eight-wastes","a wait offers the wastes first")
	set_practised({"le2-eight-wastes/passed":"2026-12-01","le13-takt-line-balancing/passed":"2026-12-01"})
	check(List.for_cause(model,"wait").id=="le19-go-and-see","and then the walk to the waiting order")
	for station in stations: station.broken=false
	job.status="Backlog"
	job.stage=0
	model.s.supply.stock=[0,0,0]
	check(Insights.cause_kind(model)=="material" and List.for_cause(model,"material").id=="su1-reorder-eoq","missing material offers the reorder point: "+Insights.cause_kind(model))
	for other in model.s.jobs: other.due=99999
	check(Insights.cause_kind(model)=="" and Insights.cause(model)=="","no late order, no lesson")

func set_practised(days: Dictionary) -> void:
	Journal.store({"version":1,"notes":[],"practised":days})

func tap(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=down
		root.push_input(event)
	await settle()
