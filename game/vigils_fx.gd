extends "res://game/effects.gd"
## Ground seals share a timer with the host's damage pulses. Local strands,
## sparks and flying pieces can finish even if a packet replaces a field.
const Spells=preload("res://game/arcana.gd")
const SEAL=preload("res://game/vigil.gdshader")
const ORBIT=Vector3.UP
var tiles={}

func _piece(parent,shape,color,offset,span):
	var v=MeshInstance3D.new()
	if not tiles.has(shape):
		var mesh
		match shape:
			"orb":
				mesh=SphereMesh.new()
				mesh.radial_segments=10
				mesh.rings=5
			"ring":
				mesh=TorusMesh.new()
				mesh.rings=28
				mesh.ring_segments=4
				mesh.inner_radius=.456
				mesh.outer_radius=.5
			"tooth": mesh=PrismMesh.new()
			"pin":
				mesh=CylinderMesh.new()
				mesh.height=1.0
				mesh.top_radius=.0
				mesh.radial_segments=5
		tiles[shape]=mesh
	v.mesh=tiles[shape]
	v.material_override=mat(color)
	v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(v)
	v.position=offset
	v.scale=span
	return v

func _flash(at,kind,radius,lifetime):
	if not prefs.o.flash: return
	var l=light(at,kind,2.45)
	l.omni_range=radius
	var tween=l.create_tween()
	tween.tween_property(l,"light_energy",0.0,lifetime)
	tween.tween_callback(l.queue_free)

func _spiral(at,kind,radius,height,turns,duration,phase=0.0,width=.032):
	var route=[]
	for i in 36:
		var u=i/35.0
		var d=lerpf(.12,radius,u) if height>=0 else lerpf(radius,.1,u)
		route.append(at+Vector3(cos(phase+u*TAU*turns)*d,absf(height)*u,sin(phase+u*TAU*turns)*d))
	ribbon(route,width,Grimoire.colors(kind),duration)

func _wings(a,b,i):
	var delta=b-a
	var side=delta.cross(ORBIT).normalized()
	if side.is_zero_approx(): side=Vector3.RIGHT
	var path=[]
	for j in 23:
		var u=j/22.0
		var wave=sin(u*PI)*(i-1.0)
		path.append(a+delta*u+side*(wave*.88+.15*sin(u*TAU+i*2.3))+ORBIT*(.44*sin(u*PI)+.14*sin(u*11+i*1.8)))
	path[22]=b
	ribbon(path,.022,Color("ffe179"),.38,i*.043)
	var carrier=Node3D.new()
	add_child(carrier)
	carrier.position=a
	if delta.slide(ORBIT).length()>.04: carrier.look_at(b)
	_piece(carrier,"orb","moths",Vector3.ZERO,Vector3(.06,.06,.15))
	for dir in [-1,1]:
		var wing=_piece(carrier,"tooth","moths",Vector3(dir*.082,.015,0),Vector3(.135,.025,.17))
		var turn=wing.create_tween().set_loops(5)
		turn.tween_property(wing,"rotation:z",dir*1.09,.027)
		turn.tween_property(wing,"rotation:z",-dir*.82,.027)
	var move=carrier.create_tween()
	move.tween_interval(i*.043)
	for j in range(1,path.size()): move.tween_property(carrier,"position",path[j],.013)
	move.tween_callback(carrier.queue_free)

func trace(ray):
	if DisplayServer.get_name()=="headless": return
	var a=ray[0]
	var b=ray[1]
	var kind=ray[2]
	if flat_far(a) and flat_far(b): return
	var d=b-a
	if d.length_squared()<.002: return
	var axis=d.normalized()
	var side=axis.cross(ORBIT).normalized()
	if side.is_zero_approx(): side=Vector3.RIGHT
	var up=side.cross(axis)
	if kind.begins_with("moths"):
		_wings(a,b,int(kind.right(1)))
		return
	if kind in Grimoire.PERSIST:
		var tint=Grimoire.colors(kind)
		var turns={"briar":1.0,"well":2.5,"watch":0.0,"starfall":-.5,"clock":1.5,"blight":-.75,"eclipse":3.25}[kind]
		for team in (2 if kind in ["eclipse","well","clock"] else 1):
			var points=[a]
			for j in range(1,19):
				var u=j/19.0
				var angle=PI*team+TAU*turns*u
				var h=sin(u*PI)
				var point=a+d*u+(side*cos(angle)+up*sin(angle))*h*.21
				if kind in ["briar","blight","watch"]: point.y+=h*.55
				if kind=="starfall": point.y+=h*2.2
				points.append(point)
			points.append(b)
			ribbon(points,.031,tint,.26)
			if kind=="blight": mote(a,b,kind,.11,.19)
		return
	match kind:
		"lance":
			ribbon([a,a+d*.88,b],.058,Color("7cbbef"),.23)
			ribbon([a,b],.021,Color("fffde6"),.34)
			for i in 4:
				var centre=a+d*(.22+i*.22)
				halo(centre,axis,"lance",.17+.043*i,.19,i*.034)
				mote(centre,centre+side*.42*(1 if i%2==0 else -1),kind,.05,.23)
		"hook":
			var n=clampi(ceili(d.length()*3.45),3,52)
			var path=[a]
			for j in range(1,n+1):
				var u=j/float(n)
				var mid=a+d*u-ORBIT*sin(PI*u)*.18
				path.append(mid)
				if mid.distance_squared_to(get_viewport().get_camera_3d().global_position)<.93: continue
				var link=_piece(self,"ring",kind,mid,Vector3(.14,.14,.28))
				link.basis=Basis(side,up,-axis).scaled_local(Vector3(.14,.14,.28))
				if j%2: link.rotate_object_local(Vector3.BACK,PI*.5)
				var retract=link.create_tween()
				retract.tween_interval(.095)
				retract.tween_property(link,"position",a,.23*u)
				retract.tween_callback(link.queue_free)
			ribbon(path,.024,Color("bdfff2"),.24)
			halo(b,axis,kind,.43,.28)
		"brand":
			for signum in [-1,1]:
				ribbon([a,a+d*.65+side*signum*.38+up*.2,b],.053,Color("fb593d"),.45)
			halo(b,axis,kind,.42,.31)
		"sentry":
			ribbon([a,a+d*.53+ORBIT*.14,b],.065,Color("ff8529"),.18)
			mote(a,b,"watch",.13,.095)
		"shard":
			mote(a,b,"glass",.105,.17)
			ribbon([a,b],.038,Color("aadaff"),.21)
		_: super.trace(ray)

func burst(kind,at):
	if DisplayServer.get_name()=="headless" or flat_far(at): return
	if kind in Grimoire.PERSIST:
		_flash(at,kind,3.2,.28)
		if kind=="starfall": halo(at,ORBIT,kind,3.0,.41)
		elif kind=="clock":
			for j in 12:
				var p=Vector3.FORWARD.rotated(ORBIT,TAU*j/12)
				ribbon([at+p*.18,at+p*3.1],.029,Color("f4d788"),.45,j*.022)
		elif kind=="watch": _spiral(at,kind,.31,1.35,2.5,.56)
		else: halo(at,ORBIT,kind,1.32,.23)
		return
	match kind:
		"thorns":
			for j in 19:
				var rad=(1.9 if j%2 else 1.12)
				var dir=Vector3.FORWARD.rotated(ORBIT,j*2.41)
				var base=at+dir*rad-ORBIT*.22
				var spike=_piece(self,"pin","briar",base,Vector3(.17,.09,.21))
				spike.rotation=Vector3(-dir.z*.57,0,dir.x*.57)
				var shoot=spike.create_tween()
				shoot.tween_property(spike,"position",base+ORBIT*.54,.12)
				shoot.parallel().tween_property(spike,"scale:y",1.6,.12)
				shoot.tween_interval(.52)
				shoot.tween_property(spike,"scale",Vector3.ONE*.012,.33)
				shoot.tween_callback(spike.queue_free)
			_spiral(at,"briar",2.0,1.12,2.3,.76)
		"peal":
			for i in 3: halo(at-ORBIT*i*.21,ORBIT,"peal",4.45-i*.21,.35+i*.05,.061*i)
			for j in 12:
				var n=Vector3.FORWARD.rotated(ORBIT,j*TAU/12)
				ribbon([at+n*.67,at+n*2.63-ORBIT*.32,at+n*4.3],.042,Color("e4ad6f"),.39)
		"glass","fracture":
			for i in 13:
				var dir=Vector3.FORWARD.rotated(ORBIT,i*TAU/13.0)
				var edge=dir*.74
				var end=at+edge+ORBIT*(.65+.2*sin(i*2.4))
				if kind=="glass":
					ribbon([at+edge-ORBIT*.52,end,end+dir.rotated(ORBIT,PI/2)*.25+ORBIT*.26],.046,Color("92ccff"),.48,i*.008)
				else: mote(end,end+edge*2+ORBIT*rng.randf_range(-.9,.94),"shard",.094,.33)
			_flash(at,"glass",3.4,.3)
		"gale":
			for i in 4: _spiral(at-ORBIT*.64,kind,.92,1.51,.77,.39+i*.062,i*PI*.5)
		"meteor":
			_flash(at,kind,6.7,.6)
			for i in 2: halo(at,ORBIT,"starfall",2.9,.32+i*.12,.056*i)
			for i in 14:
				var d=Vector3.FORWARD.rotated(ORBIT,i*2.4)
				var end=at+d*rng.randf_range(1.33,3.1)
				var h=rng.randf_range(.46,1.88)
				ribbon([at,at.lerp(end,.43)+ORBIT*h,end],.078,Color("f37328"),.28+i*.018)
				mote(at,end+ORBIT*.16,"watch",.09,.34)
			sparks(at,"metal")
		"implode":
			for i in 6: _spiral(at,"eclipse",3.3,-1.12,.41,.35+i*.035,i*TAU/6,.076)
			_flash(at,"eclipse",5.3,.45)
		"spores","sentry","shard":
			for i in (21 if kind=="spores" else 6):
				var end=at+noise_vec()*(2.1 if kind=="spores" else .51)
				end.y=at.y+rng.randf_range(.13,1.35)
				mote(at,end,kind,.049,.72 if kind=="spores" else .235)
		"tithe":
			for i in 3:
				_spiral(at-ORBIT*.47,"tithe",.86,-.78,1.23,.53,TAU*i/3,.054)
				_spiral(at,"well",.7,.52,.45,.38,TAU*i/3,.023)
		"brand":
			for i in [-1,1]:
				var v=Vector3(.42,.48*i,0)
				ribbon([at-v,at,at+v],.095,Color("ff4f2a"),.67)
			_flash(at,kind,2.6,.37)
		"thread":
			for i in 6:
				var dir=Vector3.FORWARD.rotated(ORBIT,TAU*i/6)
				var to=at+dir*3.7-ORBIT*.68
				ribbon([at+dir*.44,at+dir*1.6+ORBIT*.4,to],.025,Color("f5cc72"),.62,i*.022)
				mote(at+dir*.75,to,"thread",.047,.45)
		_: super.burst(kind,at)

func ground(field):
	if field.kind not in Grimoire.PERSIST: return super.ground(field)
	var node=Node3D.new()
	add_child(node)
	node.set_meta("surface",field.kind)
	node.set_meta("rad",field.radius)
	var ink=Grimoire.colors(field.kind)
	var ring=MeshInstance3D.new()
	ring.mesh=PlaneMesh.new()
	var rad=.92 if field.kind=="watch" else field.radius
	ring.mesh.size=Vector2.ONE*rad*2.16
	ring.material_override=ShaderMaterial.new()
	ring.material_override.shader=SEAL
	ring.material_override.set_shader_parameter("rite",Grimoire.PERSIST.find(field.kind))
	ring.material_override.set_shader_parameter("ink",ink)
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	node.set_meta("dial",ring)
	var lamp=OmniLight3D.new()
	node.add_child(lamp)
	lamp.position=ORBIT*.82
	lamp.light_color=ink
	lamp.omni_range=3.77 if field.kind!="watch" else 6.4
	node.set_meta("lamp",lamp)
	var body=Node3D.new()
	node.add_child(body)
	node.set_meta("figure",body)
	match field.kind:
		"watch":
			flame(body,ORBIT*.22,.68,1.18)
			_piece(body,"orb","watch",Vector3.ZERO,Vector3(.25,.23,.26))
			for n in 3:
				var band=_piece(body,"ring","peal",Vector3.ZERO,Vector3.ONE*(.52+.08*n))
				band.rotation=Vector3(.77*n,n*1.02,.84*n)
		"starfall":
			_piece(body,"orb","peal",Vector3.ZERO,Vector3.ONE*.56)
			flame(body,ORBIT*.44,1.05,1.9)
			for n in 8:
				var rock=_piece(body,"pin","meteor",Vector3.FORWARD.rotated(ORBIT,n*2.35)*.25,Vector3(.17,.79,.18))
				rock.rotation.x=.6
		"eclipse":
			var heart=_piece(body,"orb","shadow",Vector3.ZERO,Vector3.ONE*.73)
			heart.material_override=mat("shadow").duplicate()
			heart.material_override.albedo_color=Color("100d19")
			for i in 3:
				var hoop=_piece(body,"ring","eclipse",Vector3.ZERO,Vector3.ONE*(.83+.11*i))
				hoop.rotation=Vector3(.32*i,i*2.1,1.2)
		"briar":
			for i in 14:
				var dir=Vector3.FORWARD.rotated(ORBIT,TAU*i/14)
				_piece(body,"pin","briar",dir*1.35,Vector3(.061,.42,.061)).rotation.z=dir.x*.42
		"blight":
			for i in 7:
				var d=Vector3.FORWARD.rotated(ORBIT,i*2.4)
				_piece(body,"orb","blight",d*.24+ORBIT*(.23+.1*sin(i)),Vector3(.24,.26,.21))
		"well","clock":
			for i in 9:
				var dir=Vector3.FORWARD.rotated(ORBIT,TAU*i/9)
				_piece(body,"orb",field.kind,dir*.44,Vector3(.057,.085,.057))
	return node

func vigil_tick(node,f,t):
	var age=Spells.FIELDS[f.kind][0]-f.life
	var life=clampf(f.life/Spells.FIELDS[f.kind][0],0,1)
	var dial=node.get_meta("dial")
	dial.material_override.set_shader_parameter("age",age)
	dial.material_override.set_shader_parameter("life",life)
	var figure=node.get_meta("figure")
	var lamp=node.get_meta("lamp")
	lamp.light_energy=.64+.09*cos(age*3.7)
	figure.rotation.y=t*.83
	if f.kind in ["starfall","eclipse"]: node.scale=Vector3.ONE
	match f.kind:
		"starfall":
			figure.position.y=.1+3.55*sqrt(life)
			figure.rotation.y=t*7
			lamp.position=figure.position
			lamp.light_energy=2.2-life*1.21
		"watch":
			figure.position.y=1.59+sin(t*3.4)*.163
			figure.rotation.z=.26*cos(t*2)
			lamp.position=figure.position
			lamp.light_energy=1.55+.24*sin(t*12.42)
		"eclipse":
			figure.position.y=1.16
			figure.rotation.z=t*2.7
			figure.scale=Vector3.ONE*clampf(3.0*life,.06,1.03)
		"briar":
			figure.rotation.y=age*.042
			figure.position.y=.08*sin(t*2.6)
		"blight":
			for v in figure.get_children():
				var phi=v.get_index()*2.4
				var wave=sin(t*2.44+phi)
				v.position.y=.28+wave*.086
				v.scale=Vector3.ONE*(.18+.065*wave)
				if f.get("bloom",false):
					v.position=Vector3.FORWARD.rotated(ORBIT,phi)*f.radius*.58+ORBIT*(.65+.6*wave)
					v.scale*=.47
		"well","clock":
			for v in figure.get_children():
				var phi=v.get_index()*TAU/9
				var phase=fmod(t*.75+phi,.99)
				if f.kind=="well":
					v.position=Vector3.FORWARD.rotated(ORBIT,phi)*(.04+phase*.87)+ORBIT*sin(phase*PI)*.86
				else: v.position=Vector3.FORWARD.rotated(ORBIT,phi)*f.radius*.85+ORBIT*(.33+.16*sin(t+phi))
