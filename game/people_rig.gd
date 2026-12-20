extends RefCounted
## Original articulated shoppers. Each rigid part is a single vertex-coloured
## surface. Directions are local to the shopping cart, with -Z forward.

const UP=Vector3.UP
const X=Vector3.RIGHT
const F=Vector3.FORWARD
const O=Vector3.ZERO
const DARK="372835"
const GOLD="e9b650"
const PALE="fff2d6"
const SHOE="442e43"
const THEMES=[
	["ac3049","742745","f9b354","e0dcd6","aaa3b2","f6b892","3a2835","2d7974"],
	["685693","393557","e7b456","b5afc2","79768c","edac86","4d2f48","f7e1b1"],
	["248579","124958","ffac91","72626b","443c50","d9906e","bc8131","f3a746"],
	["d68b36","893e2a","b0dfd0","ab9686","685264","ffcc9b","652d32","be3240"]
]
var _m:StandardMaterial3D
var _mesh:MeshInstance3D
var _v=PackedVector3Array()
var _n=PackedVector3Array()
var _c=PackedColorArray()
var _i=PackedInt32Array()
var _coarse=PackedInt32Array()
var _levels=[]
var _sphere:SphereMesh
var _sole_texture:QuadMesh
var _id=0
var coat
var trim
var scarf
var hair
var root
var skin
var frame
var accent

func _node(parent:Node3D,pos:Vector3=O)->Node3D:
	var node=Node3D.new()
	parent.add_child(node)
	node.position=pos
	return node

func _flush():
	if _mesh and _v.size()>0:
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=_v
		arrays[Mesh.ARRAY_NORMAL]=_n
		arrays[Mesh.ARRAY_COLOR]=_c
		arrays[Mesh.ARRAY_INDEX]=_i
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		_mesh.mesh=mesh
		_mesh.material_override=_m
		if _id>0 and _coarse.size()>0:
			var low=ArrayMesh.new()
			arrays[Mesh.ARRAY_INDEX]=_coarse
			low.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			_levels.append([_mesh,mesh,low])
	_coarse=PackedInt32Array()
	_v=PackedVector3Array()
	_n=PackedVector3Array()
	_c=PackedColorArray()
	_i=PackedInt32Array()
	_mesh=null

func _part(parent:Node3D,pos:Vector3=O,casts=true)->MeshInstance3D:
	_flush()
	_mesh=MeshInstance3D.new()
	parent.add_child(_mesh)
	_mesh.position=pos
	if not casts:_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _mesh

func _shade(col,light=1.0)->Color:
	var rgb=Color(col)
	return Color(rgb.r*light,rgb.g*light,rgb.b*light)

func _strip(start:int,sides:int,rows:int):
	for a in range(start,start+(rows-1)*sides,sides):
		for j in sides:
			var p=a+j
			var q=a+(j+1)%sides
			_i.append(p)
			_i.append(q)
			_i.append(p+sides)
			_i.append(q)
			_i.append(q+sides)
			_i.append(p+sides)

	if _id==0:return
	# Keep the same positions at both levels, skipping alternate rings and sides.
	var delta=2 if rows>=5 else 1
	var around=2 if sides>=6 else 1
	for j in range(0,rows-1,delta):
		var lower=start+j*sides
		var upper=start+mini(j+delta,rows-1)*sides
		for k in range(0,sides,around):
			var k1=k+around if k+around<sides else 0
			_coarse.append(lower+k)
			_coarse.append(lower+k1)
			_coarse.append(upper+k)
			_coarse.append(lower+k1)
			_coarse.append(upper+k1)
			_coarse.append(upper+k)

# A lathed profile of [height, x radius, z radius, optional z offset] rows.
# exponent < 1 gives a softly squared-off silhouette.
func _lathe(center:Vector3,profile:Array,col,exponent=1.,sides=16,basis=Basis.IDENTITY):
	var base=_v.size()
	var cross_section=[]
	for j in sides:
		var a=TAU*j/sides
		cross_section.append(Vector3(signf(sin(a))*pow(absf(sin(a)),exponent),0.,-signf(cos(a))*pow(absf(cos(a)),exponent)))
	for k in profile.size():
		var row=profile[k]
		var shade=_shade(col,lerpf(.78,1.04,float(k)/maxf(1,profile.size()-1)))
		for dv in cross_section:
			var vertex=center+basis*Vector3(dv.x*row[1],row[0],dv.z*row[2]+(row[3] if row.size()>3 else 0.))
			_v.append(vertex)
			_c.append(shade)
	for k in profile.size():
		for j in sides:
			var i=base+k*sides
			var x_tan=_v[i+(j+1)%sides]-_v[i+(j+sides-1)%sides]
			var y_tan=_v[mini(i+sides,_v.size()-sides)+j]-_v[maxi(i-sides,base)+j]
			_n.append(y_tan.cross(x_tan).normalized())
	_strip(base,sides,profile.size())
	for e in [0,profile.size()-1]:
		if profile[e][1]<.002:continue
		var i=base+sides*e
		for j in range(1,sides-1):
			_i.append(i)
			_i.append(i+j+(1 if not e else 0))
			_i.append(i+j+(0 if not e else 1))
		if _id>0:
			var delta=2 if sides>=6 else 1
			for j in range(delta,sides-delta,delta):
				_coarse.append(i)
				_coarse.append(i+j+(delta if not e else 0))
				_coarse.append(i+j+(0 if not e else delta))

func _orb(p:Vector3,r:Vector3,col,angle=0.,sides=12,rows=7):
	var profile=[]
	for j in rows+1:
		var a=PI*(float(j)/rows-.5)
		var radial=maxf(.004,cos(a))
		profile.append([r.y*sin(a),r.x*radial,r.z*radial])
	_lathe(p,profile,col,1.,sides,Basis(Vector3.BACK,angle))

func _line(points:Array,r,col,sides=6):
	var base=_v.size()
	var c=_shade(col)
	var axis=F
	for j in points.size():
		var along=(points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]).normalized()
		if absf(along.dot(axis))>.99:axis=UP if absf(along.y)<.9 else X
		var across=axis.cross(along).normalized()
		axis=along.cross(across)
		for k in sides:
			var a=TAU*k/sides
			var radial=cos(a)*axis+sin(a)*across
			_v.append(points[j]+radial*(r[j] if r is Array else r))
			_n.append(radial)
			_c.append(c)
	_strip(base,sides,points.size())

func _loop(p:Vector3,rx:float,ry:float,r:float,col,tilt=0.,horizontal=false,sides=24):
	var points=[]
	for j in sides+1:
		var a=TAU*j/sides
		var x=cos(a)*rx
		var y=sin(a)*ry
		points.append(p+(Vector3(x,0.,y) if horizontal else Vector3(x,y+tilt*x,0.)))
	_line(points,r,col)

func _flower(p:Vector3,scale:float,col,back=false):
	for j in 5:
		var a=TAU*j/5.
		var offset=Vector3(-sin(a),cos(a),0.)*.55*scale
		_orb(p+offset,Vector3(.32,.49,.23)*scale,col,a,7,4)
	_orb(p+Vector3.BACK*(.14 if back else -.14)*scale,Vector3.ONE*.29*scale,GOLD,0,7,4)

func _hair_back():
	# Tapered comb lines swept up from the nape into the bun.
	var profile=[
		[-.178,.205,.087,.176],[-.148,.286,.142,.146],[-.071,.335,.194,.112],
		[.017,.349,.224,.092],[.091,.36,.247,.074],[.148,.359,.262,.062],
		[.194,.355,.276,.053],[.247,.316,.275,.045],[.282,.291,.273,.033],
		[.311,.245,.232,.028],[.344,.179,.204,.023]]
	for j in range(-5,6):
		var path=[]
		for k in profile.size():
			var t=float(k)/float(profile.size()-1)
			var row=profile[k]
			var a=float(j)*.207*(.96-.75*t*t*t)+.12*sin(t*4.66)+.025*sin(t*TAU-j*.8)
			path.append(Vector3(row[1]*signf(sin(a))*pow(absf(sin(a)),.79),row[0],row[2]*pow(cos(a),.79)+row[3]))
		var light=Color(root).lerp(Color(hair),.126+.059*(j%2))
		_line(path,[.002,.01,.013,.016,.014,.012,.011,.009,.006,.004,.001],light,8)
	if _id==0:
		for j in range(-2,3):
			var trail=[]
			for i in 12:
				var t=float(i)/11.
				var phi=t*PI-1.363
				var a=j*.31+phi*.246
				trail.append(Vector3(-.004+.16*cos(phi)*sin(a),.421+.13*sin(phi),.158+.149*cos(phi)*cos(a)))
			_line(trail,.0045,Color(hair).darkened(.114),6)
		_orb(Vector3(0,.303,.332),Vector3(.046,.037,.03),trim)
		for s in [-1,1]:
			_orb(Vector3(.055*s,.319,.321),Vector3(.053,.035,.021),coat,.33*s)
			_orb(Vector3(.047*s,.264,.326),Vector3(.023,.061,.014),coat,.59*s)
		_flower(Vector3(0,.31,.356),.027,scarf,true)

func _head(top):
	var head=_part(top,Vector3(0,.856,-.086))
	_lathe(O,[[-.267,.025,.03,-.027],[-.251,.144,.142,-.026],[-.205,.249,.204,-.022],[-.14,.316,.246,-.01],[-.064,.336,.268], [.09,.33,.273],[.19,.305,.253],[.242,.206,.16],[.263,.01,.012]],skin,.69,28)
	# The lower hairline leaves room for the ears, cheeks and glasses.
	_lathe(O,[[-.221,.012,.01,.194],[-.186,.19,.09,.176],[-.151,.288,.143,.145],[-.07,.334,.195,.11],[.091,.36,.248,.071],[.194,.354,.279,.05],[.28,.292,.274,.033],[.331,.21,.203,.025],[.354,.012,.012,.016]],root,.79,24)
	_orb(Vector3(0,.198,.019),Vector3(.361,.18,.32),hair,0,20,10)
	for s in [-1,1]:
		_orb(Vector3(.335*s,-.051,-.014),Vector3(.058,.081,.055),skin,.2*s)
		_orb(Vector3(.351*s,-.057,-.057),Vector3(.028,.041,.014),"d58575")
		_orb(Vector3(.348*s,-.126,-.033),Vector3(.022,.03,.022),GOLD)
		_orb(Vector3(.348*s,-.155,-.03),Vector3(.02,.022,.021),accent)
		_orb(Vector3(.318*s,.09,-.091),Vector3(.043,.133,.114),hair,.08*s)
		_orb(Vector3(.212*s,-.101,-.238),Vector3(.064,.029,.014),"e78271",-.23*s)
		_line([Vector3(.205*s,-.144,-.235),Vector3(.228*s,-.136,-.226),Vector3(.247*s,-.125,-.215)],.004,"c57864")
		_line([Vector3(.168*s,-.14,-.243),Vector3(.19*s,-.135,-.239)],.0038,"c57864")
		_line([Vector3(.27*s,.034,-.293),Vector3(.32*s,.019,-.175),Vector3(.347*s,.011,0)],.009,frame)
		_loop(Vector3(.139*s,.004,-.302),.122,.105 if _id!=2 else .08,.014,frame,[.0,.21,.04,.09][_id]*s)
		_orb(Vector3(.259*s,.016,-.304),Vector3(.013,.01,.01),GOLD)
	_line([Vector3(-.026,.031,-.304),Vector3(0,.041,-.316),Vector3(.026,.031,-.304)],.012,frame)
	_orb(Vector3(.0,-.062,-.284),Vector3(.046,.037,.044),"e79779")
	_orb(Vector3(.0,-.052,-.31),Vector3(.03,.017,.018),skin)
	# Hairstyles differ in silhouette as well as colour.
	if _id==1:
		for j in 12:
			var a=TAU*j/12.
			_orb(Vector3(.303*sin(a),.215+.025*cos(a*3.),.268*cos(a)),Vector3(.115,.117,.107),hair if j%3 else root)
		for j in 7:
			var a=TAU*j/7.
			_orb(Vector3(.169*sin(a),.327,.164*cos(a)),Vector3(.141,.116,.136),hair)
	elif _id==2:
		_orb(Vector3(0,.231,-.217),Vector3(.326,.114,.094),hair,.03)
		for s in [-1,1]:
			_orb(Vector3(.332*s,.017,.086),Vector3(.064,.235,.178),hair,s*.082)
			_orb(Vector3(.316*s,-.146,.102),Vector3(.098,.093,.166),hair)
		_line([Vector3(.193,.171,-.292),Vector3(.285,.213,-.263)],.012,GOLD)
		_flower(Vector3(.254,.202,-.279),.046,accent)
	else:
		for s in [-1,1]:
			_orb(Vector3(s*.16,.222,-.201),Vector3(.2,.102,.104),hair,-s*.435)
			_orb(Vector3(s*.266,.153,-.154),Vector3(.101,.084,.113),hair,-s*.77)
		for j in 5:
			var a=PI*j/4.
			_orb(Vector3(.256*cos(a),.208+.076*sin(a),.117),Vector3(.121,.105,.15),hair,-a*.5)
		_orb(Vector3(.048,.226,-.273),Vector3(.138,.07,.046),hair,.27)
		if _id==3:
			_orb(Vector3(0,.303,.23),Vector3(.26,.164,.159),root)
			_orb(Vector3(0,.346,.23),Vector3(.25,.156,.157),hair)
		else:
			_orb(Vector3(0,.307,.16),Vector3(.169,.04,.154),coat)
			_orb(Vector3(0,.378,.168),Vector3(.146,.099,.133),root)
			_orb(Vector3(-.004,.421,.158),Vector3(.16,.131,.148),hair)
			_line([Vector3(-.151,.362,.158),Vector3(.211,.421,.148)],.01,GOLD)
			_orb(Vector3(.217,.423,.148),Vector3.ONE*.024,accent)
		_flower(Vector3(.256,.276,-.244),.074,coat)
	_hair_back()
	# Normal, blinking and stunned expressions.
	var eyes=_part(head,O,false)
	for s in [-1,1]:
		if _id==2:
			_line([Vector3(.072*s,-.002,-.278),Vector3(.107*s,.027,-.28),Vector3(.138*s,.032,-.278),Vector3(.162*s,.026,-.277),Vector3(.197*s,-.006,-.273)],[.005,.012,.015,.014,.005],DARK)
		else:
			_orb(Vector3(.132*s,.007,-.27),Vector3(.078,.071,.019),PALE,0.,16,7)
			var angle=.045 if _id!=1 else .038
			_line([Vector3(.057*s,.031,-.277),Vector3(.095*s,angle+.012,-.284),Vector3(.141*s,angle+.029,-.28),Vector3(.18*s,angle+.027,-.274),Vector3(.213*s,.048,-.272)],[.004,.011,.014,.012,.003],DARK,7)
	var pupils=_part(eyes,O,false)
	for s in [-1,1]:
		var x=.12*s+([.007,-.007,0.,.004][_id])
		var y=.004 if _id!=1 else -.004
		_orb(Vector3(x,y,-.286),Vector3(.032,.048 if _id!=1 else .042,.012),DARK,0,14,7)
		_orb(Vector3(x-.011,y+.017,-.298),Vector3(.011,.014,.005),"ffffff",0,8,5)
		_orb(Vector3(x+.008,y-.018,-.298),Vector3(.005,.006,.004),"ffc782",0,7,4)
	pupils.visible=_id!=2
	var expression=_part(head,O,false)
	for s in [-1,1]:
		var lift=.018 if s<0 and _id==0 else 0.
		var slope=[.031,.043,-.018,-.029][_id]
		var r=.114+lift
		_line([Vector3(.059*s,r,-.291),Vector3(.083*s,r+.003,-.295),Vector3(.132*s,r+slope*.72,-.295),Vector3(.175*s,r+slope,-.29),Vector3(.213*s,r+slope*.88,-.283)],[.004,.012,.016,.012,.002],DARK,8)
	var mouth=_part(head,O,false)
	match _id:
		0:
			# The sneer is two tapered arcs. The enamel sits inside the lip.
			_line([Vector3(-.117,-.113,-.257),Vector3(-.099,-.131,-.257),Vector3(-.063,-.156,-.256),Vector3(-.009,-.163,-.257),Vector3(.049,-.156,-.253),Vector3(.079,-.139,-.256),Vector3(.088,-.129,-.257)],[.006,.012,.024,.028,.02,.01,.003],"7a3338",12)
			_line([Vector3(-.102,-.125,-.268),Vector3(-.065,-.146,-.274),Vector3(-.015,-.151,-.278),Vector3(.044,-.147,-.27),Vector3(.076,-.138,-.266)],[.001,.011,.012,.01,.002],PALE,10)
			_line([Vector3(-.072,-.14,-.288),Vector3(-.069,-.154,-.288)],.0018,"c58b66",5)
			_orb(Vector3(-.087,-.132,-.274),Vector3(.011,.008,.004),GOLD,-.34,7,5)
		1:
			_line([Vector3(-.07,-.148,-.254),Vector3(-.026,-.139,-.259),Vector3(.025,-.14,-.257),Vector3(.077,-.157,-.252)],[.005,.01,.009,.005],"893542")
			_orb(Vector3(-.122,-.169,-.239),Vector3(.007,.007,.009),DARK,0,7,5)
		2:
			_line([Vector3(-.067,-.124,-.257),Vector3(0,-.161,-.254),Vector3(.067,-.124,-.257)],[.005,.028,.005],"792f42",11)
		3:
			_orb(Vector3(0,-.144,-.256),Vector3(.033,.038,.013),"a83b48")
			_orb(Vector3(0,-.144,-.266),Vector3(.021,.026,.009),"532937")
	var blink=_part(head,O,false)
	for s in [-1,1]:
		_line([Vector3(.075*s,-.002,-.282),Vector3(.133*s,-.008,-.279),Vector3(.185*s,.007,-.276)],.009,DARK)
	var shock=_part(head,O,false)
	for s in [-1,1]:
		var spiral=[]
		for j in 29:
			var a=PI*3.75*j/28.
			var r=.004+j*.0024
			spiral.append(Vector3(.135*s+r*cos(a),.011+r*sin(a),-.288))
		_line(spiral,.009,DARK)
		_orb(Vector3(.127*s,.131,-.286),Vector3(.065,.015,.014),DARK,-.37*s)
	var yelp=_part(head,Vector3(0,-.151,-.254),false)
	_orb(Vector3(0,-.003,0),Vector3(.084,.058,.021),"78333c",0,18)
	_orb(Vector3(0,-.002,-.006),Vector3(.075,.048,.018),"47233b",0,16)
	_orb(Vector3(0,-.029,-.021),Vector3(.043,.018,.007),"ee8178")
	_orb(Vector3(-.017,.034,-.018),Vector3(.033,.012,.006),PALE)
	var sparks=_part(head,UP*.445,false)
	for j in 3:
		var a=TAU*j/3.
		var center=Vector3(cos(a)*.34,.08*sin(a),sin(a)*.34)
		for i in 5:
			var angle=TAU*i/5.
			var dir=Vector3(cos(angle),sin(angle),0.)
			_line([center,center+dir*.031,center+dir*.071],[.026,.021,.002],GOLD if j!=1 else PALE,6)
	return {pivot=head,pupils=pupils,eyes=eyes,mouth=mouth,yelp=yelp,stars=sparks,normal=expression,blink=blink,shock=shock}
func _body(parent):
	var top=_part(parent,Vector3(0,.68,.03))
	_lathe(O,[[-.158,.01,.01],[-.15,.215,.178],[-.112,.27,.206],[.045,.269,.203],[.124,.203,.184],[.127,.013,.024]],"303348",.89,18)
	_lathe(O,[[-.104,.019,.01],[-.097,.226,.195],[-.063,.294,.227],[-.006,.303,.228],[.119,.289,.231],[.208,.274,.243,-.012],[.342,.278,.221,-.017],[.442,.253,.208,-.02],[.517,.186,.161,-.023],[.542,.066,.078,-.026]],coat,.84,20)
	_loop(Vector3(0,-.051,0),.3,.227,.016,trim,0,true)
	_loop(Vector3(0,-.024,0),.302,.228,.0055,scarf,0,true)
	_orb(Vector3(0,.561,-.04),Vector3(.121,.142,.121),skin)
	# Piped front closure and frog buttons.
	_line([Vector3(0,-.052,-.229),Vector3(0,.12,-.237),Vector3(0,.207,-.256),Vector3(0,.348,-.239),Vector3(0,.431,-.23)],.014,trim)
	for k in 4:
		var p=Vector3(0,.066+.098*k,-[.236,.249,.25,.236][k])
		_orb(p,Vector3(.024,.021,.013),GOLD,0,8,5)
		if _id in [0,2]:
			_orb(p+X*.04,Vector3(.04,.007,.007),GOLD,0,8,4)
			_orb(p-X*.04,Vector3(.04,.007,.007),GOLD,0,8,4)
	for s in [-1,1]:
		_line([Vector3(s*.081,.102,-.226),Vector3(s*.154,.11,-.207),Vector3(s*.217,.137,-.166)],.019,trim)
		_line([Vector3(s*.091,.103,-.24),Vector3(s*.17,.118,-.214),Vector3(s*.209,.133,-.181)],.005,GOLD)
		_orb(Vector3(s*.145,.446,-.106),Vector3(.115,.065,.086),trim,-s*.42)
	# Scarf draped in two padded folds. Ends swing under acceleration.
	_orb(Vector3(0,.477,-.014),Vector3(.231,.082,.232),scarf)
	_orb(Vector3(-.012,.453,-.05),Vector3(.223,.055,.215),scarf,-.087)
	_orb(Vector3(-.128,.421,-.222),Vector3(.053,.045,.047),scarf)
	_orb(Vector3(-.118,.424,-.264),Vector3(.03,.028,.009),GOLD)
	_orb(Vector3(-.118,.424,-.272),Vector3(.02,.019,.007),accent)
	# Decorative side stitching continues round the back for third-person play.
	for s in [-1,1]:
		for j in 3:
			var y=.045+.139*j
			_orb(Vector3(s*(.289-.009*j),y,.028),Vector3(.012,.043,.035),trim,0,8,5)
			_orb(Vector3(s*(.293-.009*j),y,.028),Vector3(.013,.015,.014),scarf,0,8,5)
	# Quilted sling bag with stitched flap, clasp and plum-blossom charm.
	var strap="663749" if _id!=1 else "654231"
	var flap="9f6347" if _id!=2 else "b84b4b"
	var leather="603948"
	_line([Vector3(.211,.477,-.092),Vector3(.231,.483,.046),Vector3(.178,.414,.152),Vector3(.081,.312,.212),Vector3(-.03,.202,.235),Vector3(-.148,.11,.21),Vector3(-.226,.091,.164)],.028,strap,9)
	_line([Vector3(.229,.483,.046),Vector3(.178,.414,.175),Vector3(.085,.312,.234),Vector3(-.04,.202,.257),Vector3(-.145,.12,.233)],.0048,"d69a66")
	_lathe(Vector3(-.092,.085,.203),[[-.113,.012,.012],[-.107,.132,.062],[-.079,.158,.074],[.085,.158,.074],[.109,.142,.067],[.112,.026,.024]],leather,.46,16)
	_lathe(Vector3(-.092,.136,.212),[[-.061,.09,.07],[-.052,.148,.077],[-.031,.16,.078],[.061,.159,.078],[.072,.134,.07],[.077,.02,.018]],flap,.51,16)
	_line([Vector3(-.222,.105,.28),Vector3(-.175,.093,.292),Vector3(-.092,.087,.292),Vector3(-.009,.093,.292),Vector3(.038,.105,.28)],.0047,GOLD)
	_orb(Vector3(-.092,.089,.292),Vector3(.023,.03,.009),GOLD)
	_flower(Vector3(-.18,.146,.292),.034,scarf,true)
	_flower(Vector3(.132,.296,.189),.045,trim,true)
	_flower(Vector3(.18,.24,.179),.031,scarf,true)
	var knot=_part(top,Vector3(-.122,.41,-.228),false)
	_orb(Vector3(.025,-.064,-.021),Vector3(.033,.084,.023),scarf,.4)
	_orb(Vector3(-.04,-.035,-.012),Vector3(.032,.079,.025),scarf,-.75)
	return {pivot=top,knot=knot}

func _sole_contact(parent:Node3D)->MeshInstance3D:
	if not _sole_texture:
		_sole_texture=QuadMesh.new()
		_sole_texture.size=Vector2(.44,.584)
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		var gradient=GradientTexture2D.new()
		gradient.width=32
		gradient.height=32
		gradient.fill=GradientTexture2D.FILL_RADIAL
		gradient.fill_from=Vector2(.5,.5)
		gradient.fill_to=Vector2(1,.5)
		gradient.gradient=Gradient.new()
		gradient.gradient.offsets=PackedFloat32Array([0,.38,.83,1])
		gradient.gradient.colors=PackedColorArray([Color("18213693"),Color("1821365e"),Color("18213607"),Color("18213600")])
		mat.albedo_texture=gradient
		_sole_texture.material=mat
	var node=MeshInstance3D.new()
	parent.add_child(node)
	node.mesh=_sole_texture
	node.rotation.x=-PI*.5
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _leg(parent,s):
	# Limb meshes point down the positive local Y axis.
	var upper=_part(parent)
	_lathe(O,[[-.069,.021,.021],[0.,.122,.127],[.104,.119,.127],[.257,.094,.11],[.314,.108,.117],[.356,.085,.086],[.388,.034,.036]],"39364e",.91,12)
	var lower=_part(parent)
	_lathe(O,[[-.066,.04,.045],[0.,.095,.106],[.06,.121,.116],[.17,.104,.117],[.203,.109,.121],[.218,.091,.104],[.225,.059,.06]],"333348",.91,12)
	_loop(Vector3(0,.2,0),.103,.119,.007,"565168",0,true,14)
	_lathe(O,[[.181,.067,.074],[.221,.073,.081],[.306,.067,.069],[.35,.041,.048]],PALE,1.,12)
	_loop(Vector3(0,.251,0),.069,.074,.007,trim,0,true,14)
	var foot=_part(parent)
	_lathe(Vector3(0,0,-.046),[[-.071,.02,.04],[-.064,.109,.174],[-.03,.113,.18],[-.016,.114,.18],[-.011,.067,.141]],"302535",.72,16)
	_lathe(Vector3(0,0,-.046),[[-.032,.111,.18],[-.009,.113,.177],[.039,.101,.163],[.084,.09,.102,.053],[.097,.056,.06,.042]],trim,.67,16)
	_loop(Vector3(0,-.021,-.046),.117,.187,.009,"eddcbc",0,true,18)
	_orb(Vector3(0,.039,-.137),Vector3(.078,.016,.036),coat)
	_orb(Vector3(.062*s,.047,-.139),Vector3(.025,.014,.021),GOLD,0,9,5)
	_flush()
	var sole=PackedVector3Array()
	var points=foot.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p in points:
		if p.y<-.018:sole.append(p)
	return {upper=upper,lower=lower,foot=foot,sole=sole,contact=_sole_contact(parent)}

# Silk appliqué is swept over the tapered sleeve, so seams turn with the arm.
func _silk(x:float,y:float,back=false):
	var radius=.096 if y<.1 else .091
	if y<.05:radius=.094
	if y>.196:radius=.086
	var t=x/radius
	return Vector3((radius+.003)*sin(t),y,(1. if back else -1.)*(radius+.0035)*cos(t))

func _embroider(s):
	var petal=["e88165","a994c1","72ba9e","ebb85a"][_id]
	var leaf=["e5ae6c","d49b73","e5c994","f1dba6"][_id]
	for rev in [true,false]:
		var stem=[]
		for j in 13:
			var t=j/12.
			stem.append(_silk((-.128+.224*t)*s,.134+.034*cos(PI*t*1.78),rev))
		_line(stem,.0025,leaf,5)
		for k in range(2,11,3):
			var x=(-.128+.224*k/12.)*s
			var y=.134+.034*cos(PI*k/12.*1.78)
			var side=1. if k%2 else -1.
			_line([_silk(x,y,rev),_silk(x-.012*s,y+.013*side,rev),_silk(x-.028*s,y+.019*side,rev)],[.002,.006,.001],leaf,6)
		var x0=-.022*s
		var y0=.11
		for j in 5:
			var angle=j*TAU/5.+s*.24
			var dx=sin(angle)
			var dy=cos(angle)
			_line([_silk(x0+dx*.007,y0+dy*.007,rev),_silk(x0+dx*.019,y0+dy*.019,rev),_silk(x0+dx*.026,y0+dy*.026,rev),_silk(x0+dx*.034,y0+dy*.034,rev)],[.004,.012,.011,.003],petal,7)
		_orb(_silk(x0,y0,rev),Vector3(.008,.008,.01),GOLD,0.,7,4)
		for j in 9:
			var x=(j-4)*.032
			_line([_silk(x-.006,.062,rev),_silk(x,.054,rev),_silk(x+.006,.062,rev)],.0019,petal,5)

func _arm(parent,s):
	var upper=_part(parent)
	_lathe(O,[[-.11,.015,.014],[-.096,.075,.074],[-.033,.109,.111],[.005,.113,.118],[.085,.105,.108],[.16,.095,.101],[.234,.098,.108],[.258,.084,.093],[.281,.098,.105],[.322,.094,.094],[.369,.052,.066],[.381,.015,.015]],coat,.91,14)
	_loop(Vector3(0,.257,0),.085,.092,.007,trim,0,true,16)
	var lower=_part(parent)
	_lathe(O,[[-.076,.014,.018],[-.061,.078,.067],[0,.092,.09],[.071,.097,.094],[.113,.088,.086],[.146,.092,.094],[.189,.09,.094],[.201,.073,.079],[.218,.081,.083],[.228,.067,.068]],coat,.91,14)
	_lathe(O,[[.206,.068,.074],[.216,.081,.082],[.245,.078,.08],[.252,.054,.063]],trim,.96,14)
	_loop(Vector3(0,.219,0),.083,.085,.0053,scarf,0,true,18)
	_loop(Vector3(0,.241,0),.081,.083,.0043,scarf,0,true,18)
	_embroider(s)
	_lathe(O,[[.215,.054,.056],[.252,.057,.061],[.306,.052,.046],[.347,.055,.045],[.38,.028,.023]],Color(skin).darkened(.122),.9,12)
	if s<0:
		_loop(Vector3(0,.273,0),.058,.062,.014,"40978a",0,true,22)
		_loop(Vector3(0,.272,0),.061,.067,.008,"6dc2a5",0,true,22)
		_loop(Vector3(0,.299,0),.057,.056,.005,GOLD,0,true,22)
	else:
		for j in 15:
			var a=TAU*j/15.
			_orb(Vector3(.062*sin(a),.274,.06*cos(a)),Vector3.ONE*.0147,["673532","b56639","793935","e6ad52","8a402e"][j%5],0,8,5)
	var hand=_part(parent,O,false)
	# Knuckles and palm are one continuous tapered arch over the handle.
	var hand_tint=Color(skin).darkened(.122)
	_lathe(O,[[.01,.019,.013,.055],[.018,.044,.032,.052],[.026,.064,.044,.04],[.043,.073,.063,.026],[.059,.07,.051,.027],[.069,.063,.04,.027],[.075,.043,.032,.023],[.077,.022,.02,.022],[.079,.00002,.00002,.019]],hand_tint,.89,20)
	_orb(Vector3(.005*s,.039,.075),Vector3(.057,.041,.047),hand_tint,0,14,8)
	var fingers=[]
	for k in 4:
		var long=[1.,1.05,.99,.875][k]
		var x=(k-1.5)*.034*s
		var r=[.0198,.0199,.0188,.0175][k]
		var p=Vector3(x,.065,-.021+([-.003,-.006,0.,.01][k]))
		var digit=_part(hand,p,false)
		fingers.append(digit)
		var arch=Vector3(-.003*s,-.014,-.018)
		var tip=Vector3(-.007*s,-.107*long,.012*long)
		_line([Vector3(.002*s,-.001,.022),O,arch,Vector3(-.004*s,-.034,-.029),Vector3(-.006*s,-.055*long,-.033*long),Vector3(-.008*s,-.073*long,-.03*long),Vector3(-.009*s,-.091*long,-.022*long),Vector3(-.009*s,-.104*long,-.005*long),tip,tip+Vector3(.001,-.001,.009)],[r*.77,r*1.069,r*1.07,r,r*.98,r*.91,r*.96,r*.84,r*.65,r*.1],hand_tint,11)
		_orb(Vector3(-.004*s,-.078*long,-.046*long),Vector3(.009,.01,.003),"f1ac93",0,9,5)
		if k==2 and s==-1:
			_loop(Vector3(0.,-.024,-.028),.019,.021,.0034,GOLD,0,true,14)
			_orb(Vector3(0,-.021,-.048),Vector3(.007,.007,.004),accent,0,8,5)
	var thumb=_part(hand,Vector3(-.04*s,.048,.054),false)
	_line([Vector3(.012*s,.002,.017),O,Vector3(-.013*s,-.012,.003),Vector3(-.025*s,-.023,.002),Vector3(-.032*s,-.04,-.003),Vector3(-.036*s,-.052,-.011),Vector3(-.044*s,-.069,-.024),Vector3(-.046*s,-.079,-.035),Vector3(-.047*s,-.082,-.039)],[.024,.029,.029,.027,.023,.022,.02,.014,.002],hand_tint,12)
	_orb(Vector3(-.046*s,-.064,-.042),Vector3(.013,.014,.007),"efb197")
	return {upper=upper,lower=lower,hand=hand,fingers=fingers,thumb=thumb}

# The detailed face, embroidered coat and cuffs do not need to be
# rasterized in every shadow cascade. Elbows and feet keep their geometry.
func _shadow(n:MeshInstance3D,p:Vector3,extent:Vector3):
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _sphere:
		_sphere=SphereMesh.new()
		_sphere.radial_segments=10
		_sphere.rings=5
	var proxy=MeshInstance3D.new()
	n.add_child(proxy)
	proxy.mesh=_sphere
	proxy.position=p
	proxy.scale=extent
	proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func _range(rig:Dictionary,first:bool):
	var body=rig.origin
	if not body.is_inside_tree():return
	var eye=body.get_viewport().get_camera_3d()
	if not eye:return
	var dist=body.global_position.distance_squared_to(eye.global_position)
	var far=dist>(56.25 if rig.far else 72.25)
	if far!=rig.far:
		rig.far=far
		for pair in rig.levels:pair[0].mesh=pair[2 if far else 1]
	var cast=not first and dist<196.
	if cast!=rig.cast:
		rig.cast=cast
		for proxy in rig.proxies:proxy.visible=cast
		var state=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for arm in rig.arms:arm.upper.cast_shadow=state
		for leg in rig.legs:
			leg.upper.cast_shadow=state
			leg.lower.cast_shadow=state
			leg.foot.cast_shadow=state

func build(a:Dictionary)->Dictionary:
	if not _m:
		_m=StandardMaterial3D.new()
		_m.vertex_color_use_as_albedo=true
		_m.vertex_color_is_srgb=true
		_m.roughness=.81
		_m.metallic_specular=.23
		_m.diffuse_mode=BaseMaterial3D.DIFFUSE_BURLEY
	_levels=[]
	_id=a.id%4
	coat=THEMES[_id][0]
	trim=THEMES[_id][1]
	scarf=THEMES[_id][2]
	hair=THEMES[_id][3]
	root=THEMES[_id][4]
	skin=THEMES[_id][5]
	frame=THEMES[_id][6]
	accent=THEMES[_id][7]
	var body=a.body
	var silhouette=_node(body)
	var jacket=_body(silhouette)
	var face=_head(jacket.pivot)
	var arms=[]
	var legs=[]
	for s in [-1,1]:
		legs.append(_leg(silhouette,s))
		arms.append(_arm(body,s))
	_flush()
	_shadow(jacket.pivot,Vector3(0,.209,0),Vector3(.573,.624,.449))
	_shadow(face.pivot,Vector3(0,.045,0),Vector3(.702,.609,.587))
	var proxies=[jacket.pivot.get_child(-1),face.pivot.get_child(-1)]
	for arm in arms:
		_shadow(arm.lower,Vector3(0,.14,0),Vector3(.173,.376,.176))
		proxies.append(arm.lower.get_child(-1))
	var rig={train=a.get("c",[]),previous=body.global_position,gaze=Vector2.ZERO,glance=Vector2.ZERO,gait=F,wide=0.,eager=0.,last_reach=0.,old_palm=[O,O],origin=body,levels=_levels,proxies=proxies,far=false,cast=true,id=_id,figure=silhouette,jacket=jacket,head=face,arms=arms,legs=legs,t=0.,phase=0.,stride=0.,lean=0.,recoil=0.,impact_age=5.,impact_gain=0.,impact_side=1.,daze=0.,last_stun=0.}
	update(rig,0.,0.,0.,0.,false,0.,O)
	return rig

func _bone(node:Node3D,p:Vector3,q:Vector3,length:float):
	var diff=q-p
	var y=diff.normalized()
	var z=X.cross(y).normalized()
	if z.length_squared()<.01:z=UP
	var x=y.cross(z).normalized()
	node.transform=Transform3D(Basis(x,diff/length,z),p)

func _joint(p:Vector3,q:Vector3,hint:Vector3,len1:float,len2:float)->Vector3:
	var dir=(q-p).normalized()
	var side=(hint-dir*hint.dot(dir)).normalized()
	var gap=maxf(.001,p.distance_to(q))
	var along=clampf((gap*gap+len1*len1-len2*len2)/(2.*gap),gap*.38,gap*.61)
	return p+dir*along+side*sqrt(maxf(0.00025,len1*len1-along*along))

# Return the item's world transform while in two hands. Its actual size is
# unchanged. The lower near edge is cantilevered just beyond the push bar.
func carrying_pose(body:Node3D,title:String,charge:float,look_lift:float=0.)->Transform3D:
	var c=clampf(charge,0.,1.)
	var tv=title=="电视机"
	var center=Vector3(.804,1.738,-1.027) if tv else Vector3(.667,1.823,-1.062)
	var angles=Vector3(-.026,.625,-.17) if tv else Vector3(-.05,.241,-.184)
	if title not in ["电视机","洗衣机"]:
		center=Vector3(.555,1.554,-.946)
		angles=Vector3(-.064,.16,-.193)
	center+=Vector3(-.018,.078,.029)*c+UP*look_lift*.06
	angles.z-=.061*c
	return body.global_transform*Transform3D(Basis.from_euler(angles),center)

func _face(rig,dt,attention,reach,power,front,sway,hit,shock,jolt,time,breathing):
	var head=rig.head
	var lean=rig.lean
	var id=rig.id
	var gaze=Vector2.ZERO
	if attention.is_finite():
		var toward=rig.origin.to_local(attention)-UP*1.56
		if toward.length_squared()>.01:
			gaze.x=clampf(atan2(-toward.x,-toward.z),-.75,.75)
			gaze.y=clampf(asin(toward.normalized().y),-.437,.317)
	else:
		# Eyes lead a head turn. A quick price check between glances is independent per actor.
		var beat=fmod(time+float(id)*.643,5.8)
		var peek=smoothstep(.3,.45,beat)-smoothstep(1.08,1.25,beat)
		gaze=Vector2(.404*peek*(1.-(id%2)*2.)+.093*sin(time*1.92),-.156*peek+.041*cos(time*2.33))
	gaze.x=clampf(gaze.x+.44*lean,-.86,.86)
	rig.glance=rig.glance.lerp(gaze,1.-exp(-dt*27.))
	rig.gaze=rig.gaze.lerp(gaze,1.-exp(-dt*[9.,11.,6.5,13.][id]))
	var antic=[1.,.74,.65,1.34][id]
	head.pivot.rotation=Vector3(.05+.145*power+.023*breathing-.088*hit+.107*jolt+rig.gaze.y*.73,
		.12*front+rig.gaze.x*.743+.084*lean-.024*reach,.031*sway+.066*lean+(.267*shock+.125*jolt)*rig.impact_side+.048*antic*cos(time*2.))
	head.pivot.position.z=-.086+.026*reach
	var lead=rig.glance+.46*(rig.glance-rig.gaze)
	head.pupils.position=Vector3(-.032*clampf(lead.x,-.91,.91),.027*clampf(lead.y,-.53,.36),0.)
	var catch_eye=rig.impact_age<.048 or (rig.impact_age>.175 and shock>.095 and shock<.215)
	var lid=absf(wrapf(time+1.247,-1.985,1.985))
	var blink=lid<.036 or catch_eye
	head.eyes.scale.y=lerpf(.4,1.,smoothstep(.029,.096,lid))
	var dizzy=shock>.177 and not catch_eye
	head.eyes.visible=not blink and not dizzy
	head.blink.visible=blink and not dizzy
	head.normal.visible=not dizzy
	head.normal.position.y=.006*breathing+.014*rig.eager
	head.shock.visible=dizzy
	head.stars.visible=dizzy and rig.impact_age>.05
	if head.stars.visible:
		head.stars.rotation.y=time*6.2
		head.stars.scale=Vector3.ONE*(.84+.25*shock)
		head.stars.position.y=.477+cos(time*11.)*.027+.031*hit
	head.mouth.visible=not dizzy and rig.eager<.42
	head.yelp.visible=not head.mouth.visible
	var opening=.71+.28*sin(rig.impact_age*[23.,34.,19.,25.][id]+.54*id)
	head.yelp.scale=Vector3([.87,.72,1.05,.61][id]+.18*jolt,opening,1.) if dizzy else Vector3(.47+.12*rig.eager,.368+.57*rig.eager,1.)
	head.mouth.scale.y=1.+.06*breathing+.104*power*absf(sway)
	head.mouth.position.y=.151*(head.mouth.scale.y-1.)

func _step(leg,hip,side,rig,period,plant,power,hit,shock):
	var p=fposmod(rig.phase/TAU+(.5 if side>0 else 0.),1.)
	var swing=clampf((p-plant)/(1.-plant),0.,1.)
	var wave=sin(PI*swing)
	var lift=wave*rig.stride
	var span=period*plant
	# Constant-speed stance subtracts ground motion. The foot then accelerates
	# through the non-contact phase and rolls the toe into the next landing.
	var phase=.5-(p/plant if p<=plant else 1.-smoothstep(0.,1.,swing))
	var travel=rig.gait*phase*span*rig.stride
	travel.x=clampf(travel.x*side,-.034,.302)*side
	var ankle=Vector3(side*(.142+.025*lift+.112*hit),0.,-.018+.104*shock)+travel
	var peak=[.188,.141,.121,.208][rig.id]
	var height=lift*(.073+peak*power)+hit*.082*(1.+.484*side*rig.impact_side)
	leg.foot.rotation=Vector3((-cos(PI*swing)*.63-.091)*lift*power+.355*hit,-side*(.128+.113*lift)+rig.lean*.31,.106*side*lift-.145*hit*rig.impact_side)
	var up=leg.foot.basis.transposed().y
	var bottom=0.
	for v in leg.sole:bottom=minf(bottom,up.dot(v))
	ankle.y=.018-bottom+height
	var knee=_joint(hip,ankle,F+X*.126*side,.32,.311)
	_bone(leg.upper,hip,knee,.32)
	_bone(leg.lower,knee,ankle,.31)
	leg.contact.position=Vector3(ankle.x,.022,ankle.z-.043)
	leg.contact.scale=Vector3.ONE*clampf(1.-height*2.24,.43,1.)
	leg.foot.position=ankle

func _support(item:Dictionary,s:int,r:float)->Vector3:
	var anchor=Vector3.ZERO
	match item.title:
		"洗衣机":anchor=Vector3(-.278 if s<0 else .204,-.624,.312)
		"电视机":anchor=Vector3(-.658 if s<0 else -.181,-.464,.066)
		_:
			var bb=item.model.mesh.get_aabb()
			anchor=bb.get_center()+Vector3(bb.size.x*.315*s,-bb.size.y*.5-.004,bb.size.z*.256)
	return item.n.global_transform*anchor

func _gesture(arm,s,rig,shoulder,dt,reach,target,radius,gust,step,front,breathing,time,item):
	var palm=arm.hand
	var leaning=rig.lean
	var wide=rig.wide
	var grip=Vector3(.35*s,1.08,-.61)
	if not rig.train.is_empty():
		var rail=rig.train[0].rig.bed
		grip=rig.origin.to_local(rail.to_global(Vector3(.35*s,1.08,.82)))
	grip.x+=s*.0018*breathing+.002*leaning
	var hold=clampf(reach,0.,1.)*(1. if s>0 else wide)
	var release=gust*(1. if s>0 else wide)
	var task=maxf(hold,release)
	var finger=-.04
	var roll=.0
	var pitch=.064
	var yaw=.046*s
	var curve=.0
	if task>0.:
		var r=clampf(radius,.06,.34)
		var swing=sin(task*PI)
		var goal=rig.origin.to_local(target)+Vector3(r*.61,-r*.69,r*.26)
		if item and (item.size==2 or item.title=="西瓜"):
			goal=rig.origin.to_local(_support(item,s,r))
			if item.title=="西瓜":
				goal=rig.origin.to_local(target)+Vector3(s*.159,-.153,.062)
			else:
				goal+=Vector3(.004*s,-.008,.008)
		var throw_to=shoulder+Vector3(.10*s,.384,-.661)
		var dest=goal.lerp(throw_to,release)
		var reach_dir=(dest-shoulder).limit_length(1.036)
		grip=grip.lerp(shoulder+reach_dir,task)+Vector3(.11*s*swing,.127*swing,0)
		finger=task*(.903+.29*wide+.15*release)
		roll=-s*task*(2.46+.436*wide-.712*release)
		pitch=task*(.16+.084*release)
		yaw=s*task*(.18+.084*wide)
		curve=task*(1.-release)
	if task>.01 and dt>0. and rig.old_palm[(s+1)>>1]!=O:
		grip=rig.old_palm[(s+1)>>1].move_toward(grip,dt*6.5)
	rig.old_palm[(s+1)>>1]=grip
	palm.position=grip
	var target_rot=Quaternion.from_euler(Vector3(pitch+.032*breathing+.046*s*leaning+.024*front,yaw,roll+.036*leaning))
	var angle=palm.quaternion.angle_to(target_rot)
	palm.quaternion=palm.quaternion.slerp(target_rot,dt*24./angle) if dt>0. and angle>dt*24. else target_rot
	var loose=1.-clampf(rig.recoil+absf(leaning)*.58+rig.stride*.38,0.,1.)*(1.-task)
	for k in 4:
		var digit=arm.fingers[k]
		var relax=.028*sin(time*4.7+k*.51)+.016*sin(time*1.61+2.3*s)
		var tap=.17*maxf(0.,sin(time*2.2+1.91*s+.34*k))**14*float(k<2)
		digit.rotation.x=finger*(.911+.048*k)+loose*(relax+(1.-task)*tap)+.145*release+.029*curve
		digit.rotation.y=s*(1.56-k)*(.031+.144*task)
	arm.thumb.rotation.x=1.14*(1.-task)+.045*sin(time*3.6)+.07*leaning*s
	arm.thumb.rotation.y=-s*.427*task
	var wrist=palm.transform*Vector3(.007*s,.04,.079)
	var elbow=_joint(shoulder,wrist,Vector3(s*(.42+.079*step),-1.,.13),.326,.344)
	# Shift only the rendered sleeve. The palm still follows the handle or item.
	if not rig.figure.visible:
		var eye=rig.origin.get_viewport().get_camera_3d()
		if eye:
			var view=eye.global_transform.affine_inverse()*rig.origin.global_transform
			var near=view*shoulder
			var slope=tan(deg_to_rad(eye.fov*.5))
			var zone=near.y-near.z*slope+.16
			if zone>-.27:
				var point=view*wrist
				var side=tanh(point.x*4.2-.6*view.basis.z.x)
				var mix=smoothstep(-.27,.68,zone)
				var far_arm=maxf(0.,s*view.basis.z.x)*(1.-task)
				var depth=clampf(point.z*.64,-.8,-.55)-.129*far_arm
				var anchor=Vector3(point.x+(.32+.21*far_arm)*side,depth*slope-.17,depth)
				var bend=point.lerp(anchor,.546)+Vector3((.08+.114*far_arm**4)*side,-.056,-.044-.067*far_arm)
				near=near.lerp(anchor,mix)
				near.y=minf(near.y,near.z*slope-.154)
				var inv=view.affine_inverse()
				shoulder=inv*near
				elbow=elbow.lerp(inv*bend,mix)
	_bone(arm.upper,shoulder,elbow,.322)
	_bone(arm.lower,elbow,wrist,.343)

# Positive speed moves in -Z. Reach blends from the handle to the held item.
func update(rig:Dictionary,dt:float,speed:float,turn:float,stun:float,first:bool,reach:float,target:Vector3,radius:float=.16,throw_amount:float=0.,held_item:Variant=null,attention:Vector3=Vector3.INF):
	_range(rig,first)
	var displacement=rig.origin.global_position-rig.previous
	rig.previous=rig.origin.global_position
	var relative=rig.origin.global_basis.inverse()*displacement
	var local_velocity=relative/maxf(.001,dt) if relative.length()<.61 and dt>0 else F*speed
	local_velocity.y=0.
	if local_velocity.length()<.01 and absf(speed)>.01:local_velocity=F*speed
	var pace=minf(9.9,local_velocity.length())
	var power=clampf(pace/6.,0.,1.)
	var shock=clampf(stun*8.,0.,1.)
	var gust=clampf(throw_amount,0.,1.)
	var blend=1.-exp(-dt*14.)
	rig.t+=dt
	rig.stride=lerpf(rig.stride,minf(1.,pace*1.625),blend)
	if pace>.03:rig.gait=rig.gait.lerp(local_velocity.normalized(),blend)
	rig.lean=lerpf(rig.lean,clampf(turn*.238-local_velocity.x*.096,-1.,1.),blend)
	if stun>rig.last_stun+.035:
		rig.impact_age=0.
		rig.impact_gain=clampf(.42+stun,.57,1.)
		rig.impact_side=[1.,-.85,.67,-1.08][rig.id]
		if absf(local_velocity.x)>.72:rig.impact_side=signf(local_velocity.x)*absf(rig.impact_side)
	rig.impact_age+=dt
	var elapsed=rig.impact_age
	var wind=smoothstep(.0,.085,elapsed)
	var fade=1.-smoothstep(.09,.481,elapsed)
	rig.recoil=rig.impact_gain*wind*fade
	rig.daze=lerpf(rig.daze,maxf(shock,rig.recoil*.38),1.-exp(-dt*(23. if stun>0. else 26.)))
	shock=rig.daze
	rig.last_stun=stun
	# Auto-loading sends the parcel to its particular cart. Follow only a
	# parcel on the front of the train, never reach through the driver.
	if not held_item and gust<.01 and not rig.train.is_empty():
		var basket=rig.train[0]
		for item in basket.items:
			var parcel=basket.rig.cargo.get(item.n)
			if parcel and parcel.flight>0.:
				var progress=clampf(1.-parcel.flight/parcel.span,0.,1.)
				var pickup=smoothstep(.04,.49,progress)*(1.-smoothstep(.72,1.,progress))
				if pickup>.015:
					target=item.n.global_position
					attention=target
					held_item=item
					reach=maxf(pickup,reach)
					break
	var two=held_item!=null and (held_item.size==2 or held_item.title=="西瓜")
	if two:
		rig.wide=move_toward(rig.wide,1.,dt*8.)
	elif gust<.01:rig.wide=move_toward(rig.wide,0.,dt*5.4)
	if reach>.64 and rig.last_reach<=.64:rig.eager=1.
	rig.last_reach=reach
	rig.eager=maxf(0.,rig.eager-dt*2.7)
	var hit=rig.recoil
	var time=rig.t+rig.id*.887
	var run=rig.stride
	var lean=rig.lean
	var period=(.645+1.099*power)*[1.,1.051,.96,.906][rig.id]
	var plant=.589-.239*power
	rig.phase=fposmod(rig.phase+TAU*pace/period*dt,TAU)
	var phase=rig.phase
	var front=cos(phase)*run
	var sway=sin(phase)*run
	var step=absf(sway)
	var jolt=sin(elapsed*TAU*[2.5,2.99,2.16,3.12][rig.id]-.37)*hit
	var breathing=sin(time*3.4)*(1.-run)
	var waist=rig.jacket.pivot
	var impact=[1.,.91,.87,1.16][rig.id]*hit
	waist.position=Vector3(.019*sway+.076*lean,.682+.035*step+.007*breathing-.023*power+.086*impact,.026+.038*shock-.026*reach)
	waist.rotation=Vector3(-.068-.154*power+.165*shock+.187*jolt-.136*gust+(.071+.116*power)*reach,-.109*front-.163*lean+.167*gust,-.062*sway+.191*lean-.158*impact*rig.impact_side)
	rig.jacket.knot.rotation.z=.077*sin(time*4.)+.35*sway+lean*.245+.35*jolt
	_face(rig,dt,target if held_item else attention,reach,power,front,sway,hit,shock,jolt,time,breathing)
	rig.figure.visible=not first
	for j in 2:
		var s=2*j-1
		if not first:
			var hip=waist.transform*Vector3(.121*s,-.016,0)
			_step(rig.legs[j],hip,s,rig,period,plant,power,hit,shock)
		var shoulder=waist.transform*Vector3(.229*s,.409,-.039-.071*reach)
		_gesture(rig.arms[j],s,rig,shoulder,dt,reach,target,radius,gust,step,front,breathing,time,held_item)

