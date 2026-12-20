extends RefCounted
## Optional, editor-assigned, trusted glTF scene. Never reads a user-supplied script
## or searches user directories at run time. The built-in shopper remains the fallback.
const SPEC=preload("res://jubao_contract.json")
static func issues(scene:PackedScene)->PackedStringArray:
	var errors=PackedStringArray()
	if not scene or not scene.can_instantiate():
		return PackedStringArray(["无法实例化外部场景"])
	var obj=scene.instantiate()
	if not obj is Node3D:
		obj.free()
		return PackedStringArray(["根节点必须是 Node3D"])
	var checks=SPEC.data.nodes
	var parts={}
	var mesh_total=0
	var all=[obj]+obj.find_children("*","Node",true,false)
	var skinned=false
	for n in all:
		if n is Skeleton3D:skinned=true
		if n is MeshInstance3D and n.mesh:mesh_total+=1
		var part=str(n.name)
		if not checks.has(part):continue
		if part in parts:errors.append("重名节点 "+part)
		if not n is Node3D:errors.append(part+" 不是 3D 节点")
		else:parts[part]=n
	if skinned:errors.append("蒙皮模型请另外映射骨骼和动画")
	if mesh_total<1:errors.append("未找到网格")
	for key in checks:
		if not parts.has(key):
			errors.append("缺少 "+key)
			continue
		var n=parts[key]
		var rule=checks[key]
		if rule.has("parent") and (not n.get_parent() or str(n.get_parent().name)!=rule.parent):
			errors.append(key+" 上一级应为 "+rule.parent)
			continue
		var pose=Transform3D.IDENTITY
		var p=n
		while p:
			if p is Node3D:pose=p.transform*pose
			p=p.get_parent()
		var v=rule.pivot
		if pose.origin.distance_to(Vector3(v[0],v[1],v[2]))>rule.tolerance:
			errors.append(key+" 支点偏离约定位置")
		if key=="JuBao" and not pose.basis.is_equal_approx(Basis.IDENTITY):
			errors.append("JuBao 的朝向或缩放没有应用")
	obj.free()
	return errors

