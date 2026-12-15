extends "res://game/replication.gd"
var effects
var in_air=false
func start(game,snapshot={}):
	app=game
	p=app.pref
	online=not app.room.code.is_empty()
	host=not online or app.room.is_host
	me=app.room.my_id if online else "solo"
	difficulty=p.o.difficulty
	friendly=p.o.friendly
	if snapshot.is_empty():
		run_seed = app.seed_value if app.seed_value!=0 else randi_range(1,2147483646)
		if online:
			for id in app.party: actors[id]=R.create(app.party[id])
		else:
			actors[me]=R.create(p.o,app.loops)
	else:
		unpack(snapshot)
		seen=snapshot.get("seen",{})
	for a in actors.values(): R.upgrade(a)
	h=actors[me]
	build_floor(snapshot.is_empty())
	app.audio.score(true)
	app.show_page("play")
	if snapshot.is_empty() and not online:
		app.save_run()
		if p.o.stories: app.show_page("chapter")

func build_floor(fresh):
	if world:
		remove_child(world)
		world.queue_free()
	markers.clear()
	world=preload("res://world/town.gd").new() if town else preload("res://world/dungeon.gd").new()
	add_child(world)
	world.build(run_seed,depth)
	app.audio.ambient(world.region)
	effects=preload("res://game/effects.gd").new()
	effects.prefs=p
	world.add_child(effects)
	transition=false
	view_mobs.clear()
	view_objects.clear()
	view_players.clear()
	hands=null
	wield=""
	look_y=0.0 if fresh else h.get("pitch",0.0)
	if fresh:
		seen.clear()
		var n=0
		for a in actors.values():
			a.pos=world.spawn+Vector3([0,-1.1,1.1,0][n],0,1 if n==3 else 0)
			n+=1
			a.yaw=world.yaw
			a.pitch=0.0
			a.hp=minf(R.hp(a),maxf(a.hp,R.hp(a)*.3)+12)
			a.mp=float(R.mp(a))
			if not town: a.quest=0
			a.mapped=town
			a.guard=false
			a.cd=0.0
			a.hurt=0.0
		pop()
	if feature_states.size()!=world.features.size():
		var previous=feature_states
		feature_states=[]
		for i in world.features.size():
			var f=world.features[i]
			feature_states.append(previous[i] if i<previous.size() and f.kind!="torch" else f.hp)
	world.update_features(feature_states,0.0)
	for actor in actors.values():
		actor.pos.y=world.floor_y(actor.pos)
	for o in objects: o.pos.y=world.floor_y(o.pos)
	for m in mobs: m.pos.y=world.floor_y(m.pos)
	body=CharacterBody3D.new()
	body.floor_snap_length=.28
	body.floor_max_angle=deg_to_rad(46)
	world.add_child(body)
	body.position=h.pos
	body.rotation.y=h.yaw
	var c=CollisionShape3D.new()
	c.shape=CapsuleShape3D.new()
	c.shape.radius=.32
	c.shape.height=1.78
	body.add_child(c)
	c.position.y=.89
	cam=Camera3D.new()
	body.add_child(cam)
	cam.position.y=1.45
	cam.near=.03
	cam.current=true
	torch=OmniLight3D.new()
	cam.add_child(torch)
	torch.position=Vector3(-.23,.08,-.15)
	torch.light_color=Color("ffbf78")
	torch.omni_range=7.4 if h.race==1 else 4.5
	for m in mobs:
		var node=app.models.make(m.kind,m.get("variant",0))
		if m.get("elite",false): node.scale*=1.12
		world.add_child(node)
		node.position=m.pos
		view_mobs.append(node)
	for o in objects: add_prop(o)
	equip()
	explore()
	app.hud.title_time=3.8
	app.audio.play("bell",.6)
	app.hud.messages.clear()
	app.hud.hits.clear()
	app.hud.ping_t=0.0

func equip():
	var slot = R.WEAPONS[h.wpn]
	var tier = Catalog.item(h.worn.weapon).tier if "weapon" in h.worn else h.gear[h.wpn]
	var signature=str(hash([slot,tier,h.worn,h.light,h.spell,h.palette,h.face,h.race]))
	if wield==signature: return
	wield=signature
	if hands: hands.queue_free()
	hands=app.models.hands(slot,clampi(tier-1,0,5),app.loot.model(Catalog.item(h.worn.weapon)) if "weapon" in h.worn else null,R.appearance(h))
	cam.add_child(hands)

func add_prop(o):
	var v
	if o.kind=="drop":
		v=app.loot.model(Catalog.item(o.item))
		v.scale*=.48
	elif o.kind=="pedlar": v=app.models.hero("ratkin","rogue")
	elif o.kind=="herbalist": v=app.models.hero("ashen","alchemist")
	elif o.kind=="smith": v=app.models.hero("dwarf","barbarian")
	elif o.kind=="healer": v=app.models.hero("human","cleric")
	elif o.kind=="scholar": v=app.models.hero("elf","wizard")
	else: v=app.models.make({"rest":"shrine","stash":"chest","echo":"shrine"}.get(o.kind,o.kind))
	world.add_child(v)
	v.position=o.pos
	if o.kind=="echo":
		var bell=app.loot.model(Catalog.item(52+60*((depth-1)/4)))
		v.add_child(bell)
		bell.name="MemoryBell"
		bell.position.y=2.07
		bell.scale*=.46
		var glow=OmniLight3D.new()
		v.add_child(glow)
		glow.light_color=Color("e8af5b")
		glow.omni_range=5.3
		glow.position.y=2.4
		glow.light_energy=2.35
	if town:
		if o.kind in ["merchant","smith"]: v.rotation.y=PI*.5
		if o.kind in ["healer","scholar"]: v.rotation.y=-PI*.5
	elif o.kind=="merchant": v.rotation.y=-1.95
	view_objects.append(v)

func action(cmd,i=0):
	if host:
		act(me,cmd,i)
	else: send_input(cmd,i)
	if host and app.screen in ["pack","hero","skills","shop","relics","vault","chest","outfit"]: app.menu.refresh_later()

func local_event(text,sound,extra):
	if text!="": app.hud.tell(text)
	if sound!="":
		if extra.has("at"): app.audio.play_at(sound,extra.at)
		else: app.audio.play(sound)
	if extra.has("fx"): effects.burst(extra.fx,extra.at)
	if extra.has("hit"):
		app.hud.damage(extra.hit,extra.amount,extra.crit)
	if extra.get("hurt",false): shake=1.0
	if extra.has("ray"): effects.trace(extra.ray)
	if extra.has("burst"): effects.burst("bone" if extra.kind in ["skeleton","boneking"] else "sever",extra.burst+Vector3.UP*.9)
	if extra.has("ping"):
		app.hud.ping=extra.ping
		app.hud.ping_t=8.0
	if extra.has("finish"):
		transition=true
		app.finish.call_deferred(extra.finish)
	if extra.has("chest"): app.menu.chest_idx=extra.chest
	if extra.has("page"): app.show_page.call_deferred(extra.page)

func explore():
	if h.mapped:
		seen=world.cells
		return
	var cell=world.cell(body.position)
	for x in range(-4,5):
		for z in range(-4,5):
			var pt=cell+Vector2i(x,z)
			if not seen.has(pt) and world.cells.has(pt) and world.clear(body.position,world.center(pt)):
				seen[pt]=true

func move_stats(id,from,to):
	var a=actors[id]
	var meters=flat(from,to)
	if meters>.0001:
		grow(id,6,meters*.16)
		if a.sneak: grow(id,7,meters*.1)

func look(rel):
	var factor=.00036+.000037*p.o.sensitivity
	body.rotation.y-=rel.x*factor
	look_y=clampf(look_y-rel.y*factor*(-1 if p.o.invert else 1),-1.45,1.45)
	h.yaw=body.rotation.y
	h.pitch=look_y

func press(cmd):
	match cmd:
		"Loadout": app.show_page("relics")
		"Sprint": sprint_on=not sprint_on
		"Jump":
			if body.is_on_floor() and h.st>=5:
				body.velocity.y=5.25
				app.audio.play("jump",.65)
		"Attack","Cast": attempt(cmd)
		"Pack","Hero","Skills","Journal","Map": app.show_page(cmd.to_lower())
		_: action(cmd)

func attempt(cmd):
	if next_shot>t or h.guard or h.stagger>0 or p.down("Block"): return
	next_shot=t+(.65 if cmd=="Cast" else R.speed(h))
	if cmd=="Attack": swing=1.0
	elif h.mp>=R.cost(h): pulse=1.0
	action(cmd)

func move(dt):
	var active=app.screen=="play" and h.hp>0
	var dir=Vector3.ZERO
	h.sneak=false
	h.guard=false
	h.sprint=false
	if active:
		if h.st<1.5: sprint_lock=true
		if h.st>15: sprint_lock=false
		h.guard=p.down("Block") and h.st>=2 and h.stagger<=0 and swing<.52 and pulse<.52
		h.sneak=p.down("Sneak")
		dir=Vector3(int(p.down("Right"))-int(p.down("Left")),0,int(p.down("Back"))-int(p.down("Forward"))).normalized()
		h.sprint=not sprint_lock and not h.guard and not h.sneak and dir.length()>0 and (sprint_on if p.o.toggle else p.down("Sprint"))
		if p.down("Attack"): attempt("Attack")
	var speed=3.6+minf(1.6,h.stats[1]*.072)
	if h.haste>0: speed*=1.3
	if h.sprint: speed*=1.52
	if h.guard: speed*=.55
	if h.sneak: speed*=.5+minf(.4,h.rank[7]*.03)
	var water=world.water_depth(body.position)
	if water>0 and body.position.y-world.floor_y(body.position)<water:
		speed*=maxf(.41,1-water*.81)
	if h.stagger>0: speed*=.61
	var v=body.basis*dir*speed
	body.velocity.x=v.x
	body.velocity.z=v.z
	body.velocity.y-=15.5*dt
	var last=body.position
	if body.velocity.y< -3.3: in_air=true
	body.move_and_slide()
	if in_air and body.is_on_floor():
		in_air=false
		app.audio.play("splash" if water>.06 else "land",.75)
		if water>.06: effects.burst("splash",body.position+Vector3.UP*water)
	if body.position.y<world.floor_y(body.position)-.6: body.position=world.spawn
	for m in mobs:
		if m.hp<=0: continue
		var diff=(body.position-m.pos).slide(Vector3.UP)
		if diff.length()<.85 and diff.length()>.001:
			body.move_and_collide(diff.normalized()*minf(.85-diff.length(),dt*4.0))
	h.pos=body.position
	h.yaw=body.rotation.y
	h.pitch=look_y
	if host: move_stats(me,last,h.pos)
	stride=lerpf(stride,minf(1,flat(last,h.pos)/maxf(.001,dt)/4),minf(1,dt*12))
	walked+=flat(last,h.pos)*2.2
	step-=flat(last,h.pos)
	if step<=0 and body.is_on_floor() and stride>.06:
		step=1.65
		app.audio.play("splash" if water>.07 else "step",.3 if h.sneak else .58)
		if water>.12: effects.burst("splash",body.position+Vector3.UP*water)
	if active and p.o.auto:
		for o in objects:
			if not o.used and o.kind in ["coin","potion"] and flat(o.pos,h.pos)<.85:
				if host: loot(me,o)
				elif nearby(h)==objects.find(o) and net_t<=0: action("Use")
				break

func _physics_process(dt):
	if not body or transition: return
	if app.screen=="error" or (not online and app.screen!="play"): return
	t+=dt
	sight_t-=dt
	move(dt)
	if sight_t<=0:
		explore()
		sight_t=.16
	if host: tick(dt)
	if online: sync_tick(dt)
	if not online and not transition:
		save_t-=dt
		if save_t<=0:
			save_t=20
			app.save_run()

func _process(dt):
	if not body: return
	equip()
	world.update_features(feature_states,dt)
	effects.update(hazards,t)
	render_seals()
	var motion=p.o.bob*.01
	var j=shake*p.o.shake*.01
	shake=maxf(0,shake-dt*3.0)
	swing=maxf(0,swing-dt/maxf(.22,minf(.48,R.speed(h))))
	pulse=maxf(0,pulse-dt*2.3)
	block=move_toward(block,1.0 if h.guard else 0.0,dt*7)
	cam.fov=lerpf(cam.fov,float(p.o.fov)+(3.5 if h.get("sprint",false) else 0.0),minf(1.0,dt*9))
	var eye=.62 if h.hp<=0 else (1.08 if h.sneak else 1.45)
	cam.position.y=lerpf(cam.position.y,eye+sin(walked*2)*stride*.044*motion,clampf(dt*19,0,1))
	cam.rotation=Vector3(look_y+j*sin(t*71)*.046,0,cos(walked)*stride*.012*motion+j*sin(t*44)*.06)
	var lamp=h.light and block<.6
	torch.light_energy=lerpf(torch.light_energy,((1.06+sin(t*9)*.05) if lamp else (.47 if h.race==1 else .23))*p.o.light*.01,minf(1,dt*12))
	torch.omni_range=(7.4 if h.race==1 else 4.8)+(1.1 if h.worn.has("light") and lamp else 0.0)
	torch.light_color=Color("ffca86") if lamp else Color("95aacb")
	if lamp and h.worn.has("light"): torch.light_color=torch.light_color.lerp(Color(Catalog.item(h.worn.light).color),.61)
	hands.visible=h.hp>0
	# paint.gdshader already decouples foreground projection from the world FOV.
	app.models.pose(hands,t,stride*motion,swing,block,pulse,R.SPELLS[h.spell])
	if block>0 and "shield" not in h.worn:
		var rig=hands.get_meta("rig")
		rig.guard.visible=false
		rig.main.rotation.z+=block*1.0
		rig.main.position+=Vector3(-11,9,0)*block
		app.models._aim_sleeve(rig.sleeve1,rig.main,1)
	for i in mobs.size():
		var m=mobs[i]
		var v=view_mobs[i]
		v.visible=(m.hp>0 or m.get("fall",1.0)<1.0) and flat(m.pos,h.pos)<35.0
		if not v.visible: continue
		for limb in m.get("lost",[]): app.models.set_limb(v,limb,not p.o.gore)
		if m.hp<=0:
			app.models.death(v,m.fall,i+depth*487)
			continue
		v.position=v.position.lerp(mob_position(i,m.pos),minf(1.0,dt*(20 if host else 24)))
		v.rotation.y=lerp_angle(v.rotation.y,m.yaw,minf(1,dt*10))
		v.rotation.x=lerpf(v.rotation.x,-.22 if m.wind>0 else 0.0,minf(1,dt*10))
		v.rotation.z=lerpf(v.rotation.z,.74 if m.stun>0 and m.get("slipped",0)>trap_clock else 0.0,minf(1,dt*12))
		app.models.animate(v,t+i,float(m.moving),m.atk,m.hurt if p.o.flash else 0.0)
	for i in objects.size():
		var o=objects[i]
		var v=view_objects[i]
		v.visible=not o.used or o.kind=="chest"
		if o.kind=="chest":
			var open=move_toward(float(v.get_meta("lid",0.0)),1.0 if o.has("contents") or o.used else 0.0,dt*2.2)
			v.set_meta("lid",open)
			app.models.open_chest(v,open)
			continue
		if o.kind=="trap":
			app.models.trap_height(v,o.get("rise",0.0))
			continue
		if not v.visible: continue
		if o.kind=="echo":
			var bell=v.get_node("MemoryBell")
			bell.rotation.y=t*.65
			bell.position.y=2.1+.095*sin(t*2.2)
		if o.kind in R.VILLAGERS and flat(o.pos,h.pos)<5:
			v.rotation.y=lerp_angle(v.rotation.y,atan2(h.pos.x-o.pos.x,h.pos.z-o.pos.z),minf(1,dt*3))
		if o.kind in ["coin","potion","drop"]:
			v.rotation.y=t*1.5+i
			v.position.y=o.pos.y+(.62 if o.kind=="drop" else .16)+.06*sin(t*3+i)
		elif o.kind!="drop": app.models.animate(v,t,0,0,0)
	for id in view_players.keys():
		if not actors.has(id):
			view_players[id].queue_free()
			view_players.erase(id)
	for id in actors:
		if id==me: continue
		var a=actors[id]
		var signature=hash([a.worn,a.wpn,a.gear,a.face,a.palette,a.light and not a.guard,a.spell])
		if view_players.has(id) and view_players[id].get_meta("outfit")!=signature:
			view_players[id].queue_free()
			view_players.erase(id)
		if not view_players.has(id):
			var held=app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null
			var outfit=R.appearance(a)
			if a.guard and "shield" in a.worn: outfit.offhand=Catalog.item(a.worn.shield).shape
			var v=app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,held,outfit)
			v.set_meta("outfit",signature)
			world.add_child(v)
			view_players[id]=v
			v.position=a.pos
		var v=view_players[id]
		var speed=clampf(v.position.distance_to(a.pos)*3,0.0,1.0)
		v.position=v.position.lerp(peer_position(id,a.pos),minf(1,dt*24))
		v.rotation.y=lerp_angle(v.rotation.y,a.yaw+PI,minf(1,dt*13))
		v.rotation.x=-1.42 if a.hp<=0 else 0.0
		app.models.animate(v,t,speed,a.attack,a.hurt if p.o.flash else 0.0,float(a.guard),a.cast)


func render_seals():
	while markers.size()>sigils.size(): markers.pop_back().queue_free()
	for i in sigils.size():
		var s=sigils[i]
		if markers.size()==i:
			var ring=MeshInstance3D.new()
			ring.mesh=TorusMesh.new()
			ring.mesh.outer_radius=1.0
			ring.mesh.inner_radius=.91
			ring.mesh.rings=32
			ring.mesh.ring_segments=5
			ring.material_override=StandardMaterial3D.new()
			ring.material_override.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
			ring.material_override.albedo_color=Color("ff4329")
			world.add_child(ring)
			markers.append(ring)
		var node=markers[i]
		node.position=s.pos+Vector3.UP*.08
		node.scale=Vector3(s.radius,1+sin(t*10)*.47,s.radius)
