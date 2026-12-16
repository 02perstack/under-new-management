extends "res://tests/test_case.gd"
## Role days #466 #467 #468 #483 #489 #490 #495: each drafted paper case (Stage 56 UNM-SL-01/02/03, Stage 49
## UNM-XF-09, Stage 63 CP05/CP08) recomputes to the numbers in its issue comment, and each role plays its day on the
## real model through role_day.gd with its goals met and nothing claimed as reviewed. Draft, not reviewed.

const Cases=preload("res://game/sim/role_cases.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const ROLES={"warehouse_manager":"UNM-SL-01","maintenance_manager":"UNM-SL-03","quality_manager":"UNM-SL-02",
	"finance_controller":"UNM-XF-09","operations_director":"CP05","chief_financial_officer":"UNM-XF-09","board_director":"CP08"}

func run() -> void:
	# UNM-SL-01: A=[12,8,5], B=[18,12,5]; cut-offs B 30, A 45.
	check(Cases.despatch([[12,8,5],[18,12,5]])==[25,47],"SL-01 A first: A loads by 25, B by 47 (misses 30)")
	check(Cases.despatch([[18,12,5],[12,8,5]])==[35,43],"SL-01 B first: B loads by 35 (misses 30), A by 43")
	check(Cases.despatch([[12,12,5],[12,8,5]])==[29,37],"SL-01 temporary picker: B by 29, A by 37, both on time")
	var transfer: Array=Cases.despatch([[18,12,5],[12,8,5]])
	check(transfer[0]<=36 and transfer[1]>40,"SL-01 transfer: B-first meets B 36 but A 43 misses 40")
	check(Cases.despatch([[12,8,5],[18,12,5]])[1]>36,"SL-01 transfer: A-first B 47 misses 36")
	check(60-45==15,"SL-01 the $45 fee saves $15 only against a $60 late charge")
	# UNM-SL-03: Q due 75, P due 70.
	var p_first: Dictionary=Cases.maintenance(0,false,false)
	check(p_first.p_done==65 and p_first.q_done==95,"SL-03 P first: P 65, Q 95 (20 late)")
	var q_first: Dictionary=Cases.maintenance(0,true,false)
	check(q_first.q_done==50 and q_first.p_done==65,"SL-03 Q first: Q 50, P 65, both on time")
	var run_out: Dictionary=Cases.maintenance(0,true,true)
	check(run_out.p_done==40 and run_out.p_ready==65 and run_out.q_done==50,"SL-03 P runs its 8 out by 40, serviced 40-65")
	var late_spare: Dictionary=Cases.maintenance(25,true,true)
	check(late_spare.q_done==75 and late_spare.p_ready==70 and late_spare.p_done==40,"SL-03 transfer: Q spare at 25, Q exactly 75, P ready 70")
	check(Cases.maintenance(25,false,false).q_done==95,"SL-03 transfer: P first still leaves Q at 95")
	check(Cases.maintenance(26,true,true).q_done>75,"SL-03 one more minute and Q-first misses 75")
	check(80-(25+20)==35,"SL-03 technician busy 45 of 80 minutes, 35 left")
	# UNM-SL-02
	var held: Dictionary=Cases.trail(false,[],false)
	check(held.held==14 and held.eligible==6 and held.total==20,"SL-02 before proof: 14 held, 6 eligible, 20 reconciled")
	var traced: Dictionary=Cases.trail(false,[],true)
	check(traced.held==12 and traced.eligible==8 and traced.total==20,"SL-02 B's two R2 boards proven: 12 held, 8 eligible")
	var tested: Dictionary=Cases.trail(true,[3,4,7,12],true)
	check(tested.A==4 and tested.B==5 and tested.C==4 and tested.raw==3 and tested.rejected==4 and tested.held==0 and tested.total==20,"SL-02 after test: A4 B5 C4, raw 3, rejected 4")
	check(tested.short=={"A":2,"B":1,"C":0},"SL-02 A short 2, B short 1, C complete")
	check(Cases.trail(true,[3,4,7,12],false).held==6,"SL-02 an untraced mixed job stays held whatever the test says")
	# UNM-XF-09
	var bare: Dictionary=Cases.growth(0,0,0)
	check(bare.closes==[2000,-10000,-14000] and bare.low==-26000,"XF-09 unfunded: 2000/-10000/-14000, trough -26000")
	var equity: Dictionary=Cases.growth(28000,0,0)
	check(equity.closes==[30000,18000,14000] and equity.low==2000 and equity.ar==42000 and equity.assets==56000 and equity.equity==56000,"XF-09 equity: 30000/18000/14000, low 2000, AR 42000, assets 56000")
	check(equity.operating==-24000 and equity.financing==28000 and equity.profit==18000,"XF-09 equity: operating -24000, financing +28000")
	var loan: Dictionary=Cases.growth(0,28000,0)
	check(loan.closes[2]==13720 and loan.assets==55720 and loan.equity==27720 and loan.profit==17720 and loan.low==2000,"XF-09 loan: close 13720, assets 55720, equity 27720")
	check(loan.operating==-24280 and snappedf(loan.assets/28000.0,0.01)==1.99,"XF-09 loan: operating -24280, current ratio 1.99")
	var half: Dictionary=Cases.growth(0,0,50)
	check(half.closes==[8000,5000,7000] and half.low==1000 and half.ar==21000 and half.assets==28000,"XF-09 50% advance: 8000/5000/7000, low 1000 breaches 2000")
	check(Cases.least_advance(2000)==52,"XF-09 at least 51.85% advance, 52% in whole percent")
	var most: Dictionary=Cases.growth(0,0,52)
	check(most.closes==[8240,5600,7840] and most.low==2080 and most.ar==20160 and most.assets==28000,"XF-09 52% advance: 8240/5600/7840, low 2080, AR 20160")
	check(Cases.growth(28000,0,0,1).closes[2]==2000 and Cases.growth(0,28000,0,1).closes[2]==1720,"XF-09 a week's delay: equity closes 2000, loan 1720 (280 short)")
	# CP05
	var sites: Dictionary=Cases.sites(100,80,40,70,0)
	check(sites.short_a==20 and sites.group_percent==93.333 and sites.spare==10,"CP05 group 93.333% used yet A is 20 short")
	var moved: Dictionary=Cases.sites(100,80,40,70,20)
	check(moved.a_load==80 and moved.b_load==60 and moved.short_a==0,"CP05 moving 20 to B: A 80/80, B 60/70")
	check(Cases.late(25,10,20)==5 and 80-50==30,"CP05 due 25 is 5 late after transport; subcontract costs $30 more")
	# CP08
	var board: Dictionary=Cases.board(1600,1000,800,300)
	check(board.after_project==600 and board.after_commitments==-200 and board.shortfall==500,"CP08 600 then -200: 500 short of reserve")
	check(Cases.board(1600,1000,800,300,400).shortfall==100 and Cases.board(1600,1000,800,300,500).shortfall==0,"CP08 400 funding 100 short, 500 enough for the reserve")
	# The role days on the real model.
	var roles: Dictionary=RoleDay.roles()
	for id in ROLES:
		check(roles.has(id),id+" is in the role file")
		if not roles.has(id): continue
		check(str(roles[id].get("case",""))==ROLES[id] and Cases.CASES.has(ROLES[id]),id+" names its checked case")
		check(RoleDay.problems(id,roles[id]).is_empty(),id+" data is well formed")
		var day: Dictionary=RoleDay.run(id)
		check(day.valid,id+" runs and leaves a valid state")
		check(day.goals.all(func(g): return g.met),id+" meets its goals: "+str(day.counts))
		check(day.review==RoleDay.UNCHECKED and day.debrief.find("{")<0,id+" is unchecked and its debrief is filled")
		check(RoleDay.run(id,true).debrief!=day.debrief,id+" has a Spanish debrief")
		print(id,day.counts)
	if failures.is_empty():
		print("PASS: role cases %d checks: seven role days run on the one simulation and their drafted cases recompute." % checks)
		quit(0)
	else:
		print("FAIL: %d role case checks failed." % failures.size())
		quit(1)
