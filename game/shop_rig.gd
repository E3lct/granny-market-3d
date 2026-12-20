extends RefCounted
## 惠民鲜市的固定装潢。模型按材质批量实例化，所有印刷品共享一张图集。
const ATLAS = preload("res://shop_graphics.png")
const INK = "164944"
const RED = "d75438"
const PAPER = "fff5dc"
const LIGHT = "ffffe8"
const BRASS = "e2ac5f"
const SMOKE = "415654"
const CHAR = "233638"
const SILVER = "c3c7ba"
const STEEL = "8d9d97"
const WOOD = "c48a58"
const HONEY = "dca45e"
const TILE = "e6dfcb"
const COLORS = ["33745a","9e562d","45748a","a7443f"]
const RIMS = ["7c995b","d79d5d","70a5b0","d37656"]
const FRUIT = ["e38b32","d25938","88a349","f5b34a"]
const LOAF = ["c98238","e3ab5e","ba672f","eba44e"]
const SOAP = ["e9e6cc","76afab","c1ce80","e89786"]
const BOX = ["c99a62","d9aa7d","ddd5bf","d99776"]

var frame := Transform3D.IDENTITY
var bins := {}
var models := {}
var rng := RandomNumberGenerator.new()
var verts := PackedVector3Array()
var uvs := PackedVector2Array()
var ids := PackedInt32Array()
var normals := PackedVector3Array()
var pm: StandardMaterial3D

# Directly above a shopper, aisle signs retract before they can cover the lens.
class OverheadSign extends Node3D:
	var mid: Vector3
	var span: float
	func _process(_dt):
		var camera=get_viewport().get_camera_3d()
		if camera==null:return
		var eye=camera.global_position
		var d=eye-mid
		var nearness=1.-smoothstep(2.8,5.6,maxf(absf(d.z),absf(d.x)-span))
		var lift=smoothstep(3.05,4.28,eye.y)*nearness
		visible=lift<.985
		position.y=1.68*lift

func build(root: Node3D, cam: Camera3D, racks: Array, _font: Font):
	rng.seed = 122416
	_lighting(root,cam)
	var market := Node3D.new()
	market.name = "ShopFitout"
	root.add_child(market)
	models[0] = BoxMesh.new()
	var pipe := CylinderMesh.new()
	pipe.top_radius = .5
	pipe.bottom_radius = .5
	pipe.height = 1.
	pipe.radial_segments = 10
	pipe.rings = 1
	models[1] = pipe
	var fruit := SphereMesh.new()
	fruit.radial_segments = 10
	fruit.rings = 5
	models[2] = fruit
	pm = StandardMaterial3D.new()
	pm.roughness = .84
	pm.metallic_specular = .08
	pm.albedo_texture = ATLAS
	if DisplayServer.get_name() != "headless" and not ATLAS.has_mipmaps():
		var image := ATLAS.get_image()
		if image != null and not image.has_mipmaps():
			image.generate_mipmaps()
			pm.albedo_texture = ImageTexture.create_from_image(image)
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_floor(market)
	_walls()
	_tills()
	_flush(market)
	for i in racks.size():
		_shelf(racks[i],i)
		if i%4 == 3: _flush(market)
	_install_liners(market)
	var roof := Node3D.new()
	roof.name = "ShopCanopy"
	root.add_child(roof)
	_canopy(roof)
	_flush(roof)

func _lighting(root,cam):
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("dfd6bf")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eff6ff")
	env.ambient_light_energy = .54
	env.fog_enabled = true
	env.fog_light_color = Color("d0d5cb")
	env.fog_light_energy = .69
	env.fog_density = .009
	env.fog_sky_affect = 0
	cam.environment = env
	var sun := DirectionalLight3D.new()
	sun.name="ShopKey"
	sun.rotation=Vector3(-1.096,.59,0)
	sun.light_energy=.222
	sun.light_color = Color("ffedda")
	sun.light_specular=.24
	sun.shadow_enabled=true
	sun.shadow_blur=2.
	sun.shadow_opacity=.77
	sun.shadow_normal_bias=.9
	sun.shadow_bias=.041
	sun.directional_shadow_max_distance=32
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	root.add_child(sun)
	var bounce := DirectionalLight3D.new()
	bounce.name="ShopFill"
	bounce.rotation=Vector3(-.45,-2.68,0)
	bounce.light_color=Color("ffe3bd")
	bounce.light_specular=.1
	bounce.light_energy=.079
	root.add_child(bounce)

func _frame(p:=Vector3.ZERO,a:=0.):
	frame=Transform3D(Basis(Vector3.UP,a),p)

# style 0 哑光烤漆，1 金属，2 灯箱，3 顶棚，4 小件
func _obj(x,y,z,w,h,l,col,shape:=0,style:=0,rot:=Vector3.ZERO):
	var key=shape*10+style
	if not bins.has(key):bins[key]=[]
	bins[key].append([frame*Transform3D(Basis.from_euler(rot).scaled_local(Vector3(w,h,l)),Vector3(x,y,z)),Color(col)])

func _card(x,y,z,w,h,px,py,pw,ph,ay:=0.,ax:=0.,az:=0.):
	var m = frame*Transform3D(Basis.from_euler(Vector3(ax,ay,az)),Vector3(x,y,z))
	var normal=m.basis.z
	var a=verts.size()
	for corner in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
		verts.append(m*Vector3((corner.x-.5)*w,(.5-corner.y)*h,0))
		uvs.append(Vector2(px+3+corner.x*(pw-6),py+3+corner.y*(ph-6))/4096.)
		normals.append(normal)
	ids.append_array(PackedInt32Array([a,a+1,a+2,a,a+2,a+3]))

func _flush(parent):
	for k in bins:
		var kind=int(k/10.)
		var style=k%10
		var mat = StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=.78
		mat.metallic_specular=.20
		if style==1:
			mat.metallic=.18
			mat.roughness=.36
			mat.metallic_specular=.32
		if style==2:mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		var mesh := MultiMesh.new()
		mesh.transform_format=MultiMesh.TRANSFORM_3D
		mesh.use_colors=true
		mesh.mesh=models[kind]
		mesh.instance_count=bins[k].size()
		for i in bins[k].size():
			mesh.set_instance_transform(i,bins[k][i][0])
			mesh.set_instance_color(i,bins[k][i][1])
		var inst := MultiMeshInstance3D.new()
		inst.multimesh=mesh
		inst.material_override=mat
		if style>=2:inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(inst)
	bins.clear()
	if verts.size():
		var surf=[]
		surf.resize(Mesh.ARRAY_MAX)
		surf[Mesh.ARRAY_VERTEX]=verts
		surf[Mesh.ARRAY_NORMAL]=normals
		surf[Mesh.ARRAY_TEX_UV]=uvs
		surf[Mesh.ARRAY_INDEX]=ids
		var panel_mesh=ArrayMesh.new()
		panel_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,surf)
		var node = MeshInstance3D.new()
		node.mesh=panel_mesh
		node.material_override=pm
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(node)
		verts.clear()
		normals.clear()
		uvs.clear()
		ids.clear()

func _floor(parent):
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(44.,44.)
	var n := MeshInstance3D.new()
	n.mesh=mesh
	n.position.y=.017
	var m := ShaderMaterial.new()
	m.shader=Shader.new()
	m.shader.code="""
shader_type spatial;
render_mode diffuse_lambert;
varying vec2 ground;
varying vec3 world_pos;
float hash(vec2 p) {
	vec3 x=fract(vec3(p.xyx)*vec3(0.1031,0.11369,0.13787));
	x+=dot(x,x.yzx+19.19);
	return fract((x.x+x.y)*x.z);
}
void vertex(){
	world_pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	ground=world_pos.xz;
}
void fragment(){
	vec2 p=abs(ground);
	vec2 q=ground/1.1;
	vec2 joint=abs(fract(q)-.5);
	float seam=max(joint.x,joint.y);
	float fw=min(fwidth(seam),.05);
	vec3 base=mix(vec3(.674,.687,.643),vec3(.599,.625,.615),hash(floor(q)));
	float lane=1.-smoothstep(1.09,1.12,min(p.x,p.y));
	base=mix(base,vec3(.552,.639,.594),lane*.66);
	float mark=step(1.08,min(p.x,p.y))*(1.-step(1.16,min(p.x,p.y)));
	base=mix(base,vec3(.24,.42,.35),mark);
	float ticket=step(16.3,ground.y)*step(ground.y,20.)*step(p.x,3.5);
	base=mix(base,vec3(.775,.601,.31),ticket);
	base*=1.-.31*smoothstep(.492-fw,.50+fw,seam);
	base*=1.+.06*smoothstep(.483-fw,.490+fw,seam);
	vec2 grid=ground*33.7;
	vec2 chip=fract(grid)-.5+vec2(hash(floor(grid)+88.),hash(floor(grid)+44.))*.26-.13;
	float n=hash(floor(grid));
	float radius=.035+.165*hash(floor(grid)+110.);
	float lod=1.-smoothstep(.02,.044,length(fwidth(ground)));
	float spots=1.-smoothstep(radius,radius+.18,length(chip));
	base+=((n-.5)*.155)*lod*spots;
	float vein=(hash(floor(ground*3.))+hash(floor(ground*9.)))*.007;
	base-=vein;
	base*=1.-.042*(.5+.5*cos(ground.x*1.256))*(.5+.5*cos(ground.y*1.571));
	base+=(hash(floor(ground*89.))-.5)*.028;
	vec2 nearest=min(abs(p-vec2(5.65,4.5)),abs(p-vec2(15.5,12.5)));
	float sd=length(max(nearest-vec2(3.69,.95),vec2(0.)));
	float ao=.44*exp(-sd*4.2)+.173*exp(-sd*.79)+.14*exp(-length(max(vec2(p.x-4.5,20.27-ground.y),vec2(0.)))*3.1);
	base*=1.-ao-.38*exp(-max(0.,21.63-max(p.x,p.y))*3.);
	vec3 dir=normalize(world_pos-CAMERA_POSITION_WORLD);
	vec2 bounce=ground+dir.xz*5.9/max(.02,-dir.y);
	vec2 bulb=abs(fract((bounce+vec2(0.,.0))/vec2(5.,4.)+.5)-.5);
	float strip=(1.-smoothstep(.34,.49,bulb.x))*(1.-smoothstep(0.,.13,bulb.y));
	base+=vec3(1.,.98,.92)*strip*.046;
	if (!OUTPUT_IS_SRGB) base=pow(base,vec3(2.2));
	ALBEDO=base;
	ROUGHNESS=.58;
	SPECULAR=.17;
}
"""
	n.material_override=m
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)
	_frame()
	for z in [-16,-8,0,8,14]:
		for s in [-1,1]:
			_obj(s*.192,.024,z,.48,.006,.088,INK,0,4,Vector3(0,s*.585,0))
	for side in [-1,1]:
		_obj(side*3.48,.022,18.15,.07,.006,3.72,RED,0,4)
		for i in 12:
			_obj(side*3.32,.024,16.49+i*.304,.19,.006,.148,PAPER,0,4,Vector3(0,side*.54,0))
	_card(0,.029,17.14,5.7,1.03,1600,3154,1800,320,PI,-PI/2)

var liners=[]
func _install_liners(parent):
	var skin=ShaderMaterial.new()
	skin.shader=Shader.new()
	skin.shader.code="""
shader_type spatial;
render_mode diffuse_lambert;
varying vec2 coords;
varying float kind;
void vertex(){
	coords=vec2((UV.x-.5)*6.44*INSTANCE_CUSTOM.g+3.22*(1.-INSTANCE_CUSTOM.g),UV.y);
	kind=INSTANCE_CUSTOM.r;
}
void fragment(){
	float horizontal=abs(coords.x);
	float depth=coords.y;
	float gap=abs(fract(coords.x/1.05)-.5);
	float width=length(vec2(gap*1.20,(depth-.54)*.84));
	float edge=(1.-smoothstep(0.,.44,depth))*.17+.28*smoothstep(2.91,3.21,horizontal);
	edge+=.10*smoothstep(.358,.501,gap);
	float seat=.17*(1.-smoothstep(.048,.384,width));
	vec3 base=vec3(.676,.684,.625);
	if (kind<.5)base=vec3(.641,.688,.554);
	if (kind>.5&&kind<1.5)base=vec3(.72,.519,.318);
	if (kind>1.5&&kind<2.5)base=vec3(.647,.703,.704);
	float detail=.048*smoothstep(.66,.93,sin(coords.x*134.));
	if (kind>.5&&kind<1.5)detail=.043*sin(depth*75.+.75*sin(horizontal*3.3));
	base*=1.-edge-seat-detail;
	if (!OUTPUT_IS_SRGB)base=pow(base,vec3(2.2));
	ALBEDO=base;
	SPECULAR=.10;
	ROUGHNESS=.76;
}
"""
	var quad=QuadMesh.new()
	quad.size=Vector2(6.44,.719)
	var m=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.use_custom_data=true
	m.mesh=quad
	m.instance_count=liners.size()
	for i in liners.size():
		m.set_instance_transform(i,liners[i][0])
		m.set_instance_custom_data(i,Color(float(liners[i][1]),liners[i][2],0.,1.))
	var node=MultiMeshInstance3D.new()
	node.material_override=skin
	node.multimesh=m
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	liners.clear()

func _shelf(p:Vector3,k:int):
	var i=k%4
	var c=COLORS[i]
	var rim=RIMS[i]
	var back=WOOD if i==1 else SMOKE
	var board="ce995d" if i==1 else "e6e3d6"
	_frame(p)
	_obj(0,.19,0,6.58,.38,1.83,SMOKE)
	_obj(0,.245,0,6.62,.14,1.95,back)
	_obj(0,1.73,0,6.54,2.98,.51,back)
	_obj(0,3.392,0,6.615,.67,2.01,c)
	_obj(0,3.728,0,6.65,.038,2.048,rim,0,1)
	_obj(0,3.052,0,6.65,.103,2.053,CHAR)
	for x in [-3.266,0,3.266]:
		_obj(x,1.725,0,.075,2.91,1.8,back if i==1 else STEEL,0,1)
		for s in [-1,1]:
			_obj(x,1.75,s*.967,.072,2.91,.075,back if i==1 else SILVER,0,1)
			for t in 12:_obj(x,.59+t*.188,s*1.006,.021,.058,.007,SMOKE,0,4)
	for side in [-1,1]:
		_frame(p,PI if side<0 else 0.)
		_card(0,3.39,1.01,5.59,.605,i*1024,300,1024,120)
		if i==1:
			for j in range(26):
				var x=(j-12.5)*.247
				var cloth="b8693e" if j%2 else "ffe2ab"
				_obj(x,3.,1.,.247,.112,.072,cloth,0,4)
				_obj(x,2.952,1.,.246,.163,.074,cloth,2,4)
		elif i==2:
			for j in range(3):
				_obj((j-1)*2.13,3.041,1.014,2.06,.031,.037,"c1ffff",0,2)
		elif i==3:
			for j in range(14):
				_obj((j-6.5)*.431,3.035,1.024,.193,.04,.026,SILVER,0,4)
		else:
			for j in range(12):
				_obj((j-5.5)*.541,3.016,1.025,.527,.084,.042,HONEY if j%2 else WOOD,0,4)
		for off in [-1,1]:
			_obj(off*3.,3.39,1.011,.29,.6,.013,rim,0,4)
			_obj(off*3.193,3.39,1.011,.042,.6,.018,PAPER,0,4)
		_obj(0,2.977,.92,6.38,.036,.10,LIGHT,0,2)
		for row in 3:
			var y=.45+row*.94
			var lip=1.02
			# Local X reverses on the back face. Keep the large bay on world -X.
			var half=i==3 and row==1
			var s=.5 if half else 1.
			var dx=side*1.625 if half else 0.
			_obj(dx,y-.056,.58,6.505*s,.111,.854,board)
			_obj(dx,y-.084,lip-.043,6.54*s,.161,.082,c,0,4)
			_obj(dx,y-.162,lip-.015,6.54*s,.026,.032,CHAR,0,4)
			_obj(dx,y-.01,lip-.016,6.54*s,.028,.034,rim if row else HONEY,0,4)
			if row>0:
				_obj(dx,y-.143,.842,6.34*s,.048,.118,TILE,0,4)
				_obj(dx,y-.178,.838,6.29*s,.026,.109,LIGHT,0,2)
			if row<2:
				liners.append([frame*Transform3D(Basis(Vector3.RIGHT,-PI*.5).scaled_local(Vector3(s,1,1)),Vector3(dx,y+.002,.62)),i,s])
				for o in [-1,1]:
					if i==3 and o*side<0:
						if row==0:_card(o*1.64,1.313,.26,3.20,1.73,1024*i,2360,1024,530)
					else:_card(o*1.64,y+.391,.26,3.20,.80,1024*i,2360,1024,530)
				for x in [-2.10,-1.05,1.05,2.10]:
					if i==3 and (row==1 or x*side<0):continue
					_obj(x,y+.045,.62,.018,.09,.74,SILVER,0,1)
				var short_rail=i==3
				_obj(side*1.625 if short_rail else 0.,y+.042,.982,.027,3.25 if short_rail else 6.5,.027,SILVER,1,1,Vector3(0,0,PI*.5))
		for r in 6:
			var x=(r-2.5)*1.05
			var flavor=((k>>2)+r+(1 if side>0 else 0))%4
			_display(i,x,2.33,.702,flavor,false)
		_obj(0,2.44,.957,6.41,.13,.058,WOOD if i<2 else SILVER,0,1)
		_obj(0,2.581,.984,.025,6.48,.025,SILVER,1,1,Vector3(0,0,PI*.5))
		for x in [2.922*(1 if ((k>>2)+i)%2 or i==3 else -1) * side]:
			if i==3 and x*side<0:continue
			_obj(x,2.279,1.044,.126,.158,.044,CHAR,0,4)
			_card(x,2.167,1.072,.321,.392,2560+(i%2)*256,3474+(i>>1)*311,256,311,0.,0.,.047*signf(x))
			_obj(x,2.362,1.074,.151,.038,.046,CHAR,0,4)
		_frame(p,PI*.5*side)
		_obj(0,1.745,3.303,2.,3.37,.066,back)
		_obj(0,2.655,3.367,1.84,2.036,.118,c)
		_card(0,2.666,3.431,1.719,1.93,i*1024+(((k>>2)+int(side>0))%2)*512,420,512,580)
		_obj(0,.131,3.507,1.972,.262,.425,SMOKE)
		if i==0 and side>0:
			_scale()
		elif i==1:
			_bakery()
		elif i==2:
			_laundry(k)
		elif i==3:
			_devices()
		else:_endcap(i,k)
		for s in [-1,1]:
			_obj(s*.968,.852,3.694,.042,1.48,.041,STEEL,0,1)
			_obj(s*.968,1.582,3.539,.042,.041,.337,SILVER,0,1)
		_obj(0,1.542,3.56,1.913,.071,.398,board)
		_obj(0,1.576,3.736,1.971,.099,.064,c)

func _endcap(i,k):
	for row in 2:
		var y=.274+row*.633
		_obj(0,y-.059,3.51,1.951,.11,.449,TILE)
		_obj(0,y-.04,3.716,1.997,.135,.064,COLORS[i])
		for col in 2:_display(i,(col-.5)*.926,y,3.526,(col+row+(k>>2))%4,true)
		_obj(0,y+.08,3.747,1.955,.104,.037,WOOD,0,1)
		_obj(0,y+.178,3.75,.026,1.98,.026,SILVER,1,1,Vector3(0,0,PI*.5))
	_obj(0,.265,3.758,.57,.218,.046,RED,0,4)
	for j in 3:_card(.18*(j-1),.265,3.783,.175,.199,1536+j*169,3723,169,231)

func _scale():
	# 称重台，热敏打印机，秤盘，键盘和带皮重的荧光屏
	_obj(0,.525,3.518,1.858,.625,.391,INK)
	_obj(0,.532,3.727,1.79,.512,.037,"a3bea0")
	_card(-.425,.519,3.749,.778,.393,512,3474,512,250)
	_card(.426,.519,3.749,.81,.393,512,3868,512,228)
	_obj(0,.817,3.54,1.932,.093,.46,SILVER,0,1)
	for x in [-.409,.409]:
		_obj(x,.896,3.527,.672,.083,.374,CHAR)
		_obj(x,.934,3.521,.667,.052,.38,PAPER)
		_obj(x,.983,3.536,.607,.046,.36,STEEL,0,1)
		_obj(x,1.006,3.524,.555,.016,.32,"9cb4af",0,1)
		for dx in [-1,1]: _obj(x+dx*.295,1.013,3.534,.025,.04,.357,SILVER,0,1)
		_obj(x,1.125,3.378,.047,.476,.047,SILVER,1,1)
		_obj(x,1.326,3.423,.578,.246,.115,CHAR)
		_card(x,1.325,3.483,.527,.16,512,3724,512,144)
		for k in range(7):_obj(x-.25+k*.08,.909,3.727,.057,.046,.018,RED if k==6 else "6a8a7b",0,4)
	_obj(.89,.972,3.507,.119,.219,.271,INK)
	_obj(.89,.994,3.66,.099,.021,.044,CHAR,0,4)
	_obj(.89,.964,3.696,.081,.099,.01,PAPER,0,4,Vector3(-.143,0,0))

func _bakery():
	# 暖柜、烤盘与上下两层热风烤架
	_obj(0,.891,3.502,1.869,1.288,.331,WOOD)
	_obj(0,.883,3.685,1.785,1.174,.042,"683b27")
	for row in 3:
		var y=.398+row*.343
		_obj(-.175,y,3.714,1.34,.044,.163,SILVER,0,1)
		_obj(-.175,y+.047,3.78,1.318,.018,.018,HONEY,0,4)
		for t in 5:
			var x=-.706+t*.264
			var h=.193 if row%2 else .165
			_obj(x,y+.096,3.66,.23,h,.212,LOAF[(t+row)%4],2,4)
			_obj(x,y+.127,3.755,.148,.024,.028,"fad495",2,4,Vector3(0,0,.385))
		_obj(-.175,y+.267,3.706,1.338,.028,.051,"ffe898",0,2)
	_obj(.688,.888,3.683,.363,1.122,.124,CHAR)
	_card(.69,1.261,3.751,.325,.16,1536,3474,512,249)
	for y in [.533,.788,1.023]:
		_obj(.689,y,3.76,.113,.042,.113,SILVER,1,1,Vector3(PI/2,0,0))
		_obj(.685,y+.02,3.782,.017,.041,.017,CHAR,0,4)
		_obj(.822,y,3.756,.034,.034,.022,"ff8243",2,2)
	_card(-.167,.266,3.75,.674,.176,1536,3954,512,142)

func _laundry(k):
	_obj(0,.287,3.532,1.849,.079,.451,TILE)
	for d in range(2):
		_display(2,-.513,.319+.567*d,3.53,(k+d)%4,true)
		_obj(-.503,.865+.568*d,3.532,.887,.053,.421,SILVER,0,1)
	for j in 4:
		for a in range(4-j):
			var x=.475+(a-1.5+.5*j)*.224
			var y=.469+j*.233
			var c=[PAPER,"c2e2e1","92c8bb","eb9a7b"][(a+j)%4]
			_obj(x,y,3.54,.221,.35,.221,c,1,4,Vector3(PI*.5,0,0))
			_obj(x,y,3.723,.112,.025,.112,"c3ab87",1,4,Vector3(PI*.5,0,0))
			_obj(x,y,3.742,.071,.017,.071,"656154",1,4,Vector3(PI*.5,0,0))
	_obj(.043,.865,3.54,.045,1.159,.417,SILVER,0,1)
	_obj(.476,1.34,3.524,.791,.28,.178,COLORS[2])
	_card(.474,1.338,3.622,.598,.191,1024*2+91,300,291,119)

func _devices():
	for row in 2:
		var y=.238+row*.603
		_obj(0,y,3.538,1.895,.078,.445,TILE)
		var signx=-1 if row else 1
		var x=signx*.392
		_obj(x,y+.293,3.53,.993,.464,.384,PAPER if row else SMOKE,0,1)
		_obj(x-.09,y+.293,3.725,.772,.408,.033,CHAR,0,1)
		_obj(x-.097,y+.293,3.747,.671,.314,.033,"456166",0,1)
		_obj(x-.099,y+.43,3.769,.527,.036,.047,SILVER,0,1)
		_obj(x+.378,y+.386,3.731,.117,.053,.117,RED,1,1,Vector3(PI/2,0,0))
		for j in 3:_obj(x+.32+j*.057,y+.219,3.736,.032,.081,.026,"95b9a8",0,4)
		_obj(-signx*.495,y+.146,3.556,.7,.203,.338,BOX[row])
		_card(-signx*.495,y+.15,3.73,.644,.159,3584,3912,512,184)
		_obj(-signx*.495,y+.349,3.556,.423,.2,.367,RED if row else SILVER,1,1)
		_obj(-signx*.495,y+.45,3.556,.434,.127,.391,"ebc08d" if row else SMOKE,2,1)
		_obj(-signx*.495,y+.534,3.556,.143,.056,.041,CHAR)

func _display(i,x,y,z,t,endcap):
	match i:
		0:
			for a in 3:
				_obj(x+.306*(a-1),y+.205,z,.305,.307,.32,FRUIT[t],2,4)
			for a in [-1,1]:
				var X=x+a*.155
				_obj(X,y+.415,z,.297,.281,.32,FRUIT[t],2,4)
				_obj(X-.024,y+.556,z,.127,.039,.081,COLORS[0],2,4,Vector3(0,0,-.324))
		1:
			_obj(x,y+.118,z,.879,.237,.396,"976138",0,4)
			_obj(x,y+.193,z,.899,.034,.416,HONEY,0,4)
			for a in [-1,0,1]:
				var X=x+a*.25
				var h=rng.randf_range(.368,.501)
				_obj(X,y+.315,z,.251,h,.29,LOAF[t],2,4,Vector3(0,0,-a*.175))
				for j in 2:_obj(X,y+.334+j*.094,z+.137,.114,.028,.023,"f5d596",2,4,Vector3(0,0,.43))
		2:
			for a in [-1,0,1]:
				var X=x+a*.278
				_obj(X,y+.194,z,.247,.366,.236,SOAP[t],1,4)
				_obj(X,y+.372,z,.244,.137,.237,SOAP[t],2,4)
				_obj(X,y+.462,z,.114,.092,.114,COLORS[2],1,4)
				_obj(X,y+.507,z,.15,.024,.064,INK,0,4)
				_obj(X,y+.224,z,.251,.145,.239,PAPER,1,4)
				_obj(X,y+.232,z+.117,.069,.076,.019,RED if t%2 else COLORS[2],2,4)
		3:
			for a in [-1,1]:
				var X=x+a*.223
				var h=.542 if endcap else .585
				_obj(X,y+h*.5,z,.43,h,.382,BOX[t],0,4)
				_obj(X,y+h+.006,z,.085,.012,.366,"c09859",0,4)
				_card(X,y+h*.5,z+.193,.412,h-.048,3072+t*256,2060,256,300)

func _walls():
	for i in 4:
		_frame(Vector3.ZERO,PI*.5*i)
		_obj(0,3.51,-22.14,44.3,7.02,.31,TILE,0,3)
		_obj(0,1.87,-21.94,44.,3.74,.129,INK,0,3)
		_obj(0,3.738,-21.803,44.,.157,.327,WOOD,0,3)
		_obj(0,3.82,-21.75,44.,.041,.21,LIGHT,0,2)
		for s in [-1,1]:
			for j in 4:
				var x=(7.+j*4.15)*s
				var zidx=[1 if s<0 else 3,0 if s<0 else 1,2 if s<0 else 0,3 if s<0 else 2][i]
				_cooler(x,zidx,j)
				if j==2:
					_obj(x,4.676,-21.91,4.55,1.21,.173,INK,0,3)
					_card(x,4.676,-21.808,4.39,1.09,zidx*1024,1804,1024,255)
			for x0 in [4.97,9.07,13.22,17.37,21.52]:
				_obj(x0*s,4.635,-21.923,.106,1.6,.165,SILVER,0,3)
		for k in range(-5,6):
			var x=4.*k
			_obj(x,6.01,-21.856,3.937,1.14,.15,"d3e2de",0,2)
			_obj(x,6.01,-21.729,.057,1.16,.113,STEEL,0,3)
			_obj(x,6.175,-21.716,4.,.035,.128,STEEL,0,3)
		_obj(0,5.407,-21.672,43.98,.124,.351,STEEL,0,3)
		if i!=2:
			_obj(0,4.59,-21.86,8.82,1.418,.197,INK,0,3)
			_card(0,4.59,-21.745,8.722,1.286,2048,1512,2048,292)
			_entrance(i)

func _entrance(i):
	_obj(0,1.818,-21.762,9.674,3.628,.176,PAPER)
	for k in range(4):
		var x=(k-1.5)*2.326
		if k in [0,3]:
			var j=(i+k)%4
			_obj(x,1.835,-21.629,2.176,2.806,.085,COLORS[j])
			_card(x,1.835,-21.58,2.084,2.623,j*1024,3474,512,622)
		else:
			_obj(x,1.638,-21.641,2.286,3.267,.112,CHAR)
			_obj(x,1.705,-21.573,2.17,3.057,.036,"719691",0,1)
			_obj(x,1.49,-21.544,2.181,.197,.034,RED,0,4)
			_obj(x,1.49,-21.526,2.177,.036,.021,PAPER,0,4)
			_obj(x,2.609,-21.546,.11,1.31,.023,"a7c0af",0,4,Vector3(0,0,-.661))
	_obj(0,3.421,-21.618,1.235,.497,.161,INK)
	_card(0,3.421,-21.522,1.116,.459,3400,3154,696,320)

func _cooler(x,t,j):
	_obj(x,1.643,-21.817,4.103,3.284,.322,CHAR)
	_obj(x,.167,-21.657,4.111,.33,.245,STEEL,0,1)
	_obj(x,3.123,-21.661,4.107,.274,.264,TILE)
	_obj(x,2.955,-21.664,4.045,.062,.264,LIGHT,0,2)
	for h in [.135,.174,.213]:_obj(x,h,-21.522,3.83,.017,.022,CHAR,0,4)
	_card(x,1.634,-21.619,4.045,2.58,t*1024,1000,1024,512)
	for n in 4:
		_obj(x+(1.012*n-1.992),1.614,-21.589,.041,2.576,.061,SILVER,0,1)
		_obj(x+(1.012*n-1.890),1.675,-21.55,.026,.714,.026,STEEL,1,1)
	_obj(x,3.431,-21.784,4.058,.282,.147,COLORS[t] if j%2 else TILE,0,4)

func _tills():
	_frame(Vector3.ZERO,PI)
	_obj(0,4.48,-21.835,9.86,1.494,.268,RED,0,3)
	_card(0,4.48,-21.633,9.73,1.389,0,1512,2048,292)
	for j in range(3):
		var x=(j-1)*3.22
		_obj(x,1.441,-21.893,3.16,2.88,.26,"cf975e")
		for i in range(14):_obj(x+i*.22-1.43,1.408,-21.739,.057,2.726,.079,"af7346",0,4)
		_obj(x,.477,-21.027,2.646,.954,1.826,RED)
		_obj(x,.388,-20.106,2.573,.498,.029,PAPER)
		if j==1:
			_card(x,.391,-20.084,2.371,.376,2048,1512,2048,292)
		else:
			for m in [-1,0,1]:
				_obj(x+.181*m,.398,-20.088,.099,.221,.029,RED,0,4,Vector3(0,0,-.273))
		_obj(x-.984,1.168,-20.387,.457,.221,.382,CHAR)
		_obj(x-.984,1.298,-20.387,.458,.074,.386,SILVER,0,1)
		_obj(x-.984,1.241,-20.186,.237,.037,.034,CHAR,0,4)
		_receipt(x-.984,1.241,-20.166,j)
		_obj(x-.346,1.273,-20.849,.058,.361,.057,STEEL,1,1)
		_obj(x-.346,1.387,-20.729,.33,.159,.058,CHAR)
		_card(x-.346,1.387,-20.696,.294,.108,3584,3730,512,182)
		for p in [0,1,2]:
			_obj(x-.436+.085*p,1.304,-20.696,.039,.019,.011,"8ff199" if p==0 else RED,0,2)
		_obj(x+1.14,1.372,-21.55,.092,.612,.092,SILVER,1,1)
		_obj(x+1.14,1.712,-21.55,.143,.113,.143,CHAR,1,1)
		_obj(x+1.14,1.858,-21.55,.141,.194,.141,"6bda83",1,2)
		_obj(x+1.14,1.965,-21.55,.143,.034,.143,CHAR,1,1)
		_obj(x+1.14,1.785,-21.55,.167,.045,.167,CHAR,1,1)
		_obj(x,.125,-20.079,2.674,.139,.069,CHAR)
		_obj(x,.986,-21.046,2.826,.118,1.987,SILVER,0,1)
		_obj(x+.439,1.056,-20.724,1.537,.044,1.156,CHAR)
		for k in range(9):_obj(x-.23+.17*k,1.094,-20.763,.057,1.026,.057,STEEL,1,1,Vector3(PI*.5,0,0))
		_obj(x-.566,1.103,-20.585,.416,.109,.623,INK)
		_obj(x-.566,1.161,-20.585,.357,.024,.515,"eb5041",0,2)
		_obj(x-1.139,1.632,-21.282,.073,1.198,.073,STEEL,1,1)
		_obj(x-1.139,2.35,-21.282,.657,.714,.213,RED)
		_card(x-1.139,2.35,-21.162,.599,.646,j*320,3154,320,320)
		_obj(x+.246,1.288,-21.206,.118,.48,.135,CHAR)
		_obj(x+.246,1.537,-21.111,1.084,.644,.233,CHAR)
		_card(x+.246,1.537,-20.985,.976,.519,3584,3474,512,256)
		for s in [-1,1]:
			_obj(x+s*1.347,.584,-20.085,.064,1.11,.064,SILVER,1,1)
			_obj(x+s*1.347,.182,-20.085,.184,.29,.184,INK,1,1)

func _receipt(x,y,z,index):
	# A torn receipt with a curled tail that extends over the till's lip.
	var T=frame
	var pt=Vector3(x,y,z)
	var angle=PI*.5
	var length=.068
	for n in (9 if index==1 else 7):
		angle=clampf(1.57-n*.515,-.425,1.57)
		var down=Vector3(0,-cos(angle),sin(angle))
		frame=T*Transform3D(Basis(Vector3.RIGHT,-angle),pt+down*length*.5)
		_obj(0,0,0,.176,length+.004,.006,PAPER,0,4)
		if n>0:
			_obj(-.018,.011,.004,.087 if n%3!=0 else .045,.006,.002,CHAR,0,4)
			_obj(.056,.011,.004,.027,.006,.002,CHAR,0,4)
			_obj(-.013,-.011,.004,.103,.004,.002,STEEL,0,4)
		if n==0:
			_obj(0,0,.004,.094,.025,.002,INK,0,4)
		pt+=down*length
	frame=T

func _canopy(roof):
	_frame()
	_obj(0,6.991,0,44.1,.157,44.1,"8e9c98",0,3)
	for j in range(-10,11):
		_obj(j*2.,6.89,0,.054,.055,43.98,STEEL,0,3)
		_obj(0,6.89,j*2.,43.98,.055,.054,STEEL,0,3)
	for i in [-18,-13,-7,-3,3,7,13,18]:
		_obj(i,6.718,0,.28,.317,43.93,"c7c9bd",0,3)
		_obj(i+.41,6.492,0,.099,43.81,.099,"994d38",1,3,Vector3(PI/2,0,0))
		for j in range(-5,6):
			_obj(i+.41,6.492,j*4.-.5,.138,.127,.138,SMOKE,1,3,Vector3(PI/2,0,0))
	for j in [-18,-10,-2,6,14]:
		_obj(0,6.357,j,.397,43.915,.397,"b4bab3",1,3,Vector3(0,0,PI/2))
		for x in range(-20,21,4):_obj(x,6.357,j,.426,.052,.426,SMOKE,1,3,Vector3(0,0,PI/2))
	for z in range(-20,21,4):
		for x in range(-20,21,5):
			_obj(x,6.126,z,4.41,.137,.463,SMOKE,0,3)
			_obj(x,6.079,z,4.418,.059,.481,TILE,0,3)
			for s in [-1,1]:
				_obj(x+1.746*s,6.494,z,.029,.837,.029,STEEL,0,3)
				_obj(x,6.02,z+s*.102,4.29,.064,.148,LIGHT,0,2)
	for i in range(4):
		var x=-9.8 if i<2 else 9.8
		var z=8.52 if i%2==0 else -8.52
		if i==0:_flush(roof)
		var sign_node=OverheadSign.new()
		sign_node.mid=Vector3(x,4.942,z)
		sign_node.span=2.1
		roof.add_child(sign_node)
		_frame(Vector3(x,4.942,z))
		_obj(0,0,0,4.139,1.294,.128,CHAR,0,3)
		for s in [-1,1]:
			_obj(s*1.791,1.313,0,.024,1.354,.024,CHAR,1,3)
			_card(0,0,.069*s,4.069,1.218,i*1024,0,1024,300,PI if s<0 else 0.)
		_flush(sign_node)
	_frame()
	for z in [-12.,12.]:
		var sign_node=OverheadSign.new()
		sign_node.mid=Vector3(0,4.81,z)
		sign_node.span=3.2
		roof.add_child(sign_node)
		_obj(0,4.81,z,6.412,.923,.146,INK,0,3)
		for s in [-1,1]:_obj(s*2.748,5.891,z,.024,1.416,.024,CHAR,1,3)
		_card(0,4.81,z+.077,6.323,.834,0,2890,2048,264)
		_card(0,4.81,z-.077,6.323,.834,2048,2890,2048,264,PI)
		_flush(sign_node)

