extends "res://tests/test_case.gd"
## STAT (ACC-1700): every statistic reproduces a worked example that can be checked by hand. Source citations are
## "source to be confirmed" until a named textbook edition is checked by a person.
const Stats=preload("res://game/sim/stats.gd")
const Appraisal=preload("res://game/sim/investment_appraisal.gd")
const Maintenance=preload("res://game/sim/maintenance.gd")

func near(a: float, b: float, tolerance: float=0.0001) -> bool:
	return absf(a-b)<=tolerance

func run() -> void:
	# Descriptive. Worked example: 15, 20, 35, 40, 50 (source to be confirmed). Mean 32, squared deviations sum to 830: sample sd sqrt(830/4)=14.4049, population sd sqrt(830/5)=12.8841.
	var data: Array=[15,20,35,40,50]
	check(near(Stats.mean(data),32.0) and near(Stats.stdev(data),14.4049,0.001) and near(Stats.stdev(data,true),12.8841,0.001),"mean and standard deviation (sample and population)")
	check(near(Stats.percentile(data,40.0),29.0) and near(Stats.percentile(data,0.0),15.0) and near(Stats.percentile(data,100.0),50.0) and near(Stats.percentile(data,50.0),35.0),"percentile by linear interpolation: 40th = 20 + 0.6 x 15 = 29")
	check(not Stats.ok(Stats.mean([])) and not Stats.ok(Stats.stdev([1])) and not Stats.ok(Stats.percentile(data,101.0)),"bad input gives NAN, never a made-up number")

	# MTBF with units still running (source to be confirmed; method as in the NIST/SEMATECH e-Handbook reliability chapter).
	# 3 units fail at 100, 200, 300 h; 2 are still running at 400 h. Exposure 1400 h, 3 failures: MTBF 466.67 h.
	var runs: Array=[{"hours":100,"failed":true},{"hours":200,"failed":true},{"hours":300,"failed":true},{"hours":400,"failed":false},{"hours":400,"failed":false}]
	var rel: Dictionary=Stats.reliability(runs)
	check(near(rel.mtbf,1400.0/3.0) and rel.failures==3 and rel.censored==2 and near(rel.total_hours,1400.0),"MTBF counts the running units' hours: 1400 h / 3 failures")
	check(near(rel.naive_mean_life,200.0) and rel.mtbf>rel.naive_mean_life*2.0,"the plain average of failed lives (200 h) misleads: it ignores the survivors")
	check(near(rel.failure_rate,3.0/1400.0,0.0000001),"failure rate = failures / hours")
	var none: Dictionary=Stats.reliability([{"hours":500,"failed":false},{"hours":300,"failed":false}])
	check(not Stats.ok(none.mtbf) and near(none.mtbf_lower_bound,800.0),"no failures: MTBF is not defined, only a lower bound of the hours seen")
	check(Stats.reliability([]).has("error") and Stats.reliability([{"hours":-1,"failed":true}]).has("error") and Stats.reliability([{"hours":5}]).has("error"),"bad unit records are refused")
	check(near(Stats.mttr([2,4,3]),3.0) and not Stats.ok(Stats.mttr([])) and not Stats.ok(Stats.mttr([-1])),"MTTR is the mean repair time")
	# Availability = MTBF/(MTBF+MTTR): 100 h up, 4 h to repair -> 100/104 = 0.9615.
	check(near(Stats.availability(100.0,4.0),100.0/104.0) and not Stats.ok(Stats.availability(0.0,4.0)),"inherent availability")

	# OEE: the same answer as the floor's own formula (one definition). 480 planned, 48 down, 400 run, 40 slow, 18 rework.
	var oee: Dictionary=Stats.oee(480,48,400,40,18)
	var same: Dictionary=Maintenance.oee(480,48,400,40,18)
	check(oee==same and near(oee.availability,0.9) and near(oee.performance,0.9) and near(oee.quality,342.0/360.0) and near(oee.oee,0.9*0.9*0.95),"OEE reuses maintenance.gd: 0.90 x 0.90 x 0.95 = 0.7695")

	# Forecasting. Actuals 10,12,13,16,19. Moving average of 3: forecast for t=3 is (10+12+13)/3=11.667, t=4 is 13.667, next 16.
	var actuals: Array=[10,12,13,16,19]
	var ma: Dictionary=Stats.moving_average(actuals,3)
	check(not Stats.ok(ma.forecasts[0]) and not Stats.ok(ma.forecasts[2]) and near(ma.forecasts[3],35.0/3.0) and near(ma.forecasts[4],41.0/3.0) and near(ma.next,16.0),"3-period moving average, no forecast before 3 actuals")
	check(Stats.moving_average(actuals,6).has("error") and Stats.moving_average(actuals,0).has("error"),"window longer than the data is refused")
	# Exponential smoothing alpha 0.5, F1 = A1 = 10: F2=10, F3=11, F4=12, F5=14, next=16.5.
	var es: Dictionary=Stats.exponential_smoothing(actuals,0.5)
	check(near(es.forecasts[1],10.0) and near(es.forecasts[2],11.0) and near(es.forecasts[3],12.0) and near(es.forecasts[4],14.0) and near(es.next,16.5),"exponential smoothing alpha 0.5: 10, 10, 11, 12, 14, next 16.5")
	check(near(Stats.exponential_smoothing([5,5],1.0).next,5.0) and Stats.exponential_smoothing(actuals,1.5).has("error"),"alpha outside 0..1 is refused")
	# Error measures on the smoothing forecasts: errors (F-A) = 0,-2,-4,-5 over periods 2..5? Here forecasts are paired with actuals.
	var err: Dictionary=Stats.forecast_error([12,13,16,19],[10.0,11.0,12.0,14.0])
	# errors -2,-2,-4,-5: bias -3.25, MAD 3.25, MAPE (2/12+2/13+4/16+5/19)/4
	check(near(err.bias,-3.25) and near(err.mad,3.25) and near(err.mape,(2.0/12.0+2.0/13.0+4.0/16.0+5.0/19.0)/4.0) and err.periods==4,"bias, MAD and MAPE: forecasts too low give negative bias")
	check(near(err.tracking_signal,-4.0),"tracking signal = sum of errors / MAD = -13 / 3.25")
	var gap: Dictionary=Stats.forecast_error([0,10],[5.0,8.0])
	check(gap.skipped==1 and near(gap.mape,0.2) and Stats.forecast_error([1],[1.0,2.0]).has("error"),"an actual of 0 is skipped for MAPE and counted")

	# EOQ: D=1000/yr, S=$10/order, H=$0.50/unit/yr: sqrt(2*1000*10/0.5)=200 (textbook-style example, source to be confirmed).
	check(near(Stats.eoq(1000.0,10.0,0.5),200.0) and not Stats.ok(Stats.eoq(1000.0,10.0,0.0)) and not Stats.ok(Stats.eoq(-1.0,10.0,0.5)),"EOQ = sqrt(2DS/H) = 200")
	# Normal table values: z(0.95)=1.645, z(0.975)=1.960, z(0.99)=2.326; cdf(0)=0.5, cdf(1.96)=0.975.
	check(near(Stats.z_for_service(0.95),1.6449,0.001) and near(Stats.z_for_service(0.975),1.96,0.001) and near(Stats.z_for_service(0.99),2.3263,0.001) and near(Stats.z_for_service(0.5),0.0,0.0001),"service level to z matches the normal table")
	check(near(Stats.normal_cdf(0.0),0.5) and near(Stats.normal_cdf(1.96),0.975,0.0005) and near(Stats.normal_cdf(-1.0),0.1587,0.0005) and not Stats.ok(Stats.z_for_service(1.0)),"normal cdf")
	# Safety stock: demand 100/day sd 20, lead time 4 days sd 0: sd over lead time = 20*2 = 40; z 1.645 -> 65.8; ROP = 400+65.8.
	var policy: Dictionary=Stats.reorder_policy(100.0,20.0,4.0,0.0,0.95)
	check(near(policy.lead_time_demand_sd,40.0) and near(policy.safety_stock,1.6449*40.0,0.05) and near(policy.reorder_point,400.0+1.6449*40.0,0.05),"safety stock and reorder point from demand variation")
	# With lead-time variation sd 1 day: sqrt(4*400 + 10000*1) = sqrt(11600) = 107.70.
	check(near(Stats.lead_time_demand_sd(100.0,20.0,4.0,1.0),sqrt(11600.0),0.001) and Stats.reorder_policy(100.0,20.0,4.0,1.0,1.2).has("error"),"lead-time variation adds d^2 x sd_L^2; a service level of 1.2 is refused")

	# Capital budgeting: one definition. -1000, 0, 0, 1331 at 10% is exactly zero NPV and IRR 10%.
	var flows: Array=[-1000,0,0,1331]
	check(near(Stats.npv(flows,0.10),0.0,0.001) and near(Stats.npv(flows,0.10),Appraisal.npv(flows,0.10)),"NPV matches the game's appraisal and the hand sum")
	check(Stats.irr(flows).status=="ok" and near(Stats.irr(flows).rate,0.10,0.0001),"IRR 10%")
	# Payback: -1000, 400, 400, 400 -> recovered in year 3; uniform interpolation 2 + 200/400 = 2.5 years.
	var back: Dictionary=Stats.payback([-1000,400,400,400])
	check(back.year==3 and near(back.uniform_years,2.5) and Stats.payback([-1000,100,100]).year==-1,"payback year and interpolated years")
	check(Stats.irr([-100,-50]).status=="none" and Stats.irr([-100,300,-250,300]).status=="ambiguous","IRR admits when it has no single answer")

	# By name, for module data.
	check(near(Stats.call_named("eoq",[1000,10,0.5]).value,200.0) and near(Stats.call_named("mtbf",[runs]).value,1400.0/3.0) and near(Stats.call_named("npv",[flows,0.1]).value,0.0,0.001),"module data can name a statistic")
	check(near(Stats.call_named("life_cycle_cost",[[5000,4000,4000,4000],0.1]).value,14947.408,0.001) and near(Stats.call_named("life_cycle_cost",[[100],0.1,40]).value,60.0) and Stats.call_named("life_cycle_cost",[[100],-1.0]).has("error"),"life-cycle cost by name")
	check(Stats.call_named("eval",[1]).has("error") and Stats.call_named("eoq",[1,2]).has("error") and Stats.call_named("eoq",[1,2,0]).has("error"),"unknown names and bad arguments are refused")

	quality()
	capability()
	gauge()
	periods()

	if failures.is_empty():
		print("PASS: stats %d checks: ACC-1700" % checks)
		quit(0)
	else:
		print("FAIL: stats %d of %d checks failed" % [failures.size(),checks])
		quit(1)

## #625. Worked examples as printed: NIST/SEMATECH e-Handbook 6.3.2.2 (flow rate), and Leavengood and Reeb, EM 9109,
## Oregon State University Extension, 2015, Tables 3 and 4 (handle moisture, 12 samples of 5).
func quality() -> void:
	var nist: Dictionary=Stats.imr_limits([49.6,47.6,49.9,51.3,47.8,51.2,52.6,52.4,53.6,52.1])
	check(near(nist.mean,50.81) and near(nist.mrbar,1.8778) and near(nist.ucl,55.8041) and near(nist.lcl,45.8159),"NIST 6.3.2.2: mean 50.81, MR-bar 1.8778, limits 45.8159 and 55.8041")
	var osu: Array=[[8.8,8.0,5.7,6.1,6.8],[6.9,7.9,5.6,5.0,4.9],[7.0,8.0,5.8,9.0,4.7],[6.7,7.6,8.1,5.0,4.8],[6.9,7.8,8.8,7.1,8.0],[5.1,4.7,5.0,5.1,5.3],[5.0,6.9,7.0,7.6,6.1],[7.0,4.8,5.8,5.0,6.9],[6.8,4.9,5.8,5.0,8.0],[7.9,7.9,6.7,7.1,7.9],[7.0,7.7,6.8,7.0,8.1],[7.0,4.8,5.8,5.0,8.2]]
	var chart: Dictionary=Stats.xbar_r_limits(osu,0.577,0.0,2.114)
	check(near(chart.grand_mean,6.56,0.005) and near(chart.rbar,2.5,0.005),"EM 9109 Table 4: grand mean 6.56, average range 2.5")
	check(Stats.mean(osu[5])<chart.lcl_x and osu.all(func(g): return float(g.max())-float(g.min())<=chart.ucl_r),"EM 9109 Figure 5: only sample 6 falls below the mean chart, ranges are in control")
	check(Stats.imr_limits([1]).has("error") and Stats.xbar_r_limits([[1,2],[1]],1.0,0.0,1.0).has("error"),"short or unequal data is refused")

## #626. Printed figures: NIST/SEMATECH 6.1.6; Leavengood and Reeb, EM 9111 (Oregon State, 2015); Steiner, Abraham and
## MacKay, "Understanding Process Capability Indices" (University of Waterloo), Pilot OD example.
func capability() -> void:
	var nist: Dictionary=Stats.capability(16,2,8,20)
	check(near(nist.cp,1.0) and near(nist.cpk,0.6667) and near(nist.cpl,1.3333),"NIST 6.1.6: Cp 1, Cpk 0.6667")
	var osu: Dictionary=Stats.capability(6.5,2.6/2.326,4,8)
	check(near(osu.cpk,0.45,0.005) and near(Stats.capability(6.0,2.6/2.326,4,8).cpk,0.60,0.005) and near(Stats.capability(6.0,2.0/2.326,4,8).cpk,0.77,0.008),"EM 9111: Cpk 0.45 now, 0.60 centred, 0.77 with range 2.0")
	var within: Dictionary=Stats.capability(0.74,9.76/2.059,-25,25)
	var overall: Dictionary=Stats.capability(0.74,6.11,-25,25)
	check(near(within.cpk,1.71,0.005) and near(within.cpl,1.81,0.005) and near(overall.cpk,1.32,0.005),"Waterloo Pilot OD: Cpk 1.71 from the ranges, Ppk 1.32 from the overall deviation")
	check(Stats.capability(1,0,0,2).has("error") and Stats.capability(1,1,2,2).has("error"),"zero spread or empty tolerance is refused")

## #627. Printed figures: NIST/SEMATECH 2.4.4.1 (pooled repeatability) and Koretsky, Oregon State University, ASEE 2005
## (video micrometer study: 3 samples, 4 operators, 3 readings).
func gauge() -> void:
	var sp: float=Stats.pooled_sd([0.1024,0.0943,0.0622,0.0702,0.0627,0.0622,0.0996,0.0533,0.0364,0.0768,0.1042,0.0868])
	check(near(sp,0.07871,0.00002),"NIST 2.4.4.1: pooled repeatability 0.07871")
	var study: Dictionary=Stats.gauge_rr(0.234,0.166,0.200,3,4,3)
	check(near(study.repeatability,0.0912,0.0002) and near(study.reproducibility,0.110,0.0005) and near(study.rr,0.143,0.0005) and near(study.repeat_share,41.0,0.5),"Koretsky: repeatability 0.0912, reproducibility 0.110, R&R 0.143 mil, 41% repeatability")
	check(Stats.gauge_rr(1,1,1,1,4,3).has("error") and not Stats.ok(Stats.pooled_sd([])),"a study with one part, or no groups, is refused")

## #683. Printed figures: Gardner, University of Houston, Operations Management text, figure 4-1, part X552-6: 50 in stock with 20
## allocated, safety stock 50, lots of 100, lead time 1. The printed releases also add 2% for yield, which is left out here.
func periods() -> void:
	var plan: Dictionary=Stats.mrp([50,100,220,175,0,190,120,120],[75],50-20,1,100,50)
	check(plan.net==[0.0,95.0,215.0,90.0,0.0,180.0,100.0,120.0] and plan.receipts==[0.0,100.0,300.0,100.0,0.0,200.0,100.0,200.0],"Gardner 4-1: net need and planned receipts "+str(plan))
	check(plan.projected==[55.0,55.0,135.0,60.0,60.0,70.0,50.0,130.0] and plan.releases==[100.0,300.0,100.0,0.0,200.0,100.0,200.0,0.0],"Gardner 4-1: stock left, and releases one week earlier")
	check(Stats.mrp([10,20],[],0,1).past_due==10.0 and Stats.mrp([],[],5,1).net.is_empty(),"what should have been ordered before week 1 is past due")
	check(Stats.project(10,[0,5],[4,12])==[6.0,-1.0],"stock below zero is what is missing")
	check(Stats.call_named("mrp",[[50,100],[75],30,1,100,50,"releases",1]).value==100.0 and Stats.call_named("mrp",[[50],[],0,1,1,0,"net",2]).has("error"),"module data can name one figure of the plan")
