extends RefCounted
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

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

## Opens a page under `page`, so that Escape and Back return to `page` and not further up (T-022).
func step(host, page: String, reopen: Callable, action: Callable) -> void:
	push(host,reopen)
	entries.back().merge({"page":page,"caption":"Back to the list"},true)
	action.call()

## The page's own link back to `page`: up the pages it came from when `page` is one of them, else straight to it.
func up(host, page: String, show: Callable) -> void:
	discard_stale_entries(host)
	var at: int=entries.rfind_custom(func(entry): return entry.get("page","")==page)
	if at<0: return show.call()
	entries[at].ask=entries.back().get("ask","")
	entries.resize(at+1)
	back(host)

## What to ask before this page is left, "" for nothing.
func guard(question: String) -> void:
	if not entries.is_empty(): entries.back().ask=question

func has_entries(host) -> bool:
	discard_stale_entries(host)
	return not entries.is_empty()

func clear() -> void:
	entries.clear()
	revision+=1

func discard_stale_entries(host) -> void:
	if not entries.is_empty() and entries.back().model.get_ref()!=host.model:
		clear()

## `sure`: the player has answered the question that a page asks before it is left (`ask` in its entry).
func back(host, sure: bool=false) -> bool:
	if restoring or not has_entries(host): return false
	var question: String=entries.back().get("ask","")
	if not sure and not question.is_empty():
		host.shell.confirm_discard(L.t(question),func(): back(host,true),L.t("You can go on from this decision later."))
		return true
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

## The close button of a panel leaves every page at once: to the menu when the pages came from there (`home` in the
## first entry), else to the floor. A page that asks before Back leaves it asks here too.
func leave(host, panel: Control, sure: bool=false) -> void:
	var question: String=entries.back().get("ask","") if has_entries(host) else ""
	if not sure and not question.is_empty():
		host.shell.confirm_discard(L.t(question),func(): leave(host,panel,true),L.t("You can go on from this decision later."))
		return
	if panel==host.report_panel and has_entries(host) and entries[0].get("home",false):
		entries.resize(1)
		back(host,true)
		return
	clear()
	panel.hide()

func finish_back(host_ref: WeakRef, focus_ref: WeakRef, scroll: int, restored_revision: int, model_ref: WeakRef) -> void:
	var host=host_ref.get_ref()
	if not is_instance_valid(host) or revision!=restored_revision or model_ref.get_ref()!=host.model: return
	if host.report_panel.visible: host.report_scroll.scroll_vertical=scroll
	var focus=focus_ref.get_ref()
	if focusable(focus): focus.grab_focus()

func focusable(control) -> bool:
	return UiTheme.focusable(control)
