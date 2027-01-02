extends SceneTree
## Plays the single-player market with fixed plans and prints what each plan earned, so that a change to the market's
## rules can be compared with what was there before. Every plan takes the first answer in its list that a quarter offers.
## Run: godot --headless --path . --script harness/probes/market_strategies.gd -- plans=cheap,dear seeds=0,7 quarters=4
## `simple=yes` makes the simple line against the small workshop (#1673) in every quarter.
## `ready=equip@2` also prepares for the year's new rule (#1745) in quarter 2; `paper@3` and `equip@4` work too.
const Season=preload("res://game/sim/market_season.gd")
const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Round=preload("res://game/sim/market_round.gd")
const PLANS={
	"cheap":["lower","keep","wait","raise"],
	"dear":["raise","keep","wait"],
	"quality":["fixture","upgrade","keep","express","raise"],
	"machines":["upgrade","fixture","stock","keep"],
	"contract":["sign","stock","fixture","upgrade"],
	"plain":["keep","wait","raise"]}

func _initialize() -> void:
	if preload("res://tests/test_case.gd").isolated_profile(self): call_deferred("run")

func run() -> void:
	var asked: Dictionary={"plans":",".join(PLANS.keys()),"seeds":"0","quarters":"4","ready":"","simple":""}
	for arg in OS.get_cmdline_user_args():
		if arg.contains("="): asked[arg.get_slice("=",0)]=arg.get_slice("=",1)
	for seed_text in asked.seeds.split(","):
		for plan in asked.plans.split(","): play(plan,seed_text.to_int(),asked.quarters.to_int(),asked.ready,asked.simple=="yes")
	quit()

func play(plan: String, class_seed: int, quarters: int, ready: String, simple: bool=false) -> void:
	var market=Market.new()
	market.class_seed=class_seed
	market.add_firm(1)
	for policy in Rivals.POLICIES: market.add_firm(1,1,policy)
	var taken: Array=[]
	for quarter in quarters:
		var way: String=ready.get_slice("@",0) if ready.get_slice("@",1).to_int()==quarter+1 else ""
		var answers: Array=Season.answers(market)
		var ids: Array=answers.map(func(answer): return answer.id)
		var pick: int=-1
		for id in PLANS[plan]:
			if pick<0 and id in ids and Season.begin(market,ids.find(id),0,way,simple).is_empty(): pick=ids.find(id)
		if pick<0: # nothing on its list can be taken
			for i in ids.size():
				if pick<0 and Season.begin(market,i).is_empty(): pick=i
		taken.append(ids[pick])
		while Season.running(market):
			Round.shift(market,0,market.season.choices,Season.fresh(market))
			Season.count(market)
	var firms: Array=market.season.history.back().firms
	print(JSON.stringify({"plan":plan,"ready":ready,"rule":Season.rule_table(market),"seed":class_seed,"answers":taken,"gain":Season.year_table(market).map(func(row): return [row.firm,roundi(row.gain)]),
		"profit":range(firms.size()).map(func(i): return market.season.history.map(func(entry): return roundi(entry.firms[i].profit))),
		"orders":range(firms.size()).map(func(i): return market.season.history.map(func(entry): return entry.firms[i].orders)),
		"on_time":range(firms.size()).map(func(i): return market.season.history.map(func(entry): return null if entry.firms[i].on_time==null else snappedf(entry.firms[i].on_time,0.01)))}))
