extends RefCounted
## #207: put a campaign together from your own or installed scenarios, play its scenarios one after another, and see
## where you are. The campaign is an ordinary scenario pack, so the library saves it to a file, installs and removes it.

const L=preload("res://game/ui/localization.gd")
const Campaign=preload("res://game/sim/player_campaign.gd")
const ContentPack=preload("res://game/sim/content_pack.gd")
const ScenarioIo=preload("res://game/sim/scenario_io.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const DialogFit=preload("res://game/ui/dialog_fit.gd")
const Sound=preload("res://game/audio/workshop_audio.gd")

## Starts an installed campaign at its first scenario. Returns why not, or "".
static func start(game, pack_id: String) -> String:
	var found: Dictionary=Campaign.find(pack_id,pack_id)
	return found.error if found.has("error") else open_stage(game,found.pack,0,[])

static func open_stage(game, pack: Dictionary, index: int, history: Array) -> String:
	var error: String=game.start_workplace_case(JSON.stringify(Campaign.stages(pack)[index].scenario))
	if not error.is_empty(): return error
	game.model.set_record(Campaign.KEY,Campaign.context_for(pack,index,history))
	game.ghost=game.model.copy_model()
	game.opening_shift=game.model.s.duplicate(true)
	game.save_game(3)
	game.set_status(place(game.model))
	game.refresh()
	return ""

## "My campaign · scenario 2 of 3: Night shift", or "" outside a player's campaign.
static func place(model) -> String:
	var context: Dictionary=model.s.get(Campaign.KEY,{})
	return "" if context.is_empty() else L.f("%s · scenario %d of %d: %s",[context.name,int(context.stage)+1,context.digests.size(),context.scenario])

static func advance(game) -> void:
	var context: Dictionary=game.model.s.get(Campaign.KEY,{})
	if context.is_empty() or not game.session_ended() or int(context.stage)>=context.digests.size()-1: return
	var next: Dictionary=Campaign.next_stage(context)
	var error: String=next.get("error","")
	if error.is_empty(): error=open_stage(game,next.pack,int(context.stage)+1,context.history+[Campaign.result(game.model)])
	if not error.is_empty(): game.refuse(error)

static func append_report(game, lines: Array[String]) -> void:
	var context: Dictionary=game.model.s.get(Campaign.KEY,{})
	if context.is_empty(): return
	var ended: bool=game.session_ended()
	var told: Array[String]=[place(game.model)]
	if ended and int(context.stage)==context.digests.size()-1:
		told.append(L.f("Campaign complete. You played all %d scenarios.",[context.digests.size()]))
	elif ended:
		var next: Dictionary=Campaign.next_stage(context)
		if next.has("error"): told.append(L.dynamic(next.error))
		else:
			told.append(L.f("Next: %s. It opens with its own floor, cash and stock.",[next.entry.name]))
			if next.changed: told.append(L.t("This scenario changed after you started the campaign. You will play the new version."))
			game.session_panels.pin_report_action(game.report_link(L.f("Continue to %s",[next.entry.name]),func(): advance(game)))
	var played: Array=context.history+([Campaign.result(game.model)] if ended else [])
	for index in played.size():
		var row: Dictionary=played[index]
		told.append(L.f("%d. %s: %d of %d orders on time, %s closing cash.",[index+1,row.name,int(row.on_time),int(row.orders),L.money(int(row.cash))]))
	for index in told.size(): lines.insert(1+index,told[index])

## The builder. `saved` runs with the new pack's identifier once the campaign is in the library.
static func open_builder(parent: Node, saved: Callable) -> ConfirmationDialog:
	var installed: Dictionary=ContentPack.load_installed()
	var offered: Array=ContentPack.scenarios(installed.packs)
	var chosen: Array=[]
	var dialog=ConfirmationDialog.new()
	dialog.title="Make a campaign"
	dialog.ok_button_text="Save campaign"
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
	body.add_child(title)
	var add_row=HFlowContainer.new()
	body.add_child(add_row)
	var picker=OptionButton.new()
	picker.name="InstalledScenario"
	picker.accessibility_name="Scenario from an installed pack"
	picker.auto_translate_mode=Node.AUTO_TRANSLATE_MODE_DISABLED
	picker.fit_to_longest_item=false
	picker.custom_minimum_size.x=220
	picker.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for entry in offered: picker.add_item("%s · %s" % [entry.name,entry.pack_id])
	if offered.is_empty(): picker.add_item(L.t("No scenario packs installed yet"))
	picker.disabled=offered.is_empty()
	add_row.add_child(picker)
	var add_installed: Button=button(add_row,"AddInstalled","Add")
	add_installed.disabled=offered.is_empty()
	var add_file: Button=button(add_row,"AddScenarioFile","Add a scenario file…")
	add_file.tooltip_text="A scenario you saved in the site designer with Save scenario JSON."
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
	var feedback: Label=wrapped(body,"")
	feedback.name="CampaignFeedback"
	var selected=func() -> int: return -1 if list.get_selected_items().is_empty() else list.get_selected_items()[0]
	var update=func():
		var index: int=selected.call()
		up.disabled=index<1
		down.disabled=index<0 or index>=chosen.size()-1
		remove.disabled=index<0
	var show_order=func(index: int):
		list.clear()
		for at in chosen.size(): list.add_item("%d. %s" % [at+1,chosen[at].name])
		if index>=0 and index<chosen.size(): list.select(index)
		update.call()
	var add=func(name: String, scenario: Dictionary):
		if chosen.size()>=Campaign.MAX_STAGES:
			feedback.text=Sound.refused(dialog,L.f("A campaign holds at most %d scenarios.",[Campaign.MAX_STAGES]))
			return
		chosen.append({"name":name,"scenario":scenario})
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
	remove.pressed.connect(func():
		var index: int=selected.call()
		chosen.remove_at(index)
		show_order.call(mini(index,chosen.size()-1)))
	dialog.confirmed.connect(func():
		var name: String=title.text.strip_edges()
		var error: String=""
		if name.is_empty(): error=L.t("Give the campaign a name.")
		elif chosen.size()<Campaign.MIN_STAGES: error=L.t("Add at least two scenarios.")
		else:
			var pack: Dictionary=Campaign.make(name,chosen,installed.packs.map(func(row): return row.id))
			error=L.dynamic(ContentPack.install(JSON.stringify(pack)).get("error",""))
			if error.is_empty():
				dialog.hide()
				dialog.queue_free()
				saved.call(pack.id)
				return
		feedback.text=Sound.refused(dialog,error))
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
