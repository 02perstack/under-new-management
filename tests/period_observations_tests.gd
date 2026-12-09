extends "res://tests/test_case.gd"
## #140 (ACC-792): period observations as CSV. Two periods of $100 and $150 external revenue sum to $250; closing cash is
## a snapshot and is never added; a period the journal does not cover is blank with a reason; text fields are quoted and
## formula-neutralised; numbers use a dot whatever the locale.
const Model=preload("res://game/sim/simulation.gd")
const Obs=preload("res://game/sim/period_observations.gd")
const Ledger=preload("res://game/sim/ledger.gd")

func sale(m, minute: int, cents: int, ref: String) -> void:
	check(Ledger.post_state(m.s,[{"account":"cash","debit_cents":cents},{"account":"revenue","credit_cents":cents}],{"minute":minute,"kind":"sale","ref":ref}).is_empty(),"posts "+ref)

func run() -> void:
	var m=Model.new()
	m.s.minute=2*Ledger.WEEK_MINUTES-50
	m.s[Ledger.KEY]=Ledger.empty()
	sale(m,100,10000,"w1")
	sale(m,Ledger.WEEK_MINUTES+100,15000,"w2")
	var rows: Array=Obs.rows(m,"Acme","origin-1","campaign",0,1)
	check(rows.size()==8 and rows[0][4]=="week-1" and rows[0][5]=="external_revenue" and rows[0][6]=="100.00" and rows[4][6]=="150.00","two periods of $100 and $150 external revenue")
	check(Obs.total(rows,"external_revenue")==25000,"the period sum is $250")
	check(Obs.total(rows,"closing_cash")==null,"closing cash is a snapshot and is not added")
	var cash: Array=rows.filter(func(r): return r[5]=="closing_cash")
	check(cash[0][6]=="100.00" and cash[1][6]=="250.00" and cash[0][8]=="snapshot","closing cash is $100 then $250, marked snapshot")
	check(rows.all(func(r): return r[0]=="1" and r[7]=="USD"),"every row carries the schema version and unit")
	var gap: Array=Obs.rows(m,"Acme","origin-1","campaign",0,3)
	var missing: Array=gap.filter(func(r): return r[4]=="week-3")
	check(missing.size()==4 and missing.all(func(r): return r[6]=="" and r[9]!=""),"a period not yet happened is blank with a reason: "+str(missing[0]))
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
	check(back[3]=="'+1,\"quoted\"" and back[2]=="'=HYPERLINK(\"x\")" and back.size()==10,"commas and quotes survive a CSV round trip")
	read.close()
	print("Period observations: %d checks, %d failures." % [checks,failures.size()])
	if failures.is_empty(): print("PASS: period observations, snapshot versus flow, blanks with reasons, quoting and formula protection.")
	else:
		for f in failures: printerr(f)
	quit(1 if not failures.is_empty() else 0)
