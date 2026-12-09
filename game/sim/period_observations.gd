extends RefCounted
## #140 (ACC-792): versioned, machine-readable period observations from the statements, as CSV through the same
## export path as the comparison report (CSV quoting by FileAccess.store_csv_line). Columns: schema_version, scenario,
## firm, site, period, metric, value, unit, aggregation, reason. Flow metrics (revenue, profit) add across periods;
## snapshot metrics (closing cash) never do, and the file says which with `aggregation`. A period the journal does not
## cover has a blank value and a reason, never a zero. Numbers are written with a dot and no grouping whatever the
## locale. Text fields that start like a spreadsheet formula are prefixed with an apostrophe.
const Statements=preload("res://game/sim/statements.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SCHEMA_VERSION=1
const HEADER=["schema_version","scenario","firm","site","period","metric","value","unit","aggregation","reason"]
## metric, statement path, aggregation
const METRICS=[["external_revenue","income.revenue","sum"],["profit","income.profit","sum"],["closing_cash","cash_flow.closing","snapshot"],["receivables","balance.assets.receivables","snapshot"]]

## Dollars with two decimals and a dot from whole cents: "1234.50", "-0.05".
static func money(cents: int) -> String:
	return "%s%d.%02d" % ["-" if cents<0 else "",absi(cents)/100,absi(cents)%100]

## Text a spreadsheet would run as a formula is neutralised with a leading apostrophe.
static func safe(text: String) -> String:
	if not text.is_empty() and text[0] in ["=","+","-","@","\t","\r"]: return "'"+text
	return text

static func pick(report: Dictionary, path: String) -> int:
	var node=report
	for part in path.split("."): node=node[part]
	return int(node)

## One row per period and metric for weeks first..last (0-based, inclusive).
static func rows(model, firm: String, site: String, scenario: String, first: int, last: int) -> Array:
	var out: Array=[]
	for week in range(first,last+1):
		var report: Dictionary=Statements.week(model.s,week)
		for m in METRICS:
			var row: Array=[str(SCHEMA_VERSION),safe(scenario),safe(firm),safe(site),"week-%d" % (week+1),m[0],"","USD",m[2],""]
			if report.available: row[6]=money(pick(report,m[1]))
			else: row[9]=str(report.reason)
			out.append(row)
	return out

## Sum of the additive metric over the rows' periods; snapshot metrics are refused rather than added.
static func total(rows_in: Array, metric: String) -> Variant:
	var sum: int=0
	for row in rows_in:
		if row[5]!=metric: continue
		if row[8]!="sum": return null
		if row[6]!="": sum+=roundi(float(row[6])*100.0)
	return sum

static func csv_text(rows_in: Array) -> String:
	var lines: Array=[]
	for row in [HEADER]+rows_in:
		lines.append(",".join(Array(row).map(func(cell): return '"%s"' % str(cell).replace('"','""') if str(cell).contains(",") or str(cell).contains('"') or str(cell).contains("\n") else str(cell))))
	return "\n".join(lines)+"\n"
