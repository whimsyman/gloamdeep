extends SceneTree
## Check access without breaking furniture, the actual interaction cone, saved
## progress, mismatched notes, correct motifs and one-time loot on all tiers.
const R=preload("res://game/rules.gd")
const Belfry=preload("res://world/belfry.gd")
const Save=preload("res://net/checkpoint.gd")
var failures=0

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	check.call_deferred()

func expect(ok,i,note):
	if not ok:
		failures+=1
		if failures<12: print("FAIL ",i," ",note)

func check():
	var sim=preload("res://game/replication.gd").new()
	var w=preload("res://world/dungeon.gd").new()
	sim.world=w
	sim.add_child(w)
	var styles=[0,0,0,0]
	var a=R.create({"name":"Mel","job":0,"race":0})
	sim.actors={"solo":a}
	sim.h=a
	for i in 260:
		sim.depth=1+i%20
		sim.run_seed=11145+i*973
		w.generate(sim.run_seed,sim.depth)
		var b=w.belfry
		expect(not b.is_empty(),i,"missing vault")
		if b.is_empty(): continue
		styles[b.style]+=1
		sim.feature_states.clear()
		for j in w.features.size():
			var f=w.features[j]
			sim.feature_states.append(f.hp)
			if f.kind!="door": w._set_block(j,true)
		var route=w._trace(w.cell(w.spawn))
		for goal in b.bells+[b.center]:
			expect(w.cell(goal) in route,i,"unreachable")
		sim.objects.clear()
		Belfry.populate(sim)
		Belfry.populate(sim)
		expect(sim.objects.size()==4,i,"duplicates")
		var box=sim.objects[0]
		sim.loot("solo",box)
		sim.loot("solo",sim.objects[1+(b.order[0]+1)%3])
		expect(box.score==0 and not box.has("contents"),i,"wrong answer opened chest")
		for j in b.order.size():
			var idx=b.order[j]+1
			var o=sim.objects[idx]
			var delta=(o.pos-b.center).normalized()
			a.pos=o.pos-delta*1.1
			a.yaw=atan2(-delta.x,-delta.z)
			a.pitch=.08
			expect(sim.nearby(a)==idx,i,"unselectable bell")
			sim.trap_clock+=.35
			sim.loot("solo",o)
			sim.loot("solo",o)
			expect(box.score==j+1,i,"bounce / mismatch")
			expect(Save.valid_state(sim.pack(),"solo"),i,"checkpoint")
		expect(box.get("contents",[]).size()==3 and box.get("coins",0)>0,i,"reward")
		expect(R.Catalog.item(b.drop).tier==1+i%20/4 and b.book>=360 and b.book<376,i,"tier")
		box.contents=[]
		sim.trap_clock+=1
		sim.loot("solo",sim.objects[1])
		expect(box.contents.is_empty(),i,"respawned reward")
	sim.free()
	print("260 motifs • layouts ",styles," • failures ",failures)
	quit(int(failures!=0))
