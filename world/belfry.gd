extends RefCounted
## An optional room grafted onto an unoccupied outside wall after legacy
## fixtures, shortcuts and flooded routes. The old floor is a stable prefix.
const TITLES=["The Singing Vault","The Well of Echoes","The Split Choir","The Silent Transept"]
const VERSES=["The sexton rang for three daughters. Only the bells answered.",
	"The lowest voice was buried with the town. The water brought it back.",
	"Miners taught the stone a lullaby. They made the mistake of listening.",
	"The sand remembers every footstep. It keeps the last one for itself.",
	"At dawn she cut the ropes. By dusk the bells were singing again."]
const WORDS=["Low","Middle","High"]
const HUES=["ce8650","7ac4bc","ede4aa"]
const DIRS=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const Treasures=preload("res://game/treasures.gd")

static func carve(w,reserved,depth,art_seed):
	var rng=RandomNumberGenerator.new()
	rng.seed=art_seed^0x128aad
	var occupied=reserved.duplicate()
	for f in w.features:
		for k in ["block","other"]:
			if f.has(k): occupied[f[k]]=true
	var spots=[]
	for c in w._room_at:
		var id=w._room_at[c]
		if id<=0 or id>=w.rooms.size() or c in w.wing or c in w.vaults or c in w.diving_pool or c in occupied or c in w.ramps: continue
		if w.liquids.get(c) is String or w.water_depth(w.center(c))>.74: continue
		for d in DIRS:
			if c+d in w.cells or c-d not in w._room_at or c-d in occupied: continue
			var bias=2.0 if id==w._room_at[w.cell(w.exit)] else 0.0
			spots.append([rng.randf()+bias,c,d])
	spots.sort_custom(func(a,b): return a[0]<b[0])
	var style=rng.randi_range(0,3)
	for span in [3,2]:
		for pick in spots:
			var c=pick[1]
			var d=pick[2]
			var side=Vector2i(-d.y,d.x)
			if c+d+side in w.cells or c+d-side in w.cells: continue
			var empty=true
			for y in range(2,6+span*2):
				for x in range(-span-1,span+2):
					if c+d*y+side*x in w.cells:
						empty=false
						break
				if not empty: break
			if not empty: continue
			_build(w,c,d,side,span,style,rng,depth)
			return

static func _build(w,c,d,side,span,style,rng,depth):
	var start=w.heights[c]
	var rise=.54 if rng.randi()%2==0 or w.liquids.has(c) else -.54
	var h=start+rise*2
	var mid=c+d*(3+span)
	var code=900+depth
	var order=[0,1,2]
	for j in [2,1]:
		var i=rng.randi_range(0,j)
		var hold=order[i]
		order[i]=order[j]
		order[j]=hold
	var count=3+mini(2,(depth-1)/6)
	while order.size()<count:
		order.append((order.back()+rng.randi_range(1,2))%3)
	var at=span-1
	var ringers=[w.center(mid-side*at),w.center(mid+d*at),w.center(mid+side*at)]
	for i in 3: ringers[i].y=h
	var prize=w.center(mid)
	prize.y=h
	var forward=Vector3(d.x,0,d.y)
	w.belfry={"id":code,"gate":w.center(c),"center":prize,"dir":forward,"bells":ringers,
		"style":style,"title":TITLES[style],"order":order,"tiles":{},"size":span,
		"drop":Treasures.stock(1+(depth-1)/4,rng.randi_range(0,11)),
		"book":Treasures.stock(1+(depth-1)/4,rng.randi_range(12,15))}
	w.hall_centers[code]=mid
	w.floor_plan[code]=["chapel","observatory","sanctum","reliquary"][style]
	for s in [1,2]:
		var key=c+d*s
		w.cells[key]=true
		w.belfry.tiles[key]=true
		w.heights[key]=start+rise*(s-.5)
		w.ramps[key]=forward*rise*.5
		if w.liquids.has(c): w.liquids[key]=w.liquids[c]
	for y in range(-span,span+1):
		for x in range(-span,span+1):
			var dx=absi(x)
			var dy=absi(y)
			# Chamfered corners, drowned outer aisles, a walk around four
			# solid piers, or a cruciform chapel with projecting side bays.
			if style==0 and dx+dy>span+1: continue
			if style==2 and dx==at and dy==at: continue
			if style==3 and dx>1 and dy>1: continue
			var key=mid+side*x+d*y
			w.cells[key]=true
			w.belfry.tiles[key]=true
			w._room_at[key]=code
			w.heights[key]=h
			w.ceilings[key]=h+5.65+style*.42
			if style==1 and dx>0 and dy>0: w.liquids[key]=h+.23

static func populate(r):
	if r.town or not r.world.get("belfry") or not r.world.belfry.has("bells"): return
	if r.objects.any(func(o): return o.has("score")): return
	var b=r.world.belfry
	r.prop("chest",b.center)
	r.objects.back().score=0
	for i in 3:
		r.prop("chime",b.bells[i])
		r.objects.back().voice=i

static func chest(r):
	for o in r.objects:
		if o.has("score"): return o
	return {}

static func tune(r,id,o):
	var prize=chest(r)
	if prize.is_empty() or r.world.belfry.is_empty(): return
	var b=r.world.belfry
	var order=b.order
	if o.kind=="chest":
		r.event(id,VERSES[(r.depth-1)/4],"page")
		return
	if r.trap_clock-o.get("rung",-100.0)<.22: return
	o.rung=r.trap_clock
	r.fx("peal",o.pos+Vector3.UP*1.46,"tower"+str(o.voice))
	# Once opened, the bells remain playable, but cannot award the loot twice.
	if prize.score>=order.size() or prize.has("contents"): return
	if order[prize.score]!=o.voice:
		prize.score=1 if o.voice==order[0] else 0
		r.event("","The note fades. Start with "+WORDS[order[0]]+".")
		return
	prize.score+=1
	if prize.score<order.size(): return
	prize.contents=[b.drop,b.book,Treasures.stock(1+(r.depth-1)/4,16+(r.depth-1)%5)]
	prize.coins=18+r.depth*3
	r.fx("well",prize.pos+Vector3.UP*.64,"tuned")
	r.event("","The lock sings open   •   "+b.title)

static func bell(loot,i,front):
	var root=Node3D.new()
	root.rotation.y=atan2(front.x,front.z)
	# Swing around the headstock. The chain should stay attached as the
	# mouth travels past the clapper, even on the small treble bell.
	var yoke=Node3D.new()
	root.add_child(yoke)
	yoke.name="Bell"
	yoke.position.y=2.16-.09*i
	var body=loot.model(preload("res://game/catalog.gd").item([342,350,358][i]))
	yoke.add_child(body)
	body.scale*=.99-.13*i
	body.position.y=1.63-yoke.position.y
	var beacon=OmniLight3D.new()
	beacon.name="Voice"
	beacon.position=Vector3(.28,2.22,1.32)
	beacon.light_color=Color(HUES[i]).lightened(.21)
	beacon.omni_range=5.44
	root.add_child(beacon)
	return root
