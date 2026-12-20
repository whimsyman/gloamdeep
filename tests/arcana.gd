extends SceneTree
## Editor-only simulation checks. Test through the same hand commands that
## the local player and co-op host receive, including old save migration.
const R=preload("res://game/rules.gd")
const Save=preload("res://net/checkpoint.gd")
const InputMotion=preload("res://game/motion.gd")
var app
var r
var a
var failed=0
var total=0
var limit=0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	limit=Time.get_ticks_msec()+35000
	start.call_deferred()

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		print("FAIL  Arcana timed out")
		quit(1)
	return false

func check(truth,note):
	total+=1
	if not truth:
		failed+=1
		print("FAIL  ",note)

func reset():
	r.hazards.clear()
	r.mobs.clear()
	r.objects.clear()
	r.burning_feats.clear()
	r.sigils.clear()
	var cfg=app.pref.o.duplicate()
	cfg.job=0
	cfg.race=0
	a=R.create(cfg)
	a.spells=range(R.SPELLS.size())
	a.pos=r.world.spawn
	a.yaw=r.world.yaw
	r.h=a
	r.actors={r.me:a}
	for i in 3:
		r.enemy("skeleton",a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*(1.6+.85*i))
		var m=r.mobs[-1]
		m.max=999
		m.hp=999
		m.wind=.87
		m.cd=.68

func cast(s,left=false):
	var name=R.SPELL_NAMES[s]
	if left:
		a.spell=0
		a.spell_l=s
	else:
		a.spell=s
		a.spell_l=-1
	var paid=R.cost(a,s)
	a.mp=R.mp(a)-3
	var before=a.mp
	var hp=a.hp
	r.act(r.me,"Cast left" if left else "Cast")
	check(a.cast>0 and a.last_hand==("L" if left else "R"),"Valid hand for "+name)
	check(is_equal_approx(a.mp,minf(R.mp(a),before+16) if s==20 else before-paid),"Mana cost for "+name)
	if s==20: check(a.hp==hp-18,"Tithe takes health once")
	var spent=a.mp
	r.act(r.me,"Cast left" if left else "Cast")
	check(a.mp==spent,"Cooldown holds for "+name)
	check(Save.valid_state(r.pack(),r.me),"Checkpoint accepts "+name)

func pulses(seconds):
	for i in ceili(seconds*60): r.process_traps(1.0/60)

func start():
	app=load("res://main.tscn").instantiate()
	root.add_child(app)
	if not app.pref.testing:
		quit(2)
		return
	app.seed_value=11145
	app.pref.o.stories=false
	app.launch()
	r=app.run
	r.set_physics_process(false)
	r.set_process(false)
	for job in R.JOBS.size():
		var cfg=app.pref.o.duplicate()
		cfg.job=job
		var hero=R.create(cfg)
		var sign=R.Book.SIGNATURE[job]
		check(sign in hero.spells,"Job signature "+str(job))
		for k in ["rites","dodge","dodge_cd","wind","glass","glass_time","sight"]: hero.erase(k)
		hero.spells.erase(sign)
		R.upgrade(hero)
		R.upgrade(hero)
		check(hero.spells.count(sign)==1 and hero.wind==0 and hero.dodge==0,"Existing player upgraded once "+str(job))
	for s in R.SPELLS.size():
		for left in [false,true]:
			reset()
			cast(s,left)
			if s!=20:
				a.mp=0.0
				a.cd=0.0
				a.cd_l=0.0
				a.cast=0
				r.act(r.me,"Cast left" if left else "Cast")
				check(a.cast==0,"Empty mana prevents "+R.SPELL_NAMES[s])
	for s in R.Book.TARGETED:
		reset()
		a.spell=s
		for m in r.mobs: m.kind="harrow"
		var old=a.mp
		r.strike(r.me,true)
		check(a.mp==old and a.cast==0,"No cost on an immortal foe "+str(s))
		r.mobs.clear()
		r.strike(r.me,true)
		check(a.mp==old and a.cast==0,"No cost on an empty reticle "+str(s))
	reset()
	cast(8)
	pulses(.17)
	check(r.mobs[1].stun==2 and r.mobs[1].hp<999 and r.hazards.is_empty(),"Trap binds the group once")
	reset()
	r.prop("trap",a.pos+Vector3.RIGHT)
	cast(9)
	check(r.objects.back().used and r.mobs[1].wind==0 and r.mobs[1].push.length()>6,"Peal breaks plate and interrupts")
	reset()
	cast(10)
	check(r.mobs.all(func(m):return m.hp<999),"Three moths divide across visible targets")
	reset()
	cast(11)
	var hp=a.hp
	r.hurt(r.me,9,"hurt",r.mobs[0].pos)
	check(a.hp==hp and a.glass>0,"Aegis absorbs a strike")
	r.hurt(r.me,30,"hurt",r.mobs[0].pos)
	check(a.hp<hp and a.glass==0 and r.mobs[1].hp<999,"Aegis shatters with overflow and retaliation")
	reset()
	cast(12)
	check(r.mobs.all(func(m): return m.hp<999),"Lance pierces a row")
	reset()
	r.ice_wall(r.me,a.pos+Vector3.FORWARD.rotated(Vector3.UP,a.yaw)*2.91)
	cast(12)
	check(r.mobs[2].hp==999,"Lance cannot shoot through ice")
	reset()
	cast(13)
	check(r.mobs[0].wind==0 and r.mobs[0].push.dot(a.pos-r.mobs[0].pos)>0,"Hook pulls toward the caster")
	reset()
	var normal=R.evade_wait(a)
	cast(14)
	a.sprint=true
	var stamina=a.st
	r.tick(.04)
	check(a.st>=stamina and R.evade_wait(a)<normal,"Tailwind preserves stamina and shortens recovery")
	reset()
	a.hp-=27
	var old=a.hp
	r.actors["peer"]=a.duplicate(true)
	r.field_at(r.me,r.mobs[0].pos,"fire",3)
	cast(15)
	pulses(2)
	check(a.hp>old and r.actors.peer.hp>old and not r.hazards.any(func(f): return f.kind=="fire"),"Spring heals the party and extinguishes fire")
	reset()
	cast(16)
	pulses(3.3)
	check(r.mobs[0].hp<980 and r.mobs[2].hp==999,"Watchfire repeatedly hits its nearest target")
	reset()
	cast(17)
	pulses(.65)
	check(r.mobs[0].hp==999,"Falling star gives time to move")
	pulses(.55)
	check(r.mobs[1].hp<999 and r.hazards.is_empty(),"Meteor lands and ends")
	reset()
	cast(18)
	r.tick(.1)
	check(r.mobs[0].dilation>0 and r.mobs[0].cd>.61,"Clock slows enemy attack time")
	reset()
	cast(19)
	pulses(1.8)
	check(r.hazards[0].bloom and r.mobs[2].hp<999,"Bloom expands and harms the outer target")
	reset()
	a.spell=20
	a.hp=18
	a.mp=0
	r.strike(r.me,true)
	check(a.hp==18 and a.mp==0 and a.cd==0,"Tithe never sacrifices the caster")
	a.hp=33
	a.mp=R.mp(a)
	r.strike(r.me,true)
	check(a.hp==33,"Tithe refuses full mana")
	reset()
	cast(21)
	r.mobs[1].brand=3.0
	r.hit(r.me,r.mobs[0],100,false)
	check(r.mobs[1].hp==927 and r.mobs[1].brand==3 and r.mobs[0].brand==0,"Brand copies once without recursive chains")
	reset()
	cast(22)
	check(a.sight==18,"Gold thread starts a timed sense")
	reset()
	cast(23)
	pulses(.61)
	check(r.mobs[1].push.length_squared()>0 and r.mobs[1].hp==999,"Eclipse gathers enemies first")
	pulses(2.63)
	check(r.mobs[1].hp<999 and r.hazards.is_empty(),"Eclipse implodes once")
	reset()
	var before=a.hp
	var st=a.st
	r.act(r.me,"Dodge")
	r.act(r.me,"Dodge")
	check(a.st==st-R.evade_cost(a) and a.dodge>0,"Dodge spends stamina once")
	r.hurt(r.me,19,"hurt",r.mobs[0].pos)
	check(a.hp==before,"Invulnerable to strikes during dodge")
	r.hurt(r.me,4,"trap")
	check(a.hp<before,"Dodging does not protect from traps")
	var distances=[]
	for rate in [30,60,90,120]:
		var f=InputMotion.new()
		f.dodge_left=f.EVADE
		f.dodge_axis=Vector3.RIGHT
		var x=0.0
		for i in rate: x+=f.steer(Vector3.ZERO,1.0/rate,true,false,false,0.0).x/rate
		distances.append(x)
		check(x>=1.9 and x<2.52,"Dodge distance at "+str(rate))
	check(distances.max()-distances.min()<.23,"Similar movement at different frame rates")
	var gait=r.footwork
	gait.grace=.08
	gait.request_jump(r)
	a.dodge=0.0
	r.body.velocity=Vector3.ZERO
	gait.before_move(r,.016,true)
	check(r.body.velocity.y>5 and gait.jump_queue==0,"Coyote time accepts a late jump once")
	gait.request_jump(r)
	gait.before_move(r,.016,false)
	check(gait.jump_queue==0 and gait.grace==0,"Cancelled input cannot jump through a menu")
	app.show_page("title")
	app.queue_free()
	await create_timer(.66).timeout
	print("Arcana and movement checks   ",total," total, ",failed," failed")
	quit(1 if failed else 0)
