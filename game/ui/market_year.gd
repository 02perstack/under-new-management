extends RefCounted
## G-170, G-175: the market's front page. A year is four quarters; each opens with one event and three answers, on the
## rivals' faces, a share bar and a cash line instead of tables. The rules live in game/sim/market_season.gd. Every figure
## and the player's own decisions stay one press away on market_panel.gd, the class number on the settings page here.

const Figures=preload("res://game/ui/market_panel.gd")
const Season=preload("res://game/sim/market_season.gd")
const Market=preload("res://game/sim/market.gd")
const Round=preload("res://game/sim/market_round.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Model=preload("res://game/sim/simulation.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

const STUDENT=0
## The people behind the four firms, drawn like the crew (game/sim/crew_profile.gd names the parts).
const FACES=[
	{"name":"You","department":"office","appearance":{"skin":1,"hair_style":2,"hair_colour":1,"headwear":"none","glasses":false,"ppe":["lanyard"]}},
	{"name":"Price cutter","department":"logistics","appearance":{"skin":0,"hair_style":0,"hair_colour":4,"headwear":"cap","glasses":false,"ppe":["hi_vis"]}},
	{"name":"Quality leader","department":"quality","appearance":{"skin":4,"hair_style":5,"hair_colour":0,"headwear":"none","glasses":true,"ppe":["lab_coat"]}},
	{"name":"Steady follower","department":"assembly","appearance":{"skin":2,"hair_style":3,"hair_colour":5,"headwear":"none","glasses":false,"ppe":[]}}]
const EVENTS={
	"cutter":["Price cutter starts a sale","Its price drops by about %s for this quarter, and buyers compare."],
	"steel":["Steel gets dearer","Your supplier Standard asks %d%% more until the year ends. Your rivals pay it too."],
	"strike":["The drivers are on strike","Everything from Standard arrives a whole shift late this quarter."],
	"rush":["Everybody needs it now","This quarter brings a fifth more orders, and most of them are urgent."],
	"slack":["A quiet quarter","Customers order a quarter less than usual."]}

static func open(shell, notice: String="", restart: bool=false, class_seed: int=0) -> void:
	var market=Figures.ready_market(shell,restart,class_seed,func(): open(shell))
	if market==null: return
	var store=shell.get_meta("market_store")
	var busy: bool=shell.has_meta("market_busy")
	var running: bool=Season.running(market)
	var now: int=Season.quarter(market)
	var note: Array[String]=Figures.damage(store)
	note.append(L.f("Year %d · quarter %d of %d",[now/Season.QUARTERS+1,now%Season.QUARTERS+1,Season.QUARTERS]))
	if not store.save_problem.is_empty(): note.append(L.t("This market could not be saved on this computer. You can keep playing, but closing the game loses it."))
	shell.show_page("market_year",L.t("Market"),"\n".join(note))
	shell.page_scroll["market_year"]=0 # a new quarter starts at its result
	if running: shell.page_focus["market_year"]=[-1,1] # Stop, or play on
	var said: Label=Figures.label(shell,L.dynamic(notice),shell.page_bar)
	said.name="Said"
	said.visible=not notice.is_empty()
	if now>0 and not running: result_card(shell,market)
	shell.menu_box.add_child(faces(shell,market))
	var halves=HBoxContainer.new()
	halves.name="Halves"
	halves.add_theme_constant_override("separation",14)
	if now>0 or market.report.has("firms"): halves.add_child(charts(shell,market))
	shell.menu_box.add_child(halves)
	var group=ButtonGroup.new()
	halves.add_child(event_card(shell,market,group,busy))
	rule_card(shell,market)
	if busy:
		var stop: Button=shell.add_action(L.t("Stop the round after this shift"),func(): shell.set_meta("market_stop",true),false,shell.page_bar)
		stop.pressed.connect(func(): stop.disabled=true)
	elif running:
		shell.add_action(L.f("Play the rest of the quarter (%d shifts)",int(market.season.left)),func(): play(shell,market),false,shell.page_bar).theme_type_variation="AccentButton"
	else:
		shell.add_action(L.t("Play the quarter"),func():
			var chosen=group.get_pressed_button()
			var refusal: String="Choose one of the three answers first." if chosen==null else Season.begin(market,int(chosen.get_meta("answer")),STUDENT,ready_pick(shell))
			if refusal.is_empty():
				play(shell,market)
				return
			said.text=L.dynamic(refusal)
			said.show()
			shell.update_menu_layout(),false,shell.page_bar).theme_type_variation="AccentButton"
	shell.add_action(L.t("All figures and your own decisions"),func(): Figures.open(shell))
	shell.add_action(L.t("Market settings"),func(): settings(shell),busy)
	if running: return
	# The first button by its place, so that the page also opens at its top, with the faces in view.
	var node: Node=shell.menu_box.find_children("*","BaseButton",true,false).filter(func(one): return not one.disabled)[0]
	var path: Array[int]=[]
	while node!=shell.menu_box:
		path.push_front(node.get_index())
		node=node.get_parent()
	shell.page_focus["market_year"]=path

static func play(shell, market) -> void:
	var season: Dictionary=market.season
	var choices: Dictionary=season.choices.duplicate(true)
	if int(season.left)<Round.QUARTER_SHIFTS: # stopped halfway: what was changed meanwhile stands
		choices.price=int(market.firms[STUDENT].price)
		choices.markets=market.firms[STUDENT].markets
	Figures.play_round(shell,market,choices,int(season.left),Season.fresh(market))

## Four people with their price. The one who earned most last quarter smiles.
static func faces(shell, market) -> Control:
	var row=GridContainer.new()
	row.name="Faces"
	row.columns=4
	row.add_theme_constant_override("h_separation",10)
	var history: Array=market.season.get("history",[])
	var earned: Array=history.back().firms.map(func(firm): return firm.profit) if not history.is_empty() else []
	for i in range(market.firms.size()):
		var frame=PanelContainer.new()
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		frame.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.BUTTER_TINT if i==STUDENT else Color.WHITE,12,PageChart.INKS[i],2,0))
		var beside=HBoxContainer.new()
		beside.add_theme_constant_override("separation",8)
		frame.add_child(beside)
		var portrait=preload("res://game/ui/floor_hud.gd").CrewPortrait.new()
		var person: Dictionary=FACES[i].duplicate()
		if not earned.is_empty(): person.wellbeing={"morale":85 if earned[i]==earned.max() else (45 if earned[i]==earned.min() else 65)}
		portrait.present(person)
		beside.add_child(portrait)
		var lines=VBoxContainer.new()
		lines.add_theme_constant_override("separation",0)
		lines.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		lines.alignment=BoxContainer.ALIGNMENT_CENTER
		beside.add_child(lines)
		say(lines,L.t(Figures.NAMES[i]),true)
		say(lines,L.f("Price %s",Figures.money(market.firms[i].price)))
		if not earned.is_empty(): say(lines,L.f("Earned %s",Figures.money(earned[i])))
		row.add_child(frame)
	return row

static func say(into: Container, text: String, strong: bool=false) -> Label:
	var line=Label.new()
	line.text=text
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if strong: line.add_theme_font_override("font",UiTheme.heading_font())
	into.add_child(line)
	return line

static func card(into_name: String, fill: Color=Color.WHITE) -> Array:
	var frame=PanelContainer.new()
	frame.name=into_name
	frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel",UiTheme.panel_style(fill,12,UiTheme.INK,2,0))
	var lines=VBoxContainer.new()
	lines.add_theme_constant_override("separation",6)
	frame.add_child(lines)
	return [frame,lines]

static func charts(shell, market) -> Control:
	var column=VBoxContainer.new()
	column.name="Charts"
	column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation",8)
	var names: Array=Figures.NAMES.map(func(firm): return L.t(firm))
	var history: Array=market.season.get("history",[])
	var orders: Array=(history.back().firms if not history.is_empty() else market.report.firms).map(func(firm): return int(firm.orders))
	if orders.max()>0: column.add_child(PageChart.shares(L.t("Share of orders"),range(4).map(func(i): return [names[i],orders[i]])))
	if not history.is_empty():
		var rows: Array=[{"label":L.t("Year start"),"values":market.season.year_cash}]
		for entry in history: rows.append({"label":L.f("Quarter %d",int(entry.quarter)%Season.QUARTERS+1),"values":entry.firms.map(func(firm): return float(firm.cash))})
		column.add_child(PageChart.cash(L.t("Cash, by quarter"),names,rows))
	for chart in column.get_children(): chart.set_words(UiTheme.drawing_text(shell.theme.default_font_size))
	return column

static func event_card(shell, market, group: ButtonGroup, busy: bool) -> Control:
	var parts: Array=card("Event",UiTheme.BUTTER_TINT)
	var lines: VBoxContainer=parts[1]
	var id: String=Season.event(market)
	var about: String=EVENTS[id][1]
	say(lines,L.t(EVENTS[id][0]),true)
	say(lines,L.f(about,Figures.money(Season.OUTSIDE.cutter.cut["price cutter"])) if id=="cutter" else (L.f(about,Season.STEEL_PERCENT-100) if id=="steel" else L.t(about)))
	if Season.running(market):
		say(lines,L.f("Your answer: %s",answer_text(market,market.season.choices)[0]),true)
		if not busy: say(lines,L.f("Shifts played in this quarter: %d of %d.",[Round.QUARTER_SHIFTS-int(market.season.left),Round.QUARTER_SHIFTS]))
		return parts[0]
	var answers: Array=Season.answers(market)
	for i in range(answers.size()):
		var words: Array=answer_text(market,answers[i])
		var refusal: String=Season.problem(market,answers[i])
		var option=CheckBox.new() # in a group these are radio buttons
		option.button_group=group
		option.set_meta("answer",i)
		option.text=words[0]
		option.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		option.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		option.disabled=not refusal.is_empty()
		var why: String=words[1] if refusal.is_empty() else L.dynamic(refusal)
		UiTheme.set_accessible(option,words[0],why)
		lines.add_child(option)
		var indent=MarginContainer.new()
		indent.add_theme_constant_override("margin_left",30)
		lines.add_child(indent)
		say(indent,why)
	return parts[0]

## #1745: the year's new rule. First only news, then the notice, then the rule, and beside it who was ready. Getting
## ready goes with the quarter: one press chooses it, another takes it back.
static func rule_card(shell, market) -> void:
	var seen: Dictionary=Season.rule_view(market)
	var history: Array=market.season.get("history",[])
	var table: Array=[] if history.is_empty() else history.back().get("rule",[])
	if seen.is_empty() and table.is_empty(): return
	var parts: Array=card("Rule")
	var lines: VBoxContainer=parts[1]
	parts[0].set_meta("ready","")
	shell.menu_box.add_child(parts[0])
	if not table.is_empty():
		say(lines,L.t("Who was ready"),true)
		for row in table: say(lines,ready_text(row))
	if seen.is_empty(): return
	say(lines,L.t("In the news") if seen.name.is_empty() else L.f("New rule: %s",L.t(seen.name)),true)
	say(lines,L.t(seen.text))
	var who: String=L.t(Market.MARKETS[seen.market].name)
	match seen.phase:
		"dropped":
			say(lines,L.t("The rule was dropped. A firm that got ready early has paid for nothing this time."))
			return
		"sign": say(lines,L.f("Nobody knows yet whether a rule will come. Getting ready costs %s now, and %s once a rule is published.",[Figures.money(seen.cost),Figures.money(seen.later)]))
		"notice": say(lines,L.f("It holds from the next quarter. Then a firm that is not ready pays %s for every order for %s.",[Figures.money(seen.penalty),who]))
		"force": say(lines,L.f("It holds now. A firm that is not ready pays %s for every order for %s.",[Figures.money(seen.penalty),who]))
	if seen.phase!="sign": say(lines,L.t("Buyers of these orders prefer a firm that has its own equipment for the rule. You can also stop serving them, among all figures and your own decisions."))
	if not seen.way.is_empty(): say(lines,L.t("Your firm is ready for the rule.") if seen.way=="equip" else L.t("Your firm buys papers for every order."),true)
	if Season.running(market): return
	var offers: Array=[]
	if seen.way!="equip": offers.append(["equip",L.f("%s: %s",[L.t(seen.equip),Figures.money(seen.cost)])])
	if seen.way.is_empty() and seen.phase!="sign": offers.append(["paper",L.f("%s: %s for every order",[L.t(seen.paper),Figures.money(seen.each)])])
	var buttons: Array=[]
	for offer in offers:
		var button=Button.new()
		button.text=offer[1]
		button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var refusal: String=Rule.problem(market.firms[STUDENT],Season.rule(market),offer[0],Season.quarter(market)+1)
		button.disabled=not refusal.is_empty()
		buttons.append(button)
		lines.add_child(button)
		if button.disabled: say(lines,L.dynamic(refusal))
		button.pressed.connect(func():
			parts[0].set_meta("ready","" if parts[0].get_meta("ready")==offer[0] else offer[0])
			for i in offers.size(): buttons[i].text=L.f("Chosen for this quarter: %s",offers[i][1]) if parts[0].get_meta("ready")==offers[i][0] else offers[i][1]
			shell.update_menu_layout())

static func ready_pick(shell) -> String:
	var found=shell.menu_box.get_node_or_null("Rule")
	return "" if found==null else found.get_meta("ready")

static func ready_text(row: Dictionary) -> String:
	var name: String=L.t(Figures.NAMES[row.firm-1])
	if row.way=="left": return L.f("%s stopped serving these customers and earned %s this year.",[name,Figures.money(row.profit)])
	var values: Array=[name,Figures.money(row.spent),Figures.money(row.charged),Figures.money(row.profit)]
	match row.when:
		"sign": return L.f("%s got ready at the first signs: %s to get ready, %s in papers and penalties, %s earned this year.",values)
		"notice": return L.f("%s got ready after the notice: %s to get ready, %s in papers and penalties, %s earned this year.",values)
		"force": return L.f("%s got ready when the rule already held: %s to get ready, %s in papers and penalties, %s earned this year.",values)
	return L.f("%s never got ready: %s to get ready, %s in papers and penalties, %s earned this year.",values)

## [what the answer does, what it is likely to bring]
static func answer_text(market, choices: Dictionary) -> Array:
	var price: String=Figures.money(choices.price)
	var machine: Array=[]
	if not choices.capacity_change.is_empty() and int(choices.capacity_change[0].station)>=0:
		var model=market.firms[STUDENT].model
		var station: Dictionary=model.s.stations[int(choices.capacity_change[0].station)]
		machine=[L.dynamic(model.station_name(station)),Figures.money(model.equipment_upgrade_cost(station))]
	match choices.id:
		"raise": return [L.f("Raise your price to %s",price),L.t("You earn more on each order. Some buyers go elsewhere.")]
		"lower": return [L.f("Lower your price to %s",price),L.t("More buyers choose you, and you earn less on each order.")]
		"keep": return [L.f("Keep %s and change nothing",price),L.t("Nobody leaves because of your price. You carry the quarter yourself.")]
		"sign": return [L.f("Sign for a year at today’s steel price: %s now",Figures.money(choices.fee)),L.t("No rise for four quarters. It pays if enough of the year is left.")]
		"fixture": return [L.f("Keep %s and fit a fixture at Assembly: %s",[price,Figures.money(Model.FIXTURE_COST)]),L.t("Fewer parts fail inspection. Buyers look at quality as well as price.")]
		"urgent": return [L.t("Serve only the urgent buyers this quarter"),L.t("They pay 20% more and want it sooner. The other orders go to your rivals.")]
		"express": return [L.t("Buy from Express this quarter"),L.t("The steel comes on time and costs 25% more.")]
		"stock": return [L.f("Keep a reserve of %d lots, about %s of steel",[choices.reserve,Figures.money(int(choices.reserve)*market.firms[STUDENT].model.material_quote(0,0))]),L.t("A reserve keeps the machines fed while trucks are late. It ties up cash.")]
		"wait": return [L.t("Wait for Standard"),L.t("It costs nothing extra. Orders may run late, and a late order pays less.")]
	if machine.is_empty(): return [L.t("Upgrade a machine"),""]
	return [L.f("Upgrade a machine: %s, %s",machine),L.t("It works faster from now on, in every later quarter too.")]

## The last quarter's question; the answer waits behind a button. After the fourth quarter also how the year ended.
static func result_card(shell, market) -> void:
	var parts: Array=card("Result")
	var lines: VBoxContainer=parts[1]
	var done: int=Season.quarter(market)
	var history: Array=market.season.get("history",[])
	if done%Season.QUARTERS==0:
		var table: Array=Season.year_table(market)
		var place: int=range(table.size()).filter(func(i): return table[i].firm==STUDENT)[0]
		say(lines,L.f("Year %d is over. You are number %d of %d.",[done/Season.QUARTERS,place+1,table.size()]),true)
		say(lines,L.f("Cash added this year: %s.",", ".join(table.map(func(row): return "%s %s" % [L.t(Figures.NAMES[row.firm]),Figures.money(row.gain)]))))
	if history.is_empty(): return
	var mine: Dictionary=history.back().firms[STUDENT]
	say(lines,L.f("Last quarter you won %d orders, delivered %d and earned %s.",[mine.orders,mine.sales,Figures.money(mine.profit)]))
	var words: Array=lesson_text(Season.lesson(market))
	say(lines,words[0],true)
	var answer: Label=say(lines,words[1])
	answer.name="Answer"
	answer.hide()
	var show_it=Button.new()
	show_it.text=L.t("Show the answer")
	show_it.size_flags_horizontal=Control.SIZE_SHRINK_BEGIN
	show_it.pressed.connect(func():
		answer.show()
		show_it.hide()
		var next=lines.get_parent().get_parent().find_child("Event",true,false)
		var first: Array=next.find_children("*","CheckBox",true,false).filter(func(option): return not option.disabled) if next!=null else []
		if not first.is_empty(): first[0].grab_focus()
		shell.update_menu_layout())
	lines.add_child(show_it)
	shell.menu_box.add_child(parts[0])

static func lesson_text(lesson: Dictionary) -> Array:
	var best: String=L.t(Figures.NAMES[lesson.best])
	match lesson.about:
		"margin": return [L.f("%s delivered fewer orders than %s and earned the most. Why?",[best,L.t(Figures.NAMES[lesson.other])]),
			L.f("Each order left it %s after material and direct work, against %s. What an order leaves counts for more than how many there are.",[Figures.money(lesson.best_each),Figures.money(lesson.other_each)])]
		"late": return [L.f("%s won more orders than you. Price is not the whole reason. What else?",best),
			L.f("It delivered %s of its orders on time and you %s. Buyers remember the last three weeks, and a late order pays less.",[Figures.percent(lesson.best_rate),Figures.percent(lesson.rate)])]
	return [L.f("%s won the most orders. What did buyers see?",best),
		L.f("They compare three things: price (%s), quality at inspection, and orders on time (%s). A gain in one can pay for a loss in another.",[Figures.money(lesson.price),Figures.percent(lesson.on_time)])]

## The class number and the trainer's measures, away from the player's choices (G-170).
static func settings(shell) -> void:
	var market=shell.get_meta("market")
	shell.show_page("market_settings",L.t("Market settings"),L.t("For a class: with the same number every player gets the same events in the same order."))
	Figures.label(shell,L.t("Class number for the next market (0: the usual order, no demand swings or late suppliers)"))
	var field=LineEdit.new()
	field.accessibility_name=L.t("Class number")
	field.text=str(market.class_seed)
	shell.menu_box.add_child(field)
	shell.add_action(L.t("Start a new market with this number"),func():
		var asked: Variant=L.typed_whole(field.text)
		var wanted: int=0 if asked==null else asked
		if market.step==0: open(shell,"",true,wanted)
		else: Figures.start_over(shell,wanted,func(): open(shell,"",true,wanted)))
	Figures.label(shell,L.t("Rank the four firms by one measure:"))
	for measure in Standings.MEASURES:
		shell.add_action(L.t(Figures.MEASURE_NAMES[measure]),func(): Figures.standings(shell,measure),market.step==0)
