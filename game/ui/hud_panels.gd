extends RefCounted

## HUD side panels: people and practice, crew development, inventory, business, cash and campaign
## progress, customer bids, alert badges, machine overview, station details, priorities and the
## station buffer / release rule / clearance / queue drawers.
## Split out of main.gd as a pure refactor: `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const Model = preload("res://game/sim/simulation.gd")
const ServiceAgreement = preload("res://game/sim/service_agreement.gd")
const UiTheme = preload("res://game/ui/ui_theme.gd")
const TEAL = UiTheme.TEAL_DARK
const People = preload("res://game/sim/people.gd")
const Wellbeing = preload("res://game/sim/crew_wellbeing.gd")
const CrewLook = preload("res://game/render/crew_look.gd")
const Practice = preload("res://game/sim/supervised_practice.gd")
const ConceptIndex=preload("res://game/ui/concept_index.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const L = preload("res://game/ui/localization.gd")
const Status = preload("res://game/ui/status_vocabulary.gd")
const OperationsUI = preload("res://game/ui/operations_ui.gd")
const CampaignProgressUI = preload("res://game/ui/campaign_progress_ui.gd")
## Attention badge (ACC-032): a separate "!N" chip inside the right edge of a toolbar button. The
## button's content margin reserves the badge's width, so an ellipsised title can never run under it,
## and the alert is a glyph, a count and an outlined shape, not colour alone.
const ATTENTION_STYLES=["normal","hover","pressed","hover_pressed","disabled","focus"]
const BADGE_INSET=5.0
const Dialogs=preload("res://game/ui/dialog_fit.gd")
const ScenarioRosterEditor=preload("res://game/planner/scenario_roster_editor.gd")
const ItemInventory=preload("res://game/sim/item_inventory.gd")
const ItemInventoryUI=preload("res://game/ui/item_inventory_ui.gd")
const DevelopmentChoice=preload("res://game/sim/development_choice.gd")
const OrderStatus=preload("res://game/sim/order_status.gd")
const Teaching=preload("res://game/sim/teaching.gd")
const Talk=preload("res://game/sim/difficult_conversation.gd")
const FloorTalk=preload("res://game/ui/floor_talk.gd")
const TalkPage=preload("res://game/ui/talk_page.gd")
const Leadership=preload("res://game/sim/leadership_cases.gd")

var main


func _init(host) -> void:
	main=host


func make_people_panel() -> void:
	main.people_panel=PanelContainer.new()
	main.people_panel.position=Vector2(390,250)
	main.people_panel.custom_minimum_size=Vector2(650,285)
	main.people_panel.add_theme_stylebox_override("panel",main.box_style(UiTheme.PANEL_DARK,TEAL))
	main.ui.add_child(main.people_panel)
	var content=VBoxContainer.new()
	main.people_panel.add_child(content)
	main.people_text=Label.new()
	main.people_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(main.people_text)
	main.people_roster=OptionButton.new()
	main.people_roster.item_selected.connect(func(index: int): update_practice_action(index))
	content.add_child(main.people_roster)
	main.practice_button=Button.new()
	main.practice_button.pressed.connect(func(): manage_practice(main.people_roster.selected))
	content.add_child(main.practice_button)
	var cross_train=Button.new()
	cross_train.name="CrossTrain"
	var cross_label=func():
		var skill: String=main.model.compare_development(main.people_roster.selected).get("process","")
		if skill.is_empty(): return L.t("Cross-train")
		return L.f("Teach %s: %s · %s, %s",[main.model.s.workers[main.people_roster.selected].name,L.t(skill),L.money(DevelopmentChoice.COURSE_FEE),L.duration(DevelopmentChoice.COURSE_MINUTES)])
	cross_train.text=cross_label.call()
	main.money_labels.append([cross_train,cross_label])
	cross_train.set_meta("label",cross_label)
	cross_train.pressed.connect(func():
		var index: int=main.people_roster.selected
		main.shell.confirm_discard(cross_train.text,func(): main.report_action(main.model.train.bind(index)); main.refresh(),
			L.f("The course costs %s now. %s does no other work for %s, and wages are paid as usual.",[L.money(DevelopmentChoice.COURSE_FEE),main.model.s.workers[index].name,L.duration(DevelopmentChoice.COURSE_MINUTES)])))
	content.add_child(cross_train)
	var compare_training=Button.new()
	compare_training.name="CompareTraining"
	compare_training.text=L.t("Compare training options")
	compare_training.tooltip_text=L.t("Paid training, supervised practice or deferring, each run on a copy of this shift.")
	compare_training.pressed.connect(func(): open_training_comparison(main.people_roster.selected))
	content.add_child(compare_training)
	var conversation=Button.new()
	conversation.name="CrewObservations"
	conversation.text="Ask about work on the floor"
	conversation.pressed.connect(func(): talk_to_worker(main.people_roster.selected))
	content.add_child(conversation)
	var weekly_roster=Button.new()
	weekly_roster.name="LiveWeeklyRoster"
	weekly_roster.text="Weekly roster"
	weekly_roster.pressed.connect(func(): ScenarioRosterEditor.open_live(main,weekly_roster,main.people_roster.selected))
	content.add_child(weekly_roster)
	var break_button=Button.new()
	break_button.name="PaidBreak"
	break_button.text="Schedule paid break · 12m"
	break_button.pressed.connect(func(): main.report_action(People.start_break.bind(main.model,main.people_roster.selected)); main.refresh())
	content.add_child(break_button)
	var hire_button=Button.new()
	hire_button.name="Recruit"
	var hire_label=func():
		if not main.model.s.has("business"): return L.t("Recruiting is available in a business campaign")
		if main.model.shift_ended(): return L.t("Recruiting opens when the next shift starts")
		return L.f("Compare candidates and hire · %s + %s/hr",[L.money(People.hire_cost(main.model)),L.money(roundi(60.0*main.model.worker_wage({"wage":People.NEW_HIRE_WAGE})))])
	hire_button.text=hire_label.call()
	main.money_labels.append([hire_button,hire_label])
	hire_button.pressed.connect(func(): main.people_surface.show_hiring())
	content.add_child(hire_button)
	var desk=Button.new()
	desk.name="PeopleDesk"
	desk.text="People desk"
	desk.focus_mode=Control.FOCUS_ALL
	desk.tooltip_text="Delegation, site cases, roster board, floor walks, crew advice, handling and the overnight handover."
	desk.pressed.connect(func(): main.people_surface.open_desk())
	content.add_child(desk)
	var close=Button.new()
	close.name="CrewBack"
	close.text="Back to floor"
	close.pressed.connect(func():
		if not main.inspector_history.back(main): main.people_panel.hide()
	)
	content.add_child(close)
	main.people_panel.hide()


func open_people(index: int=-1) -> void:
	main.localise_toolbar()
	main.running=false
	main.help_panel.hide()
	main.report_panel.hide()
	main.business_panel.hide()
	main.inventory_panel.hide()
	main.experiment_panel.hide()
	main.people_panel.show()
	main.refresh()
	if index>=0 and index<main.people_roster.item_count:
		main.people_roster.select(index)
		update_practice_action(index)
	var back: Button=main.people_panel.find_child("CrewBack",true,false)
	back.text=main.report_dialogs.back_caption()
	var desk: Button=main.people_panel.find_child("PeopleDesk",true,false)
	desk.text=L.t("People desk")
	desk.tooltip_text=L.t(main.GAME_MENU_TIPS[15])


func reopen_people_observations(index: int) -> Control:
	open_people(index)
	return main.people_panel.find_child("CrewObservations",true,false)


var team_summary: String=""

func refresh_people() -> void:
	if not main.people_panel.visible: return
	var previous: int=main.people_roster.selected
	main.people_roster.clear()
	for worker in main.model.s.workers:
		main.people_roster.add_item(L.dynamic("%s · %s · %s · %s%s" % [worker.name,CrewLook.department_name(worker),People.status(main.model,worker)," / ".join(worker.skills.map(func(k): return Model.TYPES[int(k)])),Wellbeing.badge(main.model,worker)]))
	main.people_roster.select(clampi(previous,0,main.model.s.workers.size()-1))
	var has_weekly_roster: bool=main.model.s.workers.any(func(worker): return worker.has("weekly_availability"))
	var payroll_basis: String=L.t("rostered hours, excluding unpaid breaks") if has_weekly_roster else L.t("all time is paid")
	team_summary=L.f("%s / hour at current staffing · %s\n\n",[L.money(int(People.hourly_wages(main.model))),payroll_basis])+L.dynamic("\n\n".join(People.observations(main.model)))
	update_practice_action(main.people_roster.selected)
	# #1220: People.hire_reviewed refuses outside a running business shift, so the button says so instead.
	var hire: Button=main.people_panel.find_child("Recruit",true,false)
	hire.disabled=not main.model.s.has("business") or main.model.shift_ended()


func update_practice_action(index: int) -> void:
	if index<0 or index>=main.model.s.workers.size(): return
	var worker: Dictionary=main.model.s.workers[index]
	if main.session_panels!=null:
		var health: Dictionary=worker.get("wellbeing",{})
		var facts=PackedStringArray([L.dynamic(People.status(main.model,worker))])
		var colleagues=PackedStringArray()
		for j in main.model.s.workers.size():
			if j!=index and not main.model.s.workers[j].has("departed") and Wellbeing.rapport(main.model,index,j)>0:
				colleagues.append(str(main.model.s.workers[j].name))
		if not colleagues.is_empty(): facts.append(L.t("Working rapport")+"   "+", ".join(colleagues))
		if not str(worker.get("note","")).is_empty(): facts.append(L.dynamic(worker.note))
		var blocked: String=practice_blocked(worker)
		if not blocked.is_empty(): facts.append(blocked)
		main.people_text.text=str(worker.name)+"\n"+"\n".join(facts)+"\n\n"+L.t("Team overview")+"\n"+team_summary
		var fatigue: int=int(health.get("fatigue",0))
		var energy=100-roundi(100.0*fatigue/Wellbeing.FATIGUE_MAX)
		var skills: Array=worker.skills.map(func(k): return L.t(Model.TYPES[int(k)]))
		var mood: int=int(health.get("morale",Wellbeing.MORALE_START))
		main.hud.sync_figures()
		main.session_panels.show_worker(worker,", ".join(skills) if not skills.is_empty() else L.t("No qualifications yet"),L.f("Energy %d%% · %s",[energy,L.t(Wellbeing.fatigue_label(fatigue))]),L.f("Mood %d / 100",mood),energy,mood)
		# The detail text folds away on a narrow panel, so the reason also sits on the sheet.
		if not blocked.is_empty(): main.session_panels.skills_line.text+="\n"+blocked
	main.practice_button.text=L.t("Sign off supervised practice…" if Practice.ready(worker) else "Start supervised practice")
	if Practice.is_active(worker): main.practice_button.text=Practice.summary(main.model,index)
	var available: bool=Practice.available(main.model,worker)
	if Practice.ready(worker) and not available:
		main.practice_button.text=L.t("Sign-off pending · learner unavailable")
	main.practice_button.disabled=main.model.shift_ended() or Practice.is_active(worker) or not available or main.model.workplace_stages().all(func(kind): return kind in worker.skills)
	var cross_train: Button=main.people_panel.find_child("CrossTrain",true,false)
	cross_train.text=cross_train.get_meta("label").call()
	cross_train.disabled=main.model.shift_ended() or Practice.ready(worker) or not available or main.model.workplace_stages().all(func(kind): return kind in worker.skills)
	if main.people_panel.visible and main.session_panels!=null: main.session_panels.focus_panel(main.people_panel,false)


## #69: why practice and cross-training cannot start; "" when they can, or when the button already says why.
func practice_blocked(worker: Dictionary) -> String:
	if worker.has("departed"): return L.t("Practice and cross-training: this person has left.")
	if main.model.shift_ended(): return L.t("Practice and cross-training: the shift has ended. Start the next shift first.")
	if main.model.workplace_stages().all(func(kind): return kind in worker.skills): return L.t("Practice and cross-training: this person already has every skill this floor uses.")
	if Practice.is_active(worker): return ""
	if not Practice.available(main.model,worker): return L.t("Practice and cross-training: not while this person is busy or away. Wait until they are free.")
	if Practice.ready(worker): return L.t("Cross-training: sign off the supervised practice first.")
	return ""


## Sweep (PX-045): before choosing, the three ways to close a skill gap side by side. Each branch runs on
## a copy of the live shift for TRAINING_COMPARE_MINUTES: the cost, the minutes the learner (and a
## mentor) are away from production, deliveries and on-time orders, and whether the skill is gained.
## hud_panels.gd:training_comparison
const TRAINING_COMPARE_MINUTES=60

func training_comparison(index: int) -> Array:
	var rows: Array=[]
	if index<0 or index>=main.model.s.workers.size(): return rows
	for option in ["train","practice","defer"]:
		var sample=main.model.copy_model()
		var completed: int=int(sample.s.completed)
		var on_time: int=sample.on_time()
		var message: String=""
		match option:
			"train": message=sample.train(index)
			"practice": message=sample.mentor_worker(index)
			"defer": message="No training this shift."
		var learner: Dictionary=sample.s.workers[index]
		var started: bool=option=="defer" or int(learner.training)>0 or Practice.is_active(learner)
		for minute in TRAINING_COMPARE_MINUTES:
			if sample.shift_ended(): break
			sample.tick()
		rows.append({"option":option,"message":message,"started":started,"completed":int(sample.s.completed)-completed,"on_time":sample.on_time()-on_time})
	return rows

func open_training_comparison(index: int) -> void:
	if index<0 or index>=main.model.s.workers.size(): return
	var worker: Dictionary=main.model.s.workers[index]
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("TRAINING OPTIONS")
	var names: Dictionary={"train":L.f("Paid training (%s, 30m)",L.money(300)),"practice":L.t("Supervised practice with a mentor"),"defer":L.t("Defer to a later shift")}
	var lines: Array=[L.f("TRAINING OPTIONS · %s · the next %s on a copy of this shift",[worker.name,L.duration(TRAINING_COMPARE_MINUTES)])]
	var forecast: Dictionary=main.model.compare_development(index)
	lines.append(L.t("Planning estimates (qualification requires any stated sign-off):"))
	for line in DevelopmentChoice.lines(forecast): lines.append(L.dynamic(line))
	# T-005: the table, these lines and the choice itself take every cost from the same calculation; the trial adds only deliveries.
	if forecast.has("options"):
		var options=training_comparison(index)
		main.session_panels.training_card(worker,forecast.options,options)
		for row in options:
			lines.append("")
			lines.append(names[row.option])
			if not row.started: lines.append("  "+L.t("Preview only")+"   /   "+L.dynamic(row.message))
			lines.append("  "+L.f("%d delivered · %d on time",[int(row.completed),int(row.on_time)]))
	main.report_dialogs.report_link(L.t("Back to crew"),func():
		main.report_panel.hide()
		open_people(index))
	main.report_text.text="\n".join(lines)
	main.report_dialogs.open_detail_report()

func manage_practice(index: int) -> void:
	if index<0 or index>=main.model.s.workers.size(): return
	if not Practice.ready(main.model.s.workers[index]):
		main.set_status(main.model.mentor_worker(index))
		main.refresh()
		return
	var candidates: Array[int]=Practice.eligible_signers(main.model,index)
	if candidates.is_empty():
		main.set_status("Wait until a qualified reviewer is available.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Sign off supervised practice"
	dialog.ok_button_text="Sign off"
	var opener=main.get_viewport().gui_get_focus_owner()
	var close=func():
		dialog.hide()
		dialog.queue_free()
		if is_instance_valid(opener) and opener.is_visible_in_tree(): opener.call_deferred("grab_focus")
	var picker=OptionButton.new()
	for reviewer in candidates: picker.add_item(main.model.s.workers[reviewer].name,reviewer)
	dialog.add_child(picker)
	var dialog_theme=Theme.new()
	dialog_theme.default_font_size=main.people_roster.get_theme_font_size("font_size")
	dialog.theme=dialog_theme
	picker.get_popup().theme=dialog_theme
	dialog.confirmed.connect(func():
		main.set_status(main.model.sign_off_worker(index,picker.get_selected_id()))
		close.call()
		main.refresh()
	)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	main.add_child(dialog)
	dialog.popup_centered(Vector2i(400,130))


## Use the saved booking record. A missed window says nothing about who caused it.
static func practice_voice(model, index: int) -> String:
	var worker: Dictionary=model.s.workers[index]
	var history: Array=worker.get("sign_off_history",[])
	var window: Dictionary=worker.get("sign_off_window",{})
	var lines: Array[String]=[]
	if not history.is_empty():
		var last: Dictionary=history.back()
		var process:=L.t(model.TYPES[int(last.kind)])
		if last.result=="missed":
			lines.append(L.f("We missed my %s review with %s.",[process,last.assessor]))
			if history.size()>1 and history[-2].result=="missed" and int(history[-2].kind)==int(last.kind):
				lines.append(L.t("That's twice now. Can we protect the time?"))
		elif last.in_window:
			lines.append(L.f("%s signed me off on %s when we agreed.",[last.assessor,process]))
		else:
			lines.append(L.f("%s signed me off on %s outside the original booking.",[last.assessor,process]))
	if not window.is_empty():
		lines.append(L.f("I'm booked with %s for %s at minute %d.",[model.s.workers[int(window.assessor)].name,L.t(model.TYPES[int(window.kind)]),int(window.start)]))
	elif Practice.ready(worker):
		lines.append(L.f("I've finished practising %s. Who can check my work?",L.t(model.TYPES[int(worker.practice.kind)])))
	elif Practice.is_active(worker):
		lines.append(L.dynamic(Practice.summary(model,index)))
		if worker.has("practice"):
			var mentor:=int(worker.practice.mentor)
			if Wellbeing.rapport(model,index,mentor)>=Wellbeing.RAPPORT_FAMILIAR:
				lines.append(L.f("I've handed work over with %s before. We know each other's routine.",model.s.workers[mentor].name))
	elif not history.is_empty() and history.back().result=="missed" and int(history.back().kind) in worker.skills:
		lines.append(L.t("I've since qualified for that work."))
	return " ".join(lines)


func talk_to_worker(index: int) -> void:
	if index<0 or index>=main.model.s.workers.size(): return
	if main.people_panel.visible: main.inspector_history.push(main,func(): return reopen_people_observations(index))
	main.running=false
	main.people_panel.hide()
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("CREW CLIPBOARD")
	var worker: Dictionary=main.model.s.workers[index]
	var voice:=practice_voice(main.model,index)
	main.session_panels.conversation_card(worker,voice)
	var evidence: Array=People.evidence_orders(main.model,worker)
	main.report_text.text="%s · %s\n\n%s\n\n%s" % [worker.name,L.dynamic(People.status(main.model,worker)),L.t(worker.note),
		L.t("Open an affected order to review the evidence." if not evidence.is_empty() else "No open shortages, queues or rework to flag in my area.")]
	var from_worker=func(): talk_to_worker(index)
	if not voice.is_empty():
		main.report_text.text+="\n\n"+voice
		if worker.has("practice") and not main.model.shift_ended():
			main.report_dialogs.report_navigation_link(L.t("Review sign-off times"),from_worker,func(): main.people_surface.show_roster())
	main.report_text.text+="\n\n"+L.dynamic(People.development_summary(main.model,worker))+"\n\n"+L.dynamic(CrewLook.summary(worker))
	var wellbeing: String=Wellbeing.summary(main.model,worker)
	if not wellbeing.is_empty(): main.report_text.text+="\n\n"+L.dynamic(wellbeing)
	for note in Wellbeing.TiredSigns.notes(worker): main.report_text.text+="\n\n"+L.dynamic(note)
	var only: String=main.Farewell.only_line(main.model,worker)
	if not only.is_empty(): main.report_text.text+="\n\n"+only
	var notice: Dictionary=worker.get("wellbeing",{}).get("notice",{})
	var request: Dictionary=worker.get("wellbeing",{}).get("request",{})
	if not request.is_empty() and request.status=="pending" and not main.model.shift_ended():
		main.report_dialogs.report_link(L.f("Approve time away (%dm–%dm, unpaid)",[int(request.start),int(request.end)]),func(): answer_request(index,true))
		main.report_dialogs.report_link(L.t("Decline the request"),func(): answer_request(index,false))
	if not notice.is_empty() and not notice.has("commitment") and not main.model.shift_ended():
		main.report_dialogs.report_link(L.t("Agree a lighter load (rest now, finish below 50% fatigue)"),func(): retention_commitment(index,"rest"))
		main.report_dialogs.report_link(L.t("Commit to their ambition this shift"),func(): retention_commitment(index,"ambition"))
	if not main.model.shift_ended():
		var health: Dictionary=worker.get("wellbeing",{})
		if health.is_empty() and Wellbeing.enabled(main.model): health=Wellbeing.default_record(worker.name,index)
		var aim: String=health.get("ambition","")
		if aim.begins_with("process:"):
			var kind=int(aim.get_slice(":",1))
			if kind>=0 and kind<Model.TYPES.size():
				main.report_dialogs.report_navigation_link(L.t("Work queue")+"   /   "+L.t(Model.TYPES[kind]),from_worker,func(): inspect_queue(kind))
		elif aim=="broaden":
			main.report_dialogs.report_navigation_link(L.t("Compare training options"),from_worker,func(): open_training_comparison(index))
		elif aim=="mentor" or aim=="priorities":
			main.report_dialogs.report_navigation_link(L.t("Roster board"),from_worker,func(): main.people_surface.show_roster())
		main.report_dialogs.report_navigation_link("Say thank you",from_worker,func(): preload("res://game/ui/recognition_ui.gd").open(main,index))
		main.report_dialogs.report_link(L.t("Teach a job (four steps)"),func(): open_teaching(index))
		main.report_dialogs.report_navigation_link(L.t("Have a difficult conversation"),from_worker,func(): start_conversation(index))
		for case_id in Leadership.short_cases().get("cases",{}):
			var id: String=case_id
			main.report_dialogs.report_link(L.t("Rehearse (13 min): ")+L.t(Leadership.short_cases().cases[id].title),func(): rehearse_case(index,id))
	preload("res://game/ui/spoke_up_ui.gd").offer(main,from_worker,index)
	var goals: Array=worker.get("development_goals",[])
	var active: Dictionary=goals.back() if not goals.is_empty() else {}
	if active.is_empty() or active.has("reviewed_at"):
		if not main.model.shift_ended():
			main.report_dialogs.report_link(L.t("Set a development goal"),func(): open_crew_development(index,false))
	elif active.evidence.size()==People.DEVELOPMENT_TARGET:
		main.report_dialogs.report_link(L.t("Record development follow-up"),func(): open_crew_development(index,true))
	if not active.is_empty():
		for record in active.evidence:
			var order_id: int=record.order
			main.report_dialogs.report_navigation_link(L.f("Evidence · Order %02d · %dm",[order_id+1,record.minute]),from_worker,func(): main.report_dialogs.inspect_order(order_id))
	if not main.model.within_worker_calendar(worker) and worker.station>=0:
		var station: int=worker.station
		main.report_dialogs.report_navigation_link("Inspect interrupted assignment",from_worker,func(): focus_station(station))
	for job in evidence:
		var order: int=job.id
		main.report_dialogs.report_navigation_link("#%02d %s · %s" % [order+1,L.job(job.name),L.t("Rework" if job.get("reworked",false) else job.status)],from_worker,func(): main.report_dialogs.inspect_order(order))
	main.session_panels.open_report()
	main.refresh()


func answer_request(index: int, approve: bool) -> void:
	var message: String=Wellbeing.respond_request(main.model,index,approve)
	talk_to_worker(index)
	main.report_text.text=L.dynamic(message)+"\n\n"+main.report_text.text


func retention_commitment(index: int, commitment: String) -> void:
	var message: String=Wellbeing.retention_talk(main.model,index,commitment)
	talk_to_worker(index)
	main.report_text.text=L.dynamic(message)+"\n\n"+main.report_text.text


func open_crew_development(index: int, review: bool) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title=L.t("Development follow-up" if review else "Development goal")
	dialog.ok_button_text=L.t("Record follow-up" if review else "Set goal")
	dialog.cancel_button_text=L.t("Cancel")
	dialog.dialog_hide_on_ok=false
	main.add_child(dialog)
	var opener=main.get_viewport().gui_get_focus_owner()
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var choice=OptionButton.new()
	var note=LineEdit.new()
	var hint=Label.new()
	hint.custom_minimum_size.x=340
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if review:
		note.max_length=160
		note.placeholder_text=L.t("What should we practise or improve next?")
		note.accessibility_name=L.t("Development follow-up note")
	else:
		for kind in main.model.s.workers[index].skills:
			choice.add_item(L.f("Complete %d %s operations",[People.DEVELOPMENT_TARGET,L.t(Model.TYPES[kind])]),kind)
	body.add_child(note)
	body.add_child(choice)
	note.visible=review
	choice.visible=not review
	body.add_child(hint)
	var close=func():
		dialog.hide()
		dialog.queue_free()
	var cancel=func():
		close.call()
		if is_instance_valid(opener) and opener.is_visible_in_tree():
			opener.call_deferred("grab_focus")
	dialog.canceled.connect(cancel)
	dialog.close_requested.connect(cancel)
	var current_model=main.model
	dialog.confirmed.connect(func():
		if current_model!=main.model:
			cancel.call()
			return
		var worker: Dictionary=main.model.s.workers[index]
		var previous_count: int=worker.get("development_goals",[]).size()
		var message: String=People.review_development_goal(main.model,index,note.text) if review else People.start_development_goal(main.model,index,choice.get_selected_id())
		var goals: Array=worker.get("development_goals",[])
		var saved: bool=(not goals.is_empty() and goals.back().has("reviewed_at")) if review else goals.size()>previous_count
		if not saved:
			hint.text=L.dynamic(message)
			return
		close.call()
		talk_to_worker(index)
		main.set_status(L.dynamic(message))
	)
	dialog.popup_centered(Vector2i(375,140))
	if review: note.grab_focus()
	else: choice.grab_focus()


func open_inventory() -> void:
	main.localise_toolbar()
	if not main.model.s.has("supply"):
		main.refuse("Purchasing is available in new business campaigns.")
		return
	main.running=false
	main.business_panel.hide()
	main.report_panel.hide()
	stock_order=[]
	refresh_inventory()
	var back: Button=main.inventory_panel.find_child("InventoryBack",true,false)
	back.text=main.report_dialogs.back_caption() if main.inspector_history.has_entries(main) else "Back to business"
	main.inventory_panel.show()


## G-100: the controls keep the places they had when the page opened, so a second press lands on the same button.
var stock_order: Array=[]

func refresh_inventory() -> void:
	var supply: Dictionary=main.model.s.supply
	ItemInventoryUI.refresh_controls(main.model,main.warehouse_inventory_button.get_parent())
	main.warehouse_inventory_button.visible=supply.has("warehouse")
	var lines: Array[String]=[L.t("MATERIALS AND PURCHASING")]
	var lead: String=""
	# In the evening the page opens with what the next shift lacks, and the orange button is the one that covers it.
	var short: Dictionary=Insights.shortages(main.model)
	if not short.is_empty():
		# The total comes first, on a line of its own; the reasons stand under the buttons, so buying one thing moves nothing.
		lead=L.t("The next shift has what it needs. Go back and continue.") if short.lines.is_empty() else L.t("BEFORE THE NEXT SHIFT")+(" · "+L.f("%s covers it",L.money(int(short.cost))) if int(short.cost)>0 else "")
		lines=short.lines.duplicate()
		if short.ready!="": lines.append(short.ready)
	main.inventory_panel.find_child("InventoryBack",true,false).theme_type_variation="AccentButton" if short.get("lines",[""]).is_empty() else ""
	var need: Array=[0,0,0]
	for job in main.model.s.jobs:
		if job.status!="Backlog" or Model.ItemInventory.enabled(main.model.s,job): continue
		var bill: Array=main.model.order_bill(job)
		for kind in need.size(): need[kind]+=int(bill[kind])
	for kind in Model.MATERIALS.size():
		var orders: Array=supply.incoming.filter(func(delivery): return delivery.kind==kind)
		var inbound: int=0
		for delivery in orders: inbound+=delivery.units
		var eta: String=""
		if not orders.is_empty():
			var from: String=L.t(str(orders[0].get("supplier","Standard")))
			var opening: int=main.model.minutes_after_opening(int(orders[0].arrival))
			if opening<0: eta=L.f(" · %s in %s",[from,L.duration(int(orders[0].arrival-main.model.s.minute))])
			elif opening==0: eta=L.f(" · %s, here when the next shift opens",[from])
			else: eta=L.f(" · %s, %s into the next shift",[from,L.duration(opening)])
		if supply.has("receiving") and not orders.is_empty() and orders[0].arrival<=main.model.s.minute: eta=L.t(" · waiting for dock")
		var usable: int=main.model.usable_stock(kind)
		var unavailable: String=""
		if usable<supply.stock[kind]:
			unavailable=L.f(" · %d not issuable",supply.stock[kind]-usable) if supply.has("warehouse") else L.f(" · %d held",supply.stock[kind]-usable)
		var missing: int=maxi(0,need[kind]-usable-inbound) if short.is_empty() else 0
		main.material_buttons[kind].theme_type_variation="AccentButton" if kind in short.get("kinds",[]) or missing>0 else ""
		var line: String=L.f("%s   %d available%s   •   %d incoming%s",[L.t(Model.MATERIALS[kind]),usable,unavailable,inbound,eta])
		if short.is_empty(): line+="   •   "+(L.f("orders need %d: %d short",[need[kind],missing]) if missing>0 else L.f("orders need %d",need[kind]))
		lines.append(line)
		main.material_buttons[kind].text=L.f("Order %d %s  ·  %s",[Model.SUPPLY_LOT,L.t(Model.MATERIALS[kind]),L.money(int(main.model.material_quote(kind,order_supplier(kind))))])
		if supply.get("chosen",{}).has(str(kind)): main.material_buttons[kind].text+="  ·  "+L.t(Model.SUPPLIERS[order_supplier(kind)].name)
	lines.append(L.f("%s spent on purchase orders",L.money(int(supply.spend))))
	var spare_eta: int=maxi(0,supply.get("spare_due",0)-main.model.s.minute)
	lines.append(L.f("Spare parts: %d on hand%s",[supply.get("spares",0),(L.t(" · one more when the next shift opens") if main.model.minutes_after_opening(int(supply.spare_due))==0 else L.f(" · arriving in %s",L.duration(int(spare_eta)))) if spare_eta>0 else ""]))
	var spare_button: Button=main.warehouse_inventory_button.get_parent().get_node_or_null("SparePartButton")
	if spare_button!=null:
		spare_button.disabled=not main.model.spare_wanted()
		# During a shift, a machine that is down and has no part on the way is the one thing to buy for.
		var stopped: bool=short.is_empty() and not spare_button.disabled and int(supply.get("spares",0))==0 and main.model.s.stations.any(func(station): return station.get("broken",false) and int(station.get("service_left",0))==0)
		spare_button.theme_type_variation="AccentButton" if stopped or (short.get("kinds",[0]).is_empty() and not short.lines.is_empty()) else ""
		spare_button.text=L.t("Spare part on order") if spare_button.disabled else L.f("Order spare part · %s · %s",[L.money(Model.SPARE_COST),L.duration(Model.SUPPLY_LEAD)])
	main.inventory_text.text="\n".join(lines) if lead.is_empty() else lead
	main.inventory_stock.text="" if lead.is_empty() else "\n".join(lines)
	main.inventory_stock.visible=not lead.is_empty()
	# #62: the orange button stands right under its reason, so a small window shows both without scrolling.
	if stock_order.is_empty():
		var usual: Array=[main.supplier_picker]+main.material_buttons+[spare_button]
		var orange: Array=usual.filter(func(control): return control.theme_type_variation=="AccentButton")
		stock_order=orange+[main.inventory_stock]+usual.filter(func(control): return not control in orange)
	var order: Array=stock_order
	for index in order.size(): main.inventory_text.get_parent().move_child(order[index],main.inventory_text.get_index()+1+index)


func open_business() -> void:
	main.localise_toolbar()
	main.product_panel.hide()
	main.running=false
	main.report_panel.hide()
	main.help_panel.hide()
	main.business_panel.show()
	main.refresh()


func open_cash_outlook() -> void:
	if not main.model.s.has("finance"): return
	var back_to_business=func():
		open_business()
		return main.cash_outlook_button
	main.inspector_history.push(main,back_to_business,main.cash_outlook_button)
	OperationsUI.cash_report(main)


func open_campaign_progress() -> void:
	if not CampaignProgressUI.available(main.model): return
	var back_to_business=func():
		open_business()
		return main.campaign_progress_button
	main.inspector_history.push(main,back_to_business,main.campaign_progress_button)
	CampaignProgressUI.show_board(main)


func open_customer_bids() -> void:
	if not main.model.campaign_bids_available():
		main.refuse("Customer bids are available in campaign businesses.")
		return
	if main.model.s.business.has("booked_bid"):
		main.set_status("%s is already booked for next shift." % main.model.s.business.booked_bid.name)
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Customer bids"
	dialog.ok_button_text="Book commitment"
	dialog.cancel_button_text="Do not bid"
	main.add_child(dialog)
	var content=VBoxContainer.new()
	dialog.add_child(content)
	var picker=OptionButton.new()
	var order: Array=Model.Hoshin.offer_order(main.model)
	var ambition: String=Model.Hoshin.ambition(main.model)
	for index in order:
		picker.add_item(Model.BID_CUSTOMERS[index].name+(L.t(" · fits your ambition") if ambition!="" and Model.Hoshin.offer_fits(ambition,Model.BID_CUSTOMERS[index]) else ""))
	content.add_child(picker)
	var flexible=CheckButton.new()
	flexible.text="Quote 25m more lead time for a 5% discount"
	content.add_child(flexible)
	var details=Label.new()
	details.custom_minimum_size=Vector2(565,90)
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(details)
	var update=func(index: int):
		details.text=L.dynamic(main.model.bid_summary(order[index],flexible.button_pressed))
	var agree=Button.new()
	agree.text="Negotiate service agreement"
	agree.pressed.connect(func(): dialog.queue_free(); open_agreement(order[picker.selected]))
	content.add_child(agree)
	picker.item_selected.connect(update)
	flexible.toggled.connect(func(_enabled): update.call(picker.selected))
	update.call(0)
	dialog.confirmed.connect(func(): main.set_status(main.model.book_bid(order[picker.selected],flexible.button_pressed)); dialog.queue_free(); main.refresh())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()


func open_agreement(index: int) -> void:
	var offer: Dictionary=Model.BID_CUSTOMERS[index]
	var dialog=ConfirmationDialog.new()
	dialog.title=L.f("Service agreement with %s",offer.name)
	dialog.ok_button_text="Propose"
	main.add_child(dialog)
	var content=VBoxContainer.new()
	# Wide enough for the whole title and its close button.
	content.custom_minimum_size.x=dialog.get_theme_font("title_font").get_string_size(dialog.title,HORIZONTAL_ALIGNMENT_LEFT,-1,dialog.get_theme_font_size("title_font_size")).x+80
	dialog.add_child(content)
	var boxes: Array=[]
	for field in [["Lead time (minutes into the shift)",ServiceAgreement.LEAD,offer.due],["Payment term (minutes after delivery)",ServiceAgreement.TERM,offer.term],["Price change (%)",ServiceAgreement.PRICE,0]]:
		var label=Label.new()
		label.text=field[0]
		content.add_child(label)
		var box=SpinBox.new()
		box.min_value=field[1][0]
		box.max_value=field[1][1]
		box.value=field[2]
		box.accessibility_name=L.t(field[0])
		content.add_child(box)
		boxes.append(box)
	dialog.confirmed.connect(func():
		for box in boxes: box.apply()
		main.set_status(ServiceAgreement.propose(main.model,index,int(boxes[0].value),int(boxes[1].value),int(boxes[2].value)))
		dialog.queue_free()
		main.refresh())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()


func choose_contract() -> void:
	if not main.model.s.has("business"): return
	main.model.cycle_contract()
	main.refresh()


func choose_lead() -> void:
	if not main.model.s.has("business"): return
	main.model.cycle_business_lead()
	main.refresh()


func choose_purchasing_backup() -> void:
	if not main.model.s.has("business") or main.model.s.business.lead<0:
		main.refuse("Appoint a dispatch lead first.")
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="Purchasing backup"
	dialog.ok_button_text="Assign backup"
	var picker=OptionButton.new()
	picker.add_item("None",0)
	for index in main.model.s.workers.size():
		if index==main.model.s.business.lead or main.model.s.workers[index].has("departed"): continue
		picker.add_item(main.model.s.workers[index].name,index+1)
	var selected: int=picker.get_item_index(main.model.s.business.get("purchasing_backup",-1)+1)
	picker.select(maxi(0,selected))
	dialog.add_child(picker)
	dialog.confirmed.connect(func():
		main.set_status(main.model.set_purchasing_backup(picker.get_selected_id()-1))
		main.refresh()
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(420,110))


func toggle_selected_stop_work() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size():
		main.refuse("Select a machine on the floor first.")
		return
	var held: bool=main.model.s.stations[main.selected_station].get("stop_work",false)
	main.set_status(main.model.set_station_stop_work(main.selected_station,not held))
	main.refresh()


func alert_badge(button: Button) -> Label:
	return button.get_node_or_null("AlertBadge")


func set_alert_badge(button: Button, count: int) -> void:
	var badge: Label=alert_badge(button)
	if badge==null:
		badge=Label.new()
		badge.name="AlertBadge"
		badge.mouse_filter=Control.MOUSE_FILTER_IGNORE
		badge.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
		badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		var style=StyleBoxFlat.new()
		style.bg_color=UiTheme.TANGERINE
		style.border_color=UiTheme.INK
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		style.content_margin_left=6
		style.content_margin_right=6
		style.content_margin_top=0
		style.content_margin_bottom=0
		badge.add_theme_stylebox_override("normal",style)
		badge.add_theme_color_override("font_color",UiTheme.INK)
		badge.add_theme_font_override("font",UiTheme.strong_font())
		button.add_child(badge)
		button.resized.connect(place_alert_badge.bind(button))
	badge.text="!%d" % count
	badge.visible=count>0
	place_alert_badge(button)


func place_alert_badge(button: Button) -> void:
	# Reserving room for the badge can resize the button, which calls this again; one pass is enough.
	if button.has_meta("placing_badge"): return
	button.set_meta("placing_badge",true)
	fit_alert_badge(button)
	button.remove_meta("placing_badge")


func fit_alert_badge(button: Button) -> void:
	var badge: Label=alert_badge(button)
	if badge==null: return
	# Removing an override that is not there still changes the theme, which resizes a container's button and recurses.
	for state in ATTENTION_STYLES:
		if button.has_theme_stylebox_override(state): button.remove_theme_stylebox_override(state)
	if not badge.visible: return
	badge.add_theme_font_size_override("font_size",maxi(10,button.get_theme_font_size("font_size")-2))
	badge.reset_size()
	var needed: Vector2=badge.get_combined_minimum_size()
	badge.size=needed
	if button.has_meta("corner_badge") or button.has_meta("tool") or button.get_parent() is Container:
		# #68: on a strip or rail button, or one a container sizes, the badge sits on the top-right corner and
		# reserves no margin, because a container would resize the button and place the badge again forever.
		# Inside the corner, so a strip button at the screen edge never clips its badge. A rail button's icon fills
		# that corner, so there the badge hangs over the edge towards the floor (G-028).
		badge.position=Vector2(button.size.x-(8.0 if button.has_meta("tool") else needed.x+3.0),3.0)
		return
	badge.position=Vector2(button.size.x-needed.x-BADGE_INSET,(button.size.y-needed.y)*0.5)
	for state in ATTENTION_STYLES:
		var face: StyleBox=button.get_theme_stylebox(state)
		if face==null: continue
		var reserved: StyleBox=face.duplicate()
		reserved.content_margin_right=maxf(face.get_margin(SIDE_RIGHT),needed.x+BADGE_INSET*2)
		button.add_theme_stylebox_override(state,reserved)


func place_alert_badges() -> void:
	for button in [main.orders_toggle,main.station_toggle,main.crew_toggle,main.shipping_button,main.safety_button,main.optional_toolbar[0],main.hud.rail_button("Machines") if main.hud!=null else null]:
		if button!=null: place_alert_badge(button)


func first_crew_issue() -> int:
	for index in main.model.s.workers.size():
		if main.model.worker_incident_active(main.model.s.workers[index]): return index
	return -1


func order_issue(job: Dictionary) -> String:
	if job.status in ["Delivered","Scheduled","Component ready","Consumed"]: return ""
	if job.due<main.model.s.minute: return "Overdue"
	if job.get("reworked",false): return "Rework"
	if job.status=="Blocked output": return "Output blocked"
	if not main.model.held_material_lots(job).is_empty(): return "Material held"
	if job.status=="Backlog" and not main.model.ClaimWalk.hides(main.model,job) and not main.model.material_ready(job): return "Materials"
	return ""


func machine_issue(index: int) -> String:
	var station: Dictionary=main.model.s.stations[index]
	if not main.model.active_safety_hold(station).is_empty(): return "Safety stop"
	if station.get("broken",false) and station.get("service_left",0)==0: return "Repair needed"
	if station.has("blocked_job"): return "Output blocked"
	if station.get("stop_work",false): return "Stopped by lead"
	# The machine first: a person who stands at a dead machine is not a staffing problem.
	if main.model.station_outage_active(station): return "Offline"
	if main.model.station_activity(index)=="Interrupted": return "Assignment interrupted"
	return ""


func shipping_needs_attention(job: Dictionary) -> bool:
	if not OrderStatus.is_outbound(job): return false
	if job.due<main.model.s.minute: return true
	if job.status=="In transit": return false
	if not main.model.held_material_lots(job).is_empty(): return true
	var ready: int=job.get("packing_ready_at",-1)
	return ready>=0 and ready<=main.model.s.minute and Model.Shipping.staging_used(main.model)+job.package.slots>main.model.s.shipping.staging_slots


func open_machine_overview() -> void:
	if main.active_drawer=="machine" and not main.report_panel.visible:
		main.open_floor_drawer("machine")
		return
	main.open_floor_report(show_machine_overview)


func show_machine_overview() -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("MACHINE BOARD")
	var machines: Array=range(main.model.s.stations.size())
	machines.sort_custom(func(a,b):
		var a_issue: bool=not machine_issue(a).is_empty()
		var b_issue: bool=not machine_issue(b).is_empty()
		return a_issue if a_issue!=b_issue else a<b
	)
	main.report_text.text=L.t("Select a machine to see its current work and available actions.") if not machines.is_empty() else "No machines installed. Enter Build to place one."
	for index in machines:
		var issue: String=machine_issue(index)
		var title: String=L.dynamic(main.model.station_name(main.model.s.stations[index]))+Status.twin_number(main.model,index)
		# PX-084: glyph, word and severity per row, so the board reads without colour.
		main.report_dialogs.report_navigation_link(Status.machine_line(title,main.model.station_activity(index),issue,index==main.selected_station),show_machine_overview,func(): focus_station(index))
	# PX-085: a motion-free list of every batch with its position, work state and urgency.
	var rows: Array[Dictionary]=Status.motion_rows(main.model)
	if not rows.is_empty():
		main.report_text.text+="\n\n"+L.t("BATCHES · position, work state and urgency")+"\n"+"\n".join(rows.map(func(row): return row.text))
	var vehicles: Array[Dictionary]=Status.vehicle_rows(main.model)
	if not vehicles.is_empty():
		main.report_text.text+="\n\n"+L.t("VEHICLES · position, task and driver")+"\n"+"\n".join(vehicles.map(func(row): return row.text))
	main.report_dialogs.open_detail_report()


func focus_station(index: int) -> void:
	if index<0 or index>=main.model.s.stations.size(): return
	main.selected_station=index
	main.floor_camera.centre_floor(main.model.cell_vec(main.model.s.stations[index].cell),Vector2(680,465))
	main.report_panel.hide()
	main.set_floor_drawer("machine",false)
	main.refresh()
	var actions=[main.station_safety_button,main.handover_button,main.station_service_button,main.station_order_button,main.station_queue_button]
	if main.hud!=null: for walk in main.hud.hunts: actions=[walk.buttons.values()[0],walk.back_button]+actions # #533: a walk's card has only its own buttons
	for action in actions:
		if main.inspector_history.focusable(action):
			action.grab_focus.call_deferred()
			break
	if main.inspector_history.has_entries(main): main.set_status("Escape returns to the previous view.")


func selected_batch() -> int:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size(): return -1
	var station: Dictionary=main.model.s.stations[main.selected_station]
	if station.has("blocked_job"): return station.blocked_job
	return main.model.s.workers[station.busy].job if station.busy>=0 else -1


func open_selected_queue() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size(): return
	main.inspector_history.push(main,Callable(),main.station_queue_button)
	inspect_queue(main.model.s.stations[main.selected_station].kind)


func open_selected_batch() -> void:
	var id=selected_batch()
	if id<0: return
	main.inspector_history.push(main,Callable(),main.station_order_button)
	main.report_dialogs.inspect_order(id)


func open_selected_safety() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size(): return
	main.inspector_history.push(main,Callable(),main.station_safety_button)
	main.report_dialogs.show_safety_incidents(main.selected_station)


func open_station_maintenance() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size() or not main.model.s.has("supply"): return
	main.inspector_history.push(main,Callable(),main.station_service_button)
	OperationsUI.maintenance_report(main,main.selected_station)


func refresh_station_details() -> void:
	var has_station: bool=main.selected_station>=0 and main.selected_station<main.model.s.stations.size()
	var in_drawer: bool=main.active_drawer=="machine"
	# #75: Godot translates button text itself, which would keep "$".
	var relocate: String=main.station_relocate_button.get_meta("source_text")
	main.station_relocate_button.text=L.t(relocate)
	main.station_relocate_button.tooltip_text=main.tool_tip(relocate)
	for action in [main.station_queue_button,main.station_service_button,main.station_buffer_button,main.station_relocate_button,main.station_dismantle_button]:
		action.disabled=not has_station
	main.station_order_button.disabled=selected_batch()<0
	main.station_investigate_button.disabled=not has_station
	main.station_investigate_button.text=L.t("Investigate stoppage…") if has_station and not machine_issue(main.selected_station).is_empty() else L.t("Investigate machine…")
	main.upgrade_button.disabled=true
	main.station_safety_button.visible=false
	main.handover_button.visible=false
	if has_station:
		var st=main.model.s.stations[main.selected_station]
		var issue: String=machine_issue(main.selected_station)
		var activity: String=main.model.station_activity(main.selected_station)
		var safety_hold: Dictionary=main.model.active_safety_hold(st)
		if st.has("max_workpiece"): main.inspector.tooltip_text=L.f("Workpiece limit · %d kg · %d cm",[st.max_workpiece.kg,st.max_workpiece.cm])
		else: main.inspector.tooltip_text=""
		main.station_safety_button.visible=in_drawer and not safety_hold.is_empty()
		main.handover_button.visible=in_drawer and safety_hold.is_empty() and not main.model.cover_for(main.selected_station).has("refusal")
		main.station_service_button.disabled=not main.model.s.has("supply")
		var service_start: int=st.get("planned_service",-1)
		main.station_service_button.text=L.f("Maintenance · %dm",[service_start]) if service_start>=0 else ("Repair…" if st.get("broken",false) else "Maintenance…")
		main.station_service_button.tooltip_text="Service and repair this machine or schedule a preventive service."
		if service_start>=0 and service_start<=main.model.s.minute: main.station_service_button.text=L.t("Maintenance · waiting")
		main.upgrade_button.text=main.model.equipment_upgrade_quote(main.selected_station)
		var commissioning_left: int=st.get("fixture_ready",0)-main.model.s.minute
		main.upgrade_button.disabled=main.model.shift_ended() or main.model.station_level(st)>=3 or not main.model.station_available(st) or main.model.s.cash<main.model.equipment_upgrade_cost(st)
		main.upgrade_button.tooltip_text=L.f("%s %s",[main.tool_tip("Upgrade equipment"),L.show(main.upgrade_button.text)])
		if not main.model.shift_ended() and main.model.station_level(st)<3 and main.model.s.cash<main.model.equipment_upgrade_cost(st):
			main.upgrade_button.tooltip_text+=L.t(". More cash is needed before upgrading.")
		if commissioning_left>0: main.upgrade_button.text=L.f("Commissioning · %dm",[commissioning_left])
		var waiting: int=main.model.floor_jobs().filter(func(job): return job.status=="Waiting" and job.stage==st.kind).size()
		main.station_queue_button.text=L.f("Work queue · %d waiting",[waiting])
		var state_word: String=Status.state_text(issue if Status.STATES.has(issue) else activity)
		if not issue.is_empty(): state_word+=" · "+Status.severity_text(Status.severity_for(issue))
		main.inspector.text=L.f("%s\n%s · %d processing minutes",[L.dynamic(main.model.station_name(st)),state_word,st.worked])
		# Sweep (PX-027): the floor glyph's own state word.
		main.inspector.text+=" · "+L.f("Floor state: %s",L.t(main.floor_painter.MACHINE_STATES[main.floor_painter.machine_state(main.selected_station)]))
		if not safety_hold.is_empty(): main.inspector.text+="\n"+safety_hold.hazard
		if main.model.s.has("supply"):
			if st.get("service_left",0)>0:
				main.inspector.text+=L.f("\n%s · %s left",[L.t("Repair" if st.get("broken",false) else "Maintenance"),L.duration(int(st.service_left))])
			elif st.get("broken",false):
				main.inspector.text+=L.t("\nRequires a spare part")
			else:
				main.inspector.text+=L.f("\nWear %dm · slows at %dm",[st.get("wear",0),Model.SERVICE_INTERVAL])
		# PX-064: the measured cause, and whether this machine is the constraint.
		var cause: Array[String]=main.inventory_surface.inspector_lines(main.selected_station)
		if not cause.is_empty():
			main.inspector.text+="\n"+cause[0]
			main.inspector.tooltip_text=(main.inspector.tooltip_text+"\n" if not main.inspector.tooltip_text.is_empty() else "")+"\n".join(cause.slice(1))
	else: main.inspector.text="Select a machine on the floor.\nIts front tile is the service point."
	main.inspector.text=L.show(main.inspector.text)
	main.inspector.tooltip_text=L.show(main.inspector.tooltip_text)
	for button in [main.station_service_button,main.upgrade_button]: button.text=L.show(button.text)
	refresh_production_button(has_station)
	if main.hud!=null and main.hud.machine_actions!=null: main.hud.sync_worker_card()


## The drawer's Production routing button carries the selected machine's routing summary
## (HF-03) and lists each operation it can or cannot run in its tooltip.
## hud_panels.gd:refresh_production_button
func refresh_production_button(has_station: bool) -> void:
	if main.production_button==null: return
	var lines: Array[String]=main.production_surface.inspector_lines(main.selected_station) if has_station else ([] as Array[String])
	main.production_button.text=lines[0]+"…" if not lines.is_empty() else L.t("Production routing…")
	main.production_button.tooltip_text="\n".join(lines.slice(1)) if lines.size()>1 else main.tool_tip("Production routing…")


func open_shift_priorities() -> void:
	main.running=false
	main.report_panel.hide()
	main.help_panel.hide()
	main.business_panel.hide()
	main.inventory_panel.hide()
	main.people_panel.hide()
	main.experiment_panel.hide()
	main.product_panel.hide()
	var dialog=AcceptDialog.new()
	dialog.title="Shift priorities"
	main.add_child(dialog)
	var content=VBoxContainer.new()
	dialog.add_child(content)
	var summary=Label.new()
	summary.text=L.f("%d on time   ·   %d late   ·   %d open\nSelect an order to see the cause and its production history.",[main.model.on_time(),main.model.s.late,main.model.open_orders()])
	content.add_child(summary)
	var scroll=ScrollContainer.new()
	scroll.follow_focus=true
	scroll.custom_minimum_size=Vector2(680,340)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var rows=VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	for item in shift_priorities():
		var row=Button.new()
		row.text="%s   #%02d %s" % [item.flag,item.id+1,L.job(item.name)]
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.tooltip_text=L.dynamic(item.reason)
		var id: int=item.id
		row.pressed.connect(func():
			main.inspector_history.push(main,open_shift_priorities)
			dialog.queue_free()
			main.report_dialogs.inspect_order(id)
		)
		rows.add_child(row)
	if rows.get_child_count()==0:
		var empty=Label.new()
		empty.text="No overdue orders, shortages, queues, or rework to review."
		rows.add_child(empty)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()
	main.refresh()


func shift_priorities() -> Array[Dictionary]:
	var items: Array[Dictionary]=[]
	for job in main.model.s.jobs:
		var flag: String=order_issue(job)
		if flag.is_empty() and (job.status=="Waiting" or main.model.ClaimWalk.hides(main.model,job)): flag="Queued"
		if not flag.is_empty():
			items.append({"id":job.id,"name":L.job(job.name),"due":job.due,"flag":flag,"reason":main.model.reason(job)})
	items.sort_custom(func(a,b): return a.due<b.due if a.due!=b.due else a.id<b.id)
	return items


func open_station_buffer() -> void:
	if main.selected_station<0 or main.selected_station>=main.model.s.stations.size():
		main.refuse("Select a machine first.")
		return
	main.running=false
	var index=main.selected_station
	var dialog=ConfirmationDialog.new()
	dialog.title="Station output and shared tooling"
	dialog.ok_button_text="Apply"
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var info=Label.new()
	info.text=main.model.station_buffer_summary(index)+L.t("\n0 keeps unrestricted output. A full buffer stops the machine.\n")+ConceptIndex.label("buffer")
	body.add_child(info)
	var capacity=SpinBox.new()
	capacity.max_value=8
	capacity.value=main.model.s.stations[index].get("output_buffer",0)
	body.add_child(capacity)
	var tool=SpinBox.new()
	tool.prefix="Tool pool: "
	tool.max_value=8
	tool.value=main.model.s.stations[index].get("tool_pool",0)
	tool.tooltip_text="Machines with the same nonzero pool share one tool. Zero uses dedicated tooling."
	body.add_child(tool)
	dialog.confirmed.connect(func():
		var buffer_message: String=main.model.set_station_output_buffer(index,int(capacity.value))
		var tool_message: String=main.model.set_station_tool_pool(index,int(tool.value))
		main.set_status(buffer_message+" · "+tool_message)
		main.refresh()
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(480,160))


func open_release_rule() -> void:
	main.running=false
	var dialog=ConfirmationDialog.new()
	dialog.title="Release to production"
	dialog.dialog_text=main.model.constraint_release_summary()+"\n"+ConceptIndex.label("release")
	dialog.ok_button_text="Switch release rule"
	dialog.get_ok_button().theme_type_variation="AccentButton"
	dialog.confirmed.connect(func():
		main.set_status(main.model.toggle_constraint_release())
		main.refresh()
		dialog.queue_free()
	)
	Dialogs.present(main,dialog,Vector2i(470,160))


func show_clearance() -> void:
	main.report_dialogs.clear_report_links()
	main.running=false
	main.report_text.text=L.t("Factory clearance\n\n")+L.dynamic(main.model.clearance_summary())
	for index in main.model.s.get("links",[]).size():
		var link: Dictionary=main.model.s.links[index]
		main.report_text.text+="\n\n%s → %s\n%s" % [str(link.from),str(link.to),main.model.link_diagnostic(index)]
		var where: String="(%d,%d)" % [int(link.to[0]),int(link.to[1])]
		if link.has("route") and not link.get("guarded",false):
			main.report_link(L.f("Fit a guard on the belt to %s · %s",[where,L.money(main.model.BELT_GUARD_COST)]),handling_action.bind(main.model.fit_belt_guard.bind(index)))
		if link.has("stop"): main.report_link(L.f("Check and restart the belt to %s",where),handling_action.bind(main.model.restart_belt.bind(index)))
		else: main.report_link(L.f("Emergency stop the belt to %s",where),handling_action.bind(main.model.stop_belt.bind(index)))
	main.report_link(L.t("Transfer links: buy and review"),func():
		var page=load("res://game/ui/transfer_links_page.gd").new(main)
		page.back=show_clearance
		page.open()).set_meta("navigates",true) # G-041: a page to visit, not what this one is about
	show_vehicle_feed()
	main.report_scroll.scroll_vertical=0
	main.report_panel.show()
	main.refresh()


func handling_action(action: Callable) -> void:
	var refusal: String=action.call()
	show_clearance()
	if not refusal.is_empty(): main.refuse(refusal)


## HF-14: send a vehicle to the selected machine and follow where each load is.
func show_vehicle_feed() -> void:
	var index: int=main.selected_station
	if index<0 or index>=main.model.s.stations.size():
		if main.model.s.has("fleet"): main.report_text.text+="\n\n"+L.t("Select a machine, then open Clearance to send a vehicle to it.")
		return
	var name: String=main.model.station_name(main.model.s.stations[index])
	main.report_link(L.f("Send a vehicle to feed %s",L.dynamic(name)),handling_action.bind(main.model.feed_machine.bind(index)))
	for move in main.model.s.get("fleet",{}).get("moves",[]):
		if move.to.kind!="station" or int(move.to.index)!=index: continue
		main.report_text.text+="\n\n"+L.f("Load %d · %d kg · %s",[int(move.id),int(move.kg),L.t(str(move.status))])
		for entry in move.get("trail",[]):
			main.report_text.text+="\n  %dm · %s · %s" % [int(entry.minute),str(entry.at),str(entry.event)]
		if move.has("job") and move.status in ["Queued","To pickup"]:
			main.report_link(L.f("Cancel load %d",int(move.id)),handling_action.bind(main.model.cancel_feed.bind(int(move.id))))


func inspect_queue(kind: int) -> void:
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("WORK QUEUE")
	main.report_text.text=L.f("%s queue",[L.t(Model.TYPES[kind])])
	for job in main.model.s.jobs:
		if job.status=="Waiting" and job.stage==kind:
			var id: int=job.id
			main.report_dialogs.report_navigation_link(L.f("#%02d %s · %s waiting",[id+1,L.job(job.name),L.duration(int(job.wait))]),func(): inspect_queue(kind),func(): main.report_dialogs.inspect_order(id,kind))
			main.report_links.get_child(-1).tooltip_text=main.model.reason(job)
	if main.report_links.get_child_count()==0: main.report_text.text+=L.t("\nNo orders waiting.")
	main.report_dialogs.open_detail_report()


## #107 screen: begin supervised teaching, then record each of the four steps as practice time allows.
func open_teaching(index: int, message: String="") -> void:
	var model=main.model
	var rec: Dictionary=Teaching.active_record(model,index)
	talk_to_worker(index)
	var text: String=message+"

" if not message.is_empty() else ""
	if rec.is_empty():
		main.report_dialogs.report_link(L.t("Begin supervised teaching"),func(): open_teaching(index,Teaching.begin(model,index)))
		main.report_text.text=text+L.t("Teaching reserves the learner and a qualified mentor for 20 minutes.")
		return
	for name in Teaching.STEPS:
		if rec.steps.has(name): continue
		var step_name: String=name
		main.report_dialogs.report_link(L.t(Teaching.LABEL[name]),func(): open_teaching(index,Teaching.step(model,index,step_name).text))
	var a: Dictionary=Teaching.assessment(model,index)
	main.report_text.text=text+"%s
%s
%s
%s" % [L.t("Process: ")+a.process,L.t("Outcome: ")+a.outcome,a.achievement,a.competency]


## #106 screen: a talk in sentences on the lesson's talk page. A talk left half way goes on where it was: what is said is said.
var conversation_topic: String=Talk.TOPICS[0]
var talks: Dictionary={} # crew index: {state, name, task, said, and result once it is over}

func start_conversation(index: int) -> void:
	if talks.get(index,{}).has("result"): talks.erase(index)
	open_conversation(index)

func open_conversation(index: int, message: String="") -> void:
	var model=main.model
	var worker: Dictionary=model.s.workers[index]
	var talk: Dictionary=talks.get(index,{})
	if talk.is_empty() or not is_same(talk.state,model.s) or talk.name!=worker.name:
		var topics: Array=FloorTalk.topics(model,index)
		talk={"state":model.s,"name":worker.name,"task":FloorTalk.task(model,index,conversation_topic if conversation_topic in topics else topics[0]),"said":[]}
		talks[index]=talk
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style("CREW CLIPBOARD")
	var briefing: VBoxContainer=main.session_panels.briefing
	var page:=TalkPage.new()
	page.name="Talk"
	briefing.add_child(page)
	page.setup(talk.task,talk.said,true)
	briefing.show()
	if talk.has("result"):
		var came:=VBoxContainer.new()
		came.name="CameOfIt"
		briefing.add_child(came)
		page.outcome(talk.result,came)
		for line in came.get_children(): line.custom_minimum_size.x=0 # the page is as wide as the panel
		main.report_dialogs.report_link(L.f("Talk to %s",[worker.name]),func(): start_conversation(index))
	elif talk.said.is_empty():
		var others: Array=[]
		for topic in FloorTalk.topics(model,index):
			if topic==talk.task.topic: continue
			var chosen: String=topic
			others.append(main.report_dialogs.report_link(L.f("Talk about something else: %s",[FloorTalk.say(FloorTalk.SUBJECT[topic],FloorTalk.facts(model,index,topic))]),func():
				conversation_topic=chosen
				talks.erase(index)
				open_conversation(index)))
		page.spoken.connect(func(): for link in others: link.hide())
	page.spoken.connect(func(): main.session_panels.layout_panel(main.report_panel)) # the new lines get the panel's text size
	page.finished.connect(func():
		talk.result=FloorTalk.hold(model,index,talk.task,talk.said)
		if talk.result.has("refused"):
			talks.erase(index)
			talk_to_worker(index)
			main.session_panels.show_result(L.dynamic(talk.result.refused))
			return
		open_conversation(index)
		var ended: Control=main.session_panels.briefing.get_node("Talk")
		ended.show_latest(ended.get_node("Latest"),null))
	var promised: int=FloorTalk.promised(model,index)
	if promised>=0 and int(model.s.minute)>promised: # a promise made this minute has nothing to show yet
		for kept in [true,false]:
			main.report_dialogs.report_link(L.t("Your promise: “I said I would come back to you, and here I am.”" if kept else "Your promise: “I did not get round to it. I'm sorry.”"),func():
				open_conversation(index,L.t("“You came back. I won't forget that.”" if kept else "“You did say you would.”")+"\n"+L.dynamic(Talk.follow_through(model,index,kept).text)))
	var a: Dictionary=Talk.assessment(model,index)
	main.report_text.text=(message+"\n\n" if not message.is_empty() else "")+("\n".join([L.t("Outcome: ")+a.outcome,a.achievement,a.competency]) if talk.has("result")
		else L.f("You are talking to %s about: %s. You cannot take a sentence back. If you leave, the talk goes on here later.",[worker.name,FloorTalk.say(FloorTalk.SUBJECT[talk.task.topic],FloorTalk.facts(model,index,talk.task.topic))]))
	main.session_panels.open_report()
	main.session_panels.show_result(message)
	main.refresh()


## #111: plays a short case on a separate practice model (the live shift is untouched) and shows its debrief.
func rehearse_case(index: int, id: String) -> void:
	var result: Dictionary=Leadership.run_short(id)
	talk_to_worker(index)
	if result.is_empty(): return
	var d: Dictionary=result.debrief
	main.report_text.text="%s
%s
%s
%s
%s" % [L.f("%s: %d simulated minutes planned, decisions %s.",[L.t(Leadership.short_cases().cases[id].title),result.total_minutes,L.t("complete" if result.complete else "incomplete")]),
		L.t("Process: ")+d.get("process",""),L.t("Outcome: ")+d.get("outcome",""),d.get("achievement",""),d.get("competency","")]

## The supplier set for this material on the comparison, else the panel's picker.
func order_supplier(kind: int) -> int:
	return main.model.supplier_for(kind) if main.model.s.get("supply",{}).get("chosen",{}).has(str(kind)) else main.supplier_picker.selected
