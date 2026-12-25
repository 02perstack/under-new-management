extends "res://tests/test_case.gd"

## Quarter rounds (#130, ACC-1200), shared outside events (#131, ACC-1201), customer markets (#123, ACC-1202)
## the league table (#133, ACC-1203) and the drawn chain (#134, ACC-1204).
const Market=preload("res://game/sim/market.gd")
const Round=preload("res://game/sim/market_round.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const MarketPanel=preload("res://game/ui/market_panel.gd")
const Model=preload("res://game/sim/simulation.gd")
const Chain=preload("res://game/sim/bullwhip.gd")
const SHIFTS=6

func choices(changes: Dictionary={}) -> Dictionary:
	return {"price":900,"quality_spend":0,"capacity_change":[],"markets":[0,1],"supplier":0}.merged(changes,true)

func decision(changes: Dictionary={}) -> Dictionary:
	return {"price":900,"quality_spend":0,"capacity_change":[],"material_orders":[]}.merged(changes,true)

func state(market) -> String:
	return JSON.stringify(market.firms.map(func(firm): return [firm.model.s,firm.price,firm.markets]))

func run() -> void:
	rounds()
	disruptions()
	# Model invariants are checked every minute where the market writes orders itself.
	Model.check_every_minute=true
	markets()
	Model.check_every_minute=false
	league()
	await screen()
	if failures.is_empty(): print("PASS: market rounds %d checks: ACC-1200 ACC-1201 ACC-1202 ACC-1203 ACC-1204 ACC-1279 " % checks)
	quit(0 if failures.is_empty() else 1)

func rounds() -> void:
	check(Round.QUARTER_SHIFTS==65 and Round.YEAR_SHIFTS==260,"A quarter is 65 shifts and a year four quarters.")
	var first=MarketPanel.opening(7)
	var second=MarketPanel.opening(7)
	var a: Dictionary=Round.play(first,0,choices(),SHIFTS)
	var b: Dictionary=Round.play(second,0,choices(),SHIFTS)
	check(not a.has("refusal") and first.step==SHIFTS,"A round runs every shift of it.")
	check(a==b and state(first)==state(second),"The same round with the same decisions gives the same result.")
	check(a.firms[0].orders>0 and a.firms[0].sales>0 and a.seed==7 and a.rules==Market.RULES,"The result reports the round, its seed and rules.")
	var dearer: Dictionary=Round.play(MarketPanel.opening(7),0,choices({"price":1300}),SHIFTS)
	check(dearer.firms[0].orders<a.firms[0].orders,"A different decision gives a different result.")
	var refused=MarketPanel.opening()
	var before: String=state(refused)
	check(Round.play(refused,0,choices({"price":0}),SHIFTS).has("refusal") and refused.step==0 and state(refused)==before,"A refused round runs nothing.")

func disruptions() -> void:
	var schedule: Array=range(200).map(func(step): return Market.events(41,step))
	check(schedule==range(200).map(func(step): return Market.events(41,step)),"A seed gives the same schedule again.")
	check(schedule!=range(200).map(func(step): return Market.events(42,step)),"Another seed gives another schedule.")
	check(schedule.any(func(e): return e.demand_percent<100) and schedule.any(func(e): return e.demand_percent>100) and schedule.any(func(e): return not e.late.is_empty()),
		"The schedule has demand swings both ways and late suppliers.")
	check(schedule.all(func(e): return e.demand_percent>=75 and e.demand_percent<=125),"Demand swings stay within a quarter of normal.")
	check(Market.events(0,3)=={"demand_percent":100,"late":[]},"Seed 0 has no outside events.")
	# Two markets on one seed whose firms decide very differently see the same events at every step.
	var quiet=MarketPanel.opening(41)
	var busy=MarketPanel.opening(41)
	var same: bool=true
	for step in 12:
		busy.submit(0,step,decision({"price":600+step,"material_orders":[{"material":0,"supplier":2},{"material":0,"supplier":1}]}))
		quiet.advance(Model.SHIFT_LENGTH)
		busy.advance(Model.SHIFT_LENGTH)
		same=same and quiet.report.events==busy.report.events and quiet.report.demand==busy.report.demand and quiet.report.events==Market.events(41,step)
	check(same,"Extra firm actions do not change the shared events.")
	# Two firms ordering from the same late supplier are delayed by the same minutes.
	var step: int=0
	while not "Standard" in Market.events(41,step).late: step+=1
	var pair=Market.new()
	for i in 2: pair.add_firm(1)
	for firm in pair.firms: firm.model.buy_material(0,0)
	var arrivals: Array=pair.firms.map(func(firm): return firm.model.s.supply.incoming[0].arrival)
	for firm in pair.firms: Market.delay(firm.model,Market.events(41,step).late)
	check(pair.firms[0].model.s.supply.incoming[0].arrival==arrivals[0]+Market.LATE_MINUTES and pair.firms[1].model.s.supply.incoming[0].arrival==arrivals[1]+Market.LATE_MINUTES,
		"Both firms get the same supplier delay.")

## One shift in which both firms order the stock their open orders need.
func stocked(market, markets_of_first=null) -> void:
	for i in 2:
		var changes: Dictionary={"material_orders":[]}
		for lot in Rivals.lots_needed(market.firms[i].model): changes.material_orders.append({"material":0,"supplier":0})
		if i==0 and markets_of_first!=null: changes.markets=markets_of_first
		market.submit(i,market.step,decision(changes))
	market.advance(Model.SHIFT_LENGTH)

func markets() -> void:
	var market=Market.new()
	var stayer=Market.new()
	for i in 2:
		market.add_firm(1)
		stayer.add_firm(1)
	stocked(market)
	stocked(stayer)
	check(market.report.markets.map(func(m): return m.demand)==[7,5] and market.report.markets.all(func(m): return m.unmet==0),"Demand splits 3 to 2 between the markets.")
	check(market.report.firms[0].market_orders==[4,3] and market.report.firms[1].market_orders==[3,2],"Equal firms share each market, leftovers to the earlier firm.")
	var jobs: Array=market.firms[0].model.s.jobs
	check(jobs[0].price==900 and jobs[-1].price==1080 and jobs[-1].market==1,"An urgent buyer pays 120% of the price.")
	var kept=jobs.filter(func(job): return job.market==1).map(func(job): return job.id)
	var count: int=jobs.size()
	for step in 5:
		stocked(market,[0])
		stocked(stayer)
		check(market.report.firms[0].market_orders[1]==0,"The dropped market sends no more orders.")
	var urgent: Array=market.firms[0].model.s.jobs.filter(func(job): return job.market==1)
	check(urgent.map(func(job): return job.id)==kept and market.firms[0].model.s.jobs.size()>count,"Orders already taken stay.")
	var left: Dictionary=Market.market_results(market.firms[0].model)[1]
	var stayed: Dictionary=Market.market_results(stayer.firms[0].model)[1]
	check(left.orders==3 and stayed.orders>left.orders,"Dropping a market lowers demand.")
	check(stayed.contribution!=left.contribution and left.contribution==left.revenue-left.cost,
		"Dropping a market changes contribution (%s against %s), from actual sales and costs." % [left.contribution,stayed.contribution])
	check(left.sold>0 and left.cost>0,"Delivered orders carry their cost.")
	market.submit(0,market.step,decision({"markets":[]}))
	market.submit(1,market.step,decision({"markets":[1]}))
	market.advance(Model.SHIFT_LENGTH)
	check(market.report.markets[0].unmet==market.report.markets[0].demand and market.report.firms[1].market_orders[0]==0,"A market nobody pursues goes unmet.")
	for bad in [[2],[0,0],"all",[0.5]]:
		check(not market.submit(0,market.step,decision({"markets":bad})).is_empty(),"Markets %s are refused." % str(bad))

func league() -> void:
	var list: Array=[
		{"firm":0,"complete":true,"cash":10.0,"delivery":0.5},{"firm":1,"complete":true,"cash":30.0,"delivery":null},
		{"firm":2,"complete":true,"cash":10.0,"delivery":0.9},{"firm":3,"complete":false,"cash":99.0,"delivery":1.0}]
	var ranked: Array=Standings.rank(list,"cash")
	check(ranked.map(func(r): return [r.firm,r.rank])==[[1,1],[0,2],[2,2],[3,0]],"Equal scores share a rank; an unfinished firm is unranked.")
	check(Standings.rank(list,"delivery").map(func(r): return [r.firm,r.rank])==[[2,1],[0,2],[1,0],[3,0]],"A missing measure is unranked.")
	var market=MarketPanel.opening()
	check(Standings.rank(Standings.rows(market),"profit").all(func(r): return r.rank==0),"Nothing is ranked before a step has run.")
	for step in 3: market.advance(Model.SHIFT_LENGTH)
	for measure in Standings.MEASURES:
		var rows: Array=Standings.rank(Standings.rows(market),measure).filter(func(r): return r.rank>0)
		for i in range(1,rows.size()):
			check(rows[i-1][measure]>=rows[i][measure],"The %s ranking follows the results." % measure)
	var rows: Array=Standings.rows(market)
	for i in 4:
		check(rows[i].cash==market.firms[i].model.s.cash,"Standings read the firm's own cash.")
	check(rows[0].profit!=0.0,"Profit comes from the firm's books.")

func screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var shell=game.shell
	MarketPanel.open(shell,true,"",7)
	await process_frame
	var button=func(text: String) -> Button:
		for child in shell.page_bar.get_children()+shell.menu_box.get_children():
			if child is Button and child.text.begins_with(text) and not child.is_queued_for_deletion(): return child
		return null
	button.call("Play a quarter").pressed.emit()
	check(shell.has_meta("market_busy") and button.call("Run next shift")==null,"Nothing else can run while a round plays.")
	# A whole quarter takes minutes, so the test stops it; the same shift loop plays either way.
	for frame in 2: await process_frame
	shell.open_title()
	await process_frame
	var left_at: int=shell.get_meta("market").step
	for frame in 3: await process_frame
	check(shell.get_meta("market").step==left_at and shell.has_meta("market_busy"),"A round waits while another page is showing (ACC-1279).")
	MarketPanel.open(shell)
	for frame in 2: await process_frame
	check(shell.get_meta("market").step>left_at,"The round carries on when the market page is back.")
	check(shell.page_bar.get_node("Said").text.begins_with("Playing the round: shift "),"The page says how far the round is, also after coming back (G-174).")
	button.call("Stop the round").pressed.emit()
	while shell.has_meta("market_busy"): await process_frame
	await process_frame
	var market=shell.get_meta("market")
	var shown: Dictionary=shell.get_meta("market_store").last
	check(market.step==shown.shifts and shown.shifts>0 and shown.shifts<Round.QUARTER_SHIFTS and shell.menu_box.get_node_or_null("MarketRound")!=null,
		"A round plays out and shows its result.")
	var replay: Dictionary=Round.play(MarketPanel.opening(7),0,choices({"price":Market.LIST_PRICE}),shown.shifts)
	check(replay==shown,"The screen's round and a replay of it are the same.")
	button.call("League table").pressed.emit()
	await process_frame
	var table: Array=shell.menu_box.get_node("MarketStandings").get_children().map(func(item): return item.text)
	var ranked: Array=Standings.rank(Standings.rows(market),"profit")
	check(shell.screen=="market_standings" and table.size()==6*5 and table[6+1]==MarketPanel.NAMES[ranked[0].firm],"The league table lists the firms in rank order.")
	button.call("Back to the market").pressed.emit()
	await process_frame
	check(shell.screen=="market","Back returns to the market.")
	# #134, ACC-1204: the chain page draws the order and demand curves from the chain's own run.
	shell.enter_session()
	game.operations_desk.show_bullwhip()
	for frame in 3: await process_frame
	var chart=game.report_links.get_node_or_null("BullwhipChart")
	var chain: Dictionary=Chain.run(Chain.customer("alternating"),"adaptive")
	check(chart!=null and chart.size.x>0 and chart.series.size()==5 and chart.series[0][1]==chain.demand and chart.series[4][1]==chain.orders[3],
		"Demand and four tiers of orders are drawn.")
	check(chart!=null and chart.point(0,181,181).y<chart.point(0,19,181).y and chart.point(11,0,1).x>chart.point(0,0,1).x,"Larger orders sit higher and later periods sit right.")
