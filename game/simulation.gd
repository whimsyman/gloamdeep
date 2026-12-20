extends Node3D

const Belfry=preload("res://world/belfry.gd")
const VaultGear=preload("res://game/vault_gear.gd")
const Arcana=preload("res://game/arcana.gd")
const R = preload("res://game/rules.gd")
const Catalog = preload("res://game/catalog.gd")
const EXTRA = [["wraith","bat"],["toad","leech"],["ogre","crystalspider"],["scarab","jackal"],["cinderlord","hellhound"]]
const UNIQUE = {"wraith":[23,9,1.75],"bat":[12,4,3.1],"toad":[32,9,1.9],"leech":[21,5,2.15],"ogre":[52,15,1.4],"crystalspider":[24,7,2.6],"scarab":[38,8,1.65],"jackal":[25,8,2.95],"cinderlord":[41,13,1.5],"hellhound":[29,10,2.8]}
var feature_states: Array = []
var hazards: Array = []
var friendly := false
var app
var world
var actors = {}
var mobs = []
var objects = []
var depth = 1
var run_seed = 0
var difficulty = 1
var me = "solo"
var host = true
var online = false
var h
var rng = RandomNumberGenerator.new()
var transition = false
var town = false
var sigils = []
var ward = false
var scan = 0.0
var trap_clock = 0.0
var burning_feats := {}
var burn_scan := 0.0

func pop():
	objects.clear()
	hazards.clear()
	burning_feats.clear()
	feature_states.clear()
	for f in world.features: feature_states.append(f.hp)
	for a in actors.values():
		a.chest=-1
		a.shop=-1
		a.cd_l=0.0
		a.dodge=0.0
		a.dodge_cd=0.0
		a.hose_t=0.0
		a.erase("hose_pt")
		a.slick=false
		a.slip_t=0.0
	mobs.clear()
	sigils.clear()
	ward = depth%4==0 and not town
	if town:
		var names=["merchant","smith","healer","scholar","stash","rest","portal"]
		for i in names.size(): prop(names[i],world.rooms[i+1])
		return
	rng.seed = run_seed ^ (depth*239)
	var biome = (depth-1)/4
	var rooms = world.rooms
	prop("chest",Vector3(-1.65,0,-2.85))
	prop("lore",Vector3(1.6,0,-2.95))
	prop("merchant",Vector3(2.9,0,1.8))
	prop("portal",world.exit)
	for index in world.features.size():
		var f=world.features[index]
		if not f.has("chest"): continue
		prop("chest",f.chest)
		objects[-1].secret=true
		objects[-1].panel=index
		for at in f.get("loot",[]):
			prop("drop",at)
			objects[-1].item=Catalog.roll(rng,mini(20,depth+4))
			objects[-1].panel=index
	for pos in world.get("dive_loot") if world.get("dive_loot")!=null else []:
		prop("chest",pos)
		objects[-1].secret=true
	for i in range(1,rooms.size()):
		var p = rooms[i]
		var last = i==rooms.size()-1
		if last and ward:
			enemy(R.BOSS[biome],p+Vector3(1.6,0,0),true)
			continue
		var foe = R.ENEMIES[biome][rng.randi_range(0,3)]
		if i==2 or i==3: foe=EXTRA[biome][i-2]
		elif rng.randf()<.33: foe=EXTRA[biome][rng.randi_range(0,1)]
		if i==1 and depth==1: foe = "skeleton"
		elif i==4: foe="flesh"
		elif i>3 and rng.randf()<.38: foe=["husk","plague","crawler","rat"][rng.randi_range(0,3)]
		if i in [3,7]:
			prop("pedlar" if i==3 else "herbalist",p+Vector3(-2.4,0,2.2))
		enemy(foe,p+Vector3(.6,0,.65))
		if foe=="rat" and i>1:
			enemy("rat",p+Vector3(-1.2,0,1.4))
			enemy("rat",p+Vector3(1.2,0,1.8))
		elif i>1 and rng.randf() < .24+depth*.018+.115*(actors.size()-1):
			enemy(R.ENEMIES[biome][rng.randi_range(0,3)],p+Vector3(-1,0,-1))
		if not last:
			var item = ["coin","shrine","chest","barrel","potion","chest","barrel","coin"][i%8]
			var at = p+Vector3(1.6,0,-1.7)
			if item=="chest" and rng.randf()<.21: enemy("mimic",at)
			else: prop(item,at)
			if i%2==1:
				prop("drop",p+Vector3(-1.5,0,-1.5))
				objects[-1].item=Catalog.roll(rng,depth)

	var sites=world.get("trap_sites")
	if sites!=null:
		for k in mini(sites.size(),mini(3,1+depth/7+int(difficulty==2))):
			prop("trap",sites[k])
	if depth>1 and not ward and rooms.size()>4 and rng.randf()<[.09,.18,.27][difficulty]:
		var haunt=rooms[rng.randi_range(3,rooms.size()-2)]
		enemy("harrow",haunt)
		mobs[-1].elite=false
	if world.get("wing_end") is Vector3 and world.wing_end!=Vector3.ZERO:
		prop("echo",world.wing_end)
	Belfry.populate(self)

func enemy(kind,pos,boss=false):
	pos.y=world.floor_y(pos)
	var variant=rng.randi_range(0,5)
	var elite=not boss and depth>=2 and rng.randf()<minf(.19,.03+depth*.008)
	var b = R.FOES.get(kind,UNIQUE.get(kind,[111,12,1.85]))
	# Leave time to see the second phase even with a well-tempered weapon.
	var base_hp=242+depth*30+depth*depth*1.72 if boss else (b[0]*(1+(depth-1)*.16)+depth*2.25)*(1.65 if elite else 1.0)
	var vitality = roundi(base_hp*[.76,1,1.28][difficulty]*(1+.56*(actors.size()-1)))
	mobs.append({"kind":kind,"boss":boss,"variant":variant,"elite":elite,"lost":[],"push":Vector3.ZERO,"pos":pos,"hp":vitality,"max":vitality,"players":maxi(1,actors.size()),"power":(b[1]+depth*.91)*(1.22 if boss else 1.0)*(1.23 if elite else 1.0),"speed":float(b[2]),
		"cd":.7,"atk":0.0,"wind":0.0,"slow":0.0,"stun":0.0,"hurt":0.0,"yaw":0.0,"moving":false,"target":"","angry":false,"rage":false,"goal":pos,"home":pos,"memory":0.0})

func prop(kind,pos):
	pos.y=world.floor_y(pos)
	var item={"kind":kind,"pos":pos,"used":false}
	if kind in R.VILLAGERS:
		item.hp=134+depth*12
		item.max=item.hp
		item.home=pos
	if kind=="trap": item.rise=0.0
	objects.append(item)

func event(id,text="",sound="",extra={}):
	if id==me or id=="": local_event(text,sound,extra)
	if online and host and id!=me: app.room.send({"type":"event","text":text,"sound":sound,"extra":extra},id)

func local_event(_text,_sound,_extra):
	pass

func grow(id,i,n):
	if R.learn(actors[id],i,n):
		event(id,"%s reached rank %d" % [R.SKILLS[i],actors[id].rank[i]],"loot")

func earn(id,n):
	var a = actors[id]
	if R.award(a,n):
		event(id,"Level %d   •   +2 attributes   +1 skill point"%a.level,"level")

func tick(dt):
	scan -= dt
	trap_clock += dt
	process_traps(dt)
	process_burning(dt)
	merchants(dt)
	for id in actors:
		var a = actors[id]
		if a.hp<=0: continue
		for k in ["glass_time","sight","wind","dodge","dodge_cd","rest","stealth","cd","cd_l","haste","parry","riposte","noise","stagger"]: a[k] = maxf(0,a[k]-dt)
		if a.glass_time<=0: a.glass=0
		var water=world.water_depth(a.pos)
		var depth_under=world.floor_y(a.pos)+water-a.pos.y
		a.wet=water>.07 and depth_under>.07
		a.swimming=water>1.25 and depth_under>1.25
		if a.swimming:
			a.guard=false
			a.sneak=false
			a.sprint=false
		var iced=on_ice(a.pos)
		var slick=(iced or (a.wet and water<.45)) and not a.swimming and not R.perk(a,"grip")
		a.slick=slick
		if slick and a.get("sprint",false) and a.stagger<=0:
			a.slip_t=a.get("slip_t",0.0)+dt
			if a.slip_t>(.42 if iced else 1.15):
				a.slip_t=0.0
				a.stagger=1.15
				a.st=maxf(0,a.st-22)
				a.guard=false
				fx("frost",a.pos+Vector3.UP*.2,"ice")
				event(id,"You slip on the frost!" if iced else "You slip on the wet stone!","ice")
				hurt(id,1+int(depth*.3))
		else: a.slip_t=maxf(0.0,a.get("slip_t",0.0)-dt*2)
		if a.get("coat","")!="":
			a.coat_t=a.get("coat_t",0.0)-dt
			if a.coat=="fire":
				if a.swimming: a.coat_t=0.0
				elif a.coat_t<5.0 and flame_near(a.pos): a.coat_t=5.0
			if a.coat_t<=0:
				event(id,"The coating on your arrows is spent" if a.coat!="fire" else "The flame on your arrow gutters out")
				R.clear_coat(a)
		a.hose_t=maxf(0.0,a.get("hose_t",0.0)-dt)
		a.hurt = maxf(0,a.hurt-dt*2.1)
		a.attack = maxf(0,a.attack-dt*2.4)
		a.cast = maxf(0,a.cast-dt*2.2)
		a.mana_wait=maxf(0,a.mana_wait-dt)
		if a.mana_wait<=0: a.mp = minf(R.mp(a),a.mp+dt*(.74+a.stats[3]*.07+(1.2 if R.perk(a,"clarity") else 0.0)))
		if a.rest<=0: a.hp = minf(R.hp(a),a.hp+dt*(.66 if a.race==2 else .33)*(2 if R.perk(a,"bloom") else 1))
		if a.guard and a.st>0: a.st = maxf(0,a.st-dt*(1.5 if R.perk(a,"guard") else 3.0))
		elif a.get("sprint",false) and a.wind>0: a.st=minf(R.stamina(a),a.st+dt*3)
		elif a.get("sprint",false) and a.rank[6]>=5: a.st=maxf(0,a.st-dt*(6.0 if R.perk(a,"runner") else 8.0))
		elif not a.get("sprint",false): a.st = minf(R.stamina(a),a.st+dt*(13+a.rank[6]+(4 if R.perk(a,"rest") else 0)))
		else: a.st = maxf(0,a.st-dt*(8.25 if R.perk(a,"runner") else 11.0))
		if a.st<=1 or a.stagger>0 or a.dodge>0: a.guard = false
		if a.guard and not a.brace and a.get("guard_recovery",0.0)<=0.0:
			a.parry=.34 if R.perk(a,"parry") else .24
			a.guard_recovery=.82
		a.guard_recovery=maxf(0,a.get("guard_recovery",0.0)-dt)
		a.brace=a.guard
		if not a.guard: a.parry=0.0
		if a.swimming and depth_under>1.52:
			a.breath=maxf(0,a.breath-dt*(.5 if R.perk(a,"gills") else 1.0))
			if a.breath<=0 and floori(trap_clock)!=floori(trap_clock-dt): hurt(id,7,"splash")
		else: a.breath=minf(18,a.breath+dt*5)
	for m in mobs:
		if m.hp>0: think(m,dt)
		elif m.has("fall"): m.fall=minf(1.0,m.fall+dt*1.05)
	for i in range(sigils.size()-1,-1,-1):
		var seal=sigils[i]
		seal.time-=dt
		if seal.time<=0:
			for id in actors:
				var a=actors[id]
				if a.hp>0 and flat(a.pos,seal.pos)<seal.radius:
					hurt(id,14+depth*1.38,"trap")
					if seal.chill: a.st=maxf(0,a.st-32)
			fx("seal",seal.pos+Vector3.UP*.13,"ignite")
			sigils.remove_at(i)
	if scan<=0: scan=.18
	for a in actors.values():
		if a.hp>0: return
	if not transition:
		transition=true
		event("","","bell",{"finish":"fallen"})

func flat(a,b):
	return Vector2(a.x-b.x,a.z-b.z).length()

func think(m,dt):
	if m.get("brand",0)>0: m.brand=maxf(0,m.brand-dt)
	if m.get("dilation",0)>0:
		m.dilation=maxf(0,m.dilation-dt)
		dt*=.78 if m.boss else .39
	var players=maxi(1,actors.size())
	if m.get("players",players)!=players:
		var ratio=(1+.56*(players-1))/(1+.56*(m.players-1))
		var health=float(m.hp)/m.max
		m.max=maxi(1,roundi(m.max*ratio))
		m.hp=maxf(1,m.max*health)
		m.players=players
	m.moving = false
	if m.kind=="harrow":
		m.stun=0.0
		m.slow=0.0
		m.push=Vector3.ZERO
	if m.get("bleed",0)>0:
		m.bleed-=dt
		m.blood_tick-=dt
		if m.blood_tick<=0:
			m.blood_tick=.77
			var source=m.get("cut_by",me)
			hit(source if actors.has(source) else me,m,maxi(1,roundi(m.max*.035)),false)
			if m.hp<=0: return
	if m.get("ticks",0)>0:
		m.delay-=dt
		if m.delay<=0:
			m.delay=.65
			m.ticks-=1
			if actors.has(m.source):
				hit(m.source,m,m.dot,false)
				if m.hp<=0: return
	for k in ["cd","slow","stun"]: m[k] = maxf(m[k]-dt,0)
	m.wet=maxf(m.get("wet",0.0)-dt,0.0)
	m.frozen=maxf(m.get("frozen",0.0)-dt,0.0)
	m.hurt = maxf(0,m.hurt-dt*4)
	m.atk = maxf(0,m.atk-dt*2.4)
	if m.get("push",Vector3.ZERO).length_squared()>.008:
		move_enemy(m,m.push*dt)
		m.push=m.push.move_toward(Vector3.ZERO,dt*(2.4 if on_ice(m.pos) else 9.0))
	if m.stun>0:
		m.wind=0.0
		return
	m.memory=maxf(0,m.get("memory",0.0)-dt)
	if scan<=0:
		var best = 1000.0
		var chosen = ""
		for id in actors:
			var a = actors[id]
			if a.hp<=0 or a.stealth>0: continue
			var dist = flat(m.pos,a.pos)
			if not m.angry and (m.kind=="goblin" and a.race==3 or m.kind=="skeleton" and a.race==4): continue
			var reach = 17.0 if m.boss or m.kind=="harrow" else 10.0
			if m.kind=="mimic": reach=2.2
			if a.sneak:
				reach*=clampf(.42-.017*a.rank[7]-(.11 if a.race==7 else 0.0),.13,.42)
				if not R.burning(a): reach*=.65
			if a.sprint or a.noise>0: reach=maxf(reach,14.5)
			if m.get("elite",false): reach*=1.22
			if not m.angry and dist>2 and not a.sprint and a.noise<=0:
				var view=Vector3(sin(m.yaw),0,cos(m.yaw))
				if view.dot(m.pos.direction_to(a.pos))<-.25: reach*=.59
			var spotted=dist<reach and world.clear(m.pos,a.pos) and not walled(m.pos,a.pos)
			var audible=(a.noise>0 or a.sprint) and dist<7.4
			if m.kind=="harrow":
				audible=(a.noise>0 or a.sprint) and dist<21
				if a.sneak and not R.burning(a) and not audible and dist>2.0:
					continue
			if dist<best and (spotted or audible or m.memory>0 and id==m.target and dist<19):
				if spotted or audible: m.memory=4.6
				best=dist
				chosen=id
		m.target = chosen
		if chosen!="":
			var quarry=actors[chosen]
			var chase=quarry.pos
			if m.kind in ["rat","crawler","hellhound","goblin","jackal"] and best>2.35 and best<6.6:
				var side=Vector3.RIGHT.rotated(Vector3.UP,quarry.yaw)*(1.32 if m.get("variant",0)%2 else -1.32)
				var flank=quarry.pos+side
				if world.clear(m.pos,flank) and world.clear(flank,quarry.pos): chase=flank
			m.goal=world.next_step(m.pos,chase)
			if not m.angry and m.boss: event("","%s bars the way"%mob_name(m),"roar")
			elif not m.angry: event("","",m.kind,{"at":m.pos})
			m.angry=true
	if not actors.has(m.target):
		m.wind=0.0
		if m.kind=="troll": m.hp=minf(m.max,m.hp+dt*1.5)
		if m.memory<=0 and not m.boss: m.angry=false
		if m.kind=="harrow":
			if scan<=0:
				if m.memory<=0 and (flat(m.pos,m.get("patrol",m.pos))<1.7 or trap_clock>=m.get("roam",0.0)):
					m.patrol=world.rooms[rng.randi_range(1,world.rooms.size()-1)]
					m.roam=trap_clock+14
				m.goal=world.next_step(m.pos,m.get("patrol",m.home))
			if flat(m.pos,m.goal)>.26:
				var step=(m.goal-m.pos).slide(Vector3.UP).normalized()
				m.yaw=atan2(step.x,step.z)
				move_enemy(m,step*dt*1.63)
			return
		if not m.boss and m.kind!="mimic" and m.has("home"):
			if scan<=0 and trap_clock>m.get("roam",2.0):
				# Short seeded routes stay local. Distant enemies sleep until approached.
				var distance=INF
				for actor in actors.values(): distance=minf(distance,flat(actor.pos,m.pos))
				m.roam=trap_clock+3.1+fposmod(m.home.x*3.19+trap_clock,2.6)
				if distance<22:
					var direction=Vector3.FORWARD.rotated(Vector3.UP,trap_clock*1.7+m.home.z)
					var patrol=m.home+direction*1.42
					m.goal=world.next_step(m.pos,patrol if world.clear(m.home,patrol) and world.surface(patrol)!="lava" else m.home)
				else: m.goal=m.pos
			if flat(m.pos,m.goal)>.32 and m.memory<=0:
				var path=(m.goal-m.pos).slide(Vector3.UP).normalized()
				m.yaw=atan2(path.x,path.z)
				move_enemy(m,path*dt*.98)
		return
	var a = actors[m.target]
	if a.hp<=0 or a.stealth>0: return
	var dist = flat(m.pos,a.pos)
	if m.boss:
		m.clock=m.get("clock",2.7)-dt
		if m.clock<=0:
			m.clock=2.8 if m.rage else 4.35
			ritual(m,a)
	var lost=m.get("lost",[])
	var ranged = m.kind in ["imp","king","bogqueen","wraith","cinderlord","toad","plague"] and "right_arm" not in lost
	var reach = 7.8 if ranged else (2.18 if m.boss else 1.52)
	var line=world.clear(m.pos,a.pos) and not walled(m.pos,a.pos)
	m.yaw = atan2(a.pos.x-m.pos.x,a.pos.z-m.pos.z)
	if m.wind>0:
		m.wind -= dt
		m.atk=.76+.24*clampf(m.wind/maxf(.01,m.get("swing_time",.5)),0.0,1.0)
		if m.wind<=0:
			m.atk=.76
			m.cd = .56 if m.rage else (.82 if m.boss else (1.37 if ranged else .98))
			var landing=m.get("aim",a.pos) if ranged else a.pos
			if ranged and world.clear(m.pos,landing) and not walled(m.pos,landing):
				event("","","",{"ray":[m.pos+Vector3.UP*1.28,landing+Vector3.UP*1.12,"fire"]})
				if m.kind in ["plague","cinderlord"]: field_at("",landing,"fire",4+depth*.25)
			if dist<reach+.19 and line and flat(landing,a.pos)<1.15 and absf(m.pos.y-a.pos.y)<(4.0 if ranged else 1.75):
				var force=m.power*(1.25 if m.rage else 1.0)
				for limb in ["left_arm","right_arm"]:
					if limb in lost: force*=.6
				hurt(m.target,force,"hurt",m.pos,m)
				if m.kind=="leech": m.hp=minf(m.max,m.hp+8)
				if m.kind=="crystalspider": a.st=maxf(0,a.st-17)
				if m.kind=="wraith": a.mp=maxf(0,a.mp-4)
		return
	if dist<reach and line:
		if m.cd<=0:
			m.wind = .72 if m.boss or ranged else (.28 if m.kind in ["rat","crawler","bat"] else .44)
			m.swing_time=m.wind
			m.aim=a.pos
		elif ranged and dist<3.8 and m.cd>.49 and not m.boss:
			var back=(m.pos-a.pos).slide(Vector3.UP).normalized()*dt*m.speed*.62
			if world.surface(m.pos+back)!="lava": move_enemy(m,back)
		return
	var dir = (m.goal-m.pos).slide(Vector3.UP).normalized()
	if dist<2.4 and line: dir = (a.pos-m.pos).slide(Vector3.UP).normalized()
	var v = m.speed*(1.38 if m.rage else 1.0)*(.4 if m.slow>0 else 1.0)
	for limb in ["left_leg","right_leg"]:
		if limb in lost: v*=.54
	if world.water_depth(m.pos)>.12 and m.kind not in ["toad","leech","wraith","bat","slime","bogqueen"]: v*=.64
	var to = m.pos+dir*v*dt
	for other in mobs:
		if other!=m and other.hp>0 and flat(other.pos,to)<.76:
			to += (to-other.pos).normalized()*dt
	move_enemy(m,(to-m.pos).slide(Vector3.UP))

func move_enemy(m,delta):
	for step in [delta,Vector3(delta.x,0,0),Vector3(0,0,delta.z)]:
		if step.length_squared()<.0000001: continue
		var to=m.pos+step
		if world.clear(m.pos,to) and not walled(m.pos,to):
			to.y=world.floor_y(to)
			m.pos=to
			m.moving=true
			break

func walled(from,to):
	var start=Vector2(from.x,from.z)
	var end=Vector2(to.x,to.z)
	if start.is_equal_approx(end): return false
	for f in hazards:
		if f.kind!="icewall": continue
		var center=Vector2(f.pos.x,f.pos.z)
		var closest=Geometry2D.get_closest_point_to_segment(center,start,end)
		# Permit a character caught in the initial formation to move out.
		if center.distance_to(closest)<minf(f.radius,start.distance_to(center))-.001: return true
	return false

func mob_name(m):
	if m.boss: return R.WARDENS[(depth-1)/4]
	return ("Blighted " if m.get("elite",false) else "")+R.NAMES.get(m.kind,"Crystal spider" if m.kind=="crystalspider" else m.kind.capitalize())

func hurt(id,power,sound="hurt",origin=null,enemy_actor=null):
	var a = actors[id]
	if a.hp<=0: return
	if origin!=null and a.get("dodge",0.0)>.085:
		grow(id,6,.28)
		return
	var n = maxf(1,power*[.65,1.0,1.34][difficulty]*40.0/(40+2*(a.armor+a.ward)))
	var facing=origin!=null and Vector3.FORWARD.rotated(Vector3.UP,a.yaw).dot((origin-a.pos).slide(Vector3.UP).normalized())>.12
	var perfect=false
	if facing and a.guard and a.st>=5 and a.attack<.55 and a.stagger<=0:
		var shield=R.shielding(a)
		perfect=a.parry>0
		a.st=maxf(0,a.st-(4 if perfect else (9 if shield else 15))*(.5 if R.perk(a,"guard") else 1.0))
		n*=maxf(.08,((.15 if a.job==0 else .33) if shield else .67)-.012*a.rank[4])
		if a.rank[4]>=5: a.st=minf(R.stamina(a),a.st+3)
		grow(id,4,1)
		sound="parry" if perfect else "guard"
		if perfect:
			a.parry=0.0
			a.riposte=1.25
			if R.perk(a,"answer"): a.mp=minf(R.mp(a),a.mp+4)
			if R.perk(a,"counter"): a.st=minf(R.stamina(a),a.st+14)
			if R.perk(a,"reflect"):
				for close in Arcana.nearby(self,a.pos,3.3):
					if not close.boss: close.stun=maxf(1.0,close.stun)
					Arcana.beam(self,a.pos+Vector3.UP,close.pos+Vector3.UP,"thunder")
					hit(id,close,4+depth,false)
		if enemy_actor!=null and flat(a.pos,origin)<2.8 and (perfect or (a.job==8 and shield)):
			enemy_actor.stun=.21 if enemy_actor.boss else .76
			enemy_actor.push=a.pos.direction_to(origin).slide(Vector3.UP)*(5.0 if a.job==8 else 2.0)
		if a.st<2: a.stagger=.8
		fx("metal",a.pos+Vector3.UP*1.18+a.pos.direction_to(origin)*.73)
	var loss=0 if perfect else maxi(1,roundi(n))
	if loss>0 and a.glass_time>0 and a.glass>0 and origin!=null:
		var stopped=mini(loss,a.glass)
		a.glass-=stopped
		loss-=stopped
		if a.glass<=0: Arcana.shatter(self,id)
		else: fx("glass",a.pos+Vector3.UP,"guard")
	a.hp=maxf(0,a.hp-loss)
	a.rest=6.0
	a.hurt=.25 if loss==0 else 1.0
	grow(id,5,n*.4)
	event(id,"Parry!" if perfect else "",sound,{"hurt":loss>0})
	if a.hp<=0:
		a.guard=false
		a.draw=0.0
		R.clear_coat(a)
		if online or actors.size()>1: death_cache(a)
		event("",a.tag+" has fallen","roar")

func death_cache(a):
	if a.items.is_empty() and a.gold==0 and a.bag==[0,0,0,0]: return
	prop("chest",a.pos)
	var box=objects[-1]
	box.owner_tag=a.tag
	box.contents=a.items.duplicate()
	box.coins=a.gold
	box.supplies=a.bag.duplicate()
	for key in a.worn.values(): modify(a,Catalog.item(key),-1)
	a.worn.clear()
	a.gold=0
	a.items.clear()
	a.cells.clear()
	a.bag=[0,0,0,0]
	a.wpn=0
	a.mp=minf(a.mp,R.mp(a))
	a.st=minf(a.st,R.stamina(a))
	add_prop(box)
	event("",a.tag+"’s pack lies where they fell","chest",{"ping":box.pos})

func find_target(a,reach=2.75,arc=.66):
	var closest = INF
	var found = -1
	var front = Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	for i in mobs.size():
		var m = mobs[i]
		if m.hp<=0: continue
		var d = (m.pos-a.pos).slide(Vector3.UP)
		var f = front.dot(d.normalized())
		var len=d.length()
		if reach>5.0:
			var allowance=clampf(atan2(.68,len)+.05,.085,.34)
			if f<cos(allowance): continue
		if absf(a.get("pitch",0.0))>.24:
			var torso=.44 if m.kind in ["rat","toad","leech","spider","slime","scarab"] else 1.09
			var y=atan2(m.pos.y+torso-a.pos.y-(1.08 if a.sneak else 1.45),len)
			if absf(y-a.pitch)>.16+atan2(1.12,len): continue
		var rating = d.length()*(1.4-f)
		if d.length()<=reach and (d.length()<.66 or f>=arc) and rating<closest and world.clear(a.pos,m.pos) and not walled(a.pos,m.pos):
			closest=rating
			found=i
	return found

func on_ice(pos):
	for f in hazards:
		if f.kind=="ice" and flat(f.pos,pos)<f.radius*.92 and absf(f.pos.y-pos.y)<.9: return true
	return false

func shallow_water(pos):
	var w=world.water_depth(pos)
	return w>.07 and w<.45 and pos.y<world.floor_y(pos)+w-.07

const WOOD=["bench","chair","throne","book","shelf","table"]

func ignite_wood(id,i):
	if i<0 or i>=world.features.size() or burning_feats.has(i) or feature_states[i]<=0: return
	var f=world.features[i]
	if f.kind not in WOOD: return
	burning_feats[i]={"t":4.5+rng.randf()*1.5,"id":id}
	fx("fire",f.base+Vector3.UP*.9,"ignite")
	event("","The wood catches fire","ignite",{"at":f.base})

func process_burning(dt):
	for i in burning_feats.keys():
		if i<0 or i>=world.features.size() or world.features[i].kind not in WOOD or feature_states[i]<=0:
			burning_feats.erase(i)
	burn_scan-=dt
	if burn_scan<=0.0:
		burn_scan=.45
		if hazards.is_empty() and burning_feats.is_empty() and not objects.any(func(o):return o.has("burn")): return
		# fire spreads to nearby wood
		for i in world.features.size():
			var f=world.features[i]
			if f.kind not in WOOD or feature_states[i]<=0 or burning_feats.has(i): continue
			for h in hazards:
				if h.kind=="fire" and flat(h.pos,f.base)<h.radius+.9 and world.clear(h.pos,f.base,i):
					ignite_wood(h.id,i)
					break
		for o in objects:
			if o.kind=="barrel" and not o.used and not o.has("burn"):
				for h in hazards:
					if h.kind=="fire" and flat(h.pos,o.pos)<h.radius+.8 and world.clear(h.pos,o.pos):
						o.burn=3.0+rng.randf()*1.5
						o.burn_owner=h.id
						fx("fire",o.pos+Vector3.UP*.5,"ignite")
						break
		for i in burning_feats.keys():
			var f=world.features[i]
			fx("fire",f.base+Vector3.UP*(.5+rng.randf()*.8),"")
			if hazards.size()<14 and rng.randf()<.4: field_at(burning_feats[i].id,f.base+Vector3(rng.randf()-.5,0,rng.randf()-.5)*.6,"fire",2+depth*.4,.3)
		for o in objects:
			if o.has("burn") and not o.used: fx("fire",o.pos+Vector3.UP*.5,"")
	for i in burning_feats.keys():
		burning_feats[i].t-=dt
		if burning_feats[i].t<=0.0:
			var f=world.features[i]
			feature_states[i]=0
			world.update_features(feature_states,0.0)
			fx("break_wood",f.base+Vector3.UP*.5,"collapse")
			if f.kind=="book" and actors.has(burning_feats[i].id): discovery(burning_feats[i].id)
			burning_feats.erase(i)
	for o in objects:
		if o.has("burn") and not o.used:
			o.burn-=dt
			if o.burn<=0.0:
				var who=o.get("burn_owner",me)
				if not actors.has(who) or actors[who].hp<=0: who=me
				if actors.has(who) and actors[who].hp>0: loot(who,o)
				else: o.used=true
				o.erase("burn")
				o.erase("burn_owner")

func flame_near(pos):
	for f in hazards:
		if f.kind=="fire" and flat(f.pos,pos)<f.radius+.7 and world.clear(pos,f.pos) and not walled(pos,f.pos): return true
	for i in world.features.size():
		var f=world.features[i]
		if f.kind in ["torch","sconce"] and feature_states[i]>0 and flat(f.pos,pos)<2.4 and world.clear(pos,f.pos,i) and not walled(pos,f.pos): return true
	return false

func extinguish(at):
	var steam=false
	for j in range(hazards.size()-1,-1,-1):
		var field=hazards[j]
		if field.kind=="fire" and flat(field.pos,at)<field.radius+.6:
			hazards.remove_at(j)
			steam=true
	for j in burning_feats.keys():
		if j<0 or j>=world.features.size():
			burning_feats.erase(j)
			continue
		if flat(world.features[j].base,at)<1.8:
			burning_feats.erase(j)
			steam=true
	for o in objects:
		if o.has("burn") and flat(o.pos,at)<1.8:
			o.erase("burn")
			o.erase("burn_owner")
			steam=true
	if steam: fx("steam",at,"splash")

func coat_arrow(id):
	var a=actors[id]
	if a.wpn!=5:
		event(id,"Ready a bow to light an arrow")
		return
	if a.get("coat","")=="fire":
		R.clear_coat(a)
		event(id,"You let the flame die")
	elif a.get("coat","")!="":
		event(id,"Your arrows are already coated")
	elif a.swimming:
		event(id,"Surface before lighting your arrows")
	elif R.burning(a) or flame_near(a.pos):
		a.coat="fire"
		a.coat_n=3
		a.coat_t=14.0
		fx("fire",a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*.45+Vector3.UP*1.15,"ignite")
		event(id,"You touch an arrow to the flame   •   3 shots","ignite")
	else: event(id,"Raise your light or stand by a flame")

func cast_hand(id,hand):
	var a=actors[id]
	var use=a.spell if hand=="R" else a.spell_l
	if use<0 or use not in a.spells:
		event(id,"Nothing in your left hand" if hand=="L" else "Spell unavailable")
		return
	strike(id,true,hand)

func next_left(id):
	var a=actors[id]
	var opts=[-1]
	opts.append_array(a.spells)
	a.spell_l=opts[(opts.find(a.get("spell_l",-1))+1)%opts.size()]
	event(id,"Left hand: "+("empty" if a.spell_l<0 else R.SPELL_NAMES[a.spell_l]))

func ice_wall(id,pos):
	var a=actors[id]
	if flat(pos,a.pos)<2.2: pos=a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*2.2
	if not world.cells.has(world.cell(pos)): return
	pos.y=world.floor_y(pos)
	var walls=0
	for j in range(hazards.size()-1,-1,-1):
		if hazards[j].kind=="icewall":
			walls+=1
			if walls>=2: hazards.remove_at(j)
	if hazards.size()>=16: hazards.pop_front()
	hazards.append({"kind":"icewall","pos":pos,"id":id,"life":16.0,"radius":1.25,"power":0,"tick":0.0})
	fx("frost",pos+Vector3.UP*.6,"ice")
	event(id,"The water freezes into a wall of ice","ice")

func spell_combo(id,m,s,damage):
	var a=actors[id]
	var wet=soaked(m)
	match s:
		7:
			m.wet=8.0
			if m.get("ticks",0)>0 and m.get("dot_kind","")=="fire":
				m.ticks=0
				fx("steam",m.pos+Vector3.UP*.9,"splash")
			if not m.boss: m.push=a.pos.direction_to(m.pos).slide(Vector3.UP)*1.9
			m.slow=maxf(m.slow,.6)
			fx("splash",m.pos+Vector3.UP*.9,"splash")
		2:
			if wet:
				if m.boss: m.stun=maxf(m.stun,1.2)
				else:
					m.frozen=3.5
					m.stun=3.5
					m.fresh_freeze=true
				m.wet=0.0
				damage=roundi(damage*1.5)
				fx("frost",m.pos+Vector3.UP*.9,"ice")
				event(id,"Frozen solid   •   strike it to shatter","ice")
		3:
			if wet:
				damage=roundi(damage*1.6)
		1:
			if wet:
				m.wet=0.0
				damage=roundi(damage*.6)
				fx("steam",m.pos+Vector3.UP*.9,"splash")
				for b in mobs:
					if b!=m and b.hp>0 and flat(m.pos,b.pos)<3.0 and world.clear(m.pos,b.pos) and not walled(m.pos,b.pos):
						b.stun=maxf(b.stun,.8)
						hit(id,b,roundi(damage*.5),false)
				event(id,"Scalding steam","splash")
	return damage

func soaked(m):
	return m.get("wet",0.0)>0.0 or world.water_depth(m.pos)>.12

func spell_error(a,s,target=-2):
	if s in R.Book.TARGETED and target==-2:
		target=find_target(a,18,.965)
		if target>=0 and aim(a,18).dist+.18<flat(a.pos,mobs[target].pos): target=-1
	return R.cast_error(a,s,target>=0 and mobs[target].kind!="harrow")

func strike(id,magic,hand="R"):
	var a = actors[id]
	var left_hand=magic and hand=="L"
	var timer="cd_l" if left_hand else "cd"
	if a[timer]>(.018 if id==me else .045): return
	var w = a.wpn
	var s = a.spell_l if left_hand else a.spell
	var twin = magic and R.twin(a,s)
	var ranged = magic or w in [3,5]
	if a.guard or a.stagger>0 or a.get("dodge",0.0)>0: return
	var reach=18.0 if ranged else (3.18 if R.two_handed(a) else (2.72 if "weapon" in a.worn else 1.9))
	var i=find_target(a,reach,.965 if ranged else .62)
	var contact=aim(a,reach)
	if i>=0 and contact.dist+.18<flat(a.pos,mobs[i].pos): i=-1
	if magic and s not in a.spells: return
	if magic:
		var spend=R.cost(a,s)
		if a.mp<spend:
			event(id,"Not enough mana")
			return
		var err=spell_error(a,s,i)
		if err!="":
			event(id,err)
			return
		a.mp -= spend
		a.mana_wait=1.35
		a.cast=1.0
		a[timer]=R.cast_gap(a,s)
		a.last_hand=hand
		event(id,"",R.sound(s))
		if s>=8:
			Arcana.cast(self,id,s,i,contact,hand)
			return
		if s==4:
			for ally in actors.values():
				if ally.hp>0 and (ally==a or (a.job==4 and flat(a.pos,ally.pos)<7)):
					ally.hp=minf(R.hp(ally),ally.hp+18+a.stats[3]*2+a.rank[9]*2+(10 if a.rank[9]>=5 else 0)+(14 if R.perk(a,"grace") else 0))
			grow(id,9,1)
			fx("heal",a.pos+Vector3.UP*.73)
			return
		if s==6:
			a.stealth=6.0+a.rank[10]*.5+(4 if a.rank[10]>=5 else 0)+(5 if R.perk(a,"veil") else 0)
			grow(id,10,1)
			fx("shadow",a.pos+Vector3.UP*.54)
			event(id,"Veiled in shadow")
			return
	else:
		a.draw=0.0
		a.attack=1.0
		a.cd=R.speed(a)
		event(id,"",R.WEAPONS[w])
	a.noise=1.55
	var coat=a.get("coat","") if (w==5 and not magic) else ""
	var end=contact.point if i<0 else mobs[i].pos+Vector3.UP*(.42 if mobs[i].kind in ["crawler","rat","spider","leech"] else 1.05)
	if ranged:
		var eye=a.pos+Vector3.UP*(1.08 if a.sneak else 1.45)
		var side=-.21 if left_hand else .21
		var offset=Vector3(side,-.115,-.52)
		if w==5 and not magic and Catalog.weapon_shape(a.worn.get("weapon",15))!="crossbow":
			# A fully drawn shaft meets the reticle on the optical axis.
			offset=Vector3(0,-.011,-.53)
		var muzzle=eye+offset.rotated(Vector3.RIGHT,a.pitch).rotated(Vector3.UP,a.yaw)
		event("","","",{"ray":[muzzle,end,R.SPELLS[s] if magic else (coat if coat!="" else R.WEAPONS[w])]})
	if magic and s==7:
		a.hose_pt=end
		a.hose_t=2.2
		extinguish(end)
	var steam=magic and s==1 and i>=0 and soaked(mobs[i])
	if magic and s in [1,2,3] and not steam and (i>=0 or contact.kind!="icewall"):
		var at=end
		if i<0 and a.pitch>=-.12 and contact.kind in ["wall","air"]: at=a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*minf(4.6,contact.dist)
		if contact.kind=="feature" and i<0: at=at.move_toward(a.pos,.58)
		if s==2 and i<0 and a.get("hose_t",0.0)>0.0 and flat(end,a.get("hose_pt",end))<3.5:
			ice_wall(id,a.hose_pt)
			a.hose_t=0.0
		field_at(id,at,["","fire","ice","shock"][s],3+a.stats[3]*.7+a.rank[8],1.35 if twin else 1.0)
	if coat!="":
		a.coat_n-=1
		if a.coat_n<=0:
			R.clear_coat(a)
			event(id,"Your arrows are plain again")
	if i<0:
		if magic and s==7: return
		if contact.kind=="icewall":
			if (magic and s==1) or coat=="fire":
				hazards.remove_at(contact.key)
				fx("steam",contact.point,"splash")
			else: fx("frost",contact.point,"ice")
			return
		if coat!="" and contact.kind in ["wall","feature","object"]:
			var spot=contact.point.move_toward(a.pos,.58)
			if coat=="fire": field_at(id,spot,"fire",3+depth*.6,.3)
			elif coat=="frost": field_at(id,spot,"ice",3+depth*.4,.4)
		contact["coat"]=coat
		impact(id,contact,roundi(9+2*a.stats[3]+a.level) if magic else R.atk(a),w==5 and not magic)
		a.stealth=0.0
		return
	var m = mobs[i]
	if m.kind=="harrow":
		repel(m,id)
		return
	var damage = R.atk(a)
	if magic:
		damage = [10,16,12,14,0,9,0,3][s]+a.stats[3]*2+2*a.rank[8]+a.level
		# Tidal hose pulses three times as often as a bolt and primes combos.
		if s==7: damage=3+roundi(a.stats[3]*.35+a.rank[8]*.5+a.level*.25)
		grow(id,8,1)
		if a.rank[8]>=5: damage=roundi(damage*1.12)
		if s==0 and not m.boss and m.kind in ["rat","toad","scarab","slime","spider","bat","leech"] and flat(m.pos,a.pos)<4:
			m.stun=maxf(m.stun,.56)
			m.push=a.pos.direction_to(m.pos).slide(Vector3.UP)*3.1
		if s==2:
			m.slow=4.0
			if R.perk(a,"chill"): damage=roundi(damage*1.3)
		if s==3 and R.perk(a,"storm"): damage=roundi(damage*1.25)
		if s==5:
			a.hp=minf(R.hp(a),a.hp+damage*(1.04 if a.job==7 else .52))
			grow(id,9,1)
		if twin: damage=roundi(damage*1.7)
		damage=spell_combo(id,m,s,damage)
	else:
		grow(id,R.SCHOOLS[w],1)
		if not ranged and not m.boss:
			m.push=a.pos.direction_to(m.pos).slide(Vector3.UP)*((3.6 if w in [1,4] else 1.67)+(1.55 if a.race==6 else 0.0))
		if not ranged and not m.boss and on_ice(m.pos):
			m.push*=2.7
			m.stun=maxf(m.stun,.7)
			fx("frost",m.pos+Vector3.UP*.2,"ice")
		if a.job==6 and a.riposte>0:
			damage*=2
			a.riposte=0.0
		if a.job==5 and w==5 and flat(a.pos,m.pos)>=6: damage=roundi(damage*1.3)
		if not ranged and a.get("sprint",false) and a.st>=18:
			a.st-=18
			damage=roundi(damage*1.4)
			if not m.boss:
				m.stun=.36
				m.push=a.pos.direction_to(m.pos).slide(Vector3.UP)*5.1
		if w==1 and a.rank[1]>=5 and m.hp==m.max: damage=roundi(damage*1.3)
		if w==5 and a.rank[3]>=5 and flat(a.pos,m.pos)>6: damage=roundi(damage*1.25)
		if "weapon" in a.worn:
			var item=Catalog.item(a.worn.weapon)
			if item.has("perk"): damage=VaultGear.weapon(self,id,m,damage,item.perk)
			match item.effect:
				"fire","venom","bleed":
					m.dot=item.tier+1
					m.ticks={"fire":2,"venom":4,"bleed":3}[item.effect]
					m.dot_kind=item.effect
					m.delay=.38
					m.source=id
				"lifesteal": a.hp=minf(R.hp(a),a.hp+item.tier)
				"arcane": a.mp=minf(R.mp(a),a.mp+item.tier)
				"holy":
					if m.kind in ["wraith","skeleton","king","boneking"]: damage*=2
				"execute":
					if m.hp<m.max*.3: damage*=2
				"shock": m.stun=.32
				"frost": m.slow=3.0
	match coat:
		"fire":
			m.dot_kind="fire"
			m.dot=2+int(depth/4)
			m.ticks=4
			m.delay=.38
			m.source=id
			fx("fire",m.pos+Vector3.UP*1.0,"ignite")
		"venom":
			m.dot_kind="venom"
			m.dot=2+int(depth/5)
			m.ticks=7
			m.delay=.38
			m.source=id
			fx("venom",m.pos+Vector3.UP*1.0)
		"frost":
			m.slow=maxf(m.slow,4.5)
			field_at(id,m.pos,"ice",3+depth*.4,.45)
			fx("frost",m.pos+Vector3.UP*.9,"ice")
	if (magic and s in [1,3] and not steam) or (not magic and w==1):
		var left=2
		for b in mobs:
			if b==m or b.hp<=0: continue
			var conductive=magic and s==3 and soaked(m) and soaked(b)
			var radius=7.0 if conductive else (4.0 if s==3 and magic else 2.25)
			if flat(m.pos,b.pos)<radius and world.clear(b.pos,m.pos) and not walled(b.pos,m.pos):
				if magic and s==3:
					b.stun=maxf(b.stun,1.6 if conductive else 1.1)
					event("","","arc",{"at":b.pos})
					event("","","",{"ray":[end,b.pos+Vector3.UP,"thunder"]})
				hit(id,b,roundi(damage*(.7 if conductive else .63)),false)
				left-=1
				if left==0: break
	if magic and s==3: m.stun=1.1
	var blade_bonus=10 if not magic and w in [0,2] and a.rank[0]>=5 else 0
	var crit = rng.randi_range(1,100)<=R.crit(a)+blade_bonus
	if (a.sneak and not m.angry) or a.stealth>0:
		damage*=3 if a.job==2 else 2
		if R.perk(a,"ambush"): damage=roundi(damage*1.25)
		if a.rank[7]>=5: a.st=R.stamina(a)
		grow(id,7,2)
	a.stealth=0.0
	var cut=target_limb(a,m) if not magic and w in [0,1,2] else ""
	hit(id,m,roundi(damage*(1.65 if crit else 1.0)),crit,cut)

func hit(id,m,dmg,crit,limb="",echoable=true):
	if m.hp<=0 or m.kind=="harrow": return
	if m.get("frozen",0.0)>0.0:
		if m.get("fresh_freeze",false): m.fresh_freeze=false
		else:
			dmg=roundi(dmg*2.2)
			m.frozen=0.0
			m.stun=0.0
			fx("frost",m.pos+Vector3.UP*.9,"shatter")
			event(id,"Shattered!","shatter")
	if not m.has("lost"): m.lost=[]
	var fresh_cut=limb!="" and limb not in m.lost
	if fresh_cut and not m.boss and m.kind in ["husk","skeleton","plague","flesh","goblin","troll","ogre","crawler"] and limb not in m.lost:
		if limb=="head" and m.hp<=dmg*1.3:
			m.lost.append(limb)
			dmg=maxi(dmg,ceili(m.hp))
		elif limb!="head" and dmg>=m.max*.15:
			m.lost.append(limb)
			m.stun=.47
	if fresh_cut and limb in m.lost:
		if m.kind!="skeleton":
			m.bleed=4.7
			m.blood_tick=.55
			m.cut_by=id
		fx("bone" if m.kind=="skeleton" else "sever",m.pos+Vector3.UP*(1.65 if limb=="head" else (.48 if "leg" in limb else 1.14)),"bone" if m.kind=="skeleton" else "blood")
	elif m.hp>dmg: fx("bone" if m.kind in ["skeleton","boneking"] else "blood",m.pos+Vector3.UP*.95)
	m.hp=maxf(0,m.hp-dmg)
	if echoable and m.get("brand",0.0)>0: Arcana.echo(self,id,m,dmg)
	m.angry=true
	m.target=id
	m.memory=5.0
	m.hurt=1.0
	if not m.boss and actors[id].wpn==4 and actors[id].attack>0: m.stun=maxf(m.stun,.43 if actors[id].rank[2]>=5 else .23)
	event(id,"","hit",{"hit":m.pos,"amount":dmg,"crit":crit})
	if m.hp>0:
		if m.boss and not m.rage and m.hp<m.max*.5:
			m.rage=true
			m.clock=.2
			event("",mob_name(m)+" is enraged","roar")
		return
	m.fall=0.0
	if actors[id].hp>0 and actors[id].race==5: actors[id].hp=minf(R.hp(actors[id]),actors[id].hp+5)
	event("","",m.kind,{"burst":m.pos,"kind":m.kind,"at":m.pos})
	if m.boss:
		ward=false
		sigils.clear()
		event("","Warden defeated   •   The seal breaks","bell")
	for pid in actors:
		var p = actors[pid]
		if p.hp<=0: continue
		p.kills+=1
		if R.perk(p,"gilt"): p.gold+=2
		if R.perk(p,"mend"): p.hp=minf(R.hp(p),p.hp+2)
		p.gold+= (38 if m.boss else rng.randi_range(2,6))+(3 if p.race==8 else 0)
		if (m.boss or rng.randf()<.31) and p.items.size()<24:
			var reward=Catalog.roll(rng,depth+int(m.boss))
			p.items.append(reward)
			event(pid,"Found "+Catalog.item(reward).name,"loot")
		earn(pid,95 if m.boss else 14+depth*2)
		if p.quest>=0:
			p.quest+=1
			if p.quest==3: event(pid,"Bounty complete   •   Speak to Edda","loot")
		if m.boss:
			p.talents+=1
			p.bag[0]+=1
	if depth==20 and m.boss:
		transition=true
		event("","","level",{"finish":"victory"})

func nearby(a,merchant=false):
	var best=INF
	var selected=-1
	var front=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	for i in objects.size():
		var o=objects[i]
		if o.used or o.get("hostile",false): continue
		if o.has("panel") and (o.panel<0 or o.panel>=feature_states.size() or feature_states[o.panel]>0): continue
		if merchant and o.kind not in ["merchant","pedlar","herbalist"]: continue
		var line=(o.pos-a.pos).slide(Vector3.UP)
		var dist=line.length()
		if dist>2.95 or absf(o.pos.y-a.pos.y)>2.35: continue
		if o.kind=="chest" and a.pos.y-o.pos.y>1.15 and world.water_depth(o.pos)>2.5: continue
		var score=dist
		if not merchant and dist>.38:
			var tall=o.kind in R.VILLAGERS or o.kind in ["portal","shrine","echo","rest","chime"]
			var width=.72 if tall else (.56 if o.kind in ["chest","barrel","trap","stash"] else .33)
			var along=line.dot(front)
			var side=(line-along*front).length()
			if along<0 or side>width+dist*.066 or along<dist*.69: continue
			var height=1.6 if o.kind=="chime" else 1.19 if tall else (.12 if o.kind=="trap" else .56)
			var target=atan2(o.pos.y+height-a.pos.y-(1.08 if a.sneak else 1.45),dist)
			var pitch=absf(target-a.pitch)
			var tolerance=atan2(1.16 if tall else .84,dist)+.15
			if pitch>tolerance: continue
			score=dist*.14+side/width+pitch*.53
		if score<best and world.clear(a.pos,o.pos) and not walled(a.pos,o.pos):
			best=score
			selected=i
	return selected

func fallen(a):
	for id in actors:
		if actors[id].hp<=0 and a.pos.distance_to(actors[id].pos)<2.75 and world.clear(a.pos,actors[id].pos) and not walled(a.pos,actors[id].pos):
			return id
	return ""

func loot(id,o):
	var a=actors[id]
	var msg=""
	if o.kind=="chime" or (o.has("score") and not o.has("contents")):
		Belfry.tune(self,id,o)
		return
	match o.kind:
		"portal":
			if ward:
				event(id,"Defeat %s to break the seal"%R.WARDENS[(depth-1)/4])
			elif id!=me:
				event(id,"The host opens the way down")
			elif online and not app.party_ready(): return
			elif depth<20:
				transition=true
				app.descend.call_deferred()
			return
		"stash":
			event(id,"","",{"page":"vault"})
			return
		"rest":
			R.fill(a)
			event(id,"Rested at the Copper Bell   •   All vitals restored","bell")
			return
		"smith","healer","scholar":
			event(id,"","",{"page":o.kind})
			return
		"merchant","pedlar","herbalist":
			a.shop=objects.find(o)
			if a.quest>=3 and o.kind=="merchant":
				a.gold+=20+depth
				a.quest=-1
				earn(id,30)
				event(id,"Bounty claimed   •   +%d gold"%(20+depth),"loot")
			event(id,"","",{"page":"shop"})
			return
		"echo":
			event(id,"","bell",{"page":"echo"})
			return
		"lore":
			if not a.notes.has(depth):
				a.notes.append(depth)
				earn(id,9)
			event(id,"","bell",{"page":"note"})
			return
		"drop":
			if a.items.size()>=24:
				event(id,"Your pack is full")
				return
			a.items.append(o.item)
			var found=Catalog.item(o.item)
			if found.kind=="weapon":
				var slot=R.WEAPONS.find(found.base)
				a.gear[slot]=maxi(a.gear[slot],1)
			msg="Found "+Catalog.item(o.item).name
		"chest":
			a.chest=objects.find(o)
			if not o.has("contents"):
				var level=mini(20,depth+(4 if o.get("secret",false) else 0))
				o.coins=rng.randi_range(3,10)+level
				o.contents=[Catalog.roll(rng,level),Catalog.roll(rng,level),Catalog.roll(rng,level)]
				if a.opened==0 and depth==1:
					o.contents[0]=15 if a.wpn!=5 else 0
					o.contents[1]=18+rng.randi_range(0,9)
					if a.wpn!=0 or a.worn.get("weapon",0)!=2: o.contents[2]=2
				if o.get("secret",false): o.coins+=15
			event(id,"","chest",{"page":"chest","chest":a.chest})
			return
		"barrel":
			var gold = rng.randi_range(3,10)+depth
			a.gold+=gold
			fx("break_wood",o.pos+Vector3.UP*.52,"collapse")
			msg="+%d gold"%gold
			if a.items.size()<24:
				var reward=Catalog.roll(rng,depth)
				a.items.append(reward)
				event(id,"Found "+Catalog.item(reward).name)
			var i=rng.randi_range(0,3)
			a.bag[i]+=1
			msg+="    "+R.ITEM_NAMES[i]
		"trap":
			grow(id,7,2)
			msg="Trap disarmed   •   +8 XP"
			earn(id,8)
		"coin":
			a.gold+=6+depth
			msg="+%d gold"%(6+depth)
		"potion":
			a.bag[0]+=1
			msg="Healing draught"
		"shrine":
			a.talents+=1
			R.fill(a)
			msg="Shrine blessing   •   Vitals restored   •   +1 skill point"
	o.used=true
	event(id,msg,"loot")

func take_chest(id,code,wide=false):
	var a=actors[id]
	var idx=int(code/(100 if wide else 10))
	var slot=code%(100 if wide else 10)
	var all_items=not wide and slot==9
	if idx!=a.chest or idx<0 or idx>=objects.size(): return
	var o=objects[idx]
	if o.used or o.kind!="chest" or not o.has("contents") or o.pos.distance_to(a.pos)>3.2 or (a.pos.y-o.pos.y>1.15 and world.water_depth(o.pos)>2.5) or not world.clear(a.pos,o.pos) or walled(a.pos,o.pos):
		event(id,"Chest unavailable","",{"page":"play"})
		return
	if not all_items and (slot>=o.contents.size() or o.contents[slot]<0): return
	var total=o.coins
	if o.coins>0:
		a.gold+=o.coins
		o.coins=0
		if not o.has("owner_tag"):
			a.opened+=1
			if R.perk(a,"lamp"): a.sight=maxf(a.sight,10)
			earn(id,12)
	if o.has("supplies"):
		for j in a.bag.size(): a.bag[j]+=o.supplies[j]
		o.erase("supplies")
		event(id,"Recovered supplies","loot")
	var claimed=[]
	for k in o.contents.size():
		var key=o.contents[k]
		if (not all_items and slot!=k) or key<0: continue
		if a.items.size()>=24:
			event(id,"Your pack is full")
			break
		a.items.append(key)
		var item=Catalog.item(key)
		if item.kind=="weapon":
			var w=R.WEAPONS.find(item.base)
			a.gear[w]=maxi(a.gear[w],1)
		o.contents[k]=-1
		claimed.append(item.name)
	var summary="Took "+claimed[0] if claimed.size()==1 else str(claimed.size())+" items" if claimed.size()>1 else ""
	if total: summary+=("   •   " if summary!="" else "")+"+%d gold"%total
	if summary!="": event(id,summary,"loot")
	o.used=o.contents.all(func(key): return key<0)
	if o.used:
		a.chest=-1
		event(id,"","",{"page":"play"})

func consume(id,i):
	var a=actors[id]
	if a.bag[i]<=0:
		event(id,"No "+R.ITEM_NAMES[i].to_lower()+" left")
		return
	if i==2 and a.race==4:
		event(id,"The dead have no appetite")
		return
	if (i==1 and a.mp>=R.mp(a)) or (i in [0,2] and a.hp>=R.hp(a)) or (i==3 and a.mapped):
		event(id,"Already full" if i!=3 else "Already charted")
		return
	if a.rank[11]<5 or rng.randf()>.18: a.bag[i]-=1
	else: event(id,"Alchemy   •   Saved a dose")
	var factor=1+.05*a.rank[11]+(.35 if a.job==9 else 0.0)
	match i:
		0: a.hp=minf(R.hp(a),a.hp+factor*(34+2*a.level))
		1: a.mp=minf(R.mp(a),a.mp+factor*29)
		2: a.hp=minf(R.hp(a),a.hp+factor*16)
		3: a.mapped=true
	grow(id,11,1)
	event(id,R.ITEM_NAMES[i]+" used","drink")

func buy(id,i):
	var a=actors[id]
	if nearby(a,true)==-1: return
	var price=trade_price(a,i)
	if a.gold<price:
		event(id,"You need more gold")
		return
	if i==4 and "weapon" not in a.worn:
		event(id,"Equip a weapon to temper first")
		return
	if i==6 and a.spells.size()>=R.SPELLS.size() or i==5 and a.armor>=12:
		event(id,"Already mastered")
		return
	a.gold-=price
	match i:
		4: a.gear[a.wpn]+=1
		5: a.armor+=1
		6:
			var s=R.Book.learned_order(a)[0]
			a.spells.append(s)
			a.spell=s
			event(id,"Learned   •   "+R.SPELL_NAMES[s],"loot")
			return
		7: a.talents+=1
		_: a.bag[i]+=1
	event(id,"Purchased   •   "+R.OFFERS[i],"loot")

func act(id,cmd,i=0):
	if transition or not actors.has(id): return
	var a=actors[id]
	if a.hp<=0 or i<0: return
	match cmd:
		"Leap":
			if not a.swimming and a.st>=R.jump_cost(a) and a.stagger<=0 and a.pos.y-world.floor_y(a.pos)<.62:
				a.st-=R.jump_cost(a)
		"Dodge":
			if a.stagger>0 or a.swimming or a.dodge_cd>.015 or a.st<R.evade_cost(a) or a.pos.y-world.floor_y(a.pos)>.62: return
			a.guard=false
			a.parry=0.0
			a.draw=0.0
			a.dodge=.24
			a.dodge_cd=R.evade_wait(a)
			a.st-=R.evade_cost(a)
			a.noise=maxf(a.noise,.38)
		"chest": take_chest(id,i)
		"take_slot": take_chest(id,i,true)
		"pickup":
			if i<objects.size():
				var o=objects[i]
				if o.kind in ["potion","coin"] and not o.used and a.pos.distance_to(o.pos)<1.15 and world.clear(a.pos,o.pos) and not walled(a.pos,o.pos): loot(id,o)
		"move_item":
			var src=i/100
			var dest=i%100
			if src<a.items.size() and dest<24:
				var grid=R.sync_cells(a)
				if grid[dest]>=0: a.cells[grid[dest]]=a.cells[src]
				a.cells[src]=dest
		"memory":
			var chapter=int((depth-1)/4)
			var pos=nearby(a)
			if i>1 or pos<0 or objects[pos].kind!="echo" or chapter in a.memories: return
			if i==1 and a.items.size()>=24:
				event(id,"Make room in your pack first")
				return
			a.memories.append(chapter)
			var msg="Memory restored   •   +1 to all attributes"
			if i==0:
				for k in 5: a.stats[k]+=1
				R.fill(a)
			else:
				var key=mini(4,chapter+1)*Catalog.PER_TIER+rng.randi_range(50,59)
				a.items.append(key)
				msg="Memory restored   •   "+Catalog.item(key).name
			event(id,msg,"secret",{"page":"play"})
		"Offhand":
			if R.two_handed(a) and a.wpn!=5:
				event(id,"Both hands are occupied")
				return
			a.light=not a.light
			event(id,"Light raised" if a.light else ("Shield ready" if "shield" in a.worn else "Light concealed"),"guard")
		"Attack": strike(id,false)
		"Cast": cast_hand(id,"R")
		"Cast left": cast_hand(id,"L")
		"Next left spell": next_left(id)
		"Coat": coat_arrow(id)
		"Use":
			var ally=fallen(a)
			if ally!="":
				actors[ally].hp=R.hp(actors[ally])*.4
				event("",a.tag+" revived "+actors[ally].tag,"level")
				return
			var target=interaction(a)
			if target>=0: loot(id,objects[target])
			elif target< -1: use_feature(id,-target-2)
		"Next spell": a.spell=a.spells[(a.spells.find(a.spell)+1)%a.spells.size()]
		"Quick heal": consume(id,0)
		"Quick mana": consume(id,1)
		"item":
			if i<4: consume(id,i)
		"stat":
			if i<5 and a.points>0:
				a.points-=1
				a.stats[i]+=1
				if i==2: a.hp+=6
				if i==3: a.mp+=5
		"skill":
			if i<12 and a.talents>0 and a.rank[i]<20:
				a.talents-=1
				a.rank[i]+=1
		"equip":
			if i<6:
				var key=R.weapon_in_pack(a,i)
				if key<0: return
				a.worn.weapon=key
				modify(a,Catalog.item(key),1)
		"service":
			if town: service(id)
		"deposit","take":
			var k=nearby(a)
			if town and k>=0 and objects[k].kind=="stash":
				if cmd=="deposit" and i<a.items.size() and a.stash.size()<24:
					if a.items[i] in a.worn.values():
						event(id,"Unequip this first")
					else: a.stash.append(R.remove_item(a,i))
				elif cmd=="take" and i<a.stash.size() and a.items.size()<24:
					a.items.append(a.stash.pop_at(i))
		"expend":
			if i<a.items.size() and R.slot_for(Catalog.item(a.items[i]))=="light":
				if a.worn.get("light",-1)==a.items[i]: a.worn.erase("light")
				use_loot(id,i,"expend")
		"activate","sell","drop":
			if i<a.items.size(): use_loot(id,i,cmd)
		"spell":
			if i in a.spells: a.spell=i
		"spell_l":
			if i==R.SPELLS.size(): a.spell_l=-1
			elif i in a.spells: a.spell_l=i
		"buy":
			if i<8: buy(id,i)
		"Signal": event("",a.tag+"   •   Rally on me!","bell",{"ping":a.pos})


func use_loot(id,i,cmd):
	var a=actors[id]
	var key=a.items[i]
	var item=Catalog.item(key)
	var equipped=key in a.worn.values() and i==a.items.find(key)
	if cmd not in ["activate","expend"]:
		if equipped and cmd=="sell":
			event(id,"Unequip this item first")
			return
		if cmd=="sell":
			if nearby(a,true)<0:
				event(id,"Move closer to a trader")
				return
			a.gold+=maxi(1,item.price/2)
		else:
			if objects.size()>=128:
				event(id,"Too many items on this floor")
				return
			if equipped:
				modify(a,item,-1)
				a.worn.erase(R.slot_for(item))
				if item.kind=="weapon": a.wpn=0
				a.hp=minf(a.hp,R.hp(a))
				a.mp=minf(a.mp,R.mp(a))
			var dest=a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*1.17
			prop("drop",dest if world.clear(a.pos,dest) and not walled(a.pos,dest) else a.pos)
			objects[-1].item=key
			add_prop(objects[-1])
		R.remove_item(a,i)
		return
	var slot=R.slot_for(item)
	if slot!="" and cmd!="expend":
		if slot=="weapon" and equipped: a.draw=0.0
		if not equipped and R.two_handed(a) and (slot=="shield" or (slot=="light" and a.wpn!=5)):
			event(id,"Choose a one-handed weapon first")
			return
		if slot in a.worn:
			modify(a,Catalog.item(a.worn[slot]),-1)
			a.worn.erase(slot)
			if slot=="weapon": a.wpn=0
		if not equipped:
			a.worn[slot]=key
			if slot=="light": a.light=true
			modify(a,item,1)
		a.hp=minf(a.hp,R.hp(a))
		a.mp=minf(a.mp,R.mp(a))
		event(id,("Removed " if equipped else "Equipped ")+item.name,"loot")
		return
	if item.kind=="food" and a.race==4:
		event(id,"The dead have no appetite")
		return
	if item.effect in ["teach","provision"]:
		VaultGear.use(self,id,item)
		if item.kind!="tool": grow(id,11,1)
		R.remove_item(a,i)
		return
	var n=roundi(item.power*(1.35 if a.job==9 and item.kind=="potion" else 1.0))
	match item.effect:
		"health": a.hp=minf(R.hp(a),a.hp+n)
		"mana": a.mp=minf(R.mp(a),a.mp+n)
		"stamina": a.st=minf(R.stamina(a),a.st+n)
		"restore":
			a.hp=minf(R.hp(a),a.hp+n)
			a.mp=minf(R.mp(a),a.mp+n)
			a.st=minf(R.stamina(a),a.st+n)
		"stealth": a.stealth=float(n)
		"speed": a.haste=float(n)
		"gold": a.gold+=n
		"xp": earn(id,n)
		"skill": a.talents+=n
		"map": a.mapped=true
		"temper": a.gear[a.wpn]+=n
		"heal":
			fx("heal",a.pos+Vector3.UP*.67,"heal")
			for ally in actors.values():
				if ally.hp>0: ally.hp=minf(R.hp(ally),ally.hp+n)
		"coat_venom","coat_frost":
			if a.wpn!=5:
				event(id,"Ready a bow first")
				return
			a.coat="venom" if item.effect=="coat_venom" else "frost"
			a.coat_n=n
			a.coat_t=90.0
			fx("venom" if a.coat=="venom" else "frost",a.pos+Vector3.UP*.9)
			event(id,"Arrows coated in "+("venom" if a.coat=="venom" else "rime")+"   •   "+str(n)+" shots","drink")
			R.remove_item(a,i)
			grow(id,11,1)
			return
		"fire":
			fx("fire",a.pos+Vector3.UP*.53,"ignite")
			for m in mobs:
				if m.hp>0 and flat(m.pos,a.pos)<6 and world.clear(a.pos,m.pos): hit(id,m,n,false)
	if item.kind!="tool": grow(id,11,1)
	R.remove_item(a,i)
	event(id,item.name+" used","drink")

func modify(a,item,signum):
	match item.kind:
		"weapon":
			if signum>0:
				a.wpn=R.WEAPONS.find(item.base)
				a.quick[a.wpn]=item.id
				a.draw=0.0
				if R.hands_needed(item)==2 and a.wpn!=5:
					a.worn.erase("light")
				if R.hands_needed(item)==2 and "shield" in a.worn:
					modify(a,Catalog.item(a.worn.shield),-1)
					a.worn.erase("shield")
				a.gear[a.wpn]=maxi(1,a.gear[a.wpn])
				a.hp=minf(a.hp,R.hp(a))
				a.mp=minf(a.mp,R.mp(a))
		"armor":
			a.ward+=signum*item.power
			a.stats[Catalog.TRAITS.find(item.effect)]+=signum*item.tier
		"relic": a.stats[Catalog.TRAITS.find(item.effect)]+=signum*item.power

func add_prop(_o):
	pass

func service(id):
	var a=actors[id]
	var i=nearby(a)
	if i<0: return
	match objects[i].kind:
		"smith":
			if "weapon" not in a.worn: event(id,"Equip a weapon first")
			elif a.gold<18: event(id,"You need more gold")
			elif a.trade==depth: event(id,"Harl needs another chapter to cool the forge")
			else:
				a.trade=depth
				a.gold-=18
				a.gear[a.wpn]+=2
				event(id,"Tempered in silver   •   Weapon +2","guard")
		"healer":
			if a.gold<15: event(id,"You need more gold")
			else:
				a.gold-=15
				a.bag[0]+=3
				event(id,"Received three draughts","drink")
		"scholar":
			var fresh=a.notes.size()-a.pages
			if fresh<=0: event(id,"Bring Orin more field notes")
			else:
				a.pages=a.notes.size()
				earn(id,fresh*12)
				event(id,"Recorded %d field notes   •   +%d XP"%[fresh,fresh*12],"bell")

func ritual(m,a):
	var goal=a.pos
	var targets=[goal]
	var radius=1.65
	match m.kind:
		"boneking":
			m.stun=1.0
			targets.append(m.pos)
		"bogqueen":
			m.hp=minf(m.max,m.hp+7)
			radius=2.35
		"foreman":
			var dir=m.pos.direction_to(goal)
			for i in [-1,1]: targets.append(goal+dir*2.6*i)
		"minotaur":
			m.slow=1.15
			for i in [-1,1]: targets.append(goal+Vector3(2.5*i,0,0))
		"king":
			for other in actors.values():
				if other!=a and other.hp>0: targets.append(other.pos)
			for i in 5: targets.append(goal+Vector3.FORWARD.rotated(Vector3.UP,TAU*i/5.0)*3.8)
	if m.rage:
		var side=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*2.9
		targets.append(goal+side)
		targets.append(goal-side)
	for pos in targets:
		if world.cells.has(world.cell(pos)):
			pos.y=world.floor_y(pos)
			sigils.append({"pos":pos,"time":1.05 if m.rage else 1.32,"radius":radius,"chill":m.kind=="bogqueen"})
	event("","Move out of the blood seals","trap")



const INTERACT={"chain":"Pull iron chain","skull":"Turn the grinning skull","door":"Open door","sconce":"Pull iron torch","stone":"Press loose stone","book":"Tug the red volume","wall":"Examine cracked wall"}

func trade_price(a,i):
	var k=nearby(a,true)
	if k>=0 and ((objects[k].kind=="herbalist" and i<4) or (objects[k].kind=="pedlar" and i>=4)):
		return maxi(1,roundi(R.PRICES[i]*.72))
	return R.PRICES[i]

func interaction(a):
	var obj=nearby(a)
	var distance=flat(objects[obj].pos,a.pos) if obj>=0 else 2.62
	var front=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	for i in world.features.size():
		var f=world.features[i]
		if feature_states[i]<=0 or f.kind not in INTERACT: continue
		var d=(f.pos-a.pos).slide(Vector3.UP)
		if d.length()>=distance or (front.dot(d.normalized())<.86 and d.length()>.66): continue
		if world.clear(a.pos,f.pos,i) and not walled(a.pos,f.pos):
			distance=d.length()
			obj=-i-2
	return obj

func prompt(a):
	if fallen(a)!="": return R.OBJECTS.revive
	var k=interaction(a)
	if k< -1: return INTERACT[world.features[-k-2].kind]
	if k<0: return ""
	var o=objects[k]
	if o.kind=="chime":
		var lock=Belfry.chest(self)
		if lock.is_empty(): return ""
		if lock.has("contents"): return "Play the "+Belfry.WORDS[o.voice].to_lower()+" bell"
		return "Ring the "+Belfry.WORDS[o.voice].to_lower()+" bell"
	if o.has("score") and not o.has("contents"): return "Read the lock   •   Ring the bells in order"
	if o.kind=="portal":
		if town: return "Leave Lowtown"
		if ward: return "Sealed by "+R.WARDENS[(depth-1)/4]
		if not online: return "Enter Lowtown" if depth%4==0 else "Descend to floor "+str(depth+1)
	if o.kind=="drop": return "Take "+Catalog.item(o.item).name
	if o.has("owner_tag"): return "Recover "+o.owner_tag+"’s pack"
	if o.kind=="chest" and o.has("contents"): return "Search chest"
	return R.OBJECTS.get(o.kind,o.kind.capitalize())

func use_feature(id,i):
	var f=world.features[i]
	if f.kind=="wall":
		event(id,"The mortar is brittle. Strike the cracked stones.","stone")
		return
	feature_states[i]=0
	world.update_features(feature_states,0)
	if f.kind=="door": event("","","door",{"at":f.pos})
	else: discovery(id)

func discovery(id):
	earn(id,18)
	grow(id,7,2)
	event("","A hidden way opens   •   "+actors[id].tag+" found a reliquary","secret")

func fx(kind,point,sound=""):
	event("","",sound,{"fx":kind,"at":point})

func field_at(id,pos,kind,power,size=1.0):
	if not world.cells.has(world.cell(pos)): return
	pos.y=world.floor_y(pos)
	var water=world.water_depth(pos)>.1
	var radius=1.83*size
	if water:
		pos.y+=world.water_depth(pos)
		if kind=="fire":
			fx("steam",pos,"splash")
			return
		radius=3.8*size
	if kind=="shock" and not water: return
	for i in range(hazards.size()-1,-1,-1):
		var old=hazards[i]
		if old.kind=="icewall" or old.kind in R.Book.PERSIST: continue
		if flat(old.pos,pos)<1.45*maxf(size,old.radius/1.83):
			hazards.remove_at(i)
			if (old.kind=="ice" and kind=="fire") or (kind=="ice" and old.kind=="fire"):
				fx("steam",pos,"splash")
				return
	var duration={"ice":7.0,"shock":1.25,"fire":4.8}[kind]
	if size<1.0: duration*=lerpf(.5,1.0,size)
	if kind=="fire" and actors.has(id) and actors[id].job==9: duration*=1.65
	if hazards.size()>=16: hazards.pop_front()
	hazards.append({"kind":kind,"pos":pos,"id":id,"life":duration,"radius":radius,"power":power,"tick":0.0})
	fx({"ice":"frost","fire":"fire","shock":"thunder"}[kind],pos+Vector3.UP*.19,{"ice":"ice","fire":"ignite","shock":"thunder"}[kind])

func process_traps(dt):
	if not hazards.is_empty(): Arcana.process_fields(self,dt)
	var lava_tick=floori((trap_clock-dt)*1.55)!=floori(trap_clock*1.55)
	if lava_tick:
		for id in actors:
			var a=actors[id]
			if world.surface(a.pos)=="lava" and a.pos.y-world.floor_y(a.pos)<.26: hurt(id,(4 if a.race==9 else 13)*(.5 if R.perk(a,"lava") else 1.0),"ignite")
	for o in objects:
		if o.kind!="trap" or o.used: continue
		# A pressure plate clicks only under weight. A jump clears both
		# the trigger and the blades. Rearm after the plate is released.
		var occupied=false
		for a in actors.values():
			if a.hp>0 and flat(a.pos,o.pos)<.81 and absf(a.pos.y-o.pos.y)<.21: occupied=true
		if not occupied:
			for m in mobs:
				if m.hp>0 and m.kind not in ["bat","wraith"] and flat(m.pos,o.pos)<.68 and absf(m.pos.y-o.pos.y)<.2:
					occupied=true
					break
		if not o.has("tripped"):
			o.rise=0.0
			if not occupied: continue
			o.tripped=trap_clock
			o.fired=false
			event("","","click",{"at":o.pos})
		var age=trap_clock-o.tripped
		o.rise=.06+.1*smoothstep(.0,.14,age)+.84*smoothstep(.14,.2,age)
		o.rise*=1.0-smoothstep(.49,.94,age)
		if age>=1.52 and not occupied: o.erase("tripped")
		if age<.17 or o.fired: continue
		o.fired=true
		fx("metal",o.pos+Vector3.UP*.19,"spikes")
		for id in actors:
			var a=actors[id]
			if flat(o.pos,a.pos)<.97 and absf(a.pos.y-o.pos.y)<.53: hurt(id,11+depth,"trap")
		for m in mobs:
			if m.hp>0 and flat(m.pos,o.pos)<.91 and absf(m.pos.y-o.pos.y)<.53: hit(me,m,10+depth,false)
	for i in range(hazards.size()-1,-1,-1):
		var field=hazards[i]
		if field.kind in R.Book.PERSIST: continue
		field.life-=dt
		field.tick-=dt
		if field.life<=0:
			hazards.remove_at(i)
			continue
		if field.kind=="icewall": continue
		if field.tick>0: continue
		field.tick=.38 if field.kind!="ice" else .15
		if field.kind!="ice":
			for id in actors:
				if field.id!="" and (field.id==id or not friendly): continue
				var a=actors[id]
				if flat(a.pos,field.pos)<field.radius and world.clear(a.pos,field.pos):
					hurt(id,field.power*(.3 if a.race==9 and field.kind=="fire" else 1.0))
		if not actors.has(field.id): continue
		for m in mobs:
			if m.hp<=0 or flat(m.pos,field.pos)>field.radius or not world.clear(m.pos,field.pos): continue
			if field.kind=="ice":
				m.slow=maxf(m.slow,1.4)
				if not m.boss and m.moving and trap_clock>m.get("slipped",-1.0):
					m.stun=1.0
					m.slipped=trap_clock+2.2
					m.push=m.pos.direction_to(m.goal).slide(Vector3.UP)*5.6
					fx("frost",m.pos+Vector3.UP*.14,"ice")
			else:
				if field.kind=="shock": m.stun=.54
				hit(field.id,m,roundi(field.power),false)

# Pick the first solid hit along the aim line. A short melee cone helps with
# moving targets; ranged attacks take elevation and the crosshair into account.
func aim(a,reach):
	var eye=a.pos+Vector3.UP*(1.08 if a.sneak else 1.45)
	var forward=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	var slope=tan(a.pitch)
	var wall=reach
	var step=.15
	while step<=reach:
		var at=eye+forward*step+Vector3.UP*(step*slope)
		if at.y<=world.floor_y(at)+.02 or not world.cells.has(world.cell(at)):
			wall=step-.12
			break
		step+=.24
	var hit_data={"kind":"wall" if wall<reach else "air","dist":wall,"point":eye+forward*wall+Vector3.UP*(wall*slope)}
	# The ice wall's footprint is circular. Stop rays at its near edge, so
	# both spells and arrows hit the ice before any props behind it.
	for i in hazards.size():
		var field=hazards[i]
		if field.kind!="icewall": continue
		var offset=(field.pos-eye).slide(Vector3.UP)
		var along=offset.dot(forward)
		if along<=0: continue
		var gap=field.radius*field.radius-(offset-forward*along).length_squared()
		if gap<=0: continue
		var contact=maxf(.0,along-sqrt(gap))
		if contact>=hit_data.dist: continue
		hit_data={"kind":"icewall","key":i,"dist":contact,"point":eye+forward*contact+Vector3.UP*(contact*slope)}
	for i in world.features.size():
		if feature_states[i]<=0: continue
		var f=world.features[i]
		if f.kind=="arch": continue
		var diff=(f.pos-eye).slide(Vector3.UP)
		var along=diff.dot(forward)
		if along<0 or along>hit_data.dist+.28: continue
		var radius=.36 if f.kind in ["torch","sconce"] else f.size.x*.49
		if (diff-forward*along).length()>radius: continue
		var rise=eye.y+slope*along-f.base.y
		if f.kind=="torch" and absf(rise-1.62)>.55: continue
		if f.kind!="torch" and rise>f.size.y+.63: continue
		if not world.clear(a.pos,f.pos,i) or walled(a.pos,f.pos): continue
		hit_data={"kind":"feature","key":i,"point":f.pos if f.kind in ["torch","sconce"] else f.pos+Vector3.UP*clampf(rise,.12,f.size.y),"dist":along}
	for i in objects.size():
		var o=objects[i]
		if o.used or (o.kind not in R.VILLAGERS and o.kind!="barrel"): continue
		aim_body(a,forward,eye,hit_data,o.pos,"object",i)
	if friendly:
		for id in actors:
			var other=actors[id]
			if other!=a and other.hp>0: aim_body(a,forward,eye,hit_data,other.pos,"friend",id)
	return hit_data

func aim_body(a,forward,eye,data,pos,kind,key):
	var diff=(pos-eye).slide(Vector3.UP)
	var d=diff.dot(forward)
	if d<=0 or d>data.dist or (diff-forward*d).length()>.46: return
	var height=eye.y+tan(a.pitch)*d-pos.y
	if height<0 or height>2.14 or not world.clear(a.pos,pos): return
	data.kind=kind
	data.key=key
	data.point=pos+Vector3.UP*height
	data.dist=d

func impact(id,data,damage,bow):
	var point=data.point
	match data.kind:
		"wall": fx("stone",point,"stone")
		"friend":
			hurt(data.key,damage*.55,"hurt",actors[id].pos)
			fx("blood",point)
		"object":
			var o=objects[data.key]
			if o.kind=="barrel":
				if bow and data.get("coat","")=="fire":
					o.burn=2.0
					o.burn_owner=id
					fx("fire",point,"ignite")
					return
				loot(id,o)
				return
			if not o.get("hostile",false):
				o.hostile=true
				o.get_or_add("home",o.pos)
				o.cd=.34
				o.wind=0.0
				o.atk=0.0
				event("","The trader draws steel","guard",{"at":o.pos})
			o.target=id
			o.hurt=1.0
			o.hp=maxi(0,o.get("hp",134+depth*12)-damage)
			o.used=o.hp<=0
			fx("blood",point,"blood")
			event(id,"","",{"hit":o.pos,"amount":damage,"crit":false})
			if o.used:
				event("","A villager has fallen. Their shop is lost.","bell")
				if objects.size()<80:
					prop("coin",o.pos)
					add_prop(objects[-1])
		"feature":
			var i=data.key
			var f=world.features[i]
			if bow and data.get("coat","")=="fire" and f.kind in WOOD:
				ignite_wood(id,i)
				fx("fire",point,"ignite")
			elif f.kind in ["torch","sconce"] and bow:
				if f.kind=="torch": feature_states[i]=0
				var at=f.pos+Vector3(sin(f.yaw),0,cos(f.yaw))*.63
				field_at(id,at,"fire",5+depth)
				fx("fire",point,"ignite")
			elif f.kind in ["door","book","sconce","stone","torch","chain","skull"]:
				fx("metal" if f.kind!="stone" else "stone",point,"metal")
			else:
				var material={"armor_stand":"metal","wall":"stone","urn":"shatter"}.get(f.kind,"wood")
				feature_states[i]=maxi(0,feature_states[i]-damage)
				fx(("break_" if feature_states[i]==0 else "")+material,point,"collapse" if material=="wood" and feature_states[i]==0 else material)
				if feature_states[i]==0:
					world.update_features(feature_states,0.0)
					if f.kind=="wall": discovery(id)
					elif objects.size()<80 and (f.kind=="urn" or rng.randf()<.18):
						prop("drop",f.base)
						objects[-1].item=Catalog.roll(rng,depth)
						add_prop(objects[-1])

func target_limb(a,m):
	var d=(m.pos-a.pos).slide(Vector3.UP)
	var side=Vector3.RIGHT.rotated(Vector3.UP,a.yaw).dot(d)
	var height=a.pos.y+(1.08 if a.sneak else 1.45)+tan(a.pitch)*d.length()-m.pos.y
	if height>=1.54: return "head"
	if height<.81: return "left_leg" if side<0 else "right_leg"
	if absf(side)>.11: return "left_arm" if side<0 else "right_arm"
	return ""

func repel(m,id):
	m.target=id
	m.angry=true
	m.memory=4.6
	fx("shadow",m.pos+Vector3.UP*1.18,"harrow")
	if m.get("warn",-1)<trap_clock:
		m.warn=trap_clock+5
		event(id,"It cannot die. Hide in the dark and stay still.")

func merchants(dt):
	for o in objects:
		if o.used or not o.get("hostile",false): continue
		o.hurt=maxf(0,o.hurt-dt*4)
		o.atk=maxf(0,o.atk-dt*2.7)
		o.cd=maxf(0,o.cd-dt)
		o.moving=false
		if not actors.has(o.target) or actors[o.target].hp<=0:
			o.wind=0.0
			continue
		var a=actors[o.target]
		var d=flat(a.pos,o.pos)
		if d>18 or a.stealth>0: continue
		var direct=world.clear(o.pos,a.pos) and not walled(o.pos,a.pos)
		o.yaw=atan2(a.pos.x-o.pos.x,a.pos.z-o.pos.z)
		if o.wind>0:
			o.wind-=dt
			o.atk=.72+o.wind*.72
			if o.wind<=0 and direct and d<2.23 and absf(a.pos.y-o.pos.y)<1.8:
				hurt(o.target,14+depth*1.21,"hurt",o.pos)
		elif d<1.75 and direct:
			if o.cd<=0:
				o.wind=.38
				o.cd=1.33
				event("","","swing",{"at":o.pos})
		elif flat(o.home,o.pos)<16:
			if scan<=0 or not o.has("goal"): o.goal=world.next_step(o.pos,a.pos)
			move_enemy(o,(o.goal-o.pos).slide(Vector3.UP).normalized()*dt*2.94)
