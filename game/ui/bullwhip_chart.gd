extends Control
## Order and demand curves for the four-tier chain (#134). Every curve has its own marker count as well as its
## own colour, so the tiers stay apart without colour; the numbers are in the page text beside it.

const L=preload("res://game/ui/localization.gd")
const INKS=[Color("1b1b1b"),Color("1f6f6a"),Color("b45309"),Color("6d28d9"),Color("b91c1c")]

## [name, values] pairs: customer demand first, then each tier's orders.
var series: Array=[]

func _init(demand: Array=[], orders: Array=[], tiers: Array=[]) -> void:
	name="BullwhipChart"
	custom_minimum_size=Vector2(220,260)
	if not demand.is_empty(): series.append([L.t("Customer demand"),demand])
	for i in orders.size(): series.append([L.t(tiers[i]),orders[i]])
	accessibility_name=L.t("Order amplification chart: customer demand and each tier's orders, by period.")

## Where a value sits: period across, units up, in the plot area above the key.
func point(period: int, value: float, top: float) -> Vector2:
	var plot=Vector2(size.x-12,size.y-16.0*series.size()-8)
	return Vector2(6+plot.x*period/maxi(1,series[0][1].size()-1),4+plot.y*(1.0-value/top))

func _draw() -> void:
	if series.is_empty(): return
	var top: float=1.0
	for entry in series: top=maxf(top,float(entry[1].max()))
	draw_rect(Rect2(Vector2.ZERO,size),Color.WHITE)
	var font: Font=get_theme_default_font()
	for s in series.size():
		var values: Array=series[s][1]
		var line=PackedVector2Array()
		for period in values.size(): line.append(point(period,values[period],top))
		draw_polyline(line,INKS[s],2.0,true)
		# One dot more per tier up the chain, on every third period.
		for period in range(0,values.size(),3):
			for dot in s: draw_circle(line[period]+Vector2(dot*5,0),2.0,INKS[s])
		var at=Vector2(8,size.y-16.0*(series.size()-s)+12)
		draw_line(at+Vector2(0,-4),at+Vector2(24,-4),INKS[s],2.0)
		for dot in s: draw_circle(at+Vector2(4+dot*5,-4),2.0,INKS[s])
		draw_string(font,at+Vector2(30,0),series[s][0],HORIZONTAL_ALIGNMENT_LEFT,-1,12,INKS[s])
	draw_string(font,Vector2(8,14),str(int(top)),HORIZONTAL_ALIGNMENT_LEFT,-1,12,INKS[0])
