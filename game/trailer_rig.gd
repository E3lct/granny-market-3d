extends RefCounted
# Cart positions are visual roots at ground level. +Z points back to the handle.
const UP:=Vector3.UP
const BACK:=Vector3.BACK
const WIDTH:=.574
const LENGTH:=.85
const BODY:=.436
const STEP:=14.
const ANGLE:=7.6

func _walls(p:Vector3,z:Vector3,racks:Array,freight:=Vector3.ZERO)->Vector3:
	var nose:=z*freight.z
	p-=nose
	var reach:=freight.x+absf(2.*z.x*z.z)*freight.y
	var rx:=maxf(reach,absf(z.z)*WIDTH+absf(z.x)*LENGTH)
	var rz:=maxf(reach,absf(z.x)*WIDTH+absf(z.z)*LENGTH)
	p.x=clampf(p.x,-21.45+rx,21.45-rx)
	p.z=clampf(p.z,-21.45+rz,21.45-rz)
	var slab:=4.69+rx-absf(p.x)
	if slab>0 and p.z>19.99-rz:
		if slab<p.z-19.99+rz:p.x=signf(p.x)*(4.69+rx)
		else:p.z=19.99-rz
	for b:Vector3 in racks:
		var d:=p-b
		var dx:=absf(d.x)-3.796
		if dx>=rx:continue
		var dz:=absf(d.z)-1.03
		if dz>=rz:continue
		if dx>0. and dz>0.:
			var offset:=Vector3(dx*signf(d.x),0,dz*signf(d.z))
			if offset.length()<maxf(1.026,reach):
				var arc:=offset.normalized()*maxf(1.026,reach)-offset
				if arc.length()<minf(rx-dx,rz-dz):p+=arc
				elif rx-dx<rz-dz:p.x+=(rx-dx)*signf(d.x)
				else:p.z+=(rz-dz)*signf(d.z)
		elif rx-dx<rz-dz:p.x+=(rx-dx)*signf(d.x)
		else:p.z+=(rz-dz)*signf(d.z)
	return p+nose

func _radius(z:Vector3,normal:Vector3)->float:
	return absf(z.dot(normal))*LENGTH+absf(z.x*normal.z-z.z*normal.x)*WIDTH
func _push(p:Vector3,q:Vector3,t:Vector3,z:Vector3)->Vector3:
	var d:=p-q
	var l:=d.length()
	if l>=2.055:return p
	var axis:=d/l if l>.0001 else z
	var separation:=_radius(z,axis)+(_radius(t,axis) if t!=Vector3.ZERO else BODY)
	if l>=separation:return p
	return q+axis*separation
func _goal(prev:Node3D,i:int,n:Node3D,dt:float,pos:Vector3)->Vector3:
	var back:=prev.basis.z
	var tow:=pos+back*(1.43 if i==1 else .67)
	var d:=n.position-tow
	var bend:=back.signed_angle_to(d.normalized(),UP) if d.length()>.01 else 0.
	bend=clampf(bend,-.98,.98) if i==1 else clampf(bend,-.68,.68)
	var target:=back.rotated(UP,bend)
	n.rotation.y=rotate_toward(n.rotation.y,atan2(target.x,target.z),dt*ANGLE)
	return tow+target*1.46 if i==1 else pos+(tow+target*1.37-pos).normalized()*2.04

func _width(z:Vector3,axis:Vector3)->float:
	return absf(z.dot(axis))*.84+absf(z.x*axis.z-z.z*axis.x)*.565

func _safe(a:Dictionary,initial:Array[Transform3D],dt:float,lead_before:Vector3)->bool:
	for i in range(1,a.c.size()):
		var n:Node3D=a.c[i].n
		var p:=n.position
		var z:=n.basis.z
		if p.distance_squared_to(initial[i].origin)>dt*dt*17.5*17.5:return false
		var gap:=p.distance_to(a.c[i-1].n.position)
		# The head was already moved by drive(). Comparing to its new pose
		# here would let the front drive away from a blocked trailer.
		var prior:=lead_before if i==1 else initial[i-1].origin
		if gap>(3.85 if i==1 else 3.48) and gap>initial[i].origin.distance_to(prior)+.0001:return false
		var d:Vector3=a.body.position-p
		var along:=maxf(0.,absf(d.dot(z))-.84)
		var across:=maxf(0.,absf(d.dot(n.basis.x))-.565)
		if along*along+across*across<.43*.43:return false
		for j in i:
			var other:Node3D=a.c[j].n
			d=other.position-p
			if d.length_squared()>4.14:continue
			var split:=false
			for axis in [z,n.basis.x,other.basis.z,other.basis.x]:
				if absf(d.dot(axis))>=_width(z,axis)+_width(other.basis.z,axis):
					split=true
					break
			if not split:return false
	return true

func _lead(a:Dictionary,pose:Transform3D):
	a.c[0].n.transform=pose
	a.dir=-pose.basis.z
	a.body.position=pose.origin+pose.basis.z*1.43
	a.body.rotation=a.c[0].n.rotation

func follow(a:Dictionary,dt:float,racks:Array):
	var n:Node3D=a.c[0].n
	var last:Transform3D=a.get("tow_pose",n.transform)
	if a.c.size()==1 or last.origin.distance_squared_to(n.position)>1.:
		last=n.transform
	if a.c.size()>1:
		var flying:Dictionary={}
		var locked:bool=a.get("tow_lock",0.)>0.
		if locked:
			a.tow_lock-=dt
			_lead(a,last)
			a.v=Vector3.ZERO
		for i in range(1,a.c.size()):
			var c:Dictionary=a.c[i]
			if c.has("tow_target"):
				flying[i]=c.n.transform
				c.n.transform=c.tow_target
		var poses:Array[Transform3D]=[]
		for c in a.c:poses.append(c.n.transform)
		if not locked:_solve(a,dt,racks)
		if not locked and not _safe(a,poses,dt,last.origin):
			var accepted:=false
			for fraction in [.65,.2,0.]:
				_lead(a,last.interpolate_with(poses[0],fraction))
				for i in range(1,a.c.size()):a.c[i].n.transform=poses[i]
				_solve(a,dt*(.68 if fraction else .36),racks)
				if _safe(a,poses,dt,last.origin):
					accepted=true
					break
			if not accepted:
				for i in range(1,a.c.size()):a.c[i].n.transform=poses[i]
			a.v*=.8
			if not accepted:
				_lead(a,poses[0])
				if not _safe(a,poses,dt,last.origin):_lead(a,last)
			if n.position.distance_to(last.origin)<.0001:
				a.tow_pause=a.get("tow_pause",0.)+dt
				if a.tow_pause>.16:_recover(a,racks)
			else:a.tow_pause=0.
		else:a.tow_pause=0.
		for i in flying:_advance(a,a.c[i],flying[i],dt,racks)
	a.tow_pose=n.transform

func _solve(a:Dictionary,dt:float,racks:Array):
	if a.c.size()<2:return
	var loads:Array[Vector3]=[Vector3.ZERO]
	var positions:Array[Vector3]=[a.c[0].n.position]
	var bases:Array[Vector3]=[a.c[0].n.basis.z]
	var goals:Array[Vector3]=[positions[0]]
	var body:Vector3=a.body.position
	for i in range(1,a.c.size()):
		var n:Node3D=a.c[i].n
		var target:=_goal(a.c[i-1].n,i,n,dt,goals.back())
		loads.append(footprint(a.c[i]))
		positions.append(n.position)
		bases.append(n.basis.z)
		goals.append(_walls(n.position.move_toward(_walls(target,n.basis.z,racks,loads[i]),dt*STEP),n.basis.z,racks,loads[i]))
	for pass_id in 14:
		var moved:=false
		for j in range(goals.size()-1,1,-1):
			var d:=goals[j]-goals[j-1]
			if d.length()<2.33:continue
			var fix:=d.limit_length(2.32)-d
			goals[j]=_walls(positions[j].move_toward(goals[j]+fix*.5,STEP*dt),bases[j],racks,loads[j])
			goals[j-1]=_walls(positions[j-1].move_toward(goals[j-1]-fix*.5,STEP*dt),bases[j-1],racks,loads[j-1])
			moved=true
		for i in range(1,a.c.size()):
			var p:=goals[i]
			p=_push(p,body,Vector3.ZERO,bases[i])
			p=_push(p,goals[0],bases[0],bases[i])
			for j in range(1,i):
				var fix:=_push(p,goals[j],bases[j],bases[i])-p
				if fix.length_squared()<.000001:continue
				p+=fix*.65
				goals[j]=_walls(positions[j].move_toward(goals[j]-fix*.35,STEP*dt),bases[j],racks,loads[j])
			if p.distance_squared_to(goals[i])<.000001:continue
			moved=true
			goals[i]=_walls(positions[i].move_toward(p,dt*STEP),bases[i],racks,loads[i])
		if not moved:break
	for i in range(1,a.c.size()):
		a.c[i].n.position=goals[i]

# A rolling trolley remains in the same actor list with its original items. The hitch
# is solved in the lane while the trolley hops above the other baskets to catch up.
func _seat(a:Dictionary,i:int,racks:Array)->Transform3D:
	var before:Dictionary=a.c[i-1]
	var prev:Transform3D=before.get("tow_target",before.n.transform)
	var distance:=2.89 if i==1 else 2.04
	var selected:=Transform3D(prev.basis,prev.origin+prev.basis.z*distance)
	var load_profile:=footprint(a.c[i])
	var least:=INF
	for length:float in [distance,distance+.56,distance+1.12]:
		for k in 33:
			var angle:float=(.19635*ceili(k*.5))*(1. if k%2 else -1.)
			var z:=prev.basis.z.rotated(UP,angle)
			var raw:=prev.origin+z*length
			var p:=_walls(raw,z,racks,load_profile)
			var loss:=p.distance_to(raw)+absf(angle)*.31+(length-distance)+maxf(0.,p.distance_to(prev.origin)-distance-.45)*15.
			loss+=_push(p,a.body.position,Vector3.ZERO,z).distance_to(p)*60.
			for j in a.c.size():
				if j==i:continue
				var neighbor:Transform3D=a.c[j].get("tow_target",a.c[j].n.transform)
				if j==i+1:loss+=maxf(0.,p.distance_to(neighbor.origin)-2.5)*1.8
				loss+=_push(p,neighbor.origin,neighbor.basis.z,z).distance_to(p)*60.
			if loss<least:
				least=loss
				selected=Transform3D(Basis(UP,atan2(z.x,z.z)),p)
			if least<.005:break
		if least<1.6:break
	return selected

func link(a:Dictionary,c:Dictionary,racks:Array):
	c.tow_target=_seat(a,a.c.size()-1,racks)
	c.tow_rise=true
	c.tow_waypoints=[]

func _recover(a:Dictionary,racks:Array):
	for c in a.c:
		if c.has("tow_target"):return
	var worst:=0
	var weight:=-INF
	for i in range(1,a.c.size()):
		var c:Dictionary=a.c[i]
		var p:Vector3=c.n.position
		var delta:Vector3=p-a.c[i-1].n.position
		var dist:=delta.length()
		var urgency:=maxf(0.,dist-(2.89 if i==1 else 2.04))
		urgency+=maxf(0.,2.08-p.distance_to(a.c[0].n.position))
		urgency+=maxf(0.,1.6-p.distance_to(a.body.position))
		urgency+=(1.28 if i==1 else .46)*(1.-a.c[i-1].n.basis.z.dot(delta.normalized()))
		if i==a.get("tow_prior",-1):urgency-=.5
		if urgency>weight:
			worst=i
			weight=urgency
	var c:Dictionary=a.c[worst]
	var seat:=_seat(a,worst,racks)
	if seat.origin.distance_to(c.n.position)<.7:
		for i in range(1,a.c.size()):
			var alt:=_seat(a,i,racks)
			if alt.origin.distance_to(a.c[i].n.position)>1.1:
				seat=alt
				worst=i
				c=a.c[i]
				break
	a.tow_prior=worst
	c.tow_target=seat
	c.tow_rise=true
	c.tow_waypoints=[]
	a.tow_pause=0.
	a.tow_bounce=a.get("tow_bounce",0)+1
	a.tow_lock=.155

func _advance(a:Dictionary,c:Dictionary,visual:Transform3D,dt:float,racks:Array):
	var n:Node3D=c.n
	var target:=n.transform
	var p:=visual.origin
	var h:=p.y
	p.y=0.
	var level:=2.27
	var yaw:=visual.basis.get_euler().y
	var ahead:Vector3=a.c[0].n.position
	var remaining:=p.distance_to(target.origin)
	var angle:=target.basis.get_euler().y
	if c.tow_rise:
		h=move_toward(h,level,dt*13.)
		if h>=level:c.tow_rise=false
		if h<1.65 and a.get("tow_lock",0.)<=0.:
			var shift:=_push(p,ahead,a.c[0].n.basis.z,visual.basis.z)
			p=p.move_toward(shift,dt*8.)
	else:
		yaw=rotate_toward(yaw,angle,dt*ANGLE)
		if remaining<.19 and absf(angle_difference(yaw,angle))<.075:
			h=move_toward(h,0.,dt*10.)
		p=p.move_toward(_target(c,p,target.origin,racks),dt*16.9)
	var direction:=BACK.rotated(UP,yaw)
	p=_walls(p,direction,racks,footprint(c))
	p.y=h
	c.tow_target=target
	n.position=visual.origin.move_toward(p,dt*17.7)
	n.rotation.y=yaw
	if h<=.001 and n.position.distance_to(target.origin)<.005:
		n.transform=target
		c.erase("tow_rise")
		c.erase("tow_waypoints")
		c.erase("tow_target")
		c.erase("tow_stop")

func release(c:Dictionary):
	c.erase("tow_rise")
	c.erase("tow_target")
	c.erase("tow_waypoints")
	c.erase("tow_stop")

func coast(c:Dictionary,dt:float,racks:Array):
	var n:Node3D=c.n
	if c.has("tow_target"):release(c)
	c.v.y=0.
	n.rotate_y(c.v.length()*dt*.41)
	var next:=_walls(n.position+c.v*dt,n.basis.z,racks,footprint(c))
	next.y=move_toward(n.position.y,0.,dt*8.5)
	n.position=next
	c.v=c.v.move_toward(Vector3.ZERO,6*dt)

# A free cart may be collected around a shelf end. Route its hop around that end,
# below overhead signs. Do not cut through shelving if the driver changes lanes.
var _grid:AStarGrid2D
func _route(c:Dictionary,p:Vector3,goal:Vector3,racks:Array):
	if not _grid:
		_grid=AStarGrid2D.new()
		_grid.region=Rect2i(-42,-42,85,85)
		_grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for x in range(-42,43):
			for z in range(-42,43):
				var center:=Vector3(x,0,z)*.5
				if _walls(center,Vector3(.7071,0,.7071),racks)!=center:_grid.set_point_solid(Vector2i(x,z))
	var start:=_nearest(p)
	var stop:=_nearest(goal)
	c.tow_waypoints=Array(_grid.get_id_path(start,stop))
	c.tow_stop=goal
func _nearest(p:Vector3)->Vector2i:
	var loc:=Vector2i(roundi(p.x*2.),roundi(p.z*2.))
	if not _grid.is_point_solid(loc):return loc
	for radius in range(1,4):
		for x in range(-radius,radius+1):
			for z in range(-radius,radius+1):
				var q:=loc+Vector2i(x,z)
				if _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):return q
	return loc

func _target(c:Dictionary,p:Vector3,goal:Vector3,racks:Array)->Vector3:
	if p.distance_to(goal)<1.0:
		c.tow_waypoints.clear()
		return goal
	if c.tow_waypoints.size() and c.tow_stop.distance_to(goal)>1.2:c.tow_waypoints.clear()
	if c.tow_waypoints.is_empty() and p.distance_to(goal)>1.:
		for b:Vector3 in racks:
			var expanded:=AABB(b-Vector3(4.73,.1,1.96),Vector3(9.46,.2,3.92))
			if expanded.intersects_segment(p,goal)!=null:
				_route(c,p,goal,racks)
				break
	while c.tow_waypoints.size():
		var point:Vector2i=c.tow_waypoints[0]
		var q:=Vector3(point.x,0,point.y)*.5
		if q.distance_to(p)>.23:return q
		c.tow_waypoints.pop_front()
	return goal

# Packed half-extents for shelves. X = straight clearance, Y = extra at 45°,
# Z = forward offset of the protective centre. No item scaling or score changes.
func footprint(c:Dictionary)->Vector3:
	if c.items.is_empty():return Vector3.ZERO
	var screens:=0
	var tubs:=0
	for g in c.items:
		if g.title=="电视机":screens+=1
		elif g.title=="洗衣机":tubs+=1
	if tubs>=2:return Vector3(1.055,.057,.15)
	if screens:
		return Vector3(.938,.168,0.) if tubs else Vector3(.884,.136,0.)
	return Vector3.ZERO
