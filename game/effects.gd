extends Node3D
## Local, short-lived visuals. The host replicates world positions and times only.
const COLORS={
	"fire":"ff772c","frost":"9edcfa","ice":"88bbd0","thunder":"d5b6ff","shock":"caa0fd",
	"drain":"df3654","shadow":"9879cd","heal":"ccdf8b","bolt":"78e7cf","staff":"c9a9df",
	"bow":"e9d4a6","steam":"b9c8bf","blood":"91211e","sever":"8b161c","bone":"dad0b1",
	"metal":"ffe18c","stone":"f4b470","wood":"9f7045","shatter":"ae7853","splash":"93c7d6"
}
var fields=[]
var rng=RandomNumberGenerator.new()
var prefs

func mat(kind,lit=false):
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(COLORS.get(kind,"d6d09f"))
	if not lit: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func light(at,kind,power):
	var l=OmniLight3D.new()
	add_child(l)
	l.position=at
	l.light_color=Color(COLORS.get(kind,"ffb563"))
	l.light_energy=power
	l.omni_range=4.5
	return l

func burst(kind,at):
	if DisplayServer.get_name()=="headless" or flat_far(at): return
	if kind in ["blood","sever"] and not prefs.o.gore: return
	var emitter=CPUParticles3D.new()
	var shard=BoxMesh.new()
	var spark=kind in ["metal","stone","thunder"]
	var debris=kind in ["bone","sever","wood","shatter"]
	var rise=kind in ["fire","heal","steam","shadow"]
	var flash=kind in ["metal","fire","bolt","thunder","frost","heal","shadow","drain"]
	shard.size=Vector3(.017,.11,.013) if spark else (Vector3(.07,.13,.049) if debris else Vector3(.036,.042,.035))
	shard.material=mat(kind,debris or kind=="blood")
	emitter.mesh=shard
	emitter.amount=31 if flash or debris else 16
	emitter.one_shot=true
	emitter.lifetime=.88 if rise else (.64 if debris else .39)
	emitter.explosiveness=.52 if rise else .99
	emitter.direction=Vector3.UP
	emitter.spread=38.0 if rise else 86.0
	emitter.initial_velocity_min=.85
	emitter.initial_velocity_max=4.1 if spark else 2.8
	emitter.gravity=Vector3.UP*(.6 if rise else -10.5)
	emitter.angular_velocity_max=420.0
	emitter.scale_amount_min=.45
	emitter.scale_amount_max=1.55
	var fade=Curve.new()
	fade.add_point(Vector2(0,1))
	fade.add_point(Vector2(.66,.8))
	fade.add_point(Vector2(1,0))
	emitter.scale_amount_curve=fade
	add_child(emitter)
	emitter.position=at
	emitter.finished.connect(emitter.queue_free)
	emitter.restart()
	if flash and prefs.o.flash:
		var l=light(at,kind,1.35 if spark else 2.4)
		var fade_light=l.create_tween()
		fade_light.tween_property(l,"light_energy",0.0,.23)
		fade_light.tween_callback(l.queue_free)

func flat_far(at):
	var cam=get_viewport().get_camera_3d()
	return cam and at.distance_squared_to(cam.global_position)>1300

func beam(a,b,kind,radius):
	if a.distance_squared_to(b)<.0001: return
	var v=MeshInstance3D.new()
	v.mesh=BoxMesh.new()
	v.mesh.size=Vector3(radius,radius,a.distance_to(b))
	v.material_override=mat(kind)
	add_child(v)
	v.position=(a+b)*.5
	v.look_at(b,Vector3.RIGHT if absf(a.direction_to(b).y)>.975 else Vector3.UP)
	var tween=v.create_tween()
	tween.tween_property(v,"scale",Vector3(.025,.025,1),.14 if kind!="drain" else .36)
	tween.tween_callback(v.queue_free)

func trace(ray):
	if DisplayServer.get_name()=="headless": return
	var a=ray[0]
	var b=ray[1]
	var kind=ray[2]
	if kind=="thunder":
		var prev=a
		for i in range(1,12):
			var to=a.lerp(b,i/11.0)
			if i<11: to+=Vector3(rng.randf_range(-.17,.17),rng.randf_range(-.27,.27),rng.randf_range(-.17,.17))
			beam(prev,to,kind,.056)
			if i%4==1: beam(to,to+Vector3(.49,-.28,.35),kind,.018)
			prev=to
	elif kind=="drain":
		beam(a,b,kind,.035)
		for i in 6: mote(b.lerp(a,i*.12),a,kind,.061,.33)
	else:
		var bow=kind=="bow"
		if bow: beam(a,b,kind,.009)
		else:
			for i in 5:
				mote(a.lerp(b,i*.13),b,kind,.045+i*.014,.16-i*.017)
		mote(a,b,kind,.024 if bow else .12,.1)
	if kind!="bow": burst(kind,b)

func mote(a,b,kind,size,duration):
	var v=MeshInstance3D.new()
	v.mesh=BoxMesh.new()
	v.mesh.size=Vector3(size,size,3*size if kind=="frost" else (.42 if kind=="bow" else size))
	v.material_override=mat(kind)
	add_child(v)
	v.position=a
	if (a-b).slide(Vector3.UP).length_squared()>.0001: v.look_at(b)
	var tween=v.create_tween()
	tween.tween_property(v,"position",b,duration)
	tween.tween_callback(v.queue_free)

func ground(field):
	var node=Node3D.new()
	node.position=field.pos+Vector3.UP*.045
	node.set_meta("surface",field.kind)
	add_child(node)
	var rad=field.radius
	var ice=field.kind=="ice"
	var material=mat(field.kind,ice)
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a=.5 if ice else .72
	for i in 26:
		var gem=MeshInstance3D.new()
		var shape=BoxMesh.new()
		shape.size=Vector3(rad*.22,.037,rad*.41) if ice else Vector3(.08,.34,.09)
		gem.mesh=shape
		gem.material_override=material
		var r=rad*sqrt((i+.25)/26)
		gem.position=Vector3(sin(i*2.4)*r,.01,cos(i*2.4)*r)
		gem.rotation.y=i*3.6
		node.add_child(gem)
	var rim=MeshInstance3D.new()
	rim.mesh=TorusMesh.new()
	rim.mesh.inner_radius=rad*.975
	rim.mesh.outer_radius=rad
	rim.mesh.rings=32
	rim.mesh.ring_segments=4
	rim.material_override=material
	node.add_child(rim)
	if not ice:
		var l=light(field.pos+Vector3.UP*.76,field.kind,1.7)
		l.reparent(node)
	return node

func update(list,t):
	if DisplayServer.get_name()=="headless": return
	while fields.size()>list.size(): fields.pop_back().queue_free()
	for i in list.size():
		var f=list[i]
		if i==fields.size(): fields.append(ground(f))
		if fields[i].get_meta("surface")!=f.kind:
			fields[i].queue_free()
			fields[i]=ground(f)
		var node=fields[i]
		node.visible=not flat_far(f.pos)
		if not node.visible: continue
		node.position=f.pos+Vector3.UP*.045
		node.scale=Vector3.ONE*clampf(f.life*2,.001,1)
		if f.kind=="ice": continue
		for j in 26:
			var v=node.get_child(j)
			var pulse=.5+.45*sin(t*9.3+j*2.6)
			v.position.y=.06+pulse*.39
			v.scale=Vector3(.35+pulse,.2+pulse*1.8,.35+pulse)
			v.rotation.z=sin(j+t*2)*.27
