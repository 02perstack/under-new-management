extends ConfirmationDialog

const Units=preload("res://game/sim/units.gd")
const Variants=preload("res://game/sim/ghost_variants.gd")
const SaveValidation=preload("res://game/sim/save_validation.gd")
const Experiment=preload("res://game/sim/experiment.gd")
const Localization=preload("res://game/ui/localization.gd")
const DocumentExchange=preload("res://game/ui/document_exchange.gd")
const PlanAdoption=preload("res://game/sim/plan_adoption.gd")

var candidates: Array=[]
var result: Dictionary={}
var host
var result_label: RichTextLabel
var export_button: Button
var adopt_picker: OptionButton
var adopt_button: Button
var active: bool=false

static func compare(reference, named: Array, horizon: int) -> Dictionary:
	var output: Dictionary=prepare(reference,named,horizon)
	if output.has("error"): return output
	var reference_run=reference.copy_model()
	for minute in horizon: reference_run.tick()
	output.baseline=Experiment.metrics(reference_run)
	for entry in named:
		var candidate=entry.model.copy_model()
		for minute in horizon: candidate.tick()
		append_plan(output,entry,candidate,reference,reference_run)
	return output

static func prepare(reference, named: Array, horizon: int) -> Dictionary:
	if reference==null or horizon<1 or horizon>reference.SHIFT_LENGTH:
		return {"error":Localization.t("Choose a common horizon from 1 to 220 minutes.")}
	if horizon>remaining_minutes(reference) or reference.shift_ended():
		return {"error":Localization.t("Choose a horizon that ends within this scenario or shift.")}
	if named.size()<2 or named.size()>6: return {"error":Localization.t("Select two to six plans to compare with Ghost.")}
	for entry in named:
		if not entry is Dictionary or not entry.get("name") is String or entry.get("model")==null:
			return {"error":Localization.t("Choose valid named plans.")}
		var model=entry.model
		if model.s.minute!=reference.s.minute or model.shift_start()!=reference.shift_start() or model.shift_ended():
			return {"error":Localization.t("Every plan must start at the same minute in the same open shift.")}
		if horizon>remaining_minutes(model): return {"error":Localization.t("Every plan must remain open for the common horizon.")}
		for key in ["business","workplace","friday","casual_factory"]:
			if model.s.has(key)!=reference.s.has(key): return {"error":Localization.t("The plans must use the same game mode.")}
		for key in ["origin","sector","shift","sandbox"]:
			if model.s.get("business",{}).get(key)!=reference.s.get("business",{}).get(key):
				return {"error":Localization.t("Choose plans from the same campaign opening.")}
		if model.s.get("workplace",{}).get("name","")!=reference.s.get("workplace",{}).get("name",""):
			return {"error":Localization.t("Choose plans from the same workshop.")}
	return {"format_version":1,"record_type":"named_plan_comparison","start":reference.s.minute,"minutes":horizon,
		"baseline_state":reference.s.duplicate(true),"plans":[]}

static func remaining_minutes(model) -> int:
	if model.s.get("friday",false):
		return model.RUSH_CLOSE-model.s.minute
	var duration: int=model.s.get("workplace",{}).get("run_minutes",model.SHIFT_LENGTH)
	return model.shift_start()+duration-model.s.minute

static func append_plan(output: Dictionary, entry: Dictionary, candidate, reference, reference_run) -> void:
	output.plans.append({"name":entry.name,"metrics":Experiment.metrics(candidate),
		"start_state":entry.model.s.duplicate(true),"changes":Experiment.compare_inputs(entry.model,reference),
		"orders":Experiment.compare_orders(candidate,reference_run)})

static func replay(payload) -> Dictionary:
	var restored: Dictionary=restore_comparison(payload)
	if restored.has("error"): return restored
	return compare(restored.baseline,restored.plans,restored.minutes)

static func restore_comparison(payload) -> Dictionary:
	if not payload is Dictionary or not Units.whole(payload.get("format_version"),1,1) or payload.get("record_type")!="named_plan_comparison":
		return {"error":Localization.t("Open a named plan comparison JSON file.")}
	var plans=payload.get("plans")
	if not plans is Array or plans.size()<2 or plans.size()>6:
		return {"error":Localization.t("The comparison needs two to six plans.")}
	var rebuilt: Array=[]
	var baseline=null
	for entry in plans:
		if not entry is Dictionary or not entry.get("name") is String or not Variants.valid_title(entry.name):
			return {"error":Localization.t("A saved plan has an invalid name.")}
		var restored=Variants.restore_models({"plan":entry.get("start_state"),"baseline":payload.get("baseline_state")})
		if restored.has("error"): return restored
		if baseline==null: baseline=restored.baseline
		rebuilt.append({"name":entry.name,"model":restored.plan})
	var minutes=payload.get("minutes")
	if not minutes is int: return {"error":Localization.t("Invalid comparison horizon.")}
	return {"baseline":baseline,"plans":rebuilt,"minutes":minutes}

static func open(game) -> void:
	game.running=false
	game.refresh()
	var dialog=new()
	dialog.setup(game)
	game.add_child(dialog)
	var available: Vector2i=game.get_window().size-Vector2i(36,94)
	dialog.popup_centered(Vector2i(mini(780,available.x),mini(520,available.y)))

func setup(game) -> void:
	host=game
	title=Localization.t("Compare saved plans")
	ok_button_text=Localization.t("Compare")
	dialog_hide_on_ok=false
	var scroller=ScrollContainer.new()
	scroller.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroller.follow_focus=true
	add_child(scroller)
	var content=VBoxContainer.new()
	content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroller.add_child(content)
	var intro=Label.new()
	intro.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	intro.text=Localization.t("Select two to six plans from the same opening minute. Results use one common Ghost.")
	content.add_child(intro)
	game.session_panels.format_work_dialog(self,content,intro)
	content.custom_minimum_size.x=0
	intro.custom_minimum_size=Vector2.ZERO
	var picker=ItemList.new()
	picker.select_mode=ItemList.SELECT_MULTI
	picker.custom_minimum_size.y=92
	content.add_child(picker)
	candidates=[{"name":"Current factory","model":game.model}]
	for plan_name in Variants.list_variants():
		var variant=Variants.load_variant(plan_name)
		if variant.has("error"): continue
		candidates.append({"name":plan_name,"model":variant.plan})
	for candidate in candidates: picker.add_item(Localization.t(candidate.name))
	picker.select(0)
	var horizon=SpinBox.new()
	horizon.prefix=Localization.t("Simulated minutes: ")
	horizon.min_value=1
	horizon.max_value=clampi(remaining_minutes(game.model),1,game.Model.SHIFT_LENGTH)
	horizon.value=mini(60,int(horizon.max_value))
	content.add_child(horizon)
	result_label=RichTextLabel.new()
	result_label.custom_minimum_size=Vector2(0,150)
	result_label.size_flags_vertical=Control.SIZE_EXPAND_FILL
	result_label.text=Localization.t("Save a named factory comparison from the experiment panel to add a plan.")
	content.add_child(result_label)
	export_button=Button.new()
	export_button.text=Localization.t("Export plan results JSON")
	export_button.disabled=true
	export_button.pressed.connect(export_results)
	content.add_child(export_button)
	adopt_picker=OptionButton.new()
	adopt_picker.hide()
	content.add_child(adopt_picker)
	adopt_button=Button.new()
	adopt_button.text=Localization.t("Adopt the selected opening plan")
	adopt_button.hide()
	adopt_button.pressed.connect(confirm_adoption)
	content.add_child(adopt_button)
	confirmed.connect(func():
		if active: return
		var selected: Array=[]
		for index in picker.get_selected_items(): selected.append(candidates[index])
		run_comparison(host.ghost,selected,int(horizon.value))
	)
	var replay_button=Button.new()
	replay_button.text=Localization.t("Replay plan results JSON")
	replay_button.pressed.connect(open_replay)
	content.add_child(replay_button)
	var opener: Control=game.get_viewport().gui_get_focus_owner()
	canceled.connect(func(): game.close_work_dialog(self,opener))
	close_requested.connect(func(): game.close_work_dialog(self,opener))

func run_comparison(reference, named: Array, horizon: int) -> void:
	var output: Dictionary=prepare(reference,named,horizon)
	if output.has("error"):
		show_result(output)
		return
	active=true
	export_button.disabled=true
	adopt_picker.hide()
	adopt_button.hide()
	get_ok_button().disabled=true
	var reference_open=reference.copy_model()
	var reference_run=reference_open.copy_model()
	var runs: Array=[reference_run]
	var snapshots: Array=[]
	for entry in named:
		var opening=entry.model.copy_model()
		snapshots.append({"name":entry.name,"model":opening})
		runs.append(opening.copy_model())
	for index in runs.size():
		result_label.text=Localization.t("Simulating Ghost…") if index==0 else Localization.f("Simulating plan %d of %d…",[index,named.size()])
		await get_tree().process_frame
		if not visible or is_queued_for_deletion(): return
		var slice_started: int=Time.get_ticks_usec()
		for minute in horizon:
			runs[index].tick()
			if Time.get_ticks_usec()-slice_started>=6000:
				await get_tree().process_frame
				if not visible or is_queued_for_deletion(): return
				slice_started=Time.get_ticks_usec()
	output.baseline=Experiment.metrics(reference_run)
	for index in snapshots.size():
		append_plan(output,snapshots[index],runs[index+1],reference_open,reference_run)
	active=false
	get_ok_button().disabled=false
	show_result(output)

func show_result(output: Dictionary) -> void:
	result=output
	export_button.disabled=result.has("error")
	adopt_picker.hide()
	adopt_button.hide()
	if result.has("error"):
		result_label.text=Localization.dynamic(result.error)
		return
	var base: Dictionary=result.baseline
	var lines=[Localization.f("Ghost: %d on time · %d open · %s cash",[base.on_time,base.open,Localization.money(int(base.cash))])]
	for row in result.plans:
		var metrics: Dictionary=row.metrics
		lines.append(Localization.f("%s: %d on time · %d open · %s cash · %+d tiles",[
			Localization.t(row.name),metrics.on_time,metrics.open,Localization.money(int(metrics.cash)),metrics.travel-base.travel]))
	result_label.text=Localization.show("\n\n".join(lines))
	adopt_picker.clear()
	for row in result.plans: adopt_picker.add_item(row.name)
	adopt_picker.show()
	adopt_button.show()

func confirm_adoption() -> void:
	if active or adopt_picker.selected<0: return
	var entry: Dictionary=result.plans[adopt_picker.selected]
	var confirm=ConfirmationDialog.new()
	confirm.title=Localization.t("Adopt factory plan")
	confirm.dialog_text=adoption_text(entry)
	confirm.ok_button_text=Localization.t("Adopt plan")
	confirm.confirmed.connect(func():
		var outcome:=apply_adoption(host.model,entry,result.baseline_state,result.plans)
		if outcome.has("error"): host.set_status(outcome.error)
		else:
			var disclosure: Dictionary=host.model.plan_adoption_disclosure(entry.start_state)
			host.model=outcome.plan
			host.ghost=outcome.baseline
			host.model.set_record("plan_adoption",PlanAdoption.record(entry.name,int(host.model.s.minute),int(result.minutes),entry.metrics,result.baseline,disclosure))
			if not host.is_rush_workshop():
				host.opening_shift=outcome.plan.s.duplicate(true)
			host.running=false
			host.advance_until=-1
			host.accumulator=0.0
			host.reset_speed()
			host.tracked_order=-1
			host.selected_station=-1
			host.shell.stop_guide()
			host.cancel_tool()
			host.fit_site_camera()
			host.save_game(3)
			host.refresh()
			host.set_status(Localization.f("Adopted %s. Ghost retains the comparison baseline.",[Localization.t(entry.name)]))
			hide()
			queue_free()
		confirm.queue_free()
	)
	confirm.canceled.connect(confirm.queue_free)
	add_child(confirm)
	confirm.popup_centered()

## PX-069: what adopting costs before the player confirms: the cash change at the plan's opening
## against the live factory, the machines that change, and the minutes they stand before running
## (commissioning, service or an install stop), next to the trial's own result and the review time.
## ghost_plan_compare.gd:adoption_cost
static func adoption_cost(live: Dictionary, plan: Dictionary) -> Dictionary:
	var minute: int=int(plan.get("minute",0))
	var changed: int=0
	var downtime: int=0
	var stations: Array=plan.get("stations",[])
	var before: Array=live.get("stations",[])
	for index in stations.size():
		var station: Dictionary=stations[index]
		var old: Dictionary=before[index] if index<before.size() else {}
		if old.is_empty() or str(old.get("cell"))!=str(station.get("cell")) or int(old.get("kind",-1))!=int(station.get("kind",-1)) \
			or int(old.get("rotation",0))!=int(station.get("rotation",0)) or int(old.get("equipment_level",1))!=int(station.get("equipment_level",1)): changed+=1
		downtime+=maxi(0,int(station.get("fixture_ready",0))-minute)+int(station.get("service_left",0))+maxi(0,int(station.get("control_until",0))-minute)
	changed+=maxi(0,before.size()-stations.size())
	return {"cash":int(float(plan.get("cash",0))-float(live.get("cash",0))),"changed":changed,"downtime":downtime}

func adoption_text(entry: Dictionary) -> String:
	var L=Localization
	var cost: Dictionary=adoption_cost(host.model.s,entry.get("start_state",{}))
	var lines: Array=[L.f("Replace the live factory with the opening state of %s? The trial outcome is retained in the comparison.",[L.t(entry.name)])]
	lines.append(L.f("Cost now: %s cash · %d machine(s) changed · %dm of machine downtime before they run.",[L.signed_money(int(cost.cash)),int(cost.changed),int(cost.downtime)]))
	var disclosure: Dictionary=host.model.plan_adoption_disclosure(entry.get("start_state",{}))
	lines.append(L.f("Planning allowance: %dm machine downtime; %dm staff training. This estimate does not add a delay to the saved plan.",[int(disclosure.downtime_minutes),int(disclosure.training_minutes)]))
	for change in disclosure.changes: lines.append(L.dynamic(change))
	lines.append(L.f("Trial result: %d on time · %d open · %s cash. Review at minute %d.",[int(entry.metrics.on_time),int(entry.metrics.open),L.money(int(entry.metrics.cash)),
		int(host.model.s.minute)+int(result.get("minutes",0))]))
	return "\n".join(lines)

static func apply_adoption(current, entry: Dictionary, reference: Dictionary, compared: Array=[]) -> Dictionary:
	var restored=Variants.restore_models({"plan":entry.get("start_state",{}).duplicate(true),"baseline":reference.duplicate(true)})
	if restored.has("error"): return restored
	if current.s.minute!=restored.baseline.s.minute or current.shift_start()!=restored.baseline.shift_start():
		return {"error":Localization.t("The factory clock has advanced. Run a current comparison before adopting a plan.")}
	if current.s.get("workplace",{}).get("name","")!=restored.baseline.s.get("workplace",{}).get("name",""):
		return {"error":Localization.t("The plan belongs to a different workplace scenario.")}
	for key in ["business","workplace","friday","casual_factory"]:
		if current.s.has(key)!=restored.baseline.s.has(key) or current.s.has(key)!=restored.plan.s.has(key):
			return {"error":Localization.t("The plan belongs to a different game mode.")}
	for key in ["origin","sector","shift","sandbox"]:
		if current.s.get("business",{}).get(key)!=restored.baseline.s.get("business",{}).get(key) or current.s.get("business",{}).get(key)!=restored.plan.s.get("business",{}).get(key):
			return {"error":Localization.t("The plan belongs to a different business opening.")}
	if current.s.get("workplace",{}).get("name","")!=restored.plan.s.get("workplace",{}).get("name",""):
		return {"error":Localization.t("The plan belongs to a different workplace scenario.")}
	var live: Dictionary=SaveValidation.normalize(current.s.duplicate(true))
	var matches: bool=live==restored.baseline.s or live==restored.plan.s
	for row in compared:
		if matches: break
		matches=live==SaveValidation.normalize(row.start_state.duplicate(true))
	if not matches: return {"error":Localization.t("The live factory has changed since this comparison. Compare it again before adopting.")}
	return restored

func open_replay() -> void:
	if active: return
	DocumentExchange.open_json(self,Variants.MAX_BYTES,func(file: Dictionary):
		if file.has("error"):
			show_result(file)
			return
		var restored: Dictionary=restore_comparison(SaveValidation.normalize(JSON.parse_string(file.text)))
		if restored.has("error"):
			show_result(restored)
			return
		run_comparison(restored.baseline,restored.plans,restored.minutes)
	)

func export_results() -> void:
	var filename="factory_plan_results.json"
	var payload=JSON.stringify(result,"\t")
	if payload.to_utf8_buffer().size()>Variants.MAX_BYTES:
		host.set_status(Localization.t("The comparison is too large to replay. Select fewer plans."))
		return
	DocumentExchange.save_json(self,filename,payload,func(outcome: Dictionary):
		host.set_status(outcome.get("error",Localization.t("Plan results exported.")))
	)
