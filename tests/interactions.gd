extends SceneTree
## Run with --headless --audio-driver Dummy --script res://tests/interactions.gd -- --verify
## Use the actual floor builder, prompts, actions, menus and on-disk save format.

const R = preload("res://game/rules.gd")
const Catalog = preload("res://game/catalog.gd")
const STEP := 1.0 / 60.0
var folder := "res://.godot/interactions_qa_" + Crypto.new().generate_random_bytes(8).hex_encode() + "/"
var limit := 0
var app
var r

func _initialize():
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	limit=Time.get_ticks_msec()+90000
	begin.call_deferred()

func _finalize():
	var path=ProjectSettings.globalize_path(folder)
	for file in ["preferences.cfg","history.cfg","expedition.gd3","expedition.gd3.tmp","expedition.gd3.bak"]:
		if FileAccess.file_exists(path+file): DirAccess.remove_absolute(path+file)
	DirAccess.remove_absolute(path)

func _process(_dt):
	if Time.get_ticks_msec()>limit:
		printerr("Interaction checks timed out")
		quit(1)
	return false

func check(ok,label):
	if not ok:
		printerr("FAIL  ",label,"   Floor ",r.depth if is_instance_valid(r) else 0,"   Screen ",app.screen)
		quit(1)
		return false
	print("PASS  ",label)
	return true

func stage(pos,face=Vector3.FORWARD):
	r.body.position=pos
	r.h.pos=pos
	r.h.yaw=atan2(-face.x,-face.z)
	r.body.rotation.y=r.h.yaw
	r.h.pitch=0.0

func first(kind):
	for o in r.objects:
		if o.kind==kind and not o.used: return o
	return null

func begin():
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))!=OK:
		quit(2)
		return
	app=load("res://main.tscn").instantiate()
	if not is_instance_valid(app.hud):
		printerr("Main scene compilation failed")
		app.free()
		quit(1)
		return
	app.pref.folder=folder
	root.add_child(app)
	await process_frame
	assert(app.pref.testing and app.save_path==folder+"expedition.gd3")
	app.pref.testing=false
	app.pref.o.stories=false
	app.seed_value=840911
	app.launch()
	r=app.run
	# Advance simulation only on explicit ticks. Menus and saves still run normally.
	r.set_physics_process(false)
	if not await partial_chest(): return
	if not await trading(): return
	if not guard_angles(): return
	if not spikes(): return
	if not targeting(): return
	if not allies_and_villagers(): return
	if not furnishings(): return
	if not await passages(): return
	if not elements(): return
	if not equipment(): return
	if not spell_costs(): return
	if not await ally_pack(): return
	app.queue_free()
	await create_timer(.4).timeout
	print("INTERACTIONS PASS")
	quit()

func partial_chest():
	var chest=first("chest")
	var index=r.objects.find(chest)
	stage(chest.pos+Vector3.BACK*1.25)
	r.h.yaw=PI*.5
	if not check(r.nearby(r.h)!=index,"Looking across the room hides the chest prompt"): return false
	r.h.yaw=0
	r.h.pitch=1.11
	if not check(r.nearby(r.h)!=index,"Looking up hides the chest prompt"): return false
	r.h.pitch=0
	r.action("Use")
	await process_frame
	await process_frame
	if not check(app.screen=="chest" and app.menu.chest_idx==index and chest.contents.size()==3,"Inspect all three chest slots"): return false
	var items=r.h.items.duplicate()
	var contents=chest.contents.duplicate()
	var gold=r.h.gold+chest.coins
	var slot=index*10+1
	r.action("chest",slot)
	r.action("chest",slot)
	var xp=r.h.xp
	var remaining=[contents[0],-1,contents[2]]
	if not check(chest.contents==remaining and not chest.used and r.h.items==items+[contents[1]] and r.h.opened==1 and r.h.gold==gold,"Take the middle item once and collect coins once"): return false
	await process_frame
	app.back()
	app.show_page("pause")
	app.exit_run()
	await process_frame
	if not check(app.saved and app.screen=="title","Save a partially looted chest"): return false
	app.resume_save()
	r=app.run
	r.set_physics_process(false)
	chest=r.objects[index]
	if not check(chest.contents==remaining and chest.coins==0 and not chest.used and r.prompt(r.h)=="Search chest","Resume the same partial chest with zero coins"): return false
	r.action("Use")
	await process_frame
	await process_frame
	if not check(app.screen=="chest" and chest.contents==remaining,"Reopen without rerolling rewards"): return false
	r.action("chest",index*10+9)
	await process_frame
	await process_frame
	return check(chest.used and app.screen=="play" and r.h.items==items+[contents[1],contents[0],contents[2]] and r.h.gold==gold and r.h.xp==xp and r.h.opened==1,"Take all remaining items without duplicate XP or gold")

func trading():
	r.h.gold=250
	for kind in ["merchant","pedlar","herbalist"]:
		var shop=first(kind)
		if not check(shop!=null,"Find generated "+kind): return false
		stage(shop.pos+Vector3.BACK*.6)
		r.action("Use")
		await process_frame
		await process_frame
		if not check(app.screen=="shop" and r.h.shop==r.objects.find(shop),"Open "+kind+" shop"): return false
		var gold=r.h.gold
		var stock=r.h.bag[0]
		var level=r.h.gear[r.h.wpn]
		var expected=[R.PRICES[0],R.PRICES[4]]
		if kind=="pedlar": expected[1]=roundi(expected[1]*.72)
		if kind=="herbalist": expected[0]=roundi(expected[0]*.72)
		r.action("buy",0)
		r.action("buy",4)
		if not check(r.h.gold==gold-expected[0]-expected[1] and r.h.bag[0]==stock+1 and r.h.gear[r.h.wpn]==level+1,kind+" prices for supplies and upgrades"): return false
		await process_frame
		# At exactly the discounted price the trade must be offered as well as affordable.
		var offer=4 if kind=="pedlar" else 0
		gold=r.h.gold
		r.h.gold=expected[1 if offer==4 else 0]
		app.refresh()
		var enabled=false
		for button in app.menu.find_children("*","Button",true,false):
			if button.text!=R.OFFERS[offer] or button.disabled: continue
			for label in button.find_children("*","Label",true,false):
				if label.text==str(r.h.gold)+" gold": enabled=true
		if not check(enabled,kind+" shows and enables the offer at the exact price"): return false
		r.h.gold=gold
		app.back()
	var count=r.h.items.size()
	var gold=r.h.gold
	var key=r.h.items[1]
	r.action("sell",0)
	if not check(r.h.items.size()==count and r.h.gold==gold,"Equipped items cannot be sold"): return false
	r.action("sell",1)
	if not check(r.h.items.size()==count-1 and r.h.gold==gold+maxi(1,Catalog.item(key).price/2),"Sell an unequipped item for its listed resale value"): return false
	stage(r.world.spawn)
	gold=r.h.gold
	r.action("buy",0)
	r.action("sell",1)
	return check(r.h.gold==gold and r.h.items.size()==count-1,"Out-of-range purchases and sales are rejected")

func guard_angles():
	var a=r.h
	var enemy=r.mobs[0]
	a.guard=true
	r.tick(STEP)
	var hp=a.hp
	var st=a.st
	var front=a.pos+Vector3.FORWARD
	r.hurt(r.me,16,"hurt",front,enemy)
	if not check(a.hp==hp and a.st<st and a.riposte>0 and enemy.stun>0 and a.parry==0,"Timed frontal parry cancels damage and staggers attacker"): return false
	r.hurt(r.me,16,"hurt",front)
	var guarded=hp-a.hp
	if not check(guarded>0 and guarded<16,"Holding guard after parrying reduces damage"): return false
	a.guard=false
	r.tick(STEP)
	a.guard=true
	r.tick(STEP)
	if not check(a.parry==0,"Repeated blocking respects parry recovery"): return false
	a.parry=.2
	hp=a.hp
	st=a.st
	r.hurt(r.me,16,"hurt",a.pos+Vector3.BACK)
	if not check(hp-a.hp>guarded and a.st==st and a.parry>0,"Hits from behind bypass guard and parry"): return false
	a.guard=false
	R.fill(a)
	return true

func spikes():
	var trap=first("trap")
	if not check(trap!=null,"Find generated spike trap"): return false
	stage(trap.pos)
	var hp=r.h.hp
	trap.phase=0.0
	r.trap_clock=1.41
	r.process_traps(STEP)
	if not check(r.h.hp==hp and trap.rise>0 and trap.rise<.2,"Spikes warn before striking"): return false
	r.trap_clock=1.59
	r.process_traps(STEP)
	if not check(r.h.hp<hp and trap.rise>.5,"Spike impact hurts a grounded hero"): return false
	hp=r.h.hp
	stage(trap.pos+Vector3.UP*.65)
	r.trap_clock+=3.2
	r.process_traps(STEP)
	if not check(r.h.hp==hp,"Jump over a spike impact"): return false
	stage(trap.pos)
	r.action("Use")
	r.trap_clock+=3.2
	r.process_traps(STEP)
	return check(trap.used and r.h.hp==hp,"Disarmed spikes stay harmless")

func targeting():
	# Move an existing breakable and enemy to a known clear stretch of the entrance.
	stage(r.world.spawn)
	var barrel=first("barrel")
	var enemy=r.mobs[0]
	if not check(barrel!=null,"Find generated breakable barrel"): return false
	var prev=enemy.pos
	barrel.pos=r.h.pos+Vector3.FORWARD*1.2
	enemy.pos=r.h.pos+Vector3.FORWARD*2.2+Vector3.RIGHT*.23
	enemy.max=R.atk(r.h)*6
	enemy.hp=enemy.max
	var old_hp=enemy.hp
	r.action("Attack")
	if not check(barrel.used and enemy.hp==old_hp,"Nearest solid object intercepts the attack"): return false
	r.h.cd=0.0
	r.action("Attack")
	if not check(enemy.hp<old_hp,"A broken object no longer blocks targeting"): return false
	if not check("right_arm" in enemy.lost and enemy.stun>0,"Off-center strike disables an arm and briefly stuns"): return false
	enemy.pos.x-=.46
	r.h.pitch=-.36
	r.h.cd=0.0
	r.action("Attack")
	if not check("left_leg" in enemy.lost,"Low strike targets the opposite leg"): return false
	r.h.pitch=.14
	r.h.cd=0.0
	enemy.hp=1
	r.action("Attack")
	if not check("head" in enemy.lost and enemy.hp==0 and enemy.fall==0,"Finishing high strike starts the death animation"): return false
	enemy.pos=prev
	r.h.cd=0.0
	return true

func allies_and_villagers():
	stage(r.world.spawn)
	var ally=R.create(app.pref.o)
	ally.pos=r.h.pos+Vector3.FORWARD*1.8
	r.actors["guest"]=ally
	r.friendly=false
	r.action("Attack")
	if not check(ally.hp==R.hp(ally),"Friendly fire disabled protects party members"): return false
	r.friendly=true
	r.h.cd=0.0
	r.action("Attack")
	if not check(ally.hp>0 and ally.hp<R.hp(ally),"Friendly fire enabled deals reduced damage"): return false
	r.actors.erase("guest")
	var seller=first("merchant")
	stage(seller.pos+Vector3.BACK*1.3)
	var hp=seller.hp
	r.h.cd=0.0
	r.action("Attack")
	if not check(seller.hp<hp and not seller.used,"Villager can take damage and remain available"): return false
	for j in 20:
		if seller.used: break
		r.h.cd=0.0
		r.action("Attack")
	var gold=r.h.gold
	r.action("buy",0)
	return check(seller.used and seller.hp==0 and r.nearby(r.h,true)<0 and gold==r.h.gold and r.objects[-1].kind=="coin","A fallen merchant drops coins and closes their shop")

func furnishings():
	var a=r.h
	for kind in ["table","urn","torch"]:
		var index=-1
		for i in r.world.features.size():
			var f=r.world.features[i]
			if f.kind!=kind: continue
			var normal=Vector3.BACK.rotated(Vector3.UP,f.yaw)
			var pos=f.pos+normal*1.7
			pos.y=r.world.floor_y(pos)
			if not r.world.clear(pos,f.pos,i) or not r.world.clear(pos,pos): continue
			stage(pos,-normal)
			if r.find_target(a,2.7,.62)>=0: continue
			var target=f.pos if kind=="torch" else f.base+Vector3.UP*f.size.y*.6
			a.pitch=atan2(target.y-a.pos.y-1.45,r.flat(a.pos,target))
			index=i
			break
		if not check(index>=0,"Find an unobstructed "+kind): return false
		var before=r.objects.size()
		if kind=="torch":
			# The first chest always contains a bow for this character.
			r.action("equip",5)
			if not check(a.wpn==5 and "weapon" in a.worn,"Equip looted bow"): return false
		for j in 6:
			a.cd=0.0
			r.action("Attack")
			if r.feature_states[index]==0: break
		if not check(r.feature_states[index]==0,"Destroy the targeted "+kind): return false
		match kind:
			"table":
				if not check(r.world._fittings._parts[index].body.collision_layer==0,"Destroyed furniture releases collision"): return false
			"urn":
				if not check(r.objects.size()==before+1 and r.objects[-1].kind=="drop","Shattered urn releases an item"): return false
			"torch":
				if not check(r.hazards.size()==1 and r.hazards[0].kind=="fire" and r.hazards[0].id==r.me,"Torch hit with a bow creates an owned fire field"): return false
				r.action("equip",0)
	a.cd=0.0
	return true

func passages():
	var tested=[]
	for depth in range(1,13):
		if depth!=r.depth:
			r.depth=depth
			r.build_floor(true)
		for i in r.world.features.size():
			var f=r.world.features[i]
			if f.kind not in ["door","book","sconce","stone","wall","chain","skull"] or f.kind in tested: continue
			var start=r.world.center(f.block)
			var end=r.world.center(f.other)
			var collider=r.world._fittings._parts[i].body
			stage(start,end-start)
			if not check(collider.collision_layer!=0 and not r.world.clear(start,end) and r.interaction(r.h)==-i-2 and r.prompt(r.h)==r.INTERACT[f.kind],"Approach closed "+f.kind+" with matching prompt and collision"): return false
			r.action("Use")
			if f.kind=="wall":
				if not check(r.feature_states[i]==f.hp,"Inspecting cracked masonry leaves it intact"): return false
				for j in 8:
					r.h.cd=0.0
					r.action("Attack")
					if r.feature_states[i]<=0: break
			if not check(r.feature_states[i]==0 and collider.collision_layer==0 and r.world.clear(start,end),"Open "+f.kind+" and clear the route"): return false
			tested.append(f.kind)
			if f.kind=="door": continue
			stage(f.chest)
			var index=r.interaction(r.h)
			if not check(index>=0 and r.objects[index].get("panel",-1)==i,"Reach the "+f.kind+" reliquary"): return false
			r.action("Use")
			await process_frame
			await process_frame
			if not check(app.screen=="chest" and app.menu.chest_idx==index and r.objects[index].coins>15,"Open bonus chest behind "+f.kind): return false
			app.back()
		if tested.size()==7: break
	return check(tested.size()==7,"All six secrets and a normal door")

func elements():
	r.depth=2
	r.build_floor(true)
	var pool=null
	var neighbour=null
	for cell in r.world.liquids:
		var pos=r.world.center(cell)
		if r.world.water_depth(pos)<=.4 or r.world.ramps.has(cell): continue
		for dir in r.world.DIRS:
			var next=r.world.center(cell+dir)
			if next.y==pos.y and r.world.clear(pos,next):
				pool=pos
				neighbour=next
				break
		if pool!=null: break
	if not check(pool!=null,"Find a flooded room"): return false
	stage(pool)
	r.tick(STEP)
	if not check(r.h.wet and r.world.surface(pool)=="water","Standing in water applies wet status"): return false
	var enemy=r.mobs[0]
	var kind=enemy.kind
	enemy.kind="skeleton"
	enemy.pos=neighbour
	stage(pool,neighbour-pool)
	r.h.pitch=-.38
	if not check(r.find_target(r.h)==0,"Low attacks track a standing target on a sunken floor"): return false
	enemy.kind=kind
	r.h.pitch=0.0
	r.field_at(r.me,pool,"fire",5)
	if not check(r.hazards.is_empty(),"Water extinguishes fire"): return false
	enemy.pos=pool
	var hp=enemy.hp
	r.field_at(r.me,pool,"shock",5)
	r.process_traps(STEP)
	if not check(r.hazards.size()==1 and r.hazards[0].radius>3 and enemy.hp<hp and enemy.stun>0,"Water conducts shock and stuns submerged enemies"): return false
	r.field_at(r.me,pool,"ice",5)
	r.process_traps(STEP)
	if not check(r.hazards.size()==1 and r.hazards[0].kind=="ice" and enemy.slow>0,"Frost replaces the shock field and slows enemies"): return false
	stage(r.world.spawn)
	r.tick(STEP)
	r.field_at(r.me,r.h.pos,"shock",5)
	if not check(not r.h.wet and r.hazards.size()==1,"Leaving water removes wet status and prevents conduction"): return false
	r.field_at(r.me,r.h.pos,"fire",5)
	r.field_at(r.me,r.h.pos,"ice",5)
	return check(r.hazards.size()==1 and r.hazards[0].kind=="ice","Opposing fire and frost fields cancel on dry ground")

func equipment():
	r.depth=1
	r.build_floor(true)
	stage(r.world.spawn)
	var a=r.h
	a.items=[0,2,26,15,27]
	a.cells=[]
	a.worn={"weapon":0}
	a.wpn=0
	a.ward=0
	a.light=true
	r.action("activate",2)
	var short_damage=R.atk(a)
	var delay=R.speed(a)
	if not check(R.shielding(a) and not R.two_handed(a),"Shortsword allows a shield"): return false
	r.action("activate",1)
	if not check(a.worn=={"weapon":2} and a.ward==0 and R.two_handed(a) and not R.burning(a),"Greatsword occupies both hands and clears shield bonuses"): return false
	if not check(R.atk(a)>short_damage and R.speed(a)>delay,"The greatsword hits harder and swings slower"): return false
	r.action("activate",4)
	r.action("Offhand")
	if not check("shield" not in a.worn and R.appearance(a).offhand=="none","Cannot ready a shield or light with a heavy weapon"): return false
	r.action("equip",5)
	r.action("equip",0)
	if not check(a.worn.weapon==2,"Quick slot remembers the selected blade"): return false
	r.action("activate",0)
	r.action("equip",5)
	r.action("equip",0)
	if not check(a.worn.weapon==0,"Quick swap returns to the chosen one-handed weapon"): return false
	r.action("drop",0)
	if not check("weapon" not in a.worn and r.objects[-1].item==0 and r.prompt(a)=="Take "+Catalog.item(0).name,"Dropping the held item releases the grip and shows a prompt"):return false
	r.action("Use")
	if not check(a.items.back()==0 and r.objects[-1].used,"Pick up the dropped blade"):return false
	r.action("activate",a.items.size()-1)
	r.action("move_item",23)
	r.action("move_item",100+23)
	return check(a.cells[1]==23 and a.cells[0]==1 and a.worn.weapon==0,"Swap occupied grid cells without changing the equipped item")

func spell_costs():
	var a=r.h
	a.spells=[0,1,2,3,4,5,6]
	var m=r.mobs[0]
	m.pos=a.pos+Vector3.FORWARD*2.32
	m.hp=2000
	m.max=2000
	m.angry=true
	for s in a.spells:
		a.spell=s
		a.mp=R.cost(a)-.1
		a.cd=0
		a.cast=0
		var before=m.hp
		r.action("Cast")
		if not check(a.mp==R.cost(a)-.1 and a.cd==0 and a.cast==0 and m.hp==before,"Reject "+R.SPELLS[s]+" below mana cost"):return false
		a.mp=R.cost(a)
		r.action("Cast")
		if not check(a.mp==0 and a.cd>0 and a.mana_wait>1 and a.cast==1,"Charge exactly once for "+R.SPELLS[s]):return false
	a.stealth=0
	r.tick(STEP)
	if not check(a.mp==0,"Mana has a recovery delay"):return false
	a.bag[1]=1
	r.action("Quick mana")
	return check(a.mp>0 and a.bag[1]==0,"Mana tonic restores spent magic")

func ally_pack():
	var a=r.h
	var ally=R.create(app.pref.o)
	ally.tag="Corin"
	ally.pos=r.world.spawn+Vector3.RIGHT*1.24
	for i in range(ally.items.size(),24): ally.items.append(60+i)
	var saved=ally.items.duplicate()
	var coins=ally.gold+a.gold
	var tonics=a.bag[1]+ally.bag[1]
	r.actors["guest"]=ally
	r.hurt("guest",1000)
	var idx=r.objects.size()-1
	var box=r.objects[idx]
	r.hurt("guest",1000)
	if not check(r.objects.size()==idx+1 and ally.items.is_empty() and ally.gold==0 and ally.worn.is_empty() and box.contents==saved,"A fallen ally drops one chest including equipment"):return false
	stage(ally.pos+Vector3.BACK*.8)
	r.action("Use")
	if not check(ally.hp>0,"Revive the companion without cloning items"): return false
	r.action("Use")
	await process_frame
	await process_frame
	if not check(app.screen=="chest" and app.menu.chest_idx==idx,"Companion can open another player's chest"): return false
	r.action("take_slot",100*idx+23)
	r.action("take_slot",100*idx+23)
	if not check(a.items.back()==saved[23] and a.items.count(saved[23])==1 and box.contents[23]==-1 and a.gold==coins and a.bag[1]==tonics,"Last slot and supplies transfer once, including repeated input"):return false
	r.action("chest",idx*10+9)
	if not check(a.items.size()==24 and not box.used,"Full packs leave unclaimed gear in the cache"):return false
	app.back()
	ally.chest=idx
	r.action("chest",idx*10+9)
	r.take_chest("guest",idx*10+9)
	return check(box.used and ally.items.size()==5,"A second party member can recover the rest")
