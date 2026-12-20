extends RefCounted
# A reusable print layout in a 1280 x 720 safe area. The preview uses the game camera.
const INK="103f3b"
const PAPER="fff3d2"
const WHITE="fffbea"
const TOMATO="dd4329"
const MANGO="ffbc34"
const BUTTONS=[Rect2(65,424,430,79),Rect2(65,528,170,54),Rect2(246,528,126,54),Rect2(383,528,112,54)]
const FACES=[Rect2(693,585,239,80),Rect2(943,585,239,80)]
var face=-1
var dragging=false
var spin=.0
var swivel=.0
var reaction=1.
var focus=[1.,0.,0.,0.]
var display:Node3D
var header=preload("res://MarketSC-Bold.ttf")
var face_type=preload("res://MarketSC-Bold.ttf")
var pointing=false

func step(g,dt):
	g.wardrobe.elapsed+=dt
	for i in 4:
		focus[i]=move_toward(focus[i],1. if g.menu_idx==i else 0.,dt*9.)
	reaction=minf(1.,reaction+dt*2.85)
	swivel=lerpf(swivel,spin,1.-exp(-dt*18.))
	if dragging and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		dragging=false

func reset():
	face=-1
	dragging=false
	spin=0.
	if pointing:
		pointing=false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func prepare(g):
	# Only copies of visual meshes are displayed in the shop-window scene.
	# No gameplay goods, ownership or points are touched.
	display=Node3D.new()
	g.people[0].c[0].n.add_child(display)
	for prop in [
		["西瓜",Vector3(.19,.91,-.25),Vector3(.15,-.88,.19)],
		["生菜",Vector3(-.21,.87,.135),Vector3(.49,1.,-.25)],
		["法棍",Vector3(-.265,1.048,-.282),Vector3(-.12,PI-.55,-.07)],
		["辣椒",Vector3(.195,.87,.151),Vector3(.19,.71,-.21)]]:
		var m=MeshInstance3D.new()
		m.mesh=g.kitchen.cache[prop[0]]
		m.position=prop[1]
		m.rotation=prop[2]
		display.add_child(m)

func frame(g):
	var cam=g.cam
	var p=g.people[0].body.position
	var tall=g.avatar==1
	var v=swivel+.303+g.motion*(.094*sin(g.menu_age*.72)+.28*sin(reaction*PI))
	var wide=g.hud.position.x
	var zoom=smoothstep(.03,.86,absf(swivel))
	var height=720.+g.hud.position.y*2.
	var radius=3.08+.05*g.motion*sin(g.menu_age*.77)
	var target=p+Vector3(0,1.197-zoom*.5,-.08)
	cam.fov=rad_to_deg(2.*atan(((1.17 if tall else 1.117)+.53*zoom)*height/720./radius))
	cam.position=target+Vector3(sin(v),.175,-cos(v)).normalized()*radius
	cam.look_at(target)
	cam.position-=cam.basis.x*(.54+.00023*wide+.692*zoom)
	if display:display.visible=true

func input(g,e,key):
	var closet=g.wardrobe
	var over=not g.guest_scene and e is InputEventMouse and closet.ENTRY.has_point(e.position)
	closet.hover=7 if over else -1
	if not g.guest_scene and (key==KEY_C or (over and e is InputEventMouseButton and e.pressed and e.button_index==1)):
		closet.enter(g)
		return true
	if key in [KEY_LEFT,KEY_A,KEY_RIGHT,KEY_D]:
		g.choose_avatar(1-g.avatar)
		return true
	if e is InputEventMouseMotion or e is InputEventMouseButton:
		face=-1
		for i in 2:
			if FACES[i].has_point(e.position):face=i
		var hot=over or face!=-1 or BUTTONS.any(func(r):return r.has_point(e.position))
		var can_turn=e.position.x>590 and e.position.y<570
		var shape=Input.CURSOR_DRAG if dragging else (Input.CURSOR_POINTING_HAND if hot else (Input.CURSOR_MOVE if can_turn else Input.CURSOR_ARROW))
		if Input.get_current_cursor_shape()!=shape:Input.set_default_cursor_shape(shape)
		pointing=shape!=Input.CURSOR_ARROW
		if e is InputEventMouseButton and e.button_index==1:
			if not e.pressed:
				dragging=false
				return false
			if face>=0:
				g.choose_avatar(face)
				return true
			if can_turn:
				dragging=true
				return true
		if e is InputEventMouseMotion and dragging:
			spin+=e.relative.x*.0068
			return true
	return false

func text(h,x,y,what,px,ink,span=-1):
	h.draw_string(face_type,Vector2(x,y),what,HORIZONTAL_ALIGNMENT_CENTER if span>0 else HORIZONTAL_ALIGNMENT_LEFT,span,px,Color(ink))
func disc(h,x,y,r,c):
	h.draw_circle(Vector2(x,y),r,Color(c),true,-1.,true)
func stroke(h,p,col,w):
	h.draw_polyline(PackedVector2Array(p),Color(col),w,true)
func poly(h,p,col):
	h.draw_colored_polygon(PackedVector2Array(p),Color(col))
func glint(h,x,y,r,c):
	var pts=[]
	for j in 8:
		pts.append(Vector2(x,y)+Vector2(r if j%2==0 else r*.30,0).rotated(j*PI/4.)*Vector2(.78,1.04))
	poly(h,pts,c)
func symbol(h,which,x,y,c):
	var a=Vector2(x,y)
	h.draw_set_transform(a)
	match which:
		0:
			stroke(h,[Vector2(-20,-15),Vector2(-13,-15),Vector2(-8,7),Vector2(13,7),Vector2(17,-8),Vector2(-10,-8)],c,3.8)
			for u in [-5,10]:disc(h,u,14,3.75,c)
			stroke(h,[Vector2(-4,-2),Vector2(10,-2)],c,2.)
		1:
			for u in [-1,1]:
				stroke(h,[Vector2(0,-8),Vector2(4*u,-10),Vector2(12*u,-10),Vector2(12*u,8),Vector2(6*u,8),Vector2(0,10),Vector2(0,-8)],c,2.35)
		2:
			for u in 8:
				var v=Vector2.from_angle(u*PI/4.)
				stroke(h,[v*8,v*12],c,4)
			h.draw_arc(Vector2.ZERO,7.5,0.,TAU,32,Color(c),4.,true)
		3:
			h.draw_arc(Vector2.ZERO,11.,0.,TAU,32,Color(c),2.5,true)
			text(h,-7,7,"?",17,c,14)
	h.draw_set_transform(Vector2.ZERO)

func portrait(h,i,x,y,size,custom):
	h.draw_set_transform(Vector2(x,y),0,Vector2.ONE*size)
	var dark="263741"
	disc(h,0,0,32,MANGO)
	if i==0:
		disc(h,0,22,18,TOMATO)
		disc(h,0,-19,11,dark)
		disc(h,0,-20,9,WHITE)
		disc(h,0,-1,22,dark)
		disc(h,0,-2,20,"ded6c7")
		disc(h,0,4,17,"ffc393")
		for j in [-1,1]:
			disc(h,9*j,-12,9,WHITE)
			disc(h,9*j,6,9.4,dark)
			disc(h,9*j,6,6.6,"ffdfbd")
			disc(h,9*j,6,2.8,dark)
		disc(h,0,-14,8,WHITE)
		disc(h,-13,-16,5,TOMATO)
		disc(h,-13,-16,2,MANGO)
		h.draw_arc(Vector2(0,12),4,0.,PI,12,Color(dark),2.,true)
	else:
		disc(h,0,3,24,dark)
		for s in [-1,1]:
			disc(h,s*7,6,12,WHITE)
			disc(h,s*8,4,4.7,dark)
			disc(h,s*8-1,2,1.65,WHITE)
			disc(h,s*14,9,3,"fe9392")
		poly(h,[Vector2(-7,8),Vector2(0,4),Vector2(7,8),Vector2(0,14)],"f5932c")
		h.panel(-17,17,34,8,"25a398" if custom else TOMATO,4)
		disc(h,0,-21,10,"91bf38" if custom else "ff7f15")
		disc(h,-3,-24,2.8,"ffce57")
		disc(h,6,-30,5,"567f31")
	h.draw_set_transform(Vector2.ZERO)


func logotype(h):
	var letters=[["老",60,214,-.094,128],["奶",202,208,-.037,131],["抢",345,205,.052,126],["超",70,344,-.062,132],["市",222,345,.032,128]]
	for layer in 4:
		for i in 5:
			var f=letters[i]
			var pos=Vector2(f[1],f[2]+[9.,0.,0.,0.][layer])
			h.draw_set_transform_matrix(Transform2D(f[3],Vector2(1.,1.),-.075,pos))
			var color=Color(INK if i<3 else TOMATO)
			if layer<3:
				h.draw_string_outline(header,Vector2.ZERO,f[0],HORIZONTAL_ALIGNMENT_LEFT,-1,f[4],[13,11,4][layer],[Color("db9827"),Color(WHITE),color][layer])
			else:
				h.draw_string(header,Vector2.ZERO,f[0],HORIZONTAL_ALIGNMENT_LEFT,-1,f[4],color)
	h.draw_set_transform(Vector2.ZERO)
	# A rotary die-cut price seal.
	h.draw_set_transform(Vector2(435,290),.13)
	for i in 2:
		var pts=[]
		for q in 36:pts.append(Vector2.from_angle(q*TAU/36.)*((69. if not q%2 else 59.)-i*6.))
		poly(h,pts,WHITE if not i else INK)
	text(h,-51,7,"60",51,MANGO,102)
	text(h,-38,32,"秒抢购",17,WHITE,76)
	h.draw_set_transform(Vector2.ZERO)

func paper(h,with_title=true):
	var top=-h.position.y
	var end=720.-top
	var left=-h.position.x
	for i in 3:
		var edge=[600.,588.,575.][i]
		var tint=["143f397e",INK,PAPER][i]
		var pts=[Vector2(left,top),Vector2(edge-top*.077,top)]
		for j in range(floori(top/18.)+1,ceili(end/18.)):
			pts.append(Vector2(edge-j*18.*.077+(4. if j%2 else -4.),j*18))
		pts.append(Vector2(edge-end*.077,end))
		pts.append(Vector2(left,end))
		poly(h,pts,tint)
	for row in range(floori(top/18),ceili(end/18)):
		for col in range(floori(left/18),31):
			var x=col*18+(9 if row%2 else 0)
			var y=18*row
			if (x>493.-y*.05 and x<560.-y*.077) or x<40. or y<13 or y>692:
				h.draw_circle(Vector2(x,y),2.25,Color("eab96f64"))
	# Canvas awning
	for j in range(floori(left/50.),11):
		var x=j*50.
		var hue=TOMATO if j%2 else "f7ba39"
		h.draw_rect(Rect2(x,top,50,top*-1.+3),Color(hue))
		h.draw_circle(Vector2(x+25,1),25,Color(hue),true,-1.,true)
		h.draw_rect(Rect2(x,top,50,top*-1.+5),Color(hue))
	# little sprout logomark
	disc(h,80,66,15,TOMATO)
	stroke(h,[Vector2(72,54),Vector2(80,57),Vector2(89,52)],INK,4.)
	stroke(h,[Vector2(80,55),Vector2(78,47)],INK,4.)
	disc(h,74,64,2.8,WHITE)
	text(h,104,75,"惠民鲜市",23,INK)
	h.panel(212,50,73,30,INK,6)
	text(h,212,72,"试玩版",16,PAPER,73)
	for i in 3:h.panel(302,55+i*9,181-i*7,4,["d34b32","ed9f28","227464"][i],2)
	if with_title:logotype(h)

func paint(h,g):
	paper(h,not g.wardrobe.opened)
	if g.wardrobe.opened:
		g.wardrobe.paint(h,g)
		return
	text(h,70,394,"把货装上车，时间到前冲回收银台！",22,INK)
	for i in 4:
		var r=BUTTONS[i]
		var k=focus[i]
		var x=r.position.x
		var y=r.position.y-4.*k
		var w=r.size.x
		var z=r.size.y
		var dark=INK
		var bg=TOMATO if not i else MANGO if k>.4 else WHITE
		h.panel(x,y+4.+k*3,w,z,dark,16)
		h.panel(x,y,w,z,dark,16)
		h.panel(x+3,y+3,w-6,z-6,bg,13)
		if not i:
			symbol(h,0,x+52,y+38,WHITE)
			text(h,x+106,y+52,"开始抢购",35,WHITE)
			h.panel(x+310,y+20,93,39,"b32f1b",10)
			text(h,x+309,y+47,"Enter  ↵",19,WHITE,94)
		else:
			symbol(h,i,x+27,y+26,dark)
			text(h,x+46,y+35,["","街坊手册","设置","帮助"][i],21,dark,w-55)
	for i in 34:h.panel(67.+i*12.7,619,7,2,"9b946f",0)
	h.txt(68,659,"单局最高",18,INK)
	text(h,156,661,"¥ %d"%g.best_score,25,INK)
	h.txt(290,659,"已玩  %d  局"%g.games,18,INK)
	for i in 26:h.panel(421+i*2.68,641,1+i%3*.41,21,INK,0)
	# Character tickets form a single switch, separated from navigation.
	var t=g.menu_age*g.motion
	for v in [Vector3(674,139,23),Vector3(696,114,10),Vector3(1107,304,18)]:
		glint(h,v.x,v.y+sin(t*3+v.z)*5,v.z,WHITE)
		glint(h,v.x,v.y+sin(t*3+v.z)*5,v.z*.66,MANGO)
	if not g.guest_scene:g.wardrobe.entry(h,self)
	else:
		h.panel(770,537,330,34,"103b37e8",16)
		text(h,770,561,"←  →   换角色      ·      拖动看一圈",17,WHITE,330)
	for i in 2:
		var sel=g.avatar==i
		var r=FACES[i]
		var x=r.position.x
		var y=r.position.y-(4 if face==i else 0)-(6 if sel else 0)
		h.panel(x,y+6,239,80,INK,40)
		h.panel(x,y,239,80,INK,40)
		h.panel(x+3,y+3,233,74,MANGO if sel else WHITE,37)
		portrait(h,i,x+44,y+40,.91,g.bird_name!="橘宝")
		text(h,x+78,y+50,["桂芬奶奶","企鹅橘宝" if g.bird_name=="橘宝" else g.bird_name][i],24,INK,111)
		if sel:
			disc(h,x+206,y+40,14,INK)
			stroke(h,[Vector2(x+199,y+40),Vector2(x+204,y+45),Vector2(x+213,y+35)],WHITE,3)


