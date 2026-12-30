extends "res://tests/test_case.gd"
## Epic #1488: the game says "reviewed" only for the lesson that was read, by a named person, in one place.
## Every record here is made up and lives in this test alone.

const Reviews=preload("res://game/sim/review_register.gd")
const Module=preload("res://game/sim/method_module.gd")
const RoleDay=preload("res://game/sim/role_day.gd")
const Days=preload("res://game/ui/role_day_ui.gd")
const L=preload("res://game/ui/localization.gd")

func record(subject: String, entry: Dictionary, more: Dictionary={}) -> Dictionary:
	return {"subject":subject,"verdict":"approved","reviewer":"Invented Person","job":"Estimator","date":"2026-12-28","digest":Reviews.digest(entry)}.merged(more,true)

func run() -> void:
	L.install()
	L.select_locale("en")
	check(Reviews.records.is_empty(),"nobody has reviewed a lesson yet; when somebody has, compare this test with docs/REVIEW_POLICY.md")
	# The same value stands in harness/tests/test_reviews.py, so both sides end a review at the same change.
	check(Reviews.digest({"id":"x","n":5.0,"half":0.5,"ok":true,"none":null,"list":[{"en":"Año","es":"b"}],"review":{"state":"draft"},"run":1.0})=="99920608ebea395c","the digest is the one the harness computes: "+Reviews.digest({"id":"x","n":5.0,"half":0.5,"ok":true,"none":null,"list":[{"en":"Año","es":"b"}],"review":{"state":"draft"},"run":1.0}))
	var role: Dictionary=RoleDay.roles().estimator
	var subject: String="role_day/estimator"
	var draft: String="No person who does this job has checked this day."
	check(Days.foot("estimator").contains(draft),"a day without a record says that nobody checked it")
	Reviews.records=[record(subject,role)]
	check(Days.foot("estimator").contains("Reviewed by Invented Person, Estimator, on 2026-12-28.") and not Days.foot("estimator").contains(draft),"an approved day names who checked it: "+Days.foot("estimator"))
	check(Days.foot("team_leader").contains(draft),"another day stays a draft")
	L.select_locale("es")
	check(Days.foot("estimator").contains("Revisado por Invented Person"),"the same in Spanish")
	L.select_locale("en")
	var changed: Dictionary=role.duplicate(true)
	changed.moments[0].options[0].after.en+=" More."
	check(Reviews.signed(subject,changed).is_empty() and not Reviews.signed(subject,role).is_empty(),"one changed text ends the review")
	for less in [{"verdict":"corrections"},{"verdict":"rejected"},{"reviewer":" "},{"job":""},{"date":""}]:
		Reviews.records=[record(subject,role),record(subject,role,less)]
		check(Reviews.signed(subject,role).is_empty(),"the newest record counts, and only a complete approval takes the label off: %s" % less)
	var module: Dictionary=Module.load_file(Module.DIR+"fi4-break-even.json").module
	Reviews.records=[]
	check(not Module.is_reviewed(module) and Module.review_label(module)==Module.DRAFT_LABEL.en,"a method lesson is a draft without a record")
	Reviews.records=[record("module/fi4-break-even",module)]
	check(Module.is_reviewed(module) and Module.review_label(module,"es")=="Revisado por: Invented Person, 2026-12-28","one record is enough for a method lesson")
	Reviews.records=[]
	if failures.is_empty(): print("PASS: review register %d checks: a lesson is called reviewed only with a named person, a job, a date and an unchanged text." % checks)
	quit(int(not failures.is_empty()))
