extends RefCounted
# Original groceries. Built once per SKU, shared across the store.
const U=Vector3.UP
const X=Vector3.RIGHT
const Z=Vector3.BACK
const C=Vector3.ZERO
const porcelain="d6dbd3"
const slate="1d3941"
const steel="8dabad"
const scarlet="ce4730"
const wheat="db8733"
const paper="e6cea0"
const seed="552e1c"
const green="2e7a42"
var cache={}
var atlas={}
var base=StandardMaterial3D.new()
var primitive={}
var st
var sugar=["df6341","459d94","eeb344","ab6899","39619b","87a744"]
func _init():
	base.vertex_color_use_as_albedo=true
	base.vertex_color_is_srgb=true
	base.roughness=.61
	base.cull_mode=BaseMaterial3D.CULL_DISABLED
	var s=SphereMesh.new()
	s.radial_segments=12
	s.rings=6
	var b=BoxMesh.new()
	b.subdivide_width=3
	b.subdivide_height=3
	b.subdivide_depth=3
	var c=CylinderMesh.new()
	c.height=1.
	c.radial_segments=18
	c.rings=1
	var ring=TorusMesh.new()
	ring.inner_radius=.33
	ring.outer_radius=.5
	ring.rings=20
	ring.ring_segments=8
	for m in [s,b,c,ring]:
		primitive[primitive.size()]=m.get_mesh_arrays()
func piece(id,p,dim,col,rot=C,roundness=.045):
	var data=primitive[id]
	var pts=data[Mesh.ARRAY_VERTEX]
	var ns=data[Mesh.ARRAY_NORMAL]
	var index=data[Mesh.ARRAY_INDEX]
	var orientation=Basis.from_euler(rot)
	var dye=Color(col)
	var offset=start_idx
	start_idx+=pts.size()
	var r=minf(roundness,minf(dim.x,minf(dim.y,dim.z))*.38)
	for i in pts.size():
		var v=pts[i]*dim
		var normal=(ns[i]/dim).normalized()
		if id==1:
			var half=dim*.5-Vector3.ONE*r
			var core=v.clamp(-half,half)
			normal=(v-core).normalized()
			v=core+normal*r
		st.set_normal(orientation*normal)
		st.set_color(dye)
		st.add_vertex(p+orientation*v)
	for i in index:st.add_index(offset+i)
func ball(p,d,c,r=C):piece(0,p,d,c,r)
func tile(p,d,c,r=C,k=.035):piece(1,p,d,c,r,k)
func can(p,d,c,r=C):piece(2,p,d,c,r)
func band(p,d,c,r=C):piece(3,p,d,c,r)
func rod(a,b,r,c):
	var dir=(b-a).normalized()
	var angle=acos(clampf(U.dot(dir),-1,1))
	var rot=C if absf(dir.y)>.999 else Basis(U.cross(dir).normalized(),angle).get_euler()
	can((a+b)*.5,Vector3(r,a.distance_to(b),r),c,rot)
func vegetable(pos,hot,col):
	# A tapered, curved fruit with a continuous skin and five shallow ridges.
	var turns=15
	for j in 13:
		var u=j/12.
		var h=(u-.5)*.709
		var bend=.084*(u-.5)**2+.07*u-.025
		var center=pos+Vector3(bend,h,.012*sin(u*PI))
		var r=(.029+.067*u if hot else .083-.018*absf(u-.5))*pow(maxf(.0001,sin(u*PI)),.27)
		for i in turns:
			var a=i*TAU/turns
			var v=Vector3(cos(a),0,sin(a))
			var shade=Color(col).darkened(.025+.075*sin(a*5+u*2)+.18*u)
			st.set_color(shade)
			st.set_normal((v+U*(u-.5)*.38).normalized())
			st.add_vertex(center+v*r*(1+.032*sin(5*a+u*5.)))
			if j>0:
				var m=start_idx+(j-1)*turns+i
				var q=start_idx+(j-1)*turns+(i+1)%turns
				for k in [m,q,m+turns,m+turns,q,q+turns]:st.add_index(k)
	start_idx+=turns*13
	if hot:ball(pos+U*.315+X*.051,Vector3(.12,.093,.129),"549b43")
	rod(pos+U*.336+X*.056,pos+U*.413+X*.074,.026,"35612b")
func food(t,idx):
	match t:
		"西瓜":
			ball(C,Vector3(.531,.53,.522),"508338")
			for j in 10:
				var a=j*TAU/10
				for i in 7:
					var y=(i-3)*.414
					var theta=a+.042*sin(i*2.2+j)
					var pos=Vector3(.266*cos(y)*sin(theta),.265*sin(y),.261*cos(y)*cos(theta))
					ball(pos,Vector3(.046*cos(y)+.014,.139,.012),"225d39" if j%2 else "32672e",Vector3(-y,theta,.14*sin(i+j)))
			rod(U*.25,U*.316+X*.026,.023,green)
			ball(U*.285-X*.044,Vector3(.128,.022,.049),green,Vector3(.3,.4,-.39))
		"黄瓜","辣椒","鳗鱼","臭咸鱼","法棍":
			var baguette=t=="法棍"
			var fish=t in ["鳗鱼","臭咸鱼"]
			var hot=t=="辣椒"
			var upright=Vector3(.39,.91,.1).normalized()
			var tilt=Vector3(.1,0,-.402)
			var col=wheat if baguette else ("789694" if fish else ("c32219" if hot else "378349"))
			if baguette:
				ball(C,Vector3(.235,.89,.22),wheat,tilt)
				for j in 5:
					var h=(j-2)*.137
					ball(upright*h+Z*(.11-.172*h*h),Vector3(.17,.046,.022),paper,Vector3(.1,0,.13))
			elif fish:
				ball(C,Vector3(.233,.663,.157),col,tilt)
				ball(C+X*.03,Vector3(.18,.55,.173),"c9d7bb",tilt)
				for side in [-1,1]:
					ball(-upright*.314+X*.059*side,Vector3(.099,.165,.066),slate,Vector3(0,0,side*.88-.4))
					ball(upright*.21+Z*.063*side,Vector3.ONE*.046,slate)
			else:
				for k in 4:
					var offset=Vector3((k%2-.5)*.157,(k%3-1)*.024,(floor(k/2.)-.5)*.149)
					vegetable(offset,hot,col if k%2 else ("bf391e" if hot else "26693f"))
					if not hot and k>=2:
						for m in 6:
							var h=m*.089-.226
							ball(offset+Vector3(.022*cos(m*7)+.017,h,.079),Vector3(.012,.022,.01),"abc86e")
				tile(C,Vector3(.359,.11,.343),paper,-Z*.105)
				tile(Vector3(0,0,.177),Vector3(.21,.096,.015),green if not hot else scarlet,-Z*.105)
				for k in 3:ball(Vector3(k*.043-.043,0,.19),Vector3(.018,.017,.01),porcelain)
		"帝王蟹":
			ball(C,Vector3(.4,.27,.38),"bf3719")
			for s in [-1,1]:
				ball(Vector3(.083*s,.12,.109),Vector3.ONE*.052,slate)
				ball(Vector3(.24*s,.13,0),Vector3(.138,.188,.149),scarlet,-Z*.39*s)
				for j in 4:
					var knee=Vector3(.237*s,.019,j*.093-.128)
					rod(knee*.54,knee,.047,"f16427")
					rod(knee,Vector3(.279*s,-.134,j*.117-.156),.034,"dc441c")
		"掌中宝":
			# Rounded black meat tray with a cream price sticker and paper strip.
			tile(-U*.116,Vector3(.514,.142,.421),"293c44",C,.034)
			tile(-U*.059,Vector3(.506,.036,.411),"c9c1a5",C,.014)
			for i in 6:
				var p=Vector3((i%3-1)*.141,.019+.011*sin(i),(.5-floor(i/3.))*.171)
				ball(p,Vector3(.157,.142,.187),"d97a62" if i%2 else "bb594c",U*.17*cos(i))
				ball(p+Vector3(-.014,.057,.002),Vector3(.039,.03,.12),"e4aa8a",U*.32*cos(i))
			tile(Vector3(.106,.106,.037),Vector3(.154,.013,.233),"ece0bb",U*.093)
			tile(Vector3(.098,.114,-.039),Vector3(.126,.006,.036),scarlet,U*.093)
			for j in 8:
				tile(Vector3(.058+.014*j,.114,.1-j*.0012),Vector3(.006 if j%3 else .011,.005,.048),slate,U*.093)
			tile(Vector3(-.091,-.114,.209),Vector3(.193,.077,.008),"f6e5b9",C,.002)
			tile(Vector3(-.126,-.119,.214),Vector3(.085,.05,.004),scarlet)
			for i in 6:tile(Vector3(-.065+.01*i,-.116,.214),Vector3(.004,.039,.004),slate)
		"鸭蛋":
			tile(-U*.1,Vector3(.514,.174,.421),"7db5be")
			for x in [-1,1]:
				for z in [-1,1]:
					ball(Vector3(x*.116,.052,.092*z),Vector3(.198,.266,.179),porcelain)
		"羊肉串","炸串面包","竹签":
			for k in 6:
				var shift=X*(k%3-1)*.116+Z*(floor(k/3.)-.5)*.148
				var skew=Vector3(.05+(k%3-1)*.044,.716,0)
				rod(shift-.5*skew,shift+.5*skew,.021,"ae7347")
				if t!="竹签":
					for j in 4:
						tile(shift+skew*(j*.156-.11),Vector3(.114,.116,.141),"ecaf56" if j%2 else "9c4825",Vector3(0,.17*j,-.28))
				else:
					tile(C,Vector3(.35,.4,.215),paper)
		"生菜":
			for j in 11:
				var a=j*2.4
				ball(Vector3(sin(a)*.152,.018*j,cos(a)*.152),Vector3(.22,.33,.19),"8db83d" if j%2 else "4c9438",Vector3(.63,a,0))
			ball(U*.143,Vector3(.29,.381,.31),"bad978")
		"酱味大鸡":
			ball(C,Vector3(.48,.349,.393),"b86727")
			for s in [-1,1]:
				ball(Vector3(.155*s,.048,.126),Vector3(.16,.236,.19),"cf8336",Vector3(.4,0,-s*.68))
				ball(Vector3(.225*s,.158,.21),Vector3.ONE*.068,porcelain)
		"三明治","吐司","虎皮面包","大列巴":
			if t=="三明治":
				for j in 5:
					tile(U*(j-2)*.061,Vector3(.437,.074,.406),[wheat,"68a345","d65b37","f7c847",paper][j],U*j*.042)
			else:
				ball(C,Vector3(.53,.37,.416),wheat)
				if t=="吐司":
					tile(-U*.084,Vector3(.452,.291,.429),wheat)
					tile(Vector3(0,-.064,.217),Vector3(.405,.247,.017),paper)
				for j in 3:ball(Vector3(.114*(j-1),.158-.03*abs(j-1),.022),Vector3(.036,.033,.27),"fcd792",Vector3(.2,.3,-.4*(j-1)))
		"千层蛋糕","慕斯蛋糕","芥末蛋糕","麻薯":
			for j in 5:
				can(U*(j-2)*.058,Vector3(.47,.063,.47),porcelain if j%2==0 else ("775443" if t=="慕斯蛋糕" else "efa642"))
			for j in 7:
				ball(Vector3(.159*sin(j*.898),.17,.159*cos(j*.898)),Vector3.ONE*.087,"84ac42" if t=="芥末蛋糕" else (scarlet if j%2 else porcelain))
		_:home(t,idx)
func home(t,idx):
	var dye=sugar[idx%6]
	match t:
		"电视机":
			tile(C,Vector3(1.5,.9,.121),slate,C,.036)
			tile(Z*.063,Vector3(1.443,.826,.012),"37597c")
			for i in 7:
				tile(Vector3((i-3)*.199,.062,.072),Vector3(.199,.651,.007),["c9ceba","daac4b","489790","6b914a","a45376","bb5742","345080"][i],C,.0001)
			for s in [-1,1]:
				tile(Vector3(.49*s,-.466,0),Vector3(.115,.055,.212),slate)
				for i in 3:tile(Vector3(.185*s*(i+1),-.331,.072),Vector3(.187,.089,.009),[slate,steel,porcelain][i])
			ball(Vector3(0,-.424,.065),Vector3(.026,.012,.011),scarlet)
		"洗衣机":
			tile(C,Vector3(.79,1.23,.62),"cad1cd",C,.061)
			tile(U*.565,Vector3(.8,.111,.63),"abb7bd")
			tile(U*.443+Z*.31,Vector3(.739,.176,.025),"e0e4df")
			tile(Vector3(-.198,.448,.33),Vector3(.251,.11,.027),steel)
			tile(Vector3(-.198,.467,.346),Vector3(.211,.028,.012),slate)
			can(Vector3(.036,.445,.344),Vector3(.131,.061,.131),slate,X*PI*.5)
			ball(Vector3(.038,.474,.377),Vector3.ONE*.018,porcelain)
			tile(Vector3(.23,.441,.337),Vector3(.195,.112,.02),slate)
			for j in 4:tile(Vector3(.168+j*.041,.438,.35),Vector3(.016,.041,.007),["76c7bf","76c7bf","76c7bf",scarlet][j])
			for j in 4:
				var r=.653-.067*j
				can(Vector3(0,-.021,.32+.018*j),Vector3(r,.054,r),[steel,slate,"3e5b70","25415a"][j],X*PI*.5)
			ball(Vector3(-.083,.053,.402),Vector3(.1,.238,.012),"59798d",Z*-.45)
			tile(Vector3(.224,-.484,.32),Vector3(.188,.164,.022),steel)
			for s in [-1,1]:
				for j in 3:tile(Vector3(.393*s,-.032,.125*j-.125),Vector3(.013,.648,.048),"99afaf")
				tile(Vector3(.25*s,-.605,0),Vector3(.121,.07,.498),slate)
		"音响":
			tile(C,Vector3(.686,.57,.49),slate,C,.063)
			for j in 3:
				var r=.472-.088*j
				can(Vector3(0,-.051,.268+.012*j),Vector3(r,.03,r),[steel,slate,"3d626c"][j],X*PI*.5)
			tile(Vector3(-.14,.239,.261),Vector3(.269,.097,.028),slate)
			for j in 3:ball(Vector3(.09+j*.078,.235,.263),Vector3.ONE*.054,dye)
		"空调","烤箱","微波炉":
			tile(C,Vector3(.849,.515,.483),porcelain,C,.068)
			tile(Vector3(-.07,0,.24),Vector3(.625,.394,.04),slate)
			if t=="空调":
				for i in 6:tile(Vector3(-.07,.06*i-.15,.265),Vector3(.614,.033,.045),steel)
			else:
				tile(Vector3(-.103,0,.266),Vector3(.451,.279,.02),"36545b")
				rod(Vector3(.196,.151,.287),Vector3(.196,-.151,.287),.04,steel)
			for y in [-.1,.1]:can(Vector3(.321,y,.253),Vector3(.097,.041,.097),scarlet,X*PI*.5)
		"电饭煲":
			ball(C,Vector3(.76,.541,.55),porcelain)
			ball(U*.169,Vector3(.736,.19,.556),scarlet)
			tile(U*.274,Vector3(.251,.064,.135),slate)
			tile(Z*.276,Vector3(.26,.118,.042),slate)
			ball(Z*.303,Vector3(.059,.061,.022),"edb05f")
			for s in [-1,1]:tile(X*.37*s,Vector3(.144,.061,.16),slate)
		"小风扇":
			tile(-U*.241,Vector3(.311,.061,.279),dye)
			rod(-U*.237,U*.092,.058,steel)
			for i in 3:ball(Vector3(0,.09,.03),Vector3(.11,.41,.051),dye,Z*i*1.047)
			ball(Vector3(0,.09,.086),Vector3(.124,.123,.052),porcelain)
			band(U*.09,Vector3(.505,.419,.505),porcelain,X*PI*.5)
		"手串":
			for j in 15:ball(Vector3(.165*cos(j*TAU/15),.165*sin(j*TAU/15),0),Vector3.ONE*.079,seed if j%4 else wheat)
		"剪刀":
			for s in [-1,1]:
				band(Vector3(.081*s,-.131,0),Vector3(.17,.129,.205),scarlet,X*1.57)
				rod(Vector3(.078*s,-.089,.005*s),Vector3(-.067*s,.27,.005*s),.028,steel)
			ball(Z*.027,Vector3.ONE*.05,slate)
		"拖鞋":
			for s in [-1,1]:
				ball(Vector3(.12*s,0,0),Vector3(.22,.487,.086),dye)
				tile(Vector3(.12*s,.067,.053),Vector3(.219,.145,.129),paper)
		"衣架":
			rod(-X*.3,X*.3,.031,dye)
			for s in [-1,1]:rod(X*.30*s,U*.169,.031,dye)
			band(U*.218,Vector3.ONE*.113,steel,X*PI*.5)
		"马桶刷","吸尘器":
			rod(-U*.237,U*.382,.041,steel)
			can(U*.264,Vector3(.077,.224,.077),dye)
			if t=="马桶刷":ball(-U*.164,Vector3(.219,.318,.212),porcelain)
			else:tile(-U*.232,Vector3(.38,.105,.218),dye)
		_:
			tile(C,Vector3(.439,.493,.251),dye,C,.033)
			for s in [-1,1]:tile(U*.197*s,Vector3(.449,.028,.264),paper)
func print_label(parent:Node3D,idx:int,large:bool):
	var key=str(large)+"-"+str(idx)
	if not atlas.has(key):
		var mat=StandardMaterial3D.new()
		mat.albedo_texture=preload("res://shelf_labels.png") if large else preload("res://packaging.png")
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var rows=15. if large else 8.
		mat.uv1_scale=Vector3(.995/6,.986/rows,1)
		mat.uv1_offset=Vector3((idx%6+.0025)/6.,(floor(idx/6.)+.007)/rows,0)
		var q=QuadMesh.new()
		q.size=Vector2(.753,.176) if large else Vector2(.37,.37)
		if large and idx%43 in [6,7,8,9]:
			mat.albedo_texture=preload("res://shop_compact.png")
			mat.uv1_scale=Vector3(.995/4.,.986/2.,1.)
			mat.uv1_offset=Vector3((idx%43-6+.0025)/4.,(floor(idx/43.)+.007)/2.,0.)
		q.material=mat
		atlas[key]=q
	var label=MeshInstance3D.new()
	parent.add_child(label)
	label.mesh=atlas[key]
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.visibility_range_end=14
	return label
var start_idx=0
func make(g,idx):
	if not cache.has(g.title):
		start_idx=0
		st=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(base)
		food(g.title,idx)
		cache[g.title]=st.commit()
	var n=MeshInstance3D.new()
	n.mesh=cache[g.title]
	g.n.add_child(n)
	g.model=n
	if g.title in ["电熨斗","电吹风","串联电灯","串子修炼手册","捕鼠夹","肥皂","抹布"]:
		print_label(g.n,idx,false).position=Z*.129
	if g.zone==3 and g.size==1:
		n.scale=Vector3.ONE*.645
		for label in g.n.get_children():
			if label!=n:
				label.scale=Vector3.ONE*.645
				label.position*=.645
	g.n.position.y+=-.27-n.mesh.get_aabb().position.y*n.scale.y
	g.pos=g.n.position
	g.n.rotation.y=PI if g.side<0 else 0.

