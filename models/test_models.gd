extends SceneTree
## Use --headless --audio-driver Dummy --script res://models/test_models.gd -- --verify.
## No scene, window, game save or network session is required.
const RIG = preload("res://models/models.gd")
const ITEMS = preload("res://models/loot.gd")
const C = preload("res://game/catalog.gd")
const JOBS = ["warrior","barbarian","rogue","wizard","cleric","ranger","duelist","occultist","warden","alchemist"]
const RACES = ["human","elf","dwarf","goblin","skeleton","revenant","orc","shade","ratkin","ashen"]
const MOBS = ["skeleton","goblin","merchant","boneking","king","minotaur","troll","foreman","bogqueen","imp","rat","slime","mimic","spider","chest","portal","shrine","trap","coin","barrel","lore","potion","wraith","bat","toad","leech","ogre","crystalspider","scarab","jackal","cinderlord","hellhound","husk","plague","crawler","flesh","torch","harrow"]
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

func check_pair(a,b,shape):
	var pair:Dictionary = a.get_meta("rig")
	var actor:Dictionary = b.get_meta("rig")
	var bow:bool = shape in ["bow","longbow"]
	require(pair.item.get_parent()==(pair.off if bow else pair.main),shape+" wrong camera grip parent")
	require(actor.item.get_parent()==(actor.elbow1 if bow else actor["elbow-1"]),shape+" wrong third-person grip parent")
	var initial := 0.0
	var start_hand := Vector3.ZERO
	var start_actor := Vector3.ZERO
	for frame in 11:
		var pull := frame*0.1
		m.pose(a,pull,0,0,0,0,"bolt",pull)
		m.animate(b,pull,0,0,0,0,0,pull)
		var socket:Vector3 = a.get_meta("support")
		require(not pair.guard.visible and not pair.held.visible and pair.off.visible,shape+" conflicting offhand")
		require(not actor.has("lamp") and not actor.has("shield"),shape+" third-person offhand overlap")
		var grip:Node3D = pair.off if bow else pair.main
		var support:Node3D = pair.main if bow else pair.off
		require((grip.transform*socket).distance_to(support.position)<0.01,shape+" second grip slipped")
		var right:Transform3D = actor["arm-1"].transform*actor["elbow-1"].transform
		var left:Transform3D = actor.arm1.transform*actor.elbow1.transform
		var world_item:Transform3D = (left if bow else right)*actor.item.transform
		var palm := Vector3(0,-10.5,2.48)
		var right_fist:Vector3 = right*actor["fist-1"].transform*palm
		var left_fist:Vector3 = left*actor.fist1.transform*palm
		require((left_fist if bow else right_fist).distance_to(world_item.origin)<0.01,shape+" primary hand detached")
		require((right_fist if bow else left_fist).distance_to(world_item*socket)<0.01,shape+" actor support detached")
		if pair.has("arrow"):
			var nock:Vector3 = a.get_meta("nock")
			if bow:
				var contact:Vector3 = nock-a.get_meta("finger_axis")*2.03
				require(pair.off.position.x<0.0 and pair.main.position.x>pair.off.position.x,shape+" wrong hand pulls")
				require((grip.transform*contact).distance_to(pair.main.position)<0.01,shape+" string missed right fingers")
				require((world_item*contact).distance_to(right_fist)<0.01,shape+" third-person string missed right fingers")
				if frame==0:
					start_hand = pair.main.position
					start_actor = right_fist
				if frame==10:
					var tip:Vector3 = grip.transform*pair.arrow.transform*Vector3(0,0,-23)
					require(tip.z<0 and Vector2(tip.x,tip.y).length()<0.01,shape+" arrow misses sight")
					require(pair.main.position.x>5.0 and pair.main.position.y< -4 and pair.main.position.z>start_hand.z+3,shape+" draw must pull toward lower right")
					require(right_fist.x< -1 and right_fist.z<start_actor.z-2 and left_fist.x>1,shape+" actor drew with wrong hand")
					var heading:Vector3 = (actor.body.basis*world_item.basis*actor.arrow.basis*Vector3.FORWARD).normalized()
					require(heading.z>0.99,shape+" actor firing sideways")
			if frame==0: initial = nock.z
			if frame==10: require(nock.z-initial>3.0,shape+" draw length too short")
			require(nock.distance_to(pair.arrow.position)<0.001,shape+" arrow detached")
			for side in [-1,1]:
				var cord:Transform3D = pair["cord"+str(side)].transform
				require(cord.origin.distance_to(nock)<0.001,shape+" string detached")
				var limb:Vector3 = cord*Vector3.UP
				require(absf(limb.x)>11.8 or absf(limb.y)>14.6,shape+" string misses limb")
	m.pose(a,2,0,0.71,0,0)
	m.animate(b,2,0,0.71,0)
	if pair.has("arrow"): require(not pair.arrow.visible,shape+" missed release")
	if bow:
		require(not actor.arrow.visible,shape+" third-person arrow remained after release")
		require(pair.main.position.distance_to(pair.off.transform*a.get_meta("nock"))>8,shape+" right hand followed released string")
		var attacking:Transform3D = actor["arm-1"].transform*actor["elbow-1"].transform*actor["fist-1"].transform
		var released:Transform3D = actor.arm1.transform*actor.elbow1.transform*actor.item.transform
		require((attacking*Vector3(0,-10.5,2.48)).distance_to(released*b.get_meta("nock"))>4,shape+" actor right hand followed released string")
	m.pose(a,3,0,0,0,0)
	m.animate(b,3,0,0,0)
	if pair.has("arrow"): require(pair.arrow.visible,shape+" failed to nock")
	if actor.has("arrow"): require(actor.arrow.visible,shape+" actor failed to nock")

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
			if model.get_meta("rig").has("head") or k in ["spider","crystalspider","slime","bat"]:
				m.bleed(model,0.74,1.1)
				for f in 11:
					m.death(model,f*0.1,variant)
					check_rig(model)
				m.death(model,0,variant)
				m.bleed(model,0,1.2)
				require(not model.get_meta("bleeder").pool.visible,"Gore disabled but pool still present")
			model.free()
			count+=1
	print("%d creature and prop variants in %d ms" % [count,Time.get_ticks_msec()-tic])
	tic = Time.get_ticks_msec()
	for i in 100:
		var profile = {"palette":i%6,"face":(i/6)%5,"worn":{"hat":18+i%4,"coat":22+i%3,"feet":25,"hands":26,"shield":27+i%2}}
		var hero = m.hero(RACES[i%10],JOBS[i/10],"",0,null,profile)
		require(hero.get_meta("pigment")==Color(RIG.RULES.DYES[profile.palette]),"Dye mismatch")
		for f in 11:
			m.animate(hero,f*0.1,f*0.1,f*0.1,0,f*0.1,f*0.1,0,f*0.1)
			check_rig(hero)
		hero.free()
	print("100 hero combinations in %d ms" % (Time.get_ticks_msec()-tic))
	var unarmed = m.hands("sword",0,null,{"unarmed":true,"offhand":"none"})
	require(not unarmed.get_meta("rig").has("stock"),"Phantom weapon while unarmed")
	var glyphs := {}
	var spell_colors := {}
	var gestures := {}
	for spell in RIG.RULES.SPELLS:
		m.pose(unarmed,1.03,0,0,0,0.51,spell)
		check_rig(unarmed)
		var hand:Dictionary = unarmed.get_meta("rig")
		var glyph = hand.spell
		# Different mesh resources can still contain identical fallback geometry.
		glyphs[hash(glyph.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])]=true
		spell_colors[glyph.material_override.get_shader_parameter("dye")]=true
		gestures[hash([hand.finger0.transform,hand.finger1.transform,hand.finger2.transform,hand.finger3.transform])]=true
	var spell_count := RIG.RULES.SPELLS.size()
	require(glyphs.size()==spell_count,"Spell glyphs share geometry")
	require(spell_colors.size()==spell_count,"Spell dyes are duplicated")
	require(gestures.size()==spell_count,"Spell gestures are duplicated")
	m.pose(unarmed,2,0,0,0,0,"water")
	m.pose(unarmed,2.01,0,0,0,1,"water")
	m.pose(unarmed,2.22,0,0,0,0.5,"water")
	var extended:Vector3 = unarmed.get_meta("rig").palm.position
	m.pose(unarmed,2.23,0,0,0,1,"water")
	require(unarmed.get_meta("rig").spell.visible and extended.distance_to(unarmed.get_meta("rig").palm.position)<0.5,"Tidal hose retracted between pulses")
	var caster = m.hero("human","wizard","staff",0,null,{"spell":"water"})
	m.animate(caster,2.22,0,0,0,0,0.5)
	m.animate(caster,2.23,0,0,0,0,1)
	check_rig(caster)
	var remote = caster.get_meta("rig").spell
	require(remote.visible and remote.mesh==unarmed.get_meta("rig").spell.mesh,"Remote Tidal hose dropped its glyph")
	caster.free()
	m.pose(unarmed,1.0,1.0,0.0,0.0,0.0,"bolt",0,1)
	require(unarmed.get_meta("rig").palm.visible,"No swimming stroke")
	unarmed.free()
	var switched = m.hands("dagger",0,loot.model(C.item(16)))
	require(not switched.get_meta("paired") and not switched.get_meta("rig").has("cord1"),"Bow remained after weapon switch")
	switched.free()
	tic = Time.get_ticks_msec()
	for i in C.COUNT:
		var article=C.item(i)
		var turntable = loot.model(article)
		check_rig(turntable)
		if article.shape in ["bow","longbow","crossbow"]:
			var mount = turntable.get_meta("rig")
			require(mount.tackle.get_parent()==mount.body and mount.tackle.transform==Transform3D.IDENTITY,"Uncentered inventory tackle")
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
		if a.get_meta("paired"): check_pair(a,b,article.shape)
		elif a.get_meta("has_guard"): require((rig.guard.transform*Vector3(0,0,-3.73)).distance_to(rig.off.position)<0.01,"Shield hand lost contact")
		else: require(not rig.guard.visible,"Phantom shield appeared")
		if b.get_meta("rig").has("shield"):
			var shield = b.get_meta("rig").shield
			require((shield.transform*Vector3(0,0,-3.73)).distance_to(Vector3(0,-10.5,2.48))<0.01,"Actor shield hand lost contact")
		a.free()
		b.free()
	print("Checked %d items and both weapon mounts in %d ms" % [C.COUNT,Time.get_ticks_msec()-tic])
	quit(1 if failed else 0)
