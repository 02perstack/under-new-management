extends RefCounted
## #1691: one line that makes one product, and four changes that take seconds out of it. The cost per piece is worked out from the
## inputs below after each change, for a short and a long run. Invented figures. Nothing is saved.
const VOLUMES=[20000,2000000] # good pieces the line will still make
const WAGE=30.0               # dollars for an hour of the one operator, who is busy for the whole cycle
const MATERIAL=0.60           # dollars for one piece started
const SECONDS=30              # for one cycle today
const SCRAP=4                 # pieces of each hundred started that are thrown away
## `price` in dollars, `seconds` and `scrap` added to the line. The old press is paid for and fetches nothing.
const CHANGES=[
	{"id":"bin","price":200,"seconds":-2,"scrap":0,"name":"Move the parts bin within reach"},
	{"id":"guide","price":6000,"seconds":-3,"scrap":-1,"name":"Fit a guide that places the piece"},
	{"id":"fast","price":0,"seconds":-4,"scrap":4,"name":"Turn up the speed"},
	{"id":"press","price":120000,"seconds":-12,"scrap":-2,"name":"Replace the good press with a new one"},
]

static func change(id: String) -> Dictionary:
	return CHANGES.filter(func(one): return one.id==id)[0]

## The line with the changes `made`: what they cost, its seconds and its scrap.
static func line(made: Array) -> Dictionary:
	var now: Dictionary={"price":0,"seconds":SECONDS,"scrap":SCRAP}
	for id in made:
		for key in now: now[key]+=change(id)[key]
	return now

## Dollars for one good piece: the price over all the pieces, and material and wages over the pieces that are not scrap.
static func cost(made: Array, volume: int) -> float:
	var now: Dictionary=line(made)
	return float(now.price)/volume+(MATERIAL+WAGE*now.seconds/3600.0)/(1.0-now.scrap/100.0)
