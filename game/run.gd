extends "res://game/replication.gd"
var effects
var in_air=false
var drawing=false
var pull=0.0
var stroke=0.0
var immersed=0.0
var scoop_at=0.0
var primed=""
var buffer_until=0.0
var feet=0.0
var creep=0.0
var cast_shape="bolt"
var cast_hand_side="R"
var next_shot_l=0.0
var mana_warning_at=0.0
var footwork=preload("res://game/motion.gd").new()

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
	effects=preload("res://game/vigils_fx.gd").new()
	effects.prefs=p
	world.add_child(effects)
	transition=false
	drawing=false
	pull=0.0
	next_shot=t
	next_shot_l=t
	mana_warning_at=t
	footwork=preload("res://game/motion.gd").new()
	primed=""
	immersed=0.0
	stroke=0.0
	swing=0.0
	pulse=0.0
	sprint_on=false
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
			a.cd_l=0.0
			a.hurt=0.0
			a.swimming=false
			a.draw=0.0
			a.breath=18.0
		pop()
	elif host:
		# Legacy saves can discover the extension without rebuilding old
		# props. Guests receive the host's exact order and puzzle state.
		Belfry.populate(self)
	if feature_states.size()!=world.features.size():
		var previous=feature_states
		feature_states=[]
		for i in world.features.size():
			var f=world.features[i]
			feature_states.append(previous[i] if i<previous.size() and i<world.legacy_features and f.kind!="torch" else f.hp)
	world.update_features(feature_states,0.0)
	for actor in actors.values():
		var bed=world.floor_y(actor.pos)
		actor.pos.y=clampf(actor.pos.y,bed,bed+maxf(0,world.water_depth(actor.pos)-1.21)) if not fresh else bed
	for o in objects:
		o.pos.y=world.floor_y(o.pos)
		if o.kind in R.VILLAGERS and not o.has("max"):
			o.max=134+depth*12
			o.hp=o.max if not o.used else 0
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
	cam.near=.04
	cam.far=70.0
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
	if mobs.any(func(m): return m.kind=="harrow"):
		app.hud.tell("The Harrow walks here. Conceal your light and crouch.")
		app.audio.play("harrow",.69)

func equip():
	var slot = R.WEAPONS[h.wpn]
	var tier = Catalog.item(h.worn.weapon).tier if "weapon" in h.worn else h.gear[h.wpn]
	var signature=str(hash([slot,tier,h.worn,h.light,h.swimming,h.spell,h.palette,h.face,h.race]))
	if wield==signature: return
	wield=signature
	if hands:
		hands.visible=false
		hands.queue_free()
	hands=app.models.hands(slot,clampi(tier-1,0,5),app.loot.model(Catalog.item(h.worn.weapon)) if "weapon" in h.worn else null,R.appearance(h))
	cam.add_child(hands)

func add_prop(o):
	var v
	if o.kind=="drop":
		v=app.loot.model(Catalog.item(o.item))
		v.scale*=.39
		if Catalog.item(o.item).kind=="weapon": v.rotation.z=-.79
	elif o.kind=="chime":
		var front=world.belfry.get("center",o.pos+Vector3.BACK)-o.pos
		v=Belfry.bell(app.loot,o.voice,front)
	elif o.kind=="pedlar": v=app.models.hero("ratkin","rogue")
	elif o.kind=="herbalist": v=app.models.hero("ashen","alchemist")
	elif o.kind=="smith": v=app.models.hero("dwarf","barbarian")
	elif o.kind=="healer": v=app.models.hero("human","cleric")
	elif o.kind=="scholar": v=app.models.hero("elf","wizard")
	else: v=app.models.make({"rest":"shrine","stash":"chest","echo":"shrine"}.get(o.kind,o.kind))
	world.add_child(v)
	v.position=o.pos
	if o.kind=="echo":
		var bell=app.loot.model(Catalog.item(53+60*((depth-1)/4)))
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
	if extra.get("hurt",false) or extra.has("hit"): p.pad.buzz(extra.get("hurt",false))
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
	turn(Vector2(rel.x,-rel.y if p.o.invert else rel.y)*factor)

func cancel_gesture():
	footwork.stop()
	primed=""
	sprint_on=false
	drawing=false
	pull=0.0
	if h: h.draw=0.0

func turn(delta):
	footwork.look(delta)
	body.rotation.y-=delta.x
	look_y=clampf(look_y-delta.y,-1.45,1.45)
	h.yaw=body.rotation.y
	h.pitch=look_y

func press(cmd):
	match cmd:
		"Loadout": app.show_page("relics")
		"Sprint": sprint_on=not sprint_on
		"Jump": footwork.request_jump(self)
		"Dodge": footwork.evade(self)
		"Attack","Cast": attempt(cmd)
		"Cast left": attempt_left()
		"Pack","Hero","Skills","Journal","Map": app.show_page(cmd.to_lower())
		_: action(cmd)

func has_mana(spell):
	var missing=R.cost(h,spell)-h.mp
	if missing<=0:
		var err=spell_error(h,spell)
		if err=="": return true
		app.hud.tell(err)
		return false
	# A channel can check both hands at physics rate, even with an empty pool.
	if t>=mana_warning_at:
		app.hud.tell("Need %d more mana"%ceili(missing))
		mana_warning_at=t+1.4
	return false

func attempt_left():
	if h.hp<=0 or h.guard or h.stagger>0 or footwork.dodge_left>0 or app.held("Block"): return
	var s=h.get("spell_l",-1)
	if s<0 or s not in h.spells:
		app.hud.tell("Nothing in your left hand   •   [%s] to choose"%p.hint("Next left spell"))
		return
	if t+.001<next_shot_l or (host and h.cd_l>.018): return
	if not has_mana(s): return
	drawing=false
	cast_shape=R.shape(s)
	cast_hand_side="L"
	pulse=1.0
	next_shot_l=t+R.cast_gap(h,s)
	action("Cast left")

func attempt(cmd,buffer=true):
	if h.hp<=0 or h.guard or h.stagger>0 or footwork.dodge_left>0 or app.held("Block"): return
	if cmd=="Attack" and h.wpn==5:
		if not drawing and t>=next_shot-.17:
			drawing=true
			pull=.01
			app.audio.play("draw",.54)
		return
	if next_shot>t+.001 or (host and h.cd>.018):
		if buffer and next_shot-t<.14:
			primed=cmd
			buffer_until=t+.16
		return
	primed=""
	if cmd=="Cast":
		if not has_mana(h.spell): return
		drawing=false
		cast_shape=R.shape(h.spell)
		cast_hand_side="R"
		pulse=1.0
	else: swing=1.0
	next_shot=t+(R.cast_gap(h,h.spell) if cmd=="Cast" else R.speed(h))
	action(cmd)

func bow_input(dt,active):
	if not active or h.wpn!=5 or h.guard or h.stagger>0: drawing=false
	if drawing:
		pull=move_toward(pull,1.0,dt*2.8)
		if not app.held("Attack") and pull>=.43 and t>=next_shot and (not host or h.cd<=.018):
			drawing=false
			next_shot=t+R.speed(h)
			swing=1.0
			h.draw=pull
			action("Attack")
			pull=0.0
	else: pull=move_toward(pull,0.0,dt*8.0)
	h.draw=pull

func move(dt):
	var active=app.screen=="play" and h.hp>0 and not app.background_online and not p.pad.suspended
	var dir=Vector3.ZERO
	var water=world.water_depth(body.position)
	var surface=world.floor_y(body.position)+water
	var underwater=surface-body.position.y
	h.swimming=water>1.25 and underwater>1.25
	footwork.before_move(self,dt,active)
	h.sneak=active and footwork.dodge_left<=0 and not h.swimming and app.held("Sneak")
	h.guard=false
	h.sprint=false
	if active:
		if h.st<1.5: sprint_lock=true
		if h.st>15: sprint_lock=false
		h.guard=app.held("Block") and footwork.dodge_left<=0 and not h.swimming and h.st>=2 and h.stagger<=0 and swing<.52 and pulse<.52
		dir=footwork.input_dir(p)
		h.sprint=footwork.dodge_left<=0 and not sprint_lock and not h.guard and not h.sneak and dir.length()>0 and (sprint_on if p.o.toggle else p.down("Sprint"))
		if primed!="" and t>buffer_until: primed=""
		if primed!="" and t>=next_shot:
			var pending=primed
			primed=""
			attempt(pending)
		elif app.held("Attack"): attempt("Attack",false)
		if h.spell==7 and app.held("Cast"): attempt("Cast",false)
		if h.get("spell_l",-1)==7 and app.held("Cast left"): attempt_left()
	else: primed=""
	bow_input(dt,active)
	var speed=3.6+minf(1.6,h.stats[1]*.072)
	if h.haste>0: speed*=1.3
	if h.sprint: speed*=1.52
	if h.guard: speed*=.55
	if h.sneak: speed*=(.5+minf(.4,h.rank[7]*.03))*(1.3 if R.perk(h,"silent") else 1.0)
	if h.swimming:
		speed=2.58*(1.45 if R.perk(h,"swim") else 1.0)
		h.sprint=false
	elif water>0 and underwater>0 and not R.perk(h,"wade"): speed*=maxf(.48,1-water*.75)
	if drawing: speed*=.68
	if h.stagger>0: speed*=.61
	var v=footwork.steer(body.basis*dir*speed,dt,body.is_on_floor(),h.swimming,h.get("slick",false) and not h.swimming,h.stagger)
	body.velocity.x=v.x
	body.velocity.z=v.z
	for wall in hazards:
		if wall.kind!="icewall": continue
		var away=Vector3(body.position.x-wall.pos.x,0,body.position.z-wall.pos.z)
		if away.length()<wall.radius+.35 and away.length()>.001:
			var dir_out=away.normalized()
			var inward=body.velocity.x*dir_out.x+body.velocity.z*dir_out.z
			if inward<0:
				body.velocity.x-=dir_out.x*inward
				body.velocity.z-=dir_out.z*inward
	if h.swimming:
		var direction=0.0
		if active:
			direction=float(p.down("Jump"))-float(p.down("Sneak"))
			if direction==0: direction=sin(look_y)*-dir.z
		var desired=clampf(direction*2.52+.25,-2.5,2.52)
		if underwater<1.55: desired=minf(desired,(underwater-1.34)*6)
		body.velocity.y=move_toward(body.velocity.y,desired,dt*14.2)
		if in_air:
			in_air=false
			app.audio.play("dive",.8)
			effects.burst("splash",Vector3(body.position.x,surface,body.position.z))
		feet-=dt
		if feet<=0 and (dir.length()>.1 or absf(direction)>.2):
			feet=.87
			app.audio.play("swim",.44)
	else: body.velocity.y-=15.5*dt
	var last=body.position
	var landing_speed=-body.velocity.y
	if body.velocity.y< -3.3: in_air=true
	body.move_and_slide()
	for i in body.get_slide_collision_count():
		footwork.wall_stop(body.get_slide_collision(i).get_normal())
	if in_air and body.is_on_floor():
		footwork.land(landing_speed)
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
	if step<=0 and not h.swimming and body.is_on_floor() and stride>.06:
		step=1.65
		app.audio.play("splash" if water>.07 else "step",.3 if h.sneak else .58)
		if water>.12: effects.burst("splash",body.position+Vector3.UP*water)
	if active and p.o.auto and t>=scoop_at:
		for o in objects:
			if not o.used and o.kind in ["coin","potion"] and o.pos.distance_to(h.pos)<.91 and world.clear(h.pos,o.pos):
				if host: loot(me,o)
				else:
					scoop_at=t+.14
					action("pickup",objects.find(o))
				break

func _physics_process(dt):
	if not body or transition: return
	if app.screen=="error" or (not online and app.screen!="play"):
		if drawing: drawing=false; pull=0.0; h.draw=0.0
		primed=""
		return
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
	creep=move_toward(creep,1.0 if h.sneak else .0,dt*6)
	stroke=move_toward(stroke,1.0 if h.swimming else .0,dt*4)
	var eye=.62 if h.hp<=0 else 1.45-creep*.37+stroke*sin(t*3.71)*.034*motion
	var deep=world.water_depth(h.pos)+world.floor_y(h.pos)-h.pos.y>1.52
	immersed=move_toward(immersed,1.0 if deep else .0,dt*5)
	cam.position.y=lerpf(cam.position.y,eye+sin(walked*2)*stride*.044*motion,clampf(dt*19,0,1))
	cam.rotation=Vector3(look_y+j*sin(t*71)*.046,0,cos(walked)*stride*.012*motion+j*sin(t*44)*.06)
	var lamp=R.burning(h) and block<.6
	torch.light_energy=lerpf(torch.light_energy,((1.06+sin(t*9)*.05) if lamp else (.47 if h.race==1 else .23))*p.o.light*.01,minf(1,dt*12))
	torch.omni_range=(7.4 if h.race==1 else 4.8)+(1.1 if h.worn.has("light") and lamp else 0.0)
	torch.light_color=Color("ffca86") if lamp else Color("95aacb")
	if lamp and h.worn.has("light"): torch.light_color=torch.light_color.lerp(Color(Catalog.item(h.worn.light).color),.61)
	hands.visible=h.hp>0
	footwork.camera(self,dt,motion)
	# paint.gdshader already decouples foreground projection from the world FOV.
	hands.set_meta("cast_hand",cast_hand_side)
	app.models.pose(hands,t,stride*motion,swing,block,pulse,cast_shape if pulse>0 else R.shape(h.spell),pull,stroke)
	if block>0 and "shield" not in h.worn and not R.two_handed(h) and h.wpn!=5:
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
		if m.has("bleed"):
			app.models.bleed(v,clampf(m.bleed*.67,0.0,1.0) if p.o.gore else 0.0,t)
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
		if o.has("panel") and (o.panel<0 or o.panel>=feature_states.size() or feature_states[o.panel]>0): v.visible=false
		if o.kind=="chest":
			var open=move_toward(float(v.get_meta("lid",0.0)),1.0 if (o.has("contents") and not o.has("owner_tag")) or o.used or (app.screen=="chest" and app.menu.chest_idx==i) else 0.0,dt*2.2)
			v.set_meta("lid",open)
			app.models.open_chest(v,open)
			continue
		if o.kind=="trap":
			var rise=move_toward(v.get_meta("spike",0.0),float(o.get("rise",0.0)),dt*13)
			v.set_meta("spike",rise)
			app.models.trap_height(v,rise)
			continue
		if not v.visible: continue
		if o.kind=="chime":
			var age=maxf(0,trap_clock-o.get("rung",-4))
			var hit=exp(-age*2.62)
			v.get_node("Bell").rotation.z=hit*sin(age*12)*.52
			v.get_node("Voice").light_energy=2.45+sin(t*1.7+o.voice)*.13+hit*(1.2 if p.o.flash else .2)
			continue
		if o.kind=="echo":
			var bell=v.get_node("MemoryBell")
			bell.rotation.y=t*.65
			bell.position.y=2.1+.095*sin(t*2.2)
		if o.get("hostile",false):
			v.position=v.position.lerp(o.pos,minf(1,dt*19))
			v.rotation.y=lerp_angle(v.rotation.y,o.get("yaw",0.0),minf(1,dt*11))
			app.models.animate(v,t,float(o.get("moving",false)),o.atk,o.hurt if p.o.flash else 0.0)
			continue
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
		var signature=hash([a.worn,a.wpn,a.gear,a.face,a.palette,a.light and not a.guard,a.swimming,a.spell])
		if view_players.has(id) and view_players[id].get_meta("outfit")!=signature:
			view_players[id].queue_free()
			view_players.erase(id)
		if not view_players.has(id):
			var held=app.loot.model(Catalog.item(a.worn.weapon)) if "weapon" in a.worn else null
			var outfit=R.appearance(a)
			if a.guard and R.shielding(a): outfit.offhand=Catalog.item(a.worn.shield).shape
			var v=app.models.hero(R.RACES[a.race],R.JOBS[a.job],R.WEAPONS[a.wpn],a.gear[a.wpn]-1,held,outfit)
			v.set_meta("outfit",signature)
			world.add_child(v)
			view_players[id]=v
			v.position=a.pos
		var v=view_players[id]
		var speed=clampf(v.position.distance_to(a.pos)*3,0.0,1.0)
		v.position=v.position.lerp(peer_position(id,a.pos),minf(1,dt*24))
		v.rotation.y=lerp_angle(v.rotation.y,a.yaw+PI,minf(1,dt*13))
		v.rotation.x=-1.42 if a.hp<=0 else -.26*sin(PI*a.dodge/.24)
		v.set_meta("spell", R.shape(a.spell_l if a.last_hand=="L" and a.spell_l>=0 else a.spell))
		app.models.animate(v,t,speed,a.attack,a.hurt if p.o.flash else 0.0,float(a.guard),a.cast,a.draw,float(a.swimming))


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
