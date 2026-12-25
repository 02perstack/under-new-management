extends RefCounted
## PX-016: the Business desk grouped by the decision being made. Under each action: what it costs, what it does at
## once, and why it cannot be used yet. The reasons mirror the model's own refusals; the model still decides.
const L=preload("res://game/ui/localization.gd")

## [heading, [action key, "cost · consequence"]...]. A key is the action's English caption in main.gd.
const GROUPS=[
	["BUYING",["MaterialsAndPurchasing","Order cost · stock arrives after the supplier's lead time."],
		["Set purchasing backup","Free · the backup buys when the lead cannot."],
		["Change lead purchasing limit","Free to set · the lead may then spend up to the limit each shift."],
		["Fit fixture on selected Assembly · %s","Paid now · Assembly is offline for 12m, then complex setups stop failing."]],
	["HIRING AND CREW",["HireAndTrain","Wages per hour · a hire or course changes who can run each station."],
		["Rotate dispatch lead","Free · the next person takes dispatch."],
		["Toggle lead authority over quality holds","Free · the lead may hold Assembly after two fit failures."],
		["Coach the Assembly setup · 18m","18m of one person's time · the new setup standard follows."]],
	["BIDS AND CONTRACTS",["Choose repeat or custom work for next shift","Free · changes next shift's orders."],
		["Negotiate payment terms for next shift","Free · changes when next shift's orders pay."],
		["Review customer bids for next shift","Free to book · adds a priced commitment to next shift."],
		["Sales pipeline","Free to look · follow-ups and searches use this shift's sales time."],
		["Extend booked bid by 15m · 8% discount","8% of the bid · the due time moves 15m later."]],
	["PROJECTS AND SITES",["CampaignProgress","Free · shows what the next expansion still needs."],
		["Plan quick-change tooling for selected machine…","Trial first, free · fitting it later costs cash and downtime."],
		["SitesDesk","Free to look · moving or opening a site costs cash."]],
	["FINANCE",["CashOutlook","Free · shows payments due and the cash low point."],
		["FinanceDesk","Free to look · quotes, forecast and capital plan."],
		["Request emergency bridge funding","Repaid from surplus cash at shift close · cash arrives now."]],
	["HOLDS ON THE FLOOR",["Qualified lead: stop or release selected machine","Free · a stopped machine does no work until it is released."],
		["Toggle Assembly quality hold","Free · held Assembly work waits until the hold is cleared."],
		["Review and clear quality hold","Free to record · Assembly resumes once the hold is cleared."],
		["Pause / resume work release","Free · paused orders stay in the backlog."]],
	["THE SHIFT",["Run the night unattended to 08:00","The floor runs without you · read the morning report."],
		["Advance to next shift","Ends this shift · payments fall due and new orders arrive."]],
	["THIS GAME",["Workplace scenario import","Free · replaces the running game."],
		["Workshop scenario library","Free to look · opening a case replaces the running game."]]]
## Actions that need no business of your own.
const ANYWHERE=["HOLDS ON THE FLOOR","THE SHIFT","THIS GAME"]

## G-180: whether a switch is on now, or "" for an action that is not a switch.
static func setting(main, key: String) -> String:
	var state: Dictionary=main.model.s
	match key:
		"Toggle lead authority over quality holds": return "On" if state.get("business",{}).get("lead_authority",false) else "Off"
		"Toggle Assembly quality hold": return "On" if state.get("quality_hold",false) else "Off"
		"Pause / resume work release": return "Paused" if state.get("release_paused",false) else "Running"
	return ""

## Why `key` would be refused now, or "".
static func blocked(main, key: String) -> String:
	var model=main.model
	if GROUPS.any(func(section): return section[0] in ANYWHERE and section.slice(1).any(func(entry): return entry[0]==key)): return ""
	if not model.s.has("business"): return "Open a business first."
	var business: Dictionary=model.s.business
	var lead: int=int(business.get("lead",-1))
	match key:
		"Set purchasing backup","Change lead purchasing limit","Toggle lead authority over quality holds":
			if lead<0: return "Appoint a dispatch lead first."
		"Negotiate payment terms for next shift":
			if model.customer_terms_label().is_empty(): return "Campaign businesses only."
		"Sales pipeline":
			if not model.campaign_bids_available(): return "Campaign businesses only."
		"Review customer bids for next shift":
			if not model.campaign_bids_available(): return "Campaign businesses only."
			if business.has("booked_bid"): return "One bid is already booked for next shift."
		"Extend booked bid by 15m · 8% discount":
			if not business.has("booked_bid"): return "Book a customer bid first."
			if business.booked_bid.get("revised",false): return "The customer has already accepted one change."
		"Coach the Assembly setup · 18m":
			if model.shift_ended(): return "Coaching is available during a shift."
		"Fit fixture on selected Assembly · %s":
			var at: int=main.selected_station
			if at<0 or at>=model.s.stations.size() or model.s.stations[at].kind!=model.ASSEMBLY: return "Select an Assembly station."
			if model.s.stations[at].get("fixture",false): return "This station already has a fit fixture."
			if model.s.cash<model.FIXTURE_COST: return "Not enough cash."
		"Plan quick-change tooling for selected machine…":
			if main.selected_station<0: return "Select a machine first."
		"Request emergency bridge funding":
			if not model.s.has("finance") or not business.has("difficulty") or model.is_sandbox() or business.difficulty==2: return "Not available in this mode."
			if business.get("bridge_used",false): return "The one-time bridge has already been used."
			if model.s.cash>=model.BRIDGE_RESERVE: return "Only when cash runs low."
	return ""

static func group(main, content: Node) -> void:
	var hire=Button.new()
	hire.name="HireAndTrain"
	hire.text=L.t("Hire and train people")
	hire.focus_mode=Control.FOCUS_ALL
	hire.pressed.connect(func(): main.hud_panels.open_people())
	content.add_child(hire)
	main.cash_outlook_button.name="CashOutlook"
	main.campaign_progress_button.name="CampaignProgress"
	var by_key: Dictionary={}
	for node in content.get_children():
		if node is Button: by_key[str(node.get_meta("key",node.name))]=node
	for section in GROUPS:
		var heading=Label.new()
		heading.name="Group "+section[0]
		heading.text=L.t(section[0])
		heading.theme_type_variation="HeadingLabel"
		content.add_child(heading)
		for entry in section.slice(1):
			var button: Button=by_key[entry[0]]
			content.move_child(button,-1)
			var note=Label.new()
			note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
			note.add_theme_font_size_override("font_size",12)
			note.set_meta("action",button)
			note.set_meta("key",entry[0])
			note.set_meta("effect",entry[1])
			button.set_meta("note",note)
			content.add_child(note)
	# Everything ungrouped (the difficulty, the way back) stays under the last heading in its own order.
	for key in by_key:
		var button: Button=by_key[key]
		if not button.has_meta("note"): content.move_child(button,-1)

static func refresh(main) -> void:
	if main.business_panel==null or not main.business_panel.visible: return
	for button in main.business_panel.find_children("*","Button",true,false):
		if not button.has_meta("note"): continue
		var note: Label=button.get_meta("note")
		var why: String=blocked(main,note.get_meta("key"))
		note.visible=button.visible
		var now: String=setting(main,note.get_meta("key"))
		note.text=("" if now.is_empty() else L.f("Now: %s",L.t(now))+" · ")+L.t(note.get_meta("effect"))+("" if why.is_empty() else "\n"+L.f("Not now: %s",L.t(why)))
