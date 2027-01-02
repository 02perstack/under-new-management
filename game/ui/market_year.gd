extends RefCounted
## G-170, G-175: the market's front page. A year is four quarters; each opens with one event and three answers, on the
## rivals' faces, a share bar and a cash line instead of tables. The rules live in game/sim/market_season.gd. Every figure
## and the player's own decisions stay one press away on market_panel.gd, the class number on the settings page here.

const Figures=preload("res://game/ui/market_panel.gd")
const Season=preload("res://game/sim/market_season.gd")
const Market=preload("res://game/sim/market.gd")
const Round=preload("res://game/sim/market_round.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Replay=preload("res://game/sim/market_replay.gd")
const Session=preload("res://game/sim/market_session.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Model=preload("res://game/sim/simulation.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const UiTheme=preload("res://game/ui/ui_theme.gd")
const L=preload("res://game/ui/localization.gd")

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
	var again: Dictionary=shell.get_meta("market_replay",{})
	var over: bool=not again.is_empty() and now==int(again.end)
	if not over: note.append(L.f("Year %d · quarter %d of %d",[now/Season.QUARTERS+1,now%Season.QUARTERS+1,Season.QUARTERS]))
	if not again.is_empty(): note.append(L.f("Replay: you run %s from quarter %d on. The other firms do what they did the first time. The replay is not kept when you close the game.",[L.t(Figures.NAMES[Season.seat(market)]),int(again.from)%Season.QUARTERS+1]))
	if not store.save_problem.is_empty(): note.append(L.t("This market could not be saved on this computer. You can keep playing, but closing the game loses it."))
	shell.show_page("market_year",L.t("Market"),"\n".join(note))
	shell.page_scroll["market_year"]=0 # a new quarter starts at its result
	if running: shell.page_focus["market_year"]=[-1,1] # Stop, or play on
	var said: Label=Figures.label(shell,L.dynamic(notice),shell.page_bar)
	said.name="Said"
	said.visible=not notice.is_empty()
	if not again.is_empty() and now>int(again.from): replay_card(shell,market,again)
	elif now>0 and not running: result_card(shell,market)
	shell.menu_box.add_child(faces(shell,market))
	var halves=HBoxContainer.new()
	halves.name="Halves"
	halves.add_theme_constant_override("separation",14)
	if now>0 or market.report.has("firms"): halves.add_child(charts(shell,market))
	shell.menu_box.add_child(halves)
	var group=ButtonGroup.new()
	if not over:
		halves.add_child(event_card(shell,market,group,busy))
		rule_card(shell,market)
		cheap_card(shell,market)
	if not again.is_empty():
		shell.add_action(L.t("End the replay"),func():
			shell.set_meta("market",again.market)
			shell.set_meta("market_store",again.store)
			shell.remove_meta("market_replay")
			open(shell),busy,shell.page_bar)
	if over: return
	if busy:
		var stop: Button=shell.add_action(L.t("Stop the round after this shift"),func(): shell.set_meta("market_stop",true),false,shell.page_bar)
		stop.pressed.connect(func(): stop.disabled=true)
	elif running:
		shell.add_action(L.f("Play the rest of the quarter (%d shifts)",int(market.season.left)),func(): play(shell,market),false,shell.page_bar).theme_type_variation="AccentButton"
	else:
		shell.add_action(L.t("Play the quarter"),func():
			var chosen=group.get_pressed_button()
			# The market as it is now, so that this quarter can be played again (#1748).
			# A new market has no folder yet, and a quarter that could not be written is not offered later.
			var kept: Array=[now] if again.is_empty() and chosen!=null and DirAccess.make_dir_recursive_absolute(store.folder)==OK and store.save_market("quarter-%d.save" % (now%Season.QUARTERS)) else []
			var refusal: String="Choose one of the three answers first." if chosen==null else Season.begin(market,int(chosen.get_meta("answer")),Season.seat(market),ready_pick(shell),simple_pick(shell))
			if refusal.is_empty():
				if again.is_empty(): market.season.kept=market.season.get("kept",[]).filter(func(one): return int(one)>=now-now%Season.QUARTERS)+kept
				else: repeat(market,again.market)
				play(shell,market)
				return
			said.text=L.dynamic(refusal)
			said.show()
			shell.update_menu_layout(),false,shell.page_bar).theme_type_variation="AccentButton"
	if again.is_empty():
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

## What the player's own firm did in this quarter the first time, beside its decisions shift by shift: in a replay it
## signs the same contract, gets ready for the new rule at the same time and makes the same simple line.
static func repeat(market, first) -> void:
	var now: int=Season.quarter(market)
	if Season.seat(market)==0: return
	for entry in first.season.history: if int(entry.quarter)==now and entry.answer=="sign": Season.sign_contract(market,0)
	var log_then: Array=first.season.get("cheap",{}).get("log",[])
	if market.season.has("cheap") and now<log_then.size() and log_then[now]=="served": Season.serve(market)
	Season.terms(market)
	Replay.prepare(market,first,Season.seat(market),Season.rule(market),now+1)

## In a replay the firm you run now and your old one are named for what they are. A sentence takes the plain name.
static func names(market, sentence: bool=false) -> Array:
	var all: Array=Figures.NAMES.map(func(firm): return L.t(firm))
	var seat: int=Season.seat(market)
	if seat>0:
		if not sentence: all[seat]=L.f("You, as %s",all[seat])
		all[0]=L.t("Your old firm")
	return all

## After the fourth quarter: the firm that earned least in the year, from the start of its worst quarter.
static func offer_replay(shell, market, lines: VBoxContainer) -> void:
	var history: Array=market.season.history
	var open_quarters: Array=range(history.size()).filter(func(at): return int(history[at].quarter) in market.season.get("kept",[]) and FileAccess.file_exists(Figures.folder.path_join("quarter-%d.save" % (int(history[at].quarter)%Season.QUARTERS))))
	var worst: Dictionary=Replay.worst(history,open_quarters)
	if worst.is_empty(): return
	var number: int=int(history[worst.entry].quarter)
	var take=Button.new()
	take.text=L.f("Play your own worst quarter again: quarter %d",number%Season.QUARTERS+1) if worst.firm==0 else L.f("Take over %s, which earned least, in its worst quarter: quarter %d",[L.t(Figures.NAMES[worst.firm]),number%Season.QUARTERS+1])
	take.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	take.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lines.add_child(take)
	take.pressed.connect(func():
		var store=Session.new()
		store.folder=Figures.folder.path_join("replay")
		if not store.load_market(Session.read(Figures.folder.path_join("quarter-%d.save" % (number%Season.QUARTERS)))):
			open(shell,"This quarter could not be opened again.")
			return
		store.market.season.seat=worst.firm
		store.market.firms[worst.firm].policy=""
		shell.set_meta("market_replay",{"market":market,"store":shell.get_meta("market_store"),"from":number,"entry":worst.entry,"end":number-number%Season.QUARTERS+Season.QUARTERS})
		shell.set_meta("market",store.market)
		shell.set_meta("market_store",store)
		open(shell))

## Both histories of the firm, quarter by quarter.
static func replay_card(shell, market, again: Dictionary) -> void:
	var parts: Array=card("Result")
	say(parts[1],L.t("The same quarters, played twice"),true)
	for row in Replay.compare(again.market.season.history,market.season.history,Season.seat(market),int(again.entry)):
		if row.second==null: continue
		say(parts[1],L.f("Quarter %d",int(again.market.season.history[row.round-1].quarter)%Season.QUARTERS+1),true)
		say(parts[1],L.f("The first time: %s earned, %d orders won, %d delivered, %s on time.",figures(row.first)))
		say(parts[1],L.f("With you: %s earned, %d orders won, %d delivered, %s on time.",figures(row.second)))
	say(parts[1],L.t("Both met the same events. What differs comes from your decisions, and from what the rivals made of them."))
	shell.menu_box.add_child(parts[0])

static func figures(row: Dictionary) -> Array: return [Figures.money(row.profit),row.orders,row.sales,Figures.percent(row.on_time)]

static func play(shell, market) -> void:
	var season: Dictionary=market.season
	var choices: Dictionary=season.choices.duplicate(true)
	if int(season.left)<Round.QUARTER_SHIFTS: # stopped halfway: what was changed meanwhile stands
		choices.price=int(market.firms[Season.seat(market)].price)
		choices.markets=market.firms[Season.seat(market)].markets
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
		frame.add_theme_stylebox_override("panel",UiTheme.panel_style(UiTheme.BUTTER_TINT if i==Season.seat(market) else Color.WHITE,12,PageChart.INKS[i],2,0))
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
		say(lines,names(market)[i],true)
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
	var names: Array=names(market)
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
		for row in table: say(lines,ready_text(row,names(market,true)))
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
		var refusal: String=Rule.problem(market.firms[Season.seat(market)],Season.rule(market),offer[0],Season.quarter(market)+1)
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

## #1673: the small workshop that no good customer buys from, and the one thing that holds it back. In a replay of another
## firm your old firm does what it did, so there is nothing to choose.
static func cheap_card(shell, market) -> void:
	var seen: Dictionary=Season.cheap(market)
	if seen.is_empty(): return
	var parts: Array=card("Cheap")
	var lines: VBoxContainer=parts[1]
	shell.menu_box.add_child(parts[0])
	say(lines,L.t("A small workshop on the edge of town"),true)
	say(lines,L.f("It sells simple parts for %s to buyers that none of the four firms wants. Of 100 parts, %d are good.",[Figures.money(Rivals.CHEAP_PRICE),int(Rivals.cheap_quality(seen.log))]))
	var takes: int=Rivals.cheap_share(seen.log)
	say(lines,L.t("Your best customers would never buy there.") if takes==0 else L.f("Trade accounts buy there now. This year it takes %d of every 100 of their orders before the four firms share the rest.",[takes]))
	if Season.running(market):
		if seen.serving: say(lines,L.t("You make a simple line for its buyers this quarter."),true)
		return
	if Season.seat(market)!=0: return
	say(lines,L.t("A simple line for its buyers costs you more than they pay. But the workshop learns from every order that you leave to it."))
	var cost: int=Rivals.cheap_line(seen.log)
	var offer: String=L.f("Make a simple line for its buyers: %s for this quarter",[Figures.money(cost)])
	var button=Button.new()
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.disabled=market.firms[0].model.s.cash<cost
	lines.add_child(button)
	if button.disabled: say(lines,L.t("Not enough cash for this."))
	var choose=func(wanted: bool) -> void:
		parts[0].set_meta("simple",wanted)
		button.text=L.f("Chosen for this quarter: %s",[offer]) if wanted else offer
	choose.call(not button.disabled and not seen.log.is_empty() and seen.log.back()=="served") # a line goes on until you stop it
	button.pressed.connect(func():
		choose.call(not parts[0].get_meta("simple"))
		shell.update_menu_layout())

static func simple_pick(shell) -> bool:
	var found=shell.menu_box.get_node_or_null("Cheap")
	return found!=null and found.get_meta("simple",false)

## After a year: how the workshop grew, and the year in which the player could still have kept it out.
static func cheap_review(lines: VBoxContainer, past: Array) -> void:
	var years: int=past.size()/Season.QUARTERS
	if years==0: return
	var takes: int=Rivals.cheap_share(past)
	var without: int=Rivals.cheap_share(past.map(func(quarter): return "left" if quarter=="served" else quarter))
	say(lines,L.t("Looking back at the small workshop"),true)
	say(lines,L.f("Good parts of 100, at the start and after each year: %s.",[", ".join(range(years+1).map(func(year): return str(int(Rivals.cheap_quality(past.slice(0,year*Season.QUARTERS))))))]))
	if takes>0:
		say(lines,L.f("It is good enough for trade accounts now and takes %d of every 100 of their orders in the coming year.",[takes]))
		var chance: Dictionary=Rivals.cheap_chance(past)
		if chance.share==0: say(lines,L.f("Year %d was the last year in which you could have kept it out. A simple line for its buyers from then on, for %s a quarter, would have held it at %d good parts of 100: too few for trade accounts.",[chance.year,Figures.money(Rivals.CHEAP_LINE),int(chance.good)]))
		elif chance.share<takes: say(lines,L.f("No year was early enough to keep it out until now. A simple line from year %d on would have left it %d of every 100 trade orders.",[chance.year,chance.share]))
	elif Rivals.cheap_share(past+["served","served","served","served"])>0: say(lines,L.t("It is almost good enough for trade accounts. A simple line for its buyers can only slow it down now."))
	else: say(lines,L.f("It is not good enough for trade accounts yet. Year %d is still in time for an answer: a simple line for its buyers.",[years+1]))
	if without>takes: say(lines,L.f("Your simple line held it back. Without it, it would take %d of every 100 trade orders.",[without]))
	var best: int=past.count("best")
	if best>0: say(lines,L.f("In %d of %d quarters you left trade accounts out or asked more than %s. The workshop learned fastest then: buyers with little money had nowhere else to go.",[best,past.size(),Figures.money(Market.LIST_PRICE)]))

static func ready_text(row: Dictionary, firms: Array) -> String:
	var name: String=firms[row.firm-1]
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
		var model=market.firms[Season.seat(market)].model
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
		"stock": return [L.f("Keep a reserve of %d lots, about %s of steel",[choices.reserve,Figures.money(int(choices.reserve)*market.firms[Season.seat(market)].model.material_quote(0,0))]),L.t("A reserve keeps the machines fed while trucks are late. It ties up cash.")]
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
		var place: int=range(table.size()).filter(func(i): return table[i].firm==Season.seat(market))[0]
		say(lines,L.f("Year %d is over. You are number %d of %d.",[done/Season.QUARTERS,place+1,table.size()]),true)
		say(lines,L.f("Cash added this year: %s.",", ".join(table.map(func(row): return "%s %s" % [L.t(Figures.NAMES[row.firm]),Figures.money(row.gain)]))))
		cheap_review(lines,market.season.get("cheap",{}).get("log",[]))
	if history.is_empty(): return
	var mine: Dictionary=history.back().firms[Season.seat(market)]
	if done%Season.QUARTERS==0 and not shell.has_meta("market_replay"): offer_replay(shell,market,lines)
	say(lines,L.f("Last quarter you won %d orders, delivered %d and earned %s.",[mine.orders,mine.sales,Figures.money(mine.profit)]))
	var words: Array=lesson_text(Season.lesson(market),names(market,true))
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

static func lesson_text(lesson: Dictionary, firms: Array) -> Array:
	var best: String=firms[lesson.best]
	match lesson.about:
		"margin": return [L.f("%s delivered fewer orders than %s and earned the most. Why?",[best,firms[lesson.other]]),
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
