extends CanvasLayer
## "Run a workshop" (#65): pick a session, start its case and count down real time. When time ends the shift stops,
## the result is written to user data and no further simulated minute runs while the session is open.

const Session=preload("res://game/sim/workshop_session.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const NODE="WorkshopSession"

var game
var pack: Dictionary
var left_msec: int
var last_msec: int
var paused: bool=false
var expired: bool=false
var clock: Label
var panel: PanelContainer

static func open(host) -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="Run a workshop"
	dialog.ok_button_text="Start session"
	dialog.set_meta("discards",host.has_unsaved_progress())
	dialog.dialog_hide_on_ok=false
	dialog.theme=UiTheme.build()
	host.add_child(dialog)
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var picker=OptionButton.new()
	picker.name="SessionPicker"
	picker.accessibility_name="Session pack"
	body.add_child(picker)
	var briefing=Label.new()
	briefing.name="SessionBriefing"
	briefing.custom_minimum_size=Vector2(520,190)
	briefing.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(briefing)
	var packs: Array=[]
	var add=func(entry: Dictionary):
		packs.append(entry)
		picker.add_item(entry.name)
	for index in Session.PREPARED.size(): add.call(Session.prepared(index))
	var describe=func(index: int):
		var entry: Dictionary=packs[index]
		var lines: Array=[L.f("Time limit: %d minutes. Session code %s.",[int(entry.minutes),Session.code(entry)]),
			L.t("The timer may be paused." if entry.pause_allowed else "The timer cannot be paused."),L.t("Objectives:")]
		for objective in entry.objectives: lines.append("• "+L.t(str(objective)))
		lines.append(L.t("Starting replaces the current unsaved shift."))
		briefing.text="\n".join(lines)
	picker.item_selected.connect(describe)
	describe.call(0)
	var files=HBoxContainer.new()
	body.add_child(files)
	var browse=Button.new()
	browse.text="Open session pack…"
	browse.pressed.connect(func(): Exchange.open_json(dialog,Session.MAX_BYTES,func(outcome: Dictionary):
		if outcome.has("error"):
			briefing.text=outcome.error
			return
		var checked: Dictionary=Session.parse(outcome.text)
		if checked.has("error"):
			briefing.text=checked.error
			return
		add.call(checked.pack)
		picker.select(picker.item_count-1)
		describe.call(picker.selected)))
	files.add_child(browse)
	var share=Button.new()
	share.text="Save this session pack…"
	share.pressed.connect(func(): Exchange.save_json(dialog,"%s.json" % packs[picker.selected].id,JSON.stringify(packs[picker.selected],"\t"),func(outcome: Dictionary):
		if outcome.has("error"): briefing.text=outcome.error))
	files.add_child(share)
	dialog.confirmed.connect(func():
		var error: String=start(host,packs[picker.selected])
		if error.is_empty(): dialog.queue_free()
		else: briefing.text=error)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered()

static func start(host, entry: Dictionary) -> String:
	var checked: Dictionary=Session.parse(JSON.stringify(entry))
	if checked.has("error"): return checked.error
	var error: String=host.start_workplace_case(JSON.stringify(checked.pack.scenario))
	if not error.is_empty(): return error
	var old=host.get_node_or_null(NODE)
	if old!=null:
		host.remove_child(old)
		old.queue_free()
	var node=new()
	node.name=NODE
	node.game=host
	node.pack=checked.pack
	host.add_child(node)
	return ""

func _ready() -> void:
	layer=20
	# Runs before the floor, so an expired session stops the clock before a tick is taken.
	process_priority=-100
	left_msec=int(pack.minutes)*60000
	last_msec=Time.get_ticks_msec()
	panel=PanelContainer.new()
	panel.theme=UiTheme.build()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
	panel.grow_vertical=Control.GROW_DIRECTION_BEGIN
	add_child(panel)
	var row=HBoxContainer.new()
	panel.add_child(row)
	clock=Label.new()
	clock.name="SessionClock"
	row.add_child(clock)
	if pack.pause_allowed:
		var pause=Button.new()
		pause.name="PauseTimer"
		pause.text="Pause timer"
		pause.toggle_mode=true
		pause.toggled.connect(func(on: bool):
			paused=on
			if on: game.running=false)
		row.add_child(pause)
	var end=Button.new()
	end.name="EndSession"
	end.text="End session"
	end.pressed.connect(confirm_end)
	row.add_child(end)
	show_clock()

func _process(_delta: float) -> void:
	var now: int=Time.get_ticks_msec()
	advance(now-last_msec)
	last_msec=now

func advance(msec: int) -> void:
	if expired or paused:
		game.running=false
		return
	left_msec=maxi(0,left_msec-msec)
	show_clock()
	if left_msec==0: expire()

func show_clock() -> void:
	var seconds: int=ceili(left_msec/1000.0)
	clock.text=L.f("Workshop %s · %02d:%02d left",[Session.code(pack),seconds/60,seconds%60])

func expire() -> void:
	expired=true
	game.running=false
	game.refresh()
	var outcome: Dictionary=Session.result(pack,game.model)
	var text: String=JSON.stringify(outcome,"\t")
	var path: String="user://workshop-result-%s.json" % outcome.code
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_string(text)
	clock.text=L.f("Workshop %s · time is up",outcome.code)
	var dialog=AcceptDialog.new()
	dialog.name="SessionResult"
	dialog.title="Time is up"
	dialog.ok_button_text="Close"
	dialog.theme=panel.theme
	dialog.dialog_text=L.f("Minute %d: %d delivered, %d on time, %d orders still open, cash %s.",[outcome.minute,outcome.delivered,outcome.on_time,outcome.open_orders,L.money(outcome.cash)])
	if file==null: dialog.dialog_text+="\n"+L.t("The result could not be written. Save it with the button below.")
	dialog.add_button("Save result file…",true,"save")
	dialog.custom_action.connect(func(_action): Exchange.save_json(dialog,"workshop-result.json",text,func(_saved): pass))
	add_child(dialog)
	dialog.popup_centered()

func confirm_end() -> void:
	var dialog=ConfirmationDialog.new()
	dialog.title="End session"
	dialog.dialog_text="End the workshop timer? The shift stays on the floor."
	dialog.theme=panel.theme
	add_child(dialog)
	dialog.confirmed.connect(queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
