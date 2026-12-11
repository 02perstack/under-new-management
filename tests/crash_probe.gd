extends "res://tests/test_case.gd"
## Not a suite: save_file_faults_tests.gd runs it to prove a script error ends the process.
func run() -> void:
	await process_frame
	var empty: Dictionary={}
	print(empty.missing)
	quit()
