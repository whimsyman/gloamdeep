extends SceneTree
## Headless integration checks. All commands act on a real solo Run in a private profile.
## godot --headless --audio-driver Dummy --log-file .godot/world_check.log --script res://tests/encounters.gd -- --verify
const R=preload("res://game/rules.gd")
const STEP=1.0/60.0
var folder="res://.godot/encounter_checks_"+Crypto.new().generate_random_bytes(8).hex_encode()+"/"
var app
var r
var limit=0
var errors=[]
var passes=0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	limit=Time.get_ticks_msec()+90000
	start.call_deferred()

func _finalize():
	var path=ProjectSettings.globalize_path(folder)
	if DirAccess.dir_exists_absolute(path): DirAccess.remove_absolute(path)

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		printerr("Encounter checks timed out")
		quit(1)
	return false

func verify(ok,label):
	if ok:
		passes+=1
		print("PASS  ",label)
	else:
		errors.append(label)
		printerr("FAIL  ",label," on floor ",r.depth," seed ",r.run_seed)
	return ok

func start():
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(2)
		return
	app=load("res://main.tscn").instantiate()
	if not is_instance_valid(app.pref):
		printerr("Main scene failed to compile")
		app.free()
		quit(1)
		return
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	if not app.pref.testing or app.save_path!=folder+"expedition.gd3":
		printerr("Test profile is not isolated")
		quit(2)
		return
	app.pref.o.stories=false
	app.seed_value=840911
	app.launch()
	r=app.run
	r.set_physics_process(false)
	r.set_process(false)
	app.hud.visible=false
	await physics_frame
	verify(app.screen=="play" and not r.online,"Launch an isolated solo expedition")
	verify(not r.mobs.any(func(m):return m.kind=="harrow"),"First floor excludes the Harrow")
	pressure()
	bleeding()
	trader()
	# A wet approach and a dry approach produce different swim depths.
	for seed_id in [840911,841127]: await pool(seed_id)
	await stalker()
	await warden()
	app.queue_free()
	await create_timer(.4).timeout
	print("Encounter checks: ",passes," passed, ",errors.size()," failed ",errors)
	quit(0 if errors.is_empty() else 1)

func first(kind):
	for o in r.objects:
		if o.kind==kind and not o.used: return o
	return null

func pose(pos,facing=Vector3.FORWARD):
	r.body.position=pos
	r.body.velocity=Vector3.ZERO
	r.h.pos=pos
	r.h.yaw=atan2(-facing.x,-facing.z)
	r.body.rotation.y=r.h.yaw
	r.h.pitch=0.0
	r.look_y=0.0

func hold(action,down):
	var key=InputEventKey.new()
	key.keycode=app.pref.keys[action]
	key.pressed=down
	if key.keycode==KEY_CTRL: key.ctrl_pressed=down
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	if app.pref.down(action)!=down:
		verify(false,"Deliver in-engine input for "+action)

func quiet():
	# Isolate each behavior from unrelated patrols on the same seeded floor.
	for m in r.mobs: m.hp=0
	R.fill(r.h)
	r.h.guard=false
	r.h.stagger=0.0
	r.h.cd=0.0
	r.h.attack=0.0
	r.h.noise=0.0

func trap_steps(n):
	for i in n:
		r.trap_clock+=STEP
		r.process_traps(STEP)

func pressure():
	quiet()
	var trap=first("trap")
	if not verify(trap!=null and trap.pos in r.world.trap_sites,"Pressure plate uses a generated dry site"): return
	var hp=r.h.hp
	pose(trap.pos+Vector3.UP*.72)
	trap_steps(190)
	verify(not trap.has("tripped") and trap.rise==0 and r.h.hp==hp,"Unweighted and jumped plates remain down")
	pose(trap.pos)
	trap_steps(8)
	verify(trap.has("tripped") and not trap.fired and trap.rise>0 and trap.rise<.2 and r.h.hp==hp,"Ground contact warns before harm")
	pose(trap.pos+Vector3.UP*.72)
	trap_steps(7)
	verify(trap.fired and trap.rise>.9 and r.h.hp==hp,"Jumping during the warning avoids the impact")
	trap_steps(95)
	verify(not trap.has("tripped"),"Released plate rearms after recovery")
	pose(trap.pos)
	trap_steps(18)
	verify(r.h.hp<hp and trap.fired,"A grounded player takes the spike hit")
	hp=r.h.hp
	trap_steps(190)
	verify(r.h.hp==hp and trap.rise==0,"Continuous pressure cannot trigger repeated damage")
	pose(r.world.spawn)
	trap_steps(2)
	var m=r.mobs[0]
	m.pos=trap.pos
	m.hp=m.max
	trap_steps(15)
	verify(m.hp<m.max and trap.fired,"A grounded enemy can trigger and take the spike hit")
	m.hp=0
	trap_steps(110)
	pose(trap.pos)
	r.action("Use")
	trap_steps(115)
	verify(trap.used and hp==r.h.hp,"A disarmed plate stays harmless")

func bleeding():
	quiet()
	pose(r.world.spawn)
	var target=null
	for m in r.mobs:
		if m.kind=="flesh": target=m
	if not verify(target!=null,"Find a generated living target"): return
	target.pos=r.h.pos+Vector3(.23,0,-2.16)
	target.max=R.atk(r.h)*5
	target.hp=target.max
	r.action("Attack")
	if not verify("right_arm" in target.lost and target.get("bleed",0)>0 and target.cut_by==r.me,"An aimed cut starts attributed bleeding"): return
	var hp=target.hp
	r.h.stealth=10.0
	r.scan=0.0
	for i in 24: r.think(target,STEP)
	verify(target.hp==hp,"Bleed respects its initial delay")
	for i in 17: r.think(target,STEP)
	verify(target.hp<hp and target.bleed>0,"Bleed applies delayed damage")
	for i in 260: r.think(target,STEP)
	hp=target.hp
	for i in 65: r.think(target,STEP)
	verify(target.bleed<=0 and target.hp==hp and hp>0,"Bleed expires without perpetual damage")
	var bone=r.mobs[0]
	bone.hp=bone.max
	r.hit(r.me,bone,ceili(bone.max*.22),false,"left_arm")
	verify(bone.kind=="skeleton" and "left_arm" in bone.lost and bone.get("bleed",0)==0,"Skeletons lose limbs without bleeding")
	r.h.stealth=0.0

func trader():
	quiet()
	var seller=first("merchant")
	pose(seller.pos+Vector3.BACK*1.28)
	verify(r.nearby(r.h,true)>=0,"Merchant can trade before provocation")
	r.action("Attack")
	if not verify(seller.get("hostile",false) and seller.hp<seller.max and seller.target==r.me,"Surviving trader retaliates against the aggressor"): return
	var gold=r.h.gold
	r.action("buy",0)
	verify(r.nearby(r.h,true)<0 and r.h.gold==gold,"Hostile trader rejects commerce")
	var hp=r.h.hp
	for i in 25: r.tick(STEP)
	verify(seller.wind>0 and hp==r.h.hp,"Trader telegraphs a counterattack")
	for i in 24: r.tick(STEP)
	verify(r.h.hp<hp,"Trader lands the unguarded attack")
	hp=r.h.hp
	for i in 110:
		if seller.wind>0 and seller.wind<.14: break
		r.tick(STEP)
	r.h.guard=true
	for i in 11: r.tick(STEP)
	verify(r.h.riposte>0 and r.h.hp==hp,"A timed frontal parry counters the trader")
	r.h.guard=false
	var position=seller.pos
	pose(seller.pos+Vector3.LEFT*3.3,Vector3.RIGHT)
	for i in 22: r.tick(STEP)
	verify(seller.pos.distance_to(position)>.3 and seller.pos.distance_to(r.h.pos)<3.3,"Hostile trader pursues a retreating player")
	pose(seller.pos+Vector3.BACK*1.15)
	for j in 25:
		if seller.used: break
		r.h.cd=0
		r.action("Attack")
	verify(seller.used and seller.hp==0 and r.objects[-1].kind=="coin","Defeated trader stops attacking and drops coins")

func sim_steps(n):
	for i in n:
		r.move(STEP)
		r.tick(STEP)

func pool(seed_id):
	r.depth=2
	r.run_seed=seed_id
	r.build_floor(true)
	quiet()
	await physics_frame
	await physics_frame
	var world=r.world
	if not verify(not world.dive_loot.is_empty(),"Generated flooded floor has a diving chamber"): return
	var bed=world.dive_loot[0]
	var depth=world.water_depth(bed)
	var cache=-1
	for i in r.objects.size():
		if r.objects[i].kind=="chest" and r.objects[i].pos==bed: cache=i
	if not verify(cache>=0 and depth>3,"Underwater cache matches the actual pool bed"): return
	var keys=world.diving_pool.keys()
	var entry=world.center(keys[0])
	var inward=(world.center(keys[1])-entry).slide(Vector3.UP).normalized()
	pose(entry,inward)
	hold("Forward",true)
	for j in 360:
		sim_steps(1)
		if (r.body.position-entry).dot(inward)>8.1: break
	hold("Forward",false)
	sim_steps(90)
	verify(r.h.swimming and r.h.wet and (r.body.position-entry).dot(inward)>8 and r.h.breath>17,"Walk down the ramp into swimming without jumping or running out of air")
	pose(bed+Vector3.UP*(depth-1.34))
	sim_steps(3)
	var top=r.body.position.y
	verify(r.h.wet and r.h.swimming and r.h.breath==18.0,"Surface swimming keeps the airway clear")
	verify(r.nearby(r.h)!=cache,"The sunken chest requires a dive")
	hold("Sneak",true)
	sim_steps(104)
	verify(top-r.body.position.y>1.65 and r.body.position.y<bed.y+.2 and r.h.breath<17,"Dive control moves the actual capsule to the bed and drains breath")
	verify(r.nearby(r.h)==cache,"Sunken reward can be reached on the bottom")
	var hp=r.h.hp
	# Simulate the remainder of the air supply with the same fixed timestep.
	for i in 1090: r.tick(STEP)
	verify(r.h.breath==0 and r.h.hp<hp and r.h.hp>0,"Oxygen depletion causes non-instant drowning damage")
	hold("Sneak",false)
	hold("Jump",true)
	sim_steps(128)
	hold("Jump",false)
	sim_steps(42)
	verify(absf(r.body.position.y-top)<.13 and r.h.breath>0,"Rise control restores a breathable surface depth")
	pose(entry+inward*8,-inward)
	r.body.position.y=bed.y+.05
	r.h.pos=r.body.position
	hold("Forward",true)
	for j in 385:
		sim_steps(1)
		if r.flat(entry,r.body.position)<.25: break
	hold("Forward",false)
	verify(r.flat(entry,r.body.position)<.25 and not r.h.swimming and not r.transition,"Swim into the stairs and walk out without teleporting or softlocking")
	sim_steps(222)
	verify(r.h.breath>=17.99 and r.h.hp>0,"Air supply completely recovers out of deep water")

func stalker():
	r.depth=3
	var foe=null
	for i in 22:
		r.run_seed=840917+i
		r.build_floor(true)
		for m in r.mobs:
			if m.kind=="harrow": foe=m
		if foe: break
		await process_frame
	if not verify(foe!=null and not r.ward,"Find a random Harrow spawn outside boss floors"): return
	print("Harrow seed ",r.run_seed)
	quiet()
	foe.hp=foe.max
	foe.pos=Vector3(0,0,-4)
	foe.yaw=0.0
	pose(r.world.spawn)
	r.h.sneak=true
	r.h.light=false
	r.scan=0.0
	r.think(foe,STEP)
	verify(foe.target=="" and not foe.angry,"Crouching silently with light hidden avoids detection")
	r.h.light=true
	r.think(foe,STEP)
	verify(foe.target==r.me and foe.angry,"Exposed torch reveals a crouched player")
	r.h.sneak=false
	var distance=r.flat(foe.pos,r.h.pos)
	for i in 12: r.think(foe,STEP)
	verify(r.flat(foe.pos,r.h.pos)<distance-.22,"Harrow closes on an exposed player")
	r.h.light=false
	r.h.sneak=true
	r.think(foe,STEP)
	verify(foe.target=="","Hiding breaks pursuit outside close range")
	r.h.noise=1.0
	r.think(foe,STEP)
	verify(foe.target==r.me,"Noise reveals an otherwise hidden player")
	r.h.sneak=false
	foe.pos=Vector3(0,0,-1.7)
	r.h.cd=0.0
	r.action("Attack")
	verify(foe.hp==foe.max and foe.get("warn",0)>r.trap_clock,"Harrow resists direct damage and gives a warning")

func warden():
	r.depth=4
	r.build_floor(true)
	await physics_frame
	quiet()
	var boss=null
	for m in r.mobs:
		if m.boss: boss=m
	if not verify(boss!=null and r.ward and not r.mobs.any(func(m):return m.kind=="harrow"),"Warden locks the descent and excludes the Harrow"): return
	boss.hp=boss.max
	pose(r.world.exit)
	r.hit(r.me,boss,floori(boss.max*.44),false)
	verify(not boss.rage and r.ward,"The first phase lasts above half vitality")
	r.hit(r.me,boss,ceili(boss.max*.1),false)
	verify(boss.rage and boss.clock<.3 and r.ward,"Below half vitality the Warden enrages")
	for i in 18: r.tick(STEP)
	verify(r.sigils.size()>=2 and r.sigils[0].time<=1.05,"Enrage creates immediate overlapping danger zones")
	r.hit(r.me,boss,boss.max,false)
	verify(not r.ward and r.sigils.is_empty() and not r.transition,"Victory clears hazards and unlocks the stairs")
