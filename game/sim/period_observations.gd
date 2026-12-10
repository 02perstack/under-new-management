extends RefCounted
## #140 (ACC-792, ACC-952): versioned, machine-readable weekly observations from the statements and the order records,
## as CSV through the same export path as the comparison report. One row per period and metric:
##   schema_version, scenario, firm, site, period ("week-N"), start_date, end_date, metric, value, unit, aggregation, reason.
## Dates are the simulation calendar written as ISO 8601: day 1 is a Monday, EPOCH, and not a real-world date. A week
## runs from its Monday at opening time to the next. Units: USD, orders, minutes, setups, percent. Costs are positive.
## aggregation says how periods combine: "sum" adds, "snapshot" is a balance at the period's start or end and "ratio"
## is a share or mean; neither of the last two adds. A period the journal does not cover has a blank value and a reason,
## never a zero. Numbers use a dot and no grouping whatever the locale. Text that starts like a spreadsheet formula is
## prefixed with an apostrophe.
const Statements=preload("res://game/sim/statements.gd")
const Ledger=preload("res://game/sim/ledger.gd")
const SCHEMA_VERSION=2
const HEADER=["schema_version","scenario","firm","site","period","start_date","end_date","metric","value","unit","aggregation","reason"]
const EPOCH="2001-01-01"
## metric, statement path, aggregation (money, USD)
const METRICS=[["external_revenue","income.revenue","sum"],["cost_of_sales","income.cost_of_sales","sum"],["gross_profit","income.gross_profit","sum"],
	["materials_expense","income.expenses.materials","sum"],["wages_expense","income.expenses.wages","sum"],["upkeep_expense","income.expenses.upkeep","sum"],
	["carrying_expense","income.expenses.carrying","sum"],["site_items_expense","income.expenses.site_items","sum"],["interest_expense","income.expenses.interest","sum"],
	["depreciation","income.depreciation","sum"],["profit","income.profit","sum"],
	["cash","balance.assets.cash","snapshot"],["receivables","balance.assets.receivables","snapshot"],["raw_inventory","balance.assets.raw_inventory","snapshot"],
	["work_in_progress","balance.assets.wip","snapshot"],["finished_goods","balance.assets.finished_goods","snapshot"],["equipment_net","balance.assets.equipment","snapshot"],
	["total_assets","balance.total_assets","snapshot"],["payables","balance.liabilities.payables","snapshot"],["loans","balance.liabilities.loans","snapshot"],
	["owner_contributions","balance.equity.contributed","snapshot"],["retained_profit","balance.equity.retained","snapshot"],
	["opening_cash","cash_flow.opening","snapshot"],["operating_cash_flow","cash_flow.operating","sum"],["investing_cash_flow","cash_flow.investing","sum"],
	["financing_cash_flow","cash_flow.financing","sum"],["net_cash_flow","cash_flow.net","sum"],["closing_cash","cash_flow.closing","snapshot"]]
## metric, unit, aggregation: operating measures of the orders delivered (or returned) in the week.
const MEASURES=[["orders_delivered","orders","sum"],["orders_late","orders","sum"],["on_time_share","percent","ratio"],["mean_cycle_time","minutes","ratio"],
	["direct_labour","minutes","sum"],["setups","setups","sum"],["customer_returns","orders","sum"]]

## ISO date of the simulation day `day` days after EPOCH.
static func date(day: int) -> String:
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(EPOCH)+day*86400)

## The week's operating measures as text by metric. Direct labour and setups are those of the delivered orders;
## a share or mean with nothing to average is left out. Cycle time runs from first start to delivery.
static func operating(state: Dictionary, week: int) -> Dictionary:
	var count: Dictionary={"orders_delivered":0,"orders_late":0,"direct_labour":0,"setups":0,"customer_returns":0}
	var cycle: int=0
	var timed: int=0
	for job in state.get("jobs",[]):
		if job.has("returned_at") and int(job.returned_at)/Ledger.WEEK_MINUTES==week: count.customer_returns+=1
		if job.status!="Delivered" or int(job.finished)/Ledger.WEEK_MINUTES!=week: continue
		count.orders_delivered+=1
		if int(job.finished)>int(job.due): count.orders_late+=1
		count.direct_labour+=int(job.get("direct_minutes",0))
		count.setups+=int(job.get("setups",0))
		if int(job.get("started",-1))>=0:
			cycle+=int(job.finished)-int(job.started)
			timed+=1
	var out: Dictionary={}
	for metric in count: out[metric]=str(count[metric])
	if count.orders_delivered>0: out.on_time_share="%.2f" % (100.0*(count.orders_delivered-count.orders_late)/count.orders_delivered)
	if timed>0: out.mean_cycle_time="%.2f" % (float(cycle)/timed)
	return out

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
		var head: Array=[str(SCHEMA_VERSION),safe(scenario),safe(firm),safe(site),"week-%d" % (week+1),date(week*7),date(week*7+6)]
		for m in METRICS:
			out.append(head+[m[0],money(pick(report,m[1])) if report.available else "","USD",m[2],"" if report.available else str(report.reason)])
		var measured: Dictionary=operating(model.s,week) if report.available else {}
		for m in MEASURES:
			var reason: String="" if measured.has(m[0]) else ("No delivered order to average." if report.available else str(report.reason))
			out.append(head+[m[0],measured.get(m[0],""),m[1],m[2],reason])
	return out

## Sum of an additive money metric over the rows' periods; snapshots and ratios are refused rather than added.
static func total(rows_in: Array, metric: String) -> Variant:
	var sum: int=0
	for row in rows_in:
		if row[7]!=metric: continue
		if row[10]!="sum": return null
		if row[8]!="": sum+=roundi(float(row[8])*100.0)
	return sum

static func csv_text(rows_in: Array, header: Array=HEADER) -> String:
	var lines: Array=[]
	for row in [header]+rows_in:
		lines.append(",".join(Array(row).map(func(cell): return '"%s"' % str(cell).replace('"','""') if str(cell).contains(",") or str(cell).contains('"') or str(cell).contains("\n") else str(cell))))
	return "\n".join(lines)+"\n"
