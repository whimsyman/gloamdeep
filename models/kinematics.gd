extends RefCounted
## Shared first- and third-person archery, two-handed grips and swimming.
## The bow's local flight axis is -Z after the inventory mount transform.

const PALM := Vector3(0,-10.5,2.48)
const ELBOW := Vector3(0,-5.67,-0.42)
const POMMEL := Vector3(0,-5.74,0)
const UNDERSTOCK := Vector3(0,1.51,-7.1)
const DRAW_LENGTH := 13.4
const NOCK_HEIGHT := 3.31
const GUIDE := Vector3(3.08,NOCK_HEIGHT,-0.47)

static func _pull(model:Node3D,draw:float,attack:float) -> Vector3:
	# A new attack after a held draw starts at the exact previous tension.
	# An AI attack or a tap can also drive the entire motion by itself.
	var previous:float = model.get_meta("previous_pull",0.0)
	if attack<=0.0:
		model.set_meta("launch_pull",0.0)
	elif previous>0.01 and draw<=0.0:
		model.set_meta("launch_pull",previous)
	model.set_meta("previous_pull",draw)
	var charged:float = model.get_meta("launch_pull",0.0)
	var p := 1.0-attack
	var delay := 0.0 if charged>0.0 else 0.24
	var peak := charged if charged>0.0 else smoothstep(0.0,0.22,p)
	var snap := smoothstep(delay,delay+0.13,p)
	var aim := maxf(draw,peak*(1.0-smoothstep(delay+0.09,0.98,p)))
	var flight := clampf((p-delay)/0.11,0.0,1.0)
	return Vector3(maxf(draw,peak*(1.0-snap)),aim,flight)

static func _tackle(model:Node3D,shape:String,draw:float,attack:float) -> Vector3:
	var rig:Dictionary = model.get_meta("rig")
	var v := _pull(model,draw,attack)
	var cross := shape=="crossbow"
	var reach := 17.61 if shape=="longbow" else 14.68
	var z := 6.47
	if not model.has_meta("shape"):
		reach = 17.0
		z = 7.0
	var nock := Vector3(0,NOCK_HEIGHT,z+v.x*DRAW_LENGTH)
	if cross: nock = Vector3(0,4.98,-2.13+3.52*v.x)
	for s in [-1,1]:
		var anchor := Vector3(0,s*reach,z)
		if cross: anchor = Vector3(11.87*s,3.11,-3.25)
		var delta := anchor-nock
		var twist := Basis(Quaternion(Vector3.UP,delta.normalized()))
		rig["cord"+str(s)].transform = Transform3D(twist.scaled_local(Vector3(1,delta.length(),1)),nock)
	var launched := attack>0.0 and v.z>0.0 and draw<=0.0
	var end := Vector3(0,NOCK_HEIGHT,z+DRAW_LENGTH)
	var axis := GUIDE-end
	if cross: axis = Vector3.FORWARD*(23.0*0.65)
	var heading := Basis(Quaternion(Vector3.FORWARD,axis.normalized()))
	rig.arrow.basis = heading.scaled_local(Vector3(1,1,axis.length()/23.0))
	rig.arrow.position = nock+axis.normalized()*(v.z*38.0 if launched and attack>0.25 else 0.0)
	rig.arrow.visible = not launched or v.z<1.0 or attack<=0.25
	if launched and attack<=0.25:
		rig.arrow.position += Vector3(-2.8,-2.4,3.2)*smoothstep(0,0.25,attack)
	model.set_meta("nock",nock)
	# The fingers continue past release as the string returns to rest.
	var drawn := Vector3(0,NOCK_HEIGHT,z+v.y*DRAW_LENGTH)
	var tangent := (drawn-Vector3(0,-reach,z)).normalized()
	var support := drawn-tangent*2.03
	if cross: support = UNDERSTOCK
	model.set_meta("finger_axis",tangent)
	model.set_meta("support",support)
	return v

static func camera(model:Node3D,shape:String,draw:float,attack:float,guard:float,casting:bool,wind:float,swing:float,rise:float,wave:float):
	var r:Dictionary = model.get_meta("rig")
	var support := POMMEL
	r.guard.visible = false
	r.held.visible = false
	r.off.visible = not casting
	if shape in ["greatsword","greataxe"]:
		r.main.position = Vector3(11.1+wave,-12.61+rise,-42.1)
		r.main.position += Vector3(6.61,9.56,3.7)*wind+Vector3(-17.1,1.7,-6.4)*swing
		r.main.rotation = Vector3(-0.33,0.18,-0.17+wave*0.031)
		r.main.rotation += Vector3(0.76,0.23,-0.61)*wind+Vector3(-1.06,0.75,1.04)*swing
		r.main.position += Vector3(-6.7,5.17,0.0)*guard
		r.main.rotation += Vector3(0.37,0.33,1.26)*guard
		r.main.scale = Vector3.ONE*1.22
		model.set_meta("support",support)
	else:
		var d := _tackle(model,shape,draw,attack)
		support = model.get_meta("support")
		var recoil := d.y-d.x
		if shape=="crossbow":
			r.main.position = Vector3(10.21+wave,-14.11+rise,-36.83)
			r.main.position += Vector3(-7.8,5.3,-4.7)*d.y+Vector3(0,1.23,3.51)*recoil
			r.main.rotation = Vector3(0.12+0.1*recoil,0.31-0.25*d.y,-0.08+wave*0.021)
		else:
			# The left fist carries the bow. Solve its position backwards
			# from the projected arrowhead so bob cannot move a held shot.
			var aim := d.y
			var bow_scale := 1.31 if shape=="longbow" else 1.4
			var held := Vector3(0.224,0.464,0.158)
			var rest := Vector3(0.19,0.916,0.41+wave*0.023)
			r.off.rotation = rest.lerp(held,aim)
			r.off.scale = Vector3.ONE*bow_scale
			var sight:Vector3 = Vector3(0,0,-53.0)-r.off.basis*GUIDE
			r.off.position = Vector3(-6.12+wave*0.41,-12.12+rise,-40.4).lerp(sight,aim)
			r.off.position += Vector3(-0.77,0.42,1.31)*recoil
			if casting: r.off.position.y -= 12.0
			r.main.position = r.off.transform*support
			var tangent:Vector3 = model.get_meta("finger_axis")
			var curl := Basis(Quaternion(Vector3.UP,tangent))
			r.main.basis = r.off.basis*curl*Basis(Vector3.UP,-0.54)*Basis.from_scale(Vector3.ONE*0.91)
			return
	if casting: r.main.position.y -= 9.0
	r.off.position = r.main.transform*support
	var twist := Vector3(0,0.44,0) if shape=="greatsword" else Vector3(0.11,0.46,0.09)
	if shape=="crossbow": twist = Vector3(1.03,0.64,0.13)
	r.off.basis = r.main.basis * Basis.from_euler(twist) * Basis.from_scale(Vector3.ONE*0.93)

static func _aim(from:Vector3,to:Vector3) -> Basis:
	# Stretch only along the bone axis. Never accumulate scale between frames.
	var align := Basis(Quaternion(Vector3.UP,from.normalized()))
	var target := Basis(Quaternion(from.normalized(),to.normalized()))
	var stretch := Vector3(1,to.length()/from.length(),1)
	return target*align.scaled_local(stretch)*align.transposed()

static func _reach(r:Dictionary,side:int,point:Vector3,facing:Basis,pull:float=0.0) -> Transform3D:
	var upper:Node3D = r["arm"+str(side)]
	var lower:Node3D = r["elbow"+str(side)]
	var fist:Node3D = r["fist"+str(side)]
	var origin := upper.position
	var delta := point-origin
	var length := maxf(delta.length(),0.001)
	var axis := delta/length
	var guide := Vector3(side*0.68,-1,-0.36).lerp(Vector3(-1.0,0.15,-0.85),pull)
	var side_axis := (guide-axis*guide.dot(axis)).normalized()
	var upper_len := ELBOW.length()
	var lower_len := (PALM-ELBOW).length()
	var center := (length*length+upper_len*upper_len-lower_len*lower_len)/(2.0*length)
	var angle := sqrt(maxf(0.023,upper_len*upper_len-center*center))
	var joint := origin+axis*center+side_axis*angle
	upper.basis = _aim(ELBOW,joint-origin)
	var bone := _aim(PALM-ELBOW,point-joint)
	var at := Transform3D(bone,joint-bone*ELBOW)
	lower.transform = upper.transform.affine_inverse()*at
	fist.transform = at.affine_inverse()*Transform3D(facing,point-facing*PALM)
	return at

static func actor(model:Node3D,shape:String,draw:float,attack:float,guard:float,cast:float,lunge:float,strike:float,stride:float):
	var r:Dictionary = model.get_meta("rig")
	var hand := Vector3.ZERO
	var angle := Vector3.ZERO
	var support := POMMEL
	var size := 0.79
	if shape in ["greatsword","greataxe"]:
		hand = Vector3(-1.83,6.72,7.52)+Vector3(0,0.52*stride,0)
		hand += Vector3(-2.38,5.63,-1.18)*lunge+Vector3(3.3,-0.68,1.51)*strike
		angle = Vector3(0.51,-0.25,0.28)+Vector3(-0.89,-0.36,0.43)*lunge+Vector3(1.43,0.71,-0.56)*strike
		hand.y += guard*3.35
		angle += Vector3(-0.2,0.13,0.91)*guard
		model.set_meta("support",support)
	else:
		var d := _tackle(model,shape,draw,attack)
		support = model.get_meta("support")
		var recoil := d.y-d.x
		if shape=="crossbow":
			hand = Vector3(-3.42,6.21+stride*0.51,6.21)+Vector3(2.93,2.4,0.31)*d.y
			angle = Vector3(-0.24+0.24*d.y+0.12*recoil,-2.97-0.17*d.y,0.05)
		else:
			# Figures face +Z. Their anatomical left is +X. The draw hand
			# follows the nock toward the right cheek as the torso turns.
			r.body.rotation.y = lerpf(r.body.rotation.y,-0.69,d.y)
			r.head.rotation.y += 0.68*d.y
			hand = Vector3(3.61,6.84+stride*0.47,8.38).lerp(Vector3(6.21,11.94,11.23),d.y)
			angle = Vector3(-0.15+0.15*d.y,PI+0.48+0.36*d.y,-0.18+0.18*d.y-recoil*0.16)
			var basis := Basis.from_euler(angle)
			var hold := Transform3D(basis.scaled_local(Vector3.ONE*0.69),hand)
			var facing := basis*Basis(Vector3.UP,PI)
			var bow_wrist := _reach(r,1,hand,facing)
			r.item.transform = bow_wrist.affine_inverse()*hold
			var finger:Vector3 = model.get_meta("finger_axis")
			var angle_fist := basis*Basis(Quaternion(Vector3.UP,finger))*Basis(Vector3.UP,PI)
			_reach(r,-1,hold*support,angle_fist,d.y)
			if r.has("spell") and cast>0.02:
				r.spell.position = bow_wrist.affine_inverse()*(hand+Vector3(0,2.7,3.4))
			return
	var pose := Basis.from_euler(angle)
	var grip := Transform3D(pose.scaled_local(Vector3.ONE*size),hand)
	var turn := Basis.IDENTITY if shape in ["greatsword","greataxe"] else Basis(Vector3.UP,PI)
	var wrist := _reach(r,-1,hand,pose*turn)
	r.item.transform = wrist.affine_inverse()*grip
	var endpoint := (grip*support).lerp(Vector3(6,11,10),cast)
	var palm := pose*turn
	if shape=="crossbow": palm = Basis(Vector3.RIGHT,-1.2)
	var left := _reach(r,1,endpoint,palm)
	if r.has("spell") and cast>0.02:
		r.spell.position = left.affine_inverse()*(endpoint+Vector3(0,1.63,3.81))

static func swim_actor(r:Dictionary,time:float,move:float,blend:float,paired:bool):
	var cycle := time*(3.51+2.43*move)
	var pitch := (0.36+0.62*move)*blend
	r.body.rotation.x += pitch
	r.body.rotation.z += sin(cycle)*blend*0.16
	r.body.position.y += blend*(0.83*sin(2*cycle)+2.13*move)
	r.head.rotation.x -= pitch*0.93
	for side in [-1,1]:
		var leg:Node3D = r["leg"+str(side)]
		leg.rotation.x = lerpf(leg.rotation.x,-0.17+side*0.33*sin(cycle),blend)
		leg.rotation.z = side*(0.08+0.18*blend*absf(cos(cycle)))
		if paired: continue
		var arm:Node3D = r["arm"+str(side)]
		arm.rotation.x -= blend*(0.65+0.55*side*cos(cycle))
		arm.rotation.z += side*blend*(0.52+0.36*sin(cycle))
