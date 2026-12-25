extends RefCounted
const L=preload("res://game/ui/localization.gd")
const SafetyAuthority=preload("res://game/sim/safety_authority.gd")
## T-013: a trainer teaches by what they leave out. The order of the energy isolation module (sa7); not reviewed.
const LOCK_OFF="Before anybody works on it: stop the machine, isolate its energy, lock it off and try to start it, to prove that it cannot. No safety professional has checked this line."

static func cash_report(game) -> void:
	var outlook: Dictionary=game.model.cash_outlook()
	if outlook.is_empty():
		game.set_status("Cash outlook is available in business and workplace shifts with a finance ledger.")
		return
	game.clear_report_links()
	game.session_panels.set_report_style("CASH OUTLOOK")
	var lines: Array[String]=[
		"Cash now %s   ·   Estimated close %s" % [money(outlook.opening),money(outlook.close)],
		"Lowest estimated balance %s at minute %d%s" % [money(outlook.low),outlook.low_minute," · Cash gap" if outlook.low<0 else ""],
		"Through minute %d\nInvoices due +%s · Remaining payroll −%s ($%.2f/minute)" % [outlook.end,money(outlook.collections),money(outlook.payroll),outlook.wage_per_minute]
	]
	if outlook.bridge_due>0:
		var bridge: String="Bridge balance %s" % money(outlook.bridge_due)
		if not game.model.is_workplace():
			bridge+="\nEstimated repayment %s when advancing · Cash afterward %s" % [money(outlook.bridge_payment),money(outlook.after_bridge)]
		lines.append(bridge)
	if outlook.after_shift>0: lines.append("Invoices due after this shift: %s" % money(outlook.after_shift))
	lines.append("Assumes the current crew and payment on booked due dates. Excludes purchases, servicing and future orders.")
	if not outlook.events.is_empty():
		var due_lines: Array[String]=["Invoice due dates"]
		for event in outlook.events:
			due_lines.append("Minute %d · +%s%s" % [event.minute,money(event.amount)," · Next shift or later" if event.minute>outlook.end else ""])
		lines.append("\n".join(due_lines))
	else: lines.append("No unpaid invoices in the current ledger.")
	game.report_text.text=L.show("\n\n".join(lines))
	game.open_detail_report()

static func maintenance_report(game, index: int) -> void:
	var model=game.model
	if index<0 or index>=model.s.stations.size() or not model.s.has("supply"): return
	var station: Dictionary=model.s.stations[index]
	var planned: int=station.get("planned_service",-1)
	game.clear_report_links()
	game.session_panels.set_report_style("MAINTENANCE BOARD")
	var lines: Array[String]=[model.station_name(station)]
	var work_left: int=station.get("service_left",0)
	var broken: bool=station.get("broken",false)
	if work_left>0:
		lines.append("%s in progress · %dm remaining" % ["Repair" if broken else "Maintenance",work_left])
	elif broken:
		lines.append("Repair required · %d spare parts on hand" % model.s.supply.get("spares",0))
		if model.spares_coming()>0:
			var opening: bool=model.minutes_after_opening(int(model.s.supply.spare_due))==0
			lines.append(L.t("A spare part is on its way. It is here when the next shift opens.") if opening else L.f("A spare part is on its way. It arrives at %s.",[model.clock_at(int(model.s.supply.spare_due))]))
	else:
		lines.append("Wear %dm · Cycle slows from %dm of use" % [station.get("wear",0),model.SERVICE_INTERVAL])
	if planned>=0:
		var plan_label: String="Planned start at minute %d" % planned
		if planned<=model.s.minute: plan_label+=" · Waiting to start"
		lines.append(plan_label)
	var last_start: int=model.service_deadline()
	var timing: String="It waits for a safe opening." if model.is_sandbox() else "It waits for a safe opening before the shift ends."
	lines.append("Preventive service costs %s and takes %dm. %s" % [money(model.SERVICE_COST),model.SERVICE_TIME,timing])
	if model.shift_ended():
		lines.append("This shift has ended. Service can be scheduled in an open shift.")
	else:
		if work_left==0 and not broken and model.s.minute<last_start:
			var plan=game.report_link(L.t("Change planned start…" if planned>=0 else "Schedule preventive service…"),func():
				schedule_dialog(game,index,last_start)
			)
			game.session_panels.pin_report_action(plan)
		elif work_left==0 and not broken:
			lines.append("No time remains to schedule a complete service this shift.")
		if planned>=0:
			game.report_link("Cancel planned service",func():
				game.set_status(model.cancel_station_service(index))
				maintenance_report(game,index)
			)
		if work_left==0:
			lines.append(L.t(LOCK_OFF))
			var has_spare: bool=model.s.supply.get("spares",0)>0
			var blocked: String=SafetyAuthority.service_block(model,index)
			if not blocked.is_empty():
				lines.append(L.dynamic(blocked))
				game.report_navigation_link(L.t("Authorised work"),func(): maintenance_report(game,index),func(): authorise_service(game,index))
			if broken and not has_spare and not model.spare_wanted(): pass # the part is on its way
			elif broken and not has_spare:
				game.report_navigation_link("Order a spare part",func(): maintenance_report(game,index),game.open_inventory)
				game.session_panels.pin_report_action(game.report_links.get_child(-1))
			elif not blocked.is_empty(): pass
			elif broken or (model.station_available(station) and model.s.cash>=model.SERVICE_COST):
				game.report_link(L.t("Start repair · 1 spare part") if broken else L.f("Service now · %s",[money(model.SERVICE_COST)]),func():
					game.set_status(model.service_station(index))
					maintenance_report(game,index)
				).icon=game.hud.hud_icon("Lock",22)
				if broken: game.session_panels.pin_report_action(game.report_links.get_child(-1))
			elif model.s.cash<model.SERVICE_COST:
				lines.append("Immediate service needs %s in available cash." % money(model.SERVICE_COST))
			else: lines.append("Immediate service is available when the machine is idle and clear.")
	game.report_text.text=L.show("\n\n".join(lines))
	game.open_detail_report()

## The authorisation page, already on this machine and the kind of work a repair needs.
static func authorise_service(game, index: int) -> void:
	var page=game.operations_desk.safety_management
	page.tabs[0].machine=index
	page.tabs[0].kind=SafetyAuthority.WORK_KINDS.find(SafetyAuthority.SERVICE_KIND)
	page.open(0)

static func schedule_dialog(game,index: int,last_start: int) -> void:
	var model=game.model
	var station: Dictionary=model.s.stations[index]
	var planned: int=station.get("planned_service",-1)
	var dialog=ConfirmationDialog.new()
	dialog.title="Plan preventive service"
	dialog.ok_button_text="Save service plan"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var minute=SpinBox.new()
	# G-037: a box holds a number, so it asks for the wait; the line below it says the time on the shift clock.
	var now: int=model.s.minute
	minute.min_value=1
	minute.max_value=last_start-now
	minute.value=clampi(planned-now,1,last_start-now) if planned>=0 else mini(10,last_start-now)
	game.add_dialog_quantity(body,L.t("Minutes from now"),minute)
	var feedback=Label.new()
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var tell_start=func(_value=0): feedback.text=L.f("The service starts at %s and costs %s. The latest start is %s.",[L.clock(now+int(minute.value)),money(model.SERVICE_COST),L.clock(last_start)])
	minute.value_changed.connect(tell_start)
	tell_start.call()
	body.add_child(feedback)
	game.session_panels.format_work_dialog(dialog,body,feedback)
	var opener: Control=game.get_viewport().gui_get_focus_owner()
	var close=func(): game.close_work_dialog(dialog,opener)
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	dialog.confirmed.connect(func():
		if game.model!=model or index>=model.s.stations.size():
			close.call()
			return
		var requested: int=now+int(minute.value)
		var result: String=model.schedule_station_service(index,requested)
		if model.s.stations[index].get("planned_service",-1)!=requested:
			feedback.text=result
			return
		close.call()
		game.set_status(result)
		maintenance_report(game,index)
	)
	game.add_child(dialog)
	dialog.popup_centered()
	minute.get_line_edit().grab_focus()

static func money(amount: float) -> String:
	return "%s$%d" % ["−" if amount<0 else "",absi(roundi(amount))]
