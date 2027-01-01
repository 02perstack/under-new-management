extends RefCounted
## #1719: a season is a player's campaign with a story, clues that are shared out among the players, questions that need the clues of
## more than one of them, and the makers' answers to ideas. It is the `season` part of a pack:
## {"opening", "cases": {scenario id: {"before", "after", "clues": {"1".."4": text}, "question", "answers": [digests], "solved"}}, "ideas_to", "ideas": [{"idea","answer"}], "more"}
## Every part may be left out, and every text is a line or {"en","es"}. The game sends nothing: players talk to each other in their own way.
const PLAYERS=4
const MAX_ANSWERS=8
const MAX_IDEAS=40
const GENERAL=["opening","ideas_to","ideas","more"] # parts that belong to no single case
const TEXTS=["before","after","question","solved"]
const ALONE=0 # one person who plays without others sees every clue

# load, not preload: the pack reader preloads this file.
static func valid_text(value) -> bool:
	return load("res://game/sim/content_pack.gd").valid_text(value)

## An answer as players may type it: capitals, accents and extra spaces do not matter.
static func plain(words: String) -> String:
	var low: String=words.strip_edges().to_lower()
	for pair in ["áa","ée","íi","óo","úu","üu"]: low=low.replace(pair[0],pair[1])
	return " ".join(low.split(" ",false))

## Only this goes into the pack, so that a glance at the file does not give the answer away. Whoever wants to can still find it out.
static func seal(words: String) -> String:
	return ("season:"+plain(words)).sha256_text()

## The case with a question, and the players whose clues are out by then.
static func players_by(season: Dictionary, stages: Array, scenario: String) -> Array:
	var found: Dictionary={}
	for id in stages.slice(0,stages.find(scenario)+1):
		for player in season.get("cases",{}).get(id,{}).get("clues",{}): found[player]=true
	return found.keys()

## Why a pack's `season` is refused, or "". `stages` are the scenario identifiers in playing order.
static func problem(season, stages: Array) -> String:
	if not season is Dictionary or not season.keys().all(func(key): return key in GENERAL+["cases"]): return "The season holds something that the game does not know."
	for key in ["opening","ideas_to","more"]: if season.has(key) and not valid_text(season[key]): return "A text of the season is empty or longer than 600 characters."
	var cases=season.get("cases",{})
	if not cases is Dictionary or not cases.keys().all(func(id): return id in stages): return "The season tells about a scenario that its campaign does not play."
	for id in cases:
		var part=cases[id]
		if not part is Dictionary or not part.keys().all(func(key): return key in TEXTS+["clues","answers"]): return "The season holds something that the game does not know."
		for key in TEXTS: if part.has(key) and not valid_text(part[key]): return "A text of the season is empty or longer than 600 characters."
		var clues=part.get("clues",{})
		if not clues is Dictionary or not clues.keys().all(func(player): return player in ["1","2","3","4"]) or not clues.values().all(valid_text): return "Clues are texts for the players 1 to 4."
	for id in cases:
		var part: Dictionary=cases[id]
		if part.has("question")!=part.has("answers") or part.has("solved") and not part.has("question"): return "A question needs an answer, and an answer needs its question."
		if not part.has("question"): continue
		if not part.answers is Array or part.answers.is_empty() or part.answers.size()>MAX_ANSWERS or not part.answers.all(func(mark): return mark is String and mark.length()==64 and mark.is_valid_hex_number()): return "A question needs 1 to 8 accepted answers."
		if players_by(season,stages,id).size()<2: return "Before a question is asked, at least two players must have a clue. Otherwise nobody needs the others."
	var ideas=season.get("ideas",[])
	if not ideas is Array or ideas.size()>MAX_IDEAS or not ideas.all(func(row): return row is Dictionary and row.size()==2 and valid_text(row.get("idea")) and valid_text(row.get("answer"))): return "Each answered idea has an idea and an answer."
	return ""

static func part(season: Dictionary, scenario: String) -> Dictionary:
	return season.get("cases",{}).get(scenario,{})

## The clues of one case that this player sees; somebody who plays alone sees them all.
static func clues(season: Dictionary, scenario: String, player: int) -> Dictionary:
	var all: Dictionary=part(season,scenario).get("clues",{})
	if player==ALONE: return all.duplicate() # the page adds earlier clues, and the season itself must not change
	return {str(player):all[str(player)]} if all.has(str(player)) else {}

## How many players the clues of the season are written for.
static func players(season: Dictionary) -> int:
	return season.get("cases",{}).values().reduce(func(most,row): return maxi(most,row.get("clues",{}).keys().reduce(func(high,key): return maxi(high,int(key)),0)),0)

static func solves(season: Dictionary, scenario: String, words: String) -> bool:
	return seal(words) in part(season,scenario).get("answers",[])
