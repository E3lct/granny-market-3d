extends RefCounted
# The only runtime import point. The folder is fixed, user edits stay on disk,
# and the save contains a short ID, never a path or a serialized object.
const Reader=preload("res://outfit_glb.gd")
const ORIGINAL=preload("res://penguin.glb")
const ENTRY=Rect2(1026,532,153,43)
const USE=Rect2(65,451,424,64)
const OPEN=Rect2(65,538,180,50)
const RELOAD=Rect2(255,538,107,50)
const BACK=Rect2(372,538,117,50)
var folder="user://gm3d-wardrobe"
const JADE=preload("res://sample/jade.glb")
var opened=false
var previous=0
var before
var before_name=""
var ids=["","青柚"]
var cursor=0
var hover=-1
var why=""
var fallback=""
var elapsed=0.
var all_seen=true
var listed={}

func safe_id(s):
	if not s is String or s.length()<1 or s.length()>16 or s in ["橘宝","桂芬"]:return false
	var upper=s.to_upper()
	if upper in ["CON","AUX","NUL","PRN"] or (s.length()==4 and upper.left(3) in ["COM","LPT"] and s.right(1).is_valid_int()):return false
	for k in s.length():
		var u=s.unicode_at(k)
		if (u>=0x4e00 and u<=0x9fff) or (u>=65 and u<=90) or (u>=97 and u<=122) or (u>=48 and u<=57) or u in [45,95]:continue
		return false
	return true

func directory(create=false):
	var base=DirAccess.open(folder.get_base_dir())
	if not base:return null
	if create and not base.dir_exists(folder.get_file()):base.make_dir(folder.get_file())
	return DirAccess.open(folder)

func scan():
	ids=["","青柚"]
	listed.clear()
	all_seen=true
	var dir=directory()
	if not dir:return
	dir.include_hidden=false
	dir.list_dir_begin()
	for i in 128:
		var f=dir.get_next()
		if not f:break
		if i==127:all_seen=false
		if dir.current_is_dir() or not f.to_lower().ends_with(".glb") or dir.is_link(f) or not safe_id(f.get_basename()):continue
		if ids.size()>8:all_seen=false;continue
		if f.get_basename() in listed:continue
		ids.append(f.get_basename())
		listed[f.get_basename()]=f
	dir.list_dir_end()
	ids.sort()

func read(id):
	why=""
	if id=="":return ORIGINAL
	if id=="青柚":return JADE
	why="找不到分件文件"
	if not safe_id(id) or id not in ids:return null
	var d=directory()
	var f=listed.get(id,"")
	if not d or d.is_link(f) or not d.file_exists(f) or d.dir_exists(f):return null
	var file=FileAccess.open(folder.path_join(f),FileAccess.READ)
	if not file:return null
	var length=file.get_length()
	if length<48 or length>Reader.MAX_BYTES:
		why="请选择完整且不超过 4 MiB 的 GLB"
		return null
	var bytes=file.get_buffer(length)
	file.close()
	var reader=Reader.new()
	var result=reader.parse(bytes)
	why=reader.reason
	return result

func restore(g):
	if g.guest_scene or not g.outfit_id:return
	scan()
	var model=read(g.outfit_id)
	if not model:
		fallback="已换回橘宝  ·  "+why
		g.outfit_id=""
		return
	g.bird.model_scene=model
	g.bird_name=g.outfit_id.left(4)

func show_piece(g,scene,title):
	var a=g.people[0]
	var old=a.body
	var p=old.position
	if g.avatar==0:
		g.avatars[0]=[old,a.rig]
		old.hide()
		if 1 in g.avatars:g.avatars[1][0].free()
	else:old.free()
	g.avatars.erase(1)
	g.avatar=1
	g.bird_name=title
	g.names[0]=title
	g.bird.model_scene=scene
	a.body=g.group(g,p)
	a.rig=g.bird.build(a)
	g.front.reaction=0.
	g.front.spin=0.
	g.view()

func preview(g,k):
	cursor=posmod(k,ids.size())
	var item=ids[cursor]
	var model=read(item)
	show_piece(g,model if model else ORIGINAL,item.left(4) if model and item else "橘宝")
	g.sound(3 if model else 0)

func enter(g):
	g.front.reset()
	opened=true
	previous=g.avatar
	before=g.bird.model_scene
	before_name=g.bird_name
	fallback=""
	hover=-1
	scan()
	var selected=ids.find(g.outfit_id)
	if selected<=0 and ids.size()>1:selected=ids.find("青柚") if "青柚" in ids else 1
	preview(g,maxi(0,selected))

func finish(g,commit):
	if commit and why:return
	if commit:
		# Use what was actually previewed. Reload picks up edits explicitly.
		g.outfit_id=ids[cursor]
		g.menu_idx=0
	else:
		show_piece(g,before,before_name)
		if previous==0:g.choose_avatar(0)
	opened=false
	before=null
	g.front.reset()
	if commit:g.save_game()
	g.sound(0)

func rows():
	return [Rect2(65,255,424,50),Rect2(65,309,424,50),Rect2(65,363,424,50)]
func first_row():
	return clampi(cursor-1,0,maxi(0,ids.size()-3))

func input(g,e,key):
	if key in [KEY_ESCAPE,KEY_BACKSPACE,KEY_C]:finish(g,false);return
	if key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:finish(g,true);return
	if key in [KEY_UP,KEY_LEFT,KEY_A,KEY_W]:preview(g,cursor-1);return
	if key in [KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D]:preview(g,cursor+1);return
	if key==KEY_F5:
		var current=ids[cursor]
		scan()
		preview(g,maxi(0,ids.find(current)))
		return
	if not e is InputEventMouse:return
	var at=e.position
	var f=g.front
	hover=-1
	var boxes=rows()+[USE,OPEN,RELOAD,BACK]
	for i in boxes.size():
		if boxes[i].has_point(at) and (i>=3 or i+first_row()<ids.size()):hover=i
	var shape=Input.CURSOR_POINTING_HAND if hover>=0 else (Input.CURSOR_MOVE if at.x>590 else Input.CURSOR_ARROW)
	if Input.get_current_cursor_shape()!=shape:Input.set_default_cursor_shape(shape)
	f.pointing=shape!=Input.CURSOR_ARROW
	if e is InputEventMouseButton:
		if not e.pressed:
			f.dragging=false
			return
		if e.button_index in [4,5]:preview(g,cursor+(1 if e.button_index==5 else -1));return
		if e.button_index!=1:return
		match hover:
			0,1,2:preview(g,hover+first_row())
			3:finish(g,true)
			4:
				if g.browser:g.browser.marketImport()
			5:
				if not ids[cursor] or ids[cursor] in ["青柚",g.outfit_id]:remove_selected(g)
				elif g.browser and g.browser.confirm("移除浏览器保存的这套外观？"):remove_selected(g)
			6:finish(g,false)
			_:f.dragging=at.x>590
	elif e is InputEventMouseMotion and f.dragging:f.spin+=e.relative.x*.0068
func entry(h,f):
	h.panel(695,536,320,36,"103b37ea",17)
	f.text(h,695,561,"←  →   换角色      ·      拖动看一圈",17,f.WHITE,320)
	h.panel(1026,536,153,42,f.INK,21)
	h.panel(1028,534,149,39,f.MANGO if hover==7 else f.PAPER,20)
	h.draw_arc(Vector2(1054,549),4.,PI,TAU*1.21,15,Color(f.INK),2,true)
	f.stroke(h,[Vector2(1054,551),Vector2(1054,554),Vector2(1042,561),Vector2(1066,561),Vector2(1054,554)],f.INK,2.)
	f.text(h,1072,560,"衣柜  C",19,f.INK,88)
	if fallback and elapsed<8.:
		h.panel(675,25,536,42,"103b37f5",18)
		f.text(h,675,53,fallback.left(30),17,f.WHITE,536)

func paint(h,g):
	var f=g.front
	var ink=f.INK
	f.text(h,65,157,"企鹅衣柜",50,ink)
	f.portrait(h,1,405,137,.99,g.bird_name!="橘宝")
	f.text(h,66,201,"挑一身行头，推车去抢购！",22,ink)
	f.text(h,67,240,"↑ ↓  试穿    ·    滚轮也能换",17,"47695e")
	f.text(h,389,240,"%d / %d"%[cursor+1,ids.size()],17,ink,100)
	var top=first_row()
	for i in 3:
		var k=i+top
		var y=255+54*i
		if k>=ids.size():
			if k==1:f.text(h,66,y+31,"放入 .glb 文件，刷新后即可试穿",18,"47695e")
			continue
		var sel=cursor==k
		var item=ids[k]
		h.panel(65,y,424,49,ink if sel else "eadcb7",13)
		h.panel(67,y+2,420,45,f.MANGO if sel else ("ffe397" if i==hover else f.WHITE),11)
		f.disc(h,93,y+24,11,ink)
		if sel:f.disc(h,93,y+24,6,f.WHITE)
		elif item:f.disc(h,93,y+24,8,f.WHITE)
		f.text(h,115,y+32,(item if item.length()<11 else item.left(6)+"…"+item.right(3)) if item else "橘宝",21,ink)
		var label="已选" if item==g.outfit_id else ("原装" if not item else ("随附示例" if item=="青柚" else "本地 GLB"))
		f.text(h,360,y+30,label,16,ink,116)
	if why:f.text(h,65,439,why.left(23),17,"a52e22")
	elif not all_seen:f.text(h,65,439,"最多显示八套，请精简文件夹",17,ink)
	elif ids.size()>1:f.text(h,65,439,"只换外观，速度和车筐容量不变",17,ink)
	for i in 4:
		var rect=[USE,OPEN,RELOAD,BACK][i]
		var large=i==0
		var off=large and not why.is_empty()
		var y=rect.position.y-(3 if hover==i+3 and not off else 0)
		var x=rect.position.x
		var w=rect.size.x
		var z=rect.size.y
		h.panel(x,y+4,w,z,ink,14)
		h.panel(x,y,w,z,ink,14)
		h.panel(x+3,y+3,w-6,z-6,("62766d" if off else f.TOMATO) if large else (f.MANGO if hover==i+3 else f.WHITE),12)
		f.text(h,x,y+(41 if large else 32),["暂不可用" if off else "穿这套    Enter","导入 GLB","移除","返回 Esc"][i],24 if large else 17,f.WHITE if large else ink,w)
	f.text(h,66,637,"仅支持同结构分件 GLB，最多 4 MiB",18,ink)
	f.text(h,66,665,"只保存在此浏览器，文件不会上传",16,"47695e")
	h.panel(750,593,367,52,"103b37ef",25)
	f.text(h,750,627,("预览原装  ·  "+g.bird_name) if why else ("拖动转一圈    ·    "+g.bird_name),21,f.WHITE,367)

func receive(g,title,bytes):
	if title.is_empty():
		why="文件过大，请选择小于 4 MiB 的 GLB"
		return
	if not safe_id(title) or title=="青柚":
		why="请用简短的新名字再导入"
		return
	for ch in title:
		if not g.font.has_char(ch.unicode_at(0)):
			why="请改用英文或数字命名"
			return
	scan()
	if title in ids:
		why="已有同名外观，请换个名字"
		return
	if ids.size()>=9:
		why="本地衣柜已满，请先移除一套"
		return
	var reader=Reader.new()
	var model=reader.parse(bytes)
	if model==null:
		why=reader.reason
		return
	var dir=directory(true)
	if not dir:
		why="无法保存，请允许站点存储"
		return
	var file=FileAccess.open(folder.path_join(title+".glb"),FileAccess.WRITE)
	if not file:
		why="浏览器存储空间不足"
		return
	var ok=file.store_buffer(bytes)
	file.close()
	if not ok:
		why="保存失败"
		return
	scan()
	if not title in ids:
		why="无法读取新外观"
		return
	preview(g,ids.find(title))
func remove_selected(g):
	var title=ids[cursor]
	if not title or title=="青柚":why="原装外观会一直保留";return
	if title==g.outfit_id:why="请先穿上别的外观";return
	if not safe_id(title) or not title in listed:return
	var dir=directory()
	if not dir or dir.remove(listed[title])!=OK:why="移除失败";return
	scan()
	preview(g,0)

