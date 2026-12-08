extends "res://tests/test_case.gd"

const Notes=preload("res://game/sim/teaching_notes.gd")

func run() -> void:
	var files=Notes.case_files()
	assert(files.size()>=4,"the shipped case files are found")
	for f in files: assert(Notes.problem(f,Notes.load_notes(f))=="",Notes.problem(f,Notes.load_notes(f)))
	assert(Notes.problem("x.json",{})!="" and Notes.problem("core-cases.json",{"version":1,"covers":"core-cases.json"})!="")
	var n=Notes.load_notes("core-cases.json")
	assert(n.assessment_cannot_claim.contains("certificate") and files.has("strategy-policies.json"))
	print("PASS: teaching notes cover every case file")
	quit(0)
