extends RefCounted
## Shared cart artwork, caster steering and moving-frame cargo contacts.
## Coordinates are metres. Forward = -Z. Do not reparent cargo to the trim.

const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const STEEL := Color("a1afb4")
const WIRE := Color("899aa2")
const PAINT := Color("ce482d")
const INK := Color("164944")
const GOLD := Color("e99a43")
const MILK := Color("fff5dc")
const RUBBER := Color("263139")
const GRIP := Color("163a3b")
const SLATE := Color("495d63")

# All fixed geometry is built once. COLOR stores enamel pigment, UV stores the
# specular finish. Indoor ceiling stripes keep the fine wire readable in GL.
var _material: ShaderMaterial
var _distant: ArrayMesh
var _frame: ArrayMesh
var _basket: ArrayMesh
var _caster: ArrayMesh
var _stand: ArrayMesh
var _tyre: ArrayMesh
var _shade: QuadMesh
var _type: Font

class Tubes:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	func strip(path:Array, radius:float, color:Color, segments:=10, closed:=false):
		var axis := Vector3.ZERO
		var u := Vector3.ZERO
		var base := vs.size()
		var count := path.size()
		var m := 0.0
		if color == STEEL or color == WIRE: m = .88
		elif color == SLATE: m = .35
		elif color == PAINT or color == GOLD: m = .10
		var sheen := .68 if color == RUBBER or color == GRIP else .32
		var coord := Vector2(m,sheen)
		var paint := color.srgb_to_linear()
		for i in count:
			var p:Vector3 = path[i]
			var r := radius
			var a:Vector3 = path[(i+count-1)%count] if i or closed else p
			var b:Vector3 = path[(i+1)%count] if i<count-1 or closed else p
			axis = ((p-a).normalized()+(b-p).normalized()).normalized()
			if i==0:
				u = axis.cross(Vector3.UP if absf(axis.y)<.96 else Vector3.FORWARD).normalized()
			else: u = u.slide(axis).normalized()
			var v := axis.cross(u)
			for j in segments:
				var t := TAU*j/segments
				var normal := u*cos(t)+v*sin(t)
				vs.push_back(p+normal*r)
				ns.push_back(normal)
				cs.push_back(paint)
				uv.push_back(coord)
				var k := base+i*segments+j
				var l := base+i*segments+(j+1)%segments
				if i<count-1 or closed:
					var stride := segments if i<count-1 else segments*(1-count)
					idx.push_back(k)
					idx.push_back(k+stride)
					idx.push_back(l+stride)
					idx.push_back(l+stride)
					idx.push_back(l)
					idx.push_back(k)
				elif not closed and j>0 and j<segments-1:
					idx.push_back(base)
					idx.push_back(base+j)
					idx.push_back(base+j+1)
					idx.push_back(k-j)
					idx.push_back(l)
					idx.push_back(k)

	func rod(a:Vector3,b:Vector3,r:float,c:Color,sides:=10):
		strip([a,b],r,c,sides)

	# Quadratic elbows with bounded lead-in distance, retaining a straight
	# shank between bends. The same path code makes rails and rubber collars.
	func bend(points:Array, fillet:float, r:float, c:Color, sides:=10, loop:=false):
		var path := []
		for i in points.size():
			var p:Vector3=points[i]
			if not loop and (i==0 or i==points.size()-1):
				path.push_back(p)
				continue
			var a:Vector3=points[i-1]-p
			var b:Vector3=points[(i+1)%points.size()]-p
			a=a.limit_length(minf(fillet,a.length()*.46))
			b=b.limit_length(minf(fillet,b.length()*.46))
			for j in 5:
				var t:=j*.25
				path.push_back(p+a*(1.-t)*(1.-t)+b*t*t)
		strip(path,r,c,sides,loop)

	func mesh(mat:Material)->ArrayMesh:
		var arrays: Array=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vs
		arrays[Mesh.ARRAY_NORMAL]=ns
		arrays[Mesh.ARRAY_COLOR]=cs
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_INDEX]=idx
		var result:=ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(0,mat)
		return result

func _prepare():
	if _frame: return
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
void fragment() {
	vec3 pigment = COLOR.rgb;
	if (OUTPUT_IS_SRGB) pigment = pow(pigment,vec3(0.45455));
	float metal = UV.x;
	vec3 reflection = reflect(-VIEW, NORMAL);
	float t = reflection.y;
	float band = smoothstep(-0.25,0.4,t)*0.40
		+ smoothstep(0.64,0.81,t)*0.18
		+ (1.-smoothstep(-0.94,-0.7,t))*0.18
		+ 0.36*pow(max(0.,1.-abs(t-0.40)),16.)
		+ 0.22*pow(max(0.,1.-abs(t+0.40)),24.);
	float rim = pow(max(0.,1.-dot(NORMAL,VIEW)),3.);
	ALBEDO = pigment;
	ROUGHNESS = UV.y;
	METALLIC = metal*0.65;
	SPECULAR = 0.4;
	EMISSION = pigment*(band+0.11)*metal + vec3(0.14,0.17,0.18)*rim;
}
"""
	_material=ShaderMaterial.new()
	_material.shader=shader
	_frame=_make_frame()
	_basket=_make_basket()
	_distant=_make_distant()
	_make_wheel()
	var post:=Tubes.new()
	post.rod(Vector3.ZERO,U*.93,.013,STEEL)
	post.rod(Vector3.ZERO,U*.16,.023,GRIP)
	post.rod(U*.17,U*.23,.015,PAINT)
	post.rod(U*.90,U,.035,PAINT)
	_stand=post.mesh(_material)
	_type=preload("res://MarketSC-Bold.ttf")
	_shade=QuadMesh.new()
	var floor_mat:=StandardMaterial3D.new()
	floor_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	floor_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	floor_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var gradient:=GradientTexture2D.new()
	gradient.width=64
	gradient.height=64
	gradient.fill=GradientTexture2D.FILL_RADIAL
	gradient.fill_from=Vector2(.5,.5)
	gradient.fill_to=Vector2(1,.5)
	gradient.gradient=Gradient.new()
	gradient.gradient.offsets=PackedFloat32Array([0,.4,1])
	gradient.gradient.colors=PackedColorArray([Color("10252990"),Color("10252956"),Color("10252900")])
	floor_mat.albedo_texture=gradient
	_shade.material=floor_mat

func _make_frame()->ArrayMesh:
	var b := Tubes.new()
	b.bend([Vector3(-.41,.323,.534),Vector3(-.348,.305,-.67),Vector3(.348,.305,-.67),Vector3(.41,.323,.534)],.084,.033,STEEL,12)
	b.rod(Vector3(-.41,.322,.49),Vector3(.41,.322,.49),.024,SLATE)
	for s in [-1.,1.]:
		b.bend([Vector3(s*.38,.311,-.14),Vector3(s*.447,.452,.36),Vector3(s*.45,.474,.49)],.054,.024,SLATE)
		b.rod(Vector3(s*.365,.316,-.42),Vector3(s*.395,.492,-.48),.022,STEEL)
		b.rod(Vector3(s*.376,.325,.488),Vector3(s*.414,.46,.49),.022,STEEL)
		b.rod(Vector3(s*.405,.32,.48),Vector3(s*.524,.345,.541),.021,STEEL)
		b.rod(Vector3(s*.407,.32,.48),Vector3(s*.412,.322,.56),.039,GRIP)
		b.bend([Vector3(s*.35,.31,-.56),Vector3(s*.349,.307,-.676),Vector3(s*.235,.307,-.676)],.08,.044,PAINT)
	b.rod(Vector3(-.41,.476,-.475),Vector3(.41,.476,-.475),.022,STEEL)
	for ix in range(-4,5):
		b.rod(Vector3(.074*ix,.309,-.65),Vector3(.081*ix,.323,.49),.006,WIRE,6)
	return b.mesh(_material)

func _wall(s:float,k:float,h:float)->Vector3:
	var z:=lerpf(-.651-.069*h,.563+.027*h,k)
	var w:=lerpf(.486+.024*k,.508+.05*k,h)
	var y:=lerpf(.49-.03*k,.904+.043*k,h)
	return Vector3(s*w,y,z)

# Wrap a double-sided stamp around the nose (which leans 18 degrees).
func _badge_pt(x:float,y:float,outside:float)->Vector3:
	return Vector3(x,.724+y*.986-outside*.163,-.691-y*.163-outside*.986)

func _nose(b:Tubes):
	for layer in [0.,1.]:
		var w:float=.182-layer*.012
		var h:float=.078-layer*.011
		var color:=INK if layer==0 else MILK
		var edge:float=.017-layer*.003
		b.bend([_badge_pt(-w,h,layer*.014),_badge_pt(w,h,layer*.014),
			_badge_pt(w,-h,layer*.014),_badge_pt(-w,-h,layer*.014)],.048,edge,color,10,true)
	for j in range(-4,5):
		b.rod(_badge_pt(-.176,j*.016,0),_badge_pt(.176,j*.016,0),.017,INK,10)
	for s in [-1.,1.]:
		b.rod(_badge_pt(s*.176,.0,.011),_badge_pt(s*.176,.0,.022),.010,STEEL,8)
		b.rod(_badge_pt(s*.176,.0,-.011),_badge_pt(s*.176,.0,-.022),.010,SLATE,8)
		b.rod(_badge_pt(s*.111,.078,0),_badge_pt(s*.111,.113,0),.009,SLATE)
		b.rod(_badge_pt(s*.111,.11,0),_badge_pt(s*.111,.15,0),.006,STEEL)
	# A pair of hand-drawn leaves and an orange, facing the aisle.
	b.rod(_badge_pt(.102,-.008,.02),_badge_pt(.102,-.008,.028),.036,PAINT,18)
	b.rod(_badge_pt(.114,.020,.029),_badge_pt(.125,.042,.029),.007,GOLD,8)
	b.rod(_badge_pt(.110,.024,.029),_badge_pt(.089,.046,.029),.009,MILK,9)

func _make_basket()->ArrayMesh:
	var b:=Tubes.new()
	_nose(b)
	for h in [0.,.235,.485,.73,1.]:
		var rim:bool = h==1.
		var r:float = .017 if rim else (.012 if h==0. else .0062)
		b.bend([_wall(-1,0,h),_wall(1,0,h),_wall(1,1,h),_wall(-1,1,h)],.083,r,STEEL if rim else WIRE,12 if rim else 7,true)
	for s in [-1.,1.]:
		for i in 11:
			var k:=lerpf(.074,.926,i/10.)
			b.rod(_wall(s,k,0),_wall(s,k,1),.00485,WIRE,6)
		for k in [.039,.96]:
			b.rod(_wall(s,k,0),_wall(s,k,1),.009,STEEL,8)
		for k in [0.,1.]:
			var a:=_wall(s,k,1)
			var v:Vector3=Z*(1.-2*k)
			b.bend([a+v*.151,a,a-X*s*.125],.09,.0245,PAINT,12)
			b.rod(a+v*.12,a+v*.129,.025,GOLD)
			b.rod(a-X*s*.105,a-X*s*.113,.025,GOLD)
		b.bend([Vector3(.52*s,.335,.54),Vector3(.535*s,.93,.594),Vector3(.498*s,1.075,.813),Vector3(.401*s,1.08,.82)],.10,.027,STEEL,12)
		b.rod(Vector3(.525*s,.827,.576),Vector3(.54*s,.954,.612),.037,INK)
		b.rod(Vector3(.53*s,.913,.601),Vector3(.536*s,.939,.607),.038,PAINT)
		for h in [.79,.85]:
			b.rod(_wall(s,.31,h),_wall(s,.70,h),.020,INK)
	# Cross-woven load-bearing floor and both end gates.
	for j in 10:
		var k:=lerpf(.055,.945,j/9.)
		b.rod(_wall(-1,k,0),_wall(1,k,0),.0065,WIRE,6)
	for i in range(-4,5):
		var x:=i/4.56
		b.rod(_wall(x,0,0),_wall(x,1,0),.005,WIRE,6)
		for k in [0.,1.]: b.rod(_wall(x,k,0),_wall(x,k,1),.005,WIRE,6)
	# Child gate hinge and folding guard. Leave the middle clear for aiming.
	b.rod(Vector3(-.507,.837,.581),Vector3(.507,.837,.581),.012,STEEL)
	for s in [-1.,1.]:
		b.rod(Vector3(s*.37,.837,.581),Vector3(s*.455,.837,.581),.017,PAINT)
		b.rod(Vector3(s*.312,.835,.58),Vector3(s*.34,.835,.58),.019,INK)
	# Handle and opposing anti-slip ribs.
	var h0:=Vector3(0,1.08,.82)
	b.rod(h0-X*.473,h0+X*.473,.032,PAINT,24)
	b.rod(h0-X*.241,h0+X*.241,.034,INK,24)
	for s in [-1.,1.]:
		b.rod(h0+X*.255*s,h0+X*.459*s,.036,PAINT,20)
		for i in 11:
			var d := .266+i*.017
			b.rod(h0+X*d*s,h0+X*(d+.004)*s,.037,Color("b93729"),16)
		b.rod(h0+X*.445*s,h0+X*.476*s,.044,GRIP,16)
		b.rod(h0+X*.241*s,h0+X*.257*s,.037,GOLD,16)
		b.rod(h0+X*.212*s,h0+X*.217*s,.035,MILK,16)
	return b.mesh(_material)

# One draw for the whole cart beyond the first aisle. Coarser tubes limit
# high-frequency shimmer when the original wire would be subpixel.
func _make_distant()->ArrayMesh:
	var b:=Tubes.new()
	for h in [0.,.5,1.]:
		for s in [-1.,1.]:
			b.rod(_wall(s,0,h),_wall(s,1,h),.012,STEEL,4)
			var k:float=0. if s<0 else 1.
			b.rod(_wall(1,k,h),_wall(-1,k,h),.014,STEEL,4)
	for s in [-1.,1.]:
		for j in 6:
			b.rod(_wall(s,j*.20,0),_wall(s,j*.20,1),.009,WIRE,4)
		for j in 3:
			var k:float=0. if s<0 else 1.
			b.rod(_wall(j*.5-.5,k,0),_wall(j*.5-.5,k,1),.009,WIRE,4)
		b.rod(Vector3(s*.35,.31,-.66),Vector3(s*.41,.31,.55),.038,SLATE,5)
		b.rod(Vector3(s*.374,.31,-.32),_wall(s,.27,0),.024,WIRE,4)
		b.rod(Vector3(s*.41,.31,.46),Vector3(s*.514,.95,.59),.033,STEEL,5)
		b.rod(Vector3(s*.514,.95,.59),Vector3(s*.47,1.08,.82),.031,STEEL,5)
		for k in [0.,1.]:
			var p:=Vector3(s*(.405 if k>0 else .353),0,(k-.5)*1.05)
			b.rod(p+U*.31,p+U*.12,.036,SLATE,4)
			b.rod(p+U*.117-X*.039,p+U*.117+X*.039,.10,RUBBER,7)
			b.rod(_wall(s,k,1),_wall(s,lerpf(k,.5,.17),1),.030,PAINT,5)
	b.rod(Vector3(-.48,1.08,.82),Vector3(.48,1.08,.82),.039,PAINT,6)
	b.rod(Vector3(-.21,1.08,.82),Vector3(.21,1.08,.82),.042,INK,6)
	b.rod(_badge_pt(-.18,0.,0.),_badge_pt(.18,0.,0.),.077,INK,5)
	return b.mesh(_material)

func geometry_stats()->Dictionary:
	_prepare()
	var triangles:=0
	for part in [_basket,_frame,_caster,_caster,_caster,_caster,_tyre,_tyre,_tyre,_tyre]:
		triangles+=part.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3
	return {near_triangles=triangles,far_triangles=_distant.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3,triangles_per_strut=_stand.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3}

func _make_wheel():
	var b:=Tubes.new()
	b.rod(U*.23,U*.292,.045,SLATE,14)
	b.rod(U*.263,U*.277,.058,STEEL,14)
	b.rod(U*.24,U*.26,.05,GRIP,14)
	for s in [-1.,1.]:
		b.bend([U*.235,U*.235+X*.044*s,U*.116+X*.044*s+Z*.045],.018,.016,STEEL)
		b.rod(Vector3(.049*s,.116,.045),Vector3(.065*s,.116,.045),.017,SLATE,6)
	_caster=b.mesh(_material)
	b=Tubes.new()
	b.rod(-X*.031,X*.031,.096,RUBBER,20)
	for s in [-1.,1.]:
		b.rod(X*.03*s,X*.032*s,.074,SLATE,18)
		b.rod(X*.032*s,X*.034*s,.059,Color("a6b6b7"),16)
		b.rod(X*.034*s,X*.036*s,.044,INK,14)
		b.rod(X*.036*s,X*.038*s,.027,STEEL,12)
		for j in 5:
			var p:=U.rotated(X,TAU*j/5)*.051
			b.rod(X*.033*s+p,X*.035*s+p,.006,GRIP,6)
	_tyre=b.mesh(_material)

func _part(n:Node3D,m:Mesh,p:=Vector3.ZERO)->MeshInstance3D:
	var child:=MeshInstance3D.new()
	child.mesh=m
	n.add_child(child)
	child.position=p
	return child

func _badge(n:Node3D,p:Vector3,size:float,angle:Vector3,caption:String):
	var t:=Label3D.new()
	t.font=_type
	t.font_size=64
	t.pixel_size=size/64.
	t.modulate=MILK
	t.outline_size=0
	t.text=caption
	t.double_sided=false
	t.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(t)
	t.position=p
	t.rotation=angle

func _contact(parent:Node3D,size:Vector2,offset:Vector3):
	var q:=_part(parent,_shade,offset)
	q.scale=Vector3(size.x,size.y,1)
	q.rotation.x=-PI*.5
	q.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func build(n:Node3D)->Dictionary:
	_prepare()
	var detail:=Node3D.new()
	n.add_child(detail)
	var low:=_part(n,_distant)
	low.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	low.hide()
	_part(detail,_frame)
	_contact(detail,Vector2(1.31,1.82),U*.024)
	var basket:=_part(detail,_basket)
	_badge(basket,Vector3(0,1.107,.842),.031,Vector3(-.89,0,0),"惠 民 鲜 市   •   H U I M I N")
	_badge(basket,_badge_pt(-.039,.001,.034),.044,Vector3(.165,PI,0),"惠民鲜市")
	_badge(basket,_badge_pt(0.,0.,-.023),.041,Vector3(-.165,0,0),"安全慢行")
	var wheels:=[]
	for s in [-1.,1.]:
		_badge(basket,_wall(s,.505,.82)+X*s*.034,.046,Vector3(0,s*1.515,-.115*s),"惠 民 鲜 市")
		for k in [-1.,1.]:
			var p:=Vector3(s*(.405 if k>0 else .353),0,k*.525)
			var caster:=_part(detail,_caster,p)
			var wheel:=_part(caster,_tyre,Vector3(0,.116,.045))
			_contact(caster,Vector2(.20,.31),Vector3(0,.026,.045))
			wheels.append([caster,wheel,p])
	var supports:=[]
	return {root=n,supports=supports,detail=detail,low=low,bed=basket,wheels=wheels,pos=n.global_position,yaw=n.global_rotation.y,vel=Vector3.ZERO,
			rate=0., tilt=Vector3.ZERO,clock=0.,cargo={}, impulse=0.,spin_accel=0.,serial=0,heavy_height=0.,rear_only=false}

# Cargo moves in the cart's non-inertial frame. A parcel stores its own mass,
# compliant footprint, angular momentum, flight phase and contact response.
# The packing sampler only chooses the drop point. It is never a position lock.
const LONG := ["黄瓜","法棍","鳗鱼","竹签","辣椒","炸串面包","臭咸鱼","羊肉串"]
const ROLLING := ["西瓜","生菜","手串"]
var _extents: Dictionary={}
var _points: Dictionary={}

func _oriented(g:Dictionary,m:Basis)->AABB:
	if not _points.has(g.title):
		var vertices:=PackedVector3Array()
		for c in g.n.get_children():
			if c is MeshInstance3D and c.mesh:
				for i in c.mesh.get_surface_count():
					vertices.append_array(c.transform*c.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		_points[g.title]=vertices
	var vv:PackedVector3Array=_points[g.title]
	if vv.is_empty():return Transform3D(m,Vector3.ZERO)*_bbox(g)
	var v:PackedVector3Array=Transform3D(m,Vector3.ZERO)*vv
	var box:=AABB(v[0],Vector3.ZERO)
	for p in v:box=box.expand(p)
	return box

func _bounds(parent:Node3D,xf:Transform3D,boxes:Array):
	for node in parent.get_children():
		if not node is Node3D: continue
		var rel:=xf*(node as Node3D).transform
		if node is MeshInstance3D and node.mesh and node.visible:
			boxes.append(rel*node.get_aabb())
		if node.get_child_count(): _bounds(node,rel,boxes)

func _bbox(g:Dictionary)->AABB:
	if _extents.has(g.title):return _extents[g.title]
	var boxes:=[]
	_bounds(g.n,Transform3D.IDENTITY,boxes)
	var box:AABB=boxes[0] if boxes.size() else AABB(Vector3.ONE*-.2,Vector3.ONE*.4)
	for b in boxes:box=box.merge(b)
	_extents[g.title]=box
	return box

func _landing(rig:Dictionary,b:Dictionary)->Vector3:
	var r:Vector3=b.half
	if rig.cargo.is_empty():
		return Vector3((.455-r.x)*-.75,1.015+r.y,-.266 if r.x>.245 else -.194)
	var best:=-INF
	var target:=Vector3.ZERO
	var phase:float=rig.serial*1.73
	for i in 38:
		var angle:=i*2.39996+phase
		var arm:=minf(1.,sqrt(i/22.))/maxf(absf(sin(angle)),absf(cos(angle)))
		var p:=Vector3((.474-r.x)*cos(angle)*arm,0.,(.581-r.z)*sin(angle)*arm-.037)
		var cost:=.36-p.length()*.17
		if b.wide:cost+=absf(p.z)*.65
		else:
			for other in rig.cargo.values():
				if other.wide:
					var z:float=other.landing.z if other.flight>0 else other.p.z
					cost+=clampf(-signf(z)*p.z*.98,-.3,.25)
		for peer in rig.cargo.values():
			if peer.oversized:continue
			var pp:Vector3=peer.landing if peer.flight>0 else peer.p
			var d:Vector3=(p-pp).abs()/(r+peer.half)
			cost+=clampf(maxf(d.x,d.z)-1.,-.82,.3)
		if cost>best:
			best=cost
			target=p
	target.y=1.015+r.y
	return target

func t_round(title:String)->bool:
	return title in ["千层蛋糕","慕斯蛋糕","芥末蛋糕","麻薯","大列巴","虎皮面包","酱味大鸡"]

func insert(rig:Dictionary,g:Dictionary,origin:Vector3):
	var item:Node3D=g.n
	var wide:bool=g.size>1
	var soft:bool=g.zone==1 or g.title in ["抹布","生菜","拖鞋","酱味大鸡"]
	var rolling:bool=g.title in ROLLING
	var long:bool=g.title in LONG
	var mass:=maxf(.3,g.mass)
	var bounds:=_bbox(g)
	rig.serial+=1
	rig.cargo.erase(item)
	var phase:=sin(rig.serial*2.814+g.price)
	var size:=bounds.size.max(Vector3.ONE*.05)
	var oversized:bool=g.title in ["电视机","洗衣机"]
	var base:=Vector3(-.061+.042*phase,.047*phase,.024*phase)
	var scale_factor:=minf(1.32,minf(.475/size.x,minf(.645/size.y,.537/size.z)))
	var ext:Vector3=.5*size*scale_factor
	var rounded:bool=rolling or t_round(g.title)
	if oversized:
		scale_factor=1.
		ext=size*.5
		base=Vector3(-PI/3. if g.title=="电视机" else -.057,0.,0.)
	elif wide:
		base=Vector3(-.024+.007*phase,.009*phase,.009*phase)
		if g.title in ["微波炉","烤箱","空调","音响"]:
			base.x=-1.566+.003*phase
			size=Vector3(size.x,size.z,size.y)
		scale_factor=1.
		ext=Vector3(size.x*.474,size.y*.493,size.z*.47)*scale_factor
	elif long:
		var thin:bool=g.title in ["法棍","鳗鱼","臭咸鱼"]
		scale_factor=minf(1.29,minf(.455/size.x,.887/size.y))
		if thin:scale_factor=minf(1.33,.93/size.y)
		base=Vector3(-.235+.055*phase,.106*phase,(.302 if thin else .125)-.12*phase)
		ext=Vector3(.15 if thin else minf(.203,size.x*scale_factor*.46),size.y*scale_factor*.421,.221 if thin else .247)
	elif rounded:
		ext.x*=.94
		ext.y*=.95
		ext.z*=.94
	else:
		ext.x*=.946
		ext.z*=.961
		ext.y*=.962
		if size.z<size.y*.65:
			base.x=-.385+.1*phase
			ext.z=maxf(.178,ext.z)
			ext.y*=.96
	var center:=bounds.get_center()*scale_factor
	if not oversized:
		var rotation:=Basis.from_euler(base)
		var material_box:=_oriented(g,rotation)
		if not wide and not (long and g.title in ["鳗鱼","臭咸鱼","法棍"]):
			scale_factor=minf(scale_factor,.461/material_box.size.x)
		center=rotation.inverse()*material_box.get_center()*scale_factor
		ext=material_box.size*.5*scale_factor+Vector3(.004,.002,.004)
		if long:ext+=Vector3(.008,0.,0.)
		if wide and g.title not in ["音响","电饭煲"]:ext+=Vector3(.008,.002,.008)
	var start:Basis=item.global_basis.orthonormalized()
	var length:float=origin.distance_to(rig.root.global_position+U*.76)
	var duration:=clampf(.17+length*.045+sqrt(mass)*.018,.20,.49)
	if oversized and not rig.cargo.is_empty():duration+=.22
	var b:={
		model=item,half=ext,center=center,scale=scale_factor,
		origin=origin,orient=start,flight=duration,span=duration,
		shelf_side=g.side if oversized and g.has("side") and g.has("pos") and origin.distance_squared_to(g.pos)<.0009 else 0,
		p=Vector3.ZERO,v=Vector3.ZERO,rest=base,rot=base,spin=Vector3.ZERO,
		inv=1./sqrt(mass+.2),heavy=mass>4.,wide=wide,soft=soft,roll=rolling,
		bounce=.155 if soft else (.21 if mass>5. else .333),
		drag=4.25 if rolling else (7. if not soft else 8.), squash=0.,
		phase=phase,transition=0.,long=long,oversized=oversized,tv=g.title=="电视机"
	}
	b.landing=Vector3(0,1.38,-.076) if oversized else _landing(rig,b)
	if not oversized and rig.rear_only:b.landing.z=.383
	rig.cargo[item]=b
	item.global_position=origin

func _flight(rig:Dictionary,b:Dictionary,dt:float):
	var item:Node3D=b.model
	var n:Node3D=rig.root
	b.flight=maxf(0.,b.flight-dt)
	var t:float=1.-b.flight/b.span
	var u:=1.-t
	var a:Vector3=b.origin
	# Withdraw face-on below the upper shelf before beginning the lift.
	if b.oversized and b.shelf_side:
		var approach:=smoothstep(0.,.25,t)
		var out:=a+Vector3(0.,.105,b.shelf_side*(.84 if b.tv else 1.04))
		if t<.25:
			item.global_transform=Transform3D(b.orient,a.lerp(out,approach))
			return
		a=out
		t=(t-.25)/.75
		u=1.-t
	var target:Vector3=n.to_global(b.landing)
	var height:=maxf(a.y+.28,target.y+.22)
	if b.oversized:height+=2.14 if rig.cargo.size()>1 else .37
	elif rig.rear_only:height+=1.36
	elif b.wide:height+=.37
	var h1:=Vector3(a.x,height,a.z)
	var h2:=Vector3(target.x,height,target.z)
	var p:=a*u*u*u+3.*h1*u*u*t+3.*h2*u*t*t+target*t*t*t
	if rig.rear_only and rig.cargo.size()>1:
		# Lift over the screen edge and lower vertically behind it.
		var approach:=smoothstep(.14,.70,t)
		p.x=lerpf(a.x,target.x,approach)
		p.z=lerpf(a.z,target.z,approach)
	var fac:=smoothstep(0.,1.,t)
	var tw:=Vector3(.23,.33*b.phase,-.26)*sin(t*PI)
	var end:Basis=n.global_basis*Basis.from_euler(b.rest+tw)
	var basis:Basis=b.orient.slerp(end.orthonormalized(),fac).scaled(Vector3.ONE*lerpf(1.,b.scale,fac))
	item.global_transform=Transform3D(basis,p-n.global_basis*Basis.from_euler(b.rest)*b.center*fac)
	if b.flight<=0.:
		b.p=b.landing
		b.v=Vector3(-.22*b.phase,-minf(3.,(height-target.y)*3./b.span),.11*b.phase)
		b.spin=Vector3(.5,.32*b.phase,-.48)

func _bounds_contact(rig:Dictionary,b:Dictionary):
	var p:Vector3=b.p
	var v:Vector3=b.v
	var r:Vector3=b.half
	var gate:=clampf((p.y-.485)*2.17,0.,1.)
	var z0:float=-.626-.02*gate+r.z
	var z1:float=.538+.01*gate-r.z
	if rig.rear_only:
		if b.roll:z1+=smoothstep(.88,1.14,p.y)*.054
		z0=minf(z1,.115+r.z)
	var half_width:=maxf(.002,.477+.008*gate+.014*p.z-r.x)
	var new_x:=clampf(p.x,-half_width,half_width)
	var new_z:=clampf(p.z,z0,z1)
	if not is_equal_approx(new_x,p.x):
		var nx:=signf(new_x-p.x)
		if v.x*nx<0:
			b.spin.z+=v.x*1.05
			v.x*=-b.bounce
		p.x=new_x
	if not is_equal_approx(new_z,p.z):
		var nz:=signf(new_z-p.z)
		if v.z*nz<0:
			b.spin.x-=v.z*1.02
			v.z*=-b.bounce
		p.z=new_z
	var bottom:=.486-.027*p.z+r.y+.016*r.z
	if p.y<bottom:
		p.y=bottom
		if v.y<-.57:
			b.spin+=Vector3(-.35,.22*b.phase,.44*b.phase)*(-v.y)
			b.squash=maxf(b.squash,minf(.145,-v.y*(.032 if b.soft else .008)))
			rig.impulse=maxf(rig.impulse,minf(.015,-v.y*.0028/b.inv))
			v.y*=-b.bounce
		elif v.y<0:v.y=0.
	b.p=p
	b.v=v

## Rounded products roll past each other. Boxes and appliances have flatter
## sides because they use a larger exponent in the contact distance.
func _separate(a:Dictionary,b:Dictionary):
	var d:Vector3=b.p-a.p
	var r:Vector3=a.half+b.half
	var overlap:=r-d.abs()
	if overlap.x<=0. or overlap.z<=0. or overlap.y<=0.: return
	var normalized:=d/r
	var q:=normalized.abs()
	var exponent:=16.
	if a.wide or b.wide:exponent=22.
	elif a.roll or b.roll:exponent=3.25
	elif a.long or b.long:exponent=10.
	elif a.soft or b.soft:exponent=8.
	var dist:=pow(pow(q.x,exponent)+pow(q.y,exponent)+pow(q.z,exponent),1./exponent)
	if dist>=1.:return
	var gradient:=Vector3(pow(q.x,exponent-1.),pow(q.y,exponent-1.),pow(q.z,exponent-1.))*normalized.sign()/r
	var depth:=minf(overlap.x,minf(overlap.y,overlap.z))
	var dir:=X
	if gradient.length_squared()>.0000005:
		depth=minf(depth,(1.-dist)*pow(dist,exponent-1.)/gradient.length())
		dir=gradient.normalized()
	if (a.wide or b.wide) and absf(dir.y)<.37 and absf(dir.z)<.5:
		dir=Z if d.z>=0 else -Z
	if absf(dir.y)>.6 and maxf(q.x,q.z)>.37 and not a.wide and not b.wide:
		var tangent:=Vector3(normalized.x,0.,normalized.z).normalized()
		dir=dir.lerp(tangent,.38).normalized()
	var share:float=a.inv/(a.inv+b.inv)
	var separation:=dir*maxf(depth-.002,0.)*.86
	a.p-=separation*share
	b.p+=separation*(1.-share)
	var speed:float=dir.dot(b.v-a.v)
	if speed<-.08:
		var push:Vector3=-dir*speed*(1.+minf(a.bounce,b.bounce))
		a.v-=push*share
		b.v+=push*(1.-share)
		var torque:=push.cross(U)*.91
		a.spin+=torque*share
		b.spin-=torque*(1.-share)
		if absf(dir.y)>.2 and speed<-.65:
			var side:=Vector3(d.x,0,d.z).normalized()
			var transfer:Vector3=side*minf(.76,-speed*.27)
			a.v-=transfer*share
			b.v+=transfer*(1.-share)
			a.spin-=transfer.cross(U)
			b.spin+=transfer.cross(U)
			a.squash=maxf(a.squash,.082 if a.soft else .017)
			b.squash=maxf(b.squash,.082 if b.soft else .017)

func _step(rig:Dictionary,active:Array,accel:Vector3,dt:float):
	for b in active:
		var push:Vector3=-accel*(.46 if b.heavy else .6)
		var arm:=Vector3(b.p.x,0,b.p.z)
		push+=arm*minf(23.,rig.rate*rig.rate)*.36
		push-=U.cross(arm)*rig.spin_accel*.52
		push-=U.cross(b.v)*rig.rate*.73
		var drag:=exp(-b.drag*dt)
		b.v.x=(b.v.x+push.x*dt)*drag
		b.v.z=(b.v.z+push.z*dt)*drag
		b.v.y-=15.6*dt
		b.p+=b.v*dt
		var torque:=Vector3(push.z,-rig.rate*1.92,-push.x)
		b.spin+=(torque*1.4+(b.rest-b.rot)*69.)*dt
		if b.roll:
			b.spin+=Vector3(b.v.z,0.,-b.v.x)*dt*33.
		b.spin*=exp(-dt*8.)
		b.rot+=b.spin*dt
		b.rot=b.rest+(b.rot-b.rest).limit_length(.031 if b.wide else (.49 if b.roll else (.052 if b.long else .092)))
		b.squash*=exp(-dt*13.)
	for j in 4:
		for i in active.size():
			for k in range(i):
				_separate(active[i],active[k])
		for b in active:_bounds_contact(rig,b)

func _oversize(rig:Dictionary,b:Dictionary,loc:Vector3,pitch:float,accel:Vector3,dt:float,roll:=0.):
	var rest:=Vector3(pitch,0.,roll+.008*b.phase)
	if b.flight<=0. and (b.rest-rest).length()>.46:
		b.transition=.30
		b.prev_rot=b.rot
		b.prev_pos=b.p
	b.rest=rest
	var top:float=loc.y+absf(cos(pitch))*(b.half.x if roll else b.half.y)+absf(sin(pitch))*b.half.z
	rig.heavy_height=maxf(rig.heavy_height,top*smoothstep(.01,.78,1.-b.flight/b.span))
	if b.flight>0.:
		b.landing=loc+U*.14
		_flight(rig,b,dt)
		if b.flight<=0.:
			b.rot=b.rest
			b.v=Vector3(0.,-2.12,0.)
			rig.impulse=.026
		return
	if b.transition>0.:
		b.transition=maxf(0.,b.transition-dt)
		var t:float=1.-b.transition/.30
		var q:=smoothstep(0.,1.,t)
		b.rot=b.prev_rot.lerp(rest,q)
		b.p=b.prev_pos.lerp(loc,q)+U*(.24 if b.tv else .68)*sin(t*PI)
		var pose:=Basis.from_euler(b.rot)
		b.model.transform=rig.bed.transform*Transform3D(pose,b.p-pose*b.center)
		b.v=Vector3.ZERO
		b.spin=Vector3.ZERO
		return
	var steps:=clampi(ceili(dt*90.),1,6)
	var h:=dt/steps
	for i in steps:
		b.v+=((loc-b.p)*192.-accel*.39-b.v*16.)*h
		b.p+=b.v*h
		b.p=loc+(b.p-loc).limit_length(.04)
		if b.p.y<loc.y-.006:
			b.p.y=loc.y-.006
			if b.v.y<-.44:
				b.v.y*=-.28
				b.spin.z+=.34*b.phase
			else:b.v.y=0.
		var torque:=Vector3(-accel.z*.47,-rig.rate*1.38,accel.x*.47)
		b.spin+=(torque+(b.rest-b.rot)*124.-b.spin*11.)*h
		b.rot+=(b.spin as Vector3).limit_length(4.)*h
		b.rot.y=clampf(b.rot.y,-.06,.06)
		b.rot.z=clampf(b.rot.z,roll-.044,roll+.044)
	var n:Node3D=b.model
	var tilt:=Basis.from_euler(b.rot)
	if not b.tv and roll==0.:
		b.p.y=maxf(b.p.y,.492-.027*b.p.z+b.half.y+.28*absf(tilt.x.y)+.26*absf(tilt.z.y))
	n.transform=rig.bed.transform*Transform3D(tilt,b.p-tilt*b.center)

func _place(rig:Dictionary,b:Dictionary):
	var n:Node3D=b.model
	var factor:=Vector3(1.+b.squash*.33,1.-b.squash,1.+b.squash*.33)
	var tilt:=Basis.from_euler(b.rot)
	var bed:Node3D=rig.bed
	var raised:=0.
	if not b.roll:
		raised=minf(.042,b.half.x*absf(b.rot.z-b.rest.z)+b.half.z*absf(b.rot.x-b.rest.x))
	var anchor:Vector3=b.p-tilt*(factor*b.center)+U*(raised-b.half.y*b.squash)
	n.transform=bed.transform*Transform3D(tilt*Basis.from_scale(factor*b.scale),anchor)

func update(rig:Dictionary,dt:float,items:Array):
	if dt<=0.:return
	var n:Node3D=rig.root
	var bed:Node3D=rig.bed
	var pos:=n.global_position
	var camera:=n.get_viewport().get_camera_3d()
	if camera:
		var far:=camera.global_position.distance_squared_to(pos)>(76.56 if rig.low.visible else 85.56)
		if far!=rig.low.visible:
			rig.low.visible=far
			rig.detail.visible=not far
	var yaw:=n.global_rotation.y
	var jump:Vector3=pos-rig.pos
	var yaw_delta:=angle_difference(rig.yaw,yaw)
	var teleport:=jump.length()>maxf(.51,dt*19.) or absf(yaw_delta)>1.
	var v:=jump/dt if not teleport else Vector3.ZERO
	var rate:=clampf(yaw_delta/dt,-11.,11.) if not teleport else 0.
	rig.spin_accel=clampf((rate-rig.rate)/dt,-80.,80.) if not teleport else 0.
	var accel:Vector3=(v-rig.vel).rotated(U,-yaw)/dt
	accel=accel.slide(U).limit_length(55.) if not teleport else Vector3.ZERO
	rig.pos=pos
	rig.yaw=yaw
	rig.vel=v
	rig.rate=rate
	var local_v:=v.rotated(U,-yaw)
	if rig.detail.visible and (local_v.length_squared()>.0005 or absf(rate)>.04):
		for wheel in rig.wheels:
			var caster:Node3D=wheel[0]
			var tyre:Node3D=wheel[1]
			var travel:=local_v+U.cross(wheel[2])*rate
			if travel.length_squared()>.001:
				var goal:=atan2(-travel.x,-travel.z)
				caster.rotation.y=rotate_toward(caster.rotation.y,goal,dt*minf(24.,6.+travel.length()*4.))
				tyre.rotation.x+=dt*travel.dot(caster.basis.z)/.096
	rig.clock+=dt*(7.+v.length()*8.)
	var load:=0.
	for g in items:load+=g.mass
	var target:=Vector3(-accel.z*.00062,0.,accel.x*.00062)
	rig.tilt=rig.tilt.lerp(target,1.-exp(-dt*13.))
	bed.rotation=rig.tilt
	bed.position.y=-minf(load*.00108,.031)-rig.impulse+sin(rig.clock)*minf(.002,local_v.length()*.0004)
	rig.impulse*=exp(-dt*18.)
	rig.heavy_height=0.
	rig.rear_only=items.any(func(g):return g.title=="洗衣机")
	if items.is_empty():
		for leg in rig.supports:leg.hide()
		rig.cargo.clear()
		return
	var active:=[]
	var washers:=[]
	var screens:=[]
	for item in rig.cargo.keys():
		if not is_instance_valid(item) or item.get_parent()!=n or not items.any(func(g):return g.n==item):
			rig.cargo.erase(item)
	for g in items:
		if not rig.cargo.has(g.n):insert(rig,g,g.n.global_position)
		var b:Dictionary=rig.cargo[g.n]
		if b.oversized:
			if b.tv:screens.append(b)
			else:washers.append(b)
		elif b.flight>0.:_flight(rig,b,dt)
		else:active.append(b)
	rig.rear_only=not washers.is_empty()
	var face_up:=.0
	for b in active:
		face_up=maxf(face_up,b.p.y+b.half.y)
	for j in washers.size():
		var b:Dictionary=washers[j]
		# An incoming washer tips the first one onto the forward carrier.
		var loc:=Vector3(0.,1.134,-.177)
		var roll:=.0
		var pitch:=-.064
		if washers.size()>1:
			if j==0:
				loc=Vector3(.0,1.377,-.599)
				pitch=-.014
				roll=PI*.5
			else:
				loc.z=.153
				pitch=-.029
		elif screens.size():
			loc.z=.154
			pitch=-.021
		elif items.size()>1:
			loc.z=-.274
			pitch=-.014
		_oversize(rig,b,loc,pitch,accel,dt,roll)
	for j in screens.size():
		var b:Dictionary=screens[j]
		# Screen straddles the upper bars. Loaded tubs leave the back edge
		# for ordinary groceries. A washer braces the TV against the nose.
		var loc:=Vector3(0.,1.308+j*.245,-.10)
		var pitch:=-PI/3.
		if washers.size():
			loc=Vector3(0.,1.432,-.537)
			pitch=.379
		elif active.size():
			loc.z=-.173
			loc.y=maxf(loc.y,minf(1.8,face_up+.351))
		_oversize(rig,b,loc,pitch,accel,dt)
	_braces(rig,screens,washers)
	var count:=clampi(ceili(dt*90.),1,6)
	for j in count:_step(rig,active,accel,dt/count)
	for b in active:_place(rig,b)

func _post(rig:Dictionary,index:int,anchor:Vector3,contact:Vector3):
	if index>=rig.supports.size():
		rig.supports.append(_part(rig.detail,_stand))
	var leg:MeshInstance3D=rig.supports[index]
	var v:=contact-anchor
	leg.visible=v.length_squared()>.0001
	if leg.visible:
		var pose:=Basis(Quaternion(U,v.normalized()))*Basis.from_scale(Vector3(1.,v.length(),1.))
		leg.transform=Transform3D(pose,anchor)

# Telescoping padded stays, only for loads that rest on or above the lip.
# They are not colliders and do not change the centres used by the solver.
func _braces(rig:Dictionary,screens:Array,washers:Array):
	if not rig.detail.visible:return
	var p:Transform3D=rig.bed.transform
	var i:=0
	if not screens.is_empty() and screens[0].flight<=0.:
		var screen:Transform3D=screens[0].model.transform
		for s in [-1.,1.]:
			if washers.size():
				_post(rig,i,p*_wall(s*.94,0.,1.),screen*Vector3(s*.49,-.49,.03))
				i+=1
			else:
				for y in [.286,-.382]:
					_post(rig,i,p*_wall(s,.16 if y>0 else .75,1.),screen*Vector3(s*.49,y,-.057))
					i+=1
					if screens.size()>1 and screens[1].flight<=0.:
						var top:Transform3D=screens[1].model.transform
						_post(rig,i,screen*Vector3(s*.49,y,.071),top*Vector3(s*.49,y,-.057))
						i+=1
	if washers.size()>1 and washers[0].flight<=0.:
		var washer:Transform3D=washers[0].model.transform
		if washer.basis.x.y>.91:
			for s in [-1.,1.]:
				for k in [0.,.174]:
					_post(rig,i,p*_wall(s,k,1.),washer*Vector3(-.394,-s*.48,-.098+k*1.22))
					i+=1
	for j in range(i,rig.supports.size()):rig.supports[j].hide()

