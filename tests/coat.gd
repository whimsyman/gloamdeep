extends SceneTree
## Editor-only checks in a fresh, isolated profile, with no online connection.
const R = preload("res://game/rules.gd")
const Catalog = preload("res://game/catalog.gd")
const Checkpoint = preload("res://net/checkpoint.gd")
var folder := "res://.godot/coat_qa_" + Crypto.new().generate_random_bytes(8).hex_encode() + "/"
var app
var r
var failed := false
var deadline := 0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	deadline=Time.get_ticks_msec()+30000
	begin.call_deferred()

func _process(_dt):
	if Time.get_ticks_msec()>deadline:
		print("COAT FAIL  Timed out")
		quit(1)
	return false

func _finalize():
	var path=ProjectSettings.globalize_path(folder)
	Checkpoint.clear(path+"expedition.gd3")
	for file in ["history.cfg","traveller.key","preferences.cfg"]:
		if FileAccess.file_exists(path+file): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func ok(c,label):
	print("PASS  " if c else "FAIL  ",label)
	if not c: failed=true

func begin():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	app=load("res://main.tscn").instantiate()
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	if not app.pref.testing:
		print("COAT FAIL  Profile isolation unavailable")
		quit(1)
		return
	app.pref.testing=false
	app.pref.o.name="TestArcher"
	app.pref.o.job=0
	app.pref.o.race=0
	app.pref.o.stories=false
	app.seed_value=840911
	app.launch()
	r=app.run
	r.set_physics_process(false)
	var a=r.h
	var m=r.mobs[0]
	m.pos=a.pos+Vector3.FORWARD*1.65
	m.kind="goblin"
	m.hp=10000
	m.max=10000
	m.stun=50.0
	a.pitch=0.0
	a.yaw=0.0
	coats(a,m)
	casting(a,m)
	burning(a)
	save_integrity(a)
	await restore()
	app.queue_free()
	await create_timer(.38).timeout
	print("COAT ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)

func bottle(kind):
	for i in Catalog.COUNT:
		if Catalog.item(i).effect==kind: return i
	return -1

func coats(a,m):
	var poison=bottle("coat_venom")
	var frost=bottle("coat_frost")
	a.items.append(poison)
	r.act(r.me,"activate",a.items.size()-1)
	r.act(r.me,"Coat")
	ok(a.coat=="" and poison in a.items,"no coating or lost potion without a bow")
	a.items.append(15)
	r.act(r.me,"equip",5)
	ok(a.wpn==5 and not R.shielding(a) and not a.worn.has("shield") and a.ward==0,"equipping a bow removes shield bonuses")
	ok(R.burning(a) and R.appearance(a).offhand=="none","bow user keeps light without drawing a third hand")
	r.act(r.me,"Coat")
	ok(a.coat=="fire" and a.coat_n==3,"torch lights three arrows")
	r.act(r.me,"Attack")
	ok(m.get("dot_kind")=="fire" and m.ticks>0 and a.coat_n==2,"fire arrow ignites target and spends one charge")
	r.act(r.me,"Attack")
	ok(a.coat_n==2,"cooldown prevents duplicate shot")
	r.spell_combo(r.me,m,7,3)
	ok(m.ticks==0 and m.wet>0,"Tidal hose extinguishes burning target")
	a.yaw=PI
	for k in 2:
		a.cd=0.0
		r.act(r.me,"Attack")
	ok(a.coat=="" and a.coat_t==0 and a.coat_n==0,"misses also consume coating")
	a.yaw=0.0
	r.act(r.me,"activate",a.items.find(poison))
	ok(a.coat=="venom" and poison not in a.items and a.coat_t==90,"venom bottle spent for 90-second coating")
	a.cd=0.0
	r.act(r.me,"Attack")
	var n=a.coat_n
	r.act(r.me,"Coat")
	r.spell_combo(r.me,m,7,3)
	ok(m.get("dot_kind")=="venom" and m.ticks>0 and a.coat_n==n,"water preserves venom and torch does not replace it")
	a.coat_t=.01
	r.tick(.05)
	ok(a.coat=="" and a.coat_n==0,"coating expires and clears all charges")
	a.items.append(frost)
	r.act(r.me,"activate",a.items.size()-1)
	a.cd=0.0
	m.slow=0.0
	r.act(r.me,"Attack")
	ok(m.slow>0 and r.on_ice(m.pos) and a.coat=="frost","frost arrow slows and leaves ice")
	r.act(r.me,"equip",0)
	a.cd=0.0
	m.push=Vector3.ZERO
	r.act(r.me,"Attack")
	ok(m.push.length()>3 and a.coat=="frost","melee hit on ice launches foe without spending arrow charges")
	a.sprint=true
	r.field_at(r.me,a.pos,"ice",3)
	for k in 10: r.tick(.05)
	ok(a.stagger>0 and a.slick,"sprinting on frost leads to a slip")
	a.sprint=false
	a.stagger=0.0
	r.hazards.clear()

func casting(a,m):
	a.spells=range(8)
	a.spell=0
	a.cd=0.0
	a.cd_l=0.0
	a.mp=R.mp(a)
	r.act(r.me,"spell_l",7)
	var mana=a.mp
	r.act(r.me,"Cast")
	r.act(r.me,"Cast left")
	var cost=R.cost(a,0)+R.cost(a,7)
	ok(a.mp==mana-cost and a.spell==0 and a.spell_l==7 and a.last_hand=="L","left and right cast on the same frame for correct mana")
	ok(is_equal_approx(a.cd,.65) and is_equal_approx(a.cd_l,.22),"each hand retains its own cooldown")
	r.act(r.me,"Cast")
	r.act(r.me,"Cast left")
	ok(a.mp==mana-cost and a.last_hand=="L","alternating hands does not reset either cooldown")
	a.cd=0.0
	a.spell=2
	a.mp=R.mp(a)
	r.act(r.me,"Cast")
	ok(m.get("frozen",0)>0 and not m.fresh_freeze,"wet foe freezes until next hit")
	var before=m.hp
	r.hit(r.me,m,10,false)
	ok(m.frozen==0 and before-m.hp==22,"shatter multiplier triggers once")
	r.act(r.me,"spell_l",2)
	ok(R.twin(a) and R.cost(a)==14 and is_equal_approx(R.cast_gap(a),.3),"twin frost rounds cost up and shortens recovery")
	a.mp=13
	a.cd_l=0.0
	r.act(r.me,"Cast left")
	ok(a.mp==13 and a.cd_l==0.0,"insufficient mana never consumes a cooldown")
	a.spell=4
	r.act(r.me,"spell_l",4)
	ok(not R.twin(a) and R.cost(a)==12,"healing is exempt from twin surcharge")
	r.act(r.me,"spell_l",R.SPELLS.size())
	r.act(r.me,"Cast left")
	ok(a.spell_l==-1 and a.mp==13,"empty hand cannot cast")
	var pos=a.pos+Vector3.FORWARD*2.4
	var merchant=r.objects[2]
	var old_pos=merchant.pos
	merchant.pos=pos+Vector3.FORWARD*.26
	r.ice_wall(r.me,pos)
	ok(r.walled(a.pos,a.pos+Vector3.FORWARD*5) and not r.walled(pos,a.pos),"ice wall stops traversal without trapping its occupant")
	ok(r.nearby(a,true)<0 and r.aim(a,18).kind=="icewall","ice blocks trading and projectiles")
	a.spell=1
	a.mp=R.mp(a)
	a.cd=0.0
	r.act(r.me,"Cast")
	ok(r.nearby(a,true)==2 and not merchant.get("hostile",false),"fire melts a wall without damaging the trader behind it")
	merchant.pos=old_pos
	r.ice_wall(r.me,pos)
	r.process_traps(17.0)
	ok(not r.walled(a.pos,a.pos+Vector3.FORWARD*5),"ice wall expires")
	var legacy=R.create({"name":"Legacy","race":0,"job":3})
	legacy.erase("spell_l")
	legacy.erase("cd_l")
	legacy.spells.erase(7)
	R.upgrade(legacy)
	R.upgrade(legacy)
	ok(legacy.spell_l==7 and legacy.spells.count(7)==1 and legacy.cd_l==0,"legacy mage gets Tidal hose exactly once")

func burning(a):
	var idx=r.world.features.find_custom(func(f):return f.kind in r.WOOD)
	if idx<0:
		ok(false,"seed contains wood")
		return
	var at=r.world.features[idx].base
	r.ignite_wood(r.me,idx)
	var o={"kind":"barrel","pos":at,"used":false,"burn":2.0,"burn_owner":r.me}
	r.objects.append(o)
	r.field_at(r.me,at,"fire",2)
	r.extinguish(at)
	ok(not r.burning_feats.has(idx) and not o.has("burn") and not o.has("burn_owner") and not r.hazards.any(func(f):return f.kind=="fire"),"water puts out furniture, barrel and ground fire together")
	r.objects.pop_back()
	r.ignite_wood(r.me,idx)
	r.act(r.me,"spell_l",7)
	a.cd_l=.18

func save_integrity(a):
	var state=r.pack().duplicate(true)
	ok(Checkpoint.valid(state,"expedition"),"complete game state passes validation")
	var hero=state.actors[r.me]
	hero.spell_l=99
	ok(not Checkpoint.valid(state,"expedition"),"invalid left spell rejected")
	hero.spell_l=a.spell_l
	hero.items.append(Catalog.COUNT)
	ok(not Checkpoint.valid(state,"expedition"),"invalid inventory reference rejected")
	hero.items.pop_back()
	state.objects.append({"kind":"chest","pos":a.pos,"used":false,"contents":[-8],"coins":5})
	ok(not Checkpoint.valid(state,"expedition"),"invalid chest reference rejected")
	state.objects.pop_back()
	state.hazards.append({"kind":"lava","pos":a.pos})
	ok(not Checkpoint.valid(state,"expedition"),"incomplete hazard rejected")
	state.hazards.pop_back()
	state.mobs[0].pos=Vector3(INF,0,0)
	ok(not Checkpoint.valid(state,"expedition"),"non-finite positions rejected")

func restore():
	if not app.save_run():
		ok(false,"save run")
		return
	app.show_page("title")
	await process_frame
	app.resume_save()
	r=app.run
	r.set_physics_process(false)
	ok(r.h.coat=="frost" and r.h.coat_n>0 and r.h.coat_t>0,"remaining arrow charges survive save and load")
	ok(r.h.spell_l==7 and is_equal_approx(r.h.cd_l,.18),"left spell and timer survive save and load")
	ok(r.burning_feats.size()>=1,"active furniture fires survive save and load")
