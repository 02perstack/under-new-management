extends RefCounted
## #1736: what a firm in the class market can know about a rival, and what it makes of it. The instructor chooses which
## facts are public. Each round every team writes a guess about one rival and, unseen by the others, its own aim. When
## the instructor ends the market, the aims are laid beside the guesses. All of it lives in market_session.gd's `course`.

const MAX_TEXT=200
## What the class table has always shown, and three things that anybody can see from the street.
const RESULTS=["price","orders","share","sales","profit","cash","on_time","quality"]
const STREET=["advert","customers","machines"]
const FACTS=RESULTS+STREET
## Aims a firm can have. A computer rival has the one of its policy.
const AIMS=["Win customers with the lowest price","Ask more and deliver better quality","Stay close to what the others ask","Serve the customers who are in a hurry","Be the firm that is always on time","Spend little and keep the cash"]
const POLICY_AIM={"price cutter":0,"quality leader":1,"steady follower":2}
## What a firm says about itself. It moves no customer: whether it is true is for the rivals to find out.
const ADVERTS=["No advert","Nobody is cheaper","Nobody makes it better","Always on time","In a hurry? Come to us"]
const POLICY_ADVERT={"price cutter":1,"quality leader":2,"steady follower":0}

## The words the class page needs from here.
static func words() -> Array: return AIMS+ADVERTS

static func facts(session) -> Array: return session.course.get("facts",RESULTS)

## The firm a team studies: the next one, the same for the whole market, so that a guess can be tested round by round.
static func rival(session, firm: int) -> int: return (firm+1)%session.market.firms.size()

## Text a person typed, or null when it is not 1 to `most` printable characters.
static func typed(value, most: int=MAX_TEXT):
	if not value is String: return null
	var text: String=value.strip_edges()
	for i in text.length():
		if text.unicode_at(i)<32 or text.unicode_at(i)==127: return null
	return text if text.length() in range(1,most+1) else null

static func choose_facts(session, wanted) -> String:
	if not wanted is Array or wanted.size()>FACTS.size() or wanted.any(func(fact): return not fact in FACTS or wanted.count(fact)>1): return "That value is not allowed."
	session.course.facts=FACTS.filter(func(fact): return fact in wanted)
	return ""

static func end(session) -> String:
	if session.rounds<1: return "Run a round first."
	session.course.ended=session.rounds
	return ""

## "aims" or "guesses": one entry per firm and round; sent again it replaces the one of this round.
static func write(session, book: String, firm: int, request: Dictionary) -> String:
	if session.course.has("ended"): return "This market has ended."
	var text=typed(request.get("text"))
	if not session.Units.whole(request.get("aim"),0,AIMS.size()-1) or text==null: return "Choose one aim and write 1 to 200 characters."
	if not session.course.has(book): session.course[book]={}
	var rows: Array=session.course[book].get(firm,[]).filter(func(row): return row.round!=session.rounds+1)
	rows.append({"round":session.rounds+1,"aim":int(request.aim),"text":text})
	session.course[book][firm]=rows
	return ""

static func entries(session, book: String, firm: int) -> Array: return session.course.get(book,{}).get(firm,[])

## The aim a firm had in a round: the last one it wrote until then. -1: it wrote none.
static func aim_at(session, firm: int, round_number: int) -> int:
	var policy: String=session.market.firms[firm].policy
	if not policy.is_empty(): return POLICY_AIM[policy]
	var written: Array=entries(session,"aims",firm).filter(func(row): return row.round<=round_number)
	return -1 if written.is_empty() else written.back().aim

## What anybody can see of a firm from outside, for the public table.
static func street(session, firm: int) -> Dictionary:
	var row: Dictionary=session.market.firms[firm]
	var bought: int=0
	for station in row.model.s.stations: bought+=row.model.station_level(station)-1+int(station.get("fixture",false))
	return {"advert":session.course.get("adverts",{}).get(firm,0) if row.policy.is_empty() else POLICY_ADVERT[row.policy],
		"customers":row.markets,"machines":bought}

## The public table as one firm sees it: every result of its own, of the others only the public facts. Without profits
## there is no rank either, and the order of the rows must not give it away.
static func seen_by(session, table: Array, firm: int) -> Array:
	var open: Array=facts(session)
	if session.course.has("ended"): open=FACTS
	var rows: Array=table.map(func(row):
		var copy: Dictionary=row.duplicate()
		for fact in FACTS: if not fact in open and (row.firm!=firm+1 or fact in STREET): copy[fact]=null
		if not "profit" in open: copy.rank=0
		return copy)
	if not "profit" in open: rows.sort_custom(func(a,b): return a.firm<b.firm)
	return rows

static func team_view(session, firm: int) -> Dictionary:
	return {"rival":rival(session,firm)+1,"aims":entries(session,"aims",firm),"guesses":entries(session,"guesses",firm)}

## Teams whose guess for the coming round is in.
static func guessed(session) -> Array:
	return range(session.teams).filter(func(firm): return entries(session,"guesses",firm).any(func(row): return row.round==session.rounds+1)).map(func(firm): return firm+1)

## After the end: each firm's aims, what it asked, and what was guessed about it, `right` null where it wrote no aim.
static func reveal(session) -> Array:
	if not session.course.has("ended"): return []
	return range(session.market.firms.size()).map(func(firm):
		var about: Array=[]
		for by in range(session.teams):
			if rival(session,by)!=firm: continue
			for row in entries(session,"guesses",by):
				var aim: int=aim_at(session,firm,row.round)
				about.append(row.merged({"by":by+1,"right":null if aim<0 else aim==row.aim}))
		var computer: bool=not session.market.firms[firm].policy.is_empty()
		return {"firm":firm+1,"computer":computer,"aims":[{"round":1,"aim":aim_at(session,firm,1),"text":""}] if computer else entries(session,"aims",firm),
			"prices":session.history.map(func(entry): return entry.firms[firm].price),"guesses":about})
