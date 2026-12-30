extends "res://tests/test_case.gd"
## #1598 (ACC-6024): low stock is not punished for being low, only for running dry. docs/research/low-stock-2026-12.md holds the whole measurement.
const Balance=preload("res://game/sim/economy_balance.gd")

func run() -> void:
	var total: Dictionary={}
	const RULES={"plenty":[24,0],"low":[0,1],"never again":[16,0]}
	for rule in RULES:
		total[rule]={"end":0,"late":0,"dry":0}
		for run_seed in [1,2]:
			var played: Dictionary=Balance.run_campaign(0,1,"sensible",false,Callable(),Callable(),8,run_seed,RULES[rule])
			check(not played.invalid and played.shifts==8,"%s, run %d: eight valid shifts" % [rule,run_seed])
			total[rule].end+=played.end_cash
			total[rule].dry+=played.dry_minutes
			total[rule].late+=played.chapters.reduce(func(sum,chapter): return sum+chapter.delivered-chapter.on_time,0)
	print("LOW STOCK ",total)
	check(total.low.end>=total.plenty.end*0.95,"keeping almost no metal ends with about as much money as keeping plenty: %s" % total)
	check(total.plenty.dry==0 and total["never again"].dry>total.low.dry and total["never again"].late>total.low.late,"what costs time is running dry without ordering again: %s" % total)
	if failures.is_empty(): print("PASS: low stock %d checks: buying late in small loads is not punished, and running dry is." % checks)
	quit(int(not failures.is_empty()))
