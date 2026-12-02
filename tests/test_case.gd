extends SceneTree
## Shared base for the headless suites: counts checks, collects failures and starts run() once the tree is
## ready. A suite extends this file, defines run(), and prints its own PASS line before quitting.

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	call_deferred("run")

## Records one check; a failed one is kept in `failures` and reported on stderr.
func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)
