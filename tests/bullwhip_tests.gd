extends SceneTree
## #134: bullwhip amplification from a causal ordering policy; the reference orders were calculated independently.

const Chain=preload("res://game/sim/bullwhip.gd")

func _initialize() -> void:
	var demand: Array=Chain.customer("alternating")
	var r: Dictionary=Chain.run(demand,"adaptive")
	var expected=[[98,103,97,103,97,103,97,103,97,103,97,103],[100,96,108,91,109,91,109,91,109,91,109,91],[100,100,92,120,74,127,73,127,73,127,73,127],[100,100,100,84,148,28,180,19,181,19,181,19]]
	assert(JSON.stringify(r.orders)==JSON.stringify(expected),"Reference orders by tier.")
	assert(r.reconciled and r.peak_backlog==[0,0,0,0],"Stock plus transit reconcile every period, with no backlog.")
	var variances: Array=r.orders.map(func(series): return Chain.variance(series))
	assert(variances==[9.0,81.0,729.0,6561.0] and Chain.variance(demand)==1.0,"Final-window population variances.")
	assert(Chain.ratio(r.orders[3],demand)==6561.0,"Supplier ratio is 6561.")
	var steady: Dictionary=Chain.run(Chain.customer("constant"),"adaptive")
	for series in steady.orders: assert(series.all(func(value): return value==100),"Constant demand holds every order at 100.")
	assert(Chain.ratio(steady.orders[3],Chain.customer("constant"))==null and Chain.ratio_text(null)=="undefined","Ratio is undefined for constant demand.")
	var fixed: Dictionary=Chain.run(demand,"fixed")
	assert(fixed.reconciled and Chain.variance(fixed.orders[3])<=1.0,"A fixed target passes the signal through without amplifying it.")
	# The metric fixture from #100: demand 90,110,90,110 against orders 80,120,80,120 is a ratio of four.
	assert(Chain.variance([90,110,90,110])==100.0 and Chain.variance([80,120,80,120])==400.0 and Chain.ratio([80,120,80,120],[90,110,90,110])==4.0)
	print("PASS: bullwhip chain reproduces the reference orders and reconciles units (ACC-760).")
	quit()
