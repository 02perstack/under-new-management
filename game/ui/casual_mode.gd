extends RefCounted

## Workshop library and casual mode: workplace cases, seeded challenges, casual factories, their
## goals and orders, and the site setup / workplace import entry points.
## Split from main.gd (pure refactor): `main` is the floor scene (main.gd); every
## main.gd member is reached through it. Callers outside keep using main.gd, which forwards.

const Library=preload("res://game/ui/workshop_library.gd")
const Model = preload("res://game/sim/simulation.gd")
const Exchange = preload("res://game/ui/document_exchange.gd")
const L = preload("res://game/ui/localization.gd")
const ContentPack=preload("res://game/sim/content_pack.gd")
const PlayerCampaign=preload("res://game/sim/player_campaign.gd")
const PlayerCampaignUi=preload("res://game/ui/player_campaign_ui.gd")
const TeachingNotes=preload("res://game/sim/teaching_notes.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const NameAfter=preload("res://game/sim/name_after_cases.gd")
const ScenarioStarsUi=preload("res://game/ui/scenario_stars_ui.gd")
const ScreenArt=preload("res://game/render/screen_art.gd")
const SiteEditor=preload("res://game/planner/site_editor.gd")
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const LayoutStart=preload("res://game/planner/layout_start_dialog.gd")
const Session=preload("res://game/sim/workshop_session.gd")
const CaseLibrary=preload("res://game/sim/case_library.gd")
const SharedCaseUi=preload("res://game/ui/shared_case_ui.gd")

var main


func _init(host) -> void:
	main=host


## Every case that comes with the game: [title, file in Training/ without .json, what it is about].
static func built_in_cases() -> Array:
	var cases=[
		["Small Fabrication Workshop","showcase-small-fabrication","Saw, form, weld and check handrails, gates and guards in a compact owner-run shop with one pallet jack and one steel delivery."],
		["Electronics Assembly","showcase-electronics-assembly","Kit, place, reflow and test boards in an ESD cleanroom, then clear them through the QC lab."],
		["Heavy Fabrication","showcase-heavy-fabrication","Cut, form and weld steel under an overhead crane in an L-shaped hall, with forklifts moving plate from the yard."],
		["Food Packaging Plant","showcase-food-packaging","Run pouch and carton lines through washing, drying and leak testing, with checks at receiving and the QC lab."],
		["Distribution Centre","showcase-distribution-centre","Unload trucks at two doors, put pallets away in racking, and pick, kit and ship retail waves."],
		["Sector: Clean Electronics Assembly","sector-electronics","Control static and contamination, then test every board batch. Controls: game menu, Safety and quality desk, Quality gates."],
		["Sector: Electronics Static Excursion","sector-esd-excursion","A monitor alarms during one batch. Hold it, find the bad boards and release the rest. Controls: game menu, Safety and quality desk, Quality gates."],
		["Sector: Fabrication Hazards","sector-fabrication","Choose dust, noise and hot-work controls, or deal with near misses. Controls: game menu, Safety and quality desk, Hazards."],
		["Sector: Food Allergen Changeover","sector-food","Run milk and plain batches on one line and decide when to clean. Controls: game menu, Safety and quality desk, Quality gates."],
		["Sector: Moulding Dryer and Regrind","sector-moulding","Dry the resin and cap the regrind, or pay for bad parts. Controls: game menu, Safety and quality desk, Quality gates."],
		["Sector: Cleanroom Line Clearance","sector-cleanroom","Clear the line between revisions and complete batch records. Controls: game menu, Safety and quality desk, Quality gates."],
		["Sector: Warehouse Pick Traffic","sector-warehouse","Release a pick wave and watch a shared crossing slow it. Controls: game menu, Safety and quality desk, Quality gates."],
		["Your First Shift Away","first-shift-away","Plan coverage and delegate purchasing. Compare delivery and cash through a kit shortage, a fit risk, and an Assembly outage."],
		["Belt or walking aisle?","belt-clearance","Test a belt against a manual route. Check the output buffer and the detour around the belt."],
		["The late kit","late-kit","Test whether buying ahead protects delivery when supply is delayed."],
		["The held shipment","held-shipment","A material lot has a simulated dimensional check. Contain suspect stock and remake affected work before dispatch."],
		["The short delivery","short-delivery","Two loads need one dock. Check in a short shipment, hold uninspected stock and decide which order to protect."],
		["Two Loads, One Dock","two-loads-one-dock","Put inspected stock away, route batches through production, manage a safety hold and meet carrier cutoffs."],
		["Two Loads, One Dock — Timed Loading","two-loads-timed-loading","Plan loading time and dock equipment around carrier departure. Compare staging and missed cutoffs."],
		["Two Loads, One Dock - Split Shipment","two-loads-split-shipment","Follow packages from one order through separate pickups, then trace delivery and payment."],
		["Two Loads, One Dock - Cart Transfer","two-loads-cart-transfer","Follow a shared cart as it moves outbound loads into staging."],
		["Two Loads, One Dock - Staffed Loading","two-loads-staffed-loading","Protect production and carrier cutoffs while a qualified worker walks to the dock and loads freight."],
		["Two Loads, One Dock - Staffed Receiving","two-loads-staffed-receiving","Follow an inbound crew assignment, stock checks and outbound delivery."],
		["Two Loads, One Dock - Yard Approach","two-loads-yard-approach","Follow the carrier from the yard gate to the dock and protect the collection cutoff."],
		["Two Loads, One Dock - Routed Receiving","two-loads-routed-receiving","Follow inbound vehicles from the yard gate to staffed unloading and check-in."],
		["Two Loads, One Dock - Forklift Transfer","two-loads-forklift-transfer","Follow forklift clearance and freight custody from packing to the dock."],
		["Two Loads, One Dock - Mixed Fleet","two-loads-mixed-fleet","Follow independent handling units as they collect and move different outbound loads."],
		["Two Loads, One Dock - Staffed Fleet","two-loads-staffed-fleet","Balance qualified equipment operators against production and dock work."],
		["Changeover floor","floors/changeover-floor","Share one saw between thick and thin panels. Assign a preparer while a batch runs and measure the stopped setup and the urgent order."],
		["Fabrication Shop","fabrication-shop","Run brackets, panels and a pump frame through shared machines. Compare a short route with a return to Cutting."],
		["Revisioned Parts","revisioned-parts","Release a revision-B order against approved stock and trace the parts issued."],
		["Electrical Assembly Plant","electrical-reference","Receive and inspect drive kits, join harnesses and housings, and collect payment after test and dispatch."],
		["Heavy Equipment Works","heavy-equipment-reference","Match steel assemblies to the long-bed saw and verify carrier fit before collecting payment."],
		["Night Shift Fabrication","night-shift-fabrication","Keep an active cut moving at shift change, then follow orders and payroll across midnight and the weekend."],
		["Food Packaging","packaging-changeover","Sequence batches around a scheduled line-clearance window and protect carrier cutoffs."],
		["Plastics Moulding","plastics-tooling","Allocate shared tooling and match moulded parts to the right press."],
		["High-Assurance Assembly","assurance-release","Join traced components and cover a scheduled test-operator absence."],
		["Regional Supply Relay","regional-supply-relay","Balance a limited inter-site transfer against local purchasing to protect two customer commitments."],
		["Regional Network","live-regional-network","Reserve depot stock for a live transfer and see which customer promise gets priority."],
		["Parts at the Bench","parts-at-the-bench","Route components to machines that fit the workpiece, then bring the parts together at the Assembly bench."],
		["The revised ETA","revised-eta","Choose a kit supplier before a scheduled delay and protect a new customer promise. Compare delivery and cash in Ghost."],
		["The Rush Order","rush-order","A premium order needs missing kits. Plan qualified coverage through an Assembly outage and an Inspection absence, then compare commitments in Ghost."],
		["Three shifts: find what limits the work","shifts/shift-1-busy-machine","Three short practice shifts, one after the other, with less help each time. The same complaint can have a different cause, so last shift's answer may not work."],
		["The wrong bottleneck","wrong-bottleneck","Find the resource limiting output before paying for more capacity."],
		["The fit check","fit-check","Compare containment, coaching, and a fixture against delivery pressure."],
		["The cash commitment","cash-commitment","Test how purchasing decisions affect cash before customers pay."]
	]
	# Method practice floors, listed under the problem title: the method is named only once the learner passes.
	for c in NameAfter.cases():
		cases.append([c.title,c.scenario.get_basename(),c.problem+"\nAnswer it on this floor: Safety and quality desk, then Problems to solve on this floor."])
	return cases


## `campaign` is the pack whose campaign opens selected. With `use` the library picks a case for a workshop session and
## starts nothing: `use` gets the session pack.
func open_workshop_library(campaign: String="", use: Callable=Callable()) -> ConfirmationDialog:
	main.running=false
	main.business_panel.hide()
	main.refresh()
	var dialog=ConfirmationDialog.new()
	dialog.title="Workshop scenario library"
	dialog.ok_button_text="Use this scenario" if use.is_valid() else "Start selected case"
	dialog.set_meta("discards",main.has_unsaved_progress() and not use.is_valid())
	dialog.dialog_hide_on_ok=false
	main.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=ItemList.new() # every case with its facts in view, not one name at a time (T-091)
	var cases: Array=built_in_cases()
	var installed: Array=ContentPack.load_installed().packs.map(func(pack): return pack.id)
	var packs: Array=CaseLibrary.available()
	for entry in ContentPack.scenarios(packs.filter(func(pack): return not pack.has("season"))): # a case of a season is half a story on its own
		cases.append([entry.name,"",L.f("Imported data-only case from %s",[entry.pack_id]),JSON.stringify(entry.scenario),entry.pack_id])
	# #207: a campaign is one entry; its scenarios are also listed above, to play on their own.
	for pack in packs:
		if pack.has("campaign") and not use.is_valid(): cases.append([pack.name,"",campaign_text(pack),"",pack.id,pack])
	var cards: Array=cases.map(func(entry):
		var shared: Dictionary=SharedCaseUi.card(packs.filter(func(pack): return pack.id==entry[4])[0]) if entry.size()>4 else {}
		if entry.size()>5: return {"stages":PlayerCampaign.stages(entry[5]).size()}.merged(shared)
		var data=JSON.parse_string(entry[3] if entry.size()>3 else FileAccess.get_file_as_string("res://Training/%s.json" % entry[1]))
		return Library.card(entry[1],data if data is Dictionary else {}).merged(shared))
	var filters=HBoxContainer.new()
	var search=LineEdit.new()
	search.name="CaseSearch"
	search.placeholder_text=L.t("Search by problem, e.g. quality or late")
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	filters.add_child(search)
	var role=OptionButton.new()
	role.name="CaseRole"
	role.add_item(L.t("Any role"))
	for id in Library.ROLES: role.add_item(L.t(Library.ROLE_NAMES[id]))
	filters.add_child(role)
	var origin=OptionButton.new()
	origin.name="CaseSource"
	origin.accessibility_name=L.t("Where the cases come from")
	for text in ["All cases","Shared cases","Shared and checked"]: origin.add_item(L.t(text))
	filters.add_child(origin)
	body.add_child(filters)
	picker.name="CasePicker"
	picker.accessibility_name=L.t("Workshop scenario library")
	picker.custom_minimum_size=Vector2(920,330)
	picker.icon_mode=ItemList.ICON_MODE_TOP # a card: the name with its facts on the line below
	picker.max_columns=2
	picker.max_text_lines=3 # a long name takes two, and its facts still show
	picker.fixed_column_width=430
	picker.add_theme_constant_override("h_separation",10)
	picker.add_theme_constant_override("v_separation",8)
	body.add_child(picker)
	var chosen=func() -> int: return -1 if picker.get_selected_items().is_empty() else picker.get_selected_items()[0]
	var briefing=Label.new()
	briefing.custom_minimum_size=Vector2(920,150)
	briefing.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(briefing)
	var pack_buttons: Array=[Button.new(),Button.new()]
	var edit=Button.new()
	var pack_id=func() -> String:
		var entry: Array=cases[picker.get_item_metadata(chosen.call())] if chosen.call()>=0 else []
		return entry[4] if entry.size()>4 else ""
	var describe=func(row: int):
		for button in pack_buttons:
			button.disabled=pack_id.call().is_empty()
			button.tooltip_text="Choose a case from an imported pack first." if button.disabled else ""
		if not pack_buttons[0].disabled and pack_id.call() not in installed:
			pack_buttons[1].disabled=true
			pack_buttons[1].tooltip_text="This case comes with the game."
		edit.disabled=row<0 or cases[picker.get_item_metadata(row)].size()<=5
		edit.tooltip_text="Choose a campaign in the list first." if edit.disabled else ""
		if row<0: return
		var index: int=picker.get_item_metadata(row)
		var note: Dictionary=TeachingNotes.for_scenario(str(cases[index][1])+".json")
		var notes_text: String="" if note.is_empty() else "\n"+L.f("Objective: %s",L.t(note.objective))+"\n"+L.f("Watch for: %s",L.t(note.watch_for))
		briefing.text=((L.dynamic(cases[index][2])+"\n" if cards[index].has("stages") else "")+SharedCaseUi.about_text(cards[index]) if cards[index].has("about") else L.dynamic(cases[index][2])+("\n"+Library.summary(cards[index])).strip_edges(false))+notes_text+("" if use.is_valid() else L.t("\nStarting replaces the current unsaved shift."))
	picker.item_selected.connect(describe)
	var fill=func(_changed=null):
		picker.clear()
		for index in cases.size():
			if not Library.matches(cases[index][0],cases[index][2],cards[index],search.text,"" if role.selected<=0 else Library.ROLES[role.selected-1]): continue
			if origin.selected>0 and not cards[index].get("shared",false) or origin.selected==2 and cards[index].checks.is_empty(): continue
			picker.add_item(L.t(cases[index][0])+"\n"+Library.facts(cards[index]))
			picker.set_item_metadata(picker.item_count-1,index)
			picker.set_item_custom_bg_color(picker.item_count-1,DeskTheme.PAPER)
		dialog.get_ok_button().disabled=picker.item_count==0
		if picker.item_count==0:
			describe.call(-1)
			briefing.text=L.t("Nobody has checked a shared case yet.") if origin.selected==2 and not cards.any(func(card): return card.get("shared",false) and not card.checks.is_empty()) else L.t("No case matches. Clear the search or choose any role.")
		else:
			picker.select(0)
			describe.call(0)
	search.text_changed.connect(fill)
	role.item_selected.connect(fill)
	origin.item_selected.connect(fill)
	fill.call()
	for row in cases.size():
		if cases[row].size()>5 and cases[row][4]==campaign:
			picker.select(row)
			picker.ensure_current_is_visible.call_deferred()
			describe.call(row)
	var import_pack=Button.new()
	import_pack.text="Import scenario pack…"
	import_pack.pressed.connect(func():
		Exchange.open_json(dialog,2097152,func(result: Dictionary):
			if result.has("error"):
				briefing.text=result.error
				return
			var parsed: Dictionary=ContentPack.parse(result.get("text",""))
			if parsed.has("error"):
				briefing.text=L.dynamic(parsed.error)
				return
			confirm_pack_install(dialog,result.text,parsed.pack,briefing)))
	var pack_row=HFlowContainer.new()
	body.add_child(pack_row)
	pack_row.add_child(import_pack)
	pack_buttons[0].text="Save pack to a file…"
	pack_buttons[0].pressed.connect(func():
		var pack: Dictionary=installed_pack(pack_id.call())
		Exchange.save_json(dialog,pack.id+".json",JSON.stringify(pack),func(result: Dictionary):
			briefing.text=result.error if result.has("error") else L.f("%s is saved to a file. Anyone can add it with Import scenario pack.",[pack.name])))
	pack_buttons[1].text="Remove pack…"
	pack_buttons[1].pressed.connect(func(): confirm_pack_removal(dialog,installed_pack(pack_id.call()),briefing))
	for button in pack_buttons: pack_row.add_child(button)
	var build=Button.new()
	build.name="MakeCampaign"
	build.text="Make a campaign…"
	var campaign_saved=func(id: String):
		dialog.hide()
		dialog.queue_free()
		main.set_status(L.t("Your campaign is in the library. Start it here, or save its pack to a file for another player."))
		open_workshop_library(id)
	build.pressed.connect(func(): PlayerCampaignUi.open_builder(main,dialog,campaign_saved))
	pack_row.add_child(build)
	edit.name="EditCampaign"
	edit.text="Edit campaign…"
	edit.pressed.connect(func(): PlayerCampaignUi.open_builder(main,dialog,campaign_saved,installed_pack(pack_id.call())))
	pack_row.add_child(edit)
	var share=Button.new()
	share.name="ShareCase"
	share.text="Share a case…"
	share.pressed.connect(func(): SharedCaseUi.open_form(main,dialog,pack_id.call()))
	var preparation=Button.new()
	preparation.text=L.t("Changeover preparation practice…")
	preparation.pressed.connect(func(): main.workshop_guide.open_changeover_practice(dialog))
	var last_row=HFlowContainer.new()
	body.add_child(last_row)
	last_row.add_child(share)
	last_row.add_child(preparation)
	pack_row.visible=not use.is_valid()
	last_row.visible=not use.is_valid()
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		if chosen.call()<0: return
		var entry: Array=cases[picker.get_item_metadata(chosen.call())]
		var path="res://Training/%s.json" % entry[1]
		var source: String=entry[3] if entry.size()>3 else FileAccess.get_file_as_string(path)
		if use.is_valid():
			var note: Dictionary=TeachingNotes.for_scenario(entry[1]+".json")
			dialog.queue_free()
			return use.call(Session.of_case(entry[1] if entry[1]!="" else "imported",entry[0],JSON.parse_string(source),[note.objective if note.has("objective") else entry[2].get_slice("\n",0)],cards[picker.get_item_metadata(chosen.call())].minutes))
		var error: String=PlayerCampaignUi.start(main,entry[4]) if entry.size()>5 else main.start_workplace_case(source)
		if error.is_empty(): dialog.queue_free()
		else: briefing.text=error
	)
	picker.item_activated.connect(func(_row): dialog.get_ok_button().pressed.emit()) # Enter or a double click
	dialog.popup_centered()
	return dialog


## The library with the campaign builder open on it (Create door).
func open_campaign_builder() -> void:
	open_workshop_library().find_child("MakeCampaign",true,false).pressed.emit()


func campaign_text(pack: Dictionary) -> String:
	var names: Array=PlayerCampaign.stages(pack).map(func(entry): return entry.name)
	var shown: String=" → ".join(names.slice(0,6))+(" → …" if names.size()>6 else "")
	return L.f("Campaign of %d scenarios, played in this order: %s",[names.size(),shown])


func installed_pack(id: String) -> Dictionary:
	return CaseLibrary.available().filter(func(pack): return pack.id==id)[0]


## #207: says what installing would do to the pack of the same ID, before anything is replaced.
func confirm_pack_install(library: Window, text: String, pack: Dictionary, briefing: Label) -> void:
	var change: Dictionary=ContentPack.changes(pack)
	if change.kind=="same":
		briefing.text=L.f("%s is already in the library, exactly as in this file. Nothing changes.",[pack.name])
		return
	var confirm=ConfirmationDialog.new()
	confirm.title="Install data-only scenario pack"
	confirm.dialog_autowrap=true
	var told: Array=[]
	if change.kind=="new": told.append(L.f("Install %s (%d scenarios)? It is new in your library. The active shift is retained.",[pack.name,pack.scenarios.size()]))
	else:
		confirm.ok_button_text="Replace"
		told.append(L.f("%s (%d scenarios) replaces %s, which has the same ID. Your saves and the active shift are retained.",[pack.name,pack.scenarios.size(),change.old]))
		for row in [["New scenarios: %s",change.added],["Changed scenarios: %s",change.changed],["Scenarios that go: %s",change.removed]]:
			if not row[1].is_empty(): told.append(L.f(row[0],[", ".join(row[1])]))
		if change.order: told.append(L.t("Its campaign plays other scenarios or another order."))
		var lost: Array=PlayerCampaignUi.stranded(main,pack)
		if not lost.is_empty(): told.append(L.f("This campaign progress cannot go on to the next scenario afterwards: %s.",[", ".join(lost)]))
	if pack.has("notes") or change.kind=="update" and installed_pack(pack.id).has("notes"): told.append(L.f("Company notes in this file, shown after an answer in role days and dilemmas: %d",[pack.get("notes",[]).size()]))
	confirm.dialog_text="\n".join(told)
	confirm.get_label().custom_minimum_size.x=468
	library.add_child(confirm)
	confirm.confirmed.connect(func():
		var saved: Dictionary=ContentPack.install(text)
		if saved.has("error"):
			briefing.text=L.dynamic(saved.error)
			confirm.queue_free()
		else:
			library.hide()
			library.queue_free()
			open_workshop_library())
	confirm.canceled.connect(confirm.queue_free)
	confirm.close_requested.connect(confirm.queue_free)
	confirm.popup_centered(Vector2i(500,170))
	if change.kind=="update": confirm.get_cancel_button().grab_focus()


## #207: names the pack and says what happens to the shifts saved from it before anything is removed.
func confirm_pack_removal(library: Window, pack: Dictionary, briefing: Label) -> void:
	var confirm=ConfirmationDialog.new()
	confirm.title="Remove scenario pack"
	confirm.ok_button_text="Remove pack"
	confirm.dialog_autowrap=true
	confirm.dialog_text=L.f("Remove %s (%d scenarios) from the library?\nShifts you saved from it stay in your saves and still open. The active shift is retained.\nTo use the pack again you need its file, so save it to a file first if you may want it back.",[pack.name,pack.scenarios.size()])+("\n"+L.t("Its company notes go with it.") if pack.has("notes") else "")
	confirm.get_label().custom_minimum_size.x=468
	library.add_child(confirm)
	confirm.confirmed.connect(func():
		var error: String=ContentPack.remove(pack.id)
		if not error.is_empty():
			briefing.text=error
			confirm.queue_free()
			return
		library.hide()
		library.queue_free()
		main.set_status(L.f("%s is removed from the library. Your saves are unchanged.",[pack.name]))
		open_workshop_library())
	confirm.canceled.connect(confirm.queue_free)
	confirm.close_requested.connect(confirm.queue_free)
	confirm.popup_centered(Vector2i(500,220))
	confirm.get_cancel_button().grab_focus()


func casual_source(challenge: String) -> Dictionary:
	var file: String="packaging-changeover" if challenge=="Packaging Changeover" else "fabrication-shop"
	return JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % file))


func casual_contract_minutes(offer: Dictionary) -> int:
	if offer.has("minutes"): return int(offer.minutes)
	if PACK_MINUTES.has(offer.name): return PACK_MINUTES[offer.name]
	if offer.name=="Pump frame" and main.model.s.workplace.name=="Casual Factory": return 115
	return (36 if offer.operation_minutes.size()==2 else 65) if main.model.s.workplace.name.ends_with("/ Express Orders") else 100


func casual_goal(challenge: String) -> String:
	match challenge:
		"Lean Start": return L.show("Start with $1,400. Deliver three orders and reach $2,000 cash.")
		"Express Orders": return "Deliver three orders on time under shorter promises."
		"Packaging Changeover": return "Deliver all three products on time through a scheduled line outage."
		_: return "Deliver three orders and commission a Mk 2 machine."


func casual_goal_met(challenge: String) -> bool:
	var steps: Array=ScenarioStarsUi.Stars.goal_steps(main.model,challenge)
	return steps[0]>=steps[1]


func advance_casual_maintenance() -> void:
	for index in main.model.s.stations.size():
		var station: Dictionary=main.model.s.stations[index]
		if not station.get("broken",false) or station.get("service_left",0)>0: continue
		if main.model.s.supply.get("spares",0)>0:
			main.set_status(main.model.service_station(index))
		elif main.model.s.supply.get("spare_due",0)==0 and main.model.s.cash>=Model.SPARE_COST:
			main.set_status(main.model.buy_spare())


const Sites=preload("res://game/sim/site_market.gd")
const DeskTheme=preload("res://game/ui/ui_theme.gd")

# These unlocks follow delivered work in the current shop, including after reload.
func opportunity_board(challenge: String) -> Array:
	var offers: Array=casual_source(challenge).orders
	if challenge=="Packaging Changeover": return offers
	var count=int(main.model.s.completed)
	if count>=3:
		var repeat: Dictionary=offers[1].duplicate(true)
		repeat.name="Guard panel pair"
		repeat.units=6
		repeat.operation_minutes=[18,14,8]
		repeat.price=2090
		offers.append(repeat)
	if count>=8:
		var heavy: Dictionary=offers[2].duplicate(true)
		heavy.name="Precision pump skid"
		heavy.units=8
		heavy.operation_minutes=[18,24,9,14]
		heavy.price=2980
		heavy.minutes=112 if main.model.s.workplace.name.ends_with("/ Express Orders") else 165
		offers.append(heavy)
	if challenge=="Lean Start" and not main.model.s.jobs.any(func(job): return job.name==BIG_ORDER.name): offers.append(offers[1].merged(BIG_ORDER,true))
	if reliable_run():
		var priority: Dictionary=offers[0].duplicate(true)
		priority.name="Priority brackets"
		priority.price=1125
		priority.minutes=42
		offers.append(priority)
	return offers

## G-157: promises short enough that the line clearance decides which order to take while the filling line stands.
const PACK_MINUTES={"Breakfast pouch batch":60,"Family pouch batch":75,"Pre-filled pouches":52}

## The stop of the filling line that is still to come or going on; "" without one.
func clearance_note() -> String:
	for station in main.model.s.stations:
		for stop in station.get("outages",[]):
			if int(stop[1])>int(main.model.s.minute):
				return L.f("%s stops for line clearance from minute %d to %d. It is minute %d now.",[L.dynamic(main.model.station_name(station)),int(stop[0]),int(stop[1]),int(main.model.s.minute)])
	return ""

## G-153: the best paid offer of Lean Start. Its material takes nearly all the cash there is, and its customer pays much later.
const BIG_ORDER={"name":"Conveyor guard set","material":2,"units":5,"operation_minutes":[16,20,8],"price":2600,"minutes":150,"term":300}

## What accepting an offer does to the cash: the material it needs now, what is left, and when the customer pays.
func cash_effect(offer: Dictionary) -> String:
	var supply: Dictionary=main.model.s.supply
	var short: bool=supply.stock[offer.material]<offer.units and not supply.incoming.any(func(delivery): return delivery.kind==offer.material)
	var cost: int=main.model.material_quote(offer.material,main.model.supplier_for(offer.material)) if short else 0
	return L.f("Material now: %s. Cash left: %s. The customer pays %s after delivery.",[L.money(cost),L.money(int(main.model.s.cash)-cost),L.duration(int(offer.get("term",Model.PAYMENT_TERM)))])

func reliable_run() -> bool:
	var finished: Array=main.model.s.jobs.filter(func(job): return job.finished>=0)
	if finished.size()<3: return false
	finished.sort_custom(func(a,b): return a.finished<b.finished or (a.finished==b.finished and a.id<b.id))
	return finished.slice(-3).all(func(job): return job.finished<=job.due and not job.has("returned_at"))

# Derive the owner's board from the save. Unlocks survive reload without a second career save.
func receipt(job: Dictionary) -> String:
	if job.has("returned_at"): return L.t("Returned")
	if job.has("paid_at"): return L.t("Paid")+"  "+L.money(int(job.price))
	if not job.has("payment_due"): return L.t("Delivered")
	var wait=maxi(0,int(job.payment_due)-int(main.model.s.minute))
	return L.t("Invoiced")+"  "+L.money(int(job.price))+"   /   "+L.t("Payment due")+"  "+L.duration(wait)

func career_stage() -> int:
	var state: Dictionary=main.model.s
	var n=Sites.count(state)
	if n>=3 and main.model.on_time()>=20:
		var proven={}
		for job in state.jobs:
			if job.finished>=0 and job.finished<=job.due and not job.has("returned_at"):
				var site=str(job.get("site",Sites.HOME))
				if not Sites.record(state,site).is_empty(): proven[site]=true
		if proven.size()>=3: return 5
	if n>=2: return 4
	if state.completed>=8 and state.stations.size()>=4: return 3
	if state.completed>=3 and state.stations.any(func(m): return main.model.station_level(m)>1 and m.get("fixture_ready",0)<=state.minute): return 2
	return 1 if state.completed>0 else 0

const CHALLENGES=["First Workshop","Lean Start","Express Orders","Packaging Changeover"]
const LEVELS=["First customer","Local workshop","Production team","Growing factory","Regional operator","Industrial leader"]
const LEVEL_GOALS=["Pick an order and watch the crew make it. You can pause to build.","Deliver three orders and finish a Mk 2 upgrade.","Deliver eight orders and build a fourth machine.","Open a second site when you can cover the fit-out and wages.","Deliver on time from three sites and reach twenty on-time orders.","Keep all sites staffed and protect delivery promises."]

## G-152: the next step of My workshop, for the card after a win.
func next_rung() -> String:
	var stage: int=career_stage()
	return L.f("My workshop, step %d of %d: %s. Next: %s",[stage+1,LEVELS.size(),L.t(LEVELS[stage]),L.t(LEVEL_GOALS[stage])])

## G-156: where the time of a late order went; "" when it was on time or its contract is not on the board.
func late_split(job: Dictionary, offers: Array) -> String:
	var late: int=int(job.finished)-int(job.due)
	var at: int=offers.find_custom(func(offer): return offer.name==job.name)
	if late<=0 or at<0: return ""
	var taken: int=int(job.finished)-(int(job.due)-casual_contract_minutes(offers[at]))
	var machines: int=0
	for minutes in offers[at].operation_minutes: machines+=int(minutes)
	return L.f("%s was %d min late. Of its %d min, the machines worked about %d. The other %d went on walking, carrying and waiting. Put its machines closer together, or make Mk 2 the one it waits for.",[L.job(str(job.name)),late,taken,machines,maxi(0,taken-machines)])

func open_owner_book() -> void:
	main.running=false
	main.clear_report_links()
	var panels=main.session_panels
	panels.set_report_style("DAILY MANAGEMENT")
	panels.report_header.text=L.t("MY WORKSHOP")
	var page=panels.briefing
	var state: Dictionary=main.model.s
	var stage=career_stage()
	var band=HBoxContainer.new()
	page.add_child(band)
	for i in LEVELS.size():
		panels.cell(band,"%02d "%(i+1)+L.t(LEVELS[i]),"ffcb69" if i==stage else ("315d53" if i<stage else "d8e3dc"),"fff4d1" if i<stage else "173739")
	panels.cell(page,L.t("Build a production line here or switch sites before accepting an order.") if state.stations.is_empty() else L.t(LEVEL_GOALS[stage]),"164744","fff0bf")
	var shortcuts=HBoxContainer.new()
	page.add_child(shortcuts)
	for item in [["Build",build_floor],["Sites",main.operations_desk.show_sites],["Crew",open_staff],["Delegation",main.people_surface.show_delegation],["Cash outlook",main.hud_panels.open_cash_outlook]]:
		var button=Button.new()
		button.text=L.t(item[0])
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.pressed.connect(item[1])
		shortcuts.add_child(button)
	var figures=HBoxContainer.new()
	page.add_child(figures)
	for item in [["Cash",L.money(int(state.cash))],["Invoices due",L.money(int(state.get("finance",{}).get("receivables",0)))],["On time",str(main.model.on_time())+" / "+str(state.completed)]]:
		panels.cell(figures,L.t(item[0])+"   "+item[1],"d9eee2","173730")
	var sites: Array=Sites.data(state).get("list",[])
	if sites.is_empty(): sites=[{"id":Sites.current(state),"name":"Main site","rent":0}]
	sites=sites.duplicate()
	sites.sort_custom(func(a,b): return a.id==Sites.current(state) and b.id!=a.id)
	for site in sites:
		var here=site.id==Sites.current(state)
		var floor: Dictionary=state if here else Sites.data(state).parked[site.id].floor
		var row=HBoxContainer.new()
		page.add_child(row)
		panels.cell(row,("> " if here else "")+L.dynamic(site.name),"284b60","fff4cb")
		panels.cell(row,L.t("Machines")+"  "+str(floor.stations.size())+"   /   "+L.t("Crew")+"  "+str(floor.workers.size()),"e1edf3","173346")
		panels.cell(row,L.t("Rent per shift")+"  "+L.money(int(site.rent)),"e1edf3","173346",true)
	var offers=Sites.offers(state)
	if not offers.is_empty():
		var offer=offers[0]
		var quote=Sites.open_quote(main.model,offer.id)
		var cost=Sites.outlay(offer)
		var caption=L.dynamic(offer.name)+"   /   "+L.t("Opening cost")+"  "+L.money(cost)+"   /   "+L.t("Rent per shift")+"  "+L.money(int(offer.rent))
		panels.cell(page,caption+"\n"+(L.t("One employee moves. Budget for machines on the empty floor.") if quote.ok else quote.error),"ffebc9","4a3927")
	page.show()
	main.report_text.text=L.t("A delivery creates an invoice. Cash arrives when the customer pays.")
	main.report_link(L.t("Orders"),func():
		main.report_panel.hide()
		open_casual_orders())
	main.open_detail_report()

func build_floor() -> void:
	main.report_panel.hide()
	main.open_build_catalogue()

func open_staff() -> void:
	main.hud_panels.open_people()

## G-165: the decision a district opens with. Not now closes the window; Run asks again.
func ask_district() -> void:
	main.running=false
	var circuit=Model.IndustryCampaign
	var dialog=ConfirmationDialog.new()
	dialog.name="DistrictDecision"
	dialog.title=L.t("Decide before the shift starts")
	dialog.get_ok_button().hide()
	dialog.cancel_button_text=L.t("Not now")
	var body=VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	dialog.add_child(body)
	var question=Label.new()
	question.text=L.t(circuit.CHOICES[int(main.model.s.industry_circuit.stage)].question)
	question.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size.x=560
	body.add_child(question)
	for answer in circuit.answers(main.model):
		var button=Button.new()
		button.name=answer.id
		button.text="%s · %s\n%s" % [L.t(answer.name),L.money(int(answer.cost)),L.t(answer.effect)]
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size=Vector2(560,56)
		button.disabled=main.model.s.cash<int(answer.cost)
		button.pressed.connect(func():
			var error: String=circuit.decide(main.model,answer.id)
			dialog.queue_free()
			if not error.is_empty(): main.refuse(error)
			else:
				main.save_game(3)
				main.refresh()
				main.set_status(L.f("Decided: %s. Press Run to start the shift.",[L.t(answer.name)])))
		body.add_child(button)
	preload("res://game/ui/dialog_fit.gd").present(main,dialog,Vector2i(620,0))
	body.get_child(1).grab_focus()


func open_casual_orders() -> void:
	main.running=false
	var dialog=ConfirmationDialog.new()
	var name: String=main.model.s.workplace.name
	var challenge: String="First Workshop" if name=="Casual Factory" else name.trim_prefix("Casual Factory / ")
	dialog.title=L.f("Casual Factory: %s",[L.t(challenge)])
	dialog.ok_button_text=L.t("Accept order")
	dialog.cancel_button_text=L.t("Not now")
	dialog.get_ok_button().theme_type_variation="AccentButton"
	main.add_child(dialog)
	var book=dialog.add_button(L.t("My workshop"),true)
	book.name="OwnerBook"
	book.pressed.connect(func():
		dialog.hide()
		dialog.queue_free()
		open_owner_book.call_deferred())
	var window_size: Vector2i=DeskTheme.window_pixels(main.get_window())
	var scale_factor:=minf(window_size.x/1440.0,window_size.y/900.0)
	var compact: bool=scale_factor<0.72
	var target_height:=maxi(44,ceili(44.0/maxf(scale_factor,0.1)))
	if compact:
		dialog.theme=Theme.new()
		dialog.theme.default_font_size=maxi(16,ceili(13.0/maxf(scale_factor,0.1)))
	var body=VBoxContainer.new()
	body.name="CasualOrderBody"
	# G-159: the page grows with its text and scrolls at the height a window always has, so the buttons stay on the screen.
	var scroller=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus=true
	var page_width: int=1240 if compact else 760
	var tallest: int=maxi(260,690-target_height)
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(body)
	dialog.add_child(scroller)
	var fit=func(): scroller.custom_minimum_size=Vector2(page_width,minf(tallest,body.get_combined_minimum_size().y+4))
	body.minimum_size_changed.connect(fit)
	fit.call()
	body.add_theme_constant_override("separation",8)
	var balance=Label.new()
	var header=DeskTheme.panel_style(Color("184c46"),5,Color("ffbd57"),0,0)
	header.border_width_left=10
	header.set_content_margin_all(12)
	balance.add_theme_stylebox_override("normal",header)
	balance.add_theme_color_override("font_color",Color("fff4d4"))
	balance.add_theme_font_override("font",DeskTheme.heading_font())
	balance.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(balance)
	# The order first: its name and price, then three facts. The picker, details, route and upgrades sit behind "More details".
	var headline=Label.new()
	headline.name="OrderHeadline"
	headline.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	headline.add_theme_font_size_override("font_size",24)
	body.add_child(headline)
	var facts=HBoxContainer.new()
	facts.name="OrderFacts"
	facts.add_theme_constant_override("separation",10)
	body.add_child(facts)
	var fact_values: Array=[]
	for caption_text in ["Reward","Due in","Needs"]:
		var fact=VBoxContainer.new()
		fact.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var caption_label=Label.new()
		caption_label.text=L.t(caption_text)
		caption_label.theme_type_variation="CaptionLabel"
		fact.add_child(caption_label)
		var value_label=Label.new()
		value_label.add_theme_font_size_override("font_size",22)
		fact.add_child(value_label)
		facts.add_child(fact)
		fact_values.append(value_label)
	var more_button=Button.new()
	more_button.name="MoreDetails"
	more_button.text=L.t("More details")
	more_button.toggle_mode=true
	more_button.custom_minimum_size.y=target_height
	body.add_child(more_button)
	var more=VBoxContainer.new()
	more.name="MoreDetailsBody"
	more.hide()
	body.add_child(more)
	more_button.toggled.connect(func(on): more.visible=on)
	# The details make the dialog taller; centring it again keeps its buttons on the screen.
	dialog.size_changed.connect(dialog.move_to_center)
	var offers: Array=opportunity_board(challenge)
	var shipped=int(main.model.s.completed)
	var picker=OptionButton.new()
	picker.name="ContractPicker"
	picker.custom_minimum_size=Vector2(290,target_height)
	for index in offers.size():
		picker.add_item(L.t(offers[index].name)+"   /   "+L.money(int(offers[index].price)))
	picker.set_item_disabled(2,main.model.s.completed==0)
	if challenge=="Lean Start" and shipped==0: picker.select(maxi(0,offers.find_custom(func(offer): return offer.name==BIG_ORDER.name))) # the tempting one first
	# G-150: after the first delivery every offer is a card, so the better jobs are not behind "More details".
	var cards=GridContainer.new()
	cards.name="OfferCards"
	cards.columns=3
	cards.add_theme_constant_override("h_separation",8)
	cards.add_theme_constant_override("v_separation",8)
	var group=ButtonGroup.new()
	for index in offers.size():
		var card=Button.new()
		card.toggle_mode=true
		card.button_group=group
		card.button_pressed=index==picker.selected
		card.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.custom_minimum_size.y=target_height*2
		var work: int=offers[index].operation_minutes.reduce(func(total, time): return total+int(time),0)
		card.text="%s\n%s\n%s" % [L.t(offers[index].name),L.money(int(offers[index].price)),L.f("%d min of work, due in %d min",[work,casual_contract_minutes(offers[index])])]
		card.pressed.connect(func():
			picker.select(index)
			picker.item_selected.emit(index))
		card.disabled=picker.is_item_disabled(index)
		if challenge=="Lean Start": card.text+="\n"+cash_effect(offers[index])
		cards.add_child(card)
	cards.visible=shipped>0 or challenge in ["Lean Start","Packaging Changeover"] # G-153: there the choice between the offers is the challenge
	body.add_child(cards)
	body.move_child(cards,headline.get_index())
	body.add_child(picker)
	var details=Label.new()
	details.custom_minimum_size=Vector2(290,160 if compact else 92)
	details.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var ticket=DeskTheme.panel_style(Color("fff6d9"),4,Color("b96f35"),1,1)
	ticket.set_content_margin_all(12)
	details.add_theme_stylebox_override("normal",ticket)
	details.add_theme_color_override("font_color",Color("25393a"))
	body.add_child(details)
	@warning_ignore("incompatible_ternary")
	var upgrade_row: Container=HBoxContainer.new() if scale_factor>=0.30 else VBoxContainer.new()
	var upgrade_target=OptionButton.new()
	upgrade_target.custom_minimum_size.y=target_height
	for station in main.model.s.stations:
		upgrade_target.add_item(L.dynamic(main.model.station_name(station)))
	upgrade_row.add_child(upgrade_target)
	var upgrade=Button.new()
	upgrade.name="UpgradeMachine"
	upgrade.custom_minimum_size.y=target_height
	upgrade.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	upgrade.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	upgrade_row.add_child(upgrade)
	var feedback=Label.new()
	feedback.custom_minimum_size=Vector2(290,34)
	feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var outcome_row=VBoxContainer.new()
	body.add_child(outcome_row)
	feedback.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	outcome_row.add_child(feedback)
	var replay=Button.new()
	replay.name="ReplayChallenge"
	replay.text="Replay challenge"
	replay.custom_minimum_size.y=target_height
	replay.hide()
	outcome_row.add_child(replay)
	var rating=Label.new()
	rating.name="Stars"
	rating.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rating.hide()
	body.add_child(rating)
	body.move_child(rating,1)
	var harm=Label.new() # #1633: the person and the cause before every figure
	harm.name="Harm"
	harm.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	harm.add_theme_stylebox_override("normal",DeskTheme.panel_style(DeskTheme.WARN_TINT,4,Color("b96f35"),1,1))
	harm.add_theme_color_override("font_color",Color("25393a"))
	harm.hide()
	body.add_child(harm)
	body.move_child(harm,0)
	var certificate=DeskTheme.panel_style(Color("fff0be"),6,Color("a76320"),2,1)
	certificate.set_content_margin_all(10)
	rating.add_theme_stylebox_override("normal",certificate)
	rating.add_theme_color_override("font_color",Color("503211"))
	rating.add_theme_font_override("font",DeskTheme.heading_font())
	var stamp=Label.new()
	stamp.name="OnTimeStamp"
	stamp.text=L.t("ON TIME")
	stamp.add_theme_font_size_override("font_size",30)
	stamp.add_theme_color_override("font_color",Color("2e8b57"))
	stamp.hide()
	outcome_row.add_child(stamp)
	var next=Label.new()
	next.name="NextJob"
	next.custom_minimum_size.x=290
	next.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	next.add_theme_stylebox_override("normal",header)
	next.add_theme_color_override("font_color",Color("fff4d4"))
	outcome_row.add_child(next)
	var track=ProgressBar.new()
	track.show_percentage=false
	track.custom_minimum_size.y=12
	track.add_theme_stylebox_override("fill",DeskTheme.panel_style(Color("ed9d44"),1,Color("ed9d44"),0,0))
	outcome_row.add_child(track)
	outcome_row.move_child(next,2)
	outcome_row.move_child(track,3)
	var route=HBoxContainer.new()
	route.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_child(route)
	body.move_child(route,body.get_children().find(details)+1)
	outcome_row.move_child(replay,-1)
	body.add_child(upgrade_row)
	for control in [picker,details,route,upgrade_row]: control.reparent(more)
	if cards.visible: picker.hide() # the cards choose; the list stays as what they set
	# G-150: the upgrade that the goal asks for is in sight until it is bought.
	if shipped>0 and challenge=="First Workshop" and not main.model.s.stations.any(func(station): return main.model.station_level(station)>=2): upgrade_row.reparent(body)
	feedback.hide()
	var late=Label.new()
	late.name="LateSplit"
	late.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	late.add_theme_stylebox_override("normal",ticket)
	late.add_theme_color_override("font_color",Color("25393a"))
	outcome_row.add_child(late)
	outcome_row.move_child(late,0)
	var arrived: Array=main.model.s.jobs.filter(func(job): return job.finished>=0)
	late.text=late_split(arrived.back(),offers) if not arrived.is_empty() else ""
	late.visible=not late.text.is_empty()
	# G-151: a win gets its own card, with the way on.
	var onward=Button.new()
	onward.name="NextChallenge"
	onward.custom_minimum_size.y=target_height
	var following: int=CHALLENGES.find(challenge)+1
	onward.hide()
	if following<CHALLENGES.size():
		onward.text=L.f("Next challenge: %s",L.t(CHALLENGES[following]))
		onward.pressed.connect(func():
			dialog.hide()
			dialog.queue_free()
			main.start_casual_factory.call_deferred(CHALLENGES[following]))
	body.add_child(onward)
	body.move_child(onward,rating.get_index()+1)

	if challenge=="Packaging Changeover":
		track.max_value=3
		var distinct={}
		for job in main.model.s.jobs:
			if job.finished>=0 and job.finished<=job.due: distinct[job.name]=true
		track.value=distinct.size()
		next.text=L.t(casual_goal(challenge))
		if clearance_note()!="": next.text+="\n"+clearance_note()
	else:
		var target=1 if shipped==0 else (3 if shipped<3 else 8)
		track.max_value=target
		track.value=mini(target,shipped)
		var product=L.t(offers[2].name if shipped==0 else ("Guard panel pair" if shipped<3 else "Precision pump skid"))
		next.text=L.t("All five standard contracts available") if shipped>=8 else L.t("Unlock next")+"   /   "+product+"   "+str(shipped)+" / "+str(target)
		if shipped in [1,3,8]:
			next.text=L.t("Unlocked")+"   "+L.t(offers[2 if shipped==1 else (3 if shipped==3 else 4)].name)+"\n"+next.text
		if shipped>=3:
			next.text+="\n"+L.t("Priority work available · 42 min deadline" if reliable_run() else "Three on-time deliveries in a row bring back priority work.")
		if shipped==0: next.text+="\n"+L.t("Accept an order to start the line. Follow the order to dispatch. Upgrade after delivery.")
		# Stars can be full while the challenge's own goal is not, so say what is left and where to do it.
		if shipped>=3 and not casual_goal_met(challenge):
			var upgraded: bool=main.model.s.stations.any(func(station): return main.model.station_level(station)>=2)
			next.text+="\n"+(L.t("Goal left: upgrade one machine to Mk 2. The button is below.") if challenge=="First Workshop" and not upgraded else L.f("Goal still open: %s",[L.t(casual_goal(challenge))]))

	if shipped==0:
		# #1346: the first order dialog shows two buttons; what unlocks next and the owner book wait behind "More details".
		if challenge!="Packaging Changeover":
			for control in [next,track]: control.reparent(more)
		dialog.remove_button(book)
		book.custom_minimum_size.y=target_height
		more.add_child(book)
		more_button.button_pressed=main.model.s.stations.is_empty()

	replay.pressed.connect(func():
		dialog.hide()
		dialog.queue_free()
		main.start_casual_factory.call_deferred(challenge)
	)
	var update=func():
		var complete: bool=casual_goal_met(challenge)
		harm.text=preload("res://game/ui/harm_lines.gd").told(Model.HarmCheck.paid(main.model)) if complete or ScenarioStarsUi.Stars.finished(main.model) else ""
		harm.visible=not harm.text.is_empty()
		var met: String=L.t("Targets met, but not a win" if harm.visible else "Goal met")
		balance.text=L.f("Cash %s · Delivered %d",[L.money(int(main.model.s.cash)),main.model.s.completed])
		if complete:
			balance.text=met+"   /   "+L.duration(main.model.s.minute)+"   /   "+balance.text
		var delivered: Array=main.model.s.jobs.filter(func(job): return job.finished>=0)
		stamp.visible=not delivered.is_empty() and delivered.back().finished<=delivered.back().due
		var offer: Dictionary=offers[picker.selected]
		headline.text=L.f("Accept %s for %s?",[L.t(offer.name),L.money(int(offer.price))])
		fact_values[0].text=L.money(int(offer.price))
		fact_values[1].text=L.f("%dm",[casual_contract_minutes(offer)])
		for child in route.get_children():
			route.remove_child(child)
			child.queue_free()
		var machine=preload("res://game/render/machine_art.gd")
		for i in offer.route.size():
			var kind=int(offer.route[i])
			var image=TextureRect.new()
			image.texture=machine.texture(machine.machine_id({"kind":kind}),true)
			image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.custom_minimum_size=Vector2(76,56)
			route.add_child(image)
			var time=Label.new()
			time.text=str(int(offer.operation_minutes[i]))+"m   "+(">" if i<offer.route.size()-1 else "")
			route.add_child(time)
		var minutes: int=offer.operation_minutes.reduce(func(total, time): return total+int(time),0)
		fact_values[2].text=L.f("%dm",[minutes])
		details.text=L.f("%d min processing · %d stock units",[minutes,offer.units])
		if main.model.s.completed==0: details.text+="\n"+L.t("Machine time excludes waiting and delivery.")
		else:
			var latest: Dictionary=main.model.s.jobs.back()
			if latest.finished>=0:
				details.text+=L.f("\nLast delivery: %s.",[L.t("on time" if latest.finished<=latest.due else "late")])
		if offer.name=="Priority brackets": details.text+="\n"+L.t("A late delivery closes priority work until you rebuild your streak.")
		if not delivered.is_empty():
			details.text+="\n"+receipt(delivered.back())
		var stock_needed: bool=main.model.s.supply.stock[offer.material]<offer.units
		var incoming: bool=main.model.s.supply.incoming.any(func(delivery): return delivery.kind==offer.material)
		var restock_cost: int=main.model.material_quote(offer.material,main.model.supplier_for(offer.material))
		if stock_needed:
			details.text+=L.t("\nStock already on order.") if incoming else L.f("\nRestock on acceptance: %s.",L.money(int(restock_cost)))
		dialog.get_ok_button().disabled=stock_needed and not incoming and main.model.s.cash<restock_cost
		if main.model.s.stations.is_empty():
			upgrade.text=L.t("Build")
			upgrade.disabled=true
			dialog.get_ok_button().disabled=true
			details.text+="\n"+L.t("Open My workshop to build or switch sites.")
			return
		if Sites.count(main.model.s)>1:
			for kind in offer.route:
				if not main.model.s.stations.any(func(m): return int(m.kind)==int(kind)) or not main.model.s.workers.any(func(w): return not w.has("departed") and kind in w.skills):
					dialog.get_ok_button().disabled=true
					details.text+="\n"+L.t("Missing equipment or crew skill")+"  /  "+L.t(Model.TYPES[int(kind)])
					break
		var station_index: int=upgrade_target.selected
		var station: Dictionary=main.model.s.stations[station_index]
		upgrade.text=main.model.equipment_upgrade_quote(station_index)
		upgrade.disabled=main.model.station_level(station)>=3
		if not upgrade.disabled:
			var remaining=int(main.model.s.cash)-main.model.equipment_upgrade_cost(station)
			upgrade.text+="\n"+L.f("Cash after purchase %s",L.money(remaining))
		upgrade.tooltip_text=L.f("Processing is 15%% faster per tier. %s pauses during commissioning.",[L.dynamic(main.model.station_name(station))])
		replay.visible=complete
		onward.visible=complete and following<CHALLENGES.size()
		if complete and not main.model.has_meta("goal_told"):
			main.model.set_meta("goal_told",true)
			if not harm.visible: main.workshop_audio.play_cue("training")
		rating.visible=ScenarioStarsUi.Stars.finished(main.model)
		if rating.visible:
			rating.text=(met+"\n" if complete else "")+ScenarioStarsUi.summary(main.model)
			if complete: rating.text+="\n"+next_rung()
			rating.add_theme_font_size_override("font_size",22 if complete else 18)
			ScenarioStarsUi.Stars.record(main.model)
		if complete and not harm.visible: main.shell.record_casual_result(challenge,main.model.s.minute)
	picker.item_selected.connect(func(_index): update.call())
	upgrade_target.item_selected.connect(func(_index): update.call())
	upgrade.pressed.connect(func():
		feedback.show()
		feedback.text=main.model.upgrade_equipment(upgrade_target.selected)
		update.call()
		main.save_game(3)
		main.refresh()
	)
	main.refresh()
	update.call()
	dialog.canceled.connect(dialog.queue_free)
	# #1346: Escape or Not now hands the keyboard to Choose order, also when nothing held focus before the dialog.
	dialog.canceled.connect(func(): main.order_button.grab_focus.call_deferred())
	dialog.close_requested.connect(dialog.queue_free)
	dialog.confirmed.connect(func():
		if picker.is_item_disabled(picker.selected) or dialog.get_ok_button().disabled or main.model.s.stations.is_empty(): return
		var offer: Dictionary=offers[picker.selected].duplicate(true)
		offer.erase("package")
		offer.due=main.model.s.minute+casual_contract_minutes(offer)
		offer.erase("minutes")
		var term: int=offer.get("term",0)
		offer.erase("term")
		var error: String=ScenarioIo.add_order(main.model,offer,0,-1,offer.due)
		if error.is_empty():
			if term>0: main.model.s.jobs.back().payment_term=term
			if main.model.s.supply.stock[offer.material]<offer.units and not main.model.s.supply.incoming.any(func(delivery): return delivery.kind==offer.material):
				main.model.buy_material(offer.material)
			main.tracked_order=main.model.s.jobs.size()-1
			main.save_game(3)
			main.refresh()
			main.toggle_run()
		else: main.refuse(error)
		dialog.queue_free()
	)
	dialog.add_theme_constant_override("buttons_min_height",target_height)
	dialog.popup_centered(Vector2i(1300 if compact else 800,0)) # as tall as what it says; More details makes it grow


## `copy` is a plan to open in place of the one that was left there; Undo brings that one back (#1948).
func open_site_setup(copy: String="") -> void:
	open_workplace_import(true,copy)


func open_workplace_import(site_setup: bool=false, copy: String="") -> void:
	var return_to_title: bool=site_setup and main.shell.is_open() and not main.shell.session_open
	var scenario_io=ScenarioIo
	main.running=false
	main.business_panel.hide()
	main.refresh()
	var dialog=ConfirmationDialog.new()
	dialog.title="Site designer" if site_setup else "Import workplace scenario"
	dialog.ok_button_text="Try it now" if site_setup else "Start scenario"
	dialog.set_meta("discards",main.has_unsaved_progress())
	dialog.dialog_hide_on_ok=false
	main.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var scroller=ScrollContainer.new()
	scroller.name="ScenarioSetupScroll"
	scroller.follow_focus=true
	scroller.custom_minimum_size=Vector2(maxf(main.ui.size.x-64.0,1030.0),640) if site_setup else Vector2(1030,430)
	scroller.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_child(scroller)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(content)
	if site_setup: dialog.get_ok_button().tooltip_text="Trying it replaces the unsaved shift."
	else:
		var explanation=Label.new()
		explanation.text="Paste a scenario or open a JSON file. Starting replaces the unsaved shift."
		content.add_child(explanation)
	var input=TextEdit.new()
	input.tab_input_mode=false # Tab goes on to the next control, so the keyboard is never stuck here
	input.name="ScenarioJSON"
	input.text=scenario_io.template()
	var editor: Control
	var start_plan: String=""
	if site_setup:
		var draft: Dictionary=JSON.parse_string(input.text)
		draft.name="Custom workshop"
		draft.site={"width":12,"height":10,"receiving":[0,5],"dispatch":[11,8],"mask":["............","............","............","............","............","............","............","............","............","............"]}
		start_plan=JSON.stringify(draft,"\t")
		var kept: String=LayoutTest.kept()
		input.text=kept if not kept.is_empty() else start_plan
		editor=SiteEditor.new()
		editor.shell=main.shell
		content.add_child(editor)
		editor.setup(input)
		if kept.is_empty(): editor.known_plan=start_plan
		var typed: String=LayoutTest.typed_text()
		if not typed.is_empty():
			editor.known_plan=input.text # the kept plan stays kept: it needs no second copy
			editor.open_plan(typed,false,L.t("The text of your plan cannot be read yet. It is here as you left it, under Checks, Edit scenario JSON. Undo edit goes back to a plan that works."))
		if not copy.is_empty():
			editor.open_plan(copy,true,L.t("This is a copy. What you change here leaves the gallery as it is."))
		editor.test.still=main.reduced_motion
		var raw=CheckButton.new()
		raw.name="EditScenarioText"
		raw.text="Edit scenario JSON"
		raw.toggled.connect(func(show: bool):
			input.visible=show
			if show: scroller.ensure_control_visible.call_deferred(input)
		)
		editor.pages["Checks"].add_child(raw)
		input.hide()
	input.custom_minimum_size=Vector2(660,230 if site_setup else 350)
	content.add_child(input)
	if site_setup: ScreenArt.attach(content,"sandbox") # last, so the plan is what the page opens on
	var error=Label.new()
	error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	main.session_panels.format_work_dialog(dialog,body,error)
	if site_setup: error.custom_minimum_size.y=0
	body.add_child(error)
	var files=HBoxContainer.new()
	body.add_child(files)
	var browse=Button.new()
	browse.text="Open a plan…" if site_setup else "Open scenario JSON…"
	browse.pressed.connect(func(): Exchange.open_json(dialog,scenario_io.MAX_TEXT,func(result: Dictionary):
		if result.has("error"):
			error.text=result.error
			return
		# #148: a bad or oversized file never replaces the draft in the visual planner.
		if site_setup:
			var checked: String=scenario_io.draft_problem(result.text)
			if not checked.is_empty():
				error.text=checked
				return
		if is_instance_valid(editor): editor.open_plan(result.text)
		else: input.text=result.text
		error.text=""
	))
	files.add_child(browse)
	var save=Button.new()
	save.text="Save the plan…" if site_setup else "Save scenario JSON…"
	save.pressed.connect(func():
		var parsed: Dictionary=scenario_io.parse(input.text)
		var unfinished: String=scenario_io.draft_problem(input.text) # T-113: a design that does not start yet is still saved
		if not unfinished.is_empty():
			error.text=unfinished
			return
		Exchange.save_json(dialog,"workplace-scenario.json",input.text,func(result: Dictionary):
			error.text=L.dynamic(result.error) if result.has("error") else (L.t("Scenario saved.") if not parsed.has("error") else L.f("Unfinished design saved. Before it can start: %s",[L.dynamic(parsed.error)]))
		)
	)
	files.add_child(save)
	if site_setup:
		var fresh=Button.new()
		fresh.name="NewPlan"
		fresh.text="New plan"
		fresh.tooltip_text="Choose a floor to start from, or a challenge."
		fresh.pressed.connect(func():
			var start=LayoutStart.new(editor,start_plan)
			dialog.add_child(start)
			start.popup_centered())
		files.add_child(fresh)
	files.add_theme_constant_override("separation",12)
	var opener=main.get_viewport().gui_get_focus_owner()
	var close=func():
		main.report_dialogs.close_work_dialog(dialog,null if return_to_title else opener)
		if return_to_title: main.shell.open_title()
	if site_setup: # the designer takes the window; the picture comes below it
		var around: float=dialog.get_contents_minimum_size().y-scroller.custom_minimum_size.y+dialog.get_theme_constant("title_height")
		scroller.custom_minimum_size.y=maxf(640.0,main.ui.size.y-around-32.0)
		editor.custom_minimum_size.y=scroller.custom_minimum_size.y
	dialog.canceled.connect(close)
	dialog.close_requested.connect(close)
	dialog.confirmed.connect(func():
		var message=main.start_workplace_case(input.text)
		if not message.is_empty():
			error.text=message
			return
		if site_setup:
			LayoutTest.keep(input.text)
			main.set_status(L.t("This is your plan. To change it, open the menu and choose “Back to my plan”."))
		dialog.hide()
		dialog.queue_free()
	)
	dialog.popup_centered()
