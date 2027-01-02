extends Node

const LayoutTest=preload("res://game/sim/layout_trial.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")
const Farewell=preload("res://game/ui/farewell.gd")
const CrewMemory=preload("res://game/sim/crew_wellbeing.gd")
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
var result_lines: Dictionary={} # panel -> the line that answers the last action

# Keep the complete evidence in the existing detail view and lead with the decision.
func report_family(kind: String) -> Array:
	match kind:
		"CREW CLIPBOARD", "LEADERSHIP", "TRAINING OPTIONS", "CREW ADVICE", "CULTURE", "DELEGATION", "OPERATING RULES", "TRANSFER LINKS", "ORGANISATION CHART", "PEOPLE DESK", "ROSTER BOARD", "SHIFT HUDDLE", "SKILLS MATRIX", "SUCCESSION PLAN":
			return ["70405b","ffcd79","Talk"]
		"ALERT BOARD", "ALERT INBOX", "SAFETY CLIPBOARD", "HAZARDS AND EGRESS", "POWER OUTAGE AND SAFE RESTART", "RISK REGISTER", "SAFETY AND QUALITY DESK", "SAFETY MANAGEMENT", "SAFETY REPORTS", "THE FIRST MINUTE", "IS EVERYBODY HERE?", "WHEN IS IT SAFE TO RETURN?", "THE WEEK AFTER", "REPEAT UNTIL IT HOLDS":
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

## The backing, metal clip and CRT surround are behind the real interactive controls.
var surface_kind=""
var page_turn: Tween
var fold=0.0
var sheet_label=""
var last_employee=-1
var tab_buttons: Array[Button]=[]
var ledger_body: VBoxContainer
var ledger_pages: Array=[]

func rect(c: Control,x: float,y: float,w: float,h: float,colour: String) -> void:
	c.draw_rect(Rect2(x,y,w,h),Color(colour))

func furniture(panel: PanelContainer,mode: String) -> void:
	var mat=UiTheme.panel_style(Color("995933") if mode=="paper" else (Color("cfc8b4") if mode=="screen" else Color("edf3eb")),12,Color("252e2e"),4,5)
	mat.set_content_margin_all(31 if mode!="ledger" else 18)
	mat.content_margin_top=63 if mode=="paper" else (36 if mode=="screen" else 20)
	mat.content_margin_bottom=36 if mode=="screen" else (22 if mode=="paper" else 18 if mode=="ledger" else 36)
	panel.add_theme_stylebox_override("panel",mat)
	panel.queue_redraw()

func draw_back(c: PanelContainer) -> void:
	var mode="paper" if c==host.people_panel else surface_kind
	var w=c.size.x
	var h=c.size.y
	if mode=="paper":
		for x in range(8,int(w)-6,21):
			rect(c,x,7,2,h-14,"773e2639")
		for i in [2,1,0]:
			rect(c,15+i*3,25+i*4,w-36,h-49,"504538")
			rect(c,16+i*3,26+i*4,w-38,h-51,"fff9e5" if not i else "dbd4b9")
		for j in range(76,int(h)-30,34): rect(c,17,j,w-39,1,"8db7c889")
		rect(c,54,28,2,h-54,"d77b626b")
		var x=w/2
		rect(c,x-113,9,226,46,"313f42")
		rect(c,x-108,12,216,37,"96a6a3")
		rect(c,x-105,14,210,8,"eef1d8")
		rect(c,x-111,39,222,6,"5b6c6d")
		rect(c,x-41,2,82,27,"32484a")
		rect(c,x-35,6,70,18,"adbeb7")
		rect(c,x-17,10,34,8,"32484a")
		for pos in [x-88,x+88]:
			rect(c,pos-5,24,10,10,"36484a")
			rect(c,pos-3,27,6,2,"e5e9ce")
		var corner=22.0+fold*72.0
		var tip=Vector2(w-22,h-25)
		c.draw_colored_polygon(PackedVector2Array([tip,tip-Vector2(corner,0),tip-Vector2(0,corner)]),Color("d0b982"))
		c.draw_line(tip-Vector2(corner,0),tip-Vector2(0,corner),Color("b69a61"),2)
	elif mode=="screen":
		rect(c,7,6,w-14,6,"f5edd3")
		rect(c,8,h-14,w-16,9,"8d8778")
		rect(c,17,20,w-34,h-50,"5e625b")
		rect(c,21,24,w-42,h-58,"112b32")
		for x in range(48,196,9): rect(c,x,h-25,5,9,"4e544f")
		rect(c,w-106,h-26,25,10,"385553")
		rect(c,w-102,h-24,17,6,"70ecad")
		rect(c,w-70,h-27,32,14,"746c5e")
		rect(c,w-68,h-26,27,9,"ece3cc")
	elif mode=="ticket":
		rect(c,6,6,w-12,h-12,"fffbea")
		for x in [7,w-29]:
			rect(c,x,7,22,h-14,"d5e7e6")
			for y in range(22,int(h)-12,28):
				rect(c,x+5,y-5,12,12,"95a7ac")
				rect(c,x+6,y-4,10,9,"374957")
		for y in range(18,int(h)-12,16):
			for x in [29,w-31]: rect(c,x,y,2,8,"859caa")
		for y in range(114,int(h)-20,62): rect(c,32,y,w-64,30,"e5f0da")
	elif mode in ["hazard","steel","terminal"]:
		var paint="d9a23f" if mode=="hazard" else ("526f7c" if mode=="terminal" else "767e79")
		rect(c,6,6,w-12,h-12,paint)
		rect(c,19,23,w-38,h-46,"293337")
		rect(c,22,26,w-44,h-52,"fff8e4" if mode=="hazard" else "ecf4ef")
		for y in [10,h-21]:
			for x in [12,w-24]:
				rect(c,x,y,12,12,"233941")
				rect(c,x+1,y,9,9,"dcdacd")
				rect(c,x+2,y+4,7,2,"52626b")
			if mode=="hazard":
				for x in range(38,int(w)-55,34):
					for i in 12: rect(c,x+i,y+i,16,1,"2a302e")
			elif mode=="steel":
				for x in range(45,198,11): rect(c,x,y,6,11,"333b37")
				rect(c,w-170,y,120,10,"bc7035")
			else:
				for i in 3: rect(c,44+20*i,y,12,10,["97f6c9","fff0ac","243642"][i])
				for x in range(int(w)-177,int(w)-40,8): rect(c,x,y,4,10,"233645")
	elif mode=="ledger":
		for x in range(16,int(w)-10,94): rect(c,x,12,1,h-24,"b8cfc3")
		for y in range(16,int(h)-14,30): rect(c,12,y,w-24,1,"b8cfc3")

func page_number() -> void:
	var c=host.people_panel
	c.draw_string(UiTheme.heading_font(),Vector2(41,52),sheet_label,HORIZONTAL_ALIGNMENT_LEFT,-1,20,UiTheme.INK)
	c.draw_string(UiTheme.heading_font(),Vector2(c.size.x-249,52),L.t("Crew").to_upper(),HORIZONTAL_ALIGNMENT_RIGHT,200,20,UiTheme.INK)

func flip_sheet() -> void:
	if not host.people_panel.visible: return
	host.workshop_audio.turn_page()
	if page_turn!=null: page_turn.kill()
	fold=0
	if host.reduced_motion:
		host.people_panel.queue_redraw()
		return
	page_turn=create_tween()
	page_turn.tween_method(func(f: float):
		fold=sin(PI*f)
		host.people_panel.queue_redraw(),0.0,1.0,0.23)

func cell(parent: Control,title: String,fill: String,ink: String,right: bool=false) -> Label:
	var field=note(parent,title,Color(fill))
	field.add_theme_color_override("font_color",Color(ink))
	var style=UiTheme.panel_style(Color(fill),0,Color("a3b8ac") if surface_kind=="ledger" else Color(fill),1,0)
	style.set_content_margin_all(7)
	field.add_theme_stylebox_override("normal",style)
	field.size_flags_vertical=Control.SIZE_EXPAND_FILL
	field.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	if right: field.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	return field

func accounts(titles: Array,pages: Array) -> void:
	if pages.is_empty(): return
	tab_buttons.clear()
	ledger_pages=pages
	var tabs=HBoxContainer.new()
	briefing.add_child(tabs)
	for i in titles.size():
		var b=Button.new()
		b.text=titles[i]
		b.toggle_mode=true
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.y=54
		b.add_theme_stylebox_override("normal",UiTheme.panel_style(Color("dde9e1"),3,Color("78968e"),1,0))
		b.add_theme_stylebox_override("pressed",UiTheme.panel_style(Color("194f42"),3,Color("194f42"),1,0))
		b.add_theme_color_override("font_pressed_color",UiTheme.CREAM)
		b.add_theme_color_override("font_hover_pressed_color",UiTheme.CREAM)
		b.add_theme_stylebox_override("hover_pressed",b.get_theme_stylebox("pressed"))
		b.pressed.connect(select_account.bind(i))
		tab_buttons.append(b)
		tabs.add_child(b)
	ledger_body=VBoxContainer.new()
	ledger_body.add_theme_constant_override("separation",0)
	briefing.add_child(ledger_body)
	briefing.show()
	select_account(0)

func select_account(idx: int) -> void:
	for i in tab_buttons.size(): tab_buttons[i].set_pressed_no_signal(i==idx)
	empty_panel(ledger_body)
	var lines: Array=ledger_pages[idx]
	for i in lines.size():
		var record: Array=lines[i]
		var row=HBoxContainer.new()
		row.add_theme_constant_override("separation",0)
		ledger_body.add_child(row)
		var tint="d6eadc" if record.size()>2 and record[2] else ("fcfffa" if i%2==0 else "eef5ef")
		var index=cell(row,str(i+1),"c6d8d2","295044",true)
		index.size_flags_horizontal=Control.SIZE_FILL
		index.custom_minimum_size.x=60
		var title=cell(row,str(record[0]),tint,"193b31")
		title.size_flags_stretch_ratio=2.0
		var value=cell(row,str(record[1]),tint,"923c29" if str(record[1]).contains("-") else "17392f",true)
		if record.size()>2 and record[2]: value.add_theme_font_override("font",UiTheme.heading_font())
	host.report_scroll.scroll_vertical=0

static func finance_level(workers: int,machines: int,budgets: int,standards: int,office: bool=false) -> int:
	var scaled=workers>=6 or machines>=5
	if (office or scaled) and budgets>0 and standards>0: return 2
	return 1 if office or scaled or budgets>0 or standards>0 else 0

func statements_card(report: Dictionary,week: int) -> void:
	var state: Dictionary=host.model.s
	var workers=state.workers.filter(func(w): return not w.has("departed")).size()
	var budgets=state.get("budget_book",{}).get("months",[]).size()
	var standards=state.get("standard_costs",{}).get("orders",[]).size()
	var sites=state.stations.size()
	var office=state.get("site_items",[]).any(func(item): return item.id in ["r04","r05"])
	var tier=finance_level(workers,sites,budgets,standards,office)
	var rail=HBoxContainer.new()
	briefing.add_child(rail)
	var titles=["Workshop books","Business accounts","Production accounts"]
	var head=cell(rail,L.t(titles[tier]).to_upper()+("\n" if tier==2 else "   /   ")+L.t("Crew")+" "+str(workers)+"   /   "+L.t("Machines")+" "+str(sites),["775233","215b54","243955"][tier],"fff5cd")
	head.add_theme_font_override("font",UiTheme.heading_font())
	head.size_flags_stretch_ratio=2
	head.tooltip_text=L.t("Expand to six staff or five machines, or build a planning or manager office. Set a budget and freeze an order standard for production accounts.")
	var desk=host.finance_surface
	var jumps=[[["Set budget",desk.show_budget]],[["Budget against actual",desk.show_budget],["Standard costs",desk.show_standard]],[["Budget against actual",desk.show_budget],["Standard costs",desk.show_standard],["Activity costing",desk.show_activity]]][tier]
	for jump in jumps:
		var link=Button.new()
		link.text=L.t(jump[0])
		link.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		link.pressed.connect(jump[1])
		rail.add_child(link)
	var a=report.income
	var b=report.balance
	var f=report.cash_flow
	var profit=[[L.t("Revenue"),a.revenue],[L.t("Cost of sales"),-a.cost_of_sales],[L.t("Gross profit"),a.gross_profit,true]]
	for pair in [["wages","Wages"],["materials","Materials"],["upkeep","Upkeep"],["carrying","Carrying cost"],["site_items","Site items"],["interest","Interest"]]:
		if a.expenses[pair[0]]!=0: profit.append([L.t(pair[1]),-a.expenses[pair[0]]])
	profit.append_array([[L.t("Depreciation"),-a.depreciation],[L.t("Profit"),a.profit,true]])
	var position=[[L.t("Cash"),b.assets.cash],[L.t("Receivables"),b.assets.receivables],[L.t("Raw materials"),b.assets.raw_inventory],[L.t("Work in progress"),b.assets.wip],[L.t("Finished goods"),b.assets.finished_goods],[L.t("Equipment, net"),b.assets.equipment],[L.t("Total assets"),b.total_assets,true],[L.t("Payables"),b.liabilities.payables],[L.t("Loans"),b.liabilities.loans],[L.t("Owner contributions"),b.equity.contributed],[L.t("Retained profit"),b.equity.retained],[L.t("Total liabilities and equity"),b.total_claims,true]]
	var flow=[[L.t("Opening cash"),f.opening],[L.t("Operating"),f.operating],[L.t("Investing"),f.investing],[L.t("Financing"),f.financing],[L.t("Net change"),f.net,true],[L.t("Closing cash"),f.closing,true]]
	for page in [profit,position,flow]:
		for entry in page: entry[1]=L.money_cents(float(entry[1])/100.0)
	var summary=HBoxContainer.new()
	briefing.add_child(summary)
	var owed=L.t("Awaiting payment" if tier==0 else "Receivables")
	for item in [[L.t("Profit"),a.profit],[owed,b.assets.receivables],[L.t("Closing cash"),f.closing]]:
		cell(summary,item[0]+"  "+L.money_cents(float(item[1])/100.0),"d6e7e3","153635")
	if tier==2:
		cell(briefing,L.t("Work in progress")+"  "+L.money_cents(float(b.assets.wip)/100.0)+"    /    "+L.t("Finished goods")+"  "+L.money_cents(float(b.assets.finished_goods)/100.0)+"    /    "+L.t("Standard costs")+"  "+str(standards),"263f58","c8f1ff")
	cell(briefing,L.f("Week %d",week+1)+"   /   "+L.t("The three statements agree: assets equal liabilities plus equity, and cash flow ends at the cash balance." if report.agrees else "The statements do not agree. Check the journal."),"edf4eb","23483b")
	accounts([L.t("INCOME STATEMENT"),L.t("BALANCE SHEET"),L.t("CASH FLOW")],[profit,position,flow])
	if tier<2:
		cell(briefing,head.tooltip_text,"f8edd0","47381f")
		if not office and workers<6 and sites<5:
			var build=Button.new()
			build.text=L.t("Rooms & work areas")
			build.pressed.connect(func():
				host.report_panel.hide()
				host.open_build_catalogue("site:rooms"))
			briefing.add_child(build)

## V12: the chart a page is named after, above its list and text; `missing` says why there is none yet, `next` what the chart tells the player to do.
func add_chart(chart, missing: String="", next: String="") -> void:
	if chart!=null:
		briefing.add_child(chart)
		if not next.is_empty(): note(briefing,next,UiTheme.CREAM)
	else: note(briefing,missing,UiTheme.BUTTER_TINT).set_meta("no_chart",true)
	briefing.show()
	layout_panel(host.report_panel)

func desk_snapshot(pairs: Array) -> void:
	var row=HBoxContainer.new()
	row.name="DeskSnapshot"
	briefing.add_child(row)
	for pair in pairs:
		var col=VBoxContainer.new()
		col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation",0)
		row.add_child(col)
		cell(col,str(pair[0]),"254742","ffffff")
		var figure=cell(col,str(pair[1]),"ffdfaa" if pair[2] else "d9ede6","143831")
		figure.add_theme_font_override("font",UiTheme.heading_font())
		figure.set_meta("lead",DESK_FIGURE)
	briefing.show()

func cash_card() -> void:
	var x: Dictionary=host.model.cash_outlook()
	if x.is_empty(): return
	var rows=[[L.t("Opening cash"),L.money_cents(x.opening)],[L.t("Invoices due"),L.money_cents(x.collections)],[L.t("Wages"),L.money_cents(-x.payroll)],[L.t("Carrying cost"),L.money_cents(-x.carrying)],[L.t("Projected close"),L.money_cents(x.close),true],[L.f("Lowest balance · minute %d",x.low_minute),L.money_cents(x.low),true]]
	rows.push_front(rows.pop_back())
	var invoices=[]
	for event in x.events:
		invoices.append([L.f("Minute %d",event.minute)+"   "+L.t("Next shift or later" if event.minute>x.end else "Invoices due"),L.money_cents(event.amount)])
	invoices.append([L.t("Invoices due after close"),L.money_cents(x.after_shift),true])
	var periods=preload("res://game/sim/cash_outlook.gd").ageing(host.model)
	var aging=[]
	for band in periods: aging.append([L.t(band.label)+"   ("+str(band.count)+")",L.money_cents(band.amount)])
	if aging.is_empty(): aging.append([L.t("Receivables"),L.money_cents(0)])
	accounts([L.t("Cash projection"),L.t("Invoice due dates"),L.t("Receivables by age")],[rows,invoices,aging])
	cell(briefing,L.t("Assumes the current crew and payment on booked due dates. Excludes purchases, servicing and future orders."),"fff0c5","463f2b")

func budget_card(data: Dictionary) -> void:
	if data.status=="no_budget": return
	var grid=GridContainer.new()
	grid.columns=4
	briefing.add_child(grid)
	for key in ["Account","Budget","Actual","Variance"]: cell(grid,L.t(key),"265d4e","fff8e9")
	for r in data.rows+[{"account":"Total","budget_cents":data.budget_cents,"actual_cents":data.actual_cents,"variance_cents":data.variance_cents}]:
		cell(grid,L.dynamic(str(r.account)),"e4eee7","163a30")
		for key in ["budget_cents","actual_cents","variance_cents"]:
			cell(grid,L.money_cents(float(r[key])/100.0),"fafcf5","903b26" if key=="variance_cents" and r[key]>0 else "17382b",true)
	cell(briefing,L.t("Positive variance means overspend."),"fff0c5","463f2b")
	briefing.show()

## The same saved evidence drives the employee's words and the career view.
static func employee_voice(model, person: Dictionary) -> String:
	var state: Dictionary=person.get("wellbeing",{})
	# Before the first tick (or immediately after hiring), project the exact
	# roster defaults without letting a conversation mutate a save or ghost.
	if state.is_empty() and CrewMemory.enabled(model):
		for slot in model.s.workers.size():
			if is_same(model.s.workers[slot],person):
				state=CrewMemory.default_record(person.name,slot)
				break
	if state.is_empty(): return L.t("No open shortages, queues or rework to flag in my area.")
	if person.has("departed"): return L.t("Left the company")
	var notice: Dictionary=state.get("notice",{})
	if notice.get("deferred",false): return L.t("I need to see that happen before I change my mind.")
	if notice.has("commitment"):
		return L.t("We agreed on a lighter load. How will we cover my work?") if notice.commitment=="rest" else L.t("We agreed to work on my goal this shift.")
	if state.get("request",{}).get("status","")=="pending":
		var question:=L.t("Have you had a chance to look at my time off?")
		var review: Dictionary=state.get("last_review",{})
		if "retention commitment kept" in review.get("reasons",[]) and int(review.shift)+1==int(model.s.business.shift):
			return L.t("You followed through. That's why I stayed.")+" "+question
		return question
	if notice.is_empty() and int(state.get("fatigue",0))>=CrewMemory.TIRED: return L.t("I need a break before the next batch.")
	if notice.is_empty() and CrewMemory.last_decision(state)=="ignored": return L.t("I never heard back about my time off. What will change?")
	if not notice.is_empty(): return L.t("I have handed in my notice. If something changes, I will think again.")
	var history: Array=state.get("career",[])
	if not history.is_empty():
		var last: Dictionary=history.back()
		if int(last.shift)+1>=int(model.s.business.shift):
			match last.event:
				"kept": return L.t("You followed through. That's why I stayed.")
				"qualified": return L.f("I've qualified for %s. Can I take the next batch?",L.t(model.TYPES[int(last.kind)]))
				"coached": return L.f("I showed %s the process. Can we check how they're getting on?",model.s.workers[int(last.peer)].name)
				"partner": return L.f("%s and I have worked out a good handover.",model.s.workers[int(last.peer)].name)
				"lead": return L.t("I'm covering the team. Which order comes first?")
	if state.get("served",false): return L.t("I got to work on my goal today.")
	match state.get("ambition","steady"):
		"mentor": return L.t("Who could use a hand learning my job?")
		"broaden": return L.t("Could I learn another process this shift?")
		"priorities": return L.t("Which order should I put first if the queue grows?")
		"steady": return L.t("I'd like to keep this rhythm going.")
	return L.f("Can I take more %s work today?",L.t(model.TYPES[int(str(state.ambition).get_slice(":",1))]))


static func milestone(model, entry: Dictionary) -> String:
	var skill: String=L.t(model.TYPES[int(entry.kind)]) if int(entry.kind)>=0 else ""
	var peer: String=model.s.workers[int(entry.peer)].name if int(entry.peer)>=0 else ""
	match entry.event:
		"qualified": return L.f("Qualified for %s",skill)
		"coached": return L.f("Coached %s in %s",[peer,skill])
		"lead": return L.t("First shift as team lead")
		"partner": return L.f("Established a handover routine with %s",peer)
		"kept": return L.t("Manager kept the agreement. Notice withdrawn.")
		"broken": return L.t("Manager missed the agreed change.")
		"approved": return L.t("Time off approved")
		"declined": return L.t("Time off declined")
	return L.t("Time off request went unanswered")


func bubble_tail(label: Label) -> void:
	var y=label.size.y*0.5
	label.draw_colored_polygon(PackedVector2Array([Vector2(2,y-11),Vector2(-17,y+6),Vector2(2,y+10)]),UiTheme.INK)
	label.draw_colored_polygon(PackedVector2Array([Vector2(3,y-8),Vector2(-12,y+5),Vector2(3,y+7)]),UiTheme.CREAM)

func conversation_card(person: Dictionary, practice: String="") -> void:
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",24)
	briefing.add_child(row)
	var portrait_card=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
	portrait_card.present(person)
	row.add_child(portrait_card)
	var speech=VBoxContainer.new()
	speech.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	row.add_child(speech)
	var role=L.department_name(host.hud.worker_department(person))
	var state=L.dynamic(preload("res://game/sim/people.gd").status(host.model,person))
	var nameplate=note(speech,str(person.name)+"   /   "+role+"   /   "+state,UiTheme.BUTTER_TINT)
	nameplate.add_theme_font_override("font",UiTheme.heading_font())
	var evidence=preload("res://game/sim/people.gd").evidence_orders(host.model,person)
	var leaving: String=Farewell.notice_line(host.model,person)
	if not leaving.is_empty():
		var first: Label=note(briefing,leaving,UiTheme.WARN_TINT)
		first.name="NoticeFirst"
		first.add_theme_font_override("font",UiTheme.heading_font())
		briefing.move_child(first,0)
	var phrase=employee_voice(host.model,person) if evidence.is_empty() or not leaving.is_empty() else L.f("I have %d orders to flag. Can we check them together?",evidence.size())
	# Current operational evidence and personal commitments take precedence
	# over historical feedback. The complete assessment stays in the notes.
	var health: Dictionary=person.get("wellbeing",{})
	var urgent: bool=health.has("notice") or health.get("request",{}).get("status","")=="pending" or int(health.get("fatigue",0))>=CrewMemory.TIRED
	if evidence.is_empty() and not urgent and not practice.is_empty() and (person.has("practice") or person.has("practice_learner") or health.is_empty()):
		phrase=practice
	var words=note(speech,phrase,UiTheme.CREAM)
	var bubble=UiTheme.panel_style(UiTheme.CREAM,19,UiTheme.INK,3,3)
	bubble.set_content_margin_all(15)
	words.add_theme_stylebox_override("normal",bubble)
	words.draw.connect(bubble_tail.bind(words))
	var context=host.hud.worker_status_lines(person)
	var bio=L.t(str(person.get("note","")))
	if not bio.is_empty(): context.insert(0,bio)
	if not context.is_empty(): note(speech,"   ·   ".join(context),UiTheme.TEAL_TINT)
	briefing.show()

func training_card(person: Dictionary,options: Array,trials: Array) -> void:
	var banner=cell(briefing,L.t("Preview only")+"   /   "+str(person.name)+"   /   "+L.t(options[0].process),"16434a","bbffe2")
	banner.add_theme_font_override("font",UiTheme.heading_font())
	var table=GridContainer.new()
	table.columns=4
	table.add_theme_constant_override("h_separation",3)
	table.add_theme_constant_override("v_separation",3)
	briefing.add_child(table)
	var output=cell(briefing,"","11333d","fbf0be")
	var buttons: Array[Button]=[]
	var titles=["Paid training","Supervised practice","Defer"]
	for item in ["Training route","Cost","Time away from work","Qualification"]:
		var heading=cell(table,L.t(item),"84d3b6","133139")
		heading.add_theme_font_override("font",UiTheme.heading_font())
	for i in options.size():
		var data: Dictionary=options[i]
		var colour="173e48" if i%2==0 else "214e58"
		var b=Button.new()
		b.text="%02d   "%(i+1)+L.t(titles[i])
		b.toggle_mode=true
		b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=44
		b.add_theme_stylebox_override("normal",UiTheme.panel_style(Color("28505c"),4,Color("58979b"),2,0))
		b.add_theme_color_override("font_color",Color("dcf4f2"))
		for key in ["pressed","hover_pressed"]:
			b.add_theme_stylebox_override(key,UiTheme.panel_style(Color("ffce78"),4,Color("fff3c2"),2,0))
			b.add_theme_color_override("font_"+key+"_color",Color("11333d"))
		table.add_child(b)
		buttons.append(b)
		b.pressed.connect(preview_training.bind(i,options,trials,buttons,output))
		var gains: bool=int(data.qualified_in)>=0
		var learner: int=maxi(0,int(data.qualified_in))
		cell(table,L.money(int(data.course_cost)+int(data.wage_cost))+"\n"+L.f("Fee %s + wages %s",[L.money(int(data.course_cost)),L.money(int(data.wage_cost))]),colour,"fff1d4",true)
		cell(table,L.f("%s learner · %s mentors",[L.duration(learner),L.duration(int(data.lost_minutes)-learner)]),colour,"cef1e8")
		var result: String=L.t("no new skill yet")
		if gains: result=L.f("%s after %s and a sign-off" if data.option=="practice" else "%s after %s",[L.t(data.process),L.duration(learner)])
		cell(table,result,colour,"8ff4af" if gains else "e2e8eb")
	preview_training(0,options,trials,buttons,output)
	briefing.show()

func preview_training(idx: int,options: Array,trials: Array,buttons: Array[Button],output: Label) -> void:
	for i in buttons.size(): buttons[i].set_pressed_no_signal(idx==i)
	var trial: Dictionary=trials[idx]
	var deliveries=L.f("%d of %d on time",[trial.on_time,trial.completed]) if trial.completed else L.t("No deliveries in trial")
	var message=L.t("No changes made. Choose training from the crew sheet.") if trial.started else L.dynamic(trial.message)
	output.text=L.f("Next %s: %s",[L.duration(60),deliveries])+"    /    "+L.f("Your cash falls by the fee, %s. The wages are paid whether or not anybody trains.",L.money(int(options[idx].course_cost)))+"\n"+message

func order_card(job: Dictionary) -> void:
	var row=HBoxContainer.new()
	briefing.add_child(row)
	var ticket=note(row,"#%02d   "%(int(job.id)+1)+L.job(job.name),UiTheme.BUTTER_TINT)
	ticket.add_theme_font_override("font",UiTheme.heading_font())
	note(row,L.dynamic(job.status),UiTheme.TEAL_TINT)
	var minutes: int=job.due-host.model.s.minute
	if job.status=="Delivered":
		var delta=int(job.finished)-int(job.due)
		note(row,L.t("Late" if delta>0 else "On time")+"  (%+d min)"%delta,UiTheme.WARN_TINT if delta>0 else UiTheme.TEAL_TINT)
	else: note(row,L.f("Due in %s",L.duration(minutes)) if minutes>=0 else L.f("Overdue by %s",L.duration(-minutes)),UiTheme.WARN_TINT if minutes<0 else UiTheme.CREAM)
	var route: Array=job.get("route",[])
	if not route.is_empty():
		var strip=GridContainer.new()
		strip.columns=mini(4,route.size())
		briefing.add_child(strip)
		for i in route.size():
			var current=i==int(job.get("route_index",0)) and job.status!="Delivered"
			var done=i<int(job.get("route_index",0)) or job.status=="Delivered"
			var prefix="> " if current else ("+ " if done else "  ")
			var op=L.t(preload("res://game/sim/simulation.gd").TYPES[int(route[i])])
			cell(strip,prefix+"%02d   "%(i+1)+op,"274c68" if current else ("c0e7d3" if done else "e1ecf1"),"ffffff" if current else "253c45")
	var settlement: String=host.report_dialogs.order_settlement(job)
	var detail: String=L.dynamic(host.model.reason(job))
	if not settlement.is_empty(): detail=settlement+"    /    "+detail
	note(briefing,detail,UiTheme.CREAM)
	briefing.show()

var profile: VBoxContainer
var profile_switch: Button
var story: VBoxContainer
var crew_home: Control
var report_home: Control
var short_message=false
var directory=false
var other_floor=false # the page plays a business of its own, so the clock, cash and orders of the player's floor are hidden
var selected_person: Dictionary={}
## T-021: a lesson is a page of its own, so the player's floor is covered while one is open.
const LESSONS=["CASE FILES","CASE FILE","METHOD MODULES","ROLE DAYS","HAZARD LESSONS","HAZARD LESSON"]
var lesson=false
var backdrop: ColorRect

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
	if profile_switch.has_focus() or active: flip_sheet()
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
		facts.append(L.f("Last review · mood %+d",int(review.change))+"   "+", ".join(review.reasons.map(func(reason): return L.dynamic(reason))))
	var career: Array=record.get("career",[])
	if not career.is_empty():
		note(profile,L.t("Career and commitments"),UiTheme.BUTTER_TINT)
		var earlier:=VBoxContainer.new()
		for pos in range(career.size()-1,-1,-1):
			var entry: Dictionary=career[pos]
			var tint: Color=UiTheme.WARN_TINT if entry.event in ["ignored","broken"] else UiTheme.TEAL_TINT
			var parent:=profile if pos>=career.size()-3 else earlier
			note(parent,L.f("Shift %d",[int(entry.shift)])+"    /    "+milestone(model,entry),tint)
		if earlier.get_child_count()>0:
			var toggle:=CheckButton.new()
			toggle.text=L.f("Show %d earlier entries",earlier.get_child_count())
			toggle.toggled.connect(earlier.set_visible)
			profile.add_child(toggle)
			earlier.hide()
			profile.add_child(earlier)
		else: earlier.free()
	var colleagues=PackedStringArray()
	var index: int=host.people_roster.selected
	for j in model.s.workers.size():
		if j==index: continue
		if preload("res://game/sim/crew_wellbeing.gd").rapport(model,index,j)>0: colleagues.append(str(model.s.workers[j].name))
	if not colleagues.is_empty(): facts.append(L.t("Working rapport")+"   "+", ".join(colleagues))
	if not facts.is_empty(): note(profile,"\n".join(facts),UiTheme.CREAM)
	var licences: Array=worker.get("licences",[]).map(func(key): return L.t(str(key)))
	note(profile,L.f("Wage %s/h · %s",[model.dollars(roundi(60.0*model.worker_wage(worker))),L.f("Licences: %s",", ".join(licences)) if not licences.is_empty() else L.t("No licences")]))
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
	closing.visible=not active and closing.get_child_count()>0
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
		var timing=note(row,L.f("Minute %d · due minute %d",[int(job.finished),int(job.due)])+"   /   "+L.t("Late" if late else "On time"),UiTheme.WARN_TINT if late else UiTheme.TEAL_TINT)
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
	action_grid.add_theme_constant_override("v_separation",10)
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
		var tile=UiTheme.panel_style(tint,6,UiTheme.INK,1,1)
		tile.border_width_left=9
		tile.border_color=Color("327975" if i<3 else ("884969" if i<6 else "be732c"))
		tile.set_content_margin_all(10)
		button.add_theme_stylebox_override("normal",tile)
	if actions.size()==8:
		for i in [3,5,2,0,1,4,7,6]: action_grid.move_child(actions[i],-1)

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
	portrait.custom_minimum_size=Vector2(100,100)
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
	if host.people_panel.visible and last_employee>=0 and last_employee!=host.people_roster.selected: flip_sheet()
	last_employee=host.people_roster.selected
	sheet_label=L.t("Staff file")+"   %02d / %02d" % [last_employee+1,host.people_roster.item_count]
	host.people_panel.queue_redraw()
	profile_switch.text=L.t("Actions" if profile_switch.button_pressed else "Skills & goals")
	if profile!=null and profile.visible:
		render_profile()
		crew_scroll.scroll_vertical=0
	portrait.present(person)
	host.people_roster.text=str(person.name)
	host.people_roster.tooltip_text=L.dynamic(preload("res://game/sim/people.gd").status(host.model,person))+L.dynamic(preload("res://game/sim/crew_wellbeing.gd").badge(host.model,person))
	skills=L.department_name(host.hud.worker_department(person))+"   /   "+skills
	skills_line.text=host.people_roster.tooltip_text+"   /   "+skills
	skills_line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var health: Dictionary=person.get("wellbeing",{})
	if health.has("ambition"):
		var aim=preload("res://game/sim/crew_wellbeing.gd").ambition_text(host.model,str(health.ambition))
		skills_line.text+="\n"+L.f("Ambition · %s.",L.dynamic(aim))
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
var report_lead: String="" # the opening line of the report text that the page already shows above it
var report_totals: Container
var comparison: VBoxContainer
## The last thing of a finished shift, under the figures and the whole text: a place to stop (natural_stop.gd).
var closing: VBoxContainer
const Summary=preload("res://game/ui/shift_summary.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const DecisionMomentUi=preload("res://game/ui/decision_moment_ui.gd")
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
	host.people_panel.draw.connect(draw_back.bind(host.people_panel))
	host.report_panel.draw.connect(draw_back.bind(host.report_panel))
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
	primary_action.theme_type_variation="AccentButton"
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
	inventory_header.theme_type_variation="RibbonLabel"
	inventory_header.remove_theme_color_override("font_color")
	var business_content: Control=host.business_scroll.get_child(0)
	apply_surface(host.business_panel,"322a22","b58960")
	var business_header=make_header(business_content,1)
	business_header.text="BUSINESS"
	var crew_content: Control=host.people_panel.get_child(0)
	furniture(host.people_panel,"paper")
	host.people_panel.draw.connect(page_number)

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
	closing=VBoxContainer.new()
	closing.name="Closing"
	report_body.add_child(closing)
	closing.hide()
	inventory_scroll=wrap_panel_content(host.inventory_panel)
	crew_scroll=wrap_panel_content(host.people_panel)
	for scroller in [host.report_scroll,host.business_scroll,inventory_scroll,crew_scroll]:
		scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroller.custom_minimum_size=Vector2.ZERO
	for panel in panels():
		panel.custom_minimum_size=Vector2.ZERO
		panel.visibility_changed.connect(visibility_changed.bind(panel))
	# #42: the other floor panels need the same Tab loop; the floor's closed Tab chain never leads back into them.
	for panel in [host.help_panel,host.save_panel,host.product_panel,host.experiment_panel,host.debrief_board]:
		panel.visibility_changed.connect(loop_focus.bind(panel,true))
	host.debrief_board.full_button.pressed.connect(loop_focus.bind(host.debrief_board,false))
	host.debrief_board.turned.connect(loop_focus.bind(host.debrief_board,false))
	# A guide page replaces its term buttons and enables or disables Previous and Next, so its loop is rebuilt.
	for turn in host.help_panel.find_child("GuidePages",true,false).get_children():
		turn.pressed.connect(loop_focus.bind(host.help_panel,false))
	# Wrapped text knows its height only once it has a width, so the page is fitted again when its content settles.
	for part in [host.report_scroll.get_child(0),report_content]: part.minimum_size_changed.connect(fit_report,CONNECT_DEFERRED)
	host.report_text.resized.connect(skip_lead)
	host.report_text.minimum_size_changed.connect(skip_lead)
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
		corner_close(pair[0])
		if not pair[0] in [host.report_panel,host.people_panel]: continue
		var line=Label.new()
		line.name="ResultLine"
		line.add_theme_color_override("font_color",UiTheme.INK)
		line.hide()
		back.add_sibling(line)
		back.get_parent().move_child(line,back.get_index())
		pair[0].visibility_changed.connect(line.hide)
		result_lines[pair[0]]=line
	seat_primary()

## G-193: whatever a panel is made of, its close button sits on the top right corner and leads straight to the floor; Back
## at the bottom left goes one page back. The holder fills the panel without taking room; the button stands half outside it.
func corner_close(panel: PanelContainer) -> void:
	var holder=Control.new()
	holder.name="CloseHolder"
	holder.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_child(holder)
	var close=Button.new()
	close.name="PanelClose"
	close.icon=preload("res://game/ui/floor_hud.gd").hud_icon("Close",20)
	close.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
	close.size=Vector2.ONE*UiTheme.TARGET
	for state in ["normal","hover","pressed"]:
		var round_box: StyleBoxFlat=UiTheme.button_style(UiTheme.CREAM,state,UiTheme.TARGET/2)
		round_box.set_content_margin_all(4)
		close.add_theme_stylebox_override(state,round_box)
	# In English: the engine shows both in the language of the moment, also when it changes while the panel is open.
	close.tooltip_text="Close"
	close.accessibility_name="Close"
	close.pressed.connect(func(): host.inspector_history.leave(host,panel))
	holder.add_child(close)
	var place=func():
		var scale_in: Vector2=holder.get_global_transform().get_scale()
		var corner: Vector2=panel.global_position+Vector2(panel.size.x,0)*scale_in-close.size*scale_in*0.6
		# A panel at the edge of the window keeps the whole button on the screen.
		var limit: Vector2=host.ui.global_position+host.ui.size*host.ui.get_global_transform().get_scale()-close.size*scale_in
		close.global_position=corner.clamp(host.ui.global_position,limit)
	holder.resized.connect(place)
	panel.item_rect_changed.connect(place,CONNECT_DEFERRED)
	panel.visibility_changed.connect(place,CONNECT_DEFERRED)

## The report's main action stands at the bottom right, on the line of Back.
func seat_primary() -> void:
	var foot=HBoxContainer.new()
	foot.name="ReportFoot"
	var frame: Node=host.report_back.get_parent()
	frame.add_child(foot)
	host.report_back.reparent(foot)
	var gap=Control.new()
	gap.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	gap.mouse_filter=Control.MOUSE_FILTER_IGNORE
	foot.add_child(gap)
	primary_action.reparent(foot)

func answering() -> bool:
	return result_lines.values().any(func(line): return line.visible)

## The floor's status line is hidden while the report or crew panel is open, so the answer to an action shows above
## that panel's Back button. An empty text clears it.
func show_result(text: String) -> void:
	for panel in result_lines:
		result_lines[panel].text=text
		result_lines[panel].visible=panel.visible and not text.is_empty()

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

## #62: a page's title is its header and its opening line is the note, so neither is printed again at the top of the text.
## The text itself keeps the line: only its drawing is skipped, by as many rows as the line wraps to.
func skip_lead() -> void:
	var text: Label=host.report_text
	var rows: int=0
	if not report_lead.is_empty() and text.text.begins_with(report_lead+"\n") and text.size.x>0.0:
		var font: Font=text.get_theme_font("font")
		var font_size: int=text.get_theme_font_size("font_size")
		var flags: int=TextServer.BREAK_MANDATORY|TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
		rows=roundi(font.get_multiline_string_size(report_lead,HORIZONTAL_ALIGNMENT_LEFT,text.size.x,font_size,-1,flags).y/font.get_height(font_size))
		for line in text.text.substr(report_lead.length()+1).split("\n"):
			if not line.strip_edges().is_empty(): break
			rows+=1
	if text.lines_skipped!=rows: text.lines_skipped=rows

## `line` without the page title it opens with: "PEOPLE DESK · shift 2" under the header PEOPLE DESK is "shift 2".
func without_title(line: String) -> String:
	var title: String=report_header.text.strip_edges()
	if title.is_empty() or not line.to_upper().begins_with(title.to_upper()): return line
	var rest: String=line.substr(title.length())
	return rest.trim_prefix(" · ").strip_edges() if rest.is_empty() or rest.begins_with(" · ") else line

## `desk` names the management desk a page belongs to: all its pages wear that desk's ribbon and paper.
func set_report_style(kind: String, desk: String="") -> void:
	clear_primary_action()
	report_lead=""
	host.report_text.set_meta("story",false)
	host.report_text.set_meta("links_first",false)
	host.report_text.lines_skipped=0
	empty_panel(briefing)
	briefing.hide()
	report_header.text=kind
	var paper: bool=kind=="SHIFT REPORT"
	short_message=false
	lesson=kind in LESSONS
	other_floor=lesson
	directory=kind in ["FINANCE DESK","PEOPLE DESK","SAFETY AND QUALITY DESK","OUTBOUND DESK","PRODUCTION DESK"]
	report_totals.visible=paper
	comparison.visible=paper
	empty_panel(closing)
	closing.hide()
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
	var family=report_family(kind if desk.is_empty() else desk)
	surface_kind="screen" if kind=="TRAINING OPTIONS" else ("paper" if kind=="CREW CLIPBOARD" else ("ledger" if family[0]=="245540" else ""))
	if kind in ["ORDER TRAVELER","COMPONENT TRAVELER","SHIFT REPORT","SHIFT HANDOVER","OVERNIGHT HANDOVER","SHIFT EVENT LOG"]: surface_kind="ticket"
	if kind in ["SAFETY CLIPBOARD","RISK REGISTER","HAZARDS AND EGRESS","SAFETY REPORTS"]: surface_kind="hazard"
	if kind in ["MAINTENANCE WORK ORDERS","MAINTENANCE BOARD","MACHINE BOARD"]: surface_kind="steel"
	if kind in ["DOCK TERMINAL","STOCK TERMINAL","SHIPPING TERMINAL"]: surface_kind="terminal"
	if kind in ["WORK CLIPBOARD","LOT INSPECTION","GEMBA WALK","FLOOR WALK"]: surface_kind="paper"
	if not desk.is_empty(): surface_kind="ledger" if desk=="FINANCE DESK" else ""
	tab_buttons.clear()
	ledger_pages=[]
	host.report_panel.queue_redraw()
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
		# Offered only where they work: a trial needs time left in the shift, a decision needs a trial, and a finished shift only has a moment marked earlier.
		if action.name=="RunExperiment": action.visible=can_export and not host.session_ended() and host.ghost!=null and host.model.s.has("supply")
		if action.name=="TryDifferentDecision": action.visible=can_export and (not host.session_ended() or FileAccess.file_exists(DecisionMomentUi.PATH))
		if action.name=="BackToPlan": action.visible=can_export and LayoutTest.on_floor(host.model)
		if action.name=="RecordExperiment": action.visible=can_export and host.ghost!=null and not host.experiment_result.is_empty()
	var terminal: bool=kind in ["STOCK TERMINAL","DOCK TERMINAL","SHIPPING TERMINAL"]
	if kind=="MAINTENANCE WORK ORDERS":
		var maintenance=preload("res://game/sim/maintenance.gd")
		var book: Dictionary=host.model.s.get(maintenance.KEY,{})
		var row=HBoxContainer.new()
		briefing.add_child(row)
		var broken=host.model.s.stations.filter(func(st): return st.get("broken",false)).size()
		cell(row,L.t("Machines")+"   /   "+str(host.model.s.stations.size()),"39494b","fffaf0")
		cell(row,L.t("Broken")+"   /   "+str(broken),"ffcf87" if broken else "c6e9d9","283737")
		cell(row,L.t("Spares")+"   /   "+str(host.model.s.get("supply",{}).get("spares",0)),"39494b","fffaf0")
		if book.is_empty():
			note(briefing,L.t("Work orders are not in use on this floor; machines are serviced from the machine drawer."),UiTheme.CREAM)
		else:
			for line in maintenance.order_lines(host.model).slice(0,3): note(briefing,L.dynamic(line),UiTheme.CREAM)
			if book.orders.is_empty(): note(briefing,L.t("No work orders yet."),UiTheme.CREAM)
		briefing.show()
	if kind in ["ORDER TRAVELER","COMPONENT TRAVELER"] and host.inspected_order>=0 and host.inspected_order<host.model.s.jobs.size(): order_card(host.model.s.jobs[host.inspected_order])
	if kind in ["CASH OUTLOOK","CASH FORECAST"]: cash_card()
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
	if surface_kind!="": furniture(host.report_panel,surface_kind)
	if surface_kind=="screen":
		band.bg_color=Color("0f2c36")
		band.border_color=Color("8beebe")
	report_header.add_theme_color_override("font_color",UiTheme.CREAM)
	host.report_text.add_theme_color_override("font_color",UiTheme.INK)

func clear_primary_action() -> void:
	for action in primary_action.pressed.get_connections():
		primary_action.pressed.disconnect(action.callable)
	primary_action.hide()
	host.report_replay.theme_type_variation="AccentButton"

## One action stands beside Back. A second one takes its place, and the first goes back into the list.
func pin_report_action(source: Button) -> void:
	for earlier in host.report_links.get_children(): if earlier is Button and primary_action.pressed.is_connected(earlier.pressed.emit): earlier.show()
	clear_primary_action()
	host.report_replay.theme_type_variation=""
	primary_action.text=source.text
	primary_action.icon=source.icon
	primary_action.tooltip_text=source.tooltip_text
	primary_action.accessibility_name=source.accessibility_name
	primary_action.custom_minimum_size=source.custom_minimum_size
	primary_action.pressed.connect(source.pressed.emit)
	source.hide()
	primary_action.show()

func format_work_dialog(dialog: ConfirmationDialog, body: VBoxContainer, feedback: Label) -> void:
	var pixels: Vector2=Vector2(UiTheme.window_pixels(host.get_window()))
	var scale: float=minf(pixels.x/DESIGN_SIZE.x,pixels.y/DESIGN_SIZE.y)
	var font_size: int=roundi((16.0+2.0*host.shell.floor_text_step())/clampf(scale,0.44,1.0))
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
	var totals=Insights.totals(host.model)
	var summary=cell(comparison,L.f("%d of %d promises kept  /  %d delivered late  /  %d still overdue",[on_time,totals.due,late,totals.overdue]),"184c46","fff4d4")
	summary.name="DispatchSummary"
	if host.model.shift_ended() and Insights.same_run(host.model,ghost): kind="empty" # nothing to compare
	if kind=="empty": ghost=null
	var clock_matches: bool=kind in ["snapshot","rerun"]
	if not clock_matches or (host.model.s.completed==0 and ghost.s.completed==0):
		if ghost!=null and not clock_matches:
			cell(comparison,L.t("No matching Ghost")+"   /   "+L.t("Your plan")+" %dm   /   "%host.model.s.minute+L.t("Ghost")+" %dm"%ghost.s.minute,"fff0c5","463f2b")
		ghost=null
	var scale: int=totals.due
	if ghost!=null: scale=maxi(scale,Insights.totals(ghost).due)
	if ghost!=null: outcome_line(L.t("Your plan"),on_time,scale,UiTheme.TEAL_DARK)
	if ghost!=null:
		outcome_line(L.t("Ghost"),ghost.on_time(),scale,Color("785f93"))

	var s: Dictionary=host.model.s
	var pairs: Array=[[str(on_time),L.t("On time")],[str(late),L.t("Delivered late") if ghost==null else L.f("Delivered late · Ghost %d",ghost.s.late)],[str(open_orders),L.t("Open")]]
	if ghost!=null:
		pairs.append([str(s.completed),L.f("Shipped · Ghost %d",ghost.s.completed)])
		pairs.append([L.signed_money(int(s.cash-ghost.s.cash)),L.t("Cash vs Ghost")])
	host.hud.set_figures(report_totals,pairs)


## The first thing to read on a finished shift: the result in one sentence, then its cause and one thing to try.
func shift_verdict(result: String, cause: String) -> void:
	if result.is_empty(): return
	var line=note(comparison,result,UiTheme.BUTTER_TINT)
	line.name="ShiftVerdict"
	line.add_theme_font_override("font",UiTheme.heading_font())
	line.add_theme_font_size_override("font_size",host.hud.figure_body+LEAD_SIZE)
	comparison.move_child(line,0)
	if cause.is_empty(): return
	var why=note(comparison,cause,UiTheme.WARN_TINT)
	why.name="ShiftCause"
	comparison.move_child(why,1)

func district_award() -> void:
	var win=cell(comparison,L.t("DISTRICT CONTRACT FULFILLED")+"    /    "+L.money(int(host.model.s.cash)),"ffce78","392912")
	win.name="DistrictAward"
	win.add_theme_font_override("font",UiTheme.heading_font())
	comparison.move_child(win,0)

## V10: every page has one thing to see first. The opening line is set larger; a page with a single thing to do shows it
## in orange; the ways back are quieter than the actions. Several choices get no favourite: that decision is the player's.
const LEAD_LENGTH=110
const LEAD_SIZE=6
const DESK_FIGURE=12
const WAYS_BACK=["Back","Return to ","Volver "]

static func way_back(link: Button) -> bool:
	return link.has_meta("way_back") or WAYS_BACK.any(func(start): return link.text.begins_with(start))

func mark_links() -> void:
	var actions: Array=[]
	for link in host.report_links.get_children():
		if not link is Button or link is OptionButton or link.is_queued_for_deletion(): continue
		if way_back(link): link.theme_type_variation="BackButton"
		elif link.visible:
			if link.theme_type_variation=="AccentButton": link.theme_type_variation=""
			actions.append(link)
	var led: bool=primary_action.visible or host.report_replay.visible
	if actions.size()==1 and not led and not actions[0].disabled and not actions[0].has_meta("navigates"):
		actions[0].theme_type_variation="AccentButton"

func open_report() -> void:
	# #1004: a page may be composed in plain English by the simulation, so another language is matched line by line here.
	host.report_text.text=L.show(host.report_text.text) if TranslationServer.get_locale()=="en" else L.dynamic(host.report_text.text)
	var led: bool=briefing.get_children().any(func(part): return not part is PageChart)
	if not led and not report_totals.visible and not host.report_text.text.strip_edges().is_empty():
		var first=host.report_text.text.split("\n",false)
		short_message=first.size()==1 and host.report_links.get_child_count()==0 and first[0].length()<250
		if host.report_links.get_child_count()>0:
			var opening: String=without_title(first[0])
			if opening.is_empty(): report_lead=first[0]
			elif opening.length()<=240 or not host.report_text.get_meta("story",false): # a story is on the page in full, so its long opening is not repeated
				var line: Label=note(briefing,opening.left(240)+("…" if opening.length()>240 else ""),UiTheme.CREAM)
				briefing.move_child(line,0)
				if opening.length()<=LEAD_LENGTH:
					line.set_meta("lead",LEAD_SIZE)
					line.add_theme_font_override("font",UiTheme.heading_font())
				briefing.show()
				if opening.length()<=240: report_lead=first[0]
	skip_lead()
	host.report_panel.show()
	cover_floor()
	layout_panel(host.report_panel)
	if is_instance_valid(host.floor_signals.notice): host.floor_signals.notice.hide()
	host.hud.sync()
	(primary_action if primary_action.is_visible_in_tree() else host.report_back).grab_focus() # G-200: the one right step first
	host.report_scroll.scroll_vertical=0
	reset_report_scroll.call_deferred()
	if not tab_buttons.is_empty() and not get_tree().process_frame.is_connected(focus_ledger):
		get_tree().process_frame.connect(focus_ledger,CONNECT_ONE_SHOT)

func cover_floor() -> void:
	if backdrop==null:
		backdrop=ColorRect.new()
		backdrop.name="LessonBackdrop"
		backdrop.color=UiTheme.SAND
		backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		host.ui.add_child(backdrop)
	backdrop.visible=lesson and host.report_panel.visible
	if not backdrop.visible: return
	host.ui.move_child(backdrop,-1) # above every part of the floor, just under the page
	host.ui.move_child(host.report_panel,-1)

func focus_ledger() -> void:
	if tab_buttons.is_empty(): return
	var first=tab_buttons[0]
	if is_instance_valid(first) and first.is_visible_in_tree() and first in tab_buttons:
		first.grab_focus()
		host.report_scroll.scroll_vertical=0

func reset_report_scroll() -> void:
	if not is_inside_tree(): return
	var focus=get_viewport().gui_get_focus_owner()
	if focus==null or not host.report_scroll.is_ancestor_of(focus):
		host.report_scroll.scroll_vertical=0

func wrap_panel_content(panel: PanelContainer) -> ScrollContainer:
	var content: VBoxContainer=panel.get_child(0)
	var scroller=ScrollContainer.new()
	scroller.follow_focus=true
	panel.add_child(scroller)
	content.reparent(scroller)
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return scroller

func panels() -> Array[PanelContainer]:
	return [host.report_panel,host.business_panel,host.inventory_panel,host.people_panel]

func layout_all() -> void:
	for panel in panels(): layout_panel(panel)
	place_board()

func place_board() -> void:
	if host.hud!=null: host.debrief_board.top=host.hud.strip_under+8.0
	# #62: the last step of a workshop talks at this board, so the bar with the time stays in view below it.
	var workshop: Node=host.get_node_or_null("WorkshopSession")
	host.debrief_board.bottom=0.0 if workshop==null or workshop.is_queued_for_deletion() else workshop.panel.get_global_rect().position.y-8.0
	if host.debrief_board.visible: host.debrief_board.place()

func layout_panel(panel: PanelContainer) -> void:
	if not is_inside_tree(): return
	var logical: Vector2=host.ui.size
	var pixels=Vector2(UiTheme.window_pixels(host.get_window()))
	if logical.x<=0 or logical.y<=0 or pixels.x<=0 or pixels.y<=0: return
	var canvas_scale=minf(pixels.x/DESIGN_SIZE.x,pixels.y/DESIGN_SIZE.y)
	var text_scale=clampf(1.0/maxf(canvas_scale,0.01),1.0,2.0)
	# V04: a phone held sideways is short, so its report takes the room beside the tool rail, down to the bottom edge.
	var phone: bool=UiTheme.phone_window(Vector2i(pixels))
	var phone_page: bool=phone and panel==host.report_panel and not short_message
	var font_extra: int=maxi(2*host.shell.floor_text_step(),UiTheme.menu_growth)
	size_content(panel,text_scale,font_extra)
	if panel==host.report_panel: mark_links()
	if panel==host.report_panel: host.report_links.add_theme_constant_override("v_separation",2 if phone_page else 4) # seven links of a list fit a phone held sideways
	var stamp: Button=report_header.get_node_or_null("ShiftStamp") if panel==host.report_panel and report_header!=null else null
	if stamp!=null:
		# #62: one line, widened to its words; a second line hung over the totals.
		stamp.autowrap_mode=TextServer.AUTOWRAP_OFF
		stamp.offset_left=minf(-350.0,-32.0-stamp.get_theme_stylebox("normal").get_minimum_size().x-stamp.get_theme_font("font").get_string_size(stamp.text,HORIZONTAL_ALIGNMENT_LEFT,-1,stamp.get_theme_font_size("font_size")).x)
	for label in [host.business_text,host.people_text,host.report_text]:
		if label!=null and panel.is_ancestor_of(label):
			label.add_theme_font_size_override("font_size",maxi(host.hud.figure_body,32) if font_extra>0 and pixels.x<=720 else (maxi(host.hud.figure_body,roundi((14+font_extra)*text_scale)) if phone else host.hud.figure_body))
	for row in panel.find_children("PanelLayout","BoxContainer",true,false):
		PanelLayout.fit(row,minf(logical.x-48.0,800.0*sqrt(text_scale)),font_extra>0 or text_scale>1.25)
		if panel==host.report_panel:
			host.report_links.columns=1
			if phone_page and report_totals.visible:
				report_totals.columns=clampi(report_totals.get_child_count(),2,5)
				host.report_links.columns=2
			# #62: a phone shows few lines, so there the key figures and their words come before the comparison.
			# #1633: unless somebody paid for the day; the person stands above every figure.
			var place: Node=row.get_node("CardsColumn") if phone_page and report_totals.visible and not comparison.has_node("ShiftHarm") else row.get_parent()
			if comparison.get_parent()!=place:
				comparison.reparent(place,false)
				if place==row.get_parent(): place.move_child(comparison,row.get_index())
			# A page of one line already shows it as the lead.
			if not report_lead.is_empty() and host.report_text.text.strip_edges()==report_lead: row.get_node("SelectedItem").hide()
			if directory and not row.vertical and row.get_node("Categories").visible:
				row.vertical=true
				row.move_child(row.get_node("Categories"),3)
				# A text field and its question need the whole width; in a column the question wraps letter by letter.
				var fields: bool=host.report_links.get_children().any(func(child): return child is LineEdit and not child.is_queued_for_deletion())
				host.report_links.columns=1 if fields else 3 if logical.x>=1152 else 2
			pad_groups()
		if panel==host.people_panel and action_grid!=null:
			action_grid.columns=2 if row.vertical and pixels.x>=800 else 1
		if panel==host.people_panel and row.vertical:
			row.move_child(row.get_node("Categories"),0)
			cards["crew"].columns=4 if pixels.x>=900 else 2
	# #62: a phone is wide and low, so there the stock terminal is as wide as the other desks and its lines wrap less.
	var narrow: bool=panel==host.inventory_panel and not phone
	var width=690.0 if narrow else 1024.0
	var available=Vector2(maxf(1.0,logical.x-48.0),maxf(1.0,logical.y-172.0))
	var preferred_height=540.0 if narrow else 660.0
	var target=Vector2(minf(available.x,width*sqrt(text_scale)),minf(available.y,preferred_height))
	if panel==host.report_panel:
		if short_message and font_extra==0:
			target.x=minf(target.x,690*sqrt(text_scale))
			target.y=minf(target.y,275*text_scale)
		if phone_page: target.x=minf(available.x,logical.x-240.0)
		report_actions.columns=3 if phone_page else (2 if target.x>=650.0 else 1)
	var top: float=96.0+(available.y-target.y)*0.5
	# Stay under the caption strip so interface captions never sit on an open panel.
	if host.hud!=null and logical.y>=700.0:
		top=maxf(top,host.hud.strip_under+UiTheme.TARGET+4.0)
		if pixels.y<=720 and panel in [host.report_panel,host.people_panel] and not (panel==host.report_panel and short_message):
			top=maxf(116.0,host.hud.strip_under)
			target.y=logical.y if phone_page else available.y
	target.y=minf(target.y,logical.y-top-(130.0 if logical.y>=700.0 and not phone_page else 24.0))
	# The answer to an order shows on the notice line, which stands higher on a phone.
	if panel==host.inventory_panel and phone and host.hud!=null: target.y=minf(target.y,host.hud.notice_rect.position.y-top-8.0)
	if panel==host.report_panel:
		report_room=target.y
		target.y=report_height()
	panel.size=target
	var left_edge: float=(logical.x-target.x)*0.5
	# Keep the right-hand column free for captions beside Business and the stock terminal when the window has room.
	if panel in [host.business_panel,host.inventory_panel] and logical.x>=1300.0: left_edge=minf(left_edge,maxf(1126.0+host.extra_width-target.x,92.0))
	panel.position=Vector2(left_edge,top)

## V11: a page is as tall as what it holds, up to the room it has, and scrolls only past that.
var report_room: float=0.0
const REPORT_MIN=240.0

func report_height() -> float:
	var frame: float=host.report_panel.get_combined_minimum_size().y
	return minf(report_room,maxf(frame+host.report_scroll.get_child(0).get_combined_minimum_size().y,REPORT_MIN))

func fit_report() -> void:
	if report_room>0.0 and host.report_panel.visible: host.report_panel.size.y=report_height()

func size_content(parent: Node, text_scale: float, font_extra: int) -> void:
	for child in parent.get_children():
		if child.has_method("set_words"): # a chart
			child.set_words(maxi(host.hud.figure_body,roundi((14+font_extra)*text_scale)))
			continue
		if child is Label and briefing!=null and briefing.is_ancestor_of(child):
			child.add_theme_font_size_override("font_size",maxi(host.hud.figure_body,roundi((14+font_extra)*text_scale))+roundi(int(child.get_meta("lead",0))*minf(text_scale,1.25)))
			continue
		if child is Label or child is BaseButton or child is LineEdit or child is TextEdit or child is SpinBox:
			var words: Control=child.get_line_edit() if child is SpinBox else child # what is typed is as large as its question
			if not words.has_meta(FONT_META):
				words.set_meta(FONT_META,words.get_theme_font_size("font_size"))
				if words is BaseButton: words.add_theme_stylebox_override("focus",focus_ring)
			words.add_theme_font_size_override("font_size",roundi((int(words.get_meta(FONT_META))+font_extra)*text_scale))
		# The main action shares Back's row: wrapped there, it would be one letter wide.
		if (child is Label and child!=report_header and child.name!="Value") or (child is Button and not child is OptionButton and not child.has_meta("pinned_back") and child!=primary_action and not child.get_parent() is HFlowContainer):
			child.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		size_content(child,text_scale,font_extra)

func visibility_changed(panel: PanelContainer) -> void:
	if host.hud!=null and host.alert_inbox.stack!=null: host.alert_inbox.rebuild()
	if panel.visible:
		if panel==host.people_panel: last_employee=-1
		if panel==host.people_panel and profile_switch!=null and profile_switch.button_pressed: profile_switch.button_pressed=false
		var focus=get_viewport().gui_get_focus_owner()
		if focus!=null and not is_panel_control(focus): previous_focus=weakref(focus)
		layout_panel(panel)
		focus_panel.call_deferred(panel,true)
	else:
		if panel==host.report_panel:
			if backdrop!=null: cover_floor()
			if other_floor and host.hud!=null: host.hud.sync()
		restore_floor_focus.call_deferred()

func loop_focus(panel: PanelContainer, enter: bool) -> void:
	if host.hud!=null and host.alert_inbox.stack!=null: host.alert_inbox.rebuild()
	if panel==host.debrief_board: place_board()
	if panel.visible: focus_panel.call_deferred(panel,enter)

func report_links_changed() -> void:
	# #327: the links sit in the narrow list column, so long names wrap there instead of widening the panel.
	for link in host.report_links.get_children():
		if link is Button:
			link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			link.text=L.show(link.text)
			link.clip_text=true
			link.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if host.report_panel.visible:
		layout_report_links.call_deferred()

## G-180: a heading over the buttons that follow it. In a page with columns it takes a whole row.
func link_heading(title: String) -> void:
	var label:=Label.new()
	label.text=L.t(title)
	label.theme_type_variation="HeadingLabel"
	label.set_meta("group",true)
	host.report_links.add_child(label)

func pad_groups() -> void:
	var grid: GridContainer=host.report_links
	var shown: Array=grid.get_children().filter(func(child): return child.visible and not child.is_queued_for_deletion())
	if not shown.any(func(child): return child.has_meta("group")): return
	var wanted: Array=[]
	for child in shown:
		if child.has_meta("pad"): continue
		if child.has_meta("group"):
			while wanted.size()%grid.columns>0: wanted.append(null)
			wanted.append(child)
			while wanted.size()%grid.columns>0: wanted.append(null)
		else: wanted.append(child)
	if wanted==shown.map(func(child): return null if child.has_meta("pad") else child): return
	for child in shown:
		if child.has_meta("pad"):
			grid.remove_child(child)
			child.queue_free()
	for child in wanted:
		if child==null:
			child=Control.new()
			child.set_meta("pad",true)
			grid.add_child(child)
		grid.move_child(child,-1)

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
		# A SpinBox takes focus through its internal field, which get_children() leaves out.
		if child is SpinBox and focusable(child.get_line_edit()): controls.append(child.get_line_edit())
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
	if (enter or focused==null or is_panel_control(focused) or panel.is_ancestor_of(focused)) and not controls.is_empty() and focused not in controls:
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
