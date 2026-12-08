extends "res://tests/test_case.gd"
## ACC-304 Theory of Constraints: independent capacity oracle (420 min, issue #236), the Wrong Bottleneck trap and the report screen.
const Toc=preload("res://game/sim/constraint_analysis.gd")
const Model=preload("res://game/sim/simulation.gd")
const Surface=preload("res://game/ui/inventory_surface.gd")
const L=preload("res://game/ui/localization.gd")

class Production extends RefCounted:
	func has_definition() -> bool: return false
class Host extends RefCounted:
	var model
	var production_surface=Production.new()

func res(c: int, a: int, i: int) -> Array:
	return [{"id":"Cutting","machines":1,"cycle":c},{"id":"Assembly","machines":1,"cycle":a},{"id":"Inspection","machines":1,"cycle":i}]

func run() -> void:
	# Hand computed: floor(420/4)=105, floor(420/8)=52, floor(420/5)=84.
	var base: Dictionary=Toc.bound(res(4,8,5),420)
	check(base.bound==52 and base.limiting=="Assembly","Base bound 52 at Assembly: "+str(base))
	var cutting: Dictionary=Toc.bound(Toc.improved(res(4,8,5),"Cutting",2,4),420)
	check(cutting.bound==52 and cutting.limiting=="Assembly","Doubling Cutting (210) leaves the system bound at 52.")
	check(Toc.bound(res(4,6,5),420).bound==70,"Assembly cycle 6 gives 70.")
	var doubled: Dictionary=Toc.bound(Toc.improved(res(4,8,5),"Assembly",2,8),420)
	check(doubled.bound==84 and doubled.limiting=="Inspection","Doubling Assembly (104) shifts the constraint to Inspection at 84.")
	var lost: Dictionary=Toc.exploit(1,8,420,24)
	check(lost.before==49 and lost.after==52,"24 starved minutes cost three units: floor(396/8)=49 vs 52.")
	check(Toc.capacity(0,8,420)==0 and Toc.capacity(1,0,420)==0,"No machine or no cycle means no capacity.")
	# Wrong Bottleneck: Cutting looks busiest (rework) but nothing waits for it; the queue and the starved Inspection point at Assembly.
	var rows: Array=[{"id":"Cutting","busy":95,"starved":5,"blocked":0,"unstaffed":0,"queue_ahead":0.0},
		{"id":"Assembly","busy":88,"starved":0,"blocked":0,"unstaffed":0,"queue_ahead":9.0},
		{"id":"Inspection","busy":40,"starved":60,"blocked":0,"unstaffed":0,"queue_ahead":0.0}]
	var found: Dictionary=Toc.identify(rows,100)
	check(found.constraint=="Assembly" and found.busiest=="Cutting" and found.misidentified and found.starved_after==60,"Trap resolved: "+found.text)
	check(Toc.identify(rows.map(func(r): var c=r.duplicate(); c.queue_ahead=0.0; return c),100).constraint=="","No queue anywhere names no machine.")
	check(Toc.identify([],100).has("error") and Toc.identify(rows,0).has("error"),"Empty or zero-window input is refused.")
	# The screen reads a real model run.
	L.install()
	L.select_locale("en")
	var host=Host.new()
	host.model=Model.new()
	var surface=Surface.new(host)
	for tick in 80:
		host.model.tick()
		surface.after_tick()
	var text: String=surface.toc_text()
	check(text.contains("THEORY OF CONSTRAINTS") and text.contains("1 Identify:") and text.contains("5 Repeat"),"Report screen text: "+text)
	check(surface.toc_rows().size()==host.model.s.stations.size(),"One measured row per station.")
	if failures.is_empty(): print("PASS: Theory of Constraints oracle, trap, non-constraint gain and screen (%d checks)." % checks)
	else: for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
