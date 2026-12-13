extends Node

const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const ScreenArt=preload("res://game/render/screen_art.gd")
const DESIGN_SIZE=Vector2(1440,900)
## Former dark surfaces mapped to toybox tints; each board keeps its own identity colour.
const SURFACES={
	"18353a":UiTheme.TEAL_TINT,"322a22":UiTheme.CARD,"2f3025":UiTheme.BUTTER_TINT,"eee4cc":UiTheme.CREAM,
	"3b2a25":UiTheme.WARN_TINT,"282d28":UiTheme.SAND,"29372d":UiTheme.LEAF_TINT,"302d24":UiTheme.CREAM
}
const FONT_META="_session_panel_font"
const PanelLayout=preload("res://game/ui/panel_layout.gd")

var host
var briefing: VBoxContainer

# Keep the complete evidence in the existing detail view and lead with the decision.
func report_family(kind: String) -> Array:
	match kind:
		"CREW CLIPBOARD", "LEADERSHIP", "TRAINING OPTIONS", "CREW ADVICE", "CULTURE", "DELEGATION", "ORGANISATION CHART", "PEOPLE DESK", "ROSTER BOARD", "SHIFT HUDDLE", "SKILLS MATRIX":
			return ["70405b","ffcd79","Talk"]
		"ALERT BOARD", "ALERT INBOX", "SAFETY CLIPBOARD", "HAZARDS AND EGRESS", "POWER OUTAGE AND SAFE RESTART", "RISK REGISTER", "SAFETY AND QUALITY DESK", "SAFETY REPORTS":
			return ["833922","ffcf56","Safety"]
		"CASH OUTLOOK", "PURCHASING", "ACTIVITY COSTING", "BOARD PACK", "BUDGET AGAINST ACTUAL", "CAPITAL PLAN", "CASH FORECAST", "ENVIRONMENT AGAINST COST", "FINANCE DESK", "INVESTMENT APPRAISAL", "LOANS AND COVENANTS", "QUOTE VS ACTUAL", "QUOTES AND BIDS", "STANDARD COST VARIANCES", "STATEMENTS", "TRACE A FIGURE":
			return ["245540","eaca6f","Cash"]
		"ASSUMPTIONS", "CALIBRATION FIT", "FLOOR DIAGNOSIS", "GHOST EVIDENCE", "GHOST TRIAL REPORT", "INVESTIGATION", "PROMISE COMPARISON", "REPLAY", "ROOT-CAUSE EVIDENCE", "ACTION REVIEW", "AUDIT TRAIL", "BALANCED REVIEW", "KAIZEN EVENT", "PERFORMANCE TREND", "PROBLEMS TO SOLVE", "TWO STRATEGIES":
			return ["534077","e1c4ff","Investigate"]
		"COMPONENT TRAVELER", "ORDER TRAVELER", "DOCK TERMINAL", "MATERIAL ROUTES", "ORDER TIMELINE", "OUTBOUND DESK", "SHIPPING TERMINAL", "STOCK TERMINAL", "ORDER AMPLIFICATION", "SITES AND STOCK", "TRAFFIC STUDY":
			return ["274c68","9adaee","Orders"]
		"BATCH PLANS", "LOT INSPECTION", "MACHINE BOARD", "MAINTENANCE BOARD", "PRODUCTION ROUTING", "WORK CLIPBOARD", "WORK QUEUE", "WORKPLACE ORGANISATION", "HANDLING AND EQUIPMENT", "MAINTENANCE WORK ORDERS", "MONTHLY CAPACITY", "QUALITY GATES", "RELOCATE", "SITES":
			return ["58402d","fab170","Machines"]
		"CAMPAIGN PROGRESS", "CASE FILE", "CASE FILES", "CERTIFICATE", "COHORT VIEW", "COMPLETION RECORD", "CURRICULUM TRACKS", "HOW THE NUMBERS WORK", "LEARNER RECORD", "METHOD MODULES", "RUN SCORING", "TEACHING NOTES", "TEAM RESULTS", "FLOOR WALK", "GEMBA WALK", "SITE CASES":
			return ["304b79","ffca62","Upgrade"]
		"SHIFT REPORT", "SHIFT EVENT LOG", "WHAT IS HAPPENING", "BUSINESS CONTINUITY", "DAILY MANAGEMENT", "OVERNIGHT HANDOVER", "SHIFT HANDOVER":
			return ["175653","efa642","OnTime"]
	return ["175653","efa642","OnTime"]

func conversation_card(person: Dictionary) -> void:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",14)
	briefing.add_child(row)
	var portrait_card=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
	portrait_card.present(person)
	row.add_child(portrait_card)
	var speech=VBoxContainer.new()
	speech.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(speech)
	var role=L.department_name(host.hud.worker_department(person))
	var state=L.dynamic(preload("res://game/sim/people.gd").status(host.model,person))
	var nameplate=note(speech,str(person.name)+"   /   "+role+"   /   "+state,UiTheme.PEACH)
	nameplate.add_theme_font_override("font",UiTheme.heading_font())
	var words=L.dynamic(str(person.get("note","")))
	if not words.is_empty(): note(speech,words,UiTheme.CREAM)
	if preload("res://game/sim/people.gd").evidence_orders(host.model,person).is_empty():
		note(speech,L.t("No open shortages, queues or rework to flag in my area."),UiTheme.PAPER)
	else: note(speech,L.t("Open an affected order to review the evidence."),UiTheme.BUTTER_TINT)
	var context=host.hud.worker_status_lines(person)
	if not context.is_empty(): note(speech,"   ·   ".join(context),UiTheme.TEAL_TINT)
	briefing.show()

func training_card(person: Dictionary,options: Array) -> void:
	note(briefing,L.f("TRAINING OPTIONS · %s · the next %s on a copy of this shift",[person.name,L.duration(60)]),UiTheme.BUTTER_TINT)
	var table=GridContainer.new()
	table.columns=4
	table.add_theme_constant_override("h_separation",6)
	briefing.add_child(table)
	var titles=["Paid training","Supervised practice","Defer"]
	for item in ["Training route","Net cash change","Time away","Qualification"]:
		var heading=note(table,L.t(item),UiTheme.PEACH)
		heading.add_theme_font_override("font",UiTheme.heading_font())
	for i in options.size():
		var data: Dictionary=options[i]
		var result="skill gained" if data.gained else ("ready for sign-off" if data.ready else "no new skill yet")
		var colour=UiTheme.CREAM if i%2==0 else UiTheme.PAPER
		note(table,L.t(titles[i]),colour)
		note(table,L.signed_money(data.cash_change)+"\n"+L.f("Fee %s",L.money(data.cost)),colour)
		note(table,L.f("%s learner · %s mentors",[L.duration(data.away),L.duration(data.mentor_away)]),colour)
		note(table,L.t(result),UiTheme.TEAL_TINT if data.gained else (UiTheme.BUTTER_TINT if data.ready else colour))
	note(briefing,L.t("Which route protects deliveries today? Check Details before choosing. The fee is already included in net cash."),UiTheme.TEAL_TINT)
	briefing.show()

func cash_card() -> void:
	var outlook: Dictionary=host.model.cash_outlook()
	if outlook.is_empty(): return
	var row=HBoxContainer.new()
	briefing.add_child(row)
	for key in ["opening","low","close"]:
		var value: int=int(outlook[key])
		var cell=note(row,L.t({"opening":"Cash now","low":"Projected low","close":"Projected close"}[key])+"\n"+L.money(value),UiTheme.WARN_TINT if value<0 else (UiTheme.BUTTER_TINT if key=="low" else UiTheme.TEAL_TINT))
		cell.add_theme_font_override("font",UiTheme.heading_font())
	note(briefing,L.f("Invoices due %s · Payroll %s · Low point at minute %d",[L.money(int(outlook.collections)),L.money(int(outlook.payroll)),outlook.low_minute]),UiTheme.CREAM)
	note(briefing,L.t("Assumes the current crew and payment on booked due dates. Excludes purchases, servicing and future orders."),UiTheme.PAPER)
	briefing.show()

func order_card(job: Dictionary) -> void:
	var row=HBoxContainer.new()
	briefing.add_child(row)
	var ticket=note(row,"#%02d   "%(int(job.id)+1)+L.job(job.name),UiTheme.BUTTER_TINT)
	ticket.add_theme_font_override("font",UiTheme.heading_font())
	note(row,L.dynamic(job.status),UiTheme.TEAL_TINT)
	var minutes: int=job.due-host.model.s.minute
	if job.status=="Delivered": note(row,L.t("Late" if job.finished>job.due else "On time"))
	else: note(row,L.f("Due in %s",L.duration(minutes)) if minutes>=0 else L.f("Overdue by %s",L.duration(-minutes)),UiTheme.WARN_TINT if minutes<0 else UiTheme.CREAM)
	note(briefing,L.dynamic(host.model.reason(job)),UiTheme.CREAM)
	briefing.show()

var profile: VBoxContainer
var profile_switch: Button
var story: VBoxContainer
var crew_home: Control
var report_home: Control
var selected_person: Dictionary={}

func note(parent: Control,message: String,tint: Color=UiTheme.PAPER) -> Label:
	var label=Label.new()
	label.text=message
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color",UiTheme.INK)
	label.add_theme_font_size_override("font_size",host.hud.figure_body)
	var surface=UiTheme.panel_style(tint,9,UiTheme.INK,0,0)
	surface.set_content_margin_all(9)
	label.add_theme_stylebox_override("normal",surface)
	parent.add_child(label)
	return label

func empty_panel(panel: Control) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()

func switch_profile(active: bool) -> void:
	crew_home.visible=not active
	profile.visible=active
	profile_switch.text=L.t("Actions" if active else "Skills & goals")
	if active: render_profile()
	crew_scroll.scroll_vertical=0
	focus_panel(host.people_panel,false)

func render_profile() -> void:
	empty_panel(profile)
	if selected_person.is_empty(): return
	var model=host.model
	var worker=selected_person
	var facts=host.hud.worker_status_lines(worker)
	var record: Dictionary=worker.get("wellbeing",{})
	if record.has("last_review"):
		var review: Dictionary=record.last_review
		facts.append(L.f("Last review · mood %+d",int(review.change))+"   "+L.dynamic(", ".join(review.reasons)))
	var colleagues=PackedStringArray()
	var index: int=host.people_roster.selected
	for j in model.s.workers.size():
		if j==index: continue
		if preload("res://game/sim/crew_wellbeing.gd").rapport(model,index,j)>0: colleagues.append(str(model.s.workers[j].name))
	if not colleagues.is_empty(): facts.append(L.t("Working rapport")+"   "+", ".join(colleagues))
	if not facts.is_empty(): note(profile,"\n".join(facts),UiTheme.CREAM)
	var licences: Array=worker.get("licences",[]).map(func(key): return L.t(str(key)))
	var fallback: float=0.0 if model.s.get("workplace",{}).get("custom_roster",false) else 0.5
	note(profile,L.f("Wage %s/h · %s",[model.dollars(roundi(60.0*float(worker.get("wage",fallback)))),L.f("Licences: %s",", ".join(licences)) if not licences.is_empty() else L.t("No licences")]))
	var active: Array=model.s.workers.filter(func(w): return not w.has("departed"))
	note(profile,L.t("Qualifications by process")+"   /   "+L.t("Rostered skills, including people off shift"),UiTheme.TEAL_TINT)
	for kind in model.workplace_stages():
		var names=PackedStringArray()
		for person in active:
			if kind in person.skills: names.append(str(person.name))
		var row=HBoxContainer.new()
		profile.add_child(row)
		var process=note(row,L.t(model.TYPES[kind]),UiTheme.TEAL_TINT if kind in worker.skills else UiTheme.PAPER)
		process.size_flags_stretch_ratio=1.2
		var team=note(row,str(names.size())+"    "+(", ".join(names) if names.size() else L.t("No qualified staff")),UiTheme.BUTTER_TINT if names.size()==1 else (UiTheme.WARN_TINT if names.is_empty() else UiTheme.CREAM))
		team.size_flags_stretch_ratio=2.4
		note(row,L.t("Qualified" if kind in worker.skills else "Skill gap"),UiTheme.TEAL_TINT if kind in worker.skills else UiTheme.PAPER)
	var compare=Button.new()
	compare.text=L.t("Compare training options")+"   ·   "+str(worker.name)
	compare.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	compare.custom_minimum_size.y=66
	compare.add_theme_font_size_override("font_size",host.hud.figure_body)
	compare.icon=preload("res://game/ui/floor_hud.gd").hud_icon("Investigate",24)
	compare.pressed.connect(func(): host.hud_panels.open_training_comparison(host.people_roster.selected))
	profile.add_child(compare)

func switch_story(active: bool) -> void:
	story.visible=active
	report_home.visible=not active
	comparison.visible=not active
	var stamp: Button=report_header.get_node("ShiftStamp")
	stamp.text=L.t("Overview" if active else "Delivery history")
	if active: render_story()
	host.report_scroll.scroll_vertical=0
	focus_panel(host.report_panel,false)

func render_story() -> void:
	empty_panel(story)
	var model=host.model
	var data: Dictionary=model.s
	var cash_row=HBoxContainer.new()
	story.add_child(cash_row)
	note(cash_row,L.t("Invoiced")+"    "+L.money(int(data.get("earned",0))),UiTheme.TEAL_TINT)
	note(cash_row,L.t("Collected")+"    "+L.money(int(data.get("finance",{}).get("collected",0))),UiTheme.TEAL_TINT)
	note(cash_row,L.t("Cash")+"    "+L.money(int(data.cash)),UiTheme.CREAM)
	var jobs: Array=data.jobs.filter(func(j): return not j.has("component_for") and j.status=="Delivered")
	jobs.sort_custom(func(a,b): return a.finished<b.finished)
	var now: int=maxi(1,data.minute)
	note(story,L.t("Order delivery timeline")+"    /    "+L.duration(int(data.minute))+"    /    "+L.t("Bar ends at delivery · tick marks deadline"),UiTheme.BUTTER_TINT)
	if jobs.is_empty(): note(story,L.t("No deliveries yet"))
	for job in jobs:
		var row=HBoxContainer.new()
		story.add_child(row)
		var late: bool=job.finished>job.due
		note(row,"#%02d   "%(int(job.id)+1)+L.job(job.name))
		var track=Control.new()
		track.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		track.size_flags_stretch_ratio=1.5
		row.add_child(track)
		var line=ColorRect.new()
		track.add_child(line)
		line.color=UiTheme.STONE
		line.mouse_filter=Control.MOUSE_FILTER_IGNORE
		line.anchor_left=0
		line.anchor_right=1
		line.anchor_top=0.5
		line.anchor_bottom=0.5
		line.offset_top=-6
		line.offset_bottom=6
		var fill=ColorRect.new()
		line.add_child(fill)
		fill.color=Color("ad4d30") if late else UiTheme.TEAL_DARK
		fill.anchor_right=clampf(float(job.finished)/now,0,1)
		fill.anchor_bottom=1
		if job.due<=now:
			var marker=ColorRect.new()
			line.add_child(marker)
			marker.color=UiTheme.INK
			marker.anchor_left=clampf(float(job.due)/now,0,1)
			marker.anchor_right=marker.anchor_left
			marker.anchor_bottom=1
			marker.offset_left=-2
			marker.offset_right=2
			marker.offset_top=-6
			marker.offset_bottom=6
		var timing=note(row,L.f("Minute %d · due %d",[int(job.finished),int(job.due)])+"   /   "+L.t("Late" if late else "On time"),UiTheme.WARN_TINT if late else UiTheme.TEAL_TINT)
		timing.size_flags_stretch_ratio=1.6
	note(story,Insights.headline(model))
	var pending: Array=data.jobs.filter(func(j): return not j.has("component_for") and j.status!="Delivered")
	pending.sort_custom(func(a,b): return a.due<b.due)
	if not pending.is_empty():
		var next: Dictionary=pending[0]
		var left: int=next.due-data.minute
		var deadline=L.f("Due in %s",L.duration(left)) if left>=0 else L.f("Overdue by %s",L.duration(-left))
		note(story,L.t("Next deadline")+"    /    "+"#%02d "%(int(next.id)+1)+L.job(next.name)+"    /    "+deadline+"    /    "+L.dynamic(next.status),UiTheme.WARN_TINT if left<0 else UiTheme.BUTTER_TINT)
		story.move_child(story.get_child(-1),1)
	if Insights.totals(model).overdue>0 or int(data.late)>0:
		note(story,Insights.suggestion(model),UiTheme.BUTTER_TINT)

var action_grid: GridContainer

func arrange_actions() -> void:
	var list=host.people_panel.find_child("Categories",true,false)
	action_grid=GridContainer.new()
	action_grid.add_theme_constant_override("h_separation",10)
	action_grid.add_theme_constant_override("v_separation",8)
	var actions=list.get_children().filter(func(node): return node is Button)
	list.add_child(action_grid)
	var symbols=["Crew","Upgrade","Investigate","Talk","Orders","Clock","Crew","Business"]
	for i in actions.size():
		var button: Button=actions[i]
		button.reparent(action_grid,false)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.alignment=HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("h_separation",12)
		button.icon=preload("res://game/ui/floor_hud.gd").hud_icon(symbols[i%8],22)
		var tint=UiTheme.TEAL_TINT if i<3 else (UiTheme.CREAM if i<6 else UiTheme.BUTTER_TINT)
		var tile=UiTheme.panel_style(tint,10,UiTheme.INK,1,2)
		tile.set_content_margin_all(10)
		button.add_theme_stylebox_override("normal",tile)

var portrait
var skills_line: Label
var energy_line: Label
var mood_line: Label
var gauges: Array[ProgressBar]=[]

func add_gauge(parent: Control,colour: Color) -> void:
	var gauge=ProgressBar.new()
	gauge.show_percentage=false
	gauge.custom_minimum_size.y=8
	for slot in ["background","fill"]:
		var style=StyleBoxFlat.new()
		style.bg_color=colour if slot=="fill" else Color("103c39")
		style.set_corner_radius_all(4)
		gauge.add_theme_stylebox_override(slot,style)
	parent.add_child(gauge)
	gauges.append(gauge)
var worker_arrows: Array[Button]=[]

func step_worker(delta: int) -> void:
	var count: int=host.people_roster.item_count
	if count<2: return
	var index=posmod(host.people_roster.selected+delta,count)
	host.people_roster.select(index)
	host.people_roster.item_selected.emit(index)

func crew_banner(content: Control) -> PanelContainer:
	var panel=PanelContainer.new()
	content.add_child(panel)
	content.move_child(panel,0)
	var paper=UiTheme.panel_style(UiTheme.TEAL_DARK,14,UiTheme.INK,1,0)
	paper.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",paper)
	var line=HBoxContainer.new()
	line.add_theme_constant_override("separation",12)
	panel.add_child(line)
	portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
	line.add_child(portrait)
	var identity=VBoxContainer.new()
	identity.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.add_child(identity)
	var picker=HBoxContainer.new()
	identity.add_child(picker)
	host.people_roster.reparent(picker,false)
	host.people_roster.fit_to_longest_item=false
	host.people_roster.clip_text=true
	host.people_roster.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for delta in [-1,1]:
		var arrow=Button.new()
		arrow.text="◀" if delta<0 else "▶"
		arrow.custom_minimum_size=Vector2(68,54)
		arrow.pressed.connect(step_worker.bind(delta))
		picker.add_child(arrow)
		worker_arrows.append(arrow)
	profile_switch=Button.new()
	profile_switch.toggle_mode=true
	profile_switch.custom_minimum_size.x=248
	profile_switch.text=L.t("Skills & goals")
	profile_switch.toggled.connect(switch_profile)
	picker.add_child(profile_switch)
	skills_line=Label.new()
	identity.add_child(skills_line)
	var vitals=VBoxContainer.new()
	vitals.custom_minimum_size.x=278
	vitals.alignment=BoxContainer.ALIGNMENT_CENTER
	line.add_child(vitals)
	energy_line=Label.new()
	mood_line=Label.new()
	vitals.add_child(energy_line)
	add_gauge(vitals,Color("79dfbc"))
	vitals.add_child(mood_line)
	add_gauge(vitals,Color("ffc760"))
	for label in [skills_line,energy_line,mood_line]:
		label.add_theme_color_override("font_color",UiTheme.CREAM)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return panel

func show_worker(person: Dictionary,skills: String,energy: String,mood: String,energy_value: int,mood_value: int) -> void:
	selected_person=person
	profile_switch.text=L.t("Actions" if profile_switch.button_pressed else "Skills & goals")
	if profile!=null and profile.visible:
		render_profile()
		crew_scroll.scroll_vertical=0
	portrait.present(person)
	host.people_roster.text=str(person.name)+"   ·   "+L.dynamic(preload("res://game/sim/people.gd").status(host.model,person))+L.dynamic(preload("res://game/sim/crew_wellbeing.gd").badge(host.model,person))
	skills=L.department_name(host.hud.worker_department(person))+"   /   "+skills
	skills_line.text=skills
	energy_line.text=energy
	mood_line.text=mood
	gauges[0].value=energy_value
	gauges[1].value=mood_value
	UiTheme.set_accessible(gauges[0],energy)
	UiTheme.set_accessible(gauges[1],mood)
	for i in worker_arrows.size():
		var arrow=worker_arrows[i]
		arrow.disabled=host.people_roster.item_count<2
		arrow.tooltip_text=L.t("Previous worker" if i==0 else "Next worker")
		UiTheme.set_accessible(arrow,arrow.tooltip_text)

var report_actions: GridContainer
var inventory_scroll: ScrollContainer
var crew_scroll: ScrollContainer
var previous_focus: WeakRef
var focus_ring: StyleBoxFlat
var report_header: Label
var report_totals: Container
var comparison: VBoxContainer
const Summary=preload("res://game/ui/shift_summary.gd")
const Insights=preload("res://game/ui/report_insights.gd")
var cards: Dictionary={}  ## #327: panel name -> its figure cards, made here so the panel is laid out before the HUD exists
var primary_action: Button

static func install(game):
	var installed=game.get_node_or_null("SessionPanels")
	if installed!=null: return installed
	var manager=new()
	manager.name="SessionPanels"
	game.add_child(manager)
	manager.setup(game)
	return manager

func setup(game) -> void:
	host=game
	focus_ring=UiTheme.focus_style()
	var report_content: VBoxContainer=host.report_scroll.get_parent()
	report_actions=GridContainer.new()
	for action in report_content.get_children():
		if action==host.report_scroll: continue
		action.reparent(report_actions)
		action.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	report_content.add_child(report_actions)
	report_header=make_header(report_content,0)
	report_header.add_theme_font_size_override("font_size",24)
	report_header.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	primary_action=Button.new()
	primary_action.hide()
	report_content.add_child(primary_action)
	report_content.move_child(primary_action,1)
	report_totals=make_cards()
	report_totals.set_meta("shift_figures",true)
	var report_body: Control=host.report_text.get_parent()
	report_body.add_child(report_totals)
	report_body.move_child(report_totals,0)
	comparison=VBoxContainer.new()
	comparison.mouse_filter=Control.MOUSE_FILTER_IGNORE
	comparison.name="ScreenIllustration"
	comparison.set_meta("illustration_kind","review")
	comparison.add_theme_constant_override("separation",5)
	report_body.add_child(comparison)
	var illustration=comparison
	report_body.move_child(illustration,0)
	report_totals.name="KeyFigures"
	host.report_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var inventory_content: Control=host.inventory_panel.get_child(0)
	apply_surface(host.inventory_panel,"18353a","5f9f98")
	var inventory_header=make_header(inventory_content,0)
	inventory_header.text="STOCK TERMINAL"
	var business_content: Control=host.business_scroll.get_child(0)
	apply_surface(host.business_panel,"322a22","b58960")
	var business_header=make_header(business_content,1)
	business_header.text="OPERATIONS DESK"
	var crew_content: Control=host.people_panel.get_child(0)
	apply_surface(host.people_panel,"2f3025","b7aa71")
	var crew_header=crew_banner(crew_content)
	# #327: list on the left, key figures as cards in the middle, the panel's text as the detail on the right.
	cards["business"]=make_cards()
	PanelLayout.arrange(business_content,[business_header],cards["business"],host.business_text)
	cards["crew"]=make_cards()
	cards["crew"].set_meta("crew_figures",true)
	crew_home=PanelLayout.arrange(crew_content,[crew_header],cards["crew"],host.people_text)
	report_home=PanelLayout.arrange(report_body,[illustration],report_totals,host.report_text)
	profile=VBoxContainer.new()
	crew_content.add_child(profile)
	profile.hide()
	story=VBoxContainer.new()
	briefing=VBoxContainer.new()
	briefing.add_theme_constant_override("separation",6)
	report_body.add_child(briefing)
	report_body.move_child(briefing,0)
	briefing.hide()
	report_body.add_child(story)
	story.hide()
	inventory_scroll=wrap_panel_content(host.inventory_panel)
	crew_scroll=wrap_panel_content(host.people_panel)
	for scroller in [host.report_scroll,host.business_scroll,inventory_scroll,crew_scroll]:
		scroller.follow_focus=true
		scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroller.custom_minimum_size=Vector2.ZERO
	for panel in panels():
		panel.custom_minimum_size=Vector2.ZERO
		panel.visibility_changed.connect(visibility_changed.bind(panel))
	host.ui.resized.connect(layout_all)
	host.get_window().size_changed.connect(layout_all)
	host.report_links.child_order_changed.connect(report_links_changed)
	pin_backs()
	arrange_actions()
	layout_all()

## #289: every floor panel's Back sits at its bottom left, outside the scrolling content. The field guide gets one.
func pin_backs() -> void:
	var guide_back=Button.new()
	guide_back.name="GuideBack"
	guide_back.text="Back to floor"
	guide_back.pressed.connect(host.help_panel.hide)
	for pair in [[host.report_panel,host.report_back],[host.business_panel,"BusinessBack"],[host.inventory_panel,"InventoryBack"],
			[host.people_panel,"CrewBack"],[host.experiment_panel,"ExperimentBack"],[host.save_panel,"SaveBack"],
			[host.product_panel,"ProductBack"],[host.help_panel,guide_back]]:
		var back: Button=pair[1] if pair[1] is Button else pair[0].find_child(pair[1],true,false)
		UiTheme.pin_back(pair[0],back)

func make_cards() -> GridContainer:
	var grid=GridContainer.new()
	grid.columns=1
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	return grid

func make_header(parent: Control,index: int) -> Label:
	var header=Label.new()
	header.add_theme_color_override("font_color",UiTheme.INK)
	header.add_theme_font_override("font",UiTheme.heading_font())
	parent.add_child(header)
	parent.move_child(header,index)
	return header

func apply_surface(panel: PanelContainer, fill: String, _edge: String) -> void:
	var surface: StyleBoxFlat=UiTheme.panel_style(SURFACES.get(fill,UiTheme.CREAM),18)
	surface.content_margin_left=17
	surface.content_margin_right=17
	surface.content_margin_top=13
	surface.content_margin_bottom=13
	surface.border_width_top=6
	panel.add_theme_stylebox_override("panel",surface)

func set_report_style(kind: String) -> void:
	clear_primary_action()
	empty_panel(briefing)
	briefing.hide()
	report_header.text=kind
	var paper: bool=kind=="SHIFT REPORT"
	report_totals.visible=paper
	comparison.visible=paper
	report_header.text=L.t(kind)
	var stamp: Button=report_header.get_node_or_null("ShiftStamp")
	if stamp==null:
		stamp=Button.new()
		stamp.name="ShiftStamp"
		report_header.add_child(stamp)
		stamp.toggle_mode=true
		stamp.toggled.connect(switch_story)
		stamp.anchor_left=1
		stamp.anchor_right=1
		stamp.anchor_bottom=1
		stamp.offset_left=-350
		stamp.alignment=HORIZONTAL_ALIGNMENT_CENTER
		stamp.offset_right=-16
		stamp.clip_text=true
	stamp.visible=paper
	stamp.set_pressed_no_signal(false)
	stamp.text=L.t("Delivery history")
	story.hide()
	report_home.show()
	var family=report_family(kind)
	var icon: TextureRect=report_header.get_node_or_null("DepartmentIcon")
	if icon==null:
		icon=TextureRect.new()
		icon.name="DepartmentIcon"
		icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
		report_header.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
		icon.offset_left=18
		icon.offset_right=50
		icon.offset_top=-16
		icon.offset_bottom=16
	icon.texture=preload("res://game/ui/floor_hud.gd").hud_icon(family[2],32,UiTheme.CREAM,Color(family[1]))
	var band=UiTheme.panel_style(Color(family[0]),10,UiTheme.INK,0,0)
	band.set_content_margin_all(4)
	band.content_margin_left=66
	band.border_width_left=9
	band.border_color=Color(family[1])
	report_header.add_theme_stylebox_override("normal",band)
	var can_export: bool=paper or kind=="GHOST TRIAL REPORT"
	for action in report_actions.get_children():
		if action==host.report_replay or action==host.report_back: continue
		action.visible=can_export
	var terminal: bool=kind in ["STOCK TERMINAL","DOCK TERMINAL","SHIPPING TERMINAL"]
	if kind in ["ORDER TRAVELER","COMPONENT TRAVELER"] and host.inspected_order>=0 and host.inspected_order<host.model.s.jobs.size(): order_card(host.model.s.jobs[host.inspected_order])
	if kind=="CASH OUTLOOK": cash_card()
	if can_export:
		apply_surface(host.report_panel,"eee4cc","ac8960")
	elif terminal:
		apply_surface(host.report_panel,"18353a","5f9f98")
	elif kind=="SAFETY CLIPBOARD":
		apply_surface(host.report_panel,"3b2a25","d39466")
	elif kind=="CREW CLIPBOARD":
		apply_surface(host.report_panel,"2f3025","b7aa71")
	elif kind in ["MACHINE BOARD","WORK QUEUE","MAINTENANCE BOARD"]:
		apply_surface(host.report_panel,"282d28","867253")
	elif kind=="CASH OUTLOOK":
		apply_surface(host.report_panel,"322a22","b58960")
	elif kind=="CAMPAIGN PROGRESS":
		apply_surface(host.report_panel,"29372d","9cab72")
	else:
		apply_surface(host.report_panel,"302d24","ae956b")
	report_header.add_theme_color_override("font_color",UiTheme.CREAM)
	host.report_text.add_theme_color_override("font_color",UiTheme.INK)

func clear_primary_action() -> void:
	for action in primary_action.pressed.get_connections():
		primary_action.pressed.disconnect(action.callable)
	primary_action.hide()

func pin_report_action(source: Button) -> void:
	primary_action.text=source.text
	primary_action.tooltip_text=source.tooltip_text
	primary_action.pressed.connect(source.pressed.emit)
	source.hide()
	primary_action.show()

func format_work_dialog(dialog: ConfirmationDialog, body: VBoxContainer, feedback: Label) -> void:
	var pixels: Vector2=Vector2(host.get_window().size)
	var scale: float=minf(pixels.x/DESIGN_SIZE.x,pixels.y/DESIGN_SIZE.y)
	var large: bool=host.shell.settings.get_value("accessibility","floor_text",false)
	var font_size: int=roundi((18.0 if large else 16.0)/clampf(scale,0.44,1.0))
	var theme=Theme.new()
	theme.default_font_size=font_size
	theme.set_font_size("title_font_size","Window",font_size)
	theme.set_stylebox("focus","Button",focus_ring)
	theme.set_stylebox("focus","LineEdit",focus_ring)
	dialog.theme=theme
	body.add_theme_constant_override("separation",8)
	var width: float=minf(720,host.ui.size.x-64.0)
	body.custom_minimum_size.x=width
	feedback.custom_minimum_size=Vector2(width,font_size*2.5)
func outcome_line(title: String, count: int, scale: int, colour: Color) -> void:
	var row=HBoxContainer.new()
	comparison.add_child(row)
	row.add_theme_constant_override("separation",12)
	var caption=Label.new()
	caption.text=title
	caption.custom_minimum_size.x=260
	caption.add_theme_color_override("font_color",UiTheme.INK)
	row.add_child(caption)
	var bar=ProgressBar.new()
	bar.max_value=maxi(1,scale)
	bar.value=count
	bar.show_percentage=false
	bar.custom_minimum_size.y=20
	bar.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for key in ["background","fill"]:
		var style=StyleBoxFlat.new()
		style.bg_color=UiTheme.STONE if key=="background" else colour
		style.set_corner_radius_all(6)
		bar.add_theme_stylebox_override(key,style)
	UiTheme.set_accessible(bar,title+" · "+str(count)+" "+L.t("On time"))
	row.add_child(bar)
	var result=Label.new()
	result.text=str(count)+" "+L.t("On time").to_lower()
	result.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	result.custom_minimum_size.x=175
	result.add_theme_color_override("font_color",UiTheme.INK)
	row.add_child(result)

func set_report_totals(on_time: int, late: int, open_orders: int) -> void:
	# #327: the shift report's key figures; with a Ghost baseline running they carry the comparison.
	var ghost=host.ghost
	var kind=Summary.baseline_kind(host.model,ghost,host.ghost_taken_at)
	for child in comparison.get_children():
		comparison.remove_child(child)
		child.queue_free()
	var scale: int=Insights.totals(host.model).due
	if ghost!=null: scale=maxi(scale,Insights.totals(ghost).due)
	outcome_line(L.t("Current plan"),on_time,scale,UiTheme.TEAL_DARK)
	if ghost!=null:
		outcome_line(L.t("Ghost rerun" if kind=="rerun" else "Ghost snapshot"),ghost.on_time(),scale,Color("785f93"))
	else:
		var note=Label.new()
		note.text=L.t("No matching baseline")
		note.add_theme_color_override("font_color",UiTheme.MUTED)
		comparison.add_child(note)
	var s: Dictionary=host.model.s
	var pairs: Array=[[str(on_time),L.t("On time")],[str(late),L.t("Late") if ghost==null else L.f("Late · Ghost %d",ghost.s.late)],[str(open_orders),L.t("Open")]]
	if ghost!=null:
		pairs.append([str(s.completed),L.f("Shipped · Ghost %d",ghost.s.completed)])
		pairs.append([L.signed_money(int(s.cash-ghost.s.cash)),L.t("Cash vs Ghost")])
	host.hud.set_figures(report_totals,pairs)


func open_report() -> void:
	host.report_text.text=L.show(host.report_text.text)
	if not briefing.visible and not report_totals.visible and not host.report_text.text.strip_edges().is_empty():
		var first=host.report_text.text.split("\n",false)
		if not first.is_empty():
			note(briefing,first[0].left(240)+("…" if first[0].length()>240 else ""),UiTheme.CREAM)
			briefing.show()
	host.report_panel.show()
	if is_instance_valid(host.floor_signals.notice): host.floor_signals.notice.hide()
	host.hud.sync()
	host.report_back.grab_focus()
	host.report_scroll.scroll_vertical=0
	reset_report_scroll.call_deferred()

func reset_report_scroll() -> void:
	if not is_inside_tree(): return
	var focus=get_viewport().gui_get_focus_owner()
	if focus==null or not host.report_scroll.is_ancestor_of(focus):
		host.report_scroll.scroll_vertical=0

func wrap_panel_content(panel: PanelContainer) -> ScrollContainer:
	var content: VBoxContainer=panel.get_child(0)
	var scroller=ScrollContainer.new()
	panel.add_child(scroller)
	content.reparent(scroller)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return scroller

func panels() -> Array[PanelContainer]:
	return [host.report_panel,host.business_panel,host.inventory_panel,host.people_panel]

func layout_all() -> void:
	for panel in panels(): layout_panel(panel)

func layout_panel(panel: PanelContainer) -> void:
	if not is_inside_tree(): return
	var logical: Vector2=host.ui.size
	var pixels=Vector2(host.get_window().size)
	if logical.x<=0 or logical.y<=0 or pixels.x<=0 or pixels.y<=0: return
	var canvas_scale=minf(pixels.x/DESIGN_SIZE.x,pixels.y/DESIGN_SIZE.y)
	var text_scale=clampf(1.0/maxf(canvas_scale,0.01),1.0,2.0)
	var font_extra=2 if host.shell.settings.get_value("accessibility","floor_text",false) else 0
	size_content(panel,text_scale,font_extra)
	for label in [host.business_text,host.people_text,host.report_text]:
		if label!=null and panel.is_ancestor_of(label):
			label.add_theme_font_size_override("font_size",maxi(host.hud.figure_body,32) if font_extra>0 and pixels.x<=720 else host.hud.figure_body)
	for row in panel.find_children("PanelLayout","BoxContainer",true,false):
		PanelLayout.fit(row,minf(logical.x-48.0,800.0*sqrt(text_scale)),font_extra>0 or text_scale>1.25)
		if panel==host.people_panel and action_grid!=null:
			action_grid.columns=2 if row.vertical and pixels.x>=800 else 1
		if panel==host.people_panel and row.vertical:
			row.move_child(row.get_node("Categories"),0)
	var width=690.0 if panel==host.inventory_panel else 1024.0
	var available=Vector2(maxf(1.0,logical.x-48.0),maxf(1.0,logical.y-172.0))
	var preferred_height=540.0 if panel==host.inventory_panel else 660.0
	var target=Vector2(minf(available.x,width*sqrt(text_scale)),minf(available.y,preferred_height))
	if panel==host.report_panel:
		report_actions.columns=2 if target.x>=650.0 else 1
	var top: float=96.0+(available.y-target.y)*0.5
	# Stay under the caption strip so interface captions never sit on an open panel.
	if host.hud!=null and logical.y>=700.0: top=maxf(top,host.hud.strip_under+UiTheme.TARGET+4.0)
	target.y=minf(target.y,logical.y-top-(130.0 if logical.y>=700.0 else 24.0))
	panel.size=target
	var left_edge: float=(logical.x-target.x)*0.5
	# Business is the widest desk: keep the right-hand column free for captions when the window has room.
	if panel==host.business_panel and logical.x>=1300.0: left_edge=minf(left_edge,maxf(1126.0-target.x,92.0))
	panel.position=Vector2(left_edge,top)

func size_content(parent: Node, text_scale: float, font_extra: int) -> void:
	for child in parent.get_children():
		if child is Label and briefing!=null and briefing.is_ancestor_of(child):
			child.add_theme_font_size_override("font_size",maxi(host.hud.figure_body,roundi((14+font_extra)*text_scale)))
			continue
		if child is Label or child is BaseButton:
			if not child.has_meta(FONT_META):
				child.set_meta(FONT_META,child.get_theme_font_size("font_size"))
				if child is BaseButton: child.add_theme_stylebox_override("focus",focus_ring)
			child.add_theme_font_size_override("font_size",roundi((int(child.get_meta(FONT_META))+font_extra)*text_scale))
		if (child is Label and child!=report_header and child.name!="Value") or (child is Button and not child is OptionButton and not child.has_meta("pinned_back") and not child.get_parent() is HFlowContainer):
			child.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		size_content(child,text_scale,font_extra)

func visibility_changed(panel: PanelContainer) -> void:
	if host.hud!=null and host.alert_inbox.stack!=null: host.alert_inbox.rebuild()
	if panel.visible:
		if panel==host.people_panel and profile_switch!=null and profile_switch.button_pressed: profile_switch.button_pressed=false
		var focus=get_viewport().gui_get_focus_owner()
		if focus!=null and not is_panel_control(focus): previous_focus=weakref(focus)
		layout_panel(panel)
		focus_panel.call_deferred(panel,true)
	else:
		restore_floor_focus.call_deferred()

func report_links_changed() -> void:
	# #327: the links sit in the narrow list column, so long names wrap there instead of widening the panel.
	for link in host.report_links.get_children():
		if link is Button:
			link.text=L.show(link.text)
			link.clip_text=true
			link.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if host.report_panel.visible:
		layout_report_links.call_deferred()

func layout_report_links() -> void:
	if not is_inside_tree() or not host.report_panel.visible: return
	layout_panel(host.report_panel)
	focus_panel(host.report_panel,false)

func is_panel_control(control: Control) -> bool:
	return panels().any(func(panel): return panel.is_ancestor_of(control))

func focusable(control) -> bool:
	return UiTheme.focusable(control)

func collect_focus(parent: Node, controls: Array[Control]) -> void:
	for child in parent.get_children():
		if focusable(child): controls.append(child)
		collect_focus(child,controls)

func focus_panel(panel: PanelContainer, enter: bool) -> void:
	if not is_inside_tree() or not panel.visible or host.shell.is_open(): return
	var controls: Array[Control]=[]
	collect_focus(panel,controls)
	if panel==host.people_panel:
		for item in [host.practice_button,host.people_roster]:
			if item in controls:
				controls.erase(item)
				controls.push_front(item)
		if enter and host.people_roster in controls: host.people_roster.grab_focus()
	for index in controls.size():
		controls[index].focus_next=controls[index].get_path_to(controls[(index+1)%controls.size()])
		controls[index].focus_previous=controls[index].get_path_to(controls[posmod(index-1,controls.size())])
	var focused=get_viewport().gui_get_focus_owner()
	if (enter or focused==null or is_panel_control(focused)) and not controls.is_empty() and focused not in controls:
		controls[0].grab_focus()
	# #323: a panel always opens at its top. Queued after the focus scroll that follow_focus defers.
	if enter: scroll_to_top.call_deferred(panel)

func scroll_to_top(panel: PanelContainer) -> void:
	var scroll: ScrollContainer=panel.find_children("*","ScrollContainer",true,false).front() if not panel.find_children("*","ScrollContainer",true,false).is_empty() else null
	if scroll!=null: scroll.scroll_vertical=0

func restore_floor_focus() -> void:
	if not is_inside_tree(): return
	if host.shell.is_open() or panels().any(func(panel): return panel.visible): return
	if previous_focus==null or get_viewport().gui_get_focus_owner()!=null: return
	var control=previous_focus.get_ref()
	if focusable(control): control.grab_focus()
