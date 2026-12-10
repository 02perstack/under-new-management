extends "res://tests/test_case.gd"
## #140 (ACC-792): period observations as CSV. Two periods of $100 and $150 external revenue sum to $250; closing cash is
## a snapshot and is never added; a period the journal does not cover is blank with a reason; text fields are quoted and
## formula-neutralised; numbers use a dot whatever the locale.
const Model=preload("res://game/sim/simulation.gd")
const Obs=preload("res://game/sim/period_observations.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const Statements=preload("res://game/sim/statements.gd")

func sale(m, minute: int, cents: int, ref: String) -> void:
	check(Ledger.post_state(m.s,[{"account":"cash","debit_cents":cents},{"account":"revenue","credit_cents":cents}],{"minute":minute,"kind":"sale","ref":ref}).is_empty(),"posts "+ref)

## ACC-952: operating measures come from the order records of the week.
func measures() -> void:
	var state: Dictionary={"jobs":[
		{"status":"Delivered","finished":100,"due":120,"started":40,"direct_minutes":30,"setups":1},
		{"status":"Delivered","finished":300,"due":200,"started":100,"direct_minutes":50,"setups":2,"returned_at":Ledger.WEEK_MINUTES+5},
		{"status":"Waiting"}]}
	var one: Dictionary=Obs.operating(state,0)
	check(one.orders_delivered=="2" and one.orders_late=="1" and one.on_time_share=="50.00" and one.mean_cycle_time=="130.00" and one.direct_labour=="80" and one.setups=="3" and one.customer_returns=="0","week one measures: "+str(one))
	var two: Dictionary=Obs.operating(state,1)
	check(two.orders_delivered=="0" and two.customer_returns=="1" and not two.has("on_time_share") and not two.has("mean_cycle_time"),"nothing delivered gives no share or mean: "+str(two))

func run() -> void:
	var m=Model.new()
	m.s.minute=2*Ledger.WEEK_MINUTES-50
	m.s[Ledger.KEY]=Ledger.empty()
	sale(m,100,10000,"w1")
	sale(m,Ledger.WEEK_MINUTES+100,15000,"w2")
	var rows: Array=Obs.rows(m,"Acme","origin-1","campaign",0,1)
	var each: int=Obs.METRICS.size()+Obs.MEASURES.size()
	check(rows.size()==2*each and rows[0][4]=="week-1" and rows[0][7]=="external_revenue" and rows[0][8]=="100.00" and rows[each][8]=="150.00","two periods of $100 and $150 external revenue")
	check(rows[0][5]=="2001-01-01" and rows[0][6]=="2001-01-07" and rows[each][5]=="2001-01-08","each period carries its simulation-calendar dates")
	check(Obs.total(rows,"external_revenue")==25000,"the period sum is $250")
	check(Obs.total(rows,"closing_cash")==null,"closing cash is a snapshot and is not added")
	var cash: Array=rows.filter(func(r): return r[7]=="closing_cash")
	check(cash[0][8]=="100.00" and cash[1][8]=="250.00" and cash[0][10]=="snapshot","closing cash is $100 then $250, marked snapshot")
	check(rows.all(func(r): return r.size()==Obs.HEADER.size() and r[0]=="2" and r[9]!=""),"every row carries the schema version and unit")
	# Every money row equals the statement figure it names, and the flows add to the closing balances.
	for week in 2:
		var report: Dictionary=Statements.week(m.s,week)
		for metric in Obs.METRICS:
			var row: Array=rows.filter(func(r): return r[4]=="week-%d" % (week+1) and r[7]==metric[0])[0]
			check(row[8]==Obs.money(Obs.pick(report,metric[1])),"%s matches the statement in week %d" % [metric[0],week+1])
	check(Obs.total(rows,"net_cash_flow")==Statements.week(m.s,1).cash_flow.closing,"net cash flow adds up to closing cash")
	check(Obs.total(rows,"profit")==Statements.week(m.s,1).balance.equity.retained,"profit adds up to retained profit")
	measures()
	var gap: Array=Obs.rows(m,"Acme","origin-1","campaign",0,3)
	var missing: Array=gap.filter(func(r): return r[4]=="week-3")
	check(missing.size()==each and missing.all(func(r): return r[8]=="" and r[11]!=""),"a period not yet happened is blank with a reason: "+str(missing[0]))
	check(Obs.money(-5)=="-0.05" and Obs.money(123456)=="1234.56" and Obs.money(0)=="0.00","numbers are locale-independent")
	var hostile: Array=Obs.rows(m,'=HYPERLINK("x")',"+1,\"quoted\"","@sum",0,0)
	check(hostile[0][2]=="'=HYPERLINK(\"x\")" and hostile[0][3]=="'+1,\"quoted\"" and hostile[0][1]=="'@sum","formula-like text is neutralised")
	var path: String=ProjectSettings.globalize_path("user://period-observations-test.csv")
	var file=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(Obs.csv_text(hostile))
	file.close()
	var read=FileAccess.open(path,FileAccess.READ)
	check(read.get_csv_line()==PackedStringArray(Obs.HEADER),"the header is the first line")
	var back: PackedStringArray=read.get_csv_line()
	check(back[3]=="'+1,\"quoted\"" and back[2]=="'=HYPERLINK(\"x\")" and back.size()==Obs.HEADER.size(),"commas and quotes survive a CSV round trip")
	read.close()
	print("Period observations: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: period observations, snapshot versus flow, blanks with reasons, quoting and formula protection.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
