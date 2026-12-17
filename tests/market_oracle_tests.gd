extends "res://tests/test_case.gd"

## Paper oracles for the market (#129): Stage 55 price/capacity case (ACC-2153), Stage 65 fixed-demand
## boundary (ACC-2154) and the screen showing unmet demand and the boundary (ACC-2155).
## No elasticity or calibration claim: total demand is fixed by design.
const Market=preload("res://game/sim/market.gd")
const Model=preload("res://game/sim/simulation.gd")
const MarketPanel=preload("res://game/ui/market_panel.gd")
const L=preload("res://game/ui/localization.gd")

func run() -> void:
	stage55()
	stage65()
	await screen()
	if failures.is_empty(): print("PASS: market oracle %d checks: ACC-2153 ACC-2154 ACC-2155 " % checks)
	quit(0 if failures.is_empty() else 1)

func priced(prices: Array):
	var market=Market.new()
	for price in prices:
		var i: int=market.add_firm(1)
		check(market.submit(i,0,{"price":price,"quality_spend":0,"capacity_change":[],"material_orders":[]})=="","Price %d accepted." % price)
	market.advance(1)
	return market

func stage55() -> void:
	var market=priced([600,900,1200])
	var rows: Array=market.report.firms
	check(market.report.demand==18 and market.report.markets.map(func(m): return m.demand)==[11,7],"18 orders split 11 trade, 7 urgent.")
	check(rows.map(func(r): return r.market_orders)==[[6,4],[3,2],[2,1]],"Pulls 36:16:9 give trade 6/3/2 and urgent 4/2/1: %s." % str(rows.map(func(r): return r.market_orders)))
	check(rows.map(func(r): return r.orders)==[10,5,3] and market.report.unmet==0,"Totals 10/5/3, nothing unmet.")
	var face: Array=market.firms.map(func(f): return f.model.s.jobs.reduce(func(a,job): return a+job.price,0))
	check(face==[6480,4860,3840],"Contract face value 6480/4860/3840 (booked, not revenue): %s." % str(face))
	check(rows.all(func(r): return r.sales==0),"Booked orders are not sales.")
	# Tie rule: equal pulls give leftovers to the earlier firm slot, whatever the prices were before.
	var tie=priced([900,900,900])
	check(tie.report.firms.map(func(r): return r.market_orders)==[[4,3],[4,2],[3,2]],"Equal firms: leftovers go to earlier slots.")
	var low=priced([1,900,900])
	check(low.report.firms[0].orders==18 and low.report.unmet==0,"An extremely low price takes the whole fixed demand, never more.")

func stage65() -> void:
	var cases: Dictionary={900:11700,1800:23400,450:5850}
	for price in cases:
		var market=priced([price,price])
		var rows: Array=market.report.firms
		check(market.report.demand==12 and rows.map(func(r): return r.market_orders)==[[4,3],[3,2]],"Both at %d: still 7/5 of 12." % price)
		var booked: int=market.firms.reduce(func(a,f): return a+f.model.s.jobs.reduce(func(b,job): return b+job.price,0),0)
		check(booked==cases[price],"Both at %d: booked price %d." % [price,booked])

func screen() -> void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	for frame in 3: await process_frame
	var shell=game.shell
	MarketPanel.open(shell,true)
	var texts=func(): return shell.menu_box.get_children().filter(func(c): return c is Label).map(func(c): return c.text)
	check(texts.call().any(func(t): return t.begins_with("Total demand is fixed")),"The screen states the fixed-demand boundary.")
	var market=shell.get_meta("market")
	market.submit(0,0,{"price":900,"quality_spend":0,"capacity_change":[],"material_orders":[]})
	market.advance(Model.SHIFT_LENGTH)
	MarketPanel.open(shell)
	var line: String=L.f("Last shift the market asked for %d orders and %d went to no firm. Orders still open are shown under Open.",[market.report.demand,market.report.unmet])
	check(line in texts.call(),"The screen shows the market's own demand and unmet count.")
	game.queue_free()
