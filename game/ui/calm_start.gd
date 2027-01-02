extends RefCounted
## #1699: what a new player does not need in the first hour stays folded until they ask for it. Nothing is removed: one
## button on the page shows the rest, for good, and Settings has the same choice. Only a first launch turns this on, so a
## player who knows the pages keeps them whole. docs/planning/first-hour-screens.md has the count and the reasons.
const L=preload("res://game/ui/localization.gd")
const SECTION="interface"
## Screen -> the buttons that wait, by their English caption.
const LATER={
	"title":["Create","Load game","Credits"],
	"door_Learn":["An ordinary day or a change","A visit before the design","A part that failed","Seconds out of a line","A lid that does not leak","A door and odd parts","Method modules","Role days","My next cases","My decisions and rules","A method for somebody else","My practice journal"],
	"door_Play":["Industry Circuit","Today's challenge","Market","Container terminal","Play together"],
	"door_Train others":["Run a live exercise","Cohort and course view (instructor)","Team results (class comparison)"],
	"door_Create":["Gallery of finished places","Make a campaign","Brand pack"]}

static func on(shell) -> bool: return bool(shell.settings.get_value(SECTION,"calm",false))

## The pages that are whole again start folded anew when a player chooses the calmer screen in Settings.
static func turn(shell, calm: bool) -> void:
	shell.settings.set_value(SECTION,"calm",calm)
	shell.settings.set_value(SECTION,"shown_pages",[])
	shell.store_settings()

static func shown(shell) -> Array:
	var pages=shell.settings.get_value(SECTION,"shown_pages",[])
	return pages if pages is Array else []

## Called when a page has all its buttons.
static func fold(shell) -> void:
	var page: String=shell.screen
	if not on(shell) or page in shown(shell): return
	var later: Array=LATER[page].map(func(caption): return L.t(caption))
	var held: Array=shell.menu_box.find_children("*","Button",true,false).filter(func(button): return button.text.get_slice("\n",0) in later)
	if held.is_empty(): return
	for button in held: button.hide()
	shell.add_action(L.f("Show everything (%d more)",[held.size()]),func(): unfold(shell,page,held)).name="ShowEverything"

static func unfold(shell, page: String, held: Array) -> void:
	shell.settings.set_value(SECTION,"shown_pages",shown(shell)+[page])
	shell.store_settings()
	shell.menu_box.get_node("ShowEverything").hide()
	for button in held: button.show()
	shell.update_menu_layout()
	shell.update_tab_order()
	held[0].grab_focus()
