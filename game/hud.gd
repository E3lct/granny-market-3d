extends Control
var g
var guide=preload("res://guide.gd").new()
const ink="123c38"
const milk="fff6dc"
const red="ce432f"
const warm="f6be4f"
const glass="102c2cdb"
const chalk="fffff7"
const muted="a5c5b5"
func panel(x,y,w,h,c,r=7):
	if x==0 and y==0 and w==1280 and h==720:
		x-=position.x
		y-=position.y
		w+=position.x*2
		h+=position.y*2
	if w<=0 or h<=0:return
	var style=StyleBoxFlat.new()
	style.bg_color=Color(c)
	style.set_corner_radius_all(r)
	draw_style_box(style,Rect2(x,y,w,h))
func txt(x,y,t,size=20,c=milk,w=0):
	draw_string(g.font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT,w if w else -1,size,Color(c))
func bold(x,y,t,size=20,c=milk,w=0):
	draw_string_outline(g.font,Vector2(x,y),str(t),HORIZONTAL_ALIGNMENT_CENTER if w else HORIZONTAL_ALIGNMENT_LEFT,w if w else -1,size,maxi(1,int(size/20.)),Color(c))
	txt(x,y,t,size,c,w)
func button_rect(i):
	if g.settings:return Rect2(417,151+45*i,449,40)
	if g.mode==2:return Rect2(136,452+i*54,366,46)
	if g.mode==3:return Rect2(455,258+i*63,370,52)
	return g.front.BUTTONS[i]
func buttons():
	for i in g.menu().size():
		var rect=button_rect(i)
		var x=rect.position.x
		var y=rect.position.y
		var w=rect.size.x
		var h=rect.size.y
		var sel=i==g.menu_idx
		panel(x,y,w,h,red if sel else "21504c",9)
		if g.settings:
			var data=["%.1f"%g.sensitivity,str(roundi(g.fov))+"°",str(roundi(100*g.volume))+"%",str(roundi(g.motion*100))+"%","第一人称" if g.first else "第三人称","全屏" if g.fullscreen else "窗口","%d%%"%roundi(g.music_level*100),"轻量" if g.lightweight else "标准",["悠闲","热闹","疯抢"][g.difficulty],""]
			txt(x+24,y+29,g.menu()[i],21)
			if i==9:bold(x+273,y+28,"修改键位   →",17,milk)
			if i<9:
				txt(x+210,y+29,"‹",24)
				bold(x+237,y+29,data[i],20,milk,164)
				txt(x+407,y+29,"›",24)
		else:
			bold(x+22,y+h*.5+8,g.menu()[i],22 if sel else 20,milk if sel else "daeadb")
			if sel:txt(x+w-58,y+h*.5+7,"→",22)
func landing():
	g.front.paint(self,g)
func settings_screen():
	if g.keys.opened:
		g.keys.draw(self)
		return
	panel(0,0,1280,720,"0c2729a9",0)
	panel(379,56,522,615,ink,18)
	bold(415,111,"偏好设置",36)
	txt(415,138,"左右调整，自动保存",16,muted)
	buttons()
func results(a):
	panel(0,0,1280,720,"0b2727ac",0)
	panel(95,66,449,597,ink,18)
	bold(137,139,"街坊抢购榜",39)
	var rank=g.people.duplicate()
	rank.sort_custom(func(x,y):return x.score>y.score)
	for i in 4:
		var b=rank[i]
		var y=170+i*61
		panel(136,y,366,51,"f9ca67" if b.id==0 else "214946",7)
		var col=ink if b.id==0 else milk
		bold(151,y+34,"%02d    %s  %s"%[i+1,g.names[b.id],"· 我" if b.id==0 else ""],20,col)
		txt(381,y+34,"¥ %d"%b.score if b.paid else "超时",21,col)
	buttons()
	txt(114,638,g.errands.remark(g,a),16,muted,411)
	var y=36+maxf(0,1-g.page*2)*665
	panel(657,y+6,460,646,"0a1b235f",2)
	panel(651,y,460,646,milk,2)
	bold(651,y+61,"惠 民 鲜 市",36,ink,460)
	txt(651,y+98,"%s · %02d 辆车     /     001 号收银台"%[g.names[0],a.c.size()],17,ink,460)
	for i in 32:panel(681+i*12.6,y+114,7,1,ink)
	var k=0
	for c in a.c:
		for item in c.items:
			k+=1
			if g.page>.36+k*.14:
				txt(686,y+123+k*22,"%02d      %s"%[k,item.title+("   ·   金标" if item.has("gold") else "")],17,red if item.has("gold") else ink)
				txt(1000,y+123+k*22,"¥ "+str(item.price),17,ink)
	if g.page>.36+k*.14:
		bold(686,y+521,"合计    ¥ %d"%a.score if a.paid else "超时作废    ¥ 0",32,red)
		for i in 88:panel(686+i*4.4,y+548,1+(i*43+i*i)%4,48,ink,0)
		if g.errands.completed:
			panel(918,y+486,152,43,red,7)
			bold(918,y+514,"清单新印章" if g.errands.fresh else "清单完成",18,milk,152)
		txt(651,y+626,"街坊手册   %d / 43    本次新收录 %d"%[g.collection.size(),g.new_items],16,ink,460)
func map_draw():
	panel(21,547,144,150,glass,15)
	for j in g.racks.size():
		var b=g.racks[j]
		panel(93+b.x*3-10,619+b.z*3-3,20,6,g.colors[j%4],2)
	panel(81,670,24,7,warm,2)
	txt(77,691,"收银",12,warm)
	for c in g.loose:draw_circle(Vector2(93,619)+Vector2(c.n.position.x,c.n.position.z)*3,2.55,Color(warm))
	for b in g.people:
		if b.done:continue
		var p=b.c[0].n.position
		var pt=Vector2(93,619)+Vector2(p.x,p.z)*3
		if b.id:
			if g.watching==b.id and g.people[0].done:draw_circle(pt,7,Color(milk))
			draw_circle(pt,4,Color("ff7555"))
		else:
			var dir=Vector2(-sin(g.yaw),-cos(g.yaw))
			draw_colored_polygon(PackedVector2Array([pt+dir*10,pt+dir.rotated(2.38)*7,pt+dir.rotated(-2.38)*7]),Color.WHITE)
func binding(id):
	return g.keys.name(id)
func move_keys():
	var list=[binding(KEY_W),binding(KEY_A),binding(KEY_S),binding(KEY_D)]
	var label="".join(list)
	return label if label.length()<8 else "方向键位"
func album():
	panel(0,0,1280,720,"092926ca",0)
	panel(85,42,1110,636,milk,18)
	bold(126,109,"街坊手册",37,ink)
	panel(421,71,355,45,ink,9)
	bold(421,100,"‹   逛店指南    /    购物清单   ›",18,warm,355)
	if g.errands.page==1:
		lists_page()
		return
	bold(813,104,"已结账    %02d / 43"%g.collection.size(),23,red,315)
	txt(128,153,"瞄准后"+g.keys.mouse(true)+"取放。按住"+g.keys.mouse(false)+"蓄力，松开扔出。按 "+binding(KEY_R)+" 回正视线。",19,ink)
	txt(128,190,"靠近自动挂车。%s 切尾，重撞能撞脱副车。到南侧黄区按 %s，手中和掉队的货不算。"%[binding(KEY_Q),binding(KEY_E)],18,ink)
	txt(128,227,"%s 推车     %s 冲刺     %s 急停     %s 看车     滚轮换车     %s 视角     %s 找货"%[move_keys(),binding(KEY_SHIFT),binding(KEY_SPACE),binding(KEY_TAB),binding(KEY_V),binding(KEY_L)],16,ink)
	var rows=[0,0,0,0]
	for j in 4:
		var x=127+j*260
		panel(x,259,233,37,ink,4)
		bold(x,284,g.zones[j]+"专区",17,milk,233)
	for j in 43:
		var item=g.goods[j*2]
		var i=item.zone
		var x=128+i*260
		var y=325+rows[i]*25
		rows[i]+=1
		var collected=j in g.collection
		draw_circle(Vector2(x+6,y-6),5,Color(red if collected else "cfcebc"))
		txt(x+22,y,item.title,16,ink if collected else "61776e")
		txt(x+170,y,"%d 格"%item.size,15,ink if collected else "61776e")
	txt(128,649,"←  →  翻页",16,red)
	txt(324,649,"生鲜、烘焙、日用各一件金标，价值三倍。按住 "+binding(KEY_L)+" 看位置。",16,ink)
	txt(1030,649,"Esc  返回",17,red)
func lists_page():
	var tasks=g.errands.lists
	bold(827,104,"清单印章    %02d / 08"%g.stamps.size(),23,red,315)
	txt(127,161,"点击或用上下键选一张清单。局内按住 "+binding(KEY_L)+" 找货，把整单推到收银台盖章。排名只看结账金额。",19,ink)
	for i in tasks.size():
		var x=127+519*(i%2)
		var y=190+106*floori(i/2.)
		var stamped=i in g.stamps
		var current=i==g.errands.active
		panel(x,y,494,91,ink if current else "ebdfc2",10)
		bold(x+23,y+35,tasks[i][0],22,milk if current else ink)
		txt(x+24,y+68,"  ·  ".join(tasks[i].slice(1)),17,muted if current else "475b52")
		if current and stamped:txt(x+279,y+40,"已盖章",15,muted)
		if current or stamped:
			panel(x+375,y+19,94,35,warm if current else red,8)
			bold(x+375,y+42,"本局" if current else "已集齐",16,ink if current else milk,94)
	txt(128,649,"←  →  逛店指南",16,red)
	txt(1030,649,"Esc  返回",17,red)
func list_hint(a):
	var needed=g.errands.progress(a)
	var missing="  ·  ".join(needed) if needed else "已集齐，记得结账盖章"
	panel(918,21,340,74,glass,12)
	bold(935,51,"清单    "+g.errands.info(a),17,warm)
	txt(1130,51,"按住 "+binding(KEY_L)+" 找货",14,milk,121)
	txt(935,77,missing,16,milk)
func beacon(point,label,color):
	var relative=point-g.cam.position
	var right=relative.dot(g.cam.basis.x)
	var forward=relative.dot(-g.cam.basis.z)
	var angle=atan2(right,forward)
	var inside=absf(angle)<.79
	var x=clampf(640.+sin(clampf(angle,-1.53,1.53))*505.,263.,1112.)
	var y=133. if inside else 236.
	if inside:
		var projected=g.cam.unproject_position(point+Vector3.UP*1.92)-position
		x=clampf(projected.x,263.,1112.)
		y=clampf(projected.y-28,142.,236.)
	var dx=0. if inside else (1. if right>0 else -1.)
	var v=Vector2(dx,1.-absf(dx))
	var origin=Vector2(x,y)+v*Vector2(76,18)
	draw_colored_polygon(PackedVector2Array([origin+v*9,origin+v.orthogonal()*6,origin-v.orthogonal()*6]),Color(color))
	panel(x-75,y-18,150,36,glass,12)
	bold(x-75,y+6,label+"  %d m"%ceili(Vector2(relative.x,relative.z).length()),16,color,150)
func aim_arc():
	if g.hand_age<.15 or g.inspect_cart:return
	var highlight="94f7cc" if g.prediction else ("ff9367" if g.near_wall else warm)
	var prev=Vector2.INF
	for j in g.dots.size():
		var d=g.dots[j]
		if not d.visible or g.cam.is_position_behind(d.position):continue
		var p=g.cam.unproject_position(d.position)-position
		if not Rect2(10,90,1260,548).has_point(p):continue
		if prev.is_finite() and prev.distance_squared_to(p)<64:continue
		prev=p
		draw_circle(p,5.,Color("163430cb"))
		draw_circle(p,3.25,Color(highlight if j%2==0 else milk))
	if g.range_end.is_finite() and not g.cam.is_position_behind(g.range_end):
		var pt=g.cam.unproject_position(g.range_end)-position
		if not Rect2(10,82,1260,564).has_point(pt):return
		draw_arc(pt,12.,0.,TAU,24,Color(ink),6,true)
		draw_arc(pt,12.,0.,TAU,24,Color(highlight),3,true)
		if g.prediction:
			for i in 4:
				var v=Vector2.from_angle(i*PI/2.+.7854)
				draw_line(pt+v*8,pt+v*19,Color(highlight),3,true)
		elif g.near_wall:
			for x in [-5,5]:draw_line(pt+Vector2(x,5),pt-Vector2(x,5),Color(highlight),2,true)
func hint_card(title,detail,shade=warm):
	var px=19
	while px>13 and g.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>290:px-=1
	var sub=16
	while sub>12 and g.font.get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,sub).x>290:sub-=1
	panel(918,623,338,76,"102c2cef",13)
	panel(930,639,4,44,shade,2)
	bold(948,654,title,px,shade)
	txt(948,681,detail,sub,milk)
func coach(a,v):
	if g.tips_changed:
		panel(925,613,330,84,glass,11)
		txt(931,637,"%s 推车   %s 刹停   %s 回正   %s 视角"%[move_keys(),binding(KEY_SPACE),binding(KEY_R),binding(KEY_V)],15,milk,318)
		txt(931,661,"%s取放    %s投掷    %s 看车"%[g.keys.mouse(true),g.keys.mouse(false),binding(KEY_TAB)],16,milk,318)
		txt(931,685,"靠近挂车    %s 切尾    %s 黄区结账"%[binding(KEY_Q),binding(KEY_E)],16,milk,318)
		return
	if g.counter(a):
		hint_card(binding(KEY_E)+"  结账锁定  ¥ %d"%v.y,"只结算连在一起的车筐")
	elif v.x==a.c.size()*4:
		hint_card("靠近空车，自动挂上","或按 "+binding(KEY_TAB)+" 看车，取出商品腾位置")
	elif g.last_load_time>0.:
		hint_card(g.last_load+"  已装车",binding(KEY_TAB)+" 看车    ·    按住 "+binding(KEY_L)+" 找清单商品","99efc6")
	elif g.focus and g.focus.owner!=null:
		hint_card(g.keys.mouse(true)+"  取出"+g.focus.title,"按住 "+g.keys.mouse(false)+" 蓄力，松开投掷")
	elif g.focus and not g.place_for(a,g.focus):
		hint_card("大件需要同车两格","靠近空车扩容，或按 "+binding(KEY_TAB)+" 整理")
	elif g.focus and (v.x<1 or a.v.length()<1.):
		hint_card(g.keys.mouse(true)+"  把"+g.focus.title+"装车",move_keys()+" 推车    ·    "+binding(KEY_SPACE)+" 刹停    ·    "+binding(KEY_F1)+" 操作")
	else:
		hint_card(move_keys()+"  推车，鼠标瞄准",g.keys.mouse(true)+" 装车    ·    回黄区按 "+binding(KEY_E)+" 结账")
func throw_coach(a):
	var left=g.keys.mouse(true)
	var right=g.keys.mouse(false)
	var room=g.place_for(a,g.hand)>0
	var cancel=left+(" 装车" if room else " 取消蓄力")
	if g.guarding():
		hint_card("贵重商品  ·  按住至金圈亮起","现在松开会留在手上    ·    "+cancel)
	elif g.charge<0:
		hint_card("按住"+right+"瞄准，松开投掷",cancel if room else "车筐已满，靠近空车扩容")
	else:
		var label="蓄力  %d%%"%roundi(g.charge*100.)
		var hue=warm
		if g.prediction:
			label="瞄向 "+g.prediction+"  ·  "+label
			hue="94f7cc"
		elif g.near_wall:
			label="前方太近  ·  先转身"
			hue="ffad80"
		elif g.hand.price>=150 and g.keys.protect:label="已解锁  ·  "+label
		hint_card(label,"松开"+right+"投出    ·    "+cancel,hue)
func game_ui(a):
	var v=g.stats(a)
	panel(22,21,233,78,glass,14)
	bold(39,57,"¥ %d"%v.y,27,warm if g.hud_flash>0 else chalk)
	txt(165,55,"%d / %d 格"%[v.x,4*a.c.size()],16,milk)
	for i in a.c.size():
		for j in 4:panel(41+i*50+j*11,72,9,9,warm if j<g.used(a.c[i]) else "61837d",2)
	panel(579,22,122,51,red if g.time<=10 else glass,22)
	bold(579,57,"01  00" if g.time>59. else "00  %02d"%ceili(g.time),24,milk,122)
	draw_circle(Vector2(641,43),2,Color(milk))
	draw_circle(Vector2(641,53),2,Color(milk))
	if g.event>=0 and not a.done:
		panel(715,27,149,41,glass,12)
		draw_circle(Vector2(735,47),6.,Color(g.colors[g.event]))
		bold(750,54,g.zones[g.event]+"专区  ×2",17,warm)
	if not a.done:
		var pt=g.reticle()-position
		draw_circle(pt,4,Color("1429229f"))
		draw_circle(pt,2.3,Color.WHITE)
		if g.focus and not g.hand:
			var target=g.cam.unproject_position(g.focus.n.global_position)-position
			for i in 4:
				var d=PI*i/2
				draw_arc(target,25,d-.35,d+.35,12,Color("35270788"),5,true)
				draw_arc(target,25,d-.35,d+.35,12,Color("ffda71"),2.4,true)
		var f=g.hand if g.hand else g.focus
		if f:
			panel(22,107,233,59,glass,9)
			bold(40,131,("金标 · " if f.has("gold") else "")+f.title,17,warm if f.has("gold") else chalk)
			txt(182,131,"¥%d"%f.price,16,warm)
			var hint="手持" if g.hand else "取出"
			var warn=false
			if f.owner==null or g.hand:
				var slot=g.place_for(a,f)
				if slot:hint="装入 %d 车"%slot
				else:
					warn=true
					var free=int(4*a.c.size()-v.x)
					hint="已满 · 挂车" if free==0 else ("还差 1 格" if free==1 else "空格分散")
			txt(40,154,"%s kg   ·   %d 格   ·   %s"%[f.mass,f.size,hint],14,warm if warn else muted)
		if not g.inspect_cart and g.charge<0:
			if g.time<=15. and not g.counter(a):beacon(Vector3(0.,0.,18.),"收银台",warm)
			elif g.missing_timer>0. and g.dropped_cart:
				beacon(g.dropped_cart.n.position,"掉队副车","a8efc5")
		if g.charge>=0:
			aim_arc()
			if g.hand and g.hand.price>=150 and g.keys.protect:
				draw_arc(pt,31,-PI/2,TAU*.30-PI/2,28,Color("143733"),8,true)
				draw_circle(pt+Vector2.from_angle(TAU*.30-PI/2)*31,4.,Color(warm))
			draw_arc(pt,31,-PI/2,TAU*g.charge-PI/2,50,Color(muted if g.guarding() else warm),4,true)
			if g.guard_ping>0:
				draw_arc(pt,32.+g.motion*46.*(.22-g.guard_ping),0.,TAU,52,Color(warm,g.guard_ping*4.),3,true)
		var msg=""
		if g.ttl>0:msg=g.toast
		if g.counter(a):msg=binding(KEY_E)+"    确认结账   ·   锁定 ¥ %d"%v.y
		if a.stun>0:msg="让一让，刹不住啦！"
		if msg:
			panel(437,85,406,40,glass,20)
			txt(437,112,msg,18,warm,406)
	else:
		var who=g.people[g.watching]
		var total=g.stats(who).y
		panel(376,610,528,86,glass,17)
		bold(376,645,"已锁定  ¥ %d   /   正在看%s  ¥ %d"%[a.score,g.names[g.watching],total],21,warm,528)
		txt(376,677,binding(KEY_TAB)+" 换人     ·     "+binding(KEY_SPACE)+" 快进到排名",17,milk,528)
	if g.keys.down(KEY_L) and not a.done and not g.inspect_cart:guide.draw(self,g,a)
	else:map_draw()
	if g.impact>0:
		var c=Color("ed5a3e",g.impact)
		for j in 9:draw_rect(Rect2(j-position.x,j-position.y,1280+position.x*2-2*j,720+position.y*2-2*j),c,false,2.)
	if not a.done and not g.inspect_cart and (g.time>55. or g.keys.down(KEY_L)):list_hint(a)
	if g.keys.down(KEY_L):
		if not a.done:g.specials.draw(self,g)
		panel(1026,106,232,143,glass)
		for i in 4:
			var b=g.people[i]
			txt(1046,137+31*i,"%s     ¥ %-4d   %s"%[g.names[i],b.score if b.done else g.stats(b).y,"离场" if b.done else "在场"],17)
	if a.done:return
	if g.inspect_cart:
		panel(395,654,490,45,glass,22)
		var hint=g.keys.mouse(true)+"放回   ·   "+g.keys.mouse(false)+"投掷" if g.hand else "滚轮换车   ·   点击举起"
		txt(395,684,"第 %d 辆   /   %s   ·   %s 返回"%[g.back+1,hint,binding(KEY_TAB)],18,warm,490)
	elif g.hand:throw_coach(a)
	elif g.show_help():coach(a,v)
func _draw():
	if not g or not g.people.size():return
	if g.catalog:album()
	elif g.settings:settings_screen()
	elif g.mode==0:landing()
	elif g.mode==2:results(g.people[0])
	elif g.mode==3:
		panel(0,0,1280,720,"0a242699",0)
		panel(415,131,450,477,ink,14)
		bold(454,203,"点击继续以控制鼠标" if g.lock_warning else "歇一歇",28 if g.lock_warning else 38)
		txt(456,233,"%s 找货    ·    %s 视角    ·    %s 操作提示"%[binding(KEY_L),binding(KEY_V),binding(KEY_F1)],15,muted)
		buttons()
	else:game_ui(g.people[0])

