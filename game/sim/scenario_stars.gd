extends RefCounted
## #223/#225: up to three stars per finished scenario (on-time orders, cash, waste), each measured from the run
## against a threshold shown to the player, plus the personal best kept per scenario, rules and scenario version.
## Ratings apply to Casual Factory and seeded challenges and The Rush Order only; workshop cases never show them.
const PATH="user://scenario_stars.cfg"
const RULES_VERSION=1
const FIRST_PASS_TARGET_PERCENT=90
const CASH_TARGETS={"Lean Start":2000}

static func applies(model) -> bool:
	return model.s.get("casual_factory",false) or model.s.get("workplace",{}).has("seeded_challenge") or model.s.get("workplace",{}).get("name","")=="The Rush Order"

static func scenario(model) -> String: return str(model.s.workplace.name)

static func source_file(name: String) -> String:
	if name=="The Rush Order": return "rush-order"
	return "packaging-changeover" if name.ends_with("Packaging Changeover") else "fabrication-shop"

## Scenario version: rules version plus a digest of the authored case, so an edited case starts a fresh best.
static func version(name: String) -> String:
	var text: String=FileAccess.get_file_as_string("res://Training/%s.json" % source_file(name))
	return "%d.%s" % [RULES_VERSION,text.sha256_text().substr(0,8)]

static func target_orders(model) -> int:
	return 3 if model.s.get("casual_factory",false) else model.s.jobs.size()

static func finished(model) -> bool:
	return applies(model) and model.s.completed>=target_orders(model)

static func cash_target(model) -> int:
	var name: String=scenario(model).trim_prefix("Casual Factory / ")
	return maxi(int(model.s.get("finance",{}).get("opening_cash",0)),int(CASH_TARGETS.get(name,0)))

## One row per star: {key, earned, value, need} with value and need as the numbers the player reads.
static func criteria(model) -> Array:
	var quality: Dictionary=model.quality_metrics()
	var checks: int=int(quality.first_checks)
	var yield_percent: int=int(quality.first_passes)*100/checks if checks>0 else 0
	var done: bool=finished(model)
	return [
		{"key":"on_time","value":model.on_time(),"need":target_orders(model),"earned":done and model.on_time()>=target_orders(model)},
		{"key":"cash","value":int(model.s.cash),"need":cash_target(model),"earned":done and int(model.s.cash)>=cash_target(model)},
		{"key":"waste","value":yield_percent,"need":FIRST_PASS_TARGET_PERCENT,"earned":done and checks>0 and yield_percent>=FIRST_PASS_TARGET_PERCENT}]

## G-154, G-155: how far the challenge's own goal is, as [reached, needed]: the ticket, the win and the stars all read this.
static func goal_steps(model, challenge: String) -> Array:
	var delivered: int=mini(3,int(model.s.completed))
	match challenge:
		"Lean Start": return [delivered+int(model.s.cash>=CASH_TARGETS[challenge] and delivered==3),4]
		"Express Orders": return [mini(3,model.on_time()),3]
		"Packaging Changeover":
			var products: Dictionary={}
			for job in model.s.jobs:
				if job.finished>=0 and job.finished<=job.due: products[job.name]=true
			return [mini(3,products.size()),3]
	return [delivered+int(model.s.stations.any(func(station): return model.station_level(station)>=2 and station.get("fixture_ready",0)<=model.s.minute)),4]

static func goal_met(model) -> bool:
	if not model.s.get("casual_factory",false): return true
	var name: String=scenario(model)
	var steps: Array=goal_steps(model,"First Workshop" if name=="Casual Factory" else name.trim_prefix("Casual Factory / "))
	return steps[0]>=steps[1]

## No stars before the goal is met, so they never praise a challenge that was missed, and none when somebody paid for it (#1633).
static func stars(model) -> int:
	return 0 if not goal_met(model) or not model.HarmCheck.paid(model).is_empty() else criteria(model).filter(func(row): return row.earned).size()

static func glyphs(count: int) -> String:
	return "★".repeat(count)+"☆".repeat(3-count)

static func best(name: String, path: String=PATH) -> int:
	var file=ConfigFile.new()
	if file.load(path)!=OK: return 0
	return int(file.get_value(name,"stars_"+version(name),0))

## Keeps the higher star count for this scenario and version; returns true when the best improved.
static func record(model, path: String=PATH) -> bool:
	if not finished(model): return false
	var name: String=scenario(model)
	var earned: int=stars(model)
	var file=ConfigFile.new()
	file.load(path)
	if earned<=int(file.get_value(name,"stars_"+version(name),0)): return false
	file.set_value(name,"stars_"+version(name),earned)
	return file.save(path)==OK
