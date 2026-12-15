extends SceneTree
## Offline integration check of item activation and large co-op snapshots.

const Room = preload("res://net/room.gd")
const Glyphs = preload("res://ui/glyphs.gd")
const Rules = preload("res://game/rules.gd")
const Catalog = preload("res://game/catalog.gd")
const Sim = preload("res://game/replication.gd")
const Checkpoint = preload("res://net/checkpoint.gd")
const Dungeon = preload("res://world/dungeon.gd")

func _initialize() -> void:
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name()!="headless" or AudioServer.get_driver_name()!="Dummy":
		quit(2)
		return
	call_deferred("_run")

func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 72311
	var sim = Sim.new()
	sim.world = Dungeon.new()
	sim.add_child(sim.world)
	var distinct := {}
	var icons := {}
	for i in Catalog.COUNT:
		var d = Catalog.item(i)
		assert(not distinct.has(d.name))
		distinct[d.name] = true
		var sprite := Glyphs.loot(d)
		var key := sprite.get_image().get_data().hex_encode().md5_text()
		assert(not icons.has(key))
		icons[key] = true
		var hero = Rules.create({"name":"Test","race":0,"job":1})
		hero.items = [i]
		hero.worn.clear()
		hero.hp = 1
		hero.mp = 0
		hero.st = 0
		sim.actors = {"solo":hero}
		if d.effect in ["coat_venom","coat_frost"]:
			hero.wpn=5
			hero.worn.weapon=15
			hero.items.append(15)
			sim.use_loot("solo",0,"activate")
			assert(hero.coat_n==d.power and hero.coat_t>0 and hero.items==[15])
			continue
		var before = hero.stats.duplicate()
		sim.use_loot("solo",0,"activate")
		if Rules.slot_for(d)!="":
			assert(hero.worn.size() == 1)
			sim.use_loot("solo",0,"activate")
			assert(hero.worn.is_empty())
			assert(hero.stats == before)
			assert(hero.ward == 0)
		else:
			assert(hero.items.is_empty())
	print("All item activations passed")
	var largest = 0
	var hottest = 0
	sim.actors.clear()
	for i in 4:
		var hero = Rules.create({"name":"Test","race":i,"job":i})
		hero.items = range(24)
		hero.notes = range(1,21)
		var id := "%016x" % rng.randi()
		sim.actors[id] = hero
	for d in range(1,21):
		for s in 5:
			sim.run_seed = s + 55
			sim.depth = d
			sim.world.generate(s + 55,d)
			sim.pop()
			var peer=sim.actors.keys()[0]
			for actor in sim.actors.values():
				actor.coat="venom"
				actor.coat_n=6
				actor.coat_t=90.0
				actor.hose_t=1.0
				actor.hose_pt=sim.world.spawn
			for j in 16:
				var kind=["ice","fire","icewall","shock"][j%4]
				sim.hazards.append({"kind":kind,"pos":sim.world.rooms[j%sim.world.rooms.size()],"id":peer,"life":2.3,"radius":1.32,"power":4,"tick":.12})
			for j in sim.world.features.size():
				var f=sim.world.features[j]
				if f.kind in sim.WOOD and f.hp>0: sim.ignite_wood(peer,j)
				if sim.burning_feats.size()>=12: break
			for m in sim.mobs:
				m.target = sim.actors.keys()[0]
				m.source = m.target
				m.dot = 5
				m.ticks = 4
				m.delay = .13
				m.pos += Vector3(rng.randf(),0,rng.randf())
			while sim.objects.size()<128:
				sim.prop("drop",Vector3(rng.randf()*18.0,0,rng.randf()*18.0))
				sim.objects[-1].item = Catalog.roll(rng,d)
			for actor in sim.actors.values():
				sim.prop("chest",actor.pos)
				var chest=sim.objects[-1]
				chest.owner_tag=actor.tag
				chest.contents=actor.items.duplicate()
				chest.coins=actor.gold
				chest.supplies=actor.bag.duplicate()
			var snapshot=sim.pack()
			snapshot.campaign="qa"
			snapshot.events={}
			for id in sim.actors:
				snapshot.events[id]=[]
				for j in 24:
					snapshot.events[id].append([j+1,"","hit",{"hit":sim.mobs[j%sim.mobs.size()].pos,"amount":j*7,"crit":false}])
			assert(Checkpoint.valid_state(snapshot,peer))
			var raw = var_to_bytes(snapshot)
			largest = maxi(largest,raw.size())
			hottest = maxi(hottest,raw.compress(FileAccess.COMPRESSION_DEFLATE).size())
	print("Validated 100 populated four-player snapshots. Largest packet ", largest, ", largest compressed ",hottest)
	assert(largest < Room.MAX_RAW)
	assert(hottest < Room.MAX_COMPRESSED)
	print("PASS")
	sim.free()
	quit()
