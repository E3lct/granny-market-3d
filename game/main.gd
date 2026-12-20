extends Node3D
const U=Vector3.UP
const F=Vector3.FORWARD
const R=Vector3.RIGHT
const zones=["生鲜","烘焙","日用","家电"]
const colors=["149e78","ed8240","377cbe","cd3853"]
var names=["桂芬","秀兰","阿珍","春花"]
const inks=["e93848","6547b6","17a888","f49421"]
var racks=[]
var people=[]
var loose=[]
var goods=[]
var cam=Camera3D.new()
var dropped_cart=null
var missing_timer=0.
var rescues=0
var duels=0
var stolen=0
var tips=false
var tips_changed=false
var keys=preload("res://bindings.gd").new()
var centering=false
func show_help():
	return tips if tips_changed else time>48. and games<2
func guarding():
	return hand!=null and hand.price>=150 and keys.protect and charge>=0. and charge<.30
func recenter(dt):
	var a=people[0]
	var target=atan2(-a.dir.x,-a.dir.z)
	var delta=angle_difference(yaw,target)
	# Capped angular speed and a soft stop. Direct mouse input wins.
	var step=minf(1.-exp(-dt*9.),dt*4.95/maxf(.001,absf(delta)))
	yaw=wrapf(yaw+delta*step,-PI,PI)
	pitch=lerpf(pitch,.257,1.-exp(-dt*8.))
	if absf(delta)<.002 and absf(pitch-.257)<.002:
		yaw=target
		pitch=.257
		centering=false

var hud=preload("res://hud.gd").new()
var font=preload("res://MarketSC.ttf")
var time=60.0
var mode=0
var yaw=0.0
var pitch=.257
var focus=null
var test=false
var mats={}
var meshes={}

func shape(parent,p,s,col,ball=false):
	var n=MeshInstance3D.new()
	if not meshes.has(ball):meshes[ball]=SphereMesh.new() if ball else BoxMesh.new()
	n.mesh=meshes[ball]
	if ball and n.mesh.rings!=6:
		n.mesh.radial_segments=12
		n.mesh.rings=6
	if not mats.has(col):
		var m=StandardMaterial3D.new()
		m.albedo_color=Color(col)
		m.roughness=.62
		mats[col]=m
	n.material_override=mats[col]
	if s.length()<.55:n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	n.position=p
	n.scale=s
	return n
func group(parent,p):
	var b=Node3D.new()
	parent.add_child(b)
	b.position=p
	return b
func bar(parent):
	var n=shape(parent,Vector3.ZERO,Vector3.ONE,"bd7240")
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.hide()
	return n
func cart(p):
	var n=group(self,p)
	return {n=n,poles=[bar(n),bar(n)],rig=cart_art.build(n),items=[],v=Vector3.ZERO,cool=0.}
func actor(i,p):
	var a={turn=0.,think=0.,guard=0.,last_probe=p,wait_time=0.,patrol=i,goal=null,path=[],exit=false,attack=0.,id=i,c=[cart(p)],v=Vector3.ZERO,dir=F,paid=false,done=false,score=0,stun=0.,body=group(self,p)}
	a.rig=visuals(i).build(a)
	a.body.position=p-F*1.43
	people.append(a)
	return a
func used(c):
	var total=0
	for g in c.items: total+=g.size
	return total
func stats(a):
	var x=Vector3.ZERO
	for c in a.c:
		for g in c.items: x+=Vector3(g.size,g.price,g.mass)
	return x
func place_for(a,g):
	for i in a.c.size():
		if used(a.c[i])+g.size<=4:return i+1
	return 0
func problem(a,g):
	var left=int(4*a.c.size()-stats(a).x)
	if left==0:return "满车了！靠近空车扩容，或取货投掷"
	if g.size==2 and left==1:return "还差 1 格，先腾位置或挂车"
	return "空格分散，大件需要同一辆车有 2 格"
func pack(a,g):
	if a.done or (g.owner!=null and not (a.id==0 and is_same(g,hand) and g.owner is String and g.owner=="hand")):return false
	for c in a.c:
		if used(c)+g.size>4: continue
		if g.has('reserve'):g.reserve.hide()
		g.n.show()
		g.owner=c
		specials.sold(g)
		g.model.cast_shadow=1
		c.items.append(g)
		g.packed_at=time
		var origin=g.n.global_position
		g.n.reparent(c.n,true)
		cart_art.insert(c.rig,g,origin)
		if a.id==0:
			sound_at(0,c.n.position,-5.)
			sound_at("heavy" if g.size==2 else "fruit",c.n.position+U,-2.,clampf(1.18-g.mass*.02,.79,1.24))
		return true
	return false
func settle(a):
	if a.done:return
	if a.id==0:
		charge=-1
		inspect_cart=false
		if hand:
			hand.n.hide()
			hand.owner="unpaid"
			hand=null
		for dot in dots:dot.hide()
	a.done=true
	a.paid=time>0
	a.score=int(stats(a).y) if time>0 else 0
	for c in a.c: c.n.hide()
	a.body.hide()
	if not a.id:
		errands.settle(self,a)
		best_score=maxi(best_score,a.score)
		games+=1
		if a.paid:
			for car in a.c:
				for item in car.items:
					if not item.idx in collection:
						collection.append(item.idx)
						new_items+=1
		save_game()
func stock():
	var idx=[0,0,0,0]
	var rows=FileAccess.get_file_as_string("res://items.txt").strip_edges().split("\n")
	for batch in 4:
		idx=[0,0,0,0]
		for line in rows:
			var t=line.strip_edges().split(",")
			var i=zones.find(t[0])
			for side in [-1,1]:
				var k=idx[i]
				var p=racks[i+batch*4]+Vector3((k%6-2.5)*1.05,.72+floor(k/6.)*.94,side*.69)
				if i==3:
					var offsets=[-2.32,-.81,.54,1.58,2.63,.50,1.14,1.48,1.82,2.16,2.765]
					p.x=racks[i+batch*4].x+offsets[k]
					p.y=.72 if k<5 else 1.66
					if k==1:p.z-=side*.1
				var g={n=group(self,p),title=t[1].replace("电饭锅","电饭煲"),price=roundi(float(t[2])*float(t[3])/100),mass=float(t[4]),size=int(t[5]),owner=null,rack=i+batch*4,zone=i,side=side,pos=p}
				goods.append(g)
				product(g)
			idx[i]+=1
func sign3(parent,p,t,size,color="fff9df",angle=0.):
	var l=Label3D.new()
	parent.add_child(l)
	l.font=font
	l.font_size=64
	l.pixel_size=size/64.
	l.outline_size=0
	l.text=t
	l.modulate=Color(color)
	l.position=p
	l.rotation.y=angle
	l.double_sided=false
	return l
func box(n,x,y,z,w,h,d,col):
	return shape(n,Vector3(x,y,z),Vector3(w,h,d),col)
func oval(n,x,y,z,w,h,d,col):
	return shape(n,Vector3(x,y,z),Vector3(w,h,d),col,true)
const navy="173852"
const cream="fff8e1"
const gold="ffbe26"
var kitchen=preload("res://products.gd").new()
func product(g):
	var idx=int((goods.size()-1)/2.)%43
	var tag=group(self,Vector3(g.pos.x,g.pos.y-.35,racks[g.rack].z+g.side*1.04))
	if g.side<0:tag.rotation.y=PI
	g.idx=idx
	g.label=kitchen.print_label(tag,idx,true)
	if g.zone==3 and g.size==1:tag.scale.x=.421
	kitchen.make(g,idx)
	if g.title in ["电视机","洗衣机"]:
		g.n.position.y+=.004
		g.pos=g.n.position
	# Matching reserve stock on deeper shelves is sold as a single multipack.
	if g.zone!=3 and g.size==1 and g.title not in ["生菜","西瓜","帝王蟹","鸭蛋","掌中宝","酱味大鸡"]:
		var rear=g.n.duplicate()
		add_child(rear)
		rear.position=g.pos+Vector3(.17,0,-.421*g.side)
		rear.scale=Vector3(.91,1.,.86)
		g.reserve=rear
		rear.rotation.y+=.065*g.side
		for part in rear.get_children():
			if part is MeshInstance3D:
				part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				part.visibility_range_end=10.

func _exit_tree():
	if music:music.stop()
	for player in sounds:player.stop()
	for g in goods:g.owner=null
	for a in people:a.goal=null
var cart_art=preload("res://cart_rig.gd").new()
var avatar=0
var outfit_id=""
var wardrobe=preload("res://wardrobe.gd").new()
var front=preload("res://shopfront.gd").new()
@export_group("自制分件模型")
@export var guest_scene:PackedScene
@export var guest_name:String="橘宝"
var bird_name="橘宝"
var guest_problems=PackedStringArray()
func configure_guest():
	if guest_scene==null:return
	guest_problems=preload("res://custom_shopper.gd").issues(guest_scene)
	if not guest_problems.is_empty():
		print("自制角色未加载，保留橘宝。"," / ".join(guest_problems))
		return
	bird.model_scene=guest_scene
	var label=guest_name.strip_edges().replace("\n","").replace("\r","").replace("\t","").left(4)
	if not label.is_empty():bird_name=label

var bird=preload("res://penguin_rig.gd").new()
var avatars={}
func visuals(id):
	return bird if id==0 and avatar==1 and bird else humans

func choose_avatar(id):
	if mode!=0 or settings or catalog or not id in [0,1]:return
	menu_idx=0
	front.spin=0.
	front.reaction=0.
	if avatar==id:return
	avatar=id
	names[0]=["桂芬",bird_name][avatar]
	var a=people[0]
	var old=a.body
	avatars[1-avatar]=[a.body,a.rig]
	old.hide()
	if avatars.has(avatar):
		a.body=avatars[avatar][0]
		a.rig=avatars[avatar][1]
		a.body.show()
	else:
		a.body=group(self,old.position)
		a.rig=visuals(0).build(a)
	# Switching a model must not tick suspension, cargo, steering or the AI.
	view()
	sound(3 if avatar else 0)
	save_game()

var humans=preload("res://people_rig.gd").new()
var supermarket=preload("res://shop_rig.gd").new()
func _ready():
	connect_browser()
	profile()
	restore_web_look()
	configure_guest()
	wardrobe.restore(self)
	names[0]=["桂芬",bird_name][avatar]
	errands.choose(self)
	rng_game.randomize()
	get_tree().auto_accept_quit=false
	add_child(cam)
	cam.near=.034
	cam.far=85.
	for offset in [Vector2.ZERO,Vector2(9.85,0),Vector2(0,8),Vector2(9.85,8)]:
		for x in [-1,1]:
			for z in [1,-1]:
				var p=Vector3(x*(5.65+offset.x),0,z*(4.5+offset.y))
				racks.append(p)
	supermarket.build(self,cam,racks,font)
	quality()
	stock()
	actor(0,Vector3(-4.075,0,15.56))
	add_child(hud)
	hud.g=self
	get_viewport().size_changed.connect(refresh_layout)
	refresh_layout()
	setup()
	front.prepare(self)
	make_audio()
	prepare_shop_audio()
	for j in 34:
		var dot=oval(self,0,-10,0,.068,.068,.068,"f15b3d" if j%2 else "ffdf67")
		dot.hide()
		dots.append(dot)
	if get_tree().get_meta("instant",false):
		get_tree().set_meta("instant",false)
		play(false)
	view()
	dress(.016)
	if browser:browser.marketReady()
func setup():
	grid.region=Rect2i(-44,-44,89,89)
	grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x in range(-44,45):
		for z in range(-44,45):
			var p=Vector3(x,0,z)*.5
			grid.set_point_solid(Vector2i(x,z),p!=constrain(p,.78))
	actor(1,Vector3(5,0,16))
	actor(2,Vector3(-6,0,-8))
	actor(3,Vector3(5,0,-8))
	for p in [Vector3(-8,0,16),Vector3(12,0,16),Vector3(-15,0,-8),Vector3(15,0,-8),Vector3(0,0,12),Vector3(0,0,-16),Vector3(-7,0,8),Vector3(8,0,8),Vector3(-10,0,-2),Vector3(10,0,-3),Vector3(0,0,-9),Vector3(0,0,1)]:
		loose.append(cart(p))
var music=AudioStreamPlayer.new()
var music_level=.37
var lightweight=true
var fullscreen=false
var difficulty=1
var collection=[]
var stamps=[]
var specials=preload("res://specials.gd").new()
var errands=preload("res://errands.gd").new()
var catalog=false
var new_items=0
var menu_age=0.
var impact=0.
const prefs=["sensitivity","fov","volume","motion","best_score","games","first","fullscreen","music_level","lightweight","collection","difficulty","stamps","avatar","outfit_id"]
var clean_view=false
var first=true
var cfg=ConfigFile.new()
var sensitivity=1.0
var fov=74.
var volume=.68
var motion=.3
var best_score=0
var games=0
var menu_idx=0
var settings=false
var restart=false
var quitting=false
var entries=[]
var hud_flash=0.
var reach=0.
var reach_point=Vector3.ZERO
var lift_view=0.
var carrying_view=0.
var hand_start=Vector3.ZERO
var hand_age=0.
var grab_timer=0.
var throw_amount=0.
var grab_point=Vector3.ZERO
var foot_time=0.
var finish_paid=false
var profile_path="user://gm3d-web-v1.ini"
var save_enabled=true
var wheel=0.
func save_game():
	if not save_enabled:return
	if browser and browser.marketStorageVersion==1 and not wardrobe.opened:
		browser.marketRemember(avatar,outfit_id)
	for prop in prefs:
		cfg.set_value("profile",prop,wardrobe.previous if prop=="avatar" and wardrobe.opened else get(prop))
	keys.store(cfg)
	cfg.set_value("meta","version",3)
	cfg.set_value("meta","complete",true)
	var staging=profile_path+".temp"
	if cfg.save(staging)!=OK:
		push_warning("无法写入临时存档")
		return
	if valid_save(profile_path):
		# Retain the last valid generation while replacing a profile.
		if DirAccess.copy_absolute(profile_path,profile_path+".bak")!=OK:
			push_warning("未能备份上一次存档")
	if DirAccess.rename_absolute(staging,profile_path)!=OK:
		push_warning("未能写入正式存档，本次保存保留在临时文件")
func valid_save(path):
	if not FileAccess.file_exists(path):return false
	var previous=ConfigFile.new()
	return previous.load(path)==OK and previous.has_section("profile") and (not previous.has_section("meta") or previous.get_value("meta","complete",false)==true)
func restore_profile():
	for suffix in ["",".temp",".bak"]:
		var path=profile_path+suffix
		if not valid_save(path):continue
		if cfg.load(path)==OK:
			load_preferences()
			return suffix
	return "new"
func load_preferences():
	keys.restore(cfg)
	for prop in prefs:
		var val=cfg.get_value("profile",prop,get(prop))
		if typeof(val)!=typeof(get(prop)):continue
		if val is float and not is_finite(val):continue
		if prop in ["collection","stamps"]:
			var entries_for_key=get(prop)
			for id in val:
				if id is int and id>=0 and id<(43 if prop=="collection" else 8) and id not in entries_for_key:
					entries_for_key.append(id)
		else:set(prop,val)
func profile():
	restore_profile()
	volume=clampf(volume,0.,1.)
	fov=clampf(fov,58,90)
	sensitivity=clampf(sensitivity,.25,2.5)
	avatar=avatar if avatar in [0,1] else 0
	difficulty=clampi(difficulty,0,2)
	games=clampi(games,0,999999)
	best_score=clampi(best_score,0,99999)
	music_level=clampf(music_level,0.,1.)
	motion=clampf(motion,0.,1.)
	add_child(music)
	if DisplayServer.get_name()!="headless":
		music.stream=preload("res://aisle.ogg")
		music.finished.connect(music.play)
		music.play()
	fullscreen=bool(browser.marketFullscreen) if browser else false
	apply_volume()
func quality():
	var viewport=get_viewport()
	viewport.msaa_3d=Viewport.MSAA_DISABLED if lightweight else Viewport.MSAA_2X
	for light in find_children("*","DirectionalLight3D",true,false):
		if not light.has_meta("cast"):light.set_meta("cast",light.shadow_enabled)
		light.shadow_enabled=light.get_meta("cast") and not lightweight
func apply_volume():
	music.volume_db=linear_to_db(maxf(.00001,music_level))
	AudioServer.set_bus_volume_db(0,linear_to_db(clampf(volume,0.0001,1.)))
func menu():
	if settings:return ["观察灵敏度","垂直视野","声音","镜头动感","默认视角","显示模式","音乐","画质","对手","按键与操作","返回"]
	if mode==3:return ["继续抢购","偏好设置","重新开局","返回首页","操作帮助"]
	if mode==2:return ["再抢一局","返回首页","操作帮助"]
	return ["开始抢购","街坊手册","偏好设置","操作帮助"]
func change_option(step):
	match menu_idx:
		0:sensitivity=clampf(snapped(sensitivity+.1*step,.1),.3,2.5)
		1:fov=clampf(fov+step*2,58,90)
		2:
			volume=clampf(volume+step*.05,0,1)
			apply_volume()
		3:motion=clampf(motion+step*.1,0,1)
		4:first=not first
		5:
			if browser:browser.marketToggle()
		6:
			music_level=clampf(music_level+.05*step,0.,1.)
			apply_volume()
		7:
			lightweight=not lightweight
			quality()
		8:difficulty=posmod(difficulty+step,3)
		9:keys.show()
		10:
			settings=false
			menu_idx=0
	sound(2)
	save_game()
func select_menu():
	front.reset()
	var item=menu()[menu_idx]
	if settings:
		change_option(1)
		return
	sound(0)
	match item:
		"继续抢购","开始抢购":play()
		"街坊手册":catalog=true
		"偏好设置":
			settings=true
			menu_idx=0
		"重新开局","再抢一局","返回首页":
			get_tree().set_meta("instant",item!="返回首页")
			get_tree().reload_current_scene()
		"操作帮助":
			if browser:browser.marketHelp()
func play(lock=true):
	if mode==0:
		front.reset()
		if front.display:front.display.hide()
		for pair in avatars.values():
			if pair[0]!=people[0].body:pair[0].free()
		avatars.clear()
		specials.open(self)
	mode=1
	menu_idx=0
	if not lock:
		pause_game()
		return
	if browser:
		browser.marketDenied=false
		waiting_for_lock=true
		lock_time=0.
		lock_warning=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	view()
func pause_game():
	if mode==1:
		mode=3
		waiting_for_lock=false
		settings=false
		menu_idx=0
		cancel_charge()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func shutdown():
	if quitting:return
	quitting=true
	save_game()
	for pl in get_children():
		if pl is AudioStreamPlayer or pl is AudioStreamPlayer3D:pl.stop()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(.12).timeout
	get_tree().quit()
func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and save_enabled and is_inside_tree():pause_game()
func _input(e):
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else 0
	if mode!=1:
		if e is InputEventMouse and hud.position!=Vector2.ZERO:
			e=e.duplicate()
			e.position-=hud.position
		if settings and keys.opened:
			keys.handle(self,e,key)
			return
		if catalog:
			if errands.page==1:
				if key in [KEY_DOWN,KEY_UP,KEY_W,KEY_S]:
					errands.active=posmod(errands.active+(1 if key in [KEY_DOWN,KEY_S] else -1),errands.lists.size())
					sound(0)
					return
				if e is InputEventMouseButton and e.pressed and e.button_index==1:
					for i in errands.lists.size():
						if Rect2(127+519*(i%2),190+106*floori(i/2.),494,91).has_point(e.position):
							errands.active=i
							sound(0)
							return
			if key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D,KEY_TAB] or (e is InputEventMouseButton and e.pressed and e.position.y<131 and e.position.x>375 and e.position.x<885):
				errands.page=1-errands.page
				return
			if key in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE] or (e is InputEventMouseButton and e.pressed):catalog=false
			return
		if mode==0 and not settings and wardrobe.opened:
			wardrobe.input(self,e,key)
			return
		if mode==0 and not settings and front.input(self,e,key):return
		if key==KEY_ESCAPE:
			if settings:
				settings=false
				menu_idx=0
			elif mode==3:return
			else:menu_idx=menu().size()-1
			return
		if mode==2 and key==KEY_SPACE:page=9.
		if key in [KEY_DOWN,KEY_S,KEY_UP,KEY_W]:
			menu_idx=posmod(menu_idx+(1 if key in [KEY_DOWN,KEY_S] else -1),menu().size())
		if key in [KEY_ENTER,KEY_KP_ENTER]:select_menu()
		if settings and key in [KEY_LEFT,KEY_RIGHT,KEY_A,KEY_D]:change_option(1 if key in [KEY_RIGHT,KEY_D] else -1)
		if e is InputEventMouseMotion or (e is InputEventMouseButton and e.pressed and e.button_index==1):
			for i in menu().size():
				if hud.button_rect(i).has_point(e.position):
					menu_idx=i
					if e is InputEventMouseButton:
						if settings:change_option(-1 if e.position.x<hud.button_rect(i).get_center().x else 1)
						elif e.button_index==1:select_menu()
					break
		return
	if key==KEY_ESCAPE:
		pause_game()
		return
	if waiting_for_lock or (browser and not browser.marketLocked):return
	key=keys.translate(key)
	if people[0].done:
		if key==KEY_TAB:switch_spectator()
		if key==KEY_SPACE:skip_wait=true
		return
	if e is InputEventMouseMotion:
		if inspect_cart:
			cursor=(cursor+e.relative*sensitivity).clamp(hud.position+Vector2(20,20),hud.position+Vector2(1260,700))
		else:
			var delta=(e.screen_relative if e.screen_relative.length_squared()>0 else e.relative)*sensitivity*.00235
			if delta.length_squared()>.000001:centering=false
			if keys.inverted:delta.y=-delta.y
			yaw=wrapf(yaw-delta.x,-PI,PI)
			pitch=clampf(pitch+delta.y,-1.12,1.51)
		return
	if key==KEY_H:clean_view=not clean_view
	if key==KEY_F1:
		tips=not show_help()
		tips_changed=true
	if key==KEY_R:
		inspect_cart=false
		centering=true
	if key==KEY_V:
		first=not first
		inspect_cart=false
		save_game()
	if key==KEY_TAB:
		cancel_charge()
		centering=false
		inspect_cart=not inspect_cart
		back=0
		cursor=hud.position+Vector2(640,360)
	if key==KEY_E:
		if counter(people[0]):
			settle(people[0])
			duck=1.5
			sound(3)
			sound_at("lock",cam.position+F,-3.)
		else:notice("请到南侧黄色收银区结账")
	if key==KEY_Q:cut(people[0])
	if e is InputEventMouseButton:
		view()
		if keys.swapped and e.button_index in [1,2]:
			var click=e.duplicate()
			click.button_index=3-e.button_index
			action(click)
		else:action(e)
func counter(a):
	var p=a.c[0].n.position
	return abs(p.x)<3.5 and p.z>16.3 and p.z<20
func constrain(p,r):
	p.x=clampf(p.x,-21.45+r,21.45-r)
	p.z=clampf(p.z,-21.45+r,21.45-r)
	var slab=4.69+r-absf(p.x)
	if slab>0 and p.z>19.99-r:
		if slab<p.z-19.99+r:p.x=signf(p.x)*(4.69+r)
		else:p.z=19.99-r
	for b in racks:
		var d=p-b
		var dx=3.796+r-abs(d.x)
		var dz=1.03+r-abs(d.z)
		if min(dx,dz)>0:
			if dx<dz:p.x+=dx*(1 if d.x>=0 else -1)
			else:p.z+=dz*(1 if d.z>=0 else -1)
	return p
func rig_radius(dir):
	return .75+.145*absf(dir.x*dir.z*2.)
func front_clear(p,dir,freight):
	# Both washers use the forward brace. Offset the protective centre rather
	# than widening both sides past the available aisle.
	if freight==Vector3.ZERO:return constrain(p,rig_radius(dir))
	var nose=dir*freight.z
	var radius=freight.x+freight.y*absf(dir.x*dir.z*2.)
	return constrain(p+nose,radius)-nose
func pair_ok(p,dir,freight=Vector3.ZERO):
	return front_clear(p,dir,freight).distance_to(p)<.002 and constrain(p-dir*1.43,.39).distance_to(p-dir*1.43)<.002
func fix_pair(p,dir,freight=Vector3.ZERO):
	# Slide along each wall while preserving the distance from shopper to handle.
	for i in 3:
		var q=front_clear(p,dir,freight)
		var b=constrain(q-dir*1.43,.39)+dir*1.43
		p=b
		if q.is_equal_approx(b):break
	return p
func drive(a,w,dt):
	var n=a.c[0].n
	var old=n.position
	var heavy=1.+.14*(a.c.size()-1)+stats(a).z*.006
	a.stun=maxf(0,a.stun-dt)
	a.guard=maxf(0,a.guard-dt)
	var bot_driver=a.id!=0 or auto_play
	var brake=not bot_driver and (keys.down(KEY_SPACE) or inspect_cart)
	if a.stun>0 or brake:w=Vector3.ZERO
	var angle=atan2(-a.dir.x,-a.dir.z)
	var intended=angle
	if w.length()>.01:
		if bot_driver:intended=atan2(-w.x,-w.z)
		elif not centering and not keys.down(KEY_ALT):intended=yaw
	var spin=rotate_toward(angle,intended,(8.7 if bot_driver else 4.6)*dt/heavy)
	var next_dir=F.rotated(U,spin)
	a.turn=angle_difference(angle,spin)/dt
	var dest=Vector3.ZERO
	if bot_driver:dest=next_dir*w.length()*7.6/heavy
	else:
		var facing=a.dir if centering else F.rotated(U,yaw)
		var ahead=w.dot(facing)
		var stride=6.65 if ahead>=0 else 4.3
		if keys.down(KEY_SHIFT):stride*=1.32
		dest=(facing*ahead*stride+(w-facing*ahead)*4.95)/heavy
	var accel=22. if dest.length()>.01 else 17.
	if a.v.dot(dest)<0:accel=33.
	if brake:accel=48.
	if a.stun>0:accel=10.
	a.v=a.v.move_toward(dest,dt*accel/heavy)
	# Human turns around their eyes. The trolley sweeps ahead, never pulls the camera in an arc.
	var pivot=old if bot_driver else old+(next_dir-a.dir)*1.43
	var motion_delta=a.v*dt
	var freight=convoy.footprint(a.c[0])
	var corrected=fix_pair(pivot+motion_delta,next_dir,freight)
	if not pair_ok(corrected,next_dir,freight):
		var lo=0.
		var hi=1.
		for it in 6:
			var blend=(lo+hi)*.5
			var trydir=F.rotated(U,lerp_angle(angle,spin,blend))
			var trial_pivot=old if bot_driver else old+(trydir-a.dir)*1.43
			var probe=fix_pair(trial_pivot+motion_delta,trydir,freight)
			if pair_ok(probe,trydir,freight):lo=blend
			else:hi=blend
		next_dir=F.rotated(U,lerp_angle(angle,spin,lo))
		pivot=old if bot_driver else old+(next_dir-a.dir)*1.43
		corrected=fix_pair(pivot+motion_delta,next_dir,freight)
		if not pair_ok(corrected,next_dir,freight):
			next_dir=a.dir
			corrected=old
		a.turn=angle_difference(angle,atan2(-next_dir.x,-next_dir.z))/dt
	var rejection=pivot+motion_delta-corrected
	var before_assist=corrected
	# Guide a wheel caught on an end cap into the near aisle. Never steer a parked cart.
	if not bot_driver and w.length()>.1 and absf(rejection.z)>.001 and absf(w.z)>.76:
		for center in [-10.575,0.,10.575]:
			if absf(old.x-center)<1.46:
				corrected=fix_pair(Vector3(move_toward(corrected.x,center,dt*3.7),0,corrected.z),next_dir,freight)
				break
	if not bot_driver and w.length()>.1 and absf(rejection.x)>.001 and absf(w.x)>.76:
		for center in [-8.5,0.,8.5]:
			if absf(old.z-center)<2.85:
				corrected=fix_pair(Vector3(corrected.x,0,move_toward(corrected.z,center,dt*2.95)),next_dir,freight)
				break
	if not corrected.is_equal_approx(before_assist) and not pair_ok(corrected,next_dir,freight):
		corrected=before_assist
	if rejection.length()>.0001 and a.v.dot(rejection)>0:
		var normal=rejection.normalized()
		if a.v.dot(normal)>5 and a.id==0 and hud_flash<.01:
			sound_at(1,corrected)
			hud_flash=.18
		a.v=a.v.slide(normal)
	n.position=corrected
	a.dir=next_dir
	n.look_at(n.position+a.dir)
	a.body.position=n.position-a.dir*1.43
	a.body.rotation=n.rotation
	follow(a,dt)
var convoy=preload("res://trailer_rig.gd").new()
func follow(a,dt):
	convoy.follow(a,dt,racks)
func cut(a):
	if a.c.size()>1: detach(a,a.c.back(),-a.dir*5+R.rotated(U,yaw)*3)
func detach(a,c,v):
	if c==a.c[0] or not a.c.has(c):return
	a.c.erase(c)
	loose.append(c)
	c.cool=.78
	c.v=v
	c.previous=a.id
	if a.id==0:
		dropped_cart=c
		missing_timer=8.
		var lost_value=0
		for g in c.items:lost_value+=g.price
		notice("副车脱钩  ·  ¥ %d  跟着车走了"%lost_value if lost_value else "副车脱钩  ·  靠近可重新挂接")
	sound_at("wire",c.n.position)
	effect(c.n.position,"脱钩！",1)
func link(a,c):
	if a.c.size()>=4 or not loose.has(c) or c.cool>0:return
	joins+=1
	loose.erase(c)
	a.c.append(c)
	convoy.link(a,c,racks)
	c.v=Vector3.ZERO
	if c==dropped_cart:
		missing_timer=0.
		dropped_cart=null
		if a.id:notice(names[a.id]+" 抢走了你的副车！")
	if not a.id:
		var title="挂车成功"
		if c.has("previous") and c.items.size():
			if c.previous==0:
				title="追回副车！"
				rescues+=1
			else:
				title="捡到 "+names[c.previous]+" 的车！"
				stolen+=1
		notice(title+"   ·   %d 辆车    +4 格"%a.c.size())
	if c.has("previous") and c.previous!=a.id and c.items.size():reaction(a,false)
	sound_at("wire",a.c[0].n.position,-3.,1.25)
	effect(c.n.position,"挂车 +4",0)

# A side hit can push the shopper and the cart against opposite shelves.
# Keep the largest valid part of the impulse. A bad pose here would also
# invalidate the zero-angle fallback on the next steering tick.
func side_shift(a,delta):
	var n=a.c[0].n
	var freight=convoy.footprint(a.c[0])
	var pos=n.position
	for attempt in 5:
		var next=fix_pair(pos+delta,a.dir,freight)
		if pair_ok(next,a.dir,freight):
			n.position=next
			return
		delta*=.5

func traffic(dt):
	for c in loose:
		convoy.coast(c,dt,racks)
		c.cool-=dt
	for a in people:
		if a.done:continue
		var n=a.c[0].n
		for c in loose.duplicate():
			if a.id!=0 and a.c.size()>=[1,3,4][difficulty]:break
			if n.position.distance_to(c.n.position)<1.72:link(a,c)
		for b in people:
			if a==b or b.done:continue
			for c in b.c.duplicate():
				if c.has("tow_target"):continue
				var d=c.n.position-n.position
				if d.length()>1.44:continue
				var normal=d.normalized() if d.length()>.01 else R
				side_shift(a,-normal*(1.44-d.length())*.55)
				var speed=(a.v-b.v).dot(normal)
				# Compare approach speeds before crediting a frontal impact.
				var drives_hit=c!=b.c[0] or a.v.dot(normal)>=-b.v.dot(normal)
				a.body.position=n.position-a.dir*1.43
				if speed>4 and drives_hit and a.stun<=0 and b.guard<=0 and (b.id!=0 or time<53):
					hits+=1
					b.guard=.94
					if c!=b.c[0]:detach(b,c,normal*9)
					else:
						b.v+=normal*7
						b.stun=.55
						reaction(b)
						effect(c.n.position,"让让！",1)
					if not a.id or not b.id:duels+=1
					if b.id==0:impact=.47
					a.v-=normal*4
					a.stun=.18
func tick(dt):
	time=maxf(0,time-dt)
	var a=people[0]
	if not a.done and not auto_play:
		if centering and not inspect_cart:recenter(dt)
		var w=Vector3(int(keys.down(KEY_D))-int(keys.down(KEY_A)),0,int(keys.down(KEY_S))-int(keys.down(KEY_W))).normalized().rotated(U,atan2(-a.dir.x,-a.dir.z) if centering else yaw)
		drive(a,w,dt)
	extra(dt)
	if time<=0:
		for b in people:
			if not b.done:

				settle(b)
	if people.all(func(b):return b.done):
		mode=2
		menu_idx=0
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
var rng_game=RandomNumberGenerator.new()
var grid=AStarGrid2D.new()
var auto_play=false
var grabs=0
var hits=0
var joins=0
var event=-1
func cell(p):
	var k=Vector2i(roundi(p.x*2),roundi(p.z*2))
	if grid.is_point_solid(k):
		for d in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			if not grid.is_point_solid(k+d):return k+d
	return k
func plan(a):
	var p=a.c[0].n.position
	var target=Vector3(a.id-1.5,0,18.3)
	var best=-INF
	a.goal=null
	if time<11+a.id*1.25 or (stats(a).x>=10 and time<24):a.exit=true
	if a.wait_time>1.6:
		# Rejoin a cross aisle when a wheel or a queue blocks the next grid cell.
		var corner=Vector3(0.,0.,clampf(roundf(p.z/8.45)*8.45,-16.9,16.9))
		if absf(p.x)>6.:corner.x=10.575*signf(p.x)
		if p.distance_to(corner)<1.2:corner.z+=4.22 if p.z<5. else -4.22
		a.path=Array(grid.get_id_path(cell(p),cell(corner),true))
		a.think=.86
		a.wait_time=0.
		return
	if not a.exit:
		for c in loose:
			if a.c.size()>=[1,3,4][difficulty]:break
			if time>49 and a.id and c.n.position.distance_to(people[0].c[0].n.position)<4:continue
			var score=(190 if c.items.size() or used(a.c.back())==4 else 55)-p.distance_to(c.n.position)*9
			if score>best:
				best=score
				target=c.n.position
				a.goal=c
		for g in goods:
			if g.owner!=null or not a.c.any(func(c):return used(c)+g.size<=4):continue
			var q=g.pos+Vector3(0,0,g.side*1.85)
			var favorite=[0,1,2,3][a.id]
			var value=g.price/3. if g.has("gold") and time>51. else g.price
			var score=value*(.18 if time>37 else .36)-p.distance_to(q)*9+rng_game.randf()*16+(38 if g.zone==favorite and time>34 else 0)
			if g.zone==event:score+=25.
			if score>best:
				best=score
				target=q
				a.goal=g
		for b in people:
			if b==a or b.done or a.attack>0 or b.guard>0:continue
			if difficulty==0 and b.id==0:continue
			var q=b.c.back().n.position
			if p.distance_to(q)<6 and rng_game.randf()<[.08,.35,.71][difficulty] and (b.id!=0 or time<49):
				target=q
				a.goal=b
				a.attack=3.6
				break
		if not a.goal:
			if time<24 or (difficulty==0 and time<36):a.exit=true
			else:
				var crossing=[Vector3(-10.575,0,8.45),Vector3(10.575,0,8.45),Vector3(10.575,0,-8.45),Vector3(-10.575,0,-8.45)]
				if crossing[a.patrol].distance_to(p)<1.5:a.patrol=(a.patrol+1)%4
				target=crossing[a.patrol]
	a.path=Array(grid.get_id_path(cell(p),cell(target),true))
	a.think=rng_game.randf_range(.55,.92)
func bot(a,dt):
	if a.c[0].n.position.distance_to(a.last_probe)>.42 or a.stun>0.:
		a.last_probe=a.c[0].n.position
		a.wait_time=0.
	else:a.wait_time+=dt
	a.think-=dt
	a.attack-=dt
	if a.think<=0:plan(a)
	var p=a.c[0].n.position
	var w=Vector3.ZERO
	var laden=convoy.footprint(a.c[0]).x>.85
	while a.path.size():
		var k=a.path[0]
		var waypoint=Vector3(k.x,0,k.y)*.5
		# Loaded screens need more than the path grid's nominal clearance.
		# Enter the channel closer to its centre instead of circling the endcap.
		if laden:
			var channel=clampf(roundf(waypoint.x/10.575),-1.,1.)*10.575
			var depth=absf(waypoint.z)
			if absf(waypoint.x-channel)<=1.2 and minf(absf(depth-4.5),absf(depth-12.5))<2.2:
				waypoint.x=lerpf(waypoint.x,channel,.62)
		var d=waypoint-p
		if d.length()>.63:
			w=d.normalized()
			break
		a.path.pop_front()
	if a.exit and counter(a):
		settle(a)

		return
	if a.goal and a.goal.has("title"):
		var g=a.goal
		if g.owner!=null:a.think=0
		elif p.distance_to(g.pos-U*g.pos.y)<2.85 and (p.z-racks[g.rack].z)*g.side>1 and a.stun<=0:
			if pack(a,g):
				grabs+=1
				a.wait_time=0.
				if a.id and cam.position.distance_to(p)<6.5 and not auto_play:sound_at(2,p)
			a.think=[.96,.38,.27][difficulty]
			a.goal=null
			a.path.clear()
			w=Vector3.ZERO
	elif a.goal and a.goal.has("id") and not a.goal.done:
		var delta=a.goal.c.back().n.position-p
		if delta.length()<3.1 and not blocked(p+delta*.5,.51):w=delta.normalized()
	drive(a,w*[.46,.62,.83][difficulty],dt)
func extra(dt):
	if time<=10 and time+dt>10:
		notice("最后十秒！回黄区按 "+keys.name(KEY_E)+" 结账")
		sound(4)
	if time<=20 and event<0:
		event=rng_game.randi()%4
		notice("叮咚！"+zones[event]+"区剩余商品价值翻倍")
		duck=1.78
		sound(6)
		for g in goods:
			if g.zone==event and g.owner==null:
				g.price*=2
				if g.has("gold"):specials.sticker(g,1)
				else:
					kitchen.print_label(g.label.get_parent(),g.idx+43,true)
					g.label.hide()
	for b in people:
		if (b.id or auto_play) and not b.done:bot(b,dt)
	traffic(dt)
var hand=null
var shots=[]
var dots=[]
var charge=-1.
var guard_ping=0.
var side_peek=0.
var last_load=""
var last_load_time=0.
func cancel_charge():
	charge=-1.
	guard_ping=0.
	range_end=Vector3.INF
	for dot in dots:dot.hide()
var toast=""
var ttl=0.
var shake=0.
var aim=Vector3.ZERO
var page=0.
var back=0.
var inspect_cart=false
var cursor=Vector2(640,360)
func refresh_layout():
	var shift=(get_viewport().get_visible_rect().size-Vector2(1280.,720.))*.5
	cursor+=shift-hud.position
	hud.position=shift
	hud.queue_redraw()
func reticle():return cursor if inspect_cart else hud.position+Vector2(640,360)
var sounds=[]
var roulette
var roll_t=.0
func make_audio():
	var rng=RandomNumberGenerator.new()
	rng.seed=174
	for type in 7:
		var stream=AudioStreamWAV.new()
		stream.format=AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate=24000
		var bytes=PackedByteArray()
		var l=[7200,11400,4800,4500,10560,24000,28800][type]
		bytes.resize(l*2)
		var noise=0.
		for i in l:
			var t=i/24000.
			var edge=minf(1.,t*200.)*minf(1.,(l-i)*.003)
			noise=lerpf(noise,rng.randf_range(-1.,1.),.34)
			var y=0.
			match type:
				0:y=sin(TAU*t*784)*exp(-t*23)+sin(TAU*t*1174)*exp(-absf(t-.092)*28)*.74
				1:y=(sin(TAU*t*(135-206*t))+.87*noise)*exp(-12*t)+.21*(sin(4210*t)+sin(5422*t))*exp(-8*t)
				2:y=sin(TAU*t*(510+460*t))*exp(-24*t)
				3:y=sin(TAU*t*1470)*minf(1.,maxf(0.,(.087-t)*120.))*.65
				4:y=(noise+sin(TAU*(170-110*t)*t)*.3)*sin(PI*t/.44)
				5:y=noise*(.27+exp(-fmod(t,.125)*94))+.11*sin(TAU*t*122)
				6:y=sin(TAU*t*660)*exp(-5*t)+.8*sin(TAU*t*494)*exp(-absf(t-.34)*5.)
			bytes.encode_s16(i*2,clampi(int(12600*y*edge),-32760,32760))
		stream.data=bytes
		var player=AudioStreamPlayer.new()
		add_child(player)
		player.stream=stream
		sounds.append(player)
		if type==5:
			roulette=player
			stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
			stream.loop_end=l
			player.volume_db=-60
			if DisplayServer.get_name()!="headless":player.play()
func sound(i):
	if not test and DisplayServer.get_name()!="headless":sounds[i].play()
const cues={
	"heavy":preload("res://crate.wav"),"fruit":preload("res://fresh.wav"),
	"wire":preload("res://wire.wav"),"foot":preload("res://sole.wav"),
	"lock":preload("res://bell.wav"),"turn":preload("res://swivel.wav"),
	"ouch":preload("res://ouch.wav"),"laugh":preload("res://giggle.wav")
}
var sfx_pool=[]
var sfx_slot=0
var squeak_delay=0.
var reaction_delay=0.
var duck=0.
var step_at=0.
var hum=[]
func prepare_shop_audio():
	if test or DisplayServer.get_name()=="headless":return
	for i in 14:
		var player=AudioStreamPlayer3D.new()
		add_child(player)
		player.max_distance=15.
		player.unit_size=2.65
		sfx_pool.append(player)
	for x in [-9.,11.]:
		var player=AudioStreamPlayer3D.new()
		add_child(player)
		player.stream=preload("res://fridge.wav")
		player.position=Vector3(x,1.1,21.13)
		player.stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		player.stream.loop_end=168000
		player.max_distance=11.
		player.volume_db=-18.
		player.unit_size=3.
		player.play(1.8 if x>0 else 0.)
		hum.append(player)
func sound_at(i,pos,gain=0.,rate=1.):
	if sfx_pool.is_empty() or cam.position.distance_squared_to(pos)>225.:return
	var n=sfx_pool[sfx_slot]
	sfx_slot=(sfx_slot+1)%sfx_pool.size()
	n.stop()
	n.position=pos
	n.stream=cues[i] if i is String else sounds[i].stream
	n.pitch_scale=rate*randf_range(.95,1.055)
	n.volume_db=gain
	n.play()
func reaction(who,ouch=true):
	if reaction_delay>0. or cam.position.distance_to(who.body.position)>7.5:return
	reaction_delay=1.16
	sound_at("ouch" if ouch else "laugh",who.body.position+U*1.45,-3.,[1.07,.89,1.18,.98][who.id])
func roll_sound(dt):
	var shopper=people[0]
	var speed=shopper.v.length() if mode==1 and not shopper.done else 0.
	roll_t=move_toward(roll_t,speed,dt*25)
	roulette.volume_db=linear_to_db(maxf(.0001,minf(.38,roll_t*.051)))
	roulette.pitch_scale=.46+roll_t*.12
	duck=maxf(0.,duck-dt)
	music.volume_db=move_toward(music.volume_db,linear_to_db(maxf(.00001,music_level))-(6. if duck>0. or mode==3 else 0.),dt*24.)
	reaction_delay-=dt
	squeak_delay-=dt
	if speed>1. and foot_time>step_at:
		step_at=foot_time+3.57
		sound_at("foot",shopper.body.position,-10.,.97+speed*.04)
	if speed>3. and absf(shopper.turn)>2.8 and squeak_delay<=0:
		squeak_delay=.84
		sound_at("turn",shopper.c[0].n.position,-5.)
func notice(t):
	toast=t
	ttl=1.65
func effect(p,msg,type):
	if test:return
	if cam.position.distance_to(p)<10:
		sound_at(type,p)
		if type==1 and cam.position.distance_to(p)<4:shake=.086
	var l=sign3(self,p+U*1.8,msg,.37,gold if type else cream)
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size=11
	l.visibility_range_end=11.
	l.pixel_size=.00365
	var tw=create_tween()
	tw.tween_property(l,"position:y",p.y+3.,.78)
	tw.tween_callback(l.queue_free)
	for i in 7:
		var n=box(self,p.x,p.y+1,p.z,.1,.23,.07,[gold,"ea3043","1dc69d"][i%3])
		n.rotation.z=i
		var target=n.position+Vector3(randf_range(-1,1),randf_range(.25,1.8),randf_range(-1,1))
		var f=create_tween()
		f.tween_property(n,"position",target,.36)
		f.tween_property(n,"scale",Vector3.ONE*.001,.22)
		f.tween_callback(n.queue_free)
var lifting_side=0
var lift_axes=Basis.IDENTITY
func lift_item(g,start,axes,side,goal,attitude,ratio):
	var base=start
	if side:
		var pulled=start+Vector3(0.,.105,side*(.84 if g.title=="电视机" else 1.04))
		if ratio<.31:
			g.n.transform=Transform3D(axes,start.lerp(pulled,smoothstep(0.,.31,ratio)))
			return
		base=pulled
		ratio=(ratio-.31)/.69
	var alpha=smoothstep(0.,1.,ratio)
	var rot=axes.slerp(Basis.from_euler(attitude),alpha)
	var pos=base.lerp(goal,alpha)+U*.19*sin(PI*ratio)
	if side:pos=adjust_item_center(pos,carry_bounds(g,rot))
	g.n.transform=Transform3D(rot,pos)
func take():
	if hand or not focus:return
	hand=focus
	specials.sold(hand)
	if hand.has("reserve"):hand.reserve.hide()
	hand_start=hand.n.global_position
	lifting_side=hand.side if hand.owner==null and hand.title in ["洗衣机","电视机"] else 0
	lift_axes=hand.n.global_basis.orthonormalized()
	hand_age=0.
	grab_point=hand_start
	if hand.owner!=null:
		var c=hand.owner
		c.items.erase(hand)
		hand.n.reparent(self)
	hand.owner="hand"
	hand.n.scale=Vector3.ONE
	focus=null
	sound(2)
func store_item():
	if not hand:return
	# Cancel even when no cart can accept this item. A later release must not launch it.
	cancel_charge()
	if pack(people[0],hand):
		last_load=hand.title
		last_load_time=1.3
		grab_timer=.22
		grab_point=people[0].body.position+people[0].dir*.84+U*1.25
		hud_flash=.32
		hand=null
		charge=-1
	else:notice(problem(people[0],hand))
func action(e):
	if e is InputEventMouseButton:
		if e.button_index==1 and e.pressed:
			if hand:store_item()
			elif focus:
				var direct=focus.owner==null
				if direct and not place_for(people[0],focus):
					notice(problem(people[0],focus))
					sound(4)
					return
				take()
				if direct:store_item()
		if e.button_index==2:
			if e.pressed:
				take()
				if hand:
					inspect_cart=false
					back=0
					if toast.begins_with("先拿稳") or toast.begins_with("满车了"):ttl=0.
					charge=0.
			elif charge>=0 and hand:
				if guarding():
					charge=-1.
					notice("先拿稳！按住"+keys.mouse(false)+"投掷，"+keys.mouse(true)+"装车")
					sound_at("wire",cam.position+F,-8.,.84)
					return
				var lift_time=maxf(0.,.22-hand_age)
				var launch_start=hand.n.transform
				if lift_time>0.:
					hand_age=.22
					view()
				throw_amount=1.
				grab_point=people[0].body.position+U*1.45+F.rotated(U,yaw)*1.24+cam.basis.x*.22
				hand.owner="flying"
				shots.append({g=hand,v=velocity(),age=0.,rotation=hand.n.rotation,windup=lift_time,axes=lift_axes,side=lifting_side,from=hand_start,to=hand.n.position})
				if lift_time>0.:hand.n.transform=launch_start
				hand=null
				charge=-1
				sound(4)
		if e.pressed and e.button_index in [4,5]:
			cancel_charge()
			centering=false
			inspect_cart=true
			back=clampf(back+(1 if e.button_index==5 else -1),0,people[0].c.size()-1)
func carry_bounds(item,axes):
	return Transform3D(axes,Vector3.ZERO)*cart_art._bbox(item)
func adjust_item_center(origin,box):
	var p=origin+box.get_center()
	var half=box.size*.5
	p.x=clampf(p.x,-21.446+half.x,21.446-half.x)
	p.z=clampf(p.z,-21.446+half.z,21.446-half.z)
	p.y=maxf(half.y+.012,p.y)
	if p.y<1.4+half.y and absf(p.x)<4.69+half.x and p.z>19.99-half.z:
		if 4.69+half.x-absf(p.x)<p.z-19.99+half.z:p.x=signf(p.x)*(4.69+half.x)
		else:p.z=19.99-half.z
	if p.y<4.+half.y:
		for b in racks:
			var d=p-b
			var dx=3.8+half.x-absf(d.x)
			var dz=1.033+half.z-absf(d.z)
			if minf(dx,dz)>0:
				if dx<dz:p.x+=dx*(1 if d.x>=0 else -1)
				else:p.z+=dz*(1 if d.z>=0 else -1)
	return p-box.get_center()
func throw_blocked(origin,item,angles):
	var clamped=adjust_item_center(origin,carry_bounds(item,Basis.from_euler(angles)))
	return not clamped.is_equal_approx(origin)
func spin_rate(item):return 4.35 if item.size==2 else 10.
func velocity():
	var dir=F.rotated(U,yaw)
	var speed=(7.6+13.8*charge)/(1+hand.mass*.067)
	var rise=clampf(-pitch+2.8/speed+.07,-.55,1.2)
	var offset=(hand.n.position-cam.position).dot(cam.basis.x)
	return (dir+U*rise-cam.basis.x*clampf(offset*.159,-.3,.3)).normalized()*speed
func fly(dt):
	for s in shots.duplicate():
		var n=s.g.n
		if s.windup>0.:
			s.windup=maxf(0.,s.windup-dt)
			lift_item(s.g,s.from,s.axes,s.side,s.to,s.rotation,1.-s.windup/.22)
			continue
		n.position+=s.v*dt-U*7*dt*dt
		s.v-=U*14*dt
		s.rotation.x+=dt*spin_rate(s.g)
		n.rotation=s.rotation
		s.age+=dt
		var end=throw_blocked(n.position,s.g,s.rotation)
		if end:
			effect(n.position,"咚！" if s.g.size==2 else "啪！",1)
			n.hide()
			s.g.owner="spent"
			shots.erase(s)
			continue
		for a in people:
			if a.done or not a.id:continue
			for c in a.c.duplicate():
				if contact_at(n.position,a,c):
					a.stun=.65+minf(1.4,s.g.mass*.16)
					reaction(a)
					a.v=s.v.slide(U)*lease(s.g.mass)
					if c!=a.c[0] and s.g.mass>=3:detach(a,c,a.v*2)
					duels+=1
					effect(n.position,"哎哟！"+names[a.id],1)
					end=true
					break
			if end:break
		if end:
			shots.erase(s)
			n.hide()
			s.g.owner="spent"
			sound(1)
func lease(m):return .25+minf(.85,m*.12)
func blocked(p,r):
	if absf(p.x)<4.69+r and p.z>19.99-r and p.y<1.3+r:return true
	for xi in [-3.22,0.,3.22]:
		if absf(p.x-xi-1.139)<.332+r and absf(p.z-21.28)<.122+r and absf(p.y-2.35)<.36+r:return true
	if abs(p.x)>21.456-r or abs(p.z)>21.456-r:return true
	for b in racks:
		if abs(p.x-b.x)<3.75+r and abs(p.z-b.z)<1.03+r and p.y<4+r:return true
	return false
func visible_item(g):
	var q=g.n.global_position
	if g.owner==null:
		if (cam.position.z-racks[g.rack].z)*g.side<1.03:return false
		if (people[0].c[0].n.position.z-racks[g.rack].z)*g.side<1.0:return false
	for b in racks:
		if b==racks[g.rack] and g.owner==null:continue
		if AABB(b-Vector3(3.75,0,1),Vector3(7.50,4,2)).intersects_segment(cam.position,q)!=null:return false
	return true
var watching=0
var target_shown=-1
var view_anchor=Vector3.ZERO
func switch_spectator():
	for i in range(1,4):
		var j=(watching+i-1)%3+1
		if not people[j].done:
			watching=j
			return
	watching=0
func after_checkout():
	focus=null
	if watching==0 or people[watching].done:switch_spectator()
	if watching==0 or mode==2:
		cam.fov=60.
		cam.position=Vector3(-.3,3.36,20.9)
		cam.look_at(Vector3(.1,1,12))
		return
	var b=people[watching]
	var pivot=b.c[0].n.position-b.dir*.5+U*1.17
	var side=b.dir.cross(U)
	var wanted=(side*3.8+b.dir*2.6).normalized()
	if target_shown!=watching:
		view_anchor=wanted
		target_shown=watching
	else:
		view_anchor=view_anchor.rotated(U,clampf(view_anchor.signed_angle_to(wanted,U),-get_process_delta_time()*1.4,get_process_delta_time()*1.4))
	var desired=pivot+view_anchor*4.73+U*1.58
	var depth=pivot.distance_to(desired)
	for b0 in racks:
		var edge=AABB(b0-Vector3(4.1,.06,1.38),Vector3(8.2,4.2,2.76)).intersects_segment(pivot,desired)
		if edge!=null:depth=minf(depth,pivot.distance_to(edge))
	cam.position=pivot.move_toward(desired,depth)
	cam.position.x=clampf(cam.position.x,-21.,21.)
	cam.position.z=clampf(cam.position.z,-21.,19.45)
	var near=1.-smoothstep(1.7,4.2,cam.position.distance_to(pivot))
	cam.position.y+=near*2.36
	cam.fov=58.+9.*near
	cam.look_at(pivot)
func view():
	var a=people[0]
	var p=a.c[0].n.position
	cam.fov=fov
	if mode==0:
		front.frame(self)
		return
	if settings and mode!=3:
		cam.fov=46.
		cam.position=Vector3(-2.85+.11*sin(menu_age*.46),1.63+.037*cos(menu_age*.54),13.76)
		cam.look_at(Vector3(-4.06,1.04,17.34))
		return
	if a.done:
		after_checkout()
		return
	back=minf(back,a.c.size()-1)
	a.body.rotation=a.c[0].n.rotation
	if first and hand and not inspect_cart:a.body.rotation.y=yaw
	var head=p-a.dir*(1.47-.165*smoothstep(.29,.85,pitch))+U*1.72
	var dir=F.rotated(U,yaw)
	cam.rotation=Vector3(-pitch,yaw,0)
	var pace=minf(1,a.v.length()/6)
	if inspect_cart:
		var selected=a.c[int(back)]
		var basket=selected.n
		var large=selected.items.any(func(g):return g.size==2)
		cam.rotation=Vector3(-1.476 if large else -1.435,basket.rotation.y,0)
		cam.position=basket.position+U*(1.22 if large else .91)+cam.basis.z*(2.42 if large else 1.91)
		cam.fov=55.
	elif first:
		# Look around tall cargo when driving, then ease back between both grips
		# when looking down into a mixed basket.
		var peek=.26*(1.-smoothstep(.71,1.21,pitch))
		cam.position=head+lift_view*(U*.78+cam.basis.x*peek)+motion*(U*sin(foot_time)*.024*pace+cam.basis.x*sin(foot_time*.5)*.016*pace)
		cam.position-=cam.basis.x*side_peek
		if blocked(cam.position,.12):
			cam.position=constrain(head,.27)
	else:
		var pivot=p+U*(1.48+.18*lift_view+.79*carrying_view)
		var shoulder=cam.basis.x*.8
		var goal=pivot+cam.basis.z*(4.43+.67*a.c.size())+dir*.61+shoulder
		var dist=pivot.distance_to(goal)
		for b in racks:
			var contact=AABB(b-Vector3(3.97,.22,1.25),Vector3(7.94,4.3,2.5)).intersects_segment(pivot,goal)
			if contact!=null:dist=minf(dist,pivot.distance_to(contact))
		cam.position=pivot.move_toward(goal,dist)
		cam.position.x=clampf(cam.position.x,-21.3,21.3)
		cam.position.z=clampf(cam.position.z,-21.3,21.3)
		cam.position.y=clampf(cam.position.y,.45,5.55)
		cam.look_at(pivot+shoulder*.68+dir*1.25+U*clampf((.27-pitch)*2.8,-.9,1.15))
	if shake>0 and not inspect_cart:
		cam.position+=cam.basis.x*sin(time*92)*shake*motion*.47
	focus=null
	var best=1e6
	if not hand:
		var ray=cam.project_ray_normal(reticle())
		var candidates=a.c[int(back)].items if inspect_cart else goods
		for g in candidates:
			if g.owner!=null and (not g.owner is Dictionary or not a.c.has(g.owner)):continue
			# The moving package should never intercept the next shelf click.
			if not inspect_cart and g.owner!=null:
				var motion_state=g.owner.rig.cargo.get(g.n)
				if motion_state and (motion_state.flight>0. or (pitch<.43 and g.get("packed_at",0.)-time<.52)):continue
			var q=g.n.global_position
			if (g.owner==null and q.distance_squared_to(p)>17.6) or cam.is_position_behind(q):continue
			var d=cam.unproject_position(q).distance_to(reticle())
			var distance=cam.position.distance_to(q)
			var radius=clampf((125. if g.size==1 else 175.)/maxf(distance,.1),32.,84.)
			var priority=d+distance*2
			if distance<6. and (g.size==2 or g.owner!=null or d<radius*3):
				var local=g.n.global_transform.affine_inverse()
				var hit=cart_art._bbox(g).intersects_segment(local*cam.position,local*(cam.position+ray*6.))
				if hit!=null:
					var hit_distance=cam.position.distance_to(g.n.global_transform*hit)
					priority=priority*.8 if inspect_cart else -100.+hit_distance
					if inspect_cart and d>radius:priority=radius+d*.03
				elif d>radius:continue
			elif d>radius:continue
			if priority>=best:continue
			if visible_item(g):
				best=priority
				focus=g
	if hand:
		var goal=head+dir*(.77-.12*maxf(0,charge))+cam.basis.x*.37+U*(clampf(-pitch*.6,-.39,.18)-.16+maxf(0,charge)*.16)
		var attitude=Vector3(-.16,yaw-.33,-.12-.16*maxf(0,charge))
		if hand.size==2:
			var pose=humans.carrying_pose(a.body,hand.title,charge,lift_view)
			goal=pose.origin
			if first and not inspect_cart:
				goal+=U*(lift_view*.37-clampf(pitch*.42,-.28,.34))+cam.basis.x*.092
			attitude=pose.basis.get_euler()
		var axis=Basis.from_euler(attitude)
		var box=carry_bounds(hand,axis)
		var free=adjust_item_center(goal,box)
		# Against a shelf, guide a bulky package along the shelf face instead of
		# letting the depth correction push it into the player's eyes.
		if first and not inspect_cart and hand.size==2 and free.distance_squared_to(goal)>.0001:
			var local=cam.global_transform.affine_inverse()*Transform3D(axis,free)
			var clip=local*cart_art._bbox(hand)
			var slide=cam.basis.x.slide((free-goal).normalized())
			var shift=clampf((.08-clip.position.x)/maxf(.25,slide.length_squared()),0.,1.82)
			free=adjust_item_center(free+slide*shift,box)
		goal=free
		var lift=clampf(hand_age/.22,0,1)
		lift_item(hand,hand_start,lift_axes,lifting_side,goal,attitude,lift)
		grab_point=hand.n.position
	trajectory()
var range_end=Vector3.INF
var prediction=""
var near_wall=false
var flight_time=0.
func contact_at(pos,a,c):
	return (pos-c.n.position-U).length_squared()<1.5625 or (is_same(c,a.c[0]) and (pos-a.body.position-U).length_squared()<1.3456)
func trajectory():
	var stop=charge<0 or hand==null or inspect_cart
	range_end=Vector3.INF
	prediction=""
	near_wall=false
	flight_time=0.
	for dot in dots:dot.hide()
	if stop:return
	var launch=velocity()
	var start=hand.n.position
	var spin=spin_rate(hand)
	# Check contact three times per drawn bead. Refine the first solid hit
	# so a marker on a shelf doesn't appear deep inside the next row.
	for sample in range(1,dots.size()*3+1):
		var t=sample*(.055/3.)
		var pos=start+launch*t-U*7*t*t
		if throw_blocked(pos,hand,hand.n.rotation+R*spin*t):
			var lo=t-.055/3.
			var hi=t
			for step in 4:
				var mid=(lo+hi)*.5
				var q=start+launch*mid-U*7*mid*mid
				if throw_blocked(q,hand,hand.n.rotation+R*spin*mid):hi=mid
				else:lo=mid
			range_end=start+launch*lo-U*7*lo*lo
			near_wall=start.distance_to(range_end)<2.85 and range_end.y>.55
			flight_time=lo
			return
		for other in people:
			if not other.id or other.done:continue
			for c in other.c:
				if contact_at(pos,other,c):
					range_end=pos
					prediction=names[other.id] if is_same(c,other.c[0]) else "副车"
					flight_time=t
					return
		if sample%3==0:
			var dot=dots[int(sample/3.)-1]
			dot.position=pos
			dot.show()
var render_at=Vector3.INF
var render_axis=Vector3.ZERO
func cull_products():
	if cam.position.distance_squared_to(render_at)<.12 and cam.basis.z.dot(render_axis)>.993:return
	render_at=cam.position
	render_axis=cam.basis.z
	for g in goods:
		if g.owner!=null:continue
		var v=g.pos-render_at
		var far=v.length_squared()
		var display=far<345 and (render_at.z-racks[g.rack].z)*g.side>.58 and v.dot(render_axis)<1.
		g.n.visible=display
		if g.has("reserve"):g.reserve.visible=display and far<95
		if display:g.model.cast_shadow=1 if far<42 else 0
var needed_lift=0.
func dress(dt):
	cull_products()
	for c in loose:
		cart_art.update(c.rig,dt,c.items)
		for pole in c.poles:pole.hide()
	for a in people:
		if a.done:continue
		for i in a.c.size():
			var c=a.c[i]
			cart_art.update(c.rig,dt,c.items)
			if i==0:continue
			var prev=a.c[i-1].n
			for side in [-1,1]:
				var pole=c.poles[0 if side==-1 else 1]
				var tip=c.n.to_global(Vector3(.318*side,.288,-.53))
				var end=prev.to_global(Vector3(.375*side,.307,.53))
				pole.visible=tip.distance_to(end)<2.9 and not c.has("tow_target") and not a.c[i-1].has("tow_target")
				pole.global_position=(tip+end)*.5
				if tip.distance_to(end)>.02:
					pole.look_at(end,U)
					pole.scale=Vector3(.042,.043,tip.distance_to(end))
		var mine=a.id==0
		if mine:
			var main=a.c[0]
			var top=main.rig.heavy_height
			for g in main.items:
				var body=main.rig.cargo.get(g.n,null)
				if not body or body.flight>0. or (not body.oversized and g.get("packed_at",0.)-time<.46):continue
				top=maxf(top,(g.n.transform*cart_art._bbox(g)).end.y)
			needed_lift=clampf((top-1.14)*1.42,0.,1.)
		# In the top-down view a flat TV can completely cover the groceries.
		# Stand it on edge for inspection only, leaving the cart simulation intact.
		# cart_art.update restores the simulated transform every frame.
		if mine and inspect_cart:
			var basket=a.c[int(back)]
			var edge=-.59
			for item in basket.items:
				if item.title!="电视机" or basket.items.size()<2:continue
				var screen=basket.rig.cargo.get(item.n)
				if not screen or screen.flight>0.:continue
				var axis=Basis.from_euler(Vector3(-.29,0.,0.))
				var at=Vector3(0.,1.432,edge)
				item.n.transform=basket.rig.bed.transform*Transform3D(axis,at-axis*screen.center)
				for support in basket.rig.supports:support.hide()
				edge+=.92
		var head=a.body.position+U*1.67
		var subjective=mine and mode!=0 and (first or inspect_cart or cam.position.distance_to(head)<1.05)
		a.body.visible=not (mine and mode!=0 and inspect_cart)
		visuals(a.id).update(a.rig,dt,a.v.dot(a.dir),a.turn,a.stun,subjective,reach if mine else 0.,grab_point if mine else head,(.23 if hand.size==2 or hand.title=='西瓜' else .14) if mine and hand else .15,throw_amount if mine else 0.,hand if mine else null,cam.position if mode==0 and mine else focus.n.global_position if mine and focus else (a.goal.n.global_position if a.goal and a.goal.has('n') else Vector3.INF))
func animate(dt):
	ttl-=dt
	missing_timer-=dt
	impact=maxf(0,impact-dt)
	hud_flash=maxf(0,hud_flash-dt)
	shake=maxf(0,shake-dt)
	carrying_view=lerpf(carrying_view,1. if hand and hand.size==2 else 0.,1.-exp(-dt*10.))
	var tall=needed_lift
	lift_view=lerpf(lift_view,tall,1.-exp(-dt*6.))
	foot_time+=dt*people[0].v.length()*2.4
	grab_timer=maxf(0,grab_timer-dt)
	throw_amount=maxf(0,throw_amount-dt*3.85)
	hand_age+=dt
	reach=move_toward(reach,1. if hand or grab_timer>0 or throw_amount>0 else 0.,dt*7.)
	last_load_time=maxf(0.,last_load_time-dt)
	guard_ping=maxf(0.,guard_ping-dt)
	if charge>=0:
		var waiting=guarding()
		charge=minf(1,charge+dt*1.15)
		if waiting and not guarding():
			guard_ping=.22
			sound_at("wire",cam.position+F,-12.,1.47)
	var target_peek=(.23 if hand.title=="电视机" else .17) if hand and hand.size==2 else 0.
	side_peek=lerpf(side_peek,target_peek,1.-exp(-dt*16.))
	if side_peek<.0002:side_peek=0.
	fly(dt)
func _process(dt):
	if not is_inside_tree() or quitting:return
	if browser:
		dt=minf(dt,.16)
		if not web_tick(dt):return
	if mode==0:
		menu_age+=dt
		front.step(self,dt)
	if mode==1:
		var steps=clampi(ceili(dt*75),1,15)
		for step in steps:
			animate(dt/steps)
			tick(dt/steps)
			if mode!=1:break
	if mode==2:
		var count=0
		for c in people[0].c:count+=c.items.size()
		if floor(page*7)!=floor((page+dt)*7) and page<.43+count*.14:sound(3)
		page+=dt
	if mode!=3:
		view()
		if mode!=2:dress(minf(dt,.063))
	roll_sound(dt)
	hud.visible=not clean_view or mode!=1
	hud.queue_redraw()


# Web only. Do not run time while the browser is deciding on pointer lock.
var browser=null
var web_listener
var waiting_for_lock=false
var lock_time=0.
var skip_wait=false
var last_display=-1
var lock_warning=false
var next_notification=0.
func connect_browser():
	if not OS.has_feature("web"):return
	Input.use_accumulated_input=false
	browser=JavaScriptBridge.get_interface("window")
	web_listener=JavaScriptBridge.create_callback(web_message)
	browser.marketConnect(web_listener,OS.is_userfs_persistent())
func web_message(msg):
	if not is_inside_tree() or not browser or not people.size() or not msg.size():return
	match str(msg[0]):
		"blur":
			if mode==1:pause_game()
		"volume":
			AudioServer.set_bus_mute(0,bool(msg[1]))
		"import":
			if mode==0 and wardrobe.opened and msg.size()==3:
				wardrobe.receive(self,str(msg[1]),JavaScriptBridge.js_buffer_to_packed_byte_array(msg[2]))
		"fullscreen":
			fullscreen=bool(msg[1])
func web_tick(dt):
	if not browser:return true
	if mode!=last_display:
		last_display=mode
		browser.marketMode(mode)
	if mode!=1:return true
	if waiting_for_lock:
		if browser.marketLocked:
			waiting_for_lock=false
			lock_warning=false
		else:
			lock_time+=dt
			if lock_time>1.2 or browser.marketDenied:
				pause_game()
				lock_warning=true
			return false
	if not browser.marketLocked:
		pause_game()
		return false
	if skip_wait and people[0].done:
		var end=Time.get_ticks_usec()+7500
		for i in 85:
			if mode!=1 or Time.get_ticks_usec()>end:break
			tick(1./60.)
	return true

func restore_web_look():
	if not browser or browser.marketStorageVersion!=1:return
	var choice=str(browser.marketLook())
	if choice.length()<1 or choice.length()>17 or not choice.left(1) in ["0","1"]:return
	var style=choice.substr(1)
	if not style.is_empty() and not wardrobe.safe_id(style):return
	avatar=int(choice.left(1))
	outfit_id=style

