extends RefCounted
# Optional shopping lists. A stamp never changes the race price or ownership.
const lists=[
	["顺路买菜","西瓜","黄瓜"],
	["新家开张","电视机","洗衣机"],
	["野餐约好了","三明治","法棍","抹布"],
	["今晚我下厨","生菜","电饭煲","羊肉串"],
	["舞队小聚","音响","慕斯蛋糕"],
	["窗边晒太阳","小风扇","拖鞋","手串"],
	["谁过生日呀","千层蛋糕","鸭蛋","电吹风"],
	["开个烧烤摊","烤箱","竹签","辣椒","掌中宝"]
]
const notes=[
	"黄瓜拌个凉菜，瓜留着晚饭后切。",
	"小票收好，回头还得办保修。",
	"今天谁再忘带抹布，谁洗餐盒。",
	"饭留了一碗，菜可不一定剩得下。",
	"音量开小点，别把楼上的也请下来。",
	"还差一张会吱呀响的小躺椅。",
	"吹风机算礼物，吹蜡烛还得自己来。",
	"串好了，楼下的街坊都来尝尝！"
]
var active=0
var fresh=false
var completed=false
var page=0
func choose(g):
	active=g.games%lists.size()
	for j in lists.size():
		var index=(g.games+j)%lists.size()
		if not index in g.stamps:
			active=index
			break
func progress(a):
	var needed=lists[active].slice(1)
	for car in a.c:
		for product in car.items:needed.erase(product.title)
	return needed
func info(a):
	var missing=progress(a)
	var total=lists[active].size()-1
	return "%s   %d / %d"%[lists[active][0],total-missing.size(),total]
func settle(g,a):
	completed=a.paid and progress(a).is_empty()
	if completed and not active in g.stamps:
		g.stamps.append(active)
		fresh=true
func remark(g,a):
	if not a.paid:return "忘了扫码！这单只算逛街。"
	if completed:return notes[active]
	if g.rescues:return "幸好追上了，车里可都是真金白银。"
	if g.stolen:return "这车靠眼力，先挂上就算谁的。"
	if g.duels>=2:return "今天车技不错，回去能吹一星期。"
	if a.score==0:return "空车结账？今天省下了一大笔。"
	if a.c.size()==4:return "收银员说，下次请把火车停在外面。"
	if a.score>=1000:return "今天的小票够绕围巾啦！"
	return "下次记得带个大点的袋子。"

