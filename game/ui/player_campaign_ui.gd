extends RefCounted
## #207: put a campaign together from your own or installed scenarios, play its scenarios one after another, and see
## where you are. The campaign is an ordinary scenario pack, so the library saves it to a file, installs and removes it.

const L=preload("res://game/ui/localization.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const ContentPack=preload("res://game/sim/content_pack.gd")
const CaseLibrary=preload("res://game/sim/case_library.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const SeasonUi=preload("res://game/ui/season_ui.gd")
const Season=preload("res://game/sim/season.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")

## Starts an installed campaign at its first scenario. Returns why not, or "".
static func start(game, pack_id: String) -> String:
	var found: Dictionary=Campaign.find(pack_id,pack_id)
	if found.has("error"): return found.error
	if Season.players(found.pack.get("season",{}))<2: return open_stage(game,found.pack,0,[])
	SeasonUi.ask_player(game,found.pack,func(player: int):
		var error: String=open_stage(game,found.pack,0,[],player)
		if not error.is_empty(): game.refuse(error))
	return ""

static func open_stage(game, pack: Dictionary, index: int, history: Array, player: int=0) -> String:
	var error: String=game.start_workplace_case(JSON.stringify(Campaign.stages(pack)[index].scenario))
	if not error.is_empty(): return error
	game.model.set_record(Campaign.KEY,Campaign.context_for(pack,index,history,player))
	game.ghost=game.model.copy_model()
	game.opening_shift=game.model.s.duplicate(true)
	game.save_game(3)
	game.set_status(place(game.model))
	game.refresh()
	SeasonUi.show_before(game)
	return ""

## "My campaign · scenario 2 of 3: Night shift", or "" outside a player's campaign.
static func place(model) -> String:
	var context: Dictionary=model.s.get(Campaign.KEY,{})
	return "" if context.is_empty() else L.f("%s · scenario %d of %d: %s",[L.t(context.name),int(context.stage)+1,context.digests.size(),L.t(context.scenario)])

static func advance(game) -> void:
	var context: Dictionary=game.model.s.get(Campaign.KEY,{})
	if context.is_empty() or not game.session_ended() or Campaign.at_end(context): return
	var next: Dictionary=Campaign.next_stage(context)
	var error: String=next.get("error","")
	if error.is_empty(): error=open_stage(game,next.pack,int(context.stage)+1,context.history+[Campaign.result(game.model)],int(context.get("player",0)))
	if not error.is_empty(): game.refuse(error)

## The last scenario is also the end of the campaign, so the report opens on that (T-116): [headline, totals], or [].
static func ending(game) -> Array:
	var context: Dictionary=game.model.s.get(Campaign.KEY,{})
	if context.is_empty() or not game.session_ended() or not Campaign.at_end(context): return []
	var played: Array=context.history+[Campaign.result(game.model)]
	var total=func(key: String) -> int: return played.reduce(func(sum,row): return sum+int(row[key]),0)
	return [L.f("Campaign finished: %s",[L.t(context.name)]),L.f("%d scenarios played. %d of %d orders on time in all. %s closing cash, all scenarios added together.",[played.size(),total.call("on_time"),total.call("orders"),L.money(total.call("cash"))])]

static func append_report(game, lines: Array[String]) -> void:
	var context: Dictionary=game.model.s.get(Campaign.KEY,{})
	if context.is_empty(): return
	var ended: bool=game.session_ended()
	var told: Array[String]=[place(game.model)]
	if ended and int(context.stage)==context.digests.size()-1 and Campaign.at_end(context):
		told.append(L.f("Campaign complete. You played all %d scenarios.",[context.digests.size()]))
		game.session_panels.pin_report_action(game.report_link(L.t("Play this campaign again"),func():
			var error: String=start(game,context.pack)
			if not error.is_empty(): game.refuse(error)))
	elif ended:
		var next: Dictionary=Campaign.next_stage(context)
		if next.has("error"): told.append(L.dynamic(next.error))
		else:
			told.append(L.f("Next: %s. It opens with its own floor, cash and stock.",[L.t(next.entry.name)]))
			if next.changed: told.append(L.t("This scenario changed after you started the campaign. You will play the new version."))
			game.session_panels.pin_report_action(game.report_link(L.f("Continue to %s",[L.t(next.entry.name)]),func(): advance(game)))
	var played: Array=context.history+([Campaign.result(game.model)] if ended else [])
	for index in played.size():
		var row: Dictionary=played[index]
		told.append(L.f("%d. %s: %d of %d orders on time, %s closing cash.",[index+1,L.t(row.name),int(row.on_time),int(row.orders),L.money(int(row.cash))]))
	SeasonUi.append_report(game,told)
	for index in told.size(): lines.insert(1+index,told[index])

## Names of the open shift and the saves that are part-way through this campaign and could not go on in `pack`.
static func stranded(game, pack: Dictionary) -> Array:
	var states: Array=[[L.t("the shift now open"),game.model.s]]
	for slot in 4:
		var data: Dictionary=game.read_slot(slot)
		if not data.is_empty(): states.append([game.slot_label(slot,data.get("name","")),data.current])
	return states.filter(func(row):
		var context: Dictionary=row[1].get(Campaign.KEY,{})
		return context.get("pack")==pack.id and int(context.stage)<context.digests.size()-1 and (not pack.has("campaign") or Campaign.next_in(pack,context).has("error"))).map(func(row): return row[0])

## The builder, empty or filled with an installed campaign to edit. `saved` runs with the pack's identifier once it is in the library.
static func open_builder(game, parent: Node, saved: Callable, editing: Dictionary={}) -> ConfirmationDialog:
	var offered: Array=ContentPack.scenarios()
	for row in game.casual_mode.built_in_cases():
		offered.append({"name":L.t(row[0]).left(80),"pack_id":L.t("built in"),"scenario":JSON.parse_string(FileAccess.get_file_as_string("res://Training/%s.json" % row[1]))})
	var chosen: Array=[] if editing.is_empty() else Campaign.stages(editing).map(func(entry): return {"name":entry.name,"scenario":entry.scenario,"season":Season.part(editing.get("season",{}),entry.id).duplicate(true)})
	var season: Dictionary=editing.get("season",{}).duplicate(true)
	season.erase("cases") # each scenario in the list carries its own part of the story
	var dialog=ConfirmationDialog.new()
	dialog.title="Make a campaign" if editing.is_empty() else "Edit campaign"
	dialog.ok_button_text="Save campaign" if editing.is_empty() else "Save changes"
	dialog.dialog_hide_on_ok=false
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var intro=wrapped(body,"Put two or more scenarios in the order they are played. Every scenario opens with its own floor, cash and stock.")
	intro.custom_minimum_size.x=560
	var title=LineEdit.new()
	title.name="CampaignName"
	title.accessibility_name="Campaign name"
	title.placeholder_text="Campaign name"
	title.max_length=80
	title.text=editing.get("name","")
	body.add_child(title)
	var add_row=HFlowContainer.new()
	body.add_child(add_row)
	var picker=OptionButton.new()
	picker.name="InstalledScenario"
	picker.accessibility_name="Scenario that is built in or from an installed pack"
	picker.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	picker.fit_to_longest_item=false
	picker.custom_minimum_size.x=220
	picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for entry in offered: picker.add_item("%s · %s" % [entry.name,entry.pack_id])
	add_row.add_child(picker)
	var add_installed: Button=button(add_row,"AddInstalled","Add")
	var add_file: Button=button(add_row,"AddScenarioFile","Add a scenario file…")
	add_file.tooltip_text="A scenario you saved in the site designer with Save the plan."
	var list=ItemList.new()
	list.name="CampaignOrder"
	list.accessibility_name="Scenarios in playing order"
	list.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	list.custom_minimum_size=Vector2(560,150)
	body.add_child(list)
	var order_row=HBoxContainer.new()
	body.add_child(order_row)
	var up: Button=button(order_row,"MoveUp","Move up")
	var down: Button=button(order_row,"MoveDown","Move down")
	var remove: Button=button(order_row,"RemoveScenario","Remove")
	var story: Button=button(order_row,"StoryOfCase","Story and clues…")
	var whole: Button=button(order_row,"StoryOfSeason","The season…")
	whole.tooltip_text="Tell one story over several scenarios, share out clues, and answer the players."
	whole.pressed.connect(func(): SeasonUi.edit_season(dialog,season))
	var feedback: Label=wrapped(body,"")
	feedback.name="CampaignFeedback"
	var selected=func() -> int: return -1 if list.get_selected_items().is_empty() else list.get_selected_items()[0]
	var update=func():
		var index: int=selected.call()
		up.disabled=index<1
		down.disabled=index<0 or index>=chosen.size()-1
		remove.disabled=index<0
		story.disabled=index<0
	var show_order=func(index: int):
		list.clear()
		for at in chosen.size(): list.add_item("%d. %s" % [at+1,chosen[at].name])
		if index>=0 and index<chosen.size(): list.select(index)
		update.call()
	var add=func(name: String, scenario: Dictionary):
		if chosen.size()>=Campaign.MAX_STAGES:
			feedback.text=Sound.refused(dialog,L.f("A campaign holds at most %d scenarios.",[Campaign.MAX_STAGES]))
			return
		chosen.append({"name":name,"scenario":scenario,"season":{}})
		show_order.call(chosen.size()-1)
		feedback.text=""
	var move=func(offset: int):
		var index: int=selected.call()
		var entry: Dictionary=chosen.pop_at(index)
		chosen.insert(index+offset,entry)
		show_order.call(index+offset)
	list.item_selected.connect(func(_index): update.call())
	add_installed.pressed.connect(func(): add.call(offered[picker.selected].name,offered[picker.selected].scenario))
	add_file.pressed.connect(func(): Exchange.open_json(dialog,ScenarioIo.MAX_TEXT*4,func(result: Dictionary):
		var checked: Dictionary=result if result.has("error") else ScenarioIo.parse(result.text)
		if checked.has("error"): feedback.text=Sound.refused(dialog,L.dynamic(checked.error))
		else:
			var scenario: Dictionary=JSON.parse_string(result.text)
			add.call(scenario.name,scenario)))
	up.pressed.connect(func(): move.call(-1))
	down.pressed.connect(func(): move.call(1))
	story.pressed.connect(func(): SeasonUi.edit_case(dialog,chosen[selected.call()].name,chosen[selected.call()].season))
	remove.pressed.connect(func():
		var index: int=selected.call()
		chosen.remove_at(index)
		show_order.call(mini(index,chosen.size()-1)))
	var store=func(pack: Dictionary):
		var error: String=L.dynamic(ContentPack.install(JSON.stringify(pack)).get("error",""))
		if not error.is_empty():
			feedback.text=Sound.refused(dialog,error)
			return
		dialog.hide()
		dialog.queue_free()
		saved.call(pack.id)
	var save=func(copy: bool):
		var name: String=title.text.strip_edges()
		var taken: Array=CaseLibrary.available().map(func(row): return row.id)
		if name.is_empty(): feedback.text=Sound.refused(dialog,L.t("Give the campaign a name."))
		elif chosen.size()<Campaign.MIN_STAGES: feedback.text=Sound.refused(dialog,L.t("Add at least two scenarios."))
		elif editing.is_empty(): store.call(Campaign.make(name,chosen,taken,season))
		elif copy and name==editing.name: feedback.text=Sound.refused(dialog,L.t("Give the copy a name of its own."))
		elif copy: store.call(Campaign.edited(editing,name,chosen,taken,season))
		else:
			var pack: Dictionary=Campaign.edited(editing,name,chosen,[],season)
			var lost: Array=stranded(game,pack)
			if lost.is_empty(): store.call(pack)
			else:
				var ask=ConfirmationDialog.new()
				ask.title="Replace the campaign?"
				ask.ok_button_text="Replace"
				ask.dialog_autowrap=true
				ask.dialog_text=L.f("%s has a new order, and this progress no longer matches it: %s.\nThose shifts still open and can be finished, but they cannot go on to the next scenario.\nTo keep them going, cancel and save your changes as a copy.",[name,", ".join(lost)])
				ask.confirmed.connect(func(): ask.queue_free(); store.call(pack))
				ask.get_label().custom_minimum_size.x=528
				DialogFit.present(dialog,ask,Vector2i(560,200))
				ask.get_cancel_button().grab_focus()
	dialog.confirmed.connect(save.bind(false))
	if not editing.is_empty():
		dialog.add_button("Save as a copy",false,"copy").name="SaveCopy"
		dialog.custom_action.connect(func(_action): save.call(true))
	show_order.call(-1)
	DialogFit.present(parent,dialog,Vector2i(600,420))
	title.grab_focus()
	return dialog

static func wrapped(parent: Control, text: String) -> Label:
	var label=Label.new()
	label.text=text
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

static func button(parent: Control, key: String, text: String) -> Button:
	var control=Button.new()
	control.name=key
	control.text=text
	parent.add_child(control)
	return control
