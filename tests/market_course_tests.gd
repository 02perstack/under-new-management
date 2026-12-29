extends "res://tests/test_case.gd"

## Epic #1520: what a class market does beside its decisions. Studying a rival (#1736).
const Session=preload("res://game/sim/market_session.gd")
const Host=preload("res://game/market_host.gd")
const Page=preload("res://game/market_page.gd")
const Guess=preload("res://game/sim/market_guess.gd")
const L=preload("res://game/ui/localization.gd")
const ROUND=1

var folder: String="user://market_course_tests_%d" % Time.get_ticks_usec()

func run() -> void:
	L.install()
	study()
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
	check(again.history.size()==1 and look(again,code_of(again,0)).table.all(func(row): return row.orders!=null),"It plays on.")

## The page has no other source of words, so each one needs Spanish; and typed text never becomes markup.
func words() -> void:
	for word in Page.words(): check(L.has_spanish(word),"No Spanish for \"%s\"." % word)
	for sink in ["innerHTML","outerHTML","insertAdjacentHTML","document.write"]: check(not Page.PAGE.contains(sink),"No "+sink)
	var used=RegEx.create_from_string("w\\(\"((?:[^\"\\\\]|\\\\.)*)\"")
	for found in used.search_all(Page.PAGE): check(found.get_string(1) in Page.words(),"The page asks for a word it does not carry: "+found.get_string(1))
	check(Page.PAGE.contains("replace(/[\\u007f-\\uffff]/g, c => \"\\\\u\" +"),"A letter with an accent is sent as ASCII.")
