extends "res://game/ui/desk_page.gd"
## #121: the SITES page: the one order book's material need beside each site's stock, and transfers between sites.

const Sites=preload("res://game/sim/site_stock.gd")

var from: int=0
var to: int=1  ## positions in Sites.ids()
var kind: int=0
var back: Callable

func desk_title() -> String:
	return "FINANCE DESK"

func open() -> void:
	begin("SITES AND STOCK","sites")
	var materials: Array=model().MATERIALS
	var lines: Array=[]
	if not Sites.available(model()):
		lines.append(L.t("Site stores are not offered here."))
		link(L.t("Finance desk"),back)
		finish(lines)
		return
	var stores: Array=Sites.ids(model())
	if stores.size()<2: lines.append(L.t("Open a second site (Business panel) to give it a store."))
	for k in Sites.KINDS:
		lines.append(L.f("%s: open orders need %d · the firm holds %d",[L.t(materials[k]),Sites.demand(model(),k),Sites.total(model(),k)]))
		for site in stores:
			lines.append(L.f("  %s: %d usable · %d on the road · %d awaiting inspection",[L.t(Sites.title(site)),Sites.on_hand(model(),site,k),
				Sites.pending(model(),site,k,"transit"),Sites.pending(model(),site,k,"held")]))
	for t in Sites.book(model()).transfers:
		if t.status not in ["transit","held"]: continue
		var id: int=int(t.id)
		lines.append(L.f("T-%02d · %d %s · %s to %s · arrives minute %d · %s",[id,int(t.units),L.t(materials[int(t.kind)]),L.t(Sites.title(t.from)),L.t(Sites.title(t.to)),int(t.arrival),
			L.t("on the road") if t.status=="transit" else L.t("awaiting inspection")]))
		if t.status=="held": link(L.f("Release T-%02d into stock",[id]),func(): act(Sites.release(model(),id),open))
		else: link(L.f("Cancel T-%02d",[id]),func(): act(Sites.cancel(model(),id),open))
	lines.append(L.t("Moving stock between your own sites changes no cash, sales or total stock value."))
	from%=stores.size()
	to%=stores.size()
	if to==from: to=(from+1)%stores.size()
	if stores.size()<2:
		link(L.t("Finance desk"),back)
		finish(lines)
		return
	link(L.f("From: %s",[L.t(Sites.title(stores[from]))]),func():
		from=(from+1)%stores.size()
		open())
	link(L.f("To: %s",[L.t(Sites.title(stores[to]))]),func():
		to=(to+1)%stores.size()
		if to==from: to=(to+1)%stores.size()
		open())
	link(L.f("Material: %s",[L.t(materials[kind])]),func():
		kind=(kind+1)%Sites.KINDS
		open())
	link(L.f("Send up to %d units",[Sites.STEP]),func(): act(Sites.send(model(),stores[from],stores[to],kind,clampi(Sites.on_hand(model(),stores[from],kind),0,Sites.STEP)),open))
	link(L.t("Finance desk"),back)
	finish(lines)
