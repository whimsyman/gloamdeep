extends Node3D
## Local, short-lived visuals. The host replicates world positions and times only.
const Grimoire=preload("res://game/grimoire.gd")
const COLORS={
	"shard":"badbed","fracture":"9bbfff","thorns":"94d07a","meteor":"ff7325","implode":"b283e8","spores":"bdde64","sentry":"ffb657",
	"venom":"97cd52",
	"seal":"ed3d24","fire":"ff772c","frost":"9edcfa","ice":"88bbd0","thunder":"d5b6ff","shock":"caa0fd",
	"drain":"df3654","shadow":"9879cd","heal":"ccdf8b","bolt":"78e7cf","staff":"c9a9df",
	"bow":"e9d4a6","steam":"b9c8bf","blood":"91211e","sever":"8b161c","bone":"dad0b1",
	"metal":"ffe18c","stone":"f4b470","wood":"9f7045","shatter":"ae7853","splash":"93c7d6","water":"5fb4e8"
}
var fields=[]
var rng=RandomNumberGenerator.new()
var prefs
var cache={}
var flames=ShaderMaterial.new()

func _ready():
	flames.shader=preload("res://game/flame.gdshader")
	rng.randomize()


func mat(kind,lit=false):
	var key=kind+str(lit)
	if key in cache: return cache[key]
	var m=StandardMaterial3D.new()
	cache[key]=m
	m.albedo_color=Color(COLORS.get(kind,Grimoire.COLORS.get(kind,"d6d09f")))
	if not lit: m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func light(at,kind,power):
	var l=OmniLight3D.new()
	add_child(l)
	l.position=at
	l.light_color=Color(COLORS.get(kind,Grimoire.COLORS.get(kind,"ffb563")))
	l.light_energy=power
	l.omni_range=4.5
	return l

func burst(kind,at):
	if DisplayServer.get_name()=="headless" or flat_far(at): return
	if kind in ["blood","sever"] and not prefs.o.gore: return
	var broken=kind.begins_with("break_")
	kind=kind.trim_prefix("break_")
	if broken:
		debris_cloud(kind,at)
		if kind=="wood": burst("wood",at+Vector3.UP*.33)
	if kind in ["heal","shadow","seal"]:
		invocation(kind,at)
		if kind!="seal" and get_viewport().get_camera_3d().global_position.distance_squared_to(at)<1.7: return
	if kind in ["metal","stone","shatter","thunder","seal"]: sparks(at,kind)
	var emitter=CPUParticles3D.new()
	var shard
	var spark=kind in ["metal","stone","thunder"]
	var debris=kind in ["bone","sever","wood","shatter"]
	var rise=kind in ["fire","heal","steam","shadow"]
	var flash=kind in ["metal","fire","bolt","thunder","frost","heal","shadow","drain"]
	if kind in ["blood","drain","fire","heal","shadow","frost","splash","venom"]:
		shard=PrismMesh.new()
		shard.size=Vector3(.035,.168 if kind=="frost" else .053,.036)
	else:
		shard=BoxMesh.new()
		shard.size=Vector3(.011,.08,.007) if spark else (Vector3(.062,.16 if kind=="wood" else .097,.031) if debris else Vector3(.034,.038,.032))
	shard.material=mat(kind,debris or kind=="blood")
	emitter.mesh=shard
	emitter.amount=31 if flash or debris else 16
	emitter.one_shot=true
	emitter.lifetime=.88 if rise else (.64 if debris else .39)
	emitter.explosiveness=.52 if rise else .99
	emitter.direction=Vector3.UP
	emitter.spread=38.0 if rise else 86.0
	emitter.initial_velocity_min=.85
	emitter.initial_velocity_max=5.1 if spark else (3.6 if broken else 2.8)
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
	return not cam or at.distance_squared_to(cam.global_position)>1300

# Batch an entire crooked path as a single camera-facing strip. The
# branches share the same lifetime but have different taper and afterimages.
func ribbon(points,width,tint,life,delay=0.0):
	if points.size()<2: return
	var cam=get_viewport().get_camera_3d()
	if not cam: return
	var node=MeshInstance3D.new()
	var tris=ImmediateMesh.new()
	tris.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in points.size():
		var here=points[i]
		var delta=points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		var side=delta.cross(cam.global_position-here).normalized()*width
		# Narrow a strand as it crosses the camera near plane. This
		# prevents the first centimetres of a trail occluding the reticle.
		side*=minf(1.0,cam.global_position.distance_to(here)*.51)
		side*=lerpf(1.0,.16,float(i)/points.size())
		tris.surface_add_vertex(here-side)
		tris.surface_add_vertex(here+side)
	tris.surface_end()
	node.mesh=tris
	var paint=StandardMaterial3D.new()
	paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode=BaseMaterial3D.CULL_DISABLED
	paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	paint.albedo_color=tint
	node.material_override=paint
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible=delay==0
	add_child(node)
	var tw=node.create_tween()
	if delay>0:
		tw.tween_interval(delay)
		tw.tween_callback(node.show)
	tw.tween_property(paint,"albedo_color:a",0.0,life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(node.queue_free)

func noise_vec():
	return Vector3(rng.randf_range(-1,1),rng.randf_range(-1,1),rng.randf_range(-1,1))

func sparks(at,kind):
	var n=12 if kind=="metal" else 7
	for i in n:
		var velocity=noise_vec().normalized()*rng.randf_range(.26,.75)+Vector3.UP*.15
		var end=at+velocity
		var tint=Color("ffb24e") if i%3 else Color("ffed99")
		if kind=="thunder": tint=Color("ced9ff")
		if kind=="seal": tint=Color("ff5627")
		ribbon([at+velocity*.15,at+velocity*.64,end-Vector3.UP*.064],.011,tint,rng.randf_range(.08,.23))

func debris_cloud(kind,at):
	var mesh=BoxMesh.new()
	mesh.size=Vector3(.058,.28 if kind=="wood" else .114,.055)
	mesh.material=mat(kind,true)
	var parts=CPUParticles3D.new()
	parts.mesh=mesh
	parts.one_shot=true
	parts.lifetime=.88
	parts.emission_shape=CPUParticles3D.EMISSION_SHAPE_SPHERE
	parts.emission_sphere_radius=.27
	parts.amount=22
	parts.explosiveness=.98
	parts.direction=Vector3.UP
	parts.spread=85
	parts.initial_velocity_min=1.3
	parts.initial_velocity_max=3.86
	parts.angular_velocity_min=-530.0
	parts.angular_velocity_max=530.0
	parts.scale_amount_min=.5
	parts.scale_amount_max=1.68
	parts.gravity=Vector3.DOWN*11.3
	add_child(parts)
	parts.position=at
	parts.finished.connect(parts.queue_free)
	parts.restart()

func bolt(a,b,depth=1,delay=.0):
	var dist=a.distance_to(b)
	var n=clampi(int(dist*4.2),7,42)
	var pts=[a]
	for i in range(1,n):
		var progress=float(i)/n
		var pt=a.lerp(b,progress)+noise_vec()*minf(.37,dist*.07)*sin(progress*PI)
		pts.append(pt)
		if depth and i%6==3:
			var tip=pt+noise_vec()*1.02+(b-a)*.12
			bolt(pt,tip,0,delay)
	pts.append(b)
	var w=.016 if depth else .008
	ribbon(pts,w*4.4,Color(.44,.27,.98,.23),.26,delay)
	ribbon(pts,w,Color(.75,.88,1.,1.),.21,delay)

func stream(a,b,kind,offset,width=1.0):
	var dir=a.direction_to(b)
	var side=dir.cross(Vector3.UP).normalized()
	var up=dir.cross(side)
	var points=[]
	for i in 35:
		var f=i/34.
		var theta=offset+f*TAU*(1.7 if kind=="drain" else 2.8)
		var radius=sin(PI*f)*(.25 if kind=="drain" else .128)
		points.append(a.lerp(b,f)+(side*cos(theta)+up*sin(theta))*radius)
	var c=Color(COLORS.get(kind,Grimoire.COLORS.get(kind,"d6d09f")))
	ribbon(points,.023*width,c,.49 if kind=="drain" else .24)
	ribbon(points,.065*width,Color(c,.25),.36)

func trace(ray):
	if DisplayServer.get_name()=="headless": return
	var a=ray[0]
	var b=ray[1]
	if flat_far(a) and flat_far(b): return
	var kind=ray[2]
	if a.distance_squared_to(b)<.001: return
	var dir=a.direction_to(b)
	match kind:
		"thunder":
			bolt(a,b)
			bolt(a,b,1,.087)
			if prefs.o.flash: bolt(a,b,1,.155)
			for j in 3: bolt(b,b+noise_vec()*1.25,0,.065)
		"drain":
			for i in 3: stream(b,a,kind,i*TAU/3)
			for i in 13:
				mote(b+noise_vec()*.27,a+noise_vec()*.07,kind,.049,.23+i*.025)
			burst("drain",a)
		"fire":
			var fireball=flame(self,a,1.05,1.18)
			var tw=fireball.create_tween()
			tw.tween_property(fireball,"position",b,.16)
			tw.tween_property(fireball,"scale",Vector3.ONE*1.75,.072)
			tw.tween_property(fireball,"scale",Vector3.ONE*.03,.23)
			tw.tween_callback(fireball.queue_free)
			for i in 14:
				mote(a+noise_vec()*.132,b+noise_vec()*.31,"fire",.056,.11+i*.008)
			ribbon([a,b],.074,Color("ff734b9f"),.14)
		"frost":
			for i in 9:
				var scatter=noise_vec()*.37
				mote(a+scatter*.55,b+scatter,kind,.069,.16+.014*i)
			for i in 5:
				var end=b+noise_vec()*.61
				shard(b,end,.18,.62)
			stream(a,b,kind,.2,.72)
		"water":
			stream(a,b,"water",rng.randf()*TAU,1.28)
			ribbon([a,b],.065,Color("b8ebffd3"),.14)
			for i in 5:
				mote(a,b+noise_vec()*.3,"splash",.048,.10+.018*i)
			burst("splash",b)
			return
		"venom":
			mote(a,b,kind,.024,clampf(a.distance_to(b)/49.,.058,.29))
			ribbon([a,b],.025,Color("94d3428f"),.18)
		"bow":
			mote(a,b,kind,.016,clampf(a.distance_to(b)/49.,.058,.29))
		_:
			for i in 2: stream(a,b,kind,i*PI)
			for i in 3:
				halo(a.lerp(b,.13+i*.32),dir,kind,.36+i*.09,.26,.035*i)
			mote(a,b,kind,.106,.14)
	if kind!="bow": burst(kind,b)

func mote(a,b,kind,size,duration):
	var v=MeshInstance3D.new()
	v.mesh=PrismMesh.new()
	v.mesh.size=Vector3(size,size,.46 if kind in ["bow","frost","venom"] else size*1.5)
	v.material_override=mat(kind)
	add_child(v)
	v.position=a
	if (a-b).slide(Vector3.UP).length_squared()>.0001: v.look_at(b)
	var tween=v.create_tween()
	tween.tween_property(v,"position",b,duration)
	tween.tween_callback(v.queue_free)

func halo(at,dir,kind,radius,duration,delay=.0):
	var v=MeshInstance3D.new()
	v.mesh=TorusMesh.new()
	v.mesh.rings=44
	v.mesh.ring_segments=4
	v.mesh.outer_radius=radius
	v.mesh.inner_radius=radius*.963
	v.material_override=mat(kind)
	add_child(v)
	v.position=at
	v.quaternion=Quaternion(Vector3.UP,dir.normalized())
	v.scale=Vector3.ONE*.002
	var tw=v.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(v,"scale",Vector3.ONE,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(v.queue_free)

func invocation(kind,at):
	var healing=kind=="heal"
	var seal=kind=="seal"
	# The helix surrounds the caster, visible from both sides of the ritual.
	var base=at-Vector3.UP*(.62 if healing else (.05 if seal else .45))
	var h=2.36 if not seal else 1.45
	var self_cast=not seal and get_viewport().get_camera_3d().global_position.distance_squared_to(at)<1.7
	if self_cast and prefs.o.flash:
		var l=light(at,kind,1.16)
		var pulse=l.create_tween()
		pulse.tween_property(l,"light_energy",0.0,.73)
		pulse.tween_callback(l.queue_free)
	for j in 3 if not seal else 1:
		halo(base+Vector3.UP*(j*.21),Vector3.UP,kind,1.48 if seal else .98,.48,.097*j)
	for k in 12:
		var pts=[]
		for i in 14:
			var t=i/13.
			var theta=k*TAU/12.+(t*1.45 if healing else -t*2.87)
			var radius=1.48 if seal else (1.1+.36*sin(t*PI) if healing else 1.06+.63*t)
			var delta=Vector3(sin(theta)*radius,h*t,cos(theta)*radius)
			if seal: delta*=Vector3(1.0-t*.35,1.,1.0-t*.35)
			pts.append(base+delta)
		var c=Color("ffdc87") if healing and k%2 else Color(COLORS[kind])
		if self_cast: c.a=.33
		ribbon(pts,.011 if healing else .019,c,.61,.033*k)
		if seal:
			mote(pts[0],pts[-1],"fire",.09,.4)
		elif healing:
			for j in 4:
				var origin=pts[0]+noise_vec()*.2
				mote(origin,origin+Vector3.UP*(1.8+.25*j),kind,.016 if self_cast else .048,.57+k*.04+j*.055)
		else:
			for j in 3:
				var end=pts[0]+noise_vec()*.19
				mote(end+Vector3.UP*(2.+j*.37),end,kind,.028 if self_cast else .081,.51+k*.036+j*.045)

func shard(a,b,width,duration):
	if a.distance_squared_to(b)<.0001: return
	var v=MeshInstance3D.new()
	v.mesh=CylinderMesh.new()
	v.mesh.radial_segments=5
	v.mesh.rings=1
	v.mesh.top_radius=.008
	v.mesh.bottom_radius=width
	v.mesh.height=a.distance_to(b)
	v.material_override=mat("ice",true)
	add_child(v)
	v.position=(a+b)*.5
	v.quaternion=Quaternion(Vector3.UP,a.direction_to(b))
	v.scale=Vector3.ONE*.003
	var tw=v.create_tween()
	tw.tween_property(v,"scale",Vector3.ONE,.128)
	tw.tween_property(v,"scale",Vector3.ONE*.01,duration)
	tw.tween_callback(v.queue_free)

func flame(parent,at,width,height):
	var v=MeshInstance3D.new()
	v.mesh=QuadMesh.new()
	v.mesh.size=Vector2(width,height)
	v.material_override=flames
	v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.extra_cull_margin=.7
	parent.add_child(v)
	v.position=at
	return v

func ground(field):
	if field.kind=="icewall": return icewall_node(field)
	var node=Node3D.new()
	node.position=field.pos+Vector3.UP*.034
	node.set_meta("surface",field.kind)
	node.set_meta("rad",field.radius)
	add_child(node)
	var rad=field.radius
	var patch=MeshInstance3D.new()
	patch.mesh=PlaneMesh.new()
	patch.mesh.size=Vector2.ONE*rad*2.16
	patch.material_override=ShaderMaterial.new()
	patch.material_override.shader=preload("res://game/ground.gdshader")
	patch.material_override.set_shader_parameter("element",["fire","ice","shock"].find(field.kind))
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(patch)
	if field.kind=="fire":
		for i in 20:
			var d=sqrt((i+.3)/20)
			var h=rng.randf_range(.87,1.5)*(1.-.32*d)
			flame(node,Vector3(sin(i*2.4)*d*rad*.89,h*.48,cos(i*2.4)*d*rad*.89),h*1.13,h)
		var embers=CPUParticles3D.new()
		node.add_child(embers)
		embers.mesh=BoxMesh.new()
		embers.mesh.size=Vector3(.018,.054,.018)
		embers.mesh.material=mat("metal")
		embers.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
		embers.emission_box_extents=Vector3(rad*.68,.03,rad*.68)
		embers.amount=34
		embers.lifetime=1.23
		embers.direction=Vector3.UP
		embers.gravity=Vector3(.19,.38,.0)
		embers.initial_velocity_min=.63
		embers.initial_velocity_max=1.32
		embers.angular_velocity_max=290
		embers.emitting=true
	if field.kind!="ice":
		var glow=light(field.pos+Vector3.UP*.76,field.kind,1.7)
		glow.reparent(node)
		glow.name="Glow"
	return node

func icewall_node(field):
	var node=Node3D.new()
	node.position=field.pos
	node.set_meta("surface",field.kind)
	node.set_meta("rad",field.radius)
	add_child(node)
	var m=StandardMaterial3D.new()
	m.albedo_color=Color(.62,.86,1.0,.64)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness=.12
	m.emission_enabled=true
	m.emission=Color(.3,.6,.9)
	m.emission_energy_multiplier=.45
	for i in 5:
		var b=MeshInstance3D.new()
		b.mesh=BoxMesh.new()
		var tall=1.5+.5*sin(i*2.1)
		b.mesh.size=Vector3(.85,tall,.85)
		b.material_override=m
		var ang=i*TAU/5.0
		b.position=Vector3(cos(ang),0,sin(ang))*field.radius*.62+Vector3.UP*tall*.5
		b.rotation=Vector3(0,ang+.4,0)
		node.add_child(b)
	return node

func update(list,t):
	if DisplayServer.get_name()=="headless": return
	while fields.size()>list.size(): fields.pop_back().queue_free()
	for i in list.size():
		var f=list[i]
		if i==fields.size(): fields.append(ground(f))
		if fields[i].get_meta("surface")!=f.kind or fields[i].get_meta("rad")!=f.radius:
			fields[i].queue_free()
			fields[i]=ground(f)
		var node=fields[i]
		node.visible=not flat_far(f.pos)
		if not node.visible: continue
		node.position=f.pos+Vector3.UP*.038
		node.scale=Vector3.ONE*clampf(f.life*2,.001,1)
		if f.kind in Grimoire.PERSIST:
			vigil_tick(node,f,t)
			continue
		if f.kind in ["ice","icewall"]: continue
		node.get_node("Glow").light_energy=(1.84+.18*sin(t*16.74)+.13*sin(t*26.7))*node.scale.x
		if f.kind=="shock" and t>=node.get_meta("arc_time",0.0):
			node.set_meta("arc_time",t+.159)
			var start=node.position+Vector3.UP*.08
			var end=start+noise_vec().slide(Vector3.UP).normalized()*f.radius*.86
			bolt(start,end,1)

func vigil_tick(_node,_f,_t):
	pass
