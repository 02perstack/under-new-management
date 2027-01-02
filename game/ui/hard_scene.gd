extends RefCounted
## #1628 and #1641: what stands around a painful scene: a plain warning before every play, a way out on every page that asks nothing and
## costs nothing, and a page that says where real help is found. A dilemma, a role day or a hazard lesson with a `warning` in its data gets
## all three; the data says only what the scene is about, and REST is the same for all. The list of services is a draft:
## only addresses that were opened stand in it, each with the day on which it was read.

const L=preload("res://game/ui/localization.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const SERVICES="res://game/data/support_services.json"
const HELP="Where to find real help"
const REST=["You can leave at any moment: every page has a button for it. Leaving costs nothing, and the game tells nobody. At most, this device remembers where you stopped. If you have been through something like this, you need not play it.",
	"An AI tool wrote this. Nobody has reviewed it. Please do not use it with a group before an adviser who knows the subject has read it."]

static func services() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SERVICES))

static func warning(entry: Dictionary) -> String:
	return "\n\n".join([RoleDay.text(entry.warning,L.spanish())]+REST.map(func(part): return L.t(part)))

static func page(game, title: String, text: String) -> void:
	game.session_panels.report_header.text=L.t(title).to_upper()
	game.report_text.text=text
	game.report_text.set_meta("story",true) # read before choosing, so a small window never folds it away
	game.inspector_history.guard("")
	game.report_scroll.set_deferred("scroll_vertical",0)
	game.open_detail_report()

static func clear(game) -> void:
	game.clear_report_links()
	game.session_panels.set_report_style("CASE FILE")
	game.session_panels.other_floor=true
	game.session_panels.directory=true

## `picks` are the decisions of an earlier visit; `begin` opens the scene after the decisions it is given.
static func warn(game, entry: Dictionary, picks: Array, begin: Callable, back: Callable) -> void:
	clear(game)
	if not picks.is_empty(): game.report_link(L.f("Go on with decision %d of %d",[picks.size()+1,RoleDay.followed(entry.duplicate(true),picks).moments.size()]),func(): begin.call(picks))
	game.report_link(L.t("Go on to the scene" if picks.is_empty() else "Start the scene again"),func(): begin.call([]))
	game.report_link(L.t("Not today: back to the list"),back)
	game.report_link(L.t(HELP),func(): show_help(game,func(): warn(game,entry,picks,begin,back),back))
	page(game,"Before you begin",warning(entry))

## The way out of a painful scene stands in the bottom bar beside Back, where no text can push it out of sight.
static func way_out(game, leave: Callable) -> void:
	var link: Button=game.report_link(L.t("Leave this scene now"),leave)
	link.name="LeaveScene"
	game.session_panels.pin_report_action(link)

## Under the answers of every page of such a scene.
static func ways_out(game, leave: Callable, again: Callable) -> void:
	way_out(game,leave)
	game.report_link(L.t(HELP),func(): show_help(game,again,leave)).name="RealHelp"

## Opened from any page; Back, Escape and its own button lead to the page before it. From a painful scene `leave` leads out at once.
static func show_help(game, back: Callable, leave: Callable=Callable()) -> void:
	game.inspector_history.push(game,back)
	game.inspector_history.entries.back().caption="Back to where you were"
	var spanish: bool=L.spanish()
	var list: Dictionary=services()
	var day: PackedStringArray=str(list.read).split("-")
	clear(game)
	game.report_link(L.t("Back to where you were"),func(): game.inspector_history.back(game))
	if leave.is_valid(): way_out(game,func():
		game.inspector_history.entries.pop_back() # the way back into the scene
		leave.call())
	page(game,HELP,"\n\n".join([L.t("If you are in danger now, ring the emergency number of your country."),
		L.t("Somebody you trust can come with you: a friend, a colleague, a doctor, a union or a works council. In many countries an equality body or the labour inspectorate also answers questions about harassment at work, often without asking for your name.")]
		+list.regions.map(func(region): return RoleDay.text(region.place,spanish).strip_edges().to_upper()+"\n"+"\n".join(region.services.map(func(row): return "• %s: %s\n   %s.\n   %s" % [row.name,row.contact,RoleDay.text(row.what,spanish),row.url]))+("\n"+RoleDay.text(region.missing,spanish) if region.has("missing") else ""))
		+[L.t("No line in this list is only for people after an accident at work: we found none. Tell a doctor as well if an accident stays with you."),
		L.t("This list is short. If your country is not in it, look for the equality body, the labour inspectorate or a crisis line there."),
		L.f("The addresses were read on %s. Numbers change, so look at the page itself. This page is a draft by an AI tool, and no adviser who knows the subject has checked it.",["%d/%d/%s" % [int(day[2]),int(day[1]),day[0]] if spanish else str(list.read)])]))
