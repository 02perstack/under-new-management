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
var report_actions: GridContainer
var inventory_scroll: ScrollContainer
var crew_scroll: ScrollContainer
var previous_focus: WeakRef
var focus_ring: StyleBoxFlat
var report_header: Label
var report_totals: Container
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
	var report_body: Control=host.report_text.get_parent()
	report_body.add_child(report_totals)
	report_body.move_child(report_totals,0)
	var illustration=ScreenArt.attach(report_body,"review")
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
	var crew_header=make_header(crew_content,0)
	crew_header.text="CREW CLIPBOARD"
	# #327: list on the left, key figures as cards in the middle, the panel's text as the detail on the right.
	cards["business"]=make_cards()
	PanelLayout.arrange(business_content,[business_header],cards["business"],host.business_text)
	cards["crew"]=make_cards()
	PanelLayout.arrange(crew_content,[crew_header],cards["crew"],host.people_text)
	PanelLayout.arrange(report_body,[illustration],report_totals,host.report_text)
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
	grid.columns=2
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
	report_header.text=kind
	var paper: bool=kind=="SHIFT REPORT"
	report_totals.visible=paper
	var can_export: bool=paper or kind=="GHOST TRIAL REPORT"
	for action in report_actions.get_children():
		if action==host.report_replay or action==host.report_back: continue
		action.visible=can_export
	var terminal: bool=kind in ["STOCK TERMINAL","DOCK TERMINAL","SHIPPING TERMINAL"]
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
	report_header.add_theme_color_override("font_color",UiTheme.INK)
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
func set_report_totals(on_time: int, late: int, open_orders: int) -> void:
	# #327: the shift report's key figures; with a Ghost baseline running they carry the comparison.
	var ghost=host.ghost
	var s: Dictionary=host.model.s
	var pairs: Array=[[str(on_time),L.t("On time")],[str(late),L.t("Late") if ghost==null else L.f("Late · Ghost %d",ghost.s.late)],[str(open_orders),L.t("Open")]]
	if ghost!=null:
		pairs.append([str(s.completed),L.f("Shipped · Ghost %d",ghost.s.completed)])
		pairs.append([L.signed_money(int(s.cash-ghost.s.cash)),L.t("Cash vs Ghost")])
	host.hud.set_figures(report_totals,pairs)


func open_report() -> void:
	host.report_text.text=L.show(host.report_text.text)
	host.report_panel.show()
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
	for row in panel.find_children("PanelLayout","BoxContainer",true,false): PanelLayout.fit(row,minf(logical.x-48.0,800.0*sqrt(text_scale)),font_extra>0 or text_scale>1.25)
	var width=690.0 if panel==host.inventory_panel or panel==host.people_panel else 800.0
	var available=Vector2(maxf(1.0,logical.x-48.0),maxf(1.0,logical.y-172.0))
	var preferred_height=500.0 if panel==host.people_panel else (540.0 if panel==host.inventory_panel else 660.0)
	var target=Vector2(minf(available.x,width*sqrt(text_scale)),minf(available.y,preferred_height))
	if panel==host.report_panel:
		report_actions.columns=2 if target.x>=650.0 else 1
	panel.size=target
	panel.position=Vector2((logical.x-target.x)*0.5,96.0+(available.y-target.y)*0.5)

func size_content(parent: Node, text_scale: float, font_extra: int) -> void:
	for child in parent.get_children():
		if child is Label or child is BaseButton:
			if not child.has_meta(FONT_META):
				child.set_meta(FONT_META,child.get_theme_font_size("font_size"))
				if child is BaseButton: child.add_theme_stylebox_override("focus",focus_ring)
			child.add_theme_font_size_override("font_size",roundi((int(child.get_meta(FONT_META))+font_extra)*text_scale))
		if (child is Label and child!=report_header) or (child is Button and not child is OptionButton and not child.has_meta("pinned_back") and not child.get_parent() is HFlowContainer):
			child.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		size_content(child,text_scale,font_extra)

func visibility_changed(panel: PanelContainer) -> void:
	if panel.visible:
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
