extends RefCounted
## Four-tier supply chain (retailer, distributor, factory, supplier) that shows order amplification arising from a
## causal ordering policy, never from a scripted upstream series (#134, WIM-BULLWHIP-ORACLE-001).
## Fictional teaching parameters: bullwhip is not universal, and this is a demonstration of the metric and mechanism.
## Timing: an order placed in period t reaches upstream in t+1; a shipment dispatched in t reaches downstream in t+1.
## Each period: receive shipments, fulfil backlog plus incoming demand from stock, then order up to a target.
## Position = post-shipment stock + outstanding replenishment (upstream's dispatch this period plus its remaining backlog)
## - own backlog. The supplier's source is unlimited and ships its previous order.

const TIERS=["Retailer","Distributor","Factory","Supplier"]
const PERIODS=12
const WINDOW=4          ## the final four periods, declared before the run
const START=100         ## on hand, inbound, and previous order for every tier
const COVER=200         ## adaptive target = COVER + current incoming demand
const FIXED_TARGET=300  ## the fixed policy keeps this target whatever demand does

static func customer(pattern: String) -> Array:
	var orders: Array=[]
	for period in PERIODS: orders.append(100 if pattern=="constant" else (99 if period%2==0 else 101))
	return orders

## policy: "adaptive" (target follows current demand) or "fixed". Returns orders[tier][period] and the physical-unit audit.
static func run(demand: Array, policy: String) -> Dictionary:
	var n: int=TIERS.size()
	var stock: Array=[]
	var backlog: Array=[]
	var inbound: Array=[]
	var incoming: Array=[]
	for i in n:
		stock.append(START)
		backlog.append(0)
		inbound.append(START)
		incoming.append(START)
	var previous: int=START
	var orders: Array=[[],[],[],[]]
	var peak_backlog: Array=[0,0,0,0]
	var units_in: int=0
	var units_out: int=0
	var reconciled: bool=true
	for period in demand.size():
		incoming[0]=int(demand[period])
		var shipped: Array=[0,0,0,0]
		for i in n:
			stock[i]+=inbound[i]
			shipped[i]=mini(stock[i],backlog[i]+incoming[i])
			backlog[i]+=incoming[i]-shipped[i]
			stock[i]-=shipped[i]
			peak_backlog[i]=maxi(peak_backlog[i],backlog[i])
		var placed: Array=[0,0,0,0]
		for i in n:
			var outstanding: int=shipped[i+1]+backlog[i+1] if i+1<n else previous
			var position: int=stock[i]+outstanding-backlog[i]
			var target: int=COVER+incoming[i] if policy=="adaptive" else FIXED_TARGET
			placed[i]=maxi(0,target-position)
			orders[i].append(placed[i])
		for i in n: inbound[i]=shipped[i+1] if i+1<n else previous
		units_in+=previous
		units_out+=shipped[0]
		previous=placed[n-1]
		for i in range(1,n): incoming[i]=placed[i-1]
		var held: int=0
		for i in n: held+=stock[i]+inbound[i]
		if held!=START*2*n+units_in-units_out: reconciled=false
	return {"orders":orders,"demand":demand.duplicate(),"policy":policy,"peak_backlog":peak_backlog,"reconciled":reconciled,"held":START*2*n+units_in-units_out}

## Population variance of the last `window` values.
static func variance(series: Array, window: int=WINDOW) -> float:
	var values: Array=series.slice(series.size()-window)
	var mean: float=0.0
	for value in values: mean+=float(value)
	mean/=values.size()
	var sum: float=0.0
	for value in values: sum+=(float(value)-mean)*(float(value)-mean)
	return sum/values.size()

## Amplification ratio against the customer series; null when the customer variance is zero (undefined, never infinity or zero).
static func ratio(series: Array, demand: Array):
	var base: float=variance(demand)
	return null if base<=0.0 else variance(series)/base

static func ratio_text(value) -> String:
	return "undefined" if value==null else "%.0f" % float(value)
