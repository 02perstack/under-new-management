extends RefCounted
## #1681: a team leader turns a day from their own work into a case. Ten short answers fill one fixed dilemma with one decision, which
## RoleDay.play runs like the others. The file holds the answers alone: {"format": FORMAT, "version": 1, "review": MARK, "answers"}.
## Only the leader can know which answer was right, so the case has no goal and no score.
const Pack=preload("res://game/sim/content_pack.gd")
const Units=preload("res://game/sim/units.gd")
const FileVersion=preload("res://game/sim/file_version.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const DayPack=preload("res://game/sim/role_day_pack.gd")
const FORMAT="under-new-management-work-case"
const MARK="A player wrote this case about their own work. Nobody has reviewed it."
const DAMAGED="The file is damaged or is not a case from somebody's work."
## The key of an answer, its most characters and the question.
const QUESTIONS=[
	["title",80,"What is the case called? A few words."],
	["who",280,"Who takes part? Give each person an invented name and a job."],
	["when",280,"When and where does it happen? For example: a Friday evening, at the packing table."],
	["what",280,"What work has to be done, and what should come out of it?"],
	["wrong",280,"What goes wrong?"],
	["did",280,"What did you do then? Write it as an answer, for example: stop the line and ask the supervisor."],
	["did_led",280,"What came of it?"],
	["other",280,"What else could a sensible person have done? Write it as an answer, too."],
	["other_led",280,"What would probably have come of that?"],
	["today",280,"What worked, what did not, and what would you do today? Say why."]]
const ENDS=[".","!","?","…"]
const EDGES=".,;:!?¿¡…\"'“”‘’«»*-–—"
const BEFORE_NAMES=["mr","mrs","ms","dr","sr","sra","srta"] # their full stop ends no sentence
const NO_NAMES=["i","i'm","i've","i'd","i'll","a","an","the","el","la","los","las","un","una","monday","tuesday","wednesday","thursday","friday","saturday","sunday"]

## The first answer that cannot be used, as {"key", "error"}, or {}.
static func problem(answers: Dictionary) -> Dictionary:
	for row in QUESTIONS:
		var answer=answers.get(row[0])
		if not answer is String or answer.strip_edges().is_empty(): return {"key":row[0],"error":"Every question needs an answer. This one has none:"}
		if answer.length()>int(row[1]): return {"key":row[0],"error":"This answer is too long:"}
		if answer.contains("{") or answer.contains("}") or not Pack.data_only(answer) or range(answer.length()).any(func(at): return answer.unicode_at(at)<32): return {"key":row[0],"error":"Leave out web addresses and the signs { and }:"}
	if answers.did.strip_edges()==answers.other.strip_edges(): return {"key":"other","error":"The two answers that the player can choose must differ:"}
	return {}

## What looks like a name or contact details: e-mail and web addresses, long numbers, and words with a capital letter inside a sentence,
## or anywhere in the answer about who takes part. A name at the start of a sentence or in small letters is missed, and the page says so.
static func names(answers: Dictionary) -> Array:
	var found: Array=[]
	var contact:=RegEx.create_from_string("[^\\s@]+@[^\\s@]+|www\\.\\S+|\\+?\\(?\\d(?:[\\s().\\/-]*\\d){6,}")
	var words:=RegEx.create_from_string("[^\\s,;\\/()\\[\\]]+")
	for row in QUESTIONS:
		var text: String=str(answers.get(row[0],""))
		for hit in contact.search_all(text):
			if hit.get_string() not in found: found.append(hit.get_string())
		var starts: bool=true
		for hit in words.search_all(contact.sub(text," x ",true)): # the x keeps the place, so that the next word starts no sentence
			var whole: String=hit.get_string()
			var word: String=whole.lstrip(EDGES).rstrip(EDGES)
			if word.left(1)!=word.left(1).to_lower() and (row[0]=="who" or not starts) and word.to_lower().replace("’","'") not in NO_NAMES+BEFORE_NAMES and word not in found: found.append(word)
			starts=whole.right(1) in ENDS and word.to_lower() not in BEFORE_NAMES
	return found

static func both(english: String, spanish: String, values: Array) -> Dictionary:
	return {"en":english % values,"es":spanish % values}

## The dilemma with these answers in it. The answer that the leader gave is not always in the same place.
static func day(answers: Dictionary) -> Dictionary:
	var options: Array=[{"text":answers.did,"after":answers.did_led,"do":[]},{"text":answers.other,"after":answers.other_led,"do":[]}]
	if str(answers.did).md5_text().left(4).hex_to_int()%2==1: options.reverse()
	var story: Dictionary=both("Who: %s\nWhen and where: %s\nThe work: %s","Quién: %s\nCuándo y dónde: %s\nEl trabajo: %s",[answers.who,answers["when"],answers.what])
	return {"title":answers.title,"question":story,"answers":answers,"sees":[],"labels":{},"hidden":[],"cast":{},"tradeoffs":[],
		"play":{"setup":{"business":1},"length":1},"play_goals":[],"play_best":[0],"play_debrief":answers.today,
		"play_own":[{"moment":0,"ask":{"en":"What would you do? Write it before you see the answers.","es":"¿Qué harías tú? Escríbelo antes de ver las respuestas."}}],
		"moments":[{"at":0,"prompt":both("What goes wrong: %s\n\nWhat do you do?","Qué sale mal: %s\n\n¿Qué haces?",[answers.wrong]),"options":options}]}

## Makes the case ready to play in this visit: {"id"}, or what problem() says.
static func ready(answers: Dictionary) -> Dictionary:
	var wrong: Dictionary=problem(answers)
	if not wrong.is_empty(): return wrong
	var kept: Dictionary={}
	for row in QUESTIONS: kept[row[0]]=answers[row[0]].strip_edges()
	var id: String="work-case-"+JSON.stringify(kept).md5_text().left(12)
	RoleDay.written[id]=day(kept)
	if DayPack.trial(id,RoleDay.written[id]).is_empty(): return {"id":id}
	RoleDay.written.erase(id)
	return {"key":"title","error":"This case cannot be played to its end. Change the answers:"}

static func to_text(answers: Dictionary) -> String:
	return JSON.stringify({"format":FORMAT,"version":1,"review":MARK,"answers":answers},"\t",false)

## {"id"} or {"error"}. What the file says about a review is not read: every such case is shown as not reviewed.
static func parse(text: String) -> Dictionary:
	if text.to_utf8_buffer().size()>Pack.MAX_BYTES: return {"error":"The file is larger than 2 MB."}
	var json:=JSON.new()
	if json.parse(text.trim_prefix("\uFEFF"))!=OK or not json.data is Dictionary or str(json.data.get("format"))!=FORMAT: return {"error":DAMAGED}
	var wrong_version: String=FileVersion.refusal(json.data.get("version"))
	if not wrong_version.is_empty(): return {"error":wrong_version}
	var answers=json.data.get("answers")
	if not Units.whole(json.data.get("version"),1,1) or not Pack.only_keys(json.data,["format","version","review","answers"]) or not answers is Dictionary or not Pack.only_keys(answers,QUESTIONS.map(func(row): return row[0])): return {"error":DAMAGED}
	var made: Dictionary=ready(answers)
	return made if made.has("id") else {"error":DAMAGED}
