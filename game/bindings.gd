extends RefCounted
# The action order is a stable part of the local save format. Gameplay events
# are translated once. Menu navigation, Esc and help during capture stay fixed.
const base=[KEY_W,KEY_S,KEY_A,KEY_D,KEY_SHIFT,KEY_SPACE,KEY_ALT,KEY_R,KEY_V,KEY_TAB,KEY_Q,KEY_E,KEY_L,KEY_H,KEY_F1]
const labels=["向前推车","倒车","左移","右移","冲刺","急刹 / 结账后快进","按住锁车头","视线回正","切换视角","查车 / 旁观换人","切掉尾车","黄区结账","按住找货 / 排名","隐藏界面","操作提示","鼠标上下反向","贵重物防误投","游戏内左右键互换","恢复默认操作","返回设置"]
var codes=base.duplicate()
var inverted=false
var protect=true
var swapped=false
var opened=false
var row=0
var waiting=false
var conflict=-1
var reset_pending=false
var message=""
func code(id):
	return codes[base.find(id)]
func down(id):
	return Input.is_key_pressed(code(id))
func translate(k):
	var i=codes.find(k)
	return base[i] if i>=0 else 0
func describe(k):
	match k:
		KEY_SPACE:return "空格"
		KEY_UP:return "↑"
		KEY_DOWN:return "↓"
		KEY_LEFT:return "←"
		KEY_RIGHT:return "→"
		KEY_ENTER:return "回车"
		KEY_CTRL:return "Ctrl"
		KEY_SHIFT:return "Shift"
		KEY_ALT:return "Alt"
		KEY_TAB:return "Tab"
		KEY_BACKSPACE:return "退格"
	var s=OS.get_keycode_string(k)
	return s.replace("Kp ","小键盘").replace("Keypad ","小键盘").replace("PageUp","PgUp").replace("PageDown","PgDn")
func name(id):
	return describe(code(id))
func mouse(left):
	return "左键" if left!=swapped else "右键"
func allowed(k):
	return k is int and k>0 and k<0x1000000 and k not in [KEY_ESCAPE,KEY_META,KEY_UNKNOWN,KEY_CAPSLOCK,KEY_NUMLOCK,KEY_SCROLLLOCK,KEY_PRINT] and not OS.get_keycode_string(k).is_empty()
func store(cfg):
	cfg.set_value("input","keys",codes)
	cfg.set_value("input","invert_y",inverted)
	cfg.set_value("input","guard",protect)
	cfg.set_value("input","swap",swapped)
func restore(cfg):
	var entries=cfg.get_value("input","keys",[])
	if entries is Array and entries.size()==base.size():
		var unique=[]
		for k in entries:
			if not allowed(k) or k in unique:break
			unique.append(k)
		if unique.size()==base.size():codes=unique
	for key in ["invert_y","guard","swap"]:
		if not cfg.has_section_key("input",key):continue
		var b=cfg.get_value("input",key)
		if not b is bool:continue
		if key=="invert_y":inverted=b
		if key=="guard":protect=b
		if key=="swap":swapped=b
func clear():
	message=""
	waiting=false
	conflict=-1
	reset_pending=false
func show():
	clear()
	row=0
	opened=true
func rect(i):
	return Rect2(228+421*(i%2),131+47*floori(i*.5)+(8 if i>=18 else 0),404,40)
func commit(g):
	clear()
	g.save_game()
	g.sound(0)
func confirm(g):
	if conflict>=0:
		var other=conflict
		var old=codes[row]
		codes[row]=codes[other]
		codes[other]=old
		commit(g)
		message="已对调   "+labels[row]+"  /  "+labels[other]
	elif reset_pending:
		codes=base.duplicate()
		inverted=false
		protect=true
		swapped=false
		commit(g)
		message="已恢复默认键位和鼠标方向，贵重物保护已开启"
	elif row<base.size():
		waiting=true
		message=""
	elif row==18:reset_pending=true
	elif row==19:
		opened=false
		clear()
	else:
		if row==15:inverted=not inverted
		if row==16:protect=not protect
		if row==17:swapped=not swapped
		commit(g)
func handle(g,e,k):
	var click=e is InputEventMouseButton and e.button_index==1 and e.pressed
	if k==KEY_ESCAPE or (e is InputEventMouseButton and e.button_index==2 and e.pressed):
		if not (waiting or conflict>=0 or reset_pending):opened=false
		clear()
		return
	if conflict>=0 or reset_pending:
		if k in [KEY_ENTER,KEY_KP_ENTER] or (click and Rect2(820,610,232,52).has_point(e.position)):confirm(g)
		return
	if waiting:
		if k==0:return
		if not allowed(k) or (k==KEY_F4 and e.alt_pressed):
			message="这个按键由系统保留，请换一个"
			return
		waiting=false
		var other=codes.find(k)
		if other>=0 and other!=row:conflict=other
		else:
			codes[row]=k
			commit(g)
			message=labels[row]+"   已改为   "+describe(k)
		return
	if k in [KEY_DOWN,KEY_UP]:row=posmod(row+(2 if k==KEY_DOWN else -2),labels.size())
	if k in [KEY_LEFT,KEY_RIGHT]:row=row^1
	if k in [KEY_ENTER,KEY_KP_ENTER]:confirm(g)
	if click or e is InputEventMouseMotion:
		for i in labels.size():
			if rect(i).has_point(e.position):
				if row!=i:message=""
				row=i
				if click:confirm(g)
				return
func draw(h):
	h.panel(0,0,1280,720,"092927bb",0)
	h.panel(192,33,896,654,h.ink,19)
	h.bold(228,88,"按键与操作",34)
	h.txt(529,80,"点击或按回车修改     ·     方向键移动     ·     Esc 返回",17,h.muted)
	for i in labels.size():
		var r=rect(i)
		var x=r.position.x
		var y=r.position.y
		var sel=row==i
		var accent=sel or conflict==i
		h.panel(x,y,r.size.x,r.size.y,h.red if sel else ("87632c" if accent else "21504c"),8)
		if i>=18:
			h.bold(x,y+27,labels[i],18,h.chalk,404)
			continue
		h.txt(x+18,y+27,labels[i],18,h.chalk)
		var data=describe(codes[i]) if i<base.size() else ("开" if [inverted,protect,swapped][i-15] else "关")
		if waiting and sel:data="按下新键"
		h.panel(x+248,y+5,146,30,"103733" if not accent else "782d20",6)
		h.bold(x+248,y+26,data,16,h.warm if not accent else h.milk,146)
	var tip="键盘操作可改，Esc 保留。游戏内按 "+mouse(true)+" 取放，按住 "+mouse(false)+" 投掷。"
	if row==16:tip="价值达到 150 元时，短按只举起。按住至金色标记亮起再松手投出。"
	if row==7:tip="渐进回到车头方向，移动鼠标随时中止。"
	if row==17:tip="仅互换对局中的取放与投掷。菜单仍用左键。"
	if waiting:tip="请按下新键。按 Esc 或鼠标右键取消。"
	if message:tip=message
	if conflict>=0:tip=describe(codes[conflict])+" 已用于「"+labels[conflict]+"」，要交换吗？"
	if reset_pending:tip="将恢复全部键位、鼠标方向和误投保护，确定吗？"
	if conflict>=0 or reset_pending:
		h.panel(820,610,232,52,h.warm,10)
		h.bold(820,643,"回车确认    /    Esc 取消",17,h.ink,232)
	h.txt(230,644,tip,17,h.milk if waiting else h.warm)

