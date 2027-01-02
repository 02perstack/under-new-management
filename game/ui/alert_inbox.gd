extends RefCounted
## #222: alerts as notifications. Each new stoppage or risk (Investigation.alerts) raises one toast in a
## stack at the top right with a link to its cause, and is kept in an inbox with filters after it clears or
## is dismissed. An alert that stays open is one entry, however many times the floor refreshes; one that
## clears and returns reopens its entry with a count. The inbox is session state (not saved).

const L=preload("res://game/ui/localization.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Investigation=preload("res://game/ui/investigation.gd")
const Nodes=preload("res://game/ui/nodes.gd")

const MAX_TOASTS=2
const MAX_INBOX=80
const FILTERS=["All","Open","Resolved"]
const STACK_RECT=Rect2(858,0,270,0)

var main
var inbox: Array[Dictionary]=[]
var filter: String="All"
var stack: VBoxContainer
var model_id: int=0
var signature: String=""
var under_desk: bool=false


var messages
var false_messages
var suggestions


func _init(host) -> void:
	main=host
	messages=preload("res://game/ui/message_page.gd").new(host)
	false_messages=preload("res://game/ui/false_message_ui.gd").new(host)
	suggestions=preload("res://game/ui/suggestion_check_ui.gd").new(host)


static func key_of(alert: Dictionary) -> String:
	return "%s|%s|%d|%s" % [alert.category,alert.entity,int(alert.index),alert.issue]


## #669: a shortage gives a claim's answer away, so it stays open but unseen until the claim is settled.
func hidden(entry: Dictionary) -> bool: return main.model.ClaimWalk.active(main.model) and entry.issue=="Materials"

func kept() -> int: return inbox.filter(func(entry): return not hidden(entry)).size()


## The open alerts a player can see, the most urgent kinds first.
func visible_now() -> Array:
	var open: Array=inbox.filter(func(entry): return entry.open and not hidden(entry))
	open.sort_custom(func(a,b): return [Investigation.CATEGORIES.find(a.category),int(a.index)]<[Investigation.CATEGORIES.find(b.category),int(b.index)])
	return open


## Called from main.refresh(): folds the current alerts into the inbox and redraws the stack when it changed.
func update() -> void:
	if main.model==null: return
	if main.model.get_instance_id()!=model_id:
		model_id=main.model.get_instance_id()
		inbox.clear()
	var current: Dictionary={}
	for alert in Investigation.alerts(main): current[key_of(alert)]=alert
	var minute: int=int(main.model.s.minute)
	for entry in inbox:
		if entry.open and not current.has(entry.key) and not hidden(entry):
			entry.open=false
			entry.toast=false
			entry.cleared=minute
	for key in current:
		var existing: int=inbox.find_custom(func(entry): return entry.key==key)
		if existing>=0 and inbox[existing].open: continue
		var alert: Dictionary=current[key]
		var entry: Dictionary=inbox[existing] if existing>=0 else {"key":key,"count":0}
		entry.merge({"category":alert.category,"entity":alert.entity,"index":int(alert.index),"issue":alert.issue,"name":alert.name},true)
		entry.open=true
		entry.toast=true
		entry.raised=minute
		entry.cleared=-1
		entry.count=int(entry.count)+1
		if existing>=0: inbox.remove_at(existing)
		inbox.push_front(entry)
	if inbox.size()>MAX_INBOX: inbox.resize(MAX_INBOX)
	rebuild()


func toasts() -> Array[Dictionary]:
	var shown: Array[Dictionary]=[]
	# Most urgent first, newest first within a category, so only MAX_TOASTS rows never hide a safety stop (#69).
	# #432: during the guided shift one voice leads, so a promise at risk waits in Alerts. Stoppages still interrupt.
	var guiding: bool=main.shell!=null and main.shell.guiding()
	for category in Investigation.CATEGORIES:
		if guiding and category=="Delivery": continue
		for entry in inbox:
			if entry.open and entry.toast and entry.category==category and not hidden(entry): shown.append(entry)
	return shown


## The pop-ups to draw: promises with the same trouble share one, so four orders at risk do not fill the stack.
func grouped(shown: Array[Dictionary]) -> Array:
	var groups: Array=[]
	for entry in shown:
		var at: int=groups.find_custom(func(group): return entry.category=="Delivery" and group[0].category=="Delivery" and group[0].issue==entry.issue)
		if at>=0: groups[at].append(entry)
		else: groups.append([entry])
	return groups


func label(entry: Dictionary) -> String:
	var text: String=Investigation.alert_label(entry)
	return text+(" ×%d" % int(entry.count) if int(entry.count)>1 else "")


func rebuild() -> void:
	var shown: Array[Dictionary]=toasts()
	var wanted: bool=not shown.is_empty() and not main.build_mode and main.hud!=null and not main.hud.desk_open() and not beside_card()
	var groups: Array=grouped(shown)
	var told: Array=[]
	for group in groups.slice(0,MAX_TOASTS): told.append_array(group)
	var sig: String=str(wanted)+"|"+"|".join(told.map(func(entry): return label(entry)))+"|%d|%s" % [shown.size(),TranslationServer.get_locale()]
	if sig==signature: return
	signature=sig
	if stack==null:
		if main.hud==null: return
		stack=VBoxContainer.new()
		stack.name="AlertToasts"
		stack.add_theme_constant_override("separation",6)
		stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
		main.hud.root.add_child(stack)
	Nodes.clear_children(stack)
	if main.hud.least_text>0: stack.reset_size()
	stack.visible=wanted
	stack.position=Vector2(STACK_RECT.position.x+main.extra_width,main.hud.strip_under+68.0)
	stack.custom_minimum_size.x=STACK_RECT.size.x
	if not wanted: return
	for group in groups.slice(0,MAX_TOASTS): stack.add_child(toast_row(group))
	if groups.size()>MAX_TOASTS:
		var more=Button.new()
		more.text=L.f("+%d more · open the alert inbox",shown.size()-told.size())
		more.theme_type_variation="ChipButton"
		more.pressed.connect(open_inbox)
		stack.add_child(more)


## #62: a phone has no room for an open card, the notices and the floor. Alerts keeps their count meanwhile.
func beside_card() -> bool: return main.extra_width>0.0 and main.hud.worker_card.visible

## #1214: the stack moves left of the inspector card where the two would meet (a small window widens the card).
func place() -> void:
	# #62: a desk opens and closes without a refresh; the notices leave with it and come back.
	if (main.hud.desk_open() or beside_card())!=under_desk:
		under_desk=not under_desk
		rebuild()
	if stack==null or not stack.visible: return
	# #62: a small window draws the notices larger, at the right edge where they cover less floor.
	var words: Theme=UiTheme.text_theme(main.hud.least_text)
	if stack.theme!=words:
		stack.theme=words
		stack.reset_size()
	# The bar of a workshop lifts the camera buttons towards the notices, so those take fewer, longer lines.
	var wide: float=420.0 if main.hud.compact and main.hud.bar_height>0.0 else STACK_RECT.size.x
	if stack.custom_minimum_size.x!=wide:
		stack.custom_minimum_size.x=wide
		stack.reset_size()
	elif stack.size.y>stack.get_combined_minimum_size().y: stack.reset_size() # a wrapped line knows its height a frame after its width
	var card: Control=main.hud.worker_card
	var x: float=STACK_RECT.position.x+main.extra_width if words==null else 1420.0+main.extra_width-stack.size.x
	if card.visible: x=minf(x,card.position.x-stack.size.x-10.0)
	# #1223: a resize moves the top strip and its speed buttons without changing the alerts.
	var y: float=main.hud.strip_under+68.0
	if main.hud.speed_box.visible: y=maxf(y,main.hud.speed_box.get_global_rect().end.y+8.0)
	# #62: the words of a view stay readable above the notices.
	var words_of_view: Rect2=main.overlay_legend.get_global_rect()
	if main.overlay_legend.visible and words_of_view.end.x>x: y=maxf(y,words_of_view.end.y+8.0)
	if stack.position.y!=y: stack.position.y=y
	if stack.position.x!=x: stack.position.x=x

func toast_row(group: Array) -> Control:
	var entry: Dictionary=group[0]
	var panel=PanelContainer.new()
	var face: StyleBoxFlat=UiTheme.panel_style(UiTheme.INK,10,UiTheme.INK,2,0)
	face.set_content_margin_all(2)
	panel.add_theme_stylebox_override("panel",face)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",4)
	panel.add_child(row)
	var jump_link=Button.new()
	# The reason on the first line, what it is about under it (#62); a long name wraps, so nothing is cut. The inbox keeps the category.
	jump_link.text="! %s\n%s" % [L.t(entry.issue),Investigation.alert_name(entry)]+(" ×%d" % int(entry.count) if int(entry.count)>1 else "")
	jump_link.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	jump_link.flat=true
	jump_link.alignment=HORIZONTAL_ALIGNMENT_LEFT
	jump_link.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	jump_link.add_theme_color_override("font_color",UiTheme.CREAM)
	jump_link.add_theme_color_override("font_hover_color",UiTheme.FLOOR_GOLD)
	jump_link.tooltip_text=label(entry)+"\n"+L.t("Go to the cause: opens the investigation card and centres the floor on it.")
	if group.size()>1:
		jump_link.text="! %s ×%d\n%s" % [L.t(entry.issue),group.size()," · ".join(group.map(func(item): return "#%02d" % (int(item.index)+1)))]
		jump_link.tooltip_text="\n".join(group.map(label))
	jump_link.pressed.connect(func():
		if group.size()>1: open_inbox()
		else: jump(entry))
	row.add_child(jump_link)
	var close=Button.new()
	close.text="×"
	close.flat=true
	close.add_theme_color_override("font_color",UiTheme.CREAM)
	close.tooltip_text=L.t("Dismiss this notification. It stays in the alert inbox.")
	close.pressed.connect(func():
		for item in group: item.toast=false
		rebuild())
	row.add_child(close)
	return panel


func dismiss(entry: Dictionary) -> void:
	entry.toast=false
	rebuild()


## Takes the player to the cause: centres the floor on the machine or person, then opens its investigation card.
func jump(entry: Dictionary) -> void:
	entry.toast=false
	var model=main.model
	match str(entry.entity):
		"machine":
			if int(entry.index)<model.s.stations.size():
				main.selected_station=int(entry.index)
				main.floor_camera.centre_floor(model.cell_vec(model.s.stations[int(entry.index)].cell))
		"person":
			if int(entry.index)<model.s.workers.size(): main.floor_camera.centre_floor(model.cell_vec(model.s.workers[int(entry.index)].cell))
	main.inspector_history.clear()
	main.inspector_history.push(main,Callable(),main.alerts_button)
	main.report_dialogs.investigate(str(entry.entity),int(entry.index))
	rebuild()


func filtered() -> Array[Dictionary]:
	var found: Array[Dictionary]=[]
	for entry in inbox:
		var keep: bool=filter=="All" or (filter=="Open" and entry.open) or (filter=="Resolved" and not entry.open) or entry.category==filter
		if keep and not hidden(entry): found.append(entry)
	return found


func open_inbox() -> void:
	if not main.report_panel.visible: main.inspector_history.clear()
	if not main.inspector_history.has_entries(main): main.inspector_history.push(main,Callable(),main.alerts_button)
	show_inbox()


func show_inbox() -> void:
	var dialogs=main.report_dialogs
	dialogs.clear_report_links()
	main.session_panels.set_report_style("ALERT INBOX")
	var rows: Array[Dictionary]=filtered()
	main.report_text.text=L.f("Alert inbox · %s · %d of %d. Select an alert to go to its cause.",[L.t(filter),rows.size(),kept()]) if kept()>0 else L.t(Investigation.no_alerts(main.model) if main.model.ClaimWalk.active(main.model) else "No alerts yet. Stoppages and risks are kept here once raised.")
	for name in FILTERS+Investigation.CATEGORIES:
		var chip: Button=dialogs.report_link(("• " if name==filter else "")+L.t(name),func():
			filter=name
			show_inbox())
		chip.toggle_mode=true
		chip.set_pressed_no_signal(name==filter)
		chip.name="InboxFilter"+name
	if main.model.s.has(main.model.MessageDesk.KEY): # #1600: what people write, beside what the floor reports by itself
		dialogs.report_navigation_link(L.f("Messages (%d unread)",main.model.MessageDesk.unread(main.model)),show_inbox,func(): messages.open())
	dialogs.report_navigation_link(L.t("Practise: is this message real?"),show_inbox,func(): false_messages.open()) # #1737
	dialogs.report_navigation_link(L.t("Practise: check an automatic suggestion"),show_inbox,func(): suggestions.open()) # #1725
	for entry in rows:
		var status: String=L.t("open") if entry.open else L.f("cleared at minute %d",int(entry.cleared))
		dialogs.report_navigation_link("%s  ·  %s" % [label(entry),status],show_inbox,func(): jump(entry))
	dialogs.open_detail_report()
