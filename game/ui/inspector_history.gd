extends RefCounted

var entries: Array[Dictionary]=[]
var restoring: bool=false
var revision: int=0

func push(host, reopen: Callable=Callable(), opener: Control=null) -> void:
	if restoring: return
	discard_stale_entries(host)
	if opener==null: opener=host.get_viewport().gui_get_focus_owner()
	var report_button: String=""
	if opener is Button and host.report_links.is_ancestor_of(opener):
		report_button=opener.text
	entries.append({
		"model":weakref(host.model),
		"pan":host.pan,
		"zoom":host.zoom,
		"station":host.selected_station,
		"drawer":host.active_drawer,
		"scroll":host.report_scroll.scroll_vertical,
		"focus":weakref(opener) if opener!=null else null,
		"report_button":report_button,
		"reopen":reopen,
	})
	revision+=1

func has_entries(host) -> bool:
	discard_stale_entries(host)
	return not entries.is_empty()

func clear() -> void:
	entries.clear()
	revision+=1

func discard_stale_entries(host) -> void:
	if not entries.is_empty() and entries.back().model.get_ref()!=host.model:
		clear()

func back(host) -> bool:
	if restoring or not has_entries(host): return false
	var entry: Dictionary=entries.pop_back()
	revision+=1
	restoring=true
	host.report_panel.hide()
	host.people_panel.hide()
	host.inventory_panel.hide()
	host.pan=entry.pan
	host.zoom=entry.zoom
	var station: int=entry.station
	host.selected_station=station if station>=0 and station<host.model.s.stations.size() else -1
	host.set_floor_drawer(entry.drawer,false)
	var reopen: Callable=entry.reopen
	var focus=null
	if reopen.is_valid(): focus=reopen.call()
	host.refresh()
	restoring=false
	if not focusable(focus) and entry.focus!=null: focus=entry.focus.get_ref()
	if not focusable(focus) and not entry.report_button.is_empty():
		for button in host.report_links.get_children():
			if button is Button and button.text==entry.report_button:
				focus=button
				break
	if not focusable(focus): focus=host.play_button
	finish_back.call_deferred(weakref(host),weakref(focus),entry.scroll,revision,entry.model)
	return true

func finish_back(host_ref: WeakRef, focus_ref: WeakRef, scroll: int, restored_revision: int, model_ref: WeakRef) -> void:
	var host=host_ref.get_ref()
	if not is_instance_valid(host) or revision!=restored_revision or model_ref.get_ref()!=host.model: return
	if host.report_panel.visible: host.report_scroll.scroll_vertical=scroll
	var focus=focus_ref.get_ref()
	if focusable(focus): focus.grab_focus()

func focusable(control) -> bool:
	return is_instance_valid(control) and control is Control and control.is_visible_in_tree() \
		and not control.is_queued_for_deletion() and control.focus_mode!=Control.FOCUS_NONE \
		and not (control is BaseButton and control.disabled)
