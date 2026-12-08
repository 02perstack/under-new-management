extends "res://tests/test_case.gd"
## ACC-306 Standard work: takt, the authored combination-chart reference (issue #247), adherence variation and the screen.
const Sw=preload("res://game/sim/standard_work.gd")
const Model=preload("res://game/sim/simulation.gd")
const Surface=preload("res://game/ui/inventory_surface.gd")
const L=preload("res://game/ui/localization.gd")

class Production extends RefCounted:
	func has_definition() -> bool: return false
class Host extends RefCounted:
	var model
	var production_surface=Production.new()

func seq(inspect_to: int=4, unattended: bool=true, check_kind: String="check") -> Array:
	return [{"name":"Unload","kind":"manual","from":0,"to":1,"offset":-1},{"name":"Load","kind":"manual","from":1,"to":2},
		{"name":"Run","kind":"machine","from":2,"to":6,"unattended":unattended},{"name":"Inspect","kind":check_kind,"from":2,"to":inspect_to,"offset":-1},
		{"name":"Walk","kind":"walk","from":4,"to":5},{"name":"Wait","kind":"wait","from":5,"to":6}]

func run() -> void:
	check(Sw.takt(420,70).takt==6.0 and Sw.takt(420,0).has("error") and Sw.takt(0,70).has("error"),"Takt 420/70 = 6; zero demand has no takt.")
	# Hand computed: unload 1 + load 1 + run 4 + inspect 2 + walk 1 = 9 serial; repeat 6; operator 1+1+2+1 = 5; unit life 1..10 = 9 -> ceil(9/6) = 2.
	var ok: Dictionary=Sw.check_sequence(seq())
	check(ok.cycle==6 and ok.serial_cycle==9 and ok.operator_minutes==5 and ok.lifetime==9 and ok.standard_stock==2 and ok.feasible,"Reference chart: "+str(ok))
	check(not Sw.check_sequence(seq(4,false)).feasible,"An attended machine overlapping inspection is refused.")
	check(not Sw.check_sequence(seq(6)).feasible,"Inspection of 4 min collides with the walk: evaluate, do not punish.")
	check(not Sw.check_sequence(seq(4,true,"manual")).feasible,"No quality check, no standard.")
	var both=seq()
	both[1].from=0
	check(not Sw.check_sequence(both).feasible,"Two manual tasks at once are refused.")
	# Adherence 1: every cycle is the base. Adherence 0.6, base 5: half-width 5 x 0.4 x 0.5 = 1, so uniform on [4,6]: sd 1/sqrt(3), P(>5.5) = 0.25.
	var exact: Dictionary=Sw.stats(Sw.cycles(5.0,1.0,500,3,"w"),5.5)
	check(exact.min==5.0 and exact.max==5.0 and exact.sd==0.0 and exact.over_takt==0.0,"Full adherence has no spread.")
	var loose: Dictionary=Sw.stats(Sw.cycles(5.0,0.6,4000,3,"w"),5.5)
	check(loose.min>=4.0 and loose.max<=6.0 and absf(loose.mean-5.0)<0.05 and absf(loose.sd-1.0/sqrt(3.0))<0.03 and absf(loose.over_takt-0.25)<0.03,"Wide spread, same mean: "+str(loose))
	var mid: Dictionary=Sw.stats(Sw.cycles(5.0,0.9,4000,3,"w"),5.5)
	check(mid.sd<loose.sd and mid.sd>0.0,"Less adherence widens variation monotonically.")
	check(Sw.cycles(5.0,0.6,50,3,"w")==Sw.cycles(5.0,0.6,50,3,"w") and Sw.cycles(5.0,0.6,50,3,"w")!=Sw.cycles(5.0,0.6,50,4,"w"),"Cycles repeat for a seed and differ between seeds.")
	L.install()
	L.select_locale("en")
	var host=Host.new()
	host.model=Model.new()
	var text: String=Surface.new(host).standard_work_text()
	check(text.contains("Takt =") and text.contains("standard in-process stock 2 units") and text.contains("Adherence 80%"),"Screen text: "+text)
	if failures.is_empty(): print("PASS: standard work takt, combination chart, adherence variation and screen (%d checks)." % checks)
	else: for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
