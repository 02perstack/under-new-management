extends "res://tests/test_case.gd"

## What a round costs when every firm runs its full factory (#162, ACC-965). Prints total time, mean
## tick time per firm and peak memory for 10, 20 and 30 firms and writes user://perf/market.json.
## The harness run is a sample of one shift per firm. Set MARKET_PERF_STEPS=596 for a whole 13-week
## continuous quarter (131,040 minutes a firm; hours of CPU time). No wall-clock budget: the numbers
## are evidence for the choice on #100, and the checks only prove the minutes were really simulated.

const Market=preload("res://game/sim/market.gd")
const Rivals=preload("res://game/sim/market_rivals.gd")
const Model=preload("res://game/sim/simulation.gd")
const QUARTER_MINUTES=13*7*1440

func run() -> void:
	var steps: int=maxi(1,OS.get_environment("MARKET_PERF_STEPS").to_int())
	var sizes: String=OS.get_environment("MARKET_PERF_FIRMS")
	var perf: Dictionary={"schema":1,"cpu":OS.get_processor_name(),"logical_cpus":OS.get_processor_count(),"godot":Engine.get_version_info().string,
		"debug_build":OS.is_debug_build(),"opening":"working shops, rival policies, headless, tick checks off","steps":steps,
		"minutes_per_firm":steps*Model.SHIFT_LENGTH,"quarter_minutes":QUARTER_MINUTES,"markets":[]}
	for count in (Array(sizes.split(",")).map(func(text): return text.to_int()) if not sizes.is_empty() else [10,20,30]):
		var market=Market.new()
		for i in count: market.add_firm(1,1,Rivals.POLICIES.keys()[i%Rivals.POLICIES.size()])
		var started: int=Time.get_ticks_usec()
		var checkpoints: Array=[]
		var closed: int=-1
		for step in steps:
			var before: int=Time.get_ticks_usec()
			var stopped: Array=market.advance(Model.SHIFT_LENGTH)
			if closed<0 and stopped.any(func(reason): return not reason.is_empty()): closed=step
			if step==0 or (step+1)%25==0:
				checkpoints.append({"step":step+1,"step_seconds":(Time.get_ticks_usec()-before)/1e6,"total_seconds":(Time.get_ticks_usec()-started)/1e6})
				print("MARKET_PERF_STEP ",count," ",JSON.stringify(checkpoints[-1]))
		var seconds: float=(Time.get_ticks_usec()-started)/1e6
		var minutes: int=0
		for firm in market.firms: minutes+=firm.model.s.minute-firm.opening
		var row: Dictionary={"firms":count,"total_seconds":snappedf(seconds,0.1),"simulated_firm_minutes":minutes,
			"mean_tick_us_per_firm":snappedf(seconds*1e6/maxi(1,minutes),0.1),"peak_memory_mb":snappedf(OS.get_static_memory_peak_usage()/1048576.0,0.1),
			"first_closed_step":closed,"checkpoints":checkpoints}
		perf.markets.append(row)
		print("MARKET_PERF ",JSON.stringify(row))
		check(closed>=0 or minutes==count*steps*Model.SHIFT_LENGTH,"%d firms advanced every requested minute (%d)." % [count,minutes])
		# A closed firm stops ticking; timing it would measure idle calls.
		check(closed<0,"%d firms: all stayed open, so no idle calls were timed (first closed at step %d)." % [count,closed])
	DirAccess.make_dir_recursive_absolute("user://perf")
	FileAccess.open("user://perf/market.json",FileAccess.WRITE).store_string(JSON.stringify(perf,"\t"))
	if failures.is_empty(): print("PASS: market performance %d firm minutes per firm: ACC-965 " % perf.minutes_per_firm)
	quit(0 if failures.is_empty() else 1)
