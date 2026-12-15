extends SceneTree
## Use --headless --audio-driver Dummy --script res://models/test_models.gd.
## No scene, window, game save or network session is required.
const RIG = preload("res://models/models.gd")
const ITEMS = preload("res://models/loot.gd")
const C = preload("res://game/catalog.gd")
const JOBS = ["warrior","barbarian","rogue","wizard","cleric","ranger","duelist","occultist","warden","alchemist"]
const RACES = ["human","elf","dwarf","goblin","skeleton","revenant","orc","shade","ratkin","ashen"]
const MOBS = ["skeleton","goblin","merchant","boneking","king","minotaur","troll","foreman","bogqueen","imp","rat","slime","mimic","spider","chest","portal","shrine","trap","coin","barrel","lore","potion","wraith","bat","toad","leech","ogre","crystalspider","scarab","jackal","cinderlord","hellhound","husk","plague","crawler","flesh","torch"]
var m = RIG.new()
var loot = ITEMS.new()
var failed := false

func require(condition:bool,issue:String):
	if not condition:
		failed = true
		push_error(issue)

func check_rig(node):
	var rig:Dictionary = node.get_meta("rig")
	for key in rig:
		require(rig[key].transform.is_finite(),node.name + " invalid transform on " + str(key))

func check_grip(node):
	var pivot = node.get_meta("rig").item
	var weapon = pivot.get_node("Equipped")
	require((weapon.transform*node.get_meta("grip")).length()<0.001,"Grip lost on "+str(node.name))

func check_axis(node,shape,first_person):
	var mesh=node.get_meta("rig").item.get_node("Equipped")
	var b=mesh.basis
	var forward=Vector3.FORWARD if first_person else Vector3.BACK
	if shape in ["bow","longbow"]:
		require((-b.x).dot(Vector3.FORWARD)>.999,"Wrong bow plane")
	elif shape=="crossbow":
		require(b.y.dot(Vector3.FORWARD)>.999,"Inverted crossbow")
	else:
		require(b.y.dot(Vector3.UP)>.999,"Grip no longer vertical in hand space")
		var alignment=(b.x if shape=="flail" else -b.x).dot(forward)
		var threshold=.85 if shape=="flail" else .94 if shape in ["mace","staff","scepter","wand"] else .999
		require(alignment>threshold,"Wrong facing for "+shape)

func _initialize():
	var tic = Time.get_ticks_msec()
	var count := 0
	for k in MOBS:
		for variant in m.variant_count(k):
			var model = m.make(k,variant)
			for f in 11:
				m.animate(model,f*0.1,f*0.1,f*0.1,f*0.1)
				if k=="trap": m.trap_height(model,f*0.1)
				if k=="chest": m.open_chest(model,f*0.1)
				check_rig(model)
			if model.get_meta("rig").has("head"):
				m.set_limb(model,"right_arm",false)
				require(not model.get_meta("rig")["arm-1"].visible,"Limb remained visible")
				m.set_limb(model,"right_arm",true)
				for f in 11:
					m.death(model,f*0.1,variant)
					check_rig(model)
				m.death(model,0,variant)
			model.free()
			count+=1
	print("%d creature and prop variants in %d ms" % [count,Time.get_ticks_msec()-tic])
	tic = Time.get_ticks_msec()
	for i in 100:
		var profile = {"palette":i%6,"face":(i/6)%5,"worn":{"hat":18+i%4,"coat":22+i%3,"feet":25,"hands":26,"shield":27+i%2}}
		var hero = m.hero(RACES[i%10],JOBS[i/10],"",0,null,profile)
		for f in 11:
			m.animate(hero,f*0.1,f*0.1,f*0.1,0,f*0.1,f*0.1)
			check_rig(hero)
		hero.free()
	print("100 hero combinations in %d ms" % (Time.get_ticks_msec()-tic))
	tic = Time.get_ticks_msec()
	for i in C.COUNT:
		var article=C.item(i)
		var turntable = loot.model(article)
		check_rig(turntable)
		if article.kind!="weapon":
			turntable.free()
			continue
		var tier:int = article.tier-1
		var profile = {"race":RACES[i%10],"offhand":["shield","buckler","torch","lantern","magic","none"][i%6],"guard":false,"spell":"frost"}
		var a = m.hands(article.base,tier,turntable,profile)
		var b = m.hero(RACES[i%10],JOBS[i%10],article.base,tier,loot.model(article),profile)
		for f in 11:
			var t := f*0.1
			m.pose(a,t,t,t,t,t,"fire")
			m.animate(b,t,t,t,t,t,t)
			check_rig(a)
			check_rig(b)
			check_grip(a)
			check_grip(b)
			check_axis(a,article.shape,true)
			check_axis(b,article.shape,false)
			require(a.get_meta("rig").guard.basis.z.z<0,"Boss faced camera")
		m.pose(a,1.0,0.0,0.0,1.0,0)
		var rig:Dictionary = a.get_meta("rig")
		require(rig.guard.position.y< -9.55,"Raised guard crowds the reticle")
		require((rig.guard.transform*Vector3(0,0,-3.73)).distance_to(rig.off.position)<0.01,"Shield hand lost contact")
		if b.get_meta("rig").has("shield"):
			var shield = b.get_meta("rig").shield
			require((shield.transform*Vector3(0,0,-3.73)).distance_to(Vector3(0,-10.5,2.48))<0.01,"Actor shield hand lost contact")
		a.free()
		b.free()
	print("Checked %d items and both weapon mounts in %d ms" % [C.COUNT,Time.get_ticks_msec()-tic])
	quit(1 if failed else 0)
