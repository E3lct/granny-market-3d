extends RefCounted
# Local data only. Nothing in the file is interpreted as a resource, path,
# property name, executable script, scene, shader or class. No GLTFDocument.
const CONTRACT=preload("res://jubao_contract.json")
const MAX_BYTES=4194304
var reason=""
var doc={}
var data=PackedByteArray()
var vertex_total=0
var index_total=0

func reject(message):
	reason=message
	return null

func index(value,limit):
	if (value is float or value is int) and value>=0 and value<limit and floor(value)==value:return int(value)
	return -1

func allowed(value,keys):
	if not value is Dictionary:return false
	for key in value:
		if not key in keys:return false
	return true

func pure(obj,level=0):
	if level>14:return false
	if obj is Dictionary:
		for key in obj:
			if key in ["uri","extras","extensions","script","resource","skin","camera"] or not pure(obj[key],level+1):return false
	elif obj is Array:
		for v in obj:
			if not pure(v,level+1):return false
	return true

func parse(bytes:PackedByteArray):
	if bytes.size()<48 or bytes.size()>MAX_BYTES or bytes.decode_u32(0)!=0x46546c67 or bytes.decode_u32(4)!=2 or bytes.decode_u32(8)!=bytes.size():
		return reject("需要完整的 GLB 2.0 文件")
	var size=bytes.decode_u32(12)
	var end=20+size
	if size<4 or size>196608 or size%4 or end+8>=bytes.size() or bytes.decode_u32(16)!=0x4e4f534a or bytes.decode_u32(end+4)!=0x004e4942 or bytes.decode_u32(end)!=bytes.size()-end-8:
		return reject("需要一段说明和一段内嵌数据")
	var parser=JSON.new()
	if parser.parse(bytes.slice(20,end).get_string_from_utf8())!=OK:return reject("模型说明损坏")
	var obj=parser.data
	if not allowed(obj,["asset","scenes","scene","nodes","meshes","materials","textures","images","buffers","bufferViews","accessors","samplers"]) or not pure(obj):
		return reject("只支持内嵌分件，不能含外链或扩展")
	doc=obj
	if not doc.get("asset") is Dictionary or not doc.asset.get("version") is String or doc.asset.version!="2.0":return reject("需要 GLB 2.0")
	var caps={"scenes":1,"nodes":18,"meshes":17,"materials":1,"textures":1,"images":1,"buffers":1,"bufferViews":80,"accessors":80}
	for key in caps:
		if not doc.get(key) is Array or doc[key].is_empty() or doc[key].size()>caps[key]:return reject("请检查数量和格式 · "+key)
		for obj_part in doc[key]:
			if not obj_part is Dictionary:return reject("模型说明不完整")
	var length=index(doc.buffers[0].get("byteLength"),MAX_BYTES)
	if length<1 or bytes.size()-end-8-length not in [0,1,2,3]:return reject("内嵌数据不完整")
	data=bytes.slice(end+8,end+8+length)
	for v in doc.bufferViews:
		var start=index(v.get("byteOffset",0),length)
		var count=index(v.get("byteLength"),length+1)
		if not allowed(v,["buffer","byteOffset","byteLength","target","name"]) or index(v.get("buffer"),1)!=0 or start<0 or count<=0 or start+count>length:
			return reject("请使用连续排列的内嵌数据")
	var layout=hierarchy()
	if not layout:return null
	var paint=material()
	if not paint:return reject("需单一材质与内嵌 PNG，最长边 1024")
	var model=build(layout,paint)
	data.clear()
	doc={}
	return model

func coords(a,n):
	if not a is Array or a.size()!=n:return false
	for v in a:
		if not (v is float or v is int) or not is_finite(v) or absf(v)>3.:return false
	return true

func hierarchy():
	var spec=CONTRACT.data.nodes.duplicate()
	spec.merge(CONTRACT.data.optional)
	var nodes=doc.nodes
	var roots=doc.scenes[0].get("nodes")
	if index(doc.get("scene",0),1)!=0 or not roots is Array or roots.size()!=1:return reject("场景只能有一个根")
	var root=index(roots[0],nodes.size())
	if root<0 or not nodes[root].get("name") is String or nodes[root].name!="JuBao":return reject("请保留根节点 JuBao")
	var parts={}
	var parents={}
	for n in nodes:
		var tag=n.get("name")
		if not tag is String or not spec.has(tag) or tag in parts:return reject("有重名或无法识别的分件")
		if not allowed(n,["name","translation","rotation","scale","mesh","children"]):return reject("请应用变换后导出")
		var kids=n.get("children",[])
		if not kids is Array or kids.size()>17:return reject("层级异常")
		for k in kids:
			var ix=index(k,nodes.size())
			if ix<0 or ix==root or ix in parents:return reject("分件层级不完整")
			parents[ix]=tag
		var m=index(n.get("mesh"),doc.meshes.size())
		if ("mesh" in n if tag=="JuBao" else m<0):return reject("请检查网格 · "+tag)
		var p=n.get("translation",[0,0,0])
		var r=n.get("rotation",[0,0,0,1])
		var s=n.get("scale",[1,1,1])
		if not coords(p,3) or not coords(r,4) or not coords(s,3):return reject("无效变换 · "+tag)
		var q=Quaternion(r[0],r[1],r[2],r[3])
		var stretch=Vector3(s[0],s[1],s[2])
		if not is_equal_approx(q.length_squared(),1.) or not (stretch.is_equal_approx(Vector3.ONE) or (tag in ["Blink","Surprise"] and stretch.is_equal_approx(Vector3.ONE*.0001))):
			return reject("需应用缩放 · "+tag)
		var t=Transform3D(Basis(q.normalized()),Vector3(p[0],p[1],p[2]))
		if tag=="JuBao" and not t.is_equal_approx(Transform3D.IDENTITY):return reject("请应用根节点变换")
		parts[tag]={mesh=m,pose=t,parent=spec[tag].get("parent","")}
	for key in CONTRACT.data.nodes:
		if not parts.has(key):return reject("缺少分件 · "+key)
	for i in nodes.size():
		var tag=nodes[i].name
		if parents.get(i,"")!=parts[tag].parent:return reject("上级不符 · "+tag)
	return parts

func big_endian(b,i):
	return (b[i]<<24)+(b[i+1]<<16)+(b[i+2]<<8)+b[i+3]

func material():
	var meta=doc.images[0]
	var pbr=doc.materials[0].get("pbrMetallicRoughness")
	if not pbr is Dictionary or not pbr.get("baseColorTexture") is Dictionary or index(pbr.baseColorTexture.get("index"),1)!=0 or index(doc.textures[0].get("source"),1)!=0:return null
	var id=index(meta.get("bufferView"),doc.bufferViews.size())
	if id<0 or not meta.get("mimeType") is String or meta.mimeType!="image/png":return null
	var v=doc.bufferViews[id]
	var start=int(v.get("byteOffset",0))
	var raw=data.slice(start,start+int(v.byteLength))
	if raw.size()<57 or raw.size()>2097152 or raw.slice(0,8).hex_encode()!="89504e470d0a1a0a":return null
	var w=big_endian(raw,16)
	var h=big_endian(raw,20)
	if w<1 or h<1 or w>1024 or h>1024 or raw[24]!=8 or raw[25] not in [2,6] or raw[28]!=0:return null
	var at=8
	var chunks=0
	while at+12<=raw.size() and chunks<512:
		var length=big_endian(raw,at)
		var typ=big_endian(raw,at+4)
		if at==8:
			if typ!=0x49484452 or length!=13:return null
		elif typ==0x49454e44:
			if length!=0 or at+12!=raw.size():return null
			break
		elif typ not in [0x49444154,0x73524742,0x70485973,0x67414d41]:return null
		at+=12+length
		chunks+=1
	if at+12!=raw.size() or chunks>=512:return null
	var image=Image.new()
	if image.load_png_from_buffer(raw)!=OK or image.get_size()!=Vector2i(w,h):return null
	image.convert(Image.FORMAT_RGB8)
	image.generate_mipmaps()
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(image)
	mat.roughness=.78
	return mat

func values(ref,kind):
	var id=index(ref,doc.accessors.size())
	if id<0:return null
	var a=doc.accessors[id]
	var vi=index(a.get("bufferView"),doc.bufferViews.size())
	if vi<0 or "sparse" in a or not a.get("type") is String or a.type!=kind:return null
	var v=doc.bufferViews[vi]
	var off=index(a.get("byteOffset",0),int(v.byteLength))
	var ct=index(a.get("componentType"),5127)
	var count=index(a.get("count"),180001)
	if off<0 or count<1:return null
	var span=0
	if kind=="SCALAR":
		if ct not in [5123,5125] or count%3!=0 or index_total+count>180000:return null
		index_total+=count
		span=2 if ct==5123 else 4
	else:
		if ct!=5126 or count>40000:return null
		span=12 if kind=="VEC3" else 8
	if off+count*span>int(v.byteLength):return null
	var start=int(v.get("byteOffset",0))+off
	if start%mini(span,4):return null
	var raw=data.slice(start,start+span*count)
	if kind=="SCALAR":
		if ct==5125:return raw.to_int32_array()
		var out=PackedInt32Array()
		out.resize(count)
		for i in count:out[i]=raw.decode_u16(i*2)
		return out
	return raw.to_vector3_array() if kind=="VEC3" else raw.to_vector2_array()

func mesh_for(desc,mat,world,tag):
	var prim=desc.get("primitives")
	if not prim is Array or prim.size()!=1 or not allowed(prim[0],["attributes","indices","material","mode"]):return null
	var p=prim[0]
	var attr=p.get("attributes")
	if index(p.get("mode",4),5)!=4 or index(p.get("material"),1)!=0 or not allowed(attr,["POSITION","NORMAL","TEXCOORD_0","TANGENT"]):return null
	var xyz=values(attr.get("POSITION"),"VEC3")
	if xyz==null or xyz.size()<3 or vertex_total+xyz.size()>40000:return null
	vertex_total+=xyz.size()
	var normal=values(attr.get("NORMAL"),"VEC3")
	var uv=values(attr.get("TEXCOORD_0"),"VEC2")
	var ids=values(p.get("indices"),"SCALAR")
	if ids==null or uv==null or normal==null or uv.size()!=xyz.size() or normal.size()!=xyz.size():return null
	var box=AABB(xyz[0],Vector3.ZERO)
	for i in xyz.size():
		var point=world*xyz[i]
		if not point.is_finite() or absf(point.x)>.75 or absf(point.z)>1. or point.y<-.05 or point.y>2.35:return null
		if not normal[i].is_finite() or absf(normal[i].length_squared()-1.)>.025 or not uv[i].is_finite() or uv[i].length_squared()>128:return null
		box=box.expand(xyz[i])
	if tag.begins_with("Wing_") and (box.size.y<.36 or box.size.y>.7 or box.end.y<.34 or box.size.x>.41 or box.size.z>.41):return null
	if tag.begins_with("Grip_") and box.size.length()>.53:return null
	for i in range(0,ids.size(),3):
		for j in 3:
			if ids[i+j]<0 or ids[i+j]>=xyz.size():return null
		# glTF uses counter-clockwise front faces, Godot uses clockwise.
		var t=ids[i+1]
		ids[i+1]=ids[i+2]
		ids[i+2]=t
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=xyz
	arrays[Mesh.ARRAY_NORMAL]=normal
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=ids
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,mat)
	return mesh

func build(parts,paint):
	var root=Node3D.new()
	root.name="JuBao"
	var taken={"JuBao":root}
	var poses={"JuBao":Transform3D.IDENTITY}
	var bounds=AABB(Vector3.ZERO,Vector3.ZERO)
	var order=CONTRACT.data.nodes.keys()+CONTRACT.data.optional.keys()
	for tag in order:
		if tag=="JuBao" or not tag in parts:continue
		var model=parts[tag]
		if not model.parent in taken:
			root.free()
			return reject("缺少上级分件")
		var world=poses[model.parent]*model.pose
		poses[tag]=world
		var mesh=mesh_for(doc.meshes[model.mesh],paint,world,tag)
		if not mesh:
			root.free()
			return reject("检查大小、法线及三角面 · "+tag)
		bounds=bounds.merge(world*mesh.get_aabb())
		var piece=MeshInstance3D.new()
		piece.name=tag
		piece.mesh=mesh
		piece.transform=model.pose
		taken[model.parent].add_child(piece)
		piece.owner=root
		taken[tag]=piece
	if bounds.size.y<1.95 or bounds.size.x<.78:
		root.free()
		return reject("角色过小，请按米导出")
	var scene=PackedScene.new()
	var ok=scene.pack(root)==OK
	root.free()
	if not ok:return reject("未能组装角色")
	var issues=preload("res://custom_shopper.gd").issues(scene)
	if not issues.is_empty():return reject(issues[0])
	return scene
