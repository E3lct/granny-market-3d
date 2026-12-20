extends RefCounted

# JuBao - original segmented penguin. Godot meters, -Z forward, +Y up.
# Node3D attachment points may contain meshes or parent a group of meshes.
var model_scene:PackedScene=preload("res://penguin.glb")
var driver=preload("res://people_rig.gd").new()
const UP=Vector3.UP
const F=Vector3.FORWARD
const X=Vector3.RIGHT

func _part(tree:Node3D,part_name:String)->Node3D:
	return tree.find_child(part_name,true,false) as Node3D

func build(a:Dictionary)->Dictionary:
	var inst=model_scene.instantiate() as Node3D
	a.body.add_child(inst)
	var base=inst if inst.name=="JuBao" else _part(inst,"JuBao")
	if not base:base=inst
	var torso=_part(inst,"Torso")
	var head=_part(inst,"Head")
	var head_parts={pivot=head,rest=head.transform}
	for name in ["Eyes","Blink","Surprise","Mouth","Mandarin"]:
		var bit=_part(inst,name)
		if name in ["Blink","Surprise"] and bit.scale.length()<.01:bit.scale=Vector3.ONE
		head_parts[name]=bit
		head_parts[name+"_rest"]=bit.transform
	var pack=_part(inst,"Pack")
	var scarf=_part(inst,"Scarf")
	var tails=_part(inst,"Tails")
	var r={origin=a.body,model=inst,base=base,figure=torso,torso=torso,pose=torso.transform,
		head=head_parts,pack=pack,pack_rest=pack.transform,scarf=scarf,scarf_rest=scarf.transform,
		tails=tails,tails_rest=tails.transform if tails else Transform3D.IDENTITY,
		train=a.get("c",[]),arms=[],legs=[],t=0.,phase=.0,weight=0.,lean=0.,heading=F,
		previous=a.body.global_position,gaze=Vector2.ZERO,eyes=Vector2.ZERO,both=0.,last_stun=0.,
		impact_time=4.,strength=0.,flinch=1.,delight=0.,last_reach=0.,speed=0.,brake=.0}
	for i in 2:
		var suffix="_L" if i==0 else "_R"
		var wing=_part(inst,"Wing"+suffix)
		var hand=_part(inst,"Grip"+suffix)
		r.arms.append({upper=wing,hand=hand,hinge=torso.to_local(wing.global_position),
			thickness=wing.scale,grip=hand.transform,previous=base.to_local(hand.global_position)})
		var foot=_part(inst,"Foot"+suffix)
		var sole=PackedVector3Array()
		var pieces=foot.find_children("*","MeshInstance3D",true,false)
		if foot is MeshInstance3D:pieces.append(foot)
		for mesh in pieces:
			if not mesh.mesh:continue
			var local=foot.global_transform.affine_inverse()*mesh.global_transform
			for part in mesh.mesh.get_surface_count():
				var points=mesh.mesh.surface_get_arrays(part)[Mesh.ARRAY_VERTEX]
				# Retain a bounded subset if a custom foot is very detailed.
				var step=maxi(1,ceili(points.size()/1024.))
				for k in range(0,points.size(),step):
					var p=local*points[k]
					if p.y<.06:sole.append(p)
		if sole.is_empty():sole.append(Vector3(0.,-foot.position.y+.018,0.))
		r.legs.append({foot=foot,pose=foot.transform,sole=sole,shade=driver._sole_contact(base)})
	update(r,0.,0.,0.,0.,false,0.,Vector3.ZERO)
	return r

func carrying_pose(body:Node3D,title:String,charge:float,look_lift:float=0.)->Transform3D:
	return driver.carrying_pose(body,title,charge,look_lift)

func _walk(leg:Dictionary,s:int,r:Dictionary,period:float,power:float,shock:float):
	var phase=fposmod(r.phase/TAU+(.5 if s>0 else 0.),1.)
	var stance=.613-.267*power
	var swinging=clampf((phase-stance)/(1.-stance),0.,1.)
	var step=sin(PI*swinging)*r.weight
	var distance=.5-(phase/stance if phase<=stance else 1.-smoothstep(0.,1.,swinging))
	var delta=r.heading*(period*stance*r.weight*distance)
	delta.x=s*clampf(delta.x*s,-.014,.239)
	var foot=leg.foot
	var basis=Basis.from_euler(Vector3((-cos(PI*swinging)*.377-.091)*step*power+.34*shock,
		-.125*s*step+r.lean*.23,.089*step*s-.099*shock*r.flinch))*leg.pose.basis
	var p=leg.pose.origin+delta+Vector3(s*(.029*step+.067*shock),0,.047*shock)
	var normal=basis.transposed().y
	var lower=0.
	for vertex in leg.sole:lower=minf(lower,normal.dot(vertex))
	var height=(.081+.124*power)*step+shock*.085*(1.+.46*s*r.flinch)
	p.y=.018-lower+height
	foot.transform=Transform3D(basis,p)
	leg.shade.position=Vector3(p.x,.021,p.z-.037)
	leg.shade.scale=Vector3.ONE*clampf(1.-height*2.4,.46,1.)

func _expression(r,dt,look,turn,reach,pace,waddle,hit,pulse):
	var head=r.head
	var time=r.t
	var glance=Vector2(.09*sin(time*1.76),.045*cos(time*2.38))
	if look.is_finite():
		var d=r.base.to_local(look)-UP*1.405
		if d.length_squared()>.001:
			glance=Vector2(clampf(atan2(-d.x,-d.z),-.88,.88),clampf(asin(d.normalized().y),-.51,.38))
	else:
		var t=fmod(time,6.2)
		var along=smoothstep(.87,1.07,t)-smoothstep(1.78,2.04,t)
		var back=smoothstep(3.25,3.56,t)-smoothstep(4.1,4.38,t)
		glance+=Vector2(.319*(along-back),-.127*along+.055*back)
	glance.x=clampf(glance.x+.35*r.lean,-.97,.97)
	r.eyes=r.eyes.lerp(glance,1.-exp(-dt*31.))
	r.gaze=r.gaze.lerp(glance,1.-exp(-dt*9.5))
	var reaction=r.impact_time
	var squint=absf(wrapf(time+1.71,-1.823,1.823))
	var closing=squint<.035 or reaction<.048 or (reaction>.2 and hit>.072 and hit<.167)
	var startled=not closing and (hit>.14 or r.delight>.7)
	head.Eyes.visible=not closing and not startled
	head.Blink.visible=closing
	head.Surprise.visible=startled
	var aim=r.eyes+.45*(r.eyes-r.gaze)
	var lift=lerpf(.36,1.,smoothstep(.023,.091,squint))
	head.Eyes.transform=Transform3D(head.Eyes_rest.basis*Basis.from_scale(Vector3(1,lift,1)),
		head.Eyes_rest.origin+Vector3(-.0106*aim.x,.01*aim.y,0.))
	var hello=.55*r.delight+hit
	var talk=.051*sin(time*4.7)+.074*pace*absf(waddle)
	var mouth=head.Mouth_rest
	head.Mouth.transform=Transform3D(mouth.basis*Basis.from_scale(Vector3(1.-.27*hello,1.+.54*hello+talk,1.)),
		mouth.origin+Vector3(0,-.012*hello,.0))
	head.pivot.transform=Transform3D(Basis.from_euler(Vector3(.016+.133*pace+.61*r.gaze.y+.061*reach+.077*pulse,
		.721*r.gaze.x+.082*waddle,.058*sin(time*1.7)+.056*waddle+.142*r.flinch*hit))*head.rest.basis,
		head.rest.origin+Vector3(0,.008*sin(time*3.8)+.026*r.delight,-.018*reach))
	# The fruit lags behind quick turns, lifts off briefly, then settles back.
	var citrus=head.Mandarin_rest
	var spring=sin(PI*clampf((reaction-.078)/.31,0.,1.))*r.strength
	head.Mandarin.transform=Transform3D(Basis.from_euler(Vector3(-.067*waddle-.149*pulse,.105*sin(time*2.1),
		-.16*r.lean-.091*waddle+.41*r.flinch*pulse))*citrus.basis,
		citrus.origin+Vector3(.02*waddle+.025*r.lean,.153*spring+.013*absf(waddle),.013*r.brake))
	var sway=.105*waddle+.14*r.lean
	var sh=r.scarf_rest
	r.scarf.transform=Transform3D(Basis.from_euler(Vector3(0,.049*waddle,.043*sway))*sh.basis,sh.origin)
	if r.tails:
		var tail=r.tails_rest
		r.tails.transform=Transform3D(Basis.from_euler(Vector3(-.23*pace-.18*pulse,-.078*r.lean,
			.043*sin(time*4.6)+1.48*sway-.2*pulse))*tail.basis,tail.origin)
	var pack=r.pack_rest
	r.pack.transform=Transform3D(Basis.from_euler(Vector3(.047*pace+.109*pulse,0,-.28*sway))*pack.basis,
		pack.origin+Vector3(.026*waddle,.025*absf(waddle)+.061*spring,.021*pace))

func _flipper(r,arm,s,dt,reach,point,radius,gust,item,first,pace):
	var hinge=r.base.to_local(r.torso.to_global(arm.hinge))
	var grip=arm.grip.origin
	if not r.train.is_empty():
		grip=r.base.to_local(r.train[0].rig.bed.to_global(Vector3(.35*s,1.08,.82)))
	var factor=1. if s>0 else r.both
	var toss=gust*factor
	var action=maxf(reach*factor,toss)
	var twist=0.
	var lift=.014*sin(r.t*3.5+s)+.021*pace+.04*r.lean*s
	if action>.0:
		var d=clampf(radius,.06,.34)
		var goal=r.base.to_local(point)+Vector3(.67*d,-.71*d,.29*d)
		if item and item.title=="西瓜":
			goal=r.base.to_local(point)+Vector3(.171*s,-.159,.05)
		elif item and item.size==2:
			goal=r.base.to_local(driver._support(item,s,d))+Vector3(s*.009,-.017,.006)
		var push=hinge+Vector3(.075*s,.399,-.747)
		goal=goal.lerp(push,toss)
		var swing=sin(PI*action)
		grip=grip.lerp(hinge+(goal-hinge).limit_length(1.154),action)+Vector3(.088*s*swing,.13*swing,0.)
		twist=-s*action*(2.51+.44*r.both-.5*toss)
		lift+=.145*action
	if dt>0. and action>.01:grip=arm.previous.move_toward(grip,dt*7.)
	arm.previous=grip
	var hand=arm.hand
	var goal_rot=(Basis.from_euler(Vector3(lift,s*.085*action,twist+.028*r.lean))*arm.grip.basis.orthonormalized()).get_rotation_quaternion()
	var angle=hand.quaternion.angle_to(goal_rot)
	hand.quaternion=hand.quaternion.slerp(goal_rot,dt*24./angle) if dt>0. and angle>dt*24. else goal_rot
	hand.position=grip
	var tip=hand.transform*Vector3(.009*s,.05,.074)
	# Preserve the true handle / item contact while the near cuff enters at
	# the lower edge of the camera during steep first-person pitch changes.
	if first:
		var cam=r.base.get_viewport().get_camera_3d()
		if cam:
			var view=cam.global_transform.affine_inverse()*r.base.global_transform
			var start=view*hinge
			var tangent=tan(deg_to_rad(cam.fov*.5))
			var zone=start.y-start.z*tangent+.18
			if zone>-.27:
				var wrist=view*tip
				var side=tanh(wrist.x*4.23-.62*view.basis.z.x)
				var far=maxf(.0,s*view.basis.z.x)*(1.-action)
				var depth=clampf(wrist.z*.72,-.86,-.59)-.131*far
				var edge=Vector3(wrist.x+(.33+.196*far)*side,depth*tangent-.19,depth)
				start=start.lerp(edge,smoothstep(-.27,.68,zone))
				start.y=minf(start.y,start.z*tangent-.165)
				hinge=view.affine_inverse()*start
	var vector=tip-hinge
	var length=maxf(.01,vector.length())
	var y=vector/length
	if y.length_squared()<.2:y=F
	var z=X.cross(y)
	if z.length_squared()<.01:z=UP.cross(y)
	z=z.normalized()
	var x=y.cross(z).normalized()
	var roll=s*(.047*sin(r.t*3.2)+.07*pace)+twist*.21
	var axes=Basis(x,y,z)*Basis(UP,roll)*Basis.from_scale(Vector3(arm.thickness.x,length/.494,arm.thickness.z))
	arm.upper.transform=Transform3D(axes,hinge)

func update(r:Dictionary,dt:float,speed:float,turn:float,stun:float,first:bool,reach:float,target:Vector3,radius:float=.16,throw_amount:float=0.,held_item:Variant=null,attention:Vector3=Vector3.INF):
	var motion=r.origin.global_position-r.previous
	r.previous=r.origin.global_position
	var v=r.origin.global_basis.inverse()*motion/maxf(dt,.001) if dt>0. and motion.length()<.63 else F*speed
	v.y=0.
	if v.length()<.01 and absf(speed)>.01:v=F*speed
	var velocity=minf(9.7,v.length())
	var pace=clampf(velocity/6.35,0.,1.)
	var response=1.-exp(-dt*14.)
	r.t+=dt
	r.brake=lerpf(r.brake,clampf((r.speed-velocity)*1.43,0.,1.),response)
	r.speed=velocity
	r.weight=lerpf(r.weight,minf(1.,velocity*1.62),response)
	if velocity>.014:r.heading=r.heading.lerp(v.normalized(),response)
	r.lean=lerpf(r.lean,clampf(turn*.231-v.x*.09,-1.,1.),response)
	if stun>r.last_stun+.035:
		r.impact_time=.0
		r.strength=clampf(.47+stun,.65,1.)
		r.flinch=signf(v.x) if absf(v.x)>.4 else (-1. if sin(r.t)>.0 else 1.)
	r.last_stun=stun
	r.impact_time+=dt
	var age=r.impact_time
	var heat=smoothstep(.0,.069,age)*(1.-smoothstep(.1,.414,age))
	var hit=maxf(r.strength*heat,minf(1.,stun*4.)*smoothstep(.0,.09,age))
	var pulse=hit*sin(age*TAU*2.8-.35)
	var gust=clampf(throw_amount,0.,1.)
	if not held_item and gust<.01 and not r.train.is_empty():
		var basket=r.train[0]
		for parcel in basket.items:
			var b=basket.rig.cargo.get(parcel.n)
			if b and b.flight>0.:
				var travel=clampf(1.-b.flight/b.span,0.,1.)
				var touch=smoothstep(.08,.47,travel)*(1.-smoothstep(.71,1.,travel))
				if touch>.015:
					reach=maxf(reach,touch)
					target=parcel.n.global_position
					held_item=parcel
					break
	reach=clampf(reach,0.,1.)
	var large=held_item!=null and (held_item.size==2 or held_item.title=="西瓜")
	if large:r.both=move_toward(r.both,1.,dt*8.25)
	elif gust<.01:r.both=move_toward(r.both,0.,dt*5.8)
	if reach>.68 and r.last_reach<=.68:r.delight=1.
	r.delight=maxf(0.,r.delight-dt*2.6)
	r.last_reach=reach
	var period=.533+1.053*pace
	r.phase=fposmod(r.phase+TAU*velocity*dt/period,TAU)
	var waddle=sin(r.phase)*r.weight
	var front=cos(r.phase)*r.weight
	var breath=sin(r.t*3.8)*(1.-r.weight)
	var mass=r.pose
	var offset=Vector3(.051*waddle+.047*r.lean,.007*breath+.051*absf(waddle)-.02*pace+.083*hit,.037*hit-.023*reach)
	var angles=Vector3(-.031-.112*pace+.13*pulse+.093*hit-.164*gust-.104*r.brake+.05*reach,
		-.083*front-.125*r.lean+.14*gust,-.112*waddle+.19*r.lean-.195*hit*r.flinch+.015*sin(r.t*2.39))
	r.torso.transform=Transform3D(Basis.from_euler(angles)*mass.basis,mass.origin+offset)
	r.torso.visible=not first
	if not first:_expression(r,dt,target if held_item else attention,turn,reach,pace,waddle,hit,pulse)
	for i in 2:
		var s=2*i-1
		var leg=r.legs[i]
		leg.foot.visible=not first
		leg.shade.visible=not first
		if not first:_walk(leg,s,r,period,pace,hit)
		_flipper(r,r.arms[i],s,dt,reach,target,radius,gust,held_item,first,pace)

