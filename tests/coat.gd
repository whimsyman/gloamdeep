extends SceneTree
## Run with --headless --audio-driver Dummy --script res://tests/coat.gd -- --verify
const R = preload("res://game/rules.gd")
var folder := "res://.godot/coat_qa_" + Crypto.new().generate_random_bytes(8).hex_encode() + "/"
var app
var r
func _initialize():
	if "--verify" not in OS.get_cmdline_user_args():
		quit(2)
		return
	begin.call_deferred()
func ok(c,label):
	print("PASS  " if c else "FAIL  ",label)
	if not c: failed=true
var failed=false
func begin():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	app=load("res://main.tscn").instantiate()
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	app.pref.testing=false
	app.pref.o.stories=false
	app.seed_value=840911
	app.launch()
	r=app.run
	r.set_physics_process(false)
	var a=r.h
	a.wpn=5
	a.light=true
	ok(a.light,"torch lit")
	r.act(r.me,"Coat")
	ok(a.coat=="fire" and a.coat_n==3,"torch lights an arrow")
	# a mob straight ahead
	var m=r.mobs[0]
	var fwd=Vector3(-sin(a.yaw),0,-cos(a.yaw))
	m.pos=a.pos+fwd*6.0
	m.hp=500.0
	m.max_hp=500.0 if m.has("max_hp") else 0
	a.pitch=0.0
	a.cd=0.0
	r.strike(r.me,false)
	ok(m.get("dot",0)>0 and m.get("ticks",0)>0,"fire arrow sets the target burning (dot=%s)"%str(m.get("dot",0)))
	ok(a.coat_n==2,"shot spent")
	r.tick(.05)
	for k in 3:
		a.cd=0.0
		r.strike(r.me,false)
	ok(a.coat=="","coating runs out")
	# frost via item
	a.coat="frost"
	a.coat_n=2
	a.coat_t=30.0
	m.slow=0.0
	a.cd=0.0
	r.strike(r.me,false)
	ok(m.get("slow",0)>0,"frost arrow slows")
	ok(r.on_ice(m.pos),"frost arrow leaves ice under the target")
	# slipping: sprint across ice
	a.sprint=true
	a.stagger=0.0
	r.field_at(r.me,a.pos,"ice",3)
	for k in 40: r.tick(.05)
	ok(a.stagger>0 or a.get("slip_t",0)>0 or a.hp<R.hp(a),"sprinting on frost makes you slip")
	# kicked enemy on ice slides farther
	var m2=r.mobs[1]
	m2.pos=a.pos+fwd*2.0
	m2.hp=500.0
	r.field_at(r.me,m2.pos,"ice",3)
	m2.push=Vector3.ZERO
	a.wpn=0
	a.cd=0.0
	a.stagger=0.0
	r.strike(r.me,false)
	ok(m2.push.length()>3.0 or m2.stun>0,"melee hit on ice launches and floors the enemy (push=%s)"%str(m2.push.length()))
	a.wpn=0
	a.coat=""
	r.act(r.me,"Coat")
	ok(a.coat=="","no coat without a bow")
	print("COAT ","FAIL" if failed else "PASS")
	quit(1 if failed else 0)
