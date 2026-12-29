extends RefCounted
## #1742: other students are the board of a firm in the class market. The instructor opens a meeting between two rounds.
## The game writes short questions from the firm's own results; the board picks some or asks its own, the team answers,
## and the board votes. The vote binds: a plan that is refused and not changed is not carried out. Every meeting leaves
## one line in the minutes. State: market_session.gd's `course`: seats, board (the open meeting), minutes, played.

const Guess=preload("res://game/sim/market_guess.gd")
const Standings=preload("res://game/sim/market_standings.gd")
const SEATS=3
const MAX_ASKED=3
const MAX_ANSWER=300
## What a firm pays an outside adviser when it holds on to a plan that its board refused, so that a vote also costs a
## firm whose plan was to do nothing.
const ADVISER=3000
const PLAN=["price","markets","supplier","fixture","upgrade","ready"]
const QUESTIONS={
	"late":"Only %s of your orders were on time. What will you do differently?",
	"loss":"You lost %s in one round. How long can the firm pay for that?",
	"promises":"You won %s orders and delivered %s. Why sell what you cannot make?",
	"fall":"You earned %s, and %s the round before. What went wrong?",
	"best":"Firm %s earned %s and you earned %s. What does it do that you do not?",
	"cheap":"You ask %s and the others ask %s on average. What does a customer get from you besides a low price?",
	"dear":"You ask %s and the others ask %s on average. Why should a customer pay more?",
	"safe":"Your plan changes nothing. Is that a choice, or are you waiting for somebody else to move?",
	"cash":"You hold %s in cash. What is it waiting for?"}
const RESULTS={"none":"The board did not vote.","yes":"The board agreed.","changed":"The board refused, and the team changed its plan.","overruled":"The board refused and the plan stayed the same, so the firm played its last plan again and paid %s for an adviser."}

static func words() -> Array: return QUESTIONS.values()+RESULTS.values()

static func plan(session, firm: int) -> Dictionary:
	var draft: Dictionary=session.drafts[firm]
	var made: Dictionary={}
	for field in PLAN: made[field]=draft.get(field,"")
	var model=session.market.firms[firm].model
	made.machine="" if draft.upgrade<0 else model.station_name(model.s.stations[draft.upgrade])
	return made.duplicate(true)

## The questions the last round gives reason for, the hardest first. A question names another firm's figure only when the
## instructor made that fact public.
static func questions(session, firm: int) -> Array:
	var rows: Array=session.last.firms
	var mine: Dictionary=rows[firm]
	var public: Array=Guess.facts(session)
	var found: Array=[]
	var add=func(id: String, values: Array=[]) -> void: found.append({"text":QUESTIONS[id],"values":values})
	var mean: float=0.0
	for i in rows.size(): if i!=firm: mean+=float(session.market.firms[i].price)/(rows.size()-1)
	var price: int=session.market.firms[firm].price
	var past: Array=session.history.map(func(entry): return float(entry.firms[firm].profit))
	if mine.on_time!=null and mine.on_time<session.Market.EXPECTED_RATE: add.call("late",[{"percent":mine.on_time}])
	if not past.is_empty() and past.back()<0: add.call("loss",[{"money":-past.back()}])
	if mine.orders>mine.sales*1.1: add.call("promises",[mine.orders,mine.sales])
	if past.size()>1 and past[-1]>=0 and past[-1]<past[-2]*0.9: add.call("fall",[{"money":past[-1]},{"money":past[-2]}])
	if "profit" in public and not past.is_empty():
		var profits: Array=session.history.back().firms.map(func(row): return float(row.profit))
		var best: int=profits.find(profits.max())
		if best!=firm: add.call("best",[best+1,{"money":profits[best]},{"money":past.back()}])
	if "price" in public and price<mean*0.95: add.call("cheap",[{"money":price},{"money":mean}])
	if "price" in public and price>mean*1.05: add.call("dear",[{"money":price},{"money":mean}])
	var played: Dictionary=session.course.get("played",{}).get(firm,{})
	if not played.is_empty() and played.keys().all(func(field): return played[field]==session.drafts[firm][field]) and not session.drafts[firm].fixture and session.drafts[firm].upgrade<0 and session.drafts[firm].get("ready","").is_empty(): add.call("safe")
	add.call("cash",[{"money":mine.cash}])
	return found

## The instructor opens the meeting of every team's board. The seats keep their codes for the whole market.
static func open(session) -> String:
	if session.course.has("ended"): return "This market has ended."
	if session.rounds<1 or session.last.is_empty(): return "Run a round first."
	if session.course.has("board"): return "The board is meeting already."
	if not session.course.has("seats"):
		session.course.seats={}
		for firm in range(session.teams):
			for seat in range(SEATS): session.course.seats[session.new_code(5)]=[firm,seat]
	session.course.board={}
	for firm in range(session.teams):
		session.course.board[firm]={"questions":questions(session,firm),"asked":[],"answer":"","votes":{},"before":plan(session,firm),"refused":{}}
	return ""

static func meeting(session, firm: int) -> Dictionary: return session.course.get("board",{}).get(firm,{})

static func tally(room: Dictionary) -> Dictionary:
	var yes: int=room.votes.values().count(true)
	return {"yes":yes,"no":room.votes.size()-yes}

## A seat asks one of the questions, or its own.
static func ask(session, firm: int, request: Dictionary) -> String:
	var room: Dictionary=meeting(session,firm)
	if room.is_empty(): return "The board is not meeting now."
	if room.asked.size()>=MAX_ASKED: return "The board has asked its three questions."
	var question: Dictionary
	if request.has("text"):
		var text=Guess.typed(request.text)
		if text==null: return "A question is 1 to 200 characters."
		question={"own":text}
	else:
		if not session.Units.whole(request.get("question"),0,room.questions.size()-1): return "That value is not allowed."
		question=room.questions[int(request.question)]
	if question in room.asked: return "The board has asked that already."
	room.asked.append(question)
	return ""

static func answer(session, firm: int, request: Dictionary) -> String:
	var room: Dictionary=meeting(session,firm)
	if room.is_empty(): return "The board is not meeting now."
	if room.asked.is_empty(): return "The board has not asked anything yet."
	var text=Guess.typed(request.get("text"),MAX_ANSWER)
	if text==null: return "An answer is 1 to 300 characters."
	room.answer=text
	return ""

## One vote for each seat, which it can change until the round starts. A refusal remembers the plan it was about.
static func vote(session, firm: int, seat: int, request: Dictionary) -> String:
	var room: Dictionary=meeting(session,firm)
	if room.is_empty(): return "The board is not meeting now."
	if room.answer.is_empty(): return "Wait for the team's answer before you vote."
	if not request.get("yes") is bool: return "That value is not allowed."
	room.votes[seat]=request.yes
	var votes: Dictionary=tally(room)
	if votes.no<=votes.yes: room.refused={}
	elif room.refused.is_empty(): room.refused=plan(session,firm)
	return ""

## The round starts: the votes take effect and the meeting goes into the minutes.
static func close(session) -> void:
	for firm in session.course.get("board",{}):
		var room: Dictionary=meeting(session,firm)
		var now: Dictionary=plan(session,firm)
		var result: String="none" if room.votes.is_empty() else "yes"
		if not room.refused.is_empty(): result="overruled" if room.refused==now else "changed"
		if result=="overruled":
			session.drafts[firm].merge(session.course.get("played",{}).get(firm,{}),true)
			session.drafts[firm].merge({"fixture":false,"upgrade":-1,"ready":""},true)
			session.market.firms[firm].model.spend(ADVISER,"upkeep")
		if not session.course.has("minutes"): session.course.minutes=[]
		session.course.minutes.append(tally(room).merged({"round":session.rounds+1,"firm":firm+1,"asked":room.asked,"answer":room.answer,
			"result":result,"said":RESULTS[result],"before":room.before,"after":plan(session,firm)}))
	session.course.erase("board")

## What the firm just played, which is what a refused plan falls back to.
static func remember(session) -> void:
	session.course.played={}
	for firm in range(session.teams): session.course.played[firm]={"price":session.drafts[firm].price,"markets":session.drafts[firm].markets.duplicate(),"supplier":session.drafts[firm].supplier}

static func view(session, firm: int, seat: int=-1) -> Dictionary:
	var room: Dictionary=meeting(session,firm)
	var shown: Dictionary={"minutes":session.course.get("minutes",[]).filter(func(row): return row.firm==firm+1)}
	if not room.is_empty(): shown.room={"asked":room.asked,"answer":room.answer,"votes":tally(room)}
	if seat>=0 and not room.is_empty(): shown.room.merge({"questions":room.questions,"before":room.before,"plan":plan(session,firm),"vote":room.votes.get(seat)})
	return shown
