extends RefCounted
## #1560: before the choices of a Ghost experiment, the learner writes what they want to find out, what they will measure and what result
## would change their mind. The experiment then answers that question, and the log keeps what each test ruled out.
## `desk` is experiment_ui.gd's instance.

const L=preload("res://game/ui/localization.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Log=preload("res://game/sim/experiment_log.gd")
const ProjectPanel=preload("res://game/ui/project_panel.gd")

static func page(desk, title: String) -> void:
	desk.main.report_dialogs.clear_report_links()
	desk.main.session_panels.set_report_style("GHOST EVIDENCE")
	desk.main.session_panels.report_header.text=L.t(title)
	desk.main.report_scroll.set_deferred("scroll_vertical",0)

static func open(desk) -> void:
	desk.main.inspector_history.push(desk.main,desk.main.report_dialogs.show_report)
	show(desk)

static func show(desk) -> void:
	var main=desk.main
	var refusal: String=desk.trial_refusal()
	page(desk,"A TEST OF MY OWN")
	main.report_text.text="\n\n".join([L.t("What do you want to find out about your floor? Write it down before you see what can be changed."),
		L.t("The test runs your floor beside the Ghost, the same factory without your decisions. Both are copies, so it costs no order and no money."),L.t(refusal)]).strip_edges()
	var question: LineEdit=ProjectPanel.add_input(main.report_links,"OwnQuestion",L.t("My question"))
	question.text=desk.draft.get("question","")
	var measure: OptionButton=ProjectPanel.add_choice(main.report_links,"OwnMeasure",L.t("What I measure"),[])
	for key in Experiment.MEASURES:
		measure.add_item(L.t(Experiment.MEASURES[key]))
		measure.set_item_metadata(measure.item_count-1,key)
		if key==desk.draft.get("measure"): measure.select(measure.item_count-1)
	var expects: LineEdit=ProjectPanel.add_input(main.report_links,"OwnExpects",L.t("What I expect"))
	expects.text=desk.draft.get("expects","")
	var than: OptionButton=ProjectPanel.add_choice(main.report_links,"OwnThan",L.t("I change my mind if my floor minus the Ghost is…"),[])
	for side in [["less","less than this number"],["more","more than this number"]]:
		than.add_item(L.t(side[1]))
		than.set_item_metadata(than.item_count-1,side[0])
		if side[0]==desk.draft.get("than"): than.select(than.item_count-1)
	ProjectPanel.add_label(main.report_links,L.t("The number. It can be below zero."))
	var limit:=SpinBox.new()
	limit.name="OwnLimit"
	limit.min_value=-Experiment.LIMIT_MOST
	limit.max_value=Experiment.LIMIT_MOST
	limit.value=desk.draft.get("limit",0)
	limit.get_line_edit().accessibility_name=L.t("The number. It can be below zero.")
	main.report_links.add_child(limit)
	var typed=func() -> Dictionary: return {"question":question.text,"measure":measure.get_selected_metadata(),"expects":expects.text,"than":than.get_selected_metadata(),"limit":int(limit.value)}
	var go: Button=main.report_link(L.t("Go on: choose how to test it"),func():
		desk.draft=typed.call()
		var test: Dictionary=Experiment.own_test(desk.draft)
		if test.is_empty():
			main.refuse("Fill in your question, the measure, what you expect and what would change your mind.")
			return
		desk.own=test
		main.experiment_name.text=test.question.left(60)
		desk.open_experiment())
	var plain: Button=main.report_link(L.t("Go on without a question"),func():
		desk.draft=typed.call()
		if not desk.own.is_empty(): main.experiment_name.clear() # it was the question
		desk.own={}
		desk.open_experiment())
	for button in [go,plain]: button.disabled=not refusal.is_empty()
	main.report_link(L.f("My earlier tests (%d)",[Log.read().size()]),func():
		desk.draft=typed.call()
		main.inspector_history.push(main,func(): show(desk))
		show_log(desk))
	main.open_detail_report()

static func show_log(desk) -> void:
	page(desk,"MY EARLIER TESTS")
	var tests: Array=Log.read()
	tests.reverse()
	var told: Array=tests.map(func(row): return "\n".join([str(row.day)]+Experiment.own_answer(row,L.f,L.t,L.signed_money)))
	desk.main.report_text.text="\n\n".join([L.t("Newest first. Each result holds only for the floor, the minutes and the cases of that day.")]+told) if not told.is_empty() else L.t("You have not run a test of your own yet.")
	desk.main.report_link(L.t("Design a new test"),func(): show(desk))
	for index in tests.size():
		var row: Dictionary=tests[index]
		var remove: Button=desk.main.report_link(L.f("Delete: %s, %s",[row.day,row.test.question]),func(): pass)
		remove.name="DeleteTest%d" % index
		remove.pressed.connect(func():
			if not ProjectPanel.confirmed(remove): return
			var unsaved: String=Log.delete(row)
			show_log(desk)
			desk.main.set_status(L.t("Test deleted." if unsaved.is_empty() else unsaved)))
	desk.main.open_detail_report()
