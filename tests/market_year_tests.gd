extends "res://tests/test_case.gd"

## G-170, G-175, ACC-5845, ACC-5846: a market year is four quarters, each with one event and three answers.
const Season=preload("res://game/sim/market_season.gd")
const Market=preload("res://game/sim/market.gd")
const Round=preload("res://game/sim/market_round.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Session=preload("res://game/sim/market_session.gd")
const Figures=preload("res://game/ui/market_panel.gd")
const Year=preload("res://game/ui/market_year.gd")
const PageChart=preload("res://game/ui/page_chart.gd")
const L=preload("res://game/ui/localization.gd")

var shell

func at(event: String, done: int=0):
	var market=Figures.opening()
	market.season={"done":done}
	while Season.event(market)!=event: market.season.done+=1
	return market

func shift(market) -> void:
	check(Round.shift(market,0,market.season.choices,Season.fresh(market)).is_empty(),"a shift of the quarter runs")
	Season.count(market)

func events() -> void:
	for seed_value in [0,7,41]:
		var market=Figures.opening(seed_value)
		var seen: Array=[]
		for quarter in 10:
			market.season={"done":quarter}
			seen.append(Season.event(market))
		check(range(7).all(func(from): return range(4).all(func(i): return seen.slice(from,from+4).count(seen[from+i])==1)),"No event comes twice within four quarters (%d): %s" % [seed_value,seen])
		check(Season.answers(market).size()==3,"Three answers.")
	var orders: Dictionary={}
	for seed_value in 12: orders[Season.event(Figures.opening(seed_value))]=true
	check(orders.size()>1,"The class number changes the order of the events.")
	var plain=Figures.opening()
	plain.advance(Market.Model.SHIFT_LENGTH)
	check(plain.season.is_empty() and plain.outside.is_empty() and plain.report.demand==24,"A market played without quarters has no events.")

## What each event does, against the same shift without it, and what each answer changes.
func answers() -> void:
	var plain=Figures.opening()
	plain.advance(Market.Model.SHIFT_LENGTH)
	for case in [["rush",29],["slack",18],["cutter",24]]:
		var market=at(case[0])
		check(Season.begin(market,0).is_empty(),case[0]+" begins")
		shift(market)
		check(market.report.demand==case[1],"%s: the market asks for %d." % [case[0],market.report.demand])
		if case[0]=="rush": check(market.report.markets[1].demand>market.report.markets[0].demand and market.report.firms[0].market_orders[0]==0 and market.report.firms[0].market_orders[1]>0,"Most orders are urgent, and this answer serves only those.")
		if case[0]=="cutter": check(plain.report.firms[1].price-market.report.firms[1].price==100 and plain.report.firms[3].price==market.report.firms[3].price and market.firms[0].price==Market.LIST_PRICE-Season.PRICE_STEP,"Only Price cutter sells cheaper; you lowered yours.")
	var steel=at("steel")
	var before: int=steel.firms[0].model.material_quote(0,0)
	check(Season.begin(steel,1).is_empty() and steel.firms.all(func(firm): return firm.model.material_quote(0,0)*100==before*Season.STEEL_PERCENT),"Every firm pays more for steel.")
	check(steel.firms.all(func(firm): return firm.model.validate_state()),"The agreed price is a valid save.")
	var signed=at("steel")
	signed.firms[0].model.s.cash=60000.0
	var cash: float=signed.firms[0].model.s.cash
	check(Season.begin(signed,2).is_empty() and signed.firms[0].model.material_quote(0,0)==before and signed.firms[1].model.material_quote(0,0)>before and is_equal_approx(cash-signed.firms[0].model.s.cash,Season.CONTRACT_FEE) and is_equal_approx(signed.season.profit[0]-Season.Standings.profit(signed.firms[0].model),Season.CONTRACT_FEE),"The contract costs its fee and keeps today's price for you alone.")
	var poor=at("steel")
	poor.firms[0].model.s.cash=10.0
	var was: String=var_to_str(poor.season)
	check(not Season.begin(poor,2).is_empty() and var_to_str(poor.season)==was and poor.outside.is_empty(),"A contract you cannot pay is refused and changes nothing.")
	check(Season.begin(poor,1).is_empty(),"Without cash the free answer still works.")
	var strike=at("strike")
	check(Season.begin(strike,1).is_empty(),"strike begins")
	var lots: int=Rivals.lots_needed(strike.firms[0].model)
	shift(strike)
	check(strike.report.events.late==["Standard"] and strike.firms[0].decisions[0].material_orders.size()==lots+Season.RESERVE_LOTS,"Standard is late, and the reserve is ordered.")
	shift(strike)
	check(strike.firms[0].decisions[1].material_orders.size()<=Rivals.MAX_LOTS,"The next shift only fills it up again.")
	var machine=at("slack")
	check(Season.begin(machine,2).is_empty(),"slack begins")
	shift(machine)
	check(machine.firms[0].model.s.stations.any(func(station): return machine.firms[0].model.station_level(station)==2),"The upgrade is bought.")
	var fitted=at("cutter")
	for station in fitted.firms[0].model.s.stations: station.fixture=true
	check(Season.answers(fitted)[1].has("off") and not Season.begin(fitted,1).is_empty(),"An answer that needs a free Assembly says why it cannot be taken.")

## The end of a quarter: a result, the shops' usual markets back, the rise gone with the year. Played on short books: only the last shift is real.
func ends() -> void:
	var market=at("rush")
	market.season.done=3
	check(Season.event(market)=="rush" and Season.begin(market,0).is_empty(),"the fourth quarter begins")
	market.season.steel_until=4
	Season.terms(market)
	market.season.left=2
	shift(market)
	check(Season.running(market) and not Season.begin(market,0).is_empty(),"A quarter that runs cannot start again.")
	shift(market)
	var done: Dictionary=market.season.history.back()
	check(not Season.running(market) and Season.quarter(market)==4 and market.outside.is_empty() and done.event=="rush" and done.answer=="urgent" and done.firms[0].orders==market.season.history[0].firms[0].orders,"The quarter closes with its result.")
	check(market.firms[0].markets==[0,1],"Serving only urgent buyers ends with the quarter.")
	check(market.firms.all(func(firm): return not firm.model.s.supply.has("agreements")),"The steel price goes back when the year ends.")
	var table: Array=Season.year_table(market)
	check(table.size()==4 and table[0].gain>=table[3].gain,"The year ranks the firms by the cash they added.")
	check(Season.begin(market,0).is_empty() and market.season.history.is_empty(),"The next year starts a clean chart.")

## The question fits the figures it is asked about.
func lessons() -> void:
	var market=Figures.opening()
	var firm=func(orders: int, sales: int, profit: float, on_time, revenue: float, cost: float): return {"orders":orders,"sales":sales,"profit":profit,"on_time":on_time,"revenue":revenue,"cost":cost,"price":900,"cash":0}
	check(Season.lesson(market).is_empty(),"No question before the first quarter.")
	market.season={"done":1,"history":[{"firms":[firm.call(50,50,500.0,0.9,45000.0,30000.0),firm.call(90,80,300.0,0.5,64000.0,56000.0),firm.call(40,30,900.0,0.9,33000.0,20000.0),firm.call(50,50,400.0,0.8,45000.0,31000.0)]}]}
	var asked: Dictionary=Season.lesson(market)
	check(asked.about=="margin" and asked.best==2 and asked.other==1 and asked.best_each>asked.other_each,"The firm that sold less and earned most is pointed out: "+str(asked))
	market.season.history[0].firms=[firm.call(30,30,500.0,0.4,27000.0,20000.0),firm.call(90,80,900.0,0.9,72000.0,50000.0),firm.call(40,30,300.0,0.8,33000.0,20000.0),firm.call(50,50,400.0,null,45000.0,31000.0)]
	asked=Season.lesson(market)
	check(asked.about=="late" and asked.best==1,"Late orders are pointed out: "+str(asked))
	market.season.history[0].firms[0]=firm.call(95,90,950.0,0.9,80000.0,50000.0)
	check(Season.lesson(market).about=="orders" and Season.lesson(market).best==0,"Else the firm that won the most.")

## #1745: the year's new rule. Quarters are cut to their last shift; the figures of a whole one are in docs/CLASSROOM.md.
func rules() -> void:
	var market=Figures.opening()
	check(Season.rule_view(market).is_empty() and market.season.rule.starts==4,"The first quarter is calm.")
	for firm in market.firms: set_cash(firm.model,80000.0)
	market.season.rule_from=market.firms.map(func(firm): return Season.Standings.profit(firm.model))
	var quick=func(pick: int, ready: String="") -> void:
		check(Season.begin(market,pick,0,ready).is_empty(),"quarter %d begins" % (Season.quarter(market)+1))
		market.season.left=1
		shift(market)
	quick.call(0)
	check(Season.rule_view(market).phase=="sign","The second quarter has the signs.")
	check(not Season.begin(market,1,0,"paper").is_empty() and not Season.running(market),"Papers cannot be bought for a rumour.")
	quick.call(1)
	check(market.firms[2].rule.when=="sign" and not market.firms[3].has("rule"),"Quality leader reads the signs.")
	check(Season.rule_view(market).phase=="notice","The third has the notice.")
	quick.call(0,"equip")
	check(market.firms[0].rule.spent==Rule.EQUIP.notice and market.season.history.back().firms[0].profit<-5000.0 and market.firms[3].rule.when=="notice","You and Steady follower prepare after the notice.")
	check(market.season.history.back().rule.is_empty(),"Nothing to compare before the rule holds.")
	check(Season.begin(market,0).is_empty() and market.outside.rule==market.season.rule.id,"In the fourth it holds.")
	market.season.left=1
	shift(market)
	var table: Array=market.season.history.back().rule
	check(table.map(func(row): return row.when)==["notice","","sign","notice"] and table[1].charged==Rule.PENALTY*table[1].orders and table[0].charged==0,"Who was ready and what it cost: "+str(table))
	check(Season.rule_view(market).is_empty() and market.season.rule.starts==8 and not market.firms[0].has("rule"),"The next year has a rule of its own.")
	# Cash for one of the two only: nothing is begun and nothing is spent.
	market=Figures.opening()
	market.season={"done":5,"rule":{"id":0,"starts":8,"dropped":false},"rule_from":[0.0,0.0,0.0,0.0]}
	set_cash(market.firms[0].model,Rule.EQUIP.sign+100.0)
	var was: String=var_to_str([market.season,market.firms[0].model.s.cash])
	var costly: Array=range(3).filter(func(i): return int(Season.answers(market)[i].fee)>0 or Season.buys(Season.answers(market)[i]))
	check(not costly.is_empty(),"This quarter has an answer that costs money.")
	for pick in costly: check(not Season.begin(market,pick,0,"equip").is_empty() and var_to_str([market.season,market.firms[0].model.s.cash])==was,"Too little cash for both changes nothing.")
	# A year that began before the game had rules has none until the next one.
	market=at("rush")
	market.season={"done":2,"history":[],"year_cash":[0.0,0.0,0.0,0.0]}
	check(Season.rule_view(market).is_empty() and Season.begin(market,2).is_empty() and not market.season.has("rule"),"An old save plays its year to the end without a rule.")
	# Some signs come to nothing.
	var dropped: Array=range(40).filter(func(year): return Rule.yearly(3,year,4).dropped)
	check(dropped.size() in range(5,20) and not 0 in dropped and Rule.phase({"id":0,"starts":4,"dropped":true},2)=="sign" and Rule.phase({"id":0,"starts":4,"dropped":true},3)=="dropped","Not every sign becomes a rule: %d of 40." % dropped.size())

## #1673: the small workshop that good management misses.
func cheap() -> void:
	var years=func(word: String, count: int) -> Array:
		var past: Array=[]
		for quarter in count*4: past.append(word)
		return past
	for word in Rivals.CHEAP_LEARNS:
		var grown: Array=range(9).map(func(year): return Rivals.cheap_quality(years.call(word,year)))
		check(grown[0]==Rivals.CHEAP_START and range(8).all(func(year): return grown[year+1]>grown[year]) and grown[8]<100.0,"It improves in every year (%s): %s" % [word,grown])
	check(Rivals.cheap_quality(["left","left","left"])==Rivals.CHEAP_START,"What it learns in a year shows in the next.")
	check([0,1,2,3].map(func(year): return Rivals.cheap_share(years.call("left",year)))==[0,0,15,34],"A slow start: trade accounts buy there from the third year on.")
	check(Rivals.cheap_share(years.call("best",1))==6,"Listening only to the best customers brings it a year forward.")
	check(Rivals.cheap_share(years.call("served",5))==0 and Rivals.cheap_share(years.call("left",1)+years.call("served",4))==0,"A simple line from the first or the second year keeps it out.")
	var chance: Dictionary=Rivals.cheap_chance(years.call("left",3))
	check(chance.year==2 and chance.share==0 and int(chance.good)==60,"After three years of waiting the second was the last chance: "+str(chance))
	check(Rivals.cheap_chance(years.call("best",1)).year==1 and Rivals.cheap_chance([]).is_empty(),"After a first year for the best customers only, that year was.")
	# The orders it takes are gone for the four firms, and nobody counts them as unmet.
	var took: Array=[]
	for past in [null,years.call("left",2)]:
		var market=Figures.opening()
		market.season={"done":8}
		if past!=null: market.season.cheap={"log":past,"serving":false}
		check(Season.begin(market,2).is_empty(),"the third year begins")
		shift(market)
		took.append([market.report.demand,market.report.unmet,market.report.firms.reduce(func(sum,row): return sum+row.orders,0),market.report.get("cheap",-1)])
	check(took[0]==[29,0,29,-1] and took[1]==[29,0,27,2],"It takes 15 of 100 trade orders: "+str(took))
	# One quarter of each way to treat its buyers.
	for case in [[0,true,"served"],[2,false,"best"],[0,false,"left"]]:
		var market=Figures.opening()
		set_cash(market.firms[0].model,80000.0)
		check(Season.begin(market,case[0],0,"",case[1]).is_empty() and not market.outside.has("cheap"),"the first quarter begins")
		market.firms[0].model.Ledger.post_accruals(market.firms[0].model) # the books take small costs later, and profit reads the books
		check(is_equal_approx(market.season.profit[0]-Season.Standings.profit(market.firms[0].model),Rivals.CHEAP_LINE if case[1] else 0),"The simple line costs its price, once.")
		market.season.left=1
		shift(market)
		check(market.season.cheap=={"log":[case[2]],"serving":false},"The quarter is remembered: "+str(market.season.cheap))
	var poor=Figures.opening()
	set_cash(poor.firms[0].model,Rivals.CHEAP_LINE-1.0)
	Season.cheap(poor)
	var was: String=var_to_str([poor.season,poor.firms[0].model.s.cash])
	check(not Season.begin(poor,0,0,"",true).is_empty() and var_to_str([poor.season,poor.firms[0].model.s.cash])==was,"A line you cannot pay is refused and changes nothing.")
	var old=Figures.opening()
	old.season={"done":2,"history":[],"year_cash":[0.0,0.0,0.0,0.0]}
	check(Season.cheap(old).is_empty() and Season.begin(old,0,0,"",true).is_empty() and not old.season.has("cheap"),"A market from before the workshop goes on without it.")

## #1748: the weakest firm's worst quarter again. Quarters are cut to two shifts so that the test is short.
func replay() -> void:
	for meta in ["market","market_store"]: shell.remove_meta(meta)
	Figures.folder="user://market_replay_tests_%d" % Time.get_ticks_usec()
	Year.open(shell,"",true)
	await settle()
	var market=shell.get_meta("market")
	for quarter in 4:
		# A machine that is still running cannot be upgraded, so take the first answer that the firm can give now.
		options().filter(func(option): return not option.disabled)[0].button_pressed=true
		await quick(market)
	check(Season.quarter(market)==4 and market.season.kept==[0,1,2,3] and range(4).all(func(at): return FileAccess.file_exists(Figures.folder.path_join("quarter-%d.save" % at))),"The market is kept at the start of every quarter.")
	# Price cutter did worst, and worst of all in the last quarter: written here so that the test does not hang on luck.
	for at in 4: market.season.history[at].firms[1].profit=-100000.0-at
	Year.open(shell)
	await settle()
	var before: String=var_to_str([market.season,market.step])
	var disk: PackedByteArray=FileAccess.get_file_as_bytes(Figures.folder.path_join("market.save"))
	button("Take over Price cutter").pressed.emit()
	await settle()
	var again=shell.get_meta("market")
	check(again!=market and Season.seat(again)==1 and Season.quarter(again)==3 and again.firms[1].policy.is_empty() and says("you run Price cutter from quarter 4"),"You take the firm over at the start of its worst quarter.")
	var cards: Array=shell.menu_box.find_children("*","Label",true,false).map(func(line): return line.text)
	check("You, as Price cutter" in cards and "Your old firm" in cards and not "Your firm" in cards,"The cards name the firm you run now: "+str(cards.slice(0,16)))
	check(button("All figures")==null and button("Market settings")==null and options().size()==3,"The same event with three answers, and nothing else.")
	var shown: Array=options().map(func(option): return [option.text,option.disabled])
	var meant=func(firm: int) -> Array: return Season.answers(again,firm).map(func(answer): return [Year.answer_text(again,answer)[0],not Season.problem(again,answer,firm).is_empty()])
	check(shown==meant.call(1) and shown!=meant.call(0),"The answers are those of the firm you took over, not of your own: "+str(shown))
	options().filter(func(option): return not option.disabled)[0].button_pressed=true
	await quick(again)
	check(again.firms[0].decisions[again.step-1]==market.firms[0].decisions[again.step-1],"Your old firm does what you did then.")
	var told: Array=shell.menu_box.get_node("Result").find_children("*","Label",true,false).map(func(line): return line.text)
	check(told.any(func(line): return line.begins_with("The first time: -$100,003")) and told.any(func(line): return line.begins_with("With you: ")),"Both histories are compared: "+str(told))
	check(button("Play the quarter")==null and options().is_empty(),"The replay ends with the year.")
	L.select_locale("es")
	Year.open(shell)
	await settle()
	check(shell.menu_box.size.x<=shell.menu_scroll.size.x and button("Terminar la repetición")!=null,"It fits in Spanish too.")
	L.select_locale("en")
	Year.open(shell)
	await settle()
	button("End the replay").grab_focus()
	await press(KEY_ENTER)
	check(shell.get_meta("market")==market and var_to_str([market.season,market.step])==before and FileAccess.get_file_as_bytes(Figures.folder.path_join("market.save"))==disk,"Your own market is as you left it, in memory and on disk.")

## A quarter of two shifts: the first, a stop, and the last.
func quick(market) -> void:
	button("Play the quarter").pressed.emit()
	shell.set_meta("market_stop",true)
	while shell.has_meta("market_busy"): await process_frame
	await settle()
	market.season.left=1
	button("Play the rest").pressed.emit()
	while shell.has_meta("market_busy"): await process_frame
	await settle()

func says(text: String) -> bool: return shell.message.text.contains(text)

func settle() -> void:
	for frame in 3: await process_frame

func button(text: String) -> Button:
	for child in shell.menu_box.find_children("*","Button",true,false)+shell.page_bar.get_children():
		if child is Button and child.text.begins_with(text) and not child.is_queued_for_deletion(): return child
	return null

func options() -> Array: return shell.menu_box.find_children("*","CheckBox",true,false)

func press(key: Key) -> void:
	for down in [true,false]:
		var event=InputEventKey.new()
		event.keycode=key
		event.physical_keycode=key
		event.pressed=down
		root.push_input(event)
	await settle()

func screen() -> void:
	Figures.folder="user://market_year_tests_%d" % Time.get_ticks_usec()
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	shell=game.shell
	Year.open(shell)
	await settle()
	var market=shell.get_meta("market")
	check(shell.screen=="market_year" and shell.menu_box.get_node("Faces").get_child_count()==4 and options().size()==3,"Four faces, one event and three answers.")
	check(shell.menu_box.find_children("*","LineEdit",true,false).is_empty() and shell.menu_box.find_children("*","OptionButton",true,false).is_empty(),"No form and no class number among the choices (G-170).")
	button("Play the quarter").pressed.emit()
	await settle()
	check(market.step==0 and shell.page_bar.get_node("Said").text.contains("Choose one of the three"),"It asks for an answer first.")
	# Keyboard only: the page opens on the first answer.
	check(root.gui_get_focus_owner()==options()[0],"The page opens on the first answer.")
	await press(KEY_TAB)
	check(root.gui_get_focus_owner()==options()[1],"Tab goes to the next answer.")
	options()[0].grab_focus()
	await press(KEY_SPACE)
	check(options()[0].button_pressed,"Space takes it.")
	button("Play the quarter").grab_focus()
	await press(KEY_ENTER)
	for frame in 2: await process_frame
	check(shell.has_meta("market_busy") and Season.running(market) and options().is_empty(),"The quarter runs with one answer.")
	button("Stop the round").pressed.emit()
	while shell.has_meta("market_busy"): await process_frame
	await settle()
	var left: int=int(market.season.left)
	check(left==Round.QUARTER_SHIFTS-market.step and button("Play the rest of the quarter (%d" % left)!=null,"A stopped quarter waits with %d shifts left." % left)
	# A new start of the game keeps the quarter.
	var saved=Session.open_local(Figures.folder).market
	check(saved.season.left==left and saved.season.choices==market.season.choices and saved.outside==market.outside and saved.season.cheap==market.season.cheap,"The quarter is in the save.")
	for meta in ["market","market_store"]: shell.remove_meta(meta)
	Year.open(shell)
	await settle()
	button("Resume the saved market").pressed.emit()
	await settle()
	market=shell.get_meta("market")
	check(shell.screen=="market_year" and market.step==Round.QUARTER_SHIFTS-left,"Resuming comes back to the year.")
	market.season.left=1
	button("Play the rest").pressed.emit()
	while shell.has_meta("market_busy"): await process_frame
	await settle()
	check(Season.quarter(market)==1 and shell.menu_box.has_node("Result") and options().size()==3,"The quarter ends with its result and the next event.")
	var charts: Array=shell.menu_box.find_children("*","",true,false).filter(func(node): return node is PageChart)
	check(charts.map(func(chart): return chart.kind)==["parts","cash"] and charts[1].data.rows.size()==2,"A share bar and a cash line.")
	var answer: Label=shell.menu_box.find_child("Answer",true,false)
	check(not answer.visible,"The question comes before its answer.")
	button("Show the answer").pressed.emit()
	await settle()
	check(answer.visible and options().has(root.gui_get_focus_owner()),"The answer shows and the keyboard goes on to the event.")
	# The rule card (#1745) in the second quarter: news, and one way to get ready that a press chooses and takes back.
	set_cash(market.firms[0].model,50000.0)
	Year.open(shell)
	await settle()
	var ready_button: Button=button(L.t(Season.rule_view(market).equip))
	ready_button.grab_focus()
	await press(KEY_ENTER)
	check(ready_button.text.begins_with("Chosen for this quarter") and Year.ready_pick(shell)=="equip","The keyboard chooses to get ready.")
	await press(KEY_ENTER)
	check(Year.ready_pick(shell).is_empty(),"Pressed again it is taken back.")
	# The small workshop (#1673): one press chooses the simple line, another takes it back.
	var simple: Button=button("Make a simple line")
	simple.grab_focus()
	await press(KEY_ENTER)
	check(simple.text.begins_with("Chosen for this quarter") and Year.simple_pick(shell),"The keyboard chooses the simple line.")
	await press(KEY_ENTER)
	check(not Year.simple_pick(shell),"Pressed again it is taken back.")
	button("Market settings").pressed.emit()
	await settle()
	check(shell.screen=="market_settings" and not shell.menu_box.find_children("*","LineEdit",true,false).is_empty(),"The class number has its own page (G-170).")
	shell.close_menu()
	await settle()
	check(shell.screen=="market_year","Back returns to the year.")
	button("All figures").pressed.emit()
	await settle()
	check(shell.screen=="market" and shell.menu_box.has_node("MarketTable"),"The table is one press away.")
	shell.close_menu()
	await settle()
	for locale in ["en","es"]:
		L.select_locale(locale)
		for size in [14,24]: # 24: what a 960x600 window shows at the normal size
			shell.settings.set_value("accessibility","menu_text_size",size)
			for event in Season.EVENTS:
				while Season.event(market)!=event: market.season.done+=1
				Year.open(shell)
				await settle()
				check(shell.menu_box.size.x<=shell.menu_scroll.size.x and root.get_visible_rect().encloses(shell.shell_panel.get_global_rect()),"%s fits in %s at %d: %s in %s." % [event,locale,size,shell.menu_box.size,shell.menu_scroll.size])
	# Every state of the rule card, with the comparison, in both languages.
	market.season.done=7
	market.season.history=[{"quarter":6,"event":"rush","answer":"keep","firms":market.season.history.back().firms,"rule":[{"firm":1,"way":"equip","when":"notice","spent":14000,"charged":0,"orders":180,"profit":412345.0},{"firm":2,"way":"","when":"","spent":0,"charged":21600,"orders":180,"profit":212345.0},{"firm":3,"way":"paper","when":"force","spent":0,"charged":8100,"orders":180,"profit":-2345.0},{"firm":4,"way":"left","when":"","spent":0,"charged":0,"orders":0,"profit":312345.0}]}]
	for locale in ["en","es"]:
		L.select_locale(locale)
		for id in 3:
			for starts in [10,9,8]:
				market.season.rule={"id":id,"starts":starts,"dropped":id==2}
				Year.open(shell)
				await settle()
				var card: Control=shell.menu_box.get_node("Rule")
				check(shell.menu_box.size.x<=shell.menu_scroll.size.x,"The rule card fits (%s, %d, %d)." % [locale,id,starts])
				if locale=="es": check(not card.find_children("*","Label",true,false).any(func(line): return line.text.contains(" the ")),"No English on the Spanish card.")
	# The small workshop after three years, whatever you did about it, in both languages.
	market.season.done=12
	for locale in ["en","es"]:
		L.select_locale(locale)
		for habit in [["left","left","left"],["best","left","left"],["served","served","served"],["left","left","served"],["left","served","served","served","served"]]:
			market.season.cheap.log=[]
			for word in habit: for quarter in 4: market.season.cheap.log.append(word)
			Year.open(shell)
			await settle()
			var told: Array=(shell.menu_box.get_node("Result").find_children("*","Label",true,false)+shell.menu_box.get_node("Cheap").find_children("*","Label",true,false)).map(func(line): return line.text)
			check(shell.menu_box.size.x<=shell.menu_scroll.size.x,"The workshop fits (%s, %s)." % [locale,habit])
			if locale=="es": check(not told.any(func(line): return line.contains(" the ")),"No English about the workshop on the Spanish page.")
			elif habit==["left","left","left"]: check(told.any(func(line): return line.begins_with("Year 2 was the last year")) and told.any(func(line): return line.contains("35, 57, 72, 81.")),"The page names the year and what was possible then: "+str(told))
			elif habit[0]=="served": check(told.any(func(line): return line.begins_with("Your simple line held it back. Without it, it would take 34")),"It says that the answer worked: "+str(told))
	check(shell.heading.text=="Mercado" and button("Jugar el trimestre")!=null,"The page is in Spanish.")
	L.select_locale("en")
	shell.settings.set_value("accessibility","menu_text_size",16)
	await replay()
	game.queue_free()

func run() -> void:
	events()
	answers()
	ends()
	lessons()
	rules()
	cheap()
	await screen()
	if failures.is_empty(): print("PASS: ACC-5845 ACC-5846 market year %d checks" % checks)
	quit(0 if failures.is_empty() else 1)
