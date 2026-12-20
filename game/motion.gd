extends RefCounted
## Horizontal response, jump forgiveness and the footwork camera. All timers
## use seconds. A dodge still travels through the character's collision sweep.
const R=preload("res://game/rules.gd")
const COYOTE=.105
const BUFFER=.145
const EVADE=.24
var jump_queue=0.0
var grace=0.0
var velocity=Vector3.ZERO
var dodge_axis=Vector3.ZERO
var dodge_left=0.0
var recover=0.0
var landing=0.0
var lean=0.0
var bank=0.0
var tilt=0.0
var lag=Vector2.ZERO

func stop():
	jump_queue=0
	grace=0
	velocity=Vector3.ZERO
	dodge_left=0
	lag=Vector2.ZERO
	bank=0
	lean=0
	tilt=0

func input_dir(p):
	var keys=Vector2(int(p.down("Right"))-int(p.down("Left")),int(p.down("Back"))-int(p.down("Forward")))
	var axis=(keys+p.pad.move+p.touch.stick).limit_length(1.0)
	return Vector3(axis.x,0,axis.y)

func request_jump(r):
	if r.h.hp<=0 or r.h.swimming: return
	if r.app.held("Block"):
		evade(r)
		return
	if dodge_left<=0: jump_queue=BUFFER

func evade(r):
	var a=r.h
	if recover>0 or a.get("dodge_cd",0.0)>.015 or a.hp<=0 or a.stagger>0 or a.swimming or r.transition: return
	if not r.body.is_on_floor() and grace<=0: return
	if a.st<R.evade_cost(a):
		r.app.hud.tell("Too tired to dodge")
		return
	var dir=input_dir(r.p)
	if dir.length()<.2: dir=Vector3.BACK
	dodge_axis=(r.body.basis*dir).normalized()
	bank=-dir.x
	recover=R.evade_wait(a)
	dodge_left=EVADE
	jump_queue=0
	r.drawing=false
	r.pull=0.0
	r.primed=""
	a.guard=false
	a.draw=0.0
	r.action("Dodge")
	if not r.host: a.st=maxf(0,a.st-R.evade_cost(a))
	r.app.audio.play("sidestep",.65)
	r.p.pad.buzz()

func before_move(r,dt,active):
	var h=r.h
	recover=minf(maxf(0,recover-dt),R.evade_wait(h))
	if not active or h.swimming or h.stagger>0:
		grace=0
		jump_queue=0
		dodge_left=0
		if not active: velocity=Vector3.ZERO
		return
	grace=COYOTE if r.body.is_on_floor() else maxf(0,grace-dt)
	if jump_queue>0 and grace>0 and h.st>=R.jump_cost(h) and dodge_left<=0:
		grace=0
		jump_queue=0
		r.body.velocity.y=5.48
		r.app.audio.play("jump",.65)
		r.action("Leap")
		if not r.host: h.st=maxf(0,h.st-R.jump_cost(h))
	jump_queue=maxf(0,jump_queue-dt)

func steer(target,dt,floor_contact,swimming,sliding,stagger):
	if dodge_left>0:
		var phase=1.0-dodge_left/EVADE
		dodge_left=maxf(0,dodge_left-dt)
		velocity=dodge_axis*(10.45-6.0*smoothstep(.47,1.0,phase))
		if dodge_left==0: velocity*=.48
		return velocity
	# Acceleration follows the desired speed so a partially pushed stick
	# takes as long as a fully pushed one to reach its requested velocity.
	var braking=target.is_zero_approx()
	var rate=14.0 if braking else 11.5
	if swimming: rate=6.2
	elif not floor_contact: rate=3.0 if braking else 5.4
	var accel=maxf(target.length(),velocity.length())*rate
	if sliding:
		accel=1.05 if braking else 2.48
		if stagger>0: accel=.37
	velocity=velocity.move_toward(target,maxf(accel,.92)*dt)
	return velocity

func wall_stop(normal):
	if absf(normal.y)<.33 and normal.dot(velocity)<0:
		velocity=velocity.slide(normal).slide(Vector3.UP)

func land(speed):
	landing=clampf((speed-2.8)*.053,0,.22)

func look(delta):
	lag=(lag+delta*.32).limit_length(.047)

func camera(r,dt,motion):
	var local=r.body.basis.inverse()*r.body.velocity
	var dodge=sin(PI*dodge_left/EVADE)
	var lean_to=clampf(-local.x*.0032,-.018,.018) if not r.h.swimming else 0.0
	lean=lerpf(lean,lean_to,1-exp(-9.0*dt))
	tilt=lerpf(tilt,landing+sin(PI*dodge_left/EVADE)*.118,1-exp(-26.0*dt))
	landing=move_toward(landing,0,dt*.98)
	lag=lag.lerp(Vector2.ZERO,1-exp(-13.0*dt))
	r.cam.position.y-=motion*tilt*minf(1.0,dt*19)
	r.cam.rotation.z+=motion*(lean+bank*dodge*.044)
	r.cam.rotation.x-=motion*tilt*.095
	var steady=motion*(1.0-r.pull*.95)*(1.0-r.block*.54)
	r.hands.rotation=Vector3(lag.y-tilt*.34,lag.x,lean*.79+bank*dodge*.08)*steady
	r.hands.position=Vector3(lean*.39,-tilt*.39,dodge*.035)*steady
