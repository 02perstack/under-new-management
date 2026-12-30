extends "res://tests/test_case.gd"

## Epic #1520: what a class market does beside its decisions. Studying a rival (#1736), the board of a firm (#1742)
## agreements between firms (#1739) a new rule in the middle
## of the market (#1745) and the worst round of the weakest firm played again (#1748).
const Session=preload("res://game/sim/market_session.gd")
const Host=preload("res://game/market_host.gd")
const Page=preload("res://game/market_page.gd")
const Guess=preload("res://game/sim/market_guess.gd")
const Rule=preload("res://game/sim/market_rule.gd")
const L=preload("res://game/ui/localization.gd")
const ROUND=1

var folder: String="user://market_course_tests_%d" % Time.get_ticks_usec()

func run() -> void:
	L.install()
	study()
	board()
	deals()
	rule()
	replay()
	older()
	words()
	if failures.is_empty(): print("PASS: market course %d checks" % checks)
	quit(0 if failures.is_empty() else 1)

func open(sub: String, teams: int=2, rivals: int=1): return Session.open(folder.path_join(sub),teams,rivals,0,ROUND)

func code_of(session, firm: int, role: String="sales") -> String:
	return session.codes.keys().filter(func(code): return session.codes[code]==[firm,role])[0]

func ask(session, code: String, action: String, body: Dictionary={}) -> Dictionary:
	return session.handle({"code":code,"action":action}.merged(body))

func look(session, code: String) -> Dictionary: return ask(session,code,"view")

func decide(session, firm: int, role: String, changes: Dictionary) -> Dictionary:
	return ask(session,code_of(session,firm,role),"decide",{"id":"%s%d%s" % [role,session.rounds,session.revisions[firm]],"round":session.rounds+1,"revision":session.revisions[firm],"changes":changes})

func play(session) -> void:
	check(ask(session,session.host_code,"run",{"round":session.rounds+1}).ok,"round %d starts" % (session.rounds+1))
	while not session.running.is_empty(): session.step()

## The course book as it is on disk and in memory, to show that a refusal leaves it alone.
func book(session) -> String: return var_to_str([session.course,session.drafts,session.rounds])

func study() -> void:
	var class_market=open("study")
	var host: String=class_market.host_code
	var one: String=code_of(class_market,0)
	var two: String=code_of(class_market,1,"operations")
	check(look(class_market,one).table==look(class_market,two).table and look(class_market,one).table.all(func(row): return Guess.RESULTS.filter(func(fact): return fact in ["price","profit","cash"]).all(func(fact): return row[fact]!=null)),"Until the instructor chooses, every result is public, as before.")
	check(look(class_market,one).study.rival==2 and look(class_market,two).study.rival==3,"Each team studies the next firm.")
	var before: String=book(class_market)
	for bad in [["facts",{"facts":["price","codes"]}],["facts",{"facts":"price"}],["facts",{"facts":["price","price"]}],["end",{}]]:
		check(not ask(class_market,host,bad[0],bad[1]).ok,"The instructor's wrong entry is refused: "+str(bad))
	for bad in [{},{"aim":0},{"aim":9,"text":"x"},{"aim":0,"text":"  "},{"aim":0,"text":"x".repeat(201)},{"aim":0,"text":"a\nb"},{"aim":0.5,"text":"x"},{"aim":0,"text":["x"]}]:
		check(not ask(class_market,one,"guess",bad).ok and not ask(class_market,one,"aim",bad).ok,"A guess without an aim and a reason is refused: "+str(bad))
	check(not ask(class_market,one,"facts",{"facts":[]}).ok and not ask(class_market,one,"end").ok and book(class_market)==before,"A team cannot do the instructor's part, and refusals change nothing.")
	# Which facts are public.
	check(ask(class_market,host,"facts",{"facts":["advert","price","machines"]}).ok,"The instructor chooses what is public.")
	check(decide(class_market,0,"sales",{"price":800,"advert":3}).ok and decide(class_market,1,"operations",{"fixture":true}).ok and not decide(class_market,0,"sales",{"advert":9}).ok,"An advert is a choice of sales.")
	check(ask(class_market,one,"aim",{"aim":0,"text":"Cheap and many"}).ok and ask(class_market,two,"aim",{"aim":1,"text":"Fewer, better"}).ok,"Each team keeps its aim.")
	check(ask(class_market,one,"guess",{"aim":0,"text":"First thought"}).ok and ask(class_market,one,"guess",{"aim":4,"text":"It bought a fixture. Él sabe por qué."}).ok,"A guess can be written again before the round.")
	check(look(class_market,host).guessed==[1],"The instructor sees which guess is still missing.")
	play(class_market)
	var rows: Array=look(class_market,one).table
	check(rows.map(func(row): return row.firm)==[1,2,3] and rows.all(func(row): return row.rank==0),"Without profits there is no rank, and the order does not give it away.")
	check(rows[0].profit!=null and rows[0].cash!=null and rows[0].advert==3,"A team sees all of its own firm.")
	check(rows[1].price!=null and rows[1].machines==1 and rows[1].advert==0 and Guess.FACTS.filter(func(fact): return rows[1][fact]!=null)==["price","advert","machines"],"Of a rival it sees the public facts only: "+str(rows[1]))
	check(rows[2].advert==1,"A computer rival advertises what its policy does.")
	check(look(class_market,host).table.all(func(row): return row.profit!=null),"The instructor sees everything.")
	for secret in ["Fewer, better","\"reveal\": [{"]:
		check(not var_to_str(look(class_market,one)).contains(secret),"A rival's aim is not in what a team gets before the end.")
	check(ask(class_market,two,"guess",{"aim":0,"text":"It asks the least"}).ok and ask(class_market,one,"guess",{"aim":1,"text":"It asks more now"}).ok,"A new round asks for a new guess.")
	class_market=Session.open(folder.path_join("study"))
	check(look(class_market,one).study.guesses.map(func(row): return row.round)==[1,2] and look(class_market,one).facts==["price","advert","machines"],"Guesses and public facts are still there after a restart.")
	ask(class_market,host,"run",{"round":2})
	check(not ask(class_market,one,"guess",{"aim":1,"text":"late"}).ok,"No guess lands while the round runs.")
	while not class_market.running.is_empty(): class_market.step()
	# The end shows what everybody was trying to do.
	check(ask(class_market,host,"end").ok,"The instructor ends the market.")
	var told: Array=look(class_market,one).reveal
	check(told.size()==3 and told[1].aims==[{"round":1,"aim":1,"text":"Fewer, better"}] and told[2].computer and told[2].aims[0].aim==Guess.POLICY_AIM["price cutter"],"The end shows every firm's own aim, and the policy of a computer rival.")
	check(told[1].guesses.map(func(row): return [row.by,row.round,row.right])==[[1,1,false],[1,2,true]] and told[2].guesses[0].right,"Each guess stands beside the aim: "+str(told[1].guesses))
	check(told[1].prices.size()==2 and look(class_market,one).table.all(func(row): return row.profit!=null),"The figures are open then too.")
	check(not ask(class_market,host,"run",{"round":3}).ok and not ask(class_market,one,"aim",{"aim":1,"text":"x"}).ok and not decide(class_market,0,"sales",{"price":700}).ok,"Nothing is played or written after the end.")
	check(not Session.open(folder.path_join("study")).start_round(3).ok,"It is still over after a restart.")

func seat(session, firm: int, number: int) -> String:
	return session.course.seats.keys().filter(func(code): return session.course.seats[code]==[firm,number])[0]

func board() -> void:
	var market=open("board")
	var host: String=market.host_code
	var one: String=code_of(market,0)
	check(not ask(market,host,"board").ok,"A board needs a result to ask about.")
	check(decide(market,0,"sales",{"price":850}).ok,"The first plan.")
	play(market)
	market.course.facts=["price"]
	market.last.firms[0].merge({"on_time":0.42,"orders":20,"sales":9},true)
	market.history[0].firms[0].profit=-3000.0
	decide(market,0,"sales",{"price":700})
	check(not ask(market,one,"board").ok and ask(market,host,"board").ok and not ask(market,host,"board").ok,"The instructor opens the meetings, once.")
	var a: String=seat(market,0,0)
	var b: String=seat(market,0,1)
	check(market.course.seats.size()==6 and look(market,host).seats.size()==6 and not var_to_str(look(market,one)).contains(a),"Every team's board has three seats, and the team does not get their codes.")
	var asked: Array=look(market,a).board.room.questions
	check(asked[0]=={"text":market.Board.QUESTIONS.late,"values":[{"percent":0.42}]} and asked[1].values==[{"money":3000.0}] and asked[2].values==[20,9],"The questions come from the firm's own result, the hardest first: "+str(asked))
	check(asked.all(func(row): return row.text!=market.Board.QUESTIONS.best),"No question gives away a fact that is not public.")
	market.course.facts=["price","profit"]
	check(market.Board.questions(market,0).any(func(row): return row.text==market.Board.QUESTIONS.best),"A rival's profit is asked about once it is public.")
	var before: String=book(market)
	for bad in [["ask",{"question":99}],["ask",{"text":""}],["ask",{"text":"x".repeat(201)}],["vote",{"yes":true}],["decide",{}],["run",{"round":2}]]:
		check(not ask(market,a,bad[0],bad[1]).ok,"A seat's wrong request is refused: "+str(bad))
	check(not ask(market,one,"answer",{"text":"Nobody asked"}).ok and not ask(market,one,"vote",{"yes":true}).ok and book(market)==before,"A team cannot vote for itself or answer before a question, and refusals change nothing.")
	check(ask(market,a,"ask",{"question":0}).ok and not ask(market,a,"ask",{"question":0}).ok and ask(market,b,"ask",{"text":"Who decided this?"}).ok,"The board takes a question from the list or asks its own, each once.")
	check(ask(market,one,"answer",{"text":"We want volume first."}).ok and look(market,a).board.room.answer=="We want volume first.","The team answers.")
	# A real vote: refused and not changed, the plan is not carried out.
	check(ask(market,a,"vote",{"yes":true}).ok and ask(market,a,"vote",{"yes":false}).ok and look(market,one).board.room.votes=={"yes":0,"no":1},"A seat has one vote and can change it.")
	ask(market,b,"vote",{"yes":true})
	check(market.course.board[0].refused.is_empty(),"A tie does not refuse a plan.")
	ask(market,b,"vote",{"yes":false})
	decide(market,0,"operations",{"upgrade":0})
	decide(market,0,"operations",{"upgrade":-1})
	market=Session.open(folder.path_join("board"))
	var spent=func(firm: int) -> float: return float(market.market.firms[firm].model.s.finance.expenses)
	var was: float=spent.call(0)
	ask(market,host,"run",{"round":2})
	check(market.drafts[0].price==850 and is_equal_approx(spent.call(0)-was,market.Board.ADVISER),"A refused plan that comes back unchanged falls back to the last one, and the adviser is paid.")
	while not market.running.is_empty(): market.step()
	check(market.market.firms[0].price==850,"The round is played with it.")
	var line: Dictionary=look(market,one).board.minutes[0]
	check(line.result=="overruled" and line.before.price==700 and line.after.price==850 and line.no==2 and line.asked.size()==2 and line.answer=="We want volume first.","The minutes keep the questions, the answer, the vote and both plans: "+str(line))
	check(look(market,host).minutes.size()==2 and look(market,code_of(market,1)).board.minutes.all(func(row): return row.firm==2 and row.result=="none"),"The instructor reads all minutes, a team its own.")
	# Refused and changed: the new plan is played, and nobody pays.
	check(ask(market,host,"board").ok and market.course.seats.has(a),"The next meeting has the same seats.")
	ask(market,a,"ask",{"question":0})
	ask(market,one,"answer",{"text":"We change it."})
	for code in [a,b]: ask(market,code,"vote",{"yes":false})
	decide(market,0,"sales",{"price":990})
	was=spent.call(0)
	ask(market,host,"run",{"round":3})
	check(market.drafts[0].price==990 and is_equal_approx(spent.call(0),was) and market.course.minutes[2].result=="changed","A plan changed after the refusal is played as it is.")
	while not market.running.is_empty(): market.step()
	check(ask(market,host,"end").ok and not ask(market,host,"board").ok,"No board meets after the end.")

func deal_of(session, firm: int) -> Dictionary: return look(session,code_of(session,firm)).deals.back()

func steel(session, firm: int) -> int: return session.market.firms[firm].model.material_quote(0,0)

func paid(session, firm: int) -> float: return float(session.market.firms[firm].model.s.finance.expenses)

func deals() -> void:
	var market=open("deals",3,1)
	var codes: Array=range(3).map(func(firm): return code_of(market,firm))
	var before: String=book(market)
	for bad in [{"kind":0,"to":1,"text":"with myself"},{"kind":3,"to":2,"text":"x"},{"kind":0,"to":5,"text":"x"},{"kind":0,"to":2},{"kind":0,"to":2,"text":" "}]:
		check(not ask(market,codes[0],"offer",bad).ok,"A wrong offer is refused: "+str(bad))
	check(not ask(market,codes[0],"reply",{"id":1,"yes":true,"text":"x"}).ok and not ask(market,codes[0],"leave",{"id":1,"leave":true}).ok and book(market)==before,"There is nothing to answer or to leave yet.")
	# Shared cost: steel. Both write a promise.
	check(ask(market,codes[0],"offer",{"kind":0,"to":2,"text":"We order every Monday."}).ok and not ask(market,codes[0],"offer",{"kind":0,"to":3,"text":"And you?"}).ok,"One agreement of a kind at a time.")
	check(not ask(market,codes[0],"reply",{"id":1,"yes":true,"text":"I accept my own offer"}).ok and not ask(market,codes[2],"reply",{"id":1,"yes":true,"text":"Not mine"}).ok and not ask(market,codes[1],"reply",{"id":1,"yes":true}).ok,"Only the other firm answers, and it promises something too.")
	check(ask(market,codes[1],"reply",{"id":1,"yes":true,"text":"We stay with Standard."}).ok and deal_of(market,1).texts==["We order every Monday.","We stay with Standard."],"Both promises are recorded.")
	check(look(market,codes[2]).deals.is_empty(),"A third firm does not see the agreement.")
	var list_price: int=steel(market,2)
	ask(market,market.host_code,"run",{"round":1})
	check(steel(market,0)*10==list_price*9 and steel(market,1)==steel(market,0) and steel(market,2)==list_price,"Both pay 10% less for steel, and nobody else does.")
	while not market.running.is_empty(): market.step()
	check(steel(market,0)==list_price and deal_of(market,0).left==1 and deal_of(market,0).state=="running","It holds for a second round, agreed anew each time.")
	# Broken without a word.
	check(ask(market,codes[1],"leave",{"id":1,"leave":true}).ok and deal_of(market,1).leaving==[2] and deal_of(market,0).leaving==[] and look(market,market.host_code).deals[0].leaving==[2],"Who leaves is told to the instructor, not to the partner.")
	market=Session.open(folder.path_join("deals"))
	ask(market,market.host_code,"run",{"round":2})
	check(steel(market,1)==list_price and steel(market,0)*10==list_price*11,"The firm that stays pays more for that round.")
	while not market.running.is_empty(): market.step()
	check(deal_of(market,0).state=="broken" and deal_of(market,0).broke==[2] and look(market,codes[2]).records[1]=={"firm":2,"kept":0,"broken":1,"deposit":5000},"Afterwards everybody can see who broke an agreement.")
	# The market remembers: other terms for the next offers.
	ask(market,codes[1],"offer",{"kind":1,"to":4,"text":"We pay."})
	check(deal_of(market,1).state=="refused","No computer rival agrees with a firm that broke its word.")
	ask(market,codes[0],"offer",{"kind":1,"to":4,"text":"We pay."})
	check(deal_of(market,0).state=="agreed","It agrees with one that did not.")
	ask(market,codes[1],"offer",{"kind":0,"to":3,"text":"This time we stay."})
	ask(market,codes[2],"reply",{"id":4,"yes":true,"text":"We will see."})
	# Shared customers: firm 1 is late with everything, so customers leave it.
	for job in market.market.firms[0].model.s.jobs: job.due=1
	var was: Array=[paid(market,0),paid(market,1),paid(market,3)]
	ask(market,market.host_code,"run",{"round":3})
	check(is_equal_approx(paid(market,1)-was[1],5000.0),"The firm that broke an agreement puts down its deposit.")
	while not market.running.is_empty(): market.step()
	var shared: Dictionary=deal_of(market,0)
	check(shared.sent[0]>0 and shared.money[0]>0 and shared.money[1]==-shared.money[0] and market.last.firms[3].orders>=shared.sent[0],"The customers it loses go to the partner, who pays for them: "+str(shared))
	check(market.last.firms.reduce(func(sum,row): return sum+row.orders,0)<=market.last.demand,"No order is counted twice.")
	check(ask(market,codes[0],"offer",{"kind":2,"to":3,"text":"A press each."}).ok and ask(market,codes[2],"reply",{"id":5,"yes":true,"text":"Agreed."}).ok,"The third kind: machines.")
	decide(market,0,"operations",{"upgrade":0})
	decide(market,2,"operations",{"upgrade":0})
	var cost: int=market.market.firms[2].model.equipment_upgrade_cost(market.market.firms[2].model.s.stations[0])
	set_cash(market.market.firms[0].model,60000.0)
	set_cash(market.market.firms[2].model,60000.0)
	play(market)
	check(deal_of(market,2).state=="kept" and deal_of(market,2).money==[roundi(cost*0.15),roundi(cost*0.15)],"Both bought, and each gets part of its price back: "+str(deal_of(market,2)))
	var kept: Dictionary=look(market,market.host_code).deals[3]
	check(kept.state=="kept" and kept.deposit==[5000,0] and look(market,codes[0]).records[1]=={"firm":2,"kept":1,"broken":1,"deposit":5000},"The agreement is kept, and the record shows that as well.")
	check(ask(market,codes[0],"offer",{"kind":2,"to":3,"text":"Once more."}).ok and ask(market,codes[2],"reply",{"id":6,"yes":true,"text":"Yes."}).ok,"Offered again.")
	# The first machine that is free now.
	check(look(market,codes[2]).upgrades.any(func(row): return decide(market,2,"operations",{"upgrade":row.station}).ok),"Firm 3 buys its machine.")
	play(market)
	check(deal_of(market,2).state=="broken" and deal_of(market,2).broke==[1] and deal_of(market,2).money==[0,0],"A firm that promised to buy and did not has broken the agreement, and nobody gets money back: "+str(deal_of(market,2)))
	check(market.market.outside.is_empty() and market.market.firms.all(func(firm): return firm.model.Ledger.valid_state(firm.model.s)),"The books still balance.")

func rule() -> void:
	var market=open("rule",3,1)
	var host: String=market.host_code
	var before: String=book(market)
	for bad in [{},{"id":0,"starts":2},{"id":3,"starts":3},{"id":0,"starts":3.5}]: check(not ask(market,host,"rule",bad).ok,"A rule without a fair notice is refused: "+str(bad))
	check(not ask(market,code_of(market,0),"rule",{"id":1,"starts":3}).ok and look(market,code_of(market,0)).rule.is_empty() and not decide(market,0,"operations",{"ready":"equip"}).ok and book(market)==before,"A team sees nothing and can prepare for nothing yet.")
	check(ask(market,host,"rule",{"id":1,"starts":3}).ok and not ask(market,host,"rule",{"id":2,"starts":5}).ok,"The instructor brings one rule.")
	for firm in 3: set_cash(market.market.firms[firm].model,60000.0)
	# The signs: a story, no name and no certainty.
	var seen: Dictionary=look(market,code_of(market,0)).rule
	check(seen.phase=="sign" and seen.name.is_empty() and seen.text==Rule.RULES[1].sign and seen.cost<seen.later,"Two rounds before, there are only signs, and getting ready is cheap.")
	check(not decide(market,0,"operations",{"ready":"paper"}).ok and not decide(market,0,"operations",{"ready":"magic"}).ok and not decide(market,0,"sales",{"ready":"equip"}).ok,"Papers for an unpublished rule, other words and other roles are refused.")
	check(decide(market,0,"operations",{"ready":"equip"}).ok,"One firm watches the signs.")
	play(market)
	check(market.market.firms[0].rule.spent==Rule.EQUIP.sign and market.drafts[0].ready=="" and not decide(market,0,"operations",{"ready":"equip"}).ok,"It is ready, once.")
	seen=look(market,code_of(market,1)).rule
	check(seen.phase=="notice" and seen.name==Rule.RULES[1].name and seen.cost==Rule.EQUIP.notice and seen.starts==3 and seen.way.is_empty(),"One round before, the rule is published with its date.")
	check(decide(market,1,"operations",{"ready":"paper"}).ok,"Another firm buys papers.")
	play(market)
	market=Session.open(folder.path_join("rule"))
	check(market.market.firms[0].rule.way=="equip" and look(market,code_of(market,2)).rule.phase=="force" and look(market,host).rule_table.is_empty(),"After a restart the rule is there, and who prepared.")
	var spent: float=paid(market,2)
	ask(market,host,"run",{"round":3})
	check([0,1,2].map(func(firm): return Rule.pull(market.market,firm,Rule.RULES[1].market))==[Rule.READY_PULL,1.0,1.0] and Rule.pull(market.market,0,1)==1.0,"Buyers under the rule prefer the firm that is equipped for it.")
	while not market.running.is_empty(): market.step()
	var rows: Array=look(market,host).rule_table
	check(rows.map(func(row): return [row.way,row.when])==[["equip","sign"],["paper","notice"],["",""],["",""]],"Prepared and surprised firms stand side by side: "+str(rows))
	check(rows[0].charged==0 and rows[1].charged==Rule.PAPER*rows[1].orders and rows[2].charged==Rule.PENALTY*rows[2].orders and rows[3].charged==Rule.PENALTY*rows[3].orders and rows[2].orders>0,"Papers and penalties follow the orders.")
	check(paid(market,2)-spent>=rows[2].charged and look(market,code_of(market,0)).rule_table.is_empty(),"The penalty is paid, and rivals do not read each other's books.")
	# Every delivered order is charged once: the orders of the covered market, and no others.
	check(rows[2].orders==market.market.firms[2].model.s.jobs.filter(func(job): return job.get("market",-1)==0 and job.status=="Delivered" and job.finished>2*Session.Model.SHIFT_LENGTH).size(),"Only orders delivered under the rule count.")
	check(decide(market,1,"operations",{"ready":"equip"}).ok and not decide(market,1,"operations",{"ready":"paper"}).ok,"Papers can be replaced by equipment.")
	check(decide(market,2,"sales",{"markets":[1]}).ok,"A firm can stop serving the customers under the rule.")
	play(market)
	rows=look(market,host).rule_table
	check(rows[2].way=="left" and rows[1].way=="equip" and rows[1].spent==Rule.EQUIP.force and rows[1].when=="notice","Each way is told apart.")
	ask(market,host,"end")
	check(look(market,code_of(market,0)).rule_table==look(market,host).rule_table,"At the end everybody can compare.")

func replay() -> void:
	var market=open("replay",3,1)
	var host: String=market.host_code
	var codes: Array=range(3).map(func(firm): return code_of(market,firm))
	ask(market,host,"rule",{"id":0,"starts":3})
	for firm in 3: set_cash(market.market.firms[firm].model,60000.0)
	decide(market,0,"sales",{"price":820})
	decide(market,2,"operations",{"ready":"equip"})
	play(market)
	decide(market,0,"operations",{"fixture":true})
	decide(market,2,"sales",{"price":1000})
	play(market)
	play(market)
	check([0,1,2].all(func(at): return FileAccess.file_exists(folder.path_join("replay/round-%d.save" % at))),"Every firm is kept at the start of every round.")
	check(not ask(market,host,"replay",{"team":1}).ok,"The market has to end first.")
	ask(market,host,"end")
	# Which firm was worst must not depend on luck here: firm 2 lost money, most of it in round 2.
	for at in 3: market.history[at].firms[1].profit=[-10.0,-90000.0,-20.0][at]
	market.save_market()
	var ended: String=var_to_str([market.history,market.market.report,market.market.firms.map(func(firm): return firm.model.s)])
	for bad in [{},{"team":2},{"team":4},{"team":0}]: check(not ask(market,host,"replay",bad).ok,"The replay goes to another team: "+str(bad))
	check(not ask(market,codes[0],"replay",{"team":1}).ok and market.replay==null,"A team cannot open it.")
	check(ask(market,host,"replay",{"team":1}).ok and not ask(market,host,"replay",{"team":3}).ok,"The instructor hands the weakest firm to one other team.")
	var seen: Dictionary=look(market,codes[0])
	check(seen.firm==2 and seen.round==2 and seen.replay.from==2 and seen.replay.to==3 and seen.draft.price==900 and not seen.ended,"That team now runs the weakest firm at the start of its worst round.")
	check(look(market,codes[1]).ended and look(market,codes[1]).firm==2 and look(market,codes[1]).replay.by==1,"The others watch; their own market stays ended.")
	check(not ask(market,codes[0],"guess",{"aim":0,"text":"x"}).ok and not ask(market,codes[1],"decide",{"id":"z","round":2,"revision":0,"changes":{"price":1}}).ok,"Only the new team decides, and it only decides.")
	# The others do what they did: with the same decisions for firm 2 the round is the same again.
	var twin=Session.open(folder.path_join("replay"))
	check(twin.replaying() and look(twin,codes[0]).round==2,"The replay is still open after a restart of the host.")
	var send=func(session,changes: Dictionary) -> bool:
		return ask(session,codes[0],"decide",{"id":str(session.replay.revisions[1])+str(session.replay.rounds),"round":session.replay.rounds+1,"revision":session.replay.revisions[1],"changes":changes}).ok
	for at in [2,3]:
		check(ask(twin,host,"run",{"round":at}).ok,"The instructor runs round %d again." % at)
		while not twin.replay.running.is_empty(): twin.step()
	check(var_to_str(twin.replay.market.firms.map(func(firm): return [firm.model.s,firm.price,firm.get("rule",{})]))==var_to_str(market.market.firms.map(func(firm): return [firm.model.s,firm.price,firm.get("rule",{})])),"Played with the same decisions, the replay ends exactly where the first history did.")
	check(look(twin,host).replay.done and look(twin,codes[0]).ended,"Then the replay is over and the team is back with its own market.")
	# Another decision, another history.
	market=Session.open(folder.path_join("replay"))
	check(not ask(market,host,"run",{"round":4}).ok and market.course.replay.number==1,"The finished replay is kept.")
	check(ask(market,host,"replay",{"team":3}).ok and market.course.replay.number==2,"Another team can try as well.")
	codes[0]=codes[2]
	check(send.call(market,{"price":1100}),"It asks a higher price.")
	for at in [2,3]:
		ask(market,host,"run",{"round":at})
		while not market.replay.running.is_empty(): market.step()
	var rows: Array=look(market,host).replay.compare
	check(rows.map(func(row): return row.round)==[2,3] and rows[0].first.profit==-90000.0 and rows[0].second.price==1100 and rows[1].second!=null and rows[0].second.orders!=rows[0].first.orders,"Both histories stand side by side, round by round: "+str(rows[0]))
	check(var_to_str([market.history,market.market.report,market.market.firms.map(func(firm): return firm.model.s)])==ended,"The first history is not touched.")

## A session saved before the course book existed: no such keys in either file.
func older() -> void:
	var session=open("older")
	play(session)
	for name in ["market.save","desk.save"]:
		var saved: Dictionary=Session.read(folder.path_join("older").path_join(name))
		for key in ["course","history"]: saved.erase(key)
		for draft in saved.get("drafts",[]): draft.erase("advert")
		session.write(name,saved)
	var again=Session.open(folder.path_join("older"))
	check(not again is String and again.rounds==1 and look(again,code_of(again,0)).table.size()==3,"A class saved before #1520 opens as it was.")
	play(again)
	ask(again,again.host_code,"end")
	check(ask(again,again.host_code,"replay",{"team":2}).ok==(again.Replay.worst(again.history,[0]).firm!=1),"Its new rounds can be played again.")
	check(again.history.size()==1 and look(again,code_of(again,0)).table.all(func(row): return row.orders!=null),"It plays on.")

## The page has no other source of words, so each one needs Spanish; and typed text never becomes markup.
func words() -> void:
	for word in Page.words(): check(L.has_spanish(word),"No Spanish for \"%s\"." % word)
	for sink in ["innerHTML","outerHTML","insertAdjacentHTML","document.write"]: check(not Page.PAGE.contains(sink),"No "+sink)
	var used=RegEx.create_from_string("w\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
	for found in used.search_all(Page.PAGE): check(found.get_string(1) in Page.words(),"The page asks for a word it does not carry: "+found.get_string(1))
	check(Page.PAGE.contains("replace(/[\\u007f-\\uffff]/g, c => \"\\\\u\" +"),"A letter with an accent is sent as ASCII.")
