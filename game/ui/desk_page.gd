extends RefCounted
## Shared page plumbing for the management desks (finance, people, safety and quality): each desk page
## clears the report links, styles the panel, lists its lines, offers links and returns to its desk.

const L=preload("res://game/ui/localization.gd")
const PageChart=preload("res://game/ui/page_chart.gd")

var main
var page: String="desk"

func _init(host) -> void:
	main=host

func model():
	return main.model

func link(label: String, action: Callable) -> Button:
	var button: Button=main.report_dialogs.report_link(label,action)
	button.focus_mode=Control.FOCUS_ALL
	return button

func heading(title: String) -> void:
	main.session_panels.link_heading(title)

var shown_state: int=0

func act(message: String, reopen: Callable) -> void:
	# An action that changed nothing was refused (ACC-970).
	main.answer(message if main.model.s.hash()==shown_state else "",message)
	main.refresh()
	reopen.call()

## The desk whose ribbon and paper every page of this surface wears; "" keeps the page's own.
func desk_title() -> String:
	return ""

func begin(title: String, name: String) -> void:
	page=name
	shown_state=main.model.s.hash()
	main.report_dialogs.clear_report_links()
	main.session_panels.set_report_style(title,desk_title())

## Shows `lines` and puts keyboard focus on the first link.
func finish(lines: Array) -> void:
	main.report_text.text="\n".join(lines)
	main.report_dialogs.open_detail_report()
	var links: Array=main.report_links.get_children().filter(func(node): return node is Button and node.visible)
	if not links.is_empty():
		var first: Button=links[0]
		var listings=main.session_panels.briefing.get_node_or_null("DistrictListings")
		if listings!=null: return # Keep the map in view. Tab moves from Back into its pins.
		(func():
			# A page with a chart opens on it: focusing a link below would scroll the chart away. Focus stays on Back.
			if main.session_panels.briefing.get_children().any(func(part): return part is PageChart): main.report_scroll.scroll_vertical=0
			elif is_instance_valid(first) and first.is_inside_tree() and first.is_visible_in_tree():
				first.grab_focus()
				settle_scroll(first)).call_deferred()

## A page opens at its top, scrolled only as far as its first button needs. The columns get their final width a frame or
## two later, so it looks again then, unless somebody scrolled in between.
func settle_scroll(first: Button) -> void:
	var at: int=-1
	for frame in 2:
		await main.get_tree().process_frame
		if not is_instance_valid(main) or not main.is_inside_tree(): return
		if not is_instance_valid(first) or not first.has_focus(): return
		var scroll: ScrollContainer=main.report_scroll
		if at>=0 and scroll.scroll_vertical!=at: return
		scroll.scroll_vertical=0
		scroll.ensure_control_visible(first)
		at=scroll.scroll_vertical

## An action that only a named person may take. With nobody named at work, the page leads to naming somebody instead of a button that is refused.
func authority_link(caption: String, by: int, action: Callable, reopen: Callable) -> void:
	if by>=0: link(L.f(caption,[worker_name(by)]),action)
	elif model().s.has("business") and not main.report_links.get_children().any(func(node): return node.has_meta("names_lead") and not node.is_queued_for_deletion()):
		link(L.t("Name who may approve a restart"),func(): name_lead(reopen)).set_meta("names_lead",true)

func name_lead(reopen: Callable) -> void:
	begin("WHO MAY APPROVE A RESTART","name_lead")
	for index in model().s.workers.size():
		if model().SafetyIncidents.present(model(),index): link(L.f("Name %s as business lead",[worker_name(index)]),func(): act(model().name_business_lead(index),reopen))
	link(L.t("Back"),reopen)
	finish([L.t("Nobody who may approve a restart is named and at work. The machine stays off until one person is, so that everybody knows whose yes counts. You can change the lead at any time under Business.")])

## Who did something that is on record: -1 stands for somebody whose place in the crew went with them to another site.
func recorded_name(index: int) -> String: return worker_name(index) if index>=0 else L.t(model().SafetyIncidents.ELSEWHERE)

func worker_name(index: int) -> String:
	return str(model().s.workers[index].name) if index>=0 and index<model().s.workers.size() else L.t("nobody")
