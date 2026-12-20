extends RefCounted
# A single physical SKU in each of the three non-appliance zones changes price.
# No bonus is paid separately. Unhitching removes it from the attached total.
const names=["帝王蟹","鳗鱼","酱味大鸡","千层蛋糕","慕斯蛋糕","虎皮面包","吸尘器","手串","剪刀"]
var offers=[]
var plates={}
func open(g):
	if offers.size():return
	var rng=RandomNumberGenerator.new()
	rng.seed=g.rng_game.seed^19057
	for zone in 3:
		var index=zone*3+rng.randi_range(0,2)
		var options=g.goods.filter(func(t):return t.title==names[index] and t.owner==null and t.pos.distance_to(g.people[0].c[0].n.position)>6.)
		if options.is_empty():continue
		var item=options[rng.randi_range(0,options.size()-1)]
		item.gold=index
		item.price*=3
		offers.append(item)
		sticker(item,0)
func sticker(item,tier):
	var idx=item.gold+tier*9
	if not plates.has(idx):
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=preload("res://gold_cards.png")
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold=.52
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.uv1_scale=Vector3(.331,.110,1.)
		mat.uv1_offset=Vector3((idx%3+.003)/3.,(floor(idx/3.)+.005)/9.,0.)
		var q=QuadMesh.new()
		q.size=Vector2(.968,.304)
		q.material=mat
		plates[idx]=q
	item.label.mesh=plates[idx]
	item.label.position.z=.012
	item.label.rotation.z=-.033
	item.label.visibility_range_end=18
func sold(item):
	if item.has("gold"):sticker(item,2)
func draw(h,g):
	if offers.is_empty():return
	h.panel(990,260,268,161,h.glass,11)
	h.bold(1008,292,"今日金标",18,h.warm)
	h.txt(1136,292,"每区一件",15,h.muted,112)
	for j in offers.size():
		var y=315+j*33
		var item=offers[j]
		var pos=Vector2(1017,y+2)
		h.draw_circle(pos,11,Color(h.warm if item.owner==null else h.muted))
		h.bold(pos.x-11,y+7,str(j+1),13,h.ink,22)
		h.txt(1040,y+8,item.title,17,h.chalk)
		var own=item.owner is Dictionary and g.people[0].c.has(item.owner)
		var value="¥ %d"%item.price if item.owner==null else ("已装车" if own else "已抢光")
		h.txt(1164,y+8,value,16,h.warm if item.owner==null or own else h.muted,86)
