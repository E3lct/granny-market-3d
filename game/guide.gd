extends RefCounted
# Pick an accessible shelf face, allowing for the extra cost of walking around
# the aisle. Never lend a shopper a product from across the shelving.
var target=null
var cells=[]
var label=""
var meters=0
var refresh_at=999.
var last_origin=Vector3.INF
var last_list=-1
var last_left=[]
var update_count=0

func distance_path(path):
	if path.is_empty():return INF
	var value=0.
	for i in range(1,path.size()):
		value+=.5*Vector2(path[i]-path[i-1]).length()
	return value

func update(g,a):
	var p=a.c[0].n.position
	var missing=g.errands.progress(a)
	if last_list==g.errands.active and last_left==missing and g.time>refresh_at and p.distance_to(last_origin)<1.45 and (not target or target.owner==null):
		return
	refresh_at=g.time-.26
	last_origin=p
	last_list=g.errands.active
	last_left=missing
	update_count+=1
	cells=[]
	target=null
	var origin=g.cell(p)
	var best=INF
	if missing:
		for item in g.goods:
			if item.owner!=null or not item.title in missing:continue
			var face=Vector3(item.pos.x,0,g.racks[item.rack].z+item.side*2.25)
			if p.distance_to(face)>best+.8:continue
			var dest=g.cell(face)
			if g.grid.is_point_solid(dest):continue
			var path=g.grid.get_id_path(origin,dest)
			var cost=distance_path(path)
			if cost<best:
				best=cost
				target=item
				cells=Array(path)
	if target:
		label=g.zones[target.zone]+"区  ·  "+target.title
	elif not missing:
		var checkout=g.cell(Vector3(clampf(p.x,-3.,3.),0,18.))
		cells=Array(g.grid.get_id_path(origin,checkout))
		best=distance_path(cells)
		label="清单已齐  ·  去收银"
	else:
		label="暂时缺货  ·  自由抢购"
	meters=ceili(best) if is_finite(best) else -1

func map_point(p):
	return Vector2(183,509)+Vector2(p.x,p.z)*6.6

func draw(h,g,a):
	update(g,a)
	h.panel(21,307,324,391,"0b2828f5",18)
	h.bold(41,343,label,20,h.warm)
	if meters>=0:h.txt(252,343,"约 %d m"%meters,16,h.milk,80)
	for j in g.racks.size():
		var b=g.racks[j]
		var center=map_point(b)
		h.panel(center.x-24,center.y-8,48,16,g.colors[j%4],3)
		h.txt(center.x-24,center.y+5,g.zones[j%4],12,h.chalk,48)
	h.panel(152,622,62,17,h.warm,4)
	h.bold(152,635,"收银",13,h.ink,62)
	for c in g.loose:
		h.draw_circle(map_point(c.n.position),3.3,Color(h.warm))
	for b in g.people:
		if b.id and not b.done:
			h.draw_circle(map_point(b.c[0].n.position),5,Color("ff7555"))
	for j in g.specials.offers.size():
		var item=g.specials.offers[j]
		if item.owner!=null:continue
		var pin=map_point(item.pos)+Vector2(0,item.side*8.)
		h.draw_circle(pin,11,Color(h.ink))
		h.draw_circle(pin,9,Color(h.warm))
		h.bold(pin.x-11,pin.y+4,str(j+1),12,h.ink,22)
	var pos=map_point(a.c[0].n.position)
	var points=PackedVector2Array([pos])
	for cell in cells:points.append(map_point(Vector3(cell.x*.5,0,cell.y*.5)))
	if points.size()>1:
		h.draw_polyline(points,Color("fff0ad"),3.,true)
	if target:
		var at=map_point(target.pos)
		h.draw_circle(at,8,Color("123c38"))
		h.draw_circle(at,5.5,Color(h.warm))
		h.draw_arc(at,11.+sin(g.time*7.)*1.9,0,TAU,35,Color(h.chalk),1.5,true)
	var dir=Vector2(-sin(g.yaw),-cos(g.yaw))
	h.draw_colored_polygon(PackedVector2Array([pos+dir*11,pos+dir.rotated(2.38)*8,pos+dir.rotated(-2.38)*8]),Color.WHITE)
	h.txt(21,678,"黄点挂车    红点街坊    白箭头朝向",15,h.muted,324)

