extends SceneTree
## Shared base for the headless suites: counts checks, collects failures and starts run() once the tree is
## ready. A suite extends this file, defines run(), and prints its own PASS line before quitting.

var failures: Array[String]=[]
var checks: int=0

func _initialize() -> void:
	if isolated_profile(self): call_deferred("run")

## A script error stops the function that would have called quit(), so the suite would idle until killed.
## Give it ten seconds to finish on its own, then fail it.
class CrashQuit extends Logger:
	var tree: SceneTree
	var armed:=false
	func _log_error(_function: String,_file: String,_line: int,_code: String,_rationale: String,_notify: bool,type: int,_backtraces: Array) -> void:
		if type!=ERROR_TYPE_SCRIPT or armed: return
		armed=true
		(func(): tree.create_timer(10.0,true,false,true).timeout.connect(tree.quit.bind(1))).call_deferred()

## Suites can write saves, so they refuse to run against the real player profile: only under the
## harness/runtime profile the harness gives each suite. Quits non-zero and returns false otherwise.
static func isolated_profile(tree: SceneTree) -> bool:
	var user_dir: String=OS.get_user_data_dir().replace("\\","/").to_lower()
	if user_dir.contains("/harness/runtime/"):
		var crash:=CrashQuit.new()
		crash.tree=tree
		OS.add_logger(crash)
		return true
	printerr("FAIL: refusing to run outside an isolated profile (user dir "+user_dir+"). Run suites through the harness; see CONTRIBUTING.md.")
	tree.quit(1)
	return false

## Sets cash the way a fixture means it: as if the business had opened with that much more or less, so the
## per-minute cash rule (#53) still holds.
func set_cash(model, value: float) -> void:
	if model.s.has("finance"): model.s.finance.opening_cash+=value-float(model.s.cash)
	# Owner money in or out, posted like any other cash movement (#167).
	model.Ledger.move(model,value-float(model.s.cash),"cash","equity","adjust")

## Sets a material's stock through its lots and received total, so the per-minute lot rules (#53) still hold.
func set_stock(model, kind: int, units: int) -> void:
	var change: int=units-int(model.s.supply.stock[kind])
	if not model.s.supply.has("lots"): change=0 # older models track stock without lots
	if change>0: model.append_material_lot(kind,change,"Test stock",model.s.minute)
	for lot in model.s.supply.get("lots",[]):
		if change>=0: break
		if lot.kind!=kind: continue
		var taken: int=mini(-change,int(lot.remaining))
		lot.remaining-=taken
		change+=taken
	model.s.supply.received[kind]+=units-int(model.s.supply.stock[kind]) # stock + used + discarded = received
	model.s.supply.stock[kind]=units

## Records one check; a failed one is kept in `failures` and reported on stderr.
func check(condition: bool, label: String) -> void:
	checks+=1
	if not condition:
		failures.append(label)
		printerr("FAIL: "+label)
