extends SceneTree

## Keyed draws: values match an independent Python 32-bit FNV-1a and integer-mix computation, and a draw ignores history.
const Draws=preload("res://game/sim/draws.gd")
var failures=0

func expect(condition: bool, message: String) -> void:
	if not condition:
		failures+=1
		printerr(message)

func _initialize():
	var ref: Array=[[1,"machine_failure","press_1",0,0.24023816152475774],[1,"machine_failure","press_1",1,0.7501403691712767],
		[1,"machine_failure","lathe_2",0,0.8974218810908496],[2,"machine_failure","press_1",0,0.3083571146707982],[-5,"a","b",1<<40,0.6775744955521077]]
	for r in ref:
		expect(absf(Draws.unit(r[0],r[1],r[2],r[3])-r[4])<1e-15,"Reference draw %s/%s/%d matches." % [r[1],r[2],r[3]])
	# History independence: drawing other events first changes nothing.
	var first: float=Draws.unit(7,"inspection","lot_3",5)
	for i in 50: Draws.unit(7,"inspection","lot_3",i+10)
	expect(Draws.unit(7,"inspection","lot_3",5)==first,"A draw does not depend on earlier draws.")
	# Each key part changes the value; purposes do not share luck.
	var base: float=Draws.unit(7,"a","e",0)
	expect(Draws.unit(8,"a","e",0)!=base and Draws.unit(7,"b","e",0)!=base and Draws.unit(7,"a","f",0)!=base and Draws.unit(7,"a","e",1)!=base,"Every key part changes the draw.")
	# Range and rough uniformity over 20000 draws.
	var low=0
	var sum=0.0
	for i in 20000:
		var u: float=Draws.unit(3,"uniform","m",i)
		expect(u>=0.0 and u<1.0,"Draw %d is in [0,1)." % i)
		sum+=u
		if u<0.1: low+=1
	expect(absf(sum/20000.0-0.5)<0.01 and absf(float(low)/20000.0-0.1)<0.01,"Draws are close to uniform.")
	expect(not Draws.chance(0.0,1,"p","e",0) and Draws.chance(1.0,1,"p","e",0) and Draws.chance(0.8,1,"machine_failure","press_1",1) and not Draws.chance(0.2,1,"machine_failure","press_1",0),"chance() honours 0, 1 and the draw.")
	print("Draws: %d failures." % failures)
	quit(1 if failures>0 else 0)
