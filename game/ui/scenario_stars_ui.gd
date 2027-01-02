extends RefCounted
## Words for the scenario stars (#223/#225): each star with the threshold it was judged against.
const Stars=preload("res://game/sim/scenario_stars.gd")
const L=preload("res://game/ui/localization.gd")

static func lines(model) -> Array[String]:
	var out: Array[String]=[]
	for row in Stars.criteria(model):
		var mark: String="★" if row.earned else "☆"
		match row.key:
			"on_time": out.append(L.f("%s On-time orders: %d (need %d)",[mark,row.value,row.need]))
			"cash": out.append(L.f("%s Cash: %s (need %s)",[mark,L.money(row.value),L.money(row.need)]))
			_: out.append(L.f("%s Waste: %d%% first pass (need %d%%)",[mark,row.value,row.need]))
	return out

static func summary(model) -> String:
	return L.f("Stars %s",Stars.glyphs(Stars.stars(model)))+"\n"+(L.t("The stars count once the goal is met.")+"\n" if not Stars.goal_met(model) else "" if model.HarmCheck.paid(model).is_empty() else L.t("No stars: somebody paid for this result.")+"\n")+"\n".join(lines(model))

static func best_text(name: String) -> String:
	var best: int=Stars.best(name)
	return L.f("Best stars: %s",Stars.glyphs(best)) if best>0 else L.t("No stars yet.")
