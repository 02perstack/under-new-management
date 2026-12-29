extends RefCounted
## #145: the game side of a SCORM 1.2 package (harness/scorm.py). The packaged web page holds one case and
## harness/scorm_bridge.js; this file opens that case and hands its finished result to the bridge. Everywhere
## else (desktop, the plain web build) there is no packaged case and nothing here does anything.

const L=preload("res://game/ui/localization.gd")

## Set by the test only; the real page is reachable only in a web build.
static var fake: Callable
## Name of the packaged case: only a run of that case is reported.
static var case_name: String=""
## Id of the packaged hazard lesson, "" when the package holds a case or nothing.
static var lesson: String=""

static func page(code: String):
	if fake.is_valid(): return fake.call(code)
	return JavaScriptBridge.eval(code,true) if OS.has_feature("web") else null

static func launch(start_case: Callable, current_model: Callable, set_status: Callable, open_lesson: Callable=Callable()) -> void:
	case_name=""
	lesson=""
	var text=page("window.unmCase ? window.unmCase.text : ''")
	if not text is String or text.is_empty(): return
	var parsed=JSON.parse_string(text)
	var id: String=str(parsed.get("hazard_lesson","")) if parsed is Dictionary else ""
	var error: String=start_case.call(text) if id.is_empty() else open_lesson.call(id)
	if error.is_empty() and not id.is_empty(): lesson=id
	elif error.is_empty(): case_name=str(current_model.call().s.workplace.name)
	else: set_status.call(L.t("The case in this learning package could not be opened: ")+L.dynamic(error))

## score: 0..100, or null when the case has nothing to score. Returns the line to show, or "" if not packaged.
static func report(model, score) -> String:
	if case_name.is_empty() or not model.is_workplace() or str(model.s.workplace.name)!=case_name: return ""
	return send(score)

## A hazard lesson is completed by its first answer, whichever it is. It has no score, so it never passes or fails.
static func lesson_done(id: String) -> String:
	return "" if lesson.is_empty() or id!=lesson else send(null)

static func send(score) -> String:
	# Answered as text: a JavaScript true did not arrive as a GDScript true in a real web build.
	var sent: String=str(page("String(!!window.unmScorm && window.unmScorm.finish(%s))" % JSON.stringify(score)))
	if sent=="true": return L.t("Practice result sent to your learning platform. A result from a browser can be changed by the learner, so it is not proof.")
	return L.t("The result could not be sent to your learning platform. Tell your instructor.")
