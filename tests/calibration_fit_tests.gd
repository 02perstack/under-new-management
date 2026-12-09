extends "res://tests/test_case.gd"
## #149 WIM-CAL-REF-001: fit and holdout error with simulation minus observation.

const Fit=preload("res://game/sim/calibration_fit.gd")

func run() -> void:
	var ref=Fit.load_reference()
	assert(ref.fixture_id=="WIM-CAL-REF-001" and ref.status.contains("synthetic"))
	var r=Fit.report(ref)
	assert(r.fit.n==3 and absf(r.fit.mae-6.666666666666667)<1e-9 and r.fit.bias==0.0 and absf(r.fit.rmse-8.16496580927726)<1e-9)
	assert(r.holdout.n==3 and r.holdout.mae==20.0 and absf(r.holdout.bias+6.666666666666667)<1e-9 and r.holdout.rmse==20.0)
	assert(r.independent and r.convention=="simulation minus observation" and not r.has("holdout_within_tolerance"))
	# a pre-agreed tolerance is the caller's; with MAE<=10 the holdout fails while fit passes by the same rule
	var tol=ref.duplicate(true); tol["tolerance"]={"holdout_mae_max":10}
	assert(Fit.report(tol).holdout_within_tolerance==false)
	# missing observation: excluded and counted, never zero-filled
	var miss=ref.duplicate(true); miss.observations[0].erase("observed")
	var m=Fit.report(miss)
	assert(m.fit.n==2 and m.fit.missing==1 and absf(m.fit.mae-5.0)<1e-9)
	# a different period is rejected
	var period=ref.duplicate(true); period["window_minutes"]=480; period.observations[1]["window_minutes"]=240
	assert(Fit.report(period).has("error"))
	# a fit window reused as holdout is flagged
	var reuse=ref.duplicate(true); reuse.observations[3]["window_id"]="fit-1"
	assert(Fit.report(reuse).independent==false)
	# bad input is refused
	assert(Fit.report({}).has("error") and Fit.report({"observations":[{"id":"a","split":"test"}]}).has("error"))
	var dup=ref.duplicate(true); dup.observations[1].id="fit-1"
	assert(Fit.report(dup).has("error"))
	var big:={"observations":[]}
	for i in Fit.MAX_OBS+1: big.observations.append({"id":str(i),"split":"fit","observed":1,"simulated":1})
	assert(Fit.report(big).has("error"))
	print("PASS: calibration fit reports fit and holdout error apart, flags overlap and never zero-fills")
	quit(0)
