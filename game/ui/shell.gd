extends Control
const LayoutTest=preload("res://game/sim/layout_trial.gd")
const LegalBasis=preload("res://game/sim/safety_basis.gd")
const EveningUi=preload("res://game/ui/evening_ui.gd")
const Reviews=preload("res://game/sim/review_register.gd")
const Company=preload("res://game/sim/company.gd")
const SiteLook=preload("res://game/sim/site_look.gd")
const CompanyFields=preload("res://game/ui/company_fields.gd")
const Insights=preload("res://game/ui/report_insights.gd")
const SaveThumbnail=preload("res://game/ui/save_thumbnail.gd")
const WorkshopAudio=preload("res://game/audio/workshop_audio.gd")
const TranslationUi=preload("res://game/ui/translation_pack_ui.gd")
const BrandPack=preload("res://game/ui/brand_pack.gd")
const GalleryUi=preload("res://game/ui/gallery_ui.gd")
const WorkshopSession=preload("res://game/ui/workshop_session_ui.gd")
const FirstSession=preload("res://game/ui/first_session_ui.gd")
const LiveExercisePage=preload("res://game/ui/live_exercise_page.gd")
const DeliveryRequest=preload("res://game/ui/delivery_request_ui.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const Builder=preload("res://game/ui/builder_actions.gd")
const L=preload("res://game/ui/localization.gd")
## Settings note on what the Spanish translation covers (ACC-030); kept in step with ACC-022/030.
const LOCALE_NOTE="The Spanish was written with AI tools. No native speaker has checked it yet."
const CampaignMapArt=preload("res://game/render/campaign_map_art.gd")
const Nodes=preload("res://game/ui/nodes.gd")
const IndustryCampaign=preload("res://game/sim/industry_campaign.gd")
const ScenarioStarsUi=preload("res://game/ui/scenario_stars_ui.gd")
const SimpleMode=preload("res://game/ui/simple_mode.gd")
const CalmStart=preload("res://game/ui/calm_start.gd")
const SmallFloor=preload("res://game/ui/small_floor_ui.gd")
const CoopHost=preload("res://game/coop_host.gd")
const SeededChallenge=preload("res://game/sim/seeded_challenge.gd")
const CrewRaceUi=preload("res://game/ui/crew_race_ui.gd")
const WeeklyUi=preload("res://game/ui/weekly_challenge_ui.gd")
const BarrierReport=preload("res://game/ui/barrier_report.gd")
const Exchange=preload("res://game/ui/document_exchange.gd")
const MarketPanel=preload("res://game/ui/market_panel.gd")
const MarketYear=preload("res://game/ui/market_year.gd")
const Terminal=preload("res://game/ui/terminal_screen.gd")
const MethodCasesUi=preload("res://game/ui/method_cases_ui.gd")
const RoleDayUi=preload("res://game/ui/role_day_ui.gd")
const ModulePlayer=preload("res://game/ui/module_player.gd")
const LessonList=preload("res://game/ui/lesson_list.gd")
const SameBenchUi=preload("res://game/ui/same_bench_ui.gd")
const OrdinaryDaysUi=preload("res://game/ui/ordinary_days_ui.gd")
const CustomerVisitUi=preload("res://game/ui/customer_visit_ui.gd")
const FailedPartUi=preload("res://game/ui/failed_part_ui.gd")
const LineSecondsUi=preload("res://game/ui/line_seconds_ui.gd")
const LidTrialsUi=preload("res://game/ui/lid_trials_ui.gd")
const OddPartsUi=preload("res://game/ui/odd_parts_ui.gd")
const DailyHabitUi=preload("res://game/ui/daily_habit_ui.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const DeviceWords=preload("res://game/ui/device_words.gd")
const Model=preload("res://game/sim/simulation.gd")
const CAMPAIGN_PROGRESS_PATH="user://campaign_progress.cfg"
const CASUAL_PROGRESS_PATH="user://casual_progress.cfg"

const SETTINGS_PATH = "user://shell_settings.cfg"
const FRAME_CAPS = [0, 30, 60, 120]
const WINDOW_SIZES = [Vector2i(960,600),Vector2i(1280,800),Vector2i(1440,900),Vector2i(1920,1200),Vector2i(1920,1080)] # a setting keeps the place in this list: add at the end
const MENU_TEXT_SIZES = [16, 20, 24]
## Remappable floor keys, stored as physical key codes (ACC-084). "floor" keeps its own F6/F8 setting.
const SHORTCUTS={"run":KEY_SPACE,"routes":KEY_V,"rotate":KEY_R,"centre":KEY_HOME,"floor":KEY_F6,
	"walls":KEY_W,"camera_left":KEY_Q,"camera_right":KEY_E,"move":KEY_M,"dismantle":KEY_DELETE,"narrow":KEY_BRACKETLEFT,"widen":KEY_BRACKETRIGHT,
	"build":KEY_B,"crew":KEY_P,"orders":KEY_O,"business":KEY_U,"ghost":KEY_G,"find":KEY_K,"eyes":KEY_F}
## English captions on the Controls page.
const SHORTCUT_LABELS={"run":"Run or pause the clock","routes":"Show or hide routes","rotate":"Turn the machine in hand","centre":"Centre the floor","floor":"Move over the floor with the arrow keys",
	"walls":"Walls up, cut away or down","camera_left":"Turn the view left","camera_right":"Turn the view right","move":"Move a wall, door or room","dismantle":"Take down a wall, door or room",
	"narrow":"Make the wall or room in hand narrower","widen":"Make the wall or room in hand wider","build":"Open Build","crew":"Open Crew","orders":"Open Orders","business":"Open Business","ghost":"Show or hide the Ghost","find":"Find an action","eyes":"Walk the floor in first person"}
const TITLE = "title"
const PAUSE = "pause"
const LANDING = "landing"
const MENU_ACCENTS={
	"Continue":"87c6ae","Load game":"9fbddd",
	"Learn":"9ad07f","Play":"e8a24d","Train others":"d98fb0","Create":"8f9be0",
	"Settings":"a9c4ce","Credits":"c7b49b","Quit":"ce9c96"
}
class MenuIcon extends Control:
	var label: String
	var ink: Color

	func _draw() -> void:
		draw_set_transform(size*0.5,0,Vector2.ONE)
		match label:
			"Continue":
				draw_colored_polygon(PackedVector2Array([Vector2(-4,-5),Vector2(5,0),Vector2(-4,5)]),ink)
			"Learn": # open book
				draw_colored_polygon(PackedVector2Array([Vector2(-16,-9),Vector2(-1,-6),Vector2(-1,10),Vector2(-16,7)]),ink)
				draw_colored_polygon(PackedVector2Array([Vector2(16,-9),Vector2(1,-6),Vector2(1,10),Vector2(16,7)]),ink.lightened(0.25))
			"Play": # factory roof with a play mark
				draw_colored_polygon(PackedVector2Array([Vector2(-14,10),Vector2(-14,-2),Vector2(-5,-9),Vector2(-5,-2),Vector2(4,-9),Vector2(4,-2),Vector2(14,-9),Vector2(14,10)]),ink)
				draw_colored_polygon(PackedVector2Array([Vector2(-4,2),Vector2(6,6),Vector2(-4,10)]),Color.WHITE)
			"Train others": # a leader and two learners
				for x in [-11.0,0.0,11.0]:
					draw_circle(Vector2(x,-6 if x==0.0 else -3),4.0 if x==0.0 else 3.2,ink)
					draw_rect(Rect2(x-4,-1 if x==0.0 else 1,8,10 if x==0.0 else 8),ink)
			"Create": # set square and pencil line
				draw_colored_polygon(PackedVector2Array([Vector2(-13,10),Vector2(-13,-10),Vector2(7,10)]),ink)
				draw_colored_polygon(PackedVector2Array([Vector2(-8,5),Vector2(-8,-3),Vector2(0,5)]),Color.WHITE)
				draw_line(Vector2(5,-9),Vector2(14,-2),ink,3.0,true)
			"Load game":
				draw_rect(Rect2(-6,-3,12,8),ink,false,1.4)
				draw_line(Vector2(0,-7),Vector2(0,1),ink,1.5,true)
				draw_polyline(PackedVector2Array([Vector2(-3,-2),Vector2(0,1),Vector2(3,-2)]),ink,1.4,true)
			"Settings":
				for row in [-4,0,4]:
					draw_line(Vector2(-6,row),Vector2(6,row),ink,1,true)
					draw_circle(Vector2(row/2.0,row),1.7,ink)
			"Credits":
				draw_arc(Vector2.ZERO,6,0,TAU,20,ink,1.4,true)
				draw_line(Vector2(0,0),Vector2(0,3),ink,1.5,true)
				draw_circle(Vector2(0,-3),0.9,ink)
			"Quit":
				draw_rect(Rect2(-6,-5,7,10),ink,false,1.3)
				draw_polyline(PackedVector2Array([Vector2(-2,0),Vector2(6,0),Vector2(3,-3)]),ink,1.4,true)
				draw_line(Vector2(6,0),Vector2(3,3),ink,1.4,true)
const DESIGN_SIZE=Vector2(1440,900)
const MENU_MARGIN=16.0
const PANEL_EDGE=Color("527970")
var game
var screen: String=""
var return_screen: String=""
var page_focus: Dictionary={}
var page_scroll: Dictionary={}
var live_focus: WeakRef
var page_revision: int=0
## The working shop: a first campaign shift there has moving parts to improve (owner decision, 2026-12-22).
const FIRST_SITE=1
var campaign_selection: int=FIRST_SITE
var campaign_progress=ConfigFile.new()
var session_open: bool=false
var menu_box: VBoxContainer
var menu_scroll: ScrollContainer
## Under the scrolling part of a page and always in view: what the page is for (G-171). Empty on most pages.
var page_bar: VBoxContainer
var heading: Label
var message: Label
var background: ColorRect
var menu_art: TextureRect
var title_note: Label
var menu_logo: Label
var back_button: Button  ## #289: one Back at the card's top left; it does what Escape does (close_menu)
var landing_button: Button
var landing: CenterContainer
var landing_logo: Label
var landing_preview: Label
## #46: the public preview page names its commit in window.unmPreview (mark_preview in harness/release.py). Empty in every other build.
var preview: String=str(JavaScriptBridge.eval("window.unmPreview || ''",true)) if OS.has_feature("web") else ""
var page_center: CenterContainer
var shell_panel: PanelContainer
var settings: ConfigFile=ConfigFile.new()
var guide_card: PanelContainer
var guide_goal: Label
var guide_text: Label
var guide_replay: Button
var guide_prediction: Button
var guide_compare: Button
var guide_take: Button
var guide_refuse: Button
var guided_model
var guide_step: int=-1
var guide_edit_minute: int=-1
var guide_ticket: Array=[null,-1]  ## the model and step the job ticket last showed
## #1216: true until the report the game opened by itself closes; its re-renders are not the player's Review.
var guide_report_auto: bool=false

func setup(host) -> void:
	L.install()
	game=host
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events=false # G-016: a list at its end does not zoom the floor behind the menu
	background=ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	menu_art=TextureRect.new()
	preload("res://game/render/daybreak.gd").mount(menu_art)
	menu_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	menu_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	menu_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(menu_art)
	move_child(menu_art,0)
	# Beside the menu and not in it: a line there pushes the bottom row of buttons out of the smallest window.
	title_note=Label.new()
	title_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	title_note.add_theme_color_override("font_color",UiTheme.CREAM)
	title_note.add_theme_stylebox_override("normal",UiTheme.panel_style(UiTheme.INK,6))
	title_note.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT,Control.PRESET_MODE_MINSIZE,12)
	title_note.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	title_note.grow_vertical=Control.GROW_DIRECTION_BEGIN
	menu_art.add_child(title_note)
	page_center=CenterContainer.new()
	page_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(page_center)
	shell_panel=PanelContainer.new()
	shell_panel.add_theme_stylebox_override("panel",game.box_style(Color("162c31"),PANEL_EDGE))
	page_center.add_child(shell_panel)
	var margin=MarginContainer.new()
	for side in ["left","top","right","bottom"]:
		margin.add_theme_constant_override("margin_"+side,20)
	shell_panel.add_child(margin)
	var body=VBoxContainer.new()
	body.add_theme_constant_override("separation",10)
	margin.add_child(body)
	menu_logo=make_logo(Vector2(315,94))
	menu_logo.add_theme_color_override("font_color",Color.TRANSPARENT)
	menu_logo.add_theme_font_size_override("font_size",30)
	menu_logo.add_theme_constant_override("line_spacing",-4)
	body.add_child(menu_logo)
	BrandPack.attach(menu_logo)
	back_button=Button.new()
	back_button.name="Back"
	back_button.text="Back"
	back_button.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	back_button.pressed.connect(close_menu)
	body.add_child(back_button)
	heading=Label.new()
	heading.theme_type_variation="RibbonLabel"
	heading.add_theme_font_size_override("font_size",29)
	heading.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.add_child(heading)
	menu_scroll=ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	menu_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO
	menu_scroll.follow_focus=true
	body.add_child(menu_scroll)
	menu_box=VBoxContainer.new()
	menu_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	menu_box.add_theme_constant_override("separation",7)
	menu_scroll.add_child(menu_box)
	page_bar=VBoxContainer.new()
	body.add_child(page_bar)
	message=Label.new()
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	message.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	body.add_child(message)
	make_landing()
	settings.load(SETTINGS_PATH)
	campaign_progress.load(CAMPAIGN_PROGRESS_PATH)
	make_guide_card()
	apply_settings()
	resized.connect(update_menu_layout)
	get_window().size_changed.connect(update_menu_layout)
	apply_window_size()
	hide()

class WorkshopSign extends Control:
	func _ready() -> void:
		mouse_filter=Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		resized.connect(queue_redraw)
	func line_text(words: String,baseline: float,width: float,cap: int,colour: Color) -> void:
		var face=UiTheme.heading_font()
		var px=cap
		while px>9 and face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width: px-=1
		draw_string(face,Vector2(0,baseline),words,HORIZONTAL_ALIGNMENT_CENTER,500,px,colour)
	func _draw() -> void:
		var compact=size.y<160
		var h=142.0 if compact else 310.0
		var k=minf(size.x/500,size.y/h)
		draw_set_transform((size-Vector2(500,h)*k)*0.5,0,Vector2.ONE*k)
		var ink=Color("102324")
		var gold=Color("ffba47")
		var ivory=Color("fff0cd")
		if compact:
			line_text("UNDER NEW",31,365,33,gold)
			line_text("MANAGEMENT",87,480,61,ivory)
			draw_rect(Rect2(64,100,372,39),gold)
			line_text("A MATTER OF PROCESS",128,352,23,ink)
			return
		draw_rect(Rect2(4,24,496,270),ink)
		draw_rect(Rect2(0,12,494,268),Color("bd6637"))
		draw_rect(Rect2(0,8,494,260),gold)
		draw_rect(Rect2(9,17,476,242),Color("153739"))
		for x in [26,466]:
			for y in [35,241]:
				draw_rect(Rect2(x-5,y-5,11,11),Color("aac0ae"))
				draw_line(Vector2(x-3,y+3),Vector2(x+3,y-3),ink,2)
		for x in [41,393]:
			for i in 3: draw_rect(Rect2(x+21*i,64,11,18),gold)
		line_text("UNDER NEW",87,232,42,gold)
		line_text("MANAGEMENT",157,450,65,ivory)
		draw_rect(Rect2(50,188,394,48),Color("f7dfad"))
		line_text("A MATTER OF PROCESS",222,376,28,ink)

class Skyline extends Control:
	func _draw() -> void:
		var mid=size.x*0.5
		draw_line(Vector2(0,12),Vector2(size.x,12),Color("81a39a"),2)
		for i in 3:
			var x=mid-42+i*28
			draw_colored_polygon(PackedVector2Array([Vector2(x,14),Vector2(x+28,2),Vector2(x+28,23),Vector2(x,23)]),Color("f6b64d"))
			draw_rect(Rect2(x+6,13,14,6),Color("123c3a"))

func make_logo(minimum: Vector2) -> Label:
	# Use the existing game typography rather than an obsolete branded image.
	var logo=Label.new()
	logo.text="Under New Management:\nA Matter of Process"
	logo.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	logo.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	logo.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	logo.add_theme_font_override("font",UiTheme.heading_font())
	logo.add_theme_font_size_override("font_size",42 if minimum.x>400 else 26)
	logo.add_theme_color_override("font_color",Color.TRANSPARENT)
	logo.add_child(WorkshopSign.new())
	logo.custom_minimum_size=minimum
	logo.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return logo

func make_landing() -> void:
	landing=CenterContainer.new()
	landing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	landing.anchor_right=0.44
	add_child(landing)
	var body=VBoxContainer.new()
	body.alignment=BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation",20)
	landing.add_child(body)
	landing_logo=make_logo(Vector2(460,180))
	var sign=UiTheme.panel_style(Color("163f3c"),22,UiTheme.INK)
	sign.border_color=UiTheme.CARD
	landing_logo.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
	landing_logo.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
	landing_logo.add_theme_constant_override("shadow_offset_y",3)
	body.add_child(landing_logo)
	BrandPack.attach(landing_logo)
	landing_button=Button.new()
	landing_button.text=L.t("Enter workshop")
	landing_button.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	landing_button.custom_minimum_size=Vector2(210,50)
	landing_button.pressed.connect(open_title)
	style_title_button(landing_button,"New game")
	landing_button.alignment=HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(landing_button)
	landing_preview=Label.new()
	landing_preview.name="PreviewMark"
	landing_preview.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	landing_preview.add_theme_color_override("font_color",UiTheme.BUTTER)
	landing_preview.add_theme_stylebox_override("normal",sign)
	body.add_child(landing_preview)
	landing.hide()

## #1799: the version and whether it is a release, so that a photograph of this screen proves which one is installed. Only a plain
## number such as 1.0.0 is a release; a build under work has a word in its version and says so.
static func version_mark(version: String) -> String:
	return L.f("Version %s, release" if RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$").search(version)!=null else "Version %s, not a release",version)

func preview_mark() -> String:
	return "" if preview.is_empty() else L.f("Development preview %s, not a release",preview)

func open_landing() -> void:
	session_open=false
	show_page(LANDING,"Under New Management: A Matter of Process")
	landing_preview.text=preview_mark()
	landing_preview.visible=not preview.is_empty()
	landing_button.grab_focus.call_deferred()

## #57: the landing screen is for the first launch only; a player with a save or an earlier launch gets the title.
func open_start() -> void:
	var returning: bool=latest_slot()>=0 or settings.get_value("player","seen_landing",false)
	if not returning:
		settings.set_value("player","seen_landing",true)
		settings.set_value(CalmStart.SECTION,"calm",true)
		save_settings()
		game.floor_camera.set_floor_look(game.floor_camera.standard_look())
		open_landing()
	else: open_title()

func is_open() -> bool:
	return visible

func open_title() -> void:
	stop_guide()
	session_open=false
	show_page(TITLE,"Under New Management: A Matter of Process")
	title_note.text="\n".join([version_mark(str(ProjectSettings.get_setting("application/config/version"))),preview_mark(),L.t("Network switched off by the administrator") if CoopHost.Network.closed() else ""].filter(func(line): return not line.is_empty()))
	var slot=latest_slot()
	var data: Dictionary=game.read_slot(slot) if slot>=0 else {}
	var market: Dictionary=MarketPanel.latest(int(data.get("modified",-1)))
	if not market.is_empty(): data=market
	var terminal: Dictionary=Terminal.latest(int(data.get("modified",-1)))
	if not terminal.is_empty(): data=terminal
	if not data.is_empty():
		title_action("Continue",(func(): Terminal.open(self)) if data.has("terminal") else (func(): open_saved(slot)) if market.is_empty() else (func(): MarketYear.open(self)),false)
		menu_box.add_child(continue_card(data))
	else:
		# Someone who has never saved gets one obvious first step, as well as the four doors.
		var first=add_action("Start your first shift",start_guide)
		first.name="FirstShift"
		first.theme_type_variation="AccentButton"
		first.custom_minimum_size.y=theme.default_font_size+34
		add_start_here(first)
		add_action(SmallFloor.NAME,SmallFloor.start.bind(game)).name="SmallFloor"
	for door in DOORS:
		var id: String=door[0]
		var card=add_action(L.t(id)+"
"+L.t(door[1]),func(): open_door(id))
		card.set_meta("door",id)
		style_title_button(card,id)
	var utility=HBoxContainer.new()
	utility.name="UtilityRow"
	utility.add_theme_constant_override("separation",8)
	menu_box.add_child(utility)
	for entry in [["Load game",open_load],["Settings",open_settings],["Credits",open_credits]]+([] if OS.has_feature("web") else [["Quit",func(): get_tree().quit()]]):
		var small=add_action(entry[0],entry[1])
		menu_box.remove_child(small)
		utility.add_child(small)
		small.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		small.clip_text=true
		small.add_theme_font_size_override("font_size",maxi(13,theme.default_font_size-6))
	if data.is_empty(): CalmStart.fold(self) # a returning player looks for Load game

## save_description in the player's language, part by part ("Shift 1" fills Spanish "Turno %d").
func describe_save(data: Dictionary, include_shift: bool=true) -> String:
	var lines: Array[String]=[]
	for line in save_description(data,include_shift).split("\n"):
		var parts: Array[String]=[]
		for part in line.split(" · "):
			var number=RegEx.create_from_string("^(.*?)(\\d+)$").search(part)
			if part==str(data.get("current",{}).get("business",{}).get("company","")): parts.append(part)
			elif number!=null and not part.contains(":") and not part.contains("-"): parts.append(L.f(number.get_string(1)+"%d",int(number.get_string(2))))
			else: parts.append(L.dynamic(part))
		lines.append(" · ".join(parts))
	return "\n".join(lines)

const GOAL_LINES=2

## What Continue will open: the floor as you left it beside where you were, like a bookmark.
func continue_card(data: Dictionary) -> Control:
	var card=PanelContainer.new()
	card.name="ContinueCard"
	var face=UiTheme.panel_style(Color("1f5a55"),10,UiTheme.INK,2,0)
	face.border_color=UiTheme.CARD
	face.set_content_margin_all(8)
	card.add_theme_stylebox_override("panel",face)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	card.add_child(row)
	var state: Dictionary=data.get("current",{})
	var bookmark=VBoxContainer.new()
	bookmark.add_theme_constant_override("separation",2)
	bookmark.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(bookmark)
	if not data.has("terminal"): # its yard is no factory floor
		var picture=SaveThumbnail.node(state)
		picture.custom_minimum_size=Vector2(128,64)
		bookmark.add_child(picture)
	# The shift stays visible even when the save's name fills the summary or the floor is empty.
	var shift=Label.new()
	shift.name="SaveShift"
	shift.text=L.f("Shift %d",int(data.get("shift",state.get("business",{}).get("shift",1))))
	shift.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	shift.add_theme_font_size_override("font_size",maxi(13,theme.default_font_size-3))
	shift.add_theme_color_override("font_color",UiTheme.CREAM)
	bookmark.add_child(shift)
	var words=VBoxContainer.new()
	words.add_theme_constant_override("separation",0)
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var left_open: String=unfinished(state)
	if not left_open.is_empty():
		var goal=Label.new()
		goal.name="SaveUnfinished"
		goal.text=left_open
		goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		goal.max_lines_visible=GOAL_LINES
		goal.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		goal.add_theme_color_override("font_color",UiTheme.BUTTER)
		words.add_child(goal)
	var note=Label.new()
	note.name="SaveSummary"
	note.text=describe_save(data,false)
	note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	# #1351: a long save name must not grow the card past the title's fold; hover shows the rest.
	# A set max_lines_visible reserves that many lines, and an uncapped label that trims asks for no height at all,
	# so do both only when the wrapped text is longer.
	note.resized.connect(func():
		var most: int=2 if UiTheme.window_scale(UiTheme.window_pixels(get_window()))<0.75 else 4  # the buttons below must stay in view
		var long: bool=note.get_line_count()>most
		note.max_lines_visible=most if long else -1
		note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS if long else TextServer.OVERRUN_NO_TRIMMING
		# G-004: the longest text's height for every save, so the doors below never move.
		words.custom_minimum_size.y=(most+GOAL_LINES)*(note.get_line_height()+note.get_theme_constant("line_spacing")))
	note.tooltip_text=note.text
	note.mouse_filter=Control.MOUSE_FILTER_PASS
	note.add_theme_color_override("font_color",UiTheme.CREAM)
	words.add_child(note)
	return card

## What the player left undone in this save, as a fact and not a reproach (PF-23); "" when no order is open.
static func unfinished(state: Dictionary) -> String:
	var open: int=state.get("jobs",[]).filter(func(job): return not job.has("component_for") and job.get("status","")!="Delivered").size()
	if open==0: return ""
	return L.f("%d promises kept, %d orders still open.",[int(state.get("completed",0))-int(state.get("late",0)),open])

const DOORS=[
	["Learn","Case files and lessons","Begin at the top. The times are estimates. Apart from the first shift, no qualified person has checked these lessons yet."],
	["Play","Casual to campaign",""],
	["Train others","Workshop cases","Workshop cases, learner records and results."],
	["Create","Sites and packs","Site designer and scenario packs. Advanced."]]

## The mark that tells a new player where to begin (#318).
func add_start_here(card: Button) -> void:
	var mark=Label.new()
	mark.name="StartHere"
	mark.text=L.t("Start here")
	mark.add_theme_color_override("font_color",UiTheme.INK)
	mark.add_theme_font_size_override("font_size",maxi(12,theme.default_font_size-4))
	mark.add_theme_stylebox_override("normal",UiTheme.button_style(UiTheme.BUTTER,"normal",8))
	mark.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mark.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	mark.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	mark.offset_left=-8
	mark.offset_right=-8
	mark.offset_top=-14
	card.add_child(mark)
	card.alignment=HORIZONTAL_ALIGNMENT_LEFT  # like the doors below, and clear of the mark in a small window

## Each door opens its own short list (#318).
func open_door(id: String) -> void:
	show_page("door_"+id,L.t(id),L.t(DOORS.filter(func(door): return door[0]==id)[0][2]))
	match id:
		"Learn":
			var stopped: Dictionary=MethodCasesUi.stopped(game)
			if not stopped.is_empty():
				add_mode("Go on where you stopped",stopped.title,func(): open_learning(stopped.open))
				menu_box.get_child(-1).name="GoOn"
			if DailyHabitUi.practising(): add_daily_situation() # who comes back each day finds it first
			add_mode("Guided First Shift","Learn to change a layout and compare the result.",start_guide)
			var hazards=load("res://game/ui/plant_hazard_ui.gd")
			var lessons: Array=hazards.player_cases()
			var days: Array=RoleDayUi.AREAS.reduce(func(all,area): return all+RoleDayUi.playable(RoleDay.roles(),area),[])
			add_lesson("Plant hazard lessons","A hazard, what is known about it and three answers. Safety comes first.",[lessons.filter(func(entry): return campaign_progress.has_section_key("lesson_basis",str(entry.id))).size(),lessons.size()],"about 5 minutes each",func(): open_learning(func(_game): hazards.show_list(game)))
			add_lesson("Safety walk","Look for the hazards on a practice floor, then see what you missed.",[],"about 5 minutes",start_safety_walk)
			add_lesson("Case files","A problem from the floor, four decisions, then the method behind them.",[MethodCasesUi.Cases.cases().keys().filter(func(id): return MethodCasesUi.Cases.passed(game.model,id)).size(),MethodCasesUi.Cases.cases().size()],"about 5 minutes each",func(): open_learning(MethodCasesUi.show_list))
			add_lesson("The same bench, ten times","One bench that already works. Each visit hides less obvious waste.",[SameBenchUi.done_count(),10],"about 3 minutes for each visit",func(): open_learning(SameBenchUi.show))
			add_lesson("An ordinary day or a change","Daily figures go up and down. See when reacting to one bad day makes things worse.",[],"about 5 minutes",func(): open_learning(OrdinaryDaysUi.show))
			add_lesson("A visit before the design","A shop orders a bigger cabinet. Watch how people work there, then design what they need.",[],"about 5 minutes",func(): open_learning(CustomerVisitUi.show))
			add_lesson("A part that failed","Turn a failed bearing ring, find each mark and say what caused it.",[],"about 5 minutes",func(): open_learning(FailedPartUi.show))
			add_lesson("Seconds out of a line","One product, made thousands of times. Take seconds out and watch the cost of each piece.",[],"about 5 minutes",func(): open_learning(LineSecondsUi.show))
			add_lesson("A lid that does not leak","Change one thing per trial, read the notebook and find the lid that holds. It takes about thirty trials.",[],"about 20 minutes",func(): open_learning(LidTrialsUi.show))
			add_lesson("A door and odd parts","A door slams. Close it gently with a small budget and parts made for something else.",[],"about 5 minutes",func(): open_learning(OddPartsUi.show))
			add_lesson("Dilemmas","People want something from you that you should perhaps not give. There is no score.",[-1,RoleDay.dilemmas().size()],"about 10 minutes each",func(): open_learning(MethodCasesUi.show_dilemmas))
			add_lesson("Method modules","A scenario, the work itself, then feedback.",[LessonList.passed_count(),ModulePlayer.Module.list().size()-1],"10 to 30 minutes each",func(): open_learning(ModulePlayer.show_list)) # one file is the example for authors
			add_lesson("Role days","One working day in one job. You choose, and see what your choices caused.",[days.filter(func(id): return settings.has_section_key(RoleDayUi.SECTION,id)).size(),days.size()],"about 15 minutes each",func(): open_learning(RoleDayUi.show_list))
			if not DailyHabitUi.practising(): add_daily_situation()
			add_action(L.t("My next cases"),func(): open_learning(load("res://game/ui/next_cases_ui.gd").show)).name="NextCases"
			add_action(L.t("My decisions and rules"),func(): open_learning(load("res://game/ui/own_rules_ui.gd").show)).name="OwnRules"
			add_action(L.t("A method for somebody else"),func(): open_learning(load("res://game/ui/own_method_ui.gd").show)).name="OwnMethod"
			add_action(L.t("My practice journal"),LessonList.open_journal.bind(game))
		"Play":
			var next: String=recommended()
			match next:
				"Guided First Shift": add_mode(next,"Learn to change a layout and compare the result.",start_guide)
				"The Rush Order": add_mode(next,RUSH_BRIEF,func():
					campaign_selection=3
					launch_campaign_selection())
				_: add_mode("Campaign","Grow a business across shifts.",open_campaign)
			recommend(menu_box.get_child(-1))
			add_mode("Casual Factory","Short challenges with a clear goal and stars to earn.",open_casual_start)
			add_mode(SmallFloor.NAME,"An empty room, four machines and one order.",SmallFloor.start.bind(game))
			if next!="Campaign": add_mode("Campaign","Grow a business across shifts.",open_campaign)
			add_mode("Industry Circuit","Run one case in each industry.",open_circuit)
			var today: Dictionary=Time.get_date_dict_from_system()
			add_mode("Today's challenge",daily_text(today),func(): game.start_seeded_challenge(SeededChallenge.daily_seed(today)))
			add_mode("Sandbox practice",L.f("A working shop with %s and an extra shift for every order. Three ideas to try.",L.money(1000000)),func(): launch(1,true))
			add_mode("Market","Sell against three computer rivals.",func(): MarketYear.open(self))
			add_mode("Container terminal","Place containers, dig them out and load three trains before they leave.",func(): Terminal.open(self))
			if not OS.has_feature("web"): add_mode("Play together","Two to six players run one factory on your own network.",open_shared_factory)
		"Train others":
			add_mode("Run your first session","What you need, how long it takes and what to do.",func(): open_learning(FirstSession.show,"Train others"))
			add_mode("Workshop scenarios","Replay a specific operating problem.",game.open_workshop_library)
			add_mode("Run a workshop","One case, its objectives and a timer.",func(): WorkshopSession.open(game))
			add_mode("Run a live exercise","Planned faults, hands off, role cards, a weekly review and a shift handed on, for an instructor with people in the room.",func(): open_learning(LiveExercisePage.show,"Train others"))
			add_mode("One request, three levels","Decide on one customer's request as supervisor, plant manager and chief executive.",func(): DeliveryRequest.open(game))
			add_mode("Learner record","The lessons and cases finished on this device, with a completion record to print.",func(): open_learning(func(_game): game.report_dialogs.show_learner_record(),"Train others"))
			add_mode("Cohort and course view (instructor)","Import learners' records, then see results, completion records and the hazard report.",func(): open_learning(func(_game): game.report_dialogs.show_cohort_view(),"Train others"))
			add_mode("Team results (class comparison)","Compare the result files of several teams.",func(): open_learning(func(_game): game.report_dialogs.show_team_results(),"Train others"))
		"Create":
			add_mode("Design a site","Set the floor shape, machines and routes.",game.open_site_setup)
			add_mode("Gallery of finished places","Pictures and results of places you kept. Open one as a copy.",func(): GalleryUi.open(game))
			add_mode("Scenario packs","Add cases that somebody else made, or remove them.",game.open_workshop_library)
			add_mode("Make a campaign","Put your own scenarios in an order and play them one after another.",game.open_campaign_builder)
			add_mode("Change one rule","Change one number of a small factory and see what it does. No lesson and no score.",func(): open_learning(load("res://game/ui/change_rule_ui.gd").open,"Create"))
			add_mode("Brand pack","Show a training provider's name and logo.",func(): BrandPack.open(game))
	CalmStart.fold(self)

## A card of the Learn page: what it is, how much of it is done, how long it takes. `count` is [done, all]; -1 done when nothing keeps it.
func add_lesson(title: String, description: String, count: Array, minutes: String, action: Callable) -> void:
	var done: String=""
	if not count.is_empty(): done=(L.f("%d in all",[count[1]]) if count[0]<0 else L.f("%d of %d done",count))+" · "
	add_mode(title,L.t(description)+"\n"+done+L.t(minutes),action)

## #1567: one short situation a day for one habit.
func add_daily_situation() -> void:
	add_mode("Today's situation",DailyHabitUi.card_text()+"\n"+L.t("about 2 minutes a day"),DailyHabitUi.open.bind(game))
	menu_box.get_child(-1).name="DailySituation"

## T-016: the safety walk on a floor that has hazards to find. A player's own floor often has none.
func start_safety_walk() -> void:
	game.confirm_session_change("Start the practice floor?",func():
		game.start_workplace_case(FileAccess.get_file_as_string("res://Training/sector-fabrication.json"))
		game.hud.hunt.start())

## The next step this player has not taken: a first shift with a promise kept, then The Rush Order, then the campaign.
func recommended() -> String:
	if not bool(settings.get_value("player","first_promise_seen",false)): return "Guided First Shift"
	if campaign_progress.get_value("rush_order","last",[]).is_empty() and campaign_progress.get_value("rush_order","on_time",false)!=true: return "The Rush Order"
	return "Campaign"

## One card stands out, so a player need not choose between seven names they do not know yet.
func recommend(card: Button) -> void:
	card.name="Recommended"
	card.add_theme_stylebox_override("normal",UiTheme.button_style(UiTheme.TANGERINE,"normal",12))
	card.add_theme_stylebox_override("hover",UiTheme.button_style(UiTheme.TANGERINE,"hover",12))
	card.add_theme_font_size_override("font_size",theme.default_font_size+3)
	card.custom_minimum_size.y=theme.default_font_size*4+18
	add_start_here(card)
	card.get_node("StartHere").offset_top=6  # G-007: inside the card, or the top of the list cuts it off

## Case files and method modules live in the report panel and keep progress on the shift in play, so they open over the floor.
func open_learning(show: Callable, door: String="Learn") -> void:
	var in_session: bool=session_open
	enter_session()
	# Back from here is the door it came from, not the floor of whichever game was last open (#1222).
	game.inspector_history.clear()
	game.inspector_history.push(game,func():
		session_open=in_session
		open_door(door)
		return menu_box.get_child(0) as Control)
	game.inspector_history.entries.back().merge({"caption":"Back to "+door,"home":true},true)
	show.call(game)

func open_casual_start() -> void:
	show_page("casual_start","Casual Factory")
	var progress=ConfigFile.new()
	progress.load(CASUAL_PROGRESS_PATH)
	for challenge in ["First Workshop","Lean Start","Express Orders","Packaging Changeover"]:
		var goal: String=game.casual_goal(challenge)
		var best: int=casual_best_minutes(progress,challenge)
		if best>0: goal+="\nBest finish: %dm." % best
		goal+="\n"+ScenarioStarsUi.best_text("Casual Factory" if challenge=="First Workshop" else "Casual Factory / "+challenge)
		add_mode(challenge,goal,func(): game.start_casual_factory(challenge))
	add_mode("Seeded fabrication challenge","Replay a numbered factory case and compare local results for that seed.",open_seeded_challenge)
	add_mode("Race another crew","Two crews play the same bad day. At the end both days stand side by side.",func(): CrewRaceUi.show_page(self))
	add_mode("Challenge of the week","One situation a week, the same for everybody, with one scored attempt. The solutions open when the week is over.",func(): WeeklyUi.show_page(self,Time.get_date_dict_from_system()))

## G-162: today's goal, your best so far and the days in a row.
func daily_text(today: Dictionary) -> String:
	var text: String=L.t("One seeded factory for everyone today.")+" %04d-%02d-%02d\n" % [today.year,today.month,today.day]+L.f("Deliver all %d orders on time.",3)
	var rows: Array=SeededChallenge.rankings(SeededChallenge.daily_seed(today))
	if not rows.is_empty(): text+=" "+L.f("Your best today: %d on time, %s.",[int(rows[0].on_time),L.money(int(rows[0].cash))])
	var days: int=SeededChallenge.daily_streak(today)
	if days>0: text+=" "+L.f("Days in a row: %d.",days)
	return text

## G-164: the three districts with what you reached in each.
func open_circuit() -> void:
	show_page("circuit","Industry Circuit","Three districts, one after the other. The cash you keep goes with you.")
	var done: Array=IndustryCampaign.passed_districts()
	for index in IndustryCampaign.STAGES.size():
		var stage: Dictionary=IndustryCampaign.STAGES[index]
		var note: String=L.t(stage.commitment)
		if index<done.size(): note+="\n"+L.f("Passed: %d on time, %d paid, %s kept.",[int(done[index].on_time),int(done[index].paid),L.money(int(done[index].cash))])
		elif index>done.size(): note+="\n"+L.t("Opens when you pass the district before it.")
		var card: Button=add_action("%d. %s\n%s" % [index+1,L.t(stage.name),note],func(): IndustryCampaign.open_district(game,index),index>done.size())
		if index==mini(done.size(),IndustryCampaign.STAGES.size()-1):
			recommend(card)
			for state in ["normal","hover","pressed"]: # the text wraps before the mark instead of running under it
				var face: StyleBox=card.get_theme_stylebox(state).duplicate()
				face.content_margin_right=card.get_node("StartHere").get_minimum_size().x+16
				card.add_theme_stylebox_override(state,face)
	if done.size()==IndustryCampaign.STAGES.size(): message.text=L.t("You have passed all three districts. Open any of them again to do better.")

## #209: nothing is opened to the network until the player presses Start here.
func open_shared_factory() -> void:
	show_page("shared_factory","Play together","Two to six players run one factory. This computer keeps it, and everybody plays in a web browser on the same network.")
	var facts=Label.new()
	facts.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	facts.text="\n".join(["Each player has their own duty: the floor and its machines, material and repairs, or the crew.","Starting the clock, the next shift and the expansion need a second player who agrees.",
		"Start opens a port on your network until you close the page it shows. Windows may ask you to allow it: allow private networks only.",CoopHost.RISK].map(func(line): return "• "+L.t(line)))
	menu_box.add_child(facts)
	if CoopHost.Network.closed():
		facts.text=L.t(CoopHost.Network.CLOSED)
		return
	if FileAccess.file_exists(CoopHost.FOLDER.path_join("factory.save")): add_action("Open the shared factory again",func(): CoopHost.share(game,{},true)).theme_type_variation="AccentButton"
	for count in [2,3,4,6]: add_action(L.f("Start a new one with %d players",[count]),func(): refuse_or_share(count))

func refuse_or_share(count: int) -> void:
	if CoopHost.put_aside(): CoopHost.share(game,{"players":str(count)},true)
	else: message.text=L.t("The old shared factory could not be put aside. Close its window and try again.")

func open_seeded_challenge() -> void:
	show_page("seeded_challenge","Seeded fabrication challenge","The same number always opens the same factory. Deliver its three orders on time. Results stay on this device.")
	# G-160: a text box, because a number box turns what it cannot read into 0 without a word.
	var seed_input=LineEdit.new()
	seed_input.name="SeedNumber"
	seed_input.max_length=9
	seed_input.text="1"
	seed_input.placeholder_text=L.t("A number of up to nine digits")
	seed_input.custom_minimum_size.y=theme.default_font_size+20
	menu_box.add_child(seed_input)
	var start=add_action("Start this seed",func(): game.start_seeded_challenge(int(seed_input.text)))
	seed_input.text_submitted.connect(func(_text): if not start.disabled: start.pressed.emit())
	var scores=Label.new()
	scores.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(scores)
	var show_scores=func():
		start.disabled=seed_input.text.is_empty() or not seed_input.text.lstrip("0123456789").is_empty()
		if start.disabled:
			scores.text=L.t("Type a number of up to nine digits, without signs or letters.")
			return
		var rows: Array=SeededChallenge.rankings(int(seed_input.text))
		var lines: Array[String]=["Local results · seed %d" % int(seed_input.text)]
		for row in rows:
			lines.append("%d on time · %d delivered · $%d cash · %d tiles walked" % [row.on_time,row.completed,row.cash,row.travel])
		if rows.is_empty(): lines.append("No completed results for this seed.")
		scores.text=L.dynamic("\n".join(lines))
	seed_input.text_changed.connect(func(_text): show_scores.call())
	show_scores.call()

func casual_best_minutes(progress: ConfigFile, challenge: String) -> int:
	var best: int=progress.get_value("best_minutes",challenge,0)
	if challenge=="First Workshop":
		var legacy: int=progress.get_value("best_minutes","Casual Factory",0)
		if legacy>0 and (best==0 or legacy<best): return legacy
	return best

func record_casual_result(challenge: String, minutes: int) -> void:
	var progress=ConfigFile.new()
	progress.load(CASUAL_PROGRESS_PATH)
	var best: int=casual_best_minutes(progress,challenge)
	var recorded: int=minutes if best==0 else mini(best,minutes)
	if not progress.has_section_key("best_minutes",challenge) or recorded!=progress.get_value("best_minutes",challenge):
		progress.set_value("best_minutes",challenge,recorded)
		progress.save(CASUAL_PROGRESS_PATH)

func title_action(label: String, action: Callable, disabled: bool=false, details: String="") -> void:
	var button=add_action(label,action,disabled)
	style_title_button(button,label)
	if not details.is_empty():
		var note=Label.new()
		note.text=details
		note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_color_override("font_color",UiTheme.MUTED if screen!=TITLE else UiTheme.SAND)
		menu_box.add_child(note)

func style_title_button(button: Button, label: String) -> void:
	var accent=Color(MENU_ACCENTS.get(label,"f0bb7e")).darkened(0.25)
	button.alignment=HORIZONTAL_ALIGNMENT_LEFT
	if label in MENU_ACCENTS and (button.text==label or button.has_meta("door")):
		var symbol=MenuIcon.new()
		symbol.label=label
		symbol.ink=UiTheme.MUTED if button.disabled else UiTheme.INK
		symbol.mouse_filter=Control.MOUSE_FILTER_IGNORE
		symbol.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
		symbol.offset_left=-67 if button.has_meta("door") else -39
		symbol.offset_right=-11
		symbol.offset_top=-13
		symbol.offset_bottom=13
		button.add_child(symbol)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var style: StyleBoxFlat
		if state=="focus": style=UiTheme.focus_style(14)
		else:
			var fill: Color=UiTheme.TANGERINE if button==landing_button or label=="Continue" else UiTheme.CREAM
			if state=="hover": fill=UiTheme.PEACH
			if state=="pressed": fill=UiTheme.PEACH.darkened(0.06)
			if state=="disabled": fill=UiTheme.SAND
			style=UiTheme.button_style(fill,state,14)
			if button.has_meta("door") and state=="normal":
				style.bg_color={"Learn":UiTheme.BUTTER_TINT,"Play":UiTheme.TEAL_TINT,"Train others":UiTheme.PEACH,"Create":UiTheme.PAPER}.get(label,UiTheme.CREAM)
			style.border_width_left=8
			style.border_color=accent if state!="disabled" else UiTheme.MUTED
			style.content_margin_left=20
			style.content_margin_right=(72 if button.has_meta("door") else 48) if button.text==label or button.has_meta("door") else 17
		button.add_theme_stylebox_override(state,style)

func open_pause() -> void:
	if not is_open():
		if session_open: game.save_game(3)
		var focus=get_viewport().gui_get_focus_owner()
		live_focus=weakref(focus) if focus!=null else null
		page_focus.erase(PAUSE)
		page_scroll.erase(PAUSE)
	session_open=true
	show_page(PAUSE,"Shift paused")
	add_action("Resume",close_menu).theme_type_variation="AccentButton" # the one thing most people want here
	if LayoutTest.on_floor(game.model): add_action("Back to my plan",func(): close_menu(); game.open_site_setup())
	add_action("Save game",func():
		close_menu()
		game.open_save_panel(true)
		game.save_selector.grab_focus.call_deferred()
	)
	add_action("Load game",open_load)
	add_action("Settings",open_settings)
	add_action("Save problem report…",open_problem_report)
	add_action("Restart shift",func():
		confirm_discard("Restart from the beginning of this shift?",func(): close_menu(); game.restart())
	)
	var leave=func(question: String, action: Callable):
		if game.has_unsaved_progress(): confirm_discard(question,action,"Progress since the last save may be lost.",["Leave","Stay"])
		else: action.call()
	add_action("Return to main menu",leave.bind("Return to the main menu?",open_title))
	add_action("Quit",leave.bind("Quit Under New Management?",func(): get_tree().quit()))

func close_menu() -> void:
	match screen:
		LANDING: open_title()
		"campaign","casual_start","market_year","circuit","shared_factory",Terminal.START,Terminal.PLAY,Terminal.RESULT: open_door("Play")
		"credits","door_Learn","door_Play","door_Train others","door_Create": open_title()
		"seeded_challenge",CrewRaceUi.SCREEN,WeeklyUi.SCREEN: open_casual_start()
		"controls","display","audio": open_settings()
		"settings","load": open_previous()
		"market_standings": MarketPanel.open(self)
		"market":
			if has_meta("market"): MarketYear.open(self)
			else: open_door("Play") # the offer to resume a saved market
		"market_settings": MarketYear.open(self)
		Terminal.JOURNEY: Terminal.show_result(self)
		PAUSE:
			hide()
			screen=""
			var focus=live_focus.get_ref() if live_focus!=null else null
			if not can_focus(focus): focus=game.play_button
			restore_focus.call_deferred(weakref(focus))
		_: pass

func can_focus(control) -> bool:
	return is_instance_valid(control) and control is Control and control.is_visible_in_tree() \
		and control.focus_mode!=Control.FOCUS_NONE and not (control is BaseButton and control.disabled)

func restore_focus(ref: WeakRef) -> void:
	var control=ref.get_ref()
	if can_focus(control): control.grab_focus()

func remember_page() -> void:
	if screen.is_empty() or not visible: return
	var focused=get_viewport().gui_get_focus_owner()
	if focused!=null and menu_box.is_ancestor_of(focused):
		var path: Array[int]=[]
		var node: Node=focused
		while node!=menu_box:
			path.push_front(node.get_index())
			node=node.get_parent()
		page_focus[screen]=path
		page_scroll[screen]=menu_scroll.scroll_vertical
	elif focused!=null and focused.get_parent()==page_bar: page_focus[screen]=[-1,focused.get_index()] # -1: in the bar

func page_controls(parent: Node, controls: Array[Control]) -> void:
	for node in parent.get_children():
		if can_focus(node): controls.append(node)
		page_controls(node,controls)

func finish_page(revision: int) -> void:
	if revision!=page_revision or not visible: return
	update_menu_layout()
	var controls=update_tab_order()
	menu_scroll.scroll_vertical=int(page_scroll.get(screen,0))
	var path: Array=page_focus.get(screen,[])
	var selected: Node=page_bar if -1 in path else menu_box
	for index in path:
		if index<0: continue
		if index>=selected.get_child_count():
			selected=menu_box
			break
		selected=selected.get_child(index)
	if can_focus(selected):
		selected.grab_focus()
	elif not controls.is_empty():
		# Back is first in the tab order, but a page opens on its first action.
		controls[1 if controls.size()>1 and controls[0]==back_button else 0].grab_focus()
	# Rows wrap once they have a width, which changes how tall the page is. The keyboard does not wait for that.
	for pass_index in 2:
		await get_tree().process_frame
		if revision!=page_revision or not visible: return
		update_menu_layout()
	# G-216: only now is the page as tall as it was, so only now can it go back to where it stood.
	var owner_now=get_viewport().gui_get_focus_owner()
	if page_scroll.has(screen) and owner_now==selected and menu_scroll.is_ancestor_of(selected):
		menu_scroll.scroll_vertical=int(page_scroll[screen])
		menu_scroll.ensure_control_visible(owner_now)

## Keys for what has no control in it. Page Up and Page Down turn any page. On a page of text the arrows go to the next
## control only once it is in view, so that nothing between two controls is passed over unread.
func _input(event: InputEvent) -> void:
	var owner_now: Control=get_viewport().gui_get_focus_owner()
	if not is_visible_in_tree() or not owner_now is BaseButton or not shell_panel.is_ancestor_of(owner_now): return
	var page: int=int(event.is_action_pressed("ui_page_down",true))-int(event.is_action_pressed("ui_page_up",true))
	var step: int=int(event.is_action_pressed("ui_down",true))-int(event.is_action_pressed("ui_up",true)) if screen in Terminal.TEXT_PAGES else 0
	if page==0 and step==0: return
	get_viewport().set_input_as_handled()
	var before: int=menu_scroll.scroll_vertical
	if page!=0:
		menu_scroll.scroll_vertical+=roundi(page*menu_scroll.size.y*0.8)
		return
	var controls: Array[Control]=update_tab_order()
	var at: int=controls.find(owner_now)+step
	var next: Control=controls[at] if at>=0 and at<controls.size() else null
	if next==null or not menu_box.is_ancestor_of(next) or not next.get_global_rect().intersects(menu_scroll.get_global_rect()):
		menu_scroll.scroll_vertical+=roundi(step*menu_scroll.size.y*0.25)
		if menu_scroll.scroll_vertical!=before: return
	if next!=null: next.grab_focus()

func update_tab_order() -> Array[Control]:
	var controls: Array[Control]=[]
	if can_focus(back_button): controls.append(back_button)
	page_controls(menu_box,controls)
	page_controls(page_bar,controls)
	for i in controls.size():
		controls[i].focus_next=controls[i].get_path_to(controls[(i+1)%controls.size()])
		controls[i].focus_previous=controls[i].get_path_to(controls[posmod(i-1,controls.size())])
	return controls

func update_menu_layout() -> void:
	if shell_panel==null: return
	var logical_size=size
	var pixels=Vector2(UiTheme.window_pixels(get_window()))
	if logical_size.x<=0 or logical_size.y<=0: return
	var scale_factor=minf(pixels.x/DESIGN_SIZE.x,pixels.y/DESIGN_SIZE.y)
	# Keep menu text readable when the main game canvas is scaled down.
	var text_scale=clampf(1.0/maxf(scale_factor,0.01),1.0,2.0)
	if DisplayServer.get_name()=="headless" and not has_meta("real_text_scale"): # a test of small windows asks for the real one
		text_scale=clampf(900.0/logical_size.y,1.0,2.0)
	var font_size=roundi(menu_text_size()*text_scale)
	UiTheme.set_text_size(theme,font_size)
	heading.add_theme_font_size_override("font_size",font_size+roundi(13*text_scale))
	var target_width=(570.0 if screen=="campaign" else 480.0)*text_scale
	var target_height=(560.0 if screen=="campaign" else 420.0)*text_scale
	var available_width=maxf(0,logical_size.x-2*MENU_MARGIN-64)
	var available_height: float=0.0
	page_center.offset_left=0
	page_center.offset_right=0
	if screen.begins_with("door_"):
		target_width=minf(690*text_scale,available_width)
		target_height=minf(520*text_scale,logical_size.y-285)
	if screen in ["market_year",Terminal.PLAY]:
		target_width=minf(1000*text_scale,available_width)
		target_height=minf(620*text_scale,logical_size.y-200)
	if screen in ["settings","casual_start"]:
		target_height=minf(570*text_scale,logical_size.y-260)
	if screen==TITLE:
		page_center.offset_right=-maxf(0.0,logical_size.x*0.56)
		target_width=maxf(140,minf(425.0*sqrt(text_scale),logical_size.x*0.43-52))
		available_height=maxf(90,logical_size.y-190) # the logo, the margins and nothing below the rows
		menu_logo.custom_minimum_size.y=minf(102,logical_size.y*0.13)
		# Room for the title art and every menu button, so Settings, Load game and Quit are not hidden below a fold.
		var rows: int=menu_box.get_children().filter(func(child): return child is Button).size()+DOORS.size()
		# #1219: a save adds the Continue card, which the row count does not know about.
		target_height=maxf((font_size+35)*maxi(rows,6)+88,menu_box.get_combined_minimum_size().y)
	else:
		# Back, the heading and the note keep their place, so what is left is the most the rows can have.
		available_height=logical_size.y-2*MENU_MARGIN-90.0-back_button.custom_minimum_size.y
		for line in [heading,message]+page_bar.get_children():
			if not line.visible: continue
			if line is Button: available_height-=line.get_combined_minimum_size().y+8
			if line is Button or line.text.is_empty(): continue
			var box: Vector2=line.get_theme_stylebox("normal").get_minimum_size()
			available_height-=box.y+line.get_theme_font("font").get_multiline_string_size(line.text,HORIZONTAL_ALIGNMENT_LEFT,minf(target_width,available_width)-box.x,line.get_theme_font_size("font_size")).y
		if screen=="load": target_height=available_height
		# A short page ends after its last row instead of leaving half the card empty. The campaign map is sized
		# from its page, so that page cannot be sized from its rows.
		if screen!="campaign": target_height=minf(target_height,menu_box.get_combined_minimum_size().y+10)
	landing_logo.custom_minimum_size=Vector2(minf(520,logical_size.x*0.41),minf(378,logical_size.y*0.51))
	menu_scroll.custom_minimum_size=Vector2(minf(target_width,available_width),minf(target_height,available_height))
	var map=menu_box.get_node_or_null("District")
	if map!=null:
		var map_height=minf(210.0,menu_scroll.custom_minimum_size.y*0.35)
		map.custom_minimum_size=Vector2(0.0,minf(map_height,menu_scroll.custom_minimum_size.x*210.0/570.0))
	for child in menu_box.get_children():
		if child is Button and child.has_meta("mode_card"):
			child.custom_minimum_size.y=font_size*2+18
		elif child is Button and child.has_meta("door"): child.custom_minimum_size.y=font_size*2+22
		elif child is Button and screen==TITLE: child.custom_minimum_size.y=font_size+24

func show_page(id: String, title: String, note: String="") -> void:
	remember_page()
	game.running=false
	game.refresh()
	screen=id
	background.color=Color(UiTheme.INK,0.62 if session_open else 0.78)
	menu_art.visible=not session_open
	if id in [TITLE,LANDING]: background.color=Color(UiTheme.INK,0.04)
	landing.visible=id==LANDING
	page_center.visible=id!=LANDING
	menu_logo.visible=id==TITLE
	title_note.visible=id==TITLE
	back_button.visible=id!=TITLE and id!=LANDING
	back_button.custom_minimum_size.y=theme.default_font_size+20
	heading.visible=id!=TITLE
	heading.text=L.t(title)
	var paper=id in ["campaign","load",PAUSE]
	var surface: Color=UiTheme.CARD if paper else UiTheme.CREAM
	var edge: Color=UiTheme.INK
	var page_style: StyleBoxFlat=UiTheme.panel_style(surface,20)
	if id==TITLE:
		# The ivory wordmark needs a dark card; buttons keep their cream faces.
		page_style=UiTheme.panel_style(Color("163f3c"),22,UiTheme.INK)
		page_style.border_color=UiTheme.CARD
	page_style.content_margin_left=12
	page_style.content_margin_right=12
	page_style.content_margin_top=8
	page_style.content_margin_bottom=8
	shell_panel.add_theme_stylebox_override("panel",page_style)
	message.add_theme_color_override("font_color",UiTheme.BUTTER if id==TITLE else UiTheme.TANGERINE_DARK)
	style_menu_buttons(surface,edge)
	message.text=note
	Nodes.clear_children(menu_box)
	Nodes.clear_children(page_bar)
	# Keep the title utilities in view even when a translated save summary needs four lines.
	menu_box.add_theme_constant_override("separation",5 if id==TITLE else 7)
	if id==TITLE:
		var emblem=Skyline.new()
		emblem.name="ScreenIllustration"
		emblem.set_meta("illustration_kind","title")
		emblem.mouse_filter=Control.MOUSE_FILTER_IGNORE
		emblem.custom_minimum_size.y=26
		menu_box.add_child(emblem)
	show()
	update_menu_layout()
	page_revision+=1
	finish_page.call_deferred(page_revision)

func style_menu_buttons(_surface: Color, _edge: Color) -> void:
	for type in ["Button","OptionButton"]:
		theme.set_stylebox("normal",type,UiTheme.button_style(UiTheme.CREAM))
		theme.set_stylebox("hover",type,UiTheme.button_style(UiTheme.PEACH,"hover"))
		theme.set_stylebox("pressed",type,UiTheme.button_style(UiTheme.PEACH.darkened(0.06),"pressed"))
		theme.set_stylebox("disabled",type,UiTheme.button_style(UiTheme.SAND,"disabled"))
		theme.set_stylebox("focus",type,UiTheme.focus_style())

func add_action(label: String, action: Callable, disabled: bool=false, into: Container=menu_box) -> Button:
	var button=Button.new()
	button.text=label
	button.custom_minimum_size.y=theme.default_font_size+20
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.disabled=disabled
	button.pressed.connect(action)
	into.add_child(button)
	var current_focus=get_viewport().gui_get_focus_owner()
	if not disabled and (current_focus==null or not (menu_box.is_ancestor_of(current_focus) or page_bar.is_ancestor_of(current_focus))):
		button.grab_focus()
	return button

func add_mode(title: String, description: String, action: Callable) -> void:
	var card=add_action(L.t(title)+"\n"+L.dynamic(description),action)
	card.set_meta("mode_card",true)
	var symbols={"Display and accessibility":"Lenses","Audio":"Talk","Controls and shortcuts":"Select","Casual Factory":"Play","Campaign":"Business","Industry Circuit":"Routes","Today's challenge":"Clock","Sandbox practice":"Build","Market":"Cash","Container terminal":"Batch","Play together":"Crew","Guided First Shift":"Talk","Run a workshop":"Crew","Run your first session":"Play","One request, three levels":"Upgrade","Plant hazard lessons":"Safety","Safety walk":"Lenses","Case files":"Investigate","The same bench, ten times":"Batch","Dilemmas":"Talk","Method modules":"Upgrade","Role days":"Crew","Today's situation":"Clock",
		"Design a site":"Walls","Gallery of finished places":"Lenses","Scenario packs":"Batch","Make a campaign":"Routes","Change one rule":"Select","Brand pack":"Zones"}
	card.icon=preload("res://game/ui/floor_hud.gd").hud_icon(symbols.get(title,"Orders"),30)
	card.add_theme_constant_override("h_separation",16)
	var colour=UiTheme.PAPER
	card.add_theme_stylebox_override("hover",UiTheme.button_style(UiTheme.TEAL_TINT,"hover",12))
	var face=UiTheme.button_style(colour,"normal",12)
	face.border_width_left=8
	face.border_color=Color({"Campaign":"b15a2c","Industry Circuit":"43587a","Market":"235d47","Today\'s challenge":"865675"}.get(title,"245d56"))
	card.add_theme_stylebox_override("normal",face)
	card.alignment=HORIZONTAL_ALIGNMENT_LEFT
	card.custom_minimum_size.y=theme.default_font_size*2+18

## Restart, Friday Rush and Simple guided mode all replace the guided shift.
const GUIDE_BLOCKED_MENU=[2,4,18,19]

## True while the guided shift is still teaching (#57).
func guiding() -> bool:
	return guide_step>=0 and guide_step<5 and guided_model==game.model

## First Shift promises, set between the untouched floor and a shorter Assembly handoff, so the lesson shows:
## doing nothing keeps two promises and the taught move keeps all eight.
const GUIDE_DUES=[75,105,130,155,185,215,240,270]

func start_guide() -> void:
	enter_session()
	game.reset_shift(false)
	game.model.set_due_dates(GUIDE_DUES)
	game.workshop_guide.activate_first_shift()
	# G-021: the Ghost is taken without a step of its own. The player meets it at the first comparison.
	game.ghost=game.model.copy_model()
	game.ghost_taken_at=0
	guided_model=game.model
	guide_edit_minute=-1
	guide_step=0
	game.refresh() # #1699: a new player gets the simple interface here
	update_guide()

func make_guide_card() -> void:
	guide_card=PanelContainer.new()
	guide_card.position=Vector2(18,150)
	guide_card.custom_minimum_size.x=275
	guide_card.add_theme_stylebox_override("panel",game.box_style(Color("182e31"),PANEL_EDGE))
	game.ui.add_child(guide_card)
	var content=VBoxContainer.new()
	guide_card.add_child(content)
	guide_goal=Label.new()
	guide_goal.name="GuideGoal"
	guide_goal.custom_minimum_size.x=240
	guide_goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(guide_goal)
	guide_text=Label.new()
	guide_text.custom_minimum_size.x=240
	guide_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(guide_text)
	guide_compare=Button.new()
	guide_compare.name="GuideCompare"
	guide_compare.text="Compare the two results"
	guide_compare.theme_type_variation="AccentButton"
	guide_compare.pressed.connect(func(): game.show_report())
	content.add_child(guide_compare)
	guide_take=Button.new()
	guide_take.name="GuideTakeOrder"
	guide_take.text="Take the order"
	guide_take.pressed.connect(func(): answer_question(true))
	content.add_child(guide_take)
	guide_refuse=Button.new()
	guide_refuse.name="GuideRefuseOrder"
	guide_refuse.text="Say no"
	guide_refuse.pressed.connect(func(): answer_question(false))
	content.add_child(guide_refuse)
	for answer in [guide_take,guide_refuse]: answer.gui_input.connect(func(event: InputEvent): # two questions share these buttons
		if event is InputEventMouseButton and event.double_click: answer.accept_event())
	guide_text.focus_exited.connect(func(): guide_text.focus_mode=Control.FOCUS_NONE)
	guide_prediction=Button.new()
	guide_prediction.text="Record a prediction"
	guide_prediction.pressed.connect(func(): game.workshop_guide.open_first_shift_prediction())
	content.add_child(guide_prediction)
	guide_replay=Button.new()
	guide_replay.text="Try another layout"
	guide_replay.pressed.connect(func(): confirm_discard("Try another layout from First Shift?",start_guide))
	content.add_child(guide_replay)
	var dismiss=Button.new()
	dismiss.text="Close tutorial"
	dismiss.pressed.connect(stop_guide)
	content.add_child(dismiss)
	guide_card.hide()

func guide_snapshot() -> Dictionary:
	if guide_step<0 or guided_model!=game.model: return {}
	return {"step":guide_step,"edit_minute":guide_edit_minute}

func restore_guide(snapshot: Dictionary) -> void:
	stop_guide()
	if snapshot.is_empty() or game.model.s.get("workshop_guide",{}).get("kind","")!="first_shift": return
	guided_model=game.model
	guide_step=clampi(int(snapshot.get("step",0)),0,5)
	guide_edit_minute=int(snapshot.get("edit_minute",-1))
	update_guide()

func stop_guide() -> void:
	guide_step=-1
	guide_edit_minute=-1
	guided_model=null
	if guide_card!=null: guide_card.hide()
	if game!=null and game.hud!=null: game.hud.gate_guide()
	if game!=null and game.alert_inbox!=null: game.alert_inbox.rebuild() # #432: held notices return at once

func _process(_delta: float) -> void:
	# An empty note takes no line under the page. Several places write to it, so its text decides here.
	if message.visible==message.text.is_empty():
		message.visible=not message.visible
		update_menu_layout()
	if not game.report_panel.visible: guide_report_auto=false
	if guide_step<0: return
	if guided_model!=game.model:
		stop_guide()
		return
	if guide_step==0 and game.selected_station>=0: guide_step=1
	if game.ghost==null and guide_step<5: game.ghost=game.model.copy_model() # a save from before G-021 may hold none
	if guide_step==1: guide_step=2
	if guide_step>=2 and guide_step<5:
		var edit_minute=committed_guide_edit_minute()
		if edit_minute<0:
			guide_step=2
			guide_edit_minute=-1
		else:
			guide_edit_minute=edit_minute
			var watching: bool=guide_step==3
			guide_step=4 if guide_comparison_ready() else 3
			hold_guide(watching)
	update_guide()

## The lesson compares two runs of the same shift, so the clock waits for the move that makes them differ. A machine that
## is already busy cannot be moved either: a player who ran first was stuck there.
func holds_clock() -> bool:
	return guiding() and guide_step<3 and int(game.model.s.minute)==0

## Why Assembly cannot be moved at this minute, for a guided shift that is already running.
func assembly_busy() -> bool:
	var index: int=game.foreman.station_index("Assembly")
	return guide_step==2 and index>=0 and (not game.model.station_available(game.model.s.stations[index]) or game.model.station_output_count(index)>0)

## G-024: the one unscripted choice of the first shift. The order pays well and can be on time, but as the shop
## stands another promise is then late (8 of 9 kept). The Ghost never takes it.
const EXTRA_ORDER={"due":265,"price":1400}

## Orders the first shift took on top of those it began with: so many may be late without missing its goal.
func extra_orders() -> int:
	return maxi(0,game.model.s.jobs.size()-GUIDE_DUES.size()) if game.model.s.get("workshop_guide",{}).get("kind","")=="first_shift" and not game.model.s.has("business") else 0

func extra_order_open() -> bool:
	return guide_step==5 and guided_model==game.model and int(game.model.s.minute)<EXTRA_ORDER.due-60 and game.model.s.jobs.size()==GUIDE_DUES.size() \
		and not game.model.s.get("workshop_guide",{}).get("extra_refused",false)

func answer_extra_order(take: bool) -> void:
	if not extra_order_open(): return
	var order: Dictionary=game.model.WorkshopGuideState.answer_extra_order(game.model,EXTRA_ORDER,take)
	game.set_status(L.f("Order %02d is on the list, due by %s.",[order.id+1,game.model.clock_at(order.due)]) if take else L.t("You said no. The crew keeps to the orders it has."))
	game.refresh()
	update_guide()

## #1714: after the order comes a question with nothing to win, as long as the first box is still in the shop.
const LAMP_COST=40

func lamp_open() -> bool:
	return guide_step==5 and guided_model==game.model and not extra_order_open() and int(game.model.s.jobs[0].finished)<0 and not game.session_ended() \
		and not game.model.s.get("workshop_guide",{}).has("lamp") and game.model.s.cash>=LAMP_COST

func answer_lamp(take: bool) -> void:
	if not lamp_open(): return
	game.model.WorkshopGuideState.answer_lamp(game.model,LAMP_COST,take)
	game.set_status("The lamp is in the box. Nothing on the order says so." if take else "The box goes out as it was ordered.")
	game.refresh()
	update_guide()

## The two buttons of the card answer whichever question it asks.
func answer_question(yes: bool) -> void:
	if lamp_open(): answer_lamp(yes)
	else:
		var by_key: bool=guide_take.has_focus() or guide_refuse.has_focus()
		answer_extra_order(yes)
		if by_key and lamp_open(): # the next Enter must not answer a question that nobody has read
			guide_text.focus_mode=Control.FOCUS_ALL
			guide_text.grab_focus()

## What became of the lamp, told at the end of the shift and only to the player who packed it.
func hut_call() -> String:
	if not game.session_ended() or not game.model.s.get("workshop_guide",{}).get("lamp",false) or int(game.model.s.jobs[0].finished)<0: return ""
	return L.t("THE PHONE RINGS\nIt is the mountain hut. \"Your box came through the fog. There was a lamp in it that nobody had ordered, so we put it in the window. Ten minutes later two walkers knocked on the door. They had lost the path and walked towards the light. They are having soup now, and they want to know who packed that box.\"")

## #1216: the watch step runs at 4× at most, and the run stops when there is a comparison to open.
func hold_guide(watching: bool) -> void:
	if not game.running: return
	if guide_step==3 and game.speed>4:
		game.speed_picker.select(game.speed_picker.get_item_index(4))
		game.speed_picker.item_selected.emit(game.speed_picker.selected)
		game.set_status("The guide runs this part at 4× so you can watch both plans.")
	elif guide_step==4 and watching:
		game.running=false
		game.advance_until=-1
		game.accumulator=0.0
		game.set_status("Paused: your first enclosure is assembled. Press Compare the two results on the card.")
		game.refresh()

func open_end_report() -> void:
	guide_report_auto=true
	game.report_dialogs.report_tools_open=false
	if game.model.business_goal_met(): game.CampaignProgressUI.show_ending(game)
	else: game.report_dialogs.show_report()

func guide_comparison_ready() -> bool:
	return game.model.s.minute>guide_edit_minute and game.model.s.minute==game.ghost.s.minute \
		and game.model.s.jobs[0].stage>=game.Model.INSPECTION and game.ghost.s.jobs[0].stage>=game.Model.INSPECTION

## When the first enclosure left Assembly: the comparison that shows the shorter handoff. Tiles walked would not, because the
## faster plan is already carrying the next order.
func assembly_minute(model) -> int:
	if model==null: return 0
	for line in model.s.jobs[0].get("trace",[]):
		if str(line).contains(" reserved Inspection "): return int(str(line).get_slice("m ",0))
	return int(model.s.minute)

func station_layout(stations: Array) -> Array:
	var placements: Array=[]
	for station in stations:
		placements.append([station.kind,station.cell,station.get("rotation",0),station.get("footprint",[1,1])])
	return placements

## The minute of the edit that made the current layout, or -1 while the floor still matches the Ghost's.
## #304: any history entry that produced this layout counts, so an unrelated later entry cannot drop the guide back.
func committed_guide_edit_minute() -> int:
	if game.ghost==null: return -1
	var current_layout=station_layout(game.model.s.stations)
	if current_layout==station_layout(game.ghost.s.stations): return -1
	var history: Array=game.model.layout_history
	for index in range(history.size()-1,-1,-1):
		if station_layout(history[index].after)==current_layout: return int(history[index].minute)
	return guide_edit_minute

func record_ghost_review() -> void:
	if guide_step!=4 or guide_report_auto or guided_model!=game.model or game.ghost==null:
		return
	if not guide_comparison_ready() or committed_guide_edit_minute()<0:
		return
	guide_step=5
	update_guide()

## The lesson's question answered with this shift's own two results.
func shift_answer(template: String) -> String:
	return L.f(template,[game.model.on_time(),game.ghost.on_time() if game.ghost!=null else 0])

## The gain of the move in clock times: when the first enclosure left Assembly here and in the Ghost (T-003).
func assembly_gain() -> String:
	var mine: int=assembly_minute(game.model)
	var theirs: int=assembly_minute(game.ghost)
	var line: String=L.f("Your first enclosure left Assembly at %s. Without your move it would have left at %s.",[game.model.clock_at(mine),game.model.clock_at(theirs)])
	return line+(" "+L.f("Your move saved %d minutes.",theirs-mine) if theirs>mine else "")

func update_guide() -> void:
	var instructions=[
		"1 / 4   Look at a machine\nClick a machine on the floor to see how it is doing.",
		"", # saving the copy by hand (G-021); the numbers stay, because saves hold them
		"2 / 4   Move a machine\nAssembly is busy with an order and cannot move now. Press Run, and pause when it is free." if assembly_busy()
			else "2 / 4   Move a machine\nClick Assembly, press Move, then pick the taped tile closer to Cutting.",
		"3 / 4   Run the shift\nThe shift is running. Watch the first enclosure move from Cutting through Assembly." if game.running
			else "3 / 4   Run the shift\nPress Run and watch the first enclosure move from Cutting through Assembly.",
		L.t("4 / 4   Compare the results")+"\n"+assembly_gain()+" "+L.t("The game also ran the shop as it was before your move. That copy is called the Ghost."),
		(shift_answer("First Shift complete\nDid shorter travel improve delivery? You kept %d promises and the Ghost kept %d. Press Report for the next step.") if game.report_dialogs.onward().get("earned",false)
			else "First Shift complete\nDid shorter travel improve delivery? Try another layout to see what changes.") if game.session_ended()
			else L.f("Your call\nA customer asks for one more Field enclosure by %s. It pays %s. It may make another order late.",[game.model.clock_at(EXTRA_ORDER.due),L.money(EXTRA_ORDER.price)]) if extra_order_open()
			else L.f("Nobody asked for this\nYour first enclosure goes to a mountain hut, and there is fog up there today. You could put a hand lamp in the box. It costs %s, and nobody will pay you for it.",L.money(LAMP_COST)) if lamp_open()
			else "Lesson done\nThe shift runs to its end. The report then shows how many orders you and the Ghost delivered on time." if game.running
			else "Lesson done. Now finish the shift\nPress Run to see how many orders you and the Ghost deliver on time."
	]
	# #1218: a finished shift has no step left to ask for, after a run to the end or Continue.
	var over: bool=guide_step<4 and game.session_ended()
	var text: String=L.t("Shift over\nThis shift ended before the guide did. Try another layout to go through the steps.") if over else DeviceWords.say(instructions[guide_step])
	if guide_text.text!=text:
		guide_text.text=text
		guide_card.reset_size.call_deferred() # a shorter step gives the floor its room back
	guide_compare.visible=guide_step==4
	guide_take.visible=(extra_order_open() or lamp_open()) and not game.session_ended()
	guide_take.text=L.t("Put a lamp in the box" if lamp_open() else "Take the order")
	guide_refuse.text=L.t("Send it as it is" if lamp_open() else "Say no")
	guide_refuse.visible=guide_take.visible
	guide_prediction.visible=guide_step==2 and not over
	guide_replay.visible=guide_step==5 or over
	if guide_ticket[0]!=game.model or guide_ticket[1]!=guide_step:
		guide_ticket=[game.model,guide_step]
		game.hud.sync_goals()
	guide_goal.text=L.f("Goal: %d orders on time.\nSo far: %d",[GUIDE_DUES.size(),game.model.on_time()])
	game.hud.gate_guide()
	var walking: bool=game.floor_3d!=null and game.floor_3d.walk_pad!=null and game.floor_3d.walk_pad.visible  # the card would lie on the walking buttons
	guide_card.visible=not visible and not walking and game.active_drawer!="orders" and not game.hud.desk_open()
	# #2181: the HUD was in order before this step showed its buttons, so Tab and the shoulder buttons would pass them.
	if guide_card.visible: game.hud.update_focus_chain()

const RUSH_BRIEF="The control module is due at 11:10. It has no electrical kits, the sets of parts it is made from. Only one person, Ren, can run Assembly. Sam, who can inspect, is away from 09:05 to 09:30. Can you also ship the guard batch, due at 11:37?"

func open_campaign() -> void:
	show_page("campaign","Manufacturing district")
	var choices=[
		["Empty site","Plan the first production cell and protect your starting cash."],
		["Functioning shop","Improve a working line while keeping orders moving."],
		["Turnaround","Recover work already underway with a tighter cash position."],
		["The Rush Order",RUSH_BRIEF]
	]
	var map=CampaignMapArt.new()
	map.name="District"
	for origin in 3:
		if campaign_progress.get_value("origin_%d"%origin,"completed",false): map.awards.append(origin)
	for choice in choices: map.site_names.append(choice[0])
	map.first_site=next_site()
	map.site_selected.connect(select_campaign_site)
	menu_box.add_child(map)
	var picker=HBoxContainer.new()
	picker.name="Sites"
	menu_box.add_child(picker)
	var group=ButtonGroup.new()
	for index in choices.size():
		var site=Button.new()
		site.text="%d. %s" % [index+1,L.t(choices[index][0])]
		site.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		site.toggle_mode=true
		site.button_group=group
		site.focus_mode=Control.FOCUS_NONE
		site.button_pressed=index==campaign_selection
		site.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		picker.add_child(site)
		site.pressed.connect(func(): select_campaign_site(index))
	var title=Label.new()
	title.name="BriefHeading"
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_color",UiTheme.TANGERINE_DARK)
	title.add_theme_font_override("font",UiTheme.heading_font())
	menu_box.add_child(title)
	var brief=Label.new()
	brief.name="Brief"
	brief.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(brief)
	# Start comes before the optional choices, so it is in view when the page opens.
	var start=add_action("Start campaign",launch_campaign_selection)
	start.name="Launch"
	start.theme_type_variation="AccentButton"
	var difficulty=OptionButton.new()
	difficulty.name="Difficulty"
	for difficulty_name in ["Supported","Standard","Hard"]: difficulty.add_item(L.f("Difficulty · %s",[L.t(difficulty_name)]))
	difficulty.select(game.next_difficulty)
	difficulty.item_selected.connect(func(index):
		game.next_difficulty=index
		explain_difficulty())
	menu_box.add_child(difficulty)
	var terms=Label.new()
	terms.name="DifficultyNote"
	terms.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(terms)
	CompanyFields.attach(menu_box,game)
	menu_box.set_meta("campaign_choices",choices)
	select_campaign_site(campaign_selection)
	# The keyboard starts on the chosen site, not on the first one drawn.
	if not page_focus.has("campaign"): page_focus["campaign"]=[map.get_index(),campaign_selection]

func select_campaign_site(index: int) -> void:
	campaign_selection=index
	menu_box.get_node("District").selected_site=index
	for site_index in menu_box.get_node("Sites").get_child_count():
		menu_box.get_node("Sites").get_child(site_index).set_pressed_no_signal(site_index==index)
	var choices: Array=menu_box.get_meta("campaign_choices")
	menu_box.get_node("BriefHeading").text=L.t(choices[index][0])+(" · "+L.t("Start here") if index==next_site() else "")
	menu_box.get_node("Brief").text=L.t(choices[index][1])
	if index==3:
		menu_box.get_node("Brief").text+="\n"+L.t(rush_progress_text())+"\n"+ScenarioStarsUi.best_text("The Rush Order")
	else:
		menu_box.get_node("Brief").text+="\n"+L.dynamic(campaign_origin_progress(index))
	menu_box.get_node("Difficulty").visible=index<3
	explain_difficulty()
	menu_box.get_node("CompanyFields").visible=index<3
	menu_box.get_node("Launch").text=L.f("Start %s campaign" if index<3 else "Start %s",[L.t(choices[index][0])])
	message.text=""
	update_tab_order()

## G-008: the site that carries "Start here": the first one whose contract is still open, or none.
func next_site() -> int:
	for origin in [FIRST_SITE,0,2]:
		if not campaign_progress.get_value("origin_%d"%origin,"completed",false): return origin
	return -1

## G-009: what the chosen difficulty changes on the chosen site.
func explain_difficulty() -> void:
	var level: int=game.next_difficulty
	menu_box.get_node("DifficultyNote").text=L.t("The Rush Order is the same for everyone, so it has no difficulty to choose.") if campaign_selection==3 else \
		L.f("You open with %s and need %d orders on time each shift.",[L.money(Model.START_CASH[campaign_selection]+Model.DIFFICULTY_CASH[level]),Model.DELIVERY_TARGETS[level]])+" "+ \
		L.t("If the cash runs out, the business closes." if level==2 else "If the cash runs out, you can borrow once and then agree a recovery plan.")

func campaign_origin_progress(origin: int) -> String:
	var key="origin_%d" % origin
	if campaign_progress.get_value(key,"completed",false)==true:
		return "District contract mastered." if campaign_progress.get_value(key,"mastery_finale",0)==2 else "District contract fulfilled."
	var sector: int=int(campaign_progress.get_value(key,"sector",-1))
	if sector<0 or sector>=game.Model.SECTORS.size(): return "No completed shifts yet."
	return "Best sector reached: "+game.Model.SECTORS[sector]+"."

func record_campaign_shift(model) -> void:
	var key="origin_%d" % model.s.business.origin
	var previous: int=int(campaign_progress.get_value(key,"sector",-1))
	var reached: int=model.s.business.sector
	var was_complete: bool=campaign_progress.get_value(key,"completed",false)==true
	var completed: bool=was_complete or model.business_goal_met()
	var changed=reached>previous or completed!=was_complete
	for chapter in model.s.business.get("chapters",{}).get("best",{}):
		var milestone="mastery_"+chapter
		var level: int=model.s.business.chapters.best[chapter]
		if level>int(campaign_progress.get_value(key,milestone,0)):
			campaign_progress.set_value(key,milestone,level)
			changed=true
	if not changed: return
	campaign_progress.set_value(key,"sector",maxi(previous,reached))
	campaign_progress.set_value(key,"completed",completed)
	if campaign_progress.save(CAMPAIGN_PROGRESS_PATH)!=OK:
		game.set_status("Campaign record is available for this session. Could not save it.")

func rush_progress_text() -> String:
	if campaign_progress.get_value("rush_order","mastery",false)==true:
		return "Mastered · Rush order and guard batch both on time."
	if campaign_progress.get_value("rush_order","on_time",false)==true:
		return "Completed · Mastery: ship the rush order and guard batch on time."
	return "Main goal: ship the rush order on time. Mastery: also ship the guard batch on time."

func record_rush_result(on_time: bool, mastery: bool, finished: Array=[]) -> void:
	if not finished.is_empty():
		# #36: keep the run before this one, so a replay can show what it is being compared with.
		campaign_progress.set_value("rush_order","previous",campaign_progress.get_value("rush_order","last",[]))
		campaign_progress.set_value("rush_order","last",finished)
		campaign_progress.save(CAMPAIGN_PROGRESS_PATH)
	if not on_time: return
	if campaign_progress.get_value("rush_order","on_time",false)==true and (not mastery or campaign_progress.get_value("rush_order","mastery",false)==true):
		return
	campaign_progress.set_value("rush_order","on_time",true)
	if mastery: campaign_progress.set_value("rush_order","mastery",true)
	if campaign_progress.save(CAMPAIGN_PROGRESS_PATH)!=OK:
		game.set_status("Rush Order progress is available for this session. Could not save it.")

## PX-010: the finished result of a shift about to be replayed.
func keep_attempt(model) -> void:
	campaign_progress.set_value("attempts",Insights.attempt_key(model),Insights.attempt(model))
	if campaign_progress.save(CAMPAIGN_PROGRESS_PATH)!=OK: game.set_status("The previous result is kept for this session only. Could not save it.")

func previous_attempt(model) -> Dictionary:
	var kept=campaign_progress.get_value("attempts",Insights.attempt_key(model),{})
	return kept if kept is Dictionary and kept.has_all(["minute","on_time","late","cash","kept","missed"]) else {}

func launch_campaign_selection() -> void:
	if campaign_selection<3:
		launch(campaign_selection,false)
		return
	var scenario=FileAccess.get_file_as_string("res://Training/rush-order.json")
	var error: String=game.start_workplace_case(scenario)
	if not error.is_empty(): refuse(error)

func refuse(text: String) -> void:
	message.text=text
	game.workshop_audio.feedback("refuse")

func launch(origin: int, sandbox: bool) -> void:
	enter_session()
	game.launch_business(origin,sandbox)
	if not sandbox: game.CampaignProgressUI.show_brief(game)

func enter_session() -> void:
	session_open=true
	hide()
	screen=""

const BACKUP_STATUS={"recovered":"Recovered from backup","kept":"Backup kept","none":""} # G-005: no backup yet is no news

## One description of a save for Continue and Load: name, mode, place, shift and minute, then save time and backup status.
func save_description(data: Dictionary, include_shift: bool=true) -> String:
	var state: Dictionary=data.get("current",{})
	var business: Dictionary=state.get("business",{})
	var mode: String="Container terminal" if data.has("terminal") else "Market" if data.has("market") else {"campaign":"Campaign","sandbox":"Sandbox","workplace":"Workshop"}.get(state.get("mode",""),"Friday Rush" if state.get("friday",false) else "First Shift")
	var parts: Array[String]=[]
	if not str(data.get("name","")).is_empty(): parts.append(data.name)
	if business.has("company"): parts.append(str(business.company))
	parts.append(mode)
	if mode=="Workshop": parts.append(str(state.get("workplace",{}).get("name","")))
	elif mode=="Campaign": parts.append(Model.SECTORS[clampi(int(business.get("sector",0)),0,Model.SECTORS.size()-1)])
	if include_shift: parts.append("Shift %d" % business.get("shift",1))
	if mode!="Market": parts.append("Minute %d" % (state.get("minute",0)-business.get("shift_start",0)))
	var status: String=BACKUP_STATUS.get(data.get("backup","none"),BACKUP_STATUS.none)
	var second: Array=[str(data.saved_at).replace("T"," ") if data.has("saved_at") else "",status].filter(func(part): return part!="")
	return "\n".join([" · ".join(parts)]+([] if second.is_empty() else [" · ".join(second)]))

func open_load() -> void:
	return_screen=PAUSE if session_open else TITLE
	show_page("load","Load a saved shift")
	if latest_slot()<0 and not session_open:
		add_action(L.t("Guided First Shift"),start_guide).theme_type_variation="AccentButton"
		add_action(L.t("Play"),func(): open_door("Play"))
		return
	for slot in range(4):
		var data: Dictionary=game.read_slot(slot)
		var label: String=game.slot_label(slot,"")
		if not data.is_empty():
			label+="\n"+describe_save(data)
		else:
			label+="  ·  "+L.t("Empty")
		var button=add_action(label,func():
			if session_open: confirm_discard("Load this saved shift?",func(): open_saved(slot))
			else: open_saved(slot)
		,data.is_empty())
		if data.is_empty(): continue
		# The picture stands beside its own slot.
		var row=HBoxContainer.new()
		row.add_theme_constant_override("separation",10)
		menu_box.add_child(row)
		button.reparent(row)
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(SaveThumbnail.node(data.get("current",{})))

func open_saved(slot: int) -> void:
	var previous=game.model
	game.load_game(slot)
	if game.model==previous:
		refuse("This save could not be loaded. The previous session was kept. Choose another slot or import a portable save.")
		return
	enter_session()

func latest_slot() -> int:
	var latest=-1
	var modified: int=-1
	for slot in range(4):
		var data: Dictionary=game.read_slot(slot)
		if data.is_empty(): continue
		var stamp: int=data.modified
		if stamp>modified:
			latest=slot
			modified=stamp
	return latest

func open_previous() -> void:
	if return_screen==PAUSE: open_pause()
	else: open_title()

func confirm_discard(title: String, action: Callable, text: String="Progress since the last save may be lost.", buttons: Array=[]) -> void:
	var focus=get_viewport().gui_get_focus_owner()
	var focus_ref=weakref(focus) if focus!=null else null
	var dialog=ConfirmationDialog.new()
	dialog.title=title
	dialog.dialog_text=text
	dialog.dialog_autowrap=text.length()>60
	if not buttons.is_empty():
		dialog.ok_button_text=L.t(buttons[0])
		dialog.cancel_button_text=L.t(buttons[1])
	dialog.confirmed.connect(action)
	dialog.confirmed.connect(dialog.queue_free)
	var cancel=func():
		dialog.queue_free()
		if focus_ref!=null: restore_focus.call_deferred(focus_ref)
	dialog.canceled.connect(cancel)
	dialog.close_requested.connect(cancel)
	add_child(dialog)
	dialog.popup_centered(Vector2i(460,120))

func open_settings() -> void:
	return_screen=PAUSE if session_open else TITLE
	show_page("settings","Settings","Changes are saved on this computer.")
	add_mode("Display and accessibility","Window mode, text size, grid contrast and motion.",open_display_settings)
	add_mode("Audio","Music, workshop sounds and alerts.",open_audio_settings)
	add_mode("Controls and shortcuts","Change the keys used on the floor.",open_controls)
	add_settings_section("Game")
	add_action(L.f("Interface: %s",L.t("Simple guided mode") if SimpleMode.enabled(game) else L.t("Full interface")),func():
		SimpleMode.toggle(game)
		open_settings())
	add_action(L.f("Menu pages: %s",L.t("only what a new player needs") if CalmStart.on(self) else L.t("everything")),func():
		CalmStart.turn(self,not CalmStart.on(self))
		open_settings())
	var trainer: bool=settings.get_value("gameplay","trainer_controls",false)
	add_action(L.f("Trainer controls: %s",L.t("On" if trainer else "Off")),func():
		settings.set_value("gameplay","trainer_controls",not trainer)
		store_settings()
		open_settings())
	var only: bool=settings.get_value("gameplay","reviewed_only",false)
	add_action(L.f("Hazard lessons: %s",L.t("only reviewed ones") if only else L.t("all, drafts too")),func(): # #1533
		settings.set_value("gameplay","reviewed_only",not only)
		store_settings()
		open_settings())
	add_action(L.f("Evenings at home after a shift: %s",L.t("On" if EveningUi.wanted(game) else "Off")),func(): # #1627
		EveningUi.want(game,not EveningUi.wanted(game))
		open_settings())
	var places: Array=LegalBasis.PROFILES.keys().filter(func(id): return id!="generic") # #1541: the first and the last row are no profile
	add_choice("Where you work (for lessons that rest on law)",["Not said"]+places.map(func(id): return LegalBasis.PROFILES[id].title)+["Another place"],([""]+places+["elsewhere"]).find(LegalBasis.here),func(index: int):
		settings.set_value("player","place",([""]+places+["elsewhere"])[index])
		store_settings())
	var languages: Array=L.languages()
	var at: int=maxi(0,languages.map(func(row): return row[0]).find(TranslationServer.get_locale()))
	add_settings_section("Language and units")
	add_choice("Language",languages.map(func(row): return row[1]),at,func(index: int):
		settings.set_value("accessibility","locale",languages[index][0])
		store_settings()
		open_settings())
	add_action(L.f("Lengths: %s",L.t("Feet and inches") if L.feet else L.t("Metres")),func():
		settings.set_value("accessibility","feet",not L.feet)
		store_settings()
		open_settings())
	var symbol: int=maxi(0,L.CURRENCIES.find(L.currency))
	add_choice("Currency symbol",L.CURRENCIES,symbol,func(index: int):
		settings.set_value("accessibility","currency",L.CURRENCIES[index])
		store_settings()
		open_settings())
	add_action("Translation packs…",func(): TranslationUi.open(self))
	add_settings_section("Help")
	add_action("Save problem report…",open_problem_report)
	add_action("Something stops me from playing…",func(): BarrierReport.open(game))
	var locale_note=Label.new()
	locale_note.name="LocaleNote"
	locale_note.text=L.t(LOCALE_NOTE)
	locale_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	menu_box.add_child(locale_note)

func open_display_settings() -> void:
	show_page("display","Display and accessibility")
	add_settings_section("Pause the clock when")
	for choice in [["commitments","A new order arrives: %s"],["deadlines","A delivery is late: %s"],["overdue","An order is overdue and not delivered: %s"],["critical","A fault or incident happens: %s"]]:
		var state: String="First one in a challenge" if choice[0]=="overdue" else "First time only"
		if settings.has_section_key("time",choice[0]): state="On" if settings.get_value("time",choice[0],false) else "Off"
		add_action(L.f(choice[1],L.t(state)),func():
			change_setting("time",choice[0],not settings.get_value("time",choice[0],false))
		)
	add_settings_section("Window and performance")
	var full: bool=settings.get_value("display","fullscreen",false)
	add_choice("Display",["Windowed","Fullscreen"],int(full),func(index: int): change_setting("display","fullscreen",index==1))
	if not OS.has_feature("web"):
		add_choice("Window size",WINDOW_SIZES.map(func(room): return "%d × %d" % [room.x,room.y]),window_size_index(),func(index: int):
			settings.set_value("display","window_size",index)
			apply_window_size()
			save_settings()
			open_display_settings()).disabled=full
	var cap: int=settings.get_value("display","cap",60)
	add_choice("Frame limit",FRAME_CAPS.map(func(limit): return "Unlimited" if limit==0 else str(limit)),FRAME_CAPS.find(cap),func(index: int): change_setting("display","cap",FRAME_CAPS[index]))
	add_action(L.f("VSync: %s",L.t("On" if settings.get_value("display","vsync",true) else "Off")),func():
		change_setting("display","vsync",not settings.get_value("display","vsync",true))
	)
	if session_open:
		add_settings_section("This factory")
		add_choice("Colour of the floor",["Warm workshop","Cool workshop","Stone workshop"],int(game.model.s.get("factory_finish",0)),func(index: int):
			game.model.set_factory_finish(index)
			game.queue_redraw())
		add_choice("Company colour: signs, vehicles and clothing",["No company colour"]+Company.SIGNS.map(func(sign): return sign[0]),SiteLook.colour_index(game.model.s)+1,func(index: int):
			SiteLook.set_colour(game.model,index-1)
			game.queue_redraw())
		add_action(DeviceWords.say("Photo mode: hide the interface and pause (Enter saves, Escape leaves)"),func():
			enter_session() # G-218: closing one page only opens the page before it, and photo mode waits for the floor
			game.floor_camera.enter_photo_mode())
		add_action("Gallery of finished places",func():
			enter_session()
			GalleryUi.open(game))
	var looks: Array=["3D","Drawn"]
	if game.floor_camera.RealArt.available(): looks.append("Realistic")
	elif game.RealDownload.offered(): looks.append("Realistic (about 90 MB to download)")
	add_choice("Floor pictures",looks,game.floor_camera.floor_look(),func(index: int):
		if index==2 and not game.floor_camera.RealArt.available():
			fetch_real_floor()
			return
		game.floor_camera.set_floor_look(index)
		open_display_settings()) # without the 3D models the choice falls back
	add_choice("Detail of the floor",["Less when the game gets slow","Always full"],int(not game.detail.automatic),func(index: int): change_setting("display","full_detail",index==1))
	if not game.detail.words().is_empty():
		var now:=Label.new()
		now.name="DetailNow"
		now.text=L.t(game.detail.words())
		now.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		menu_box.add_child(now)
	add_settings_section("Readability and motion")
	add_action(L.f("Motion: %s",L.t("Reduced" if game.reduced_motion else "Smooth")),func(): game.toggle_motion(); open_display_settings())
	add_action(L.f("Grid contrast: %s",L.t("High" if game.strong_grid else "Normal")),func(): game.toggle_grid_contrast(); open_display_settings())
	var text_size=menu_text_size()
	add_choice("Menu text",["Standard","Large","Extra large"],MENU_TEXT_SIZES.find(text_size),func(index: int): change_setting("accessibility","menu_text_size",MENU_TEXT_SIZES[index]))
	add_choice("Floor text",["Standard","Large","Extra large"],floor_text_step(),func(index: int): change_setting("accessibility","floor_text",index))
	add_action("Restore display defaults",func():
		if settings.has_section("display"): settings.erase_section("display")
		settings.set_value("display","window_size",2)
		for row in RESET_KEYS:
			if settings.has_section_key(row[0],row[1]): settings.erase_section_key(row[0],row[1])
		if game.reduced_motion: game.toggle_motion()
		if game.strong_grid: game.toggle_grid_contrast()
		game.floor_camera.set_floor_look(1) # forgets an earlier choice of the realistic pictures
		game.floor_camera.set_floor_look(game.floor_camera.standard_look())
		store_settings()
		apply_window_size()
		open_display_settings()
		message.text=L.t("Restored. Every option on this page is back to its standard.")
	)

## What Restore display defaults clears besides the window: text sizes and the reasons to pause. Language, currency and keys stay.
const RESET_KEYS=[["accessibility","menu_text_size"],["accessibility","floor_text"],["time","commitments"],["time","deadlines"],["time","overdue"],["time","critical"]]

## Floor text: 0 standard, 1 large, 2 extra large. Settings from before three steps hold true for large.
func floor_text_step() -> int:
	return clampi(int(settings.get_value("accessibility","floor_text",0)),0,2)

## The bars and cards over the floor follow whichever text setting is larger. They share the window with the floor, so they grow by
## two points a step, where a page grows by four.
func hud_text_extra() -> int:
	return 2*maxi(floor_text_step(),MENU_TEXT_SIZES.find(menu_text_size()))

## G-216: a setting with its choices in a list, so all of them can be seen before one is picked.
## The browser version fetches the realistic pictures when they are first chosen. Play can go on meanwhile.
func fetch_real_floor() -> void:
	if has_node("RealDownload"): return
	var download=game.RealDownload.new()
	download.name="RealDownload"
	add_child(download)
	download.progress.connect(func(done: int):
		if visible and screen=="display": message.text=L.f("Downloading the realistic pictures: %s of about 90 MB. You can go on playing.",str(done/1000000)))
	download.finished.connect(func(ok: bool):
		if ok: game.floor_camera.set_floor_look(2)
		var said:=L.t("The realistic pictures are ready, and the floor shows them now." if ok else "The realistic pictures could not be downloaded. Check the connection and choose them again.")
		game.set_status(said)
		if visible and screen=="display": open_display_settings()
		message.text=said)
	download.begin()


func add_choice(label: String, options: Array, selected: int, chosen: Callable) -> OptionButton:
	var row:=HBoxContainer.new()
	var caption:=Label.new()
	caption.text=L.t(label)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	row.add_child(caption)
	var picker:=OptionButton.new()
	picker.accessibility_name=caption.text
	picker.custom_minimum_size.y=theme.default_font_size+20
	for option in options: picker.add_item(L.t(option))
	picker.select(selected)
	picker.item_selected.connect(chosen)
	row.add_child(picker)
	menu_box.add_child(row)
	return picker

func add_settings_section(title: String) -> void:
	var label=Label.new()
	label.text=L.t(title)
	label.add_theme_color_override("font_color",UiTheme.TEAL_DARK)
	label.add_theme_font_override("font",UiTheme.heading_font())
	menu_box.add_child(label)

func open_audio_settings() -> void:
	show_page("audio","Audio")
	add_action(L.f("Master sound: %s",L.t("Muted" if settings.get_value("audio","muted",false) else "On")),func():
		change_setting("audio","muted",not settings.get_value("audio","muted",false))
	)
	add_audio_level("Master","volume",100)
	for channel in WorkshopAudio.CHANNELS:
		add_audio_level(channel,channel.to_lower(),WorkshopAudio.CHANNELS[channel])

func add_audio_level(label: String, key: String, default_value: int) -> void:
	var volume=HSlider.new()
	volume.min_value=0
	volume.max_value=100
	volume.step=5
	volume.value=settings.get_value("audio",key,default_value)
	var volume_label=Label.new()
	volume_label.text=L.f("%s volume: %d%%",[L.t(label),volume.value])
	volume.focus_mode=Control.FOCUS_ALL
	volume.tooltip_text=L.f("%s volume",L.t(label))
	menu_box.add_child(volume_label)
	menu_box.add_child(volume)
	volume.value_changed.connect(func(value: float):
		volume_label.text=L.f("%s volume: %d%%",[L.t(label),value])
		settings.set_value("audio",key,value)
		apply_audio_settings()
		save_settings()
	)

func change_setting(section: String,key: String,value) -> void:
	settings.set_value(section,key,value)
	store_settings()
	if section=="display" and key=="fullscreen" and value==false: apply_window_size()
	if section=="audio": open_audio_settings()
	else: open_display_settings()

func store_settings() -> void:
	apply_settings()
	save_settings()

func save_settings() -> void:
	if settings.save(SETTINGS_PATH)!=OK: message.text="Could not save settings. Changes apply for this session."

func apply_settings() -> void:
	var locale: String=str(settings.get_value("accessibility","locale",L.system_locale()))
	var before: String=TranslationServer.get_locale()
	if not L.select_locale(locale): TranslationServer.set_locale("en")
	if TranslationServer.get_locale()!=before and game.session_panels!=null: game.language_changed()
	L.feet=bool(settings.get_value("accessibility","feet",false))
	var currency: String=str(settings.get_value("accessibility","currency","$"))
	L.currency=currency if currency in L.CURRENCIES else "$"
	Reviews.only=bool(settings.get_value("gameplay","reviewed_only",false))
	var place: String=str(settings.get_value("player","place",""))
	LegalBasis.here=place if place in ["","elsewhere"] or LegalBasis.supported(place) and place!="generic" else ""
	if DisplayServer.get_name()!="headless":
		var mode=DisplayServer.WINDOW_MODE_FULLSCREEN if settings.get_value("display","fullscreen",false) else DisplayServer.WINDOW_MODE_WINDOWED
		var vsync=DisplayServer.VSYNC_ENABLED if settings.get_value("display","vsync",true) else DisplayServer.VSYNC_DISABLED
		if DisplayServer.window_get_mode()!=mode: DisplayServer.window_set_mode(mode)
		if DisplayServer.window_get_vsync_mode()!=vsync: DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps=int(settings.get_value("display","cap",60))
	var automatic: bool=not settings.get_value("display","full_detail",false)
	if game.detail.automatic!=automatic: game.detail.set_automatic(automatic)
	apply_audio_settings()
	var box_size=menu_text_size()
	UiTheme.menu_growth=box_size-MENU_TEXT_SIZES[0]
	if theme==null: theme=UiTheme.build()
	theme.default_font_size=box_size
	var guide_theme=UiTheme.build(box_size)
	guide_theme.default_font_size=box_size
	guide_card.theme=guide_theme
	update_menu_layout()
	game.apply_floor_text(hud_text_extra())

func window_size_index() -> int:
	var preferred=settings.get_value("display","window_size",2)
	if preferred is int and preferred>=0 and preferred<WINDOW_SIZES.size(): return preferred
	return 2

## G-002: a window size is meant for a screen at 100%. At 200% it takes twice the pixels, or its text is half as large as
## everywhere else. Never larger than what the screen has room for.
static func window_for(wanted: Vector2i, screen_scale: float, room: Vector2i) -> Vector2i:
	var large: Vector2=Vector2(wanted)*maxf(1.0,screen_scale)
	return Vector2i(large*minf(1.0,minf(room.x/large.x,room.y/large.y)))

func apply_window_size() -> void:
	if OS.has_feature("web") or DisplayServer.get_name()=="headless": return
	if get_window().mode!=Window.MODE_WINDOWED: return
	var window=get_window()
	var available: Rect2i=DisplayServer.screen_get_usable_rect(window.current_screen)
	var limit=available.size-Vector2i(48,80)
	if limit.x<=0 or limit.y<=0: return
	# Windows gives its scale only as dots per inch.
	var screen_scale: float=DisplayServer.screen_get_dpi(window.current_screen)/96.0 if OS.has_feature("windows") else DisplayServer.screen_get_scale(window.current_screen)
	if screen_scale<=1.0 and not settings.has_section_key("display","window_size"): return
	window.size=window_for(WINDOW_SIZES[window_size_index()],screen_scale,limit)
	window.position=available.position+(available.size-window.size)/2

func apply_audio_settings() -> void:
	set_audio_level(0,"volume",100,bool(settings.get_value("audio","muted",false)))
	for channel in WorkshopAudio.CHANNELS:
		set_audio_level(WorkshopAudio.ensure_bus(channel),channel.to_lower(),WorkshopAudio.CHANNELS[channel])

func set_audio_level(bus: int, key: String, default_value: int, muted: bool=false) -> void:
	var level=clampf(float(settings.get_value("audio",key,default_value))/100.0,0.0,1.0)
	AudioServer.set_bus_mute(bus,muted or level==0.0)
	AudioServer.set_bus_volume_db(bus,linear_to_db(maxf(0.0001,level)))

func open_controls() -> void:
	show_page("controls","Controls","Tab moves between controls. Arrow keys move the floor cursor or pan the camera. Escape closes the current view.")
	var gamepad_help=Label.new()
	gamepad_help.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	gamepad_help.text="Controller: D-pad moves, A selects, B goes back, X runs or pauses, Y opens the floor cursor. Shoulders cycle controls. Start opens Pause."
	menu_box.add_child(gamepad_help)
	message.text=L.t("Choose an action, then press its new key. Escape keeps the old one.")
	for action in SHORTCUTS:
		var row=HBoxContainer.new()
		var label=Label.new()
		label.text=L.t(SHORTCUT_LABELS.get(action,action.capitalize()))
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(label)
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var key_button:=Button.new()
		key_button.name="Key_"+action
		key_button.custom_minimum_size=Vector2(theme.default_font_size*8,theme.default_font_size+20)
		row.add_child(key_button)
		menu_box.add_child(row)
		var show_key=func():
			key_button.remove_meta("listening")
			key_button.text=key_name(shortcut(action))
			key_button.accessibility_name="%s: %s" % [label.text,key_button.text]
		show_key.call()
		key_button.pressed.connect(func():
			key_button.set_meta("listening",true)
			key_button.text=L.t("Press a key…"))
		key_button.focus_exited.connect(func(): if key_button.has_meta("listening"): show_key.call())
		key_button.gui_input.connect(func(event: InputEvent):
			if not (event is InputEventKey and event.pressed and not event.echo and key_button.has_meta("listening")): return
			key_button.accept_event()
			var key: int=event_key(event)
			if key in [KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META]: return
			show_key.call()
			if key==KEY_ESCAPE: return
			if not key in SHORTCUT_KEYS:
				refuse(L.f("%s cannot be used here. Try a letter such as J or N.",key_name(key)))
				return
			for other in SHORTCUTS:
				if other!=action and shortcut(other)==key:
					refuse(L.f("That key is assigned to %s. Choose a different key.",L.t(SHORTCUT_LABELS[other])))
					return
			for other in Builder.ACTIONS:
				if Builder.ACTIONS[other].key==key and key not in SHORTCUTS.values():
					refuse(L.f("That key is assigned to %s. Choose a different key.",L.t(Builder.ACTIONS[other].text)))
					return
			settings.set_value("controls",action,key)
			save_settings()
			show_key.call()
			message.text=L.f("%s: %s",[label.text,key_button.text])
			game.refresh())
	add_action("Reset shortcuts",func():
		if settings.has_section("controls"): settings.erase_section("controls")
		if settings.has_section_key("accessibility","floor_shortcut"): settings.erase_section_key("accessibility","floor_shortcut")
		save_settings()
		open_controls()
	)

## The keys an action may have: those the floor does not already use for something else.
const SHORTCUT_KEYS=[KEY_SPACE,KEY_HOME,KEY_F6,KEY_F8,KEY_V,KEY_R,KEY_F,KEY_B,KEY_G,KEY_H,KEY_J,KEY_K,KEY_L,KEY_W,KEY_Q,KEY_E,KEY_M,KEY_DELETE,KEY_BRACKETLEFT,KEY_BRACKETRIGHT,KEY_N,KEY_T,KEY_X,KEY_O,KEY_P,KEY_U]

static func key_name(key: int) -> String:
	return {KEY_BRACKETLEFT:"[",KEY_BRACKETRIGHT:"]"}.get(key,L.t(OS.get_keycode_string(key)))

func shortcut(action: String) -> int:
	var fallback: int=SHORTCUTS[action]
	if action=="floor" and settings.get_value("accessibility","floor_shortcut",KEY_F6)==KEY_F8: fallback=KEY_F8
	return int(settings.get_value("controls",action,fallback))

## The standard key that a pressed key stands for now, or 0 when the player moved its action to another key.
func meant_key(pressed: int) -> int:
	for action in SHORTCUTS: if shortcut(action)==pressed: return SHORTCUTS[action]
	return 0 if pressed in SHORTCUTS.values() else pressed

## The key of a builder action now, or 0 when the player gave it to something else.
func builder_key(action: String) -> int:
	var key: int=Builder.ACTIONS[action].key
	for name in SHORTCUTS: if SHORTCUTS[name]==key: return shortcut(name)
	return key if meant_key(key)==key else 0

## The key an input event stands for: its physical position, or the keycode when only that is set.
static func event_key(event: InputEventKey) -> int:
	return int(event.physical_keycode) if event.physical_keycode!=KEY_NONE else int(event.keycode)

func floor_shortcut() -> int:
	return shortcut("floor")

func menu_text_size() -> int:
	var box_size: int=int(settings.get_value("accessibility","menu_text_size",MENU_TEXT_SIZES[0]))
	return box_size if box_size in MENU_TEXT_SIZES else MENU_TEXT_SIZES[0]

## The save a problem report carries (#76): the shift in play, else the newest save file on disk, readable or not.
func report_save() -> Dictionary:
	var text: String=""
	if session_open: text=game.portable_save_text()
	else:
		var newest: int=-1
		for slot in range(4):
			for path in game.slot_paths(slot).slice(0,2):
				if FileAccess.file_exists(path) and int(FileAccess.get_modified_time(path))>newest:
					newest=FileAccess.get_modified_time(path)
					text=FileAccess.get_file_as_string(path)
	if text.is_empty(): return {"text":"","status":"No save was available."}
	if game.parse_save_text(text).is_empty():
		return {"text":text,"status":("Invalid. This save cannot be loaded; it is here for diagnosis only. "+game.save_problem).strip_edges()}
	return {"text":text,"status":"Readable by this build."}

## Shows everything the report holds before anything is written. The file goes only where the player puts it.
func open_problem_report() -> void:
	var save: Dictionary=report_save()
	var text: String=Exchange.problem_report(str(ProjectSettings.get_setting("application/config/version")),save.text,save.status,Exchange.recent_log())
	var dialog=ConfirmationDialog.new()
	dialog.name="ProblemReport"
	dialog.title=L.t("Save problem report")
	dialog.ok_button_text=L.t("Save report…")
	var body=VBoxContainer.new()
	dialog.add_child(body)
	var warning=Label.new()
	warning.text=L.t("This file holds your factory and crew data, including names you typed. Read it before you share it. Nothing is sent anywhere.")
	warning.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	warning.custom_minimum_size.x=640
	body.add_child(warning)
	var preview=TextEdit.new()
	preview.name="Preview"
	preview.text=Exchange.report_preview(text)
	Exchange.read_only(preview)
	preview.custom_minimum_size=Vector2(640,340)
	body.add_child(preview)
	dialog.confirmed.connect(func():
		Exchange.save_json(self,"under-new-management-problem-report.json",text,func(result: Dictionary):
			message.text=result.get("error",L.t("Problem report saved. Nothing was sent.")))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(680,480))

func open_credits() -> void:
	show_page("credits","Credits")
	var body=Label.new()
	body.name="CreditsBody"
	body.text=L.t("Under New Management: A Matter of Process")+"\n\n"+L.t("Built with Godot Engine. See the accompanying licence and third-party notices.")
	body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_color_override("font_color",UiTheme.INK)
	menu_box.add_child(body)














