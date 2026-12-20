extends RefCounted
## The later pages of the grimoire. All changes to combat state happen here on
## the authority. Rays and bursts only carry rendering cues to other players.
const R=preload("res://game/rules.gd")
const Book=R.Book
# lifetime, radius, seconds between pulses
const FIELDS={
	"briar":[12.0,2.35,.08], "well":[8.0,2.7,1.0], "watch":[9.0,6.4,1.57],
	"starfall":[1.05,3.1,1.05], "clock":[7.0,3.55,.14],
	"blight":[14.0,1.48,.12], "eclipse":[3.0,4.15,.09]
}

static func open(r,a,b):
	return not r.walled(a,b) and r.world.clear(a,b)

static func nearby(r,at,radius):
	var result=[]
	for m in r.mobs:
		if m.hp<=0 or m.kind=="harrow" or r.flat(m.pos,at)>radius: continue
		if open(r,at,m.pos): result.append(m)
	return result

static func closest(r,at,radius):
	var targets=nearby(r,at,radius)
	targets.sort_custom(func(x,y): return at.distance_squared_to(x.pos)<at.distance_squared_to(y.pos))
	return targets

static func beam(r,start,end,kind):
	r.event("","","",{"ray":[start,end,kind]})

static func spot(r,a,i,contact):
	if i>=0: return r.mobs[i].pos
	var reach=contact.dist
	if a.pitch>-.12: reach=minf(5.1,reach)
	if contact.kind!="air" and reach>=contact.dist-.1: reach-=.56
	var front=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
	# Keep the centre on a navigable tile, including at a grazing hit on a
	# pillar or a door. Don't plant a field on the far side of an obstacle.
	while reach>.02:
		var at=a.pos+front*reach
		if r.world.cells.has(r.world.cell(at)) and open(r,a.pos,at):
			at.y=r.world.floor_y(at)
			return at
		reach-=.35
	return a.pos

static func plant(r,id,kind,at,power,wide=false):
	var spec=FIELDS[kind]
	var max_count=2 if kind in ["briar","blight","starfall"] else 1
	var count=0
	for i in range(r.hazards.size()-1,-1,-1):
		var prior=r.hazards[i]
		if prior.kind!=kind or prior.id!=id: continue
		count+=1
		if count>=max_count: r.hazards.remove_at(i)
	if r.hazards.size()>=16: r.hazards.pop_front()
	at.y=r.world.floor_y(at)+r.world.water_depth(at)
	var field={"kind":kind,"id":id,"pos":at,"life":spec[0],"radius":spec[1]*(1.15 if wide else 1.0),"power":power,"tick":0.0}
	var owner=r.actors[id]
	if kind=="clock" and R.perk(owner,"winter"): field.life+=3.0
	if kind=="watch" and R.perk(owner,"beacon"): field.life+=4.0
	if kind=="starfall" and R.perk(owner,"pyre"): field.radius*=2
	r.hazards.append(field)
	r.fx(kind,at+Vector3.UP*.15)

static func shatter(r,id):
	var a=r.actors[id]
	a.glass_time=0.0
	r.fx("fracture",a.pos+Vector3.UP*1.1,"shatter")
	for m in nearby(r,a.pos,3.6):
		beam(r,a.pos+Vector3.UP*1.1,m.pos+Vector3.UP*.86,"shard")
		r.hit(id,m,roundi(8+a.stats[3]+a.rank[8]+a.level*.6),false)

static func echo(r,id,m,amount):
	var factor=m.get("echo_power",.7)
	m.brand=0.0
	var count=0
	for other in closest(r,m.pos,5.4):
		if other==m or other.hp<=0: continue
		beam(r,m.pos+Vector3.UP,other.pos+Vector3.UP,"brand")
		r.hit(id,other,maxi(1,roundi(amount*factor)),false,"",false)
		count+=1
		if count==4: break
	r.fx("brand",m.pos+Vector3.UP,"brand")

static func cast(r,id,s,i,contact,hand):
	var a=r.actors[id]
	var key=Book.KEYS[s]
	var twin=R.twin(a,s)
	var power=(10.0+a.stats[3]*2+a.rank[8]*2+a.level)*(1.12 if a.rank[8]>=5 else 1.0)*(1.55 if twin else 1.0)
	var muzzle=a.pos+Vector3.UP*(1.08 if a.sneak else 1.45)+Vector3(-.135 if hand=="L" else .135,-.087,-.65).rotated(Vector3.RIGHT,a.pitch).rotated(Vector3.UP,a.yaw)
	var centre=a.pos+Vector3.UP*.82
	if s not in Book.SUPPORT:
		a.noise=1.55
		a.stealth=0.0
	if FIELDS.has(key):
		var at=spot(r,a,i,contact)
		beam(r,muzzle,at+Vector3.UP*.09,key)
		plant(r,id,key,at,power,twin)
		if key=="well": r.extinguish(at)
		r.grow(id,9 if s==15 else 8,.9)
		return
	match key:
		"peal":
			r.fx(key,centre)
			var reach=(5.4 if twin else 4.35)+(2.0 if R.perk(a,"chord") else 0.0)
			for m in nearby(r,a.pos,reach):
				if not m.boss:
					m.push=a.pos.direction_to(m.pos).slide(Vector3.UP)*7.4
					m.stun=maxf(m.stun,.81)
					m.wind=0.0
				r.hit(id,m,roundi(power*.75),false)
			for o in r.objects:
				if o.kind=="trap" and not o.used and r.flat(o.pos,a.pos)<reach and open(r,a.pos,o.pos):
					o.used=true
					o.rise=0.0
					r.fx("metal",o.pos+Vector3.UP*.2,"spikes")
		"moths":
			var swarm=closest(r,a.pos,10.5)
			for n in 3:
				var pick=swarm[n%swarm.size()] if swarm.size()>0 else null
				var start=muzzle+Vector3((n-1)*.078,.08 if n==1 else 0,0).rotated(Vector3.UP,a.yaw)
				var target=pick.pos+Vector3.UP*.93 if pick!=null else spot(r,a,-1,contact)+Vector3.UP
				beam(r,start,target,key+str(n))
				if pick!=null:
					r.hit(id,pick,roundi(power*.52),false)
					if pick.hp<=0: swarm.erase(pick)
		"glass":
			a.glass_time=12.0
			a.glass=roundi(12+power*.64)+(16 if R.perk(a,"mirror") else 0)
			r.fx(key,centre)
		"lance":
			var front=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
			var slope=tan(a.pitch)
			var end=contact.point
			beam(r,muzzle,end,key)
			for m in r.mobs:
				if m.hp<=0 or m.kind=="harrow": continue
				var delta=(m.pos-a.pos).slide(Vector3.UP)
				var d=delta.dot(front)
				if d<0 or d>contact.dist+.16 or (delta-front*d).length()>.72: continue
				var height=a.pos.y+(1.08 if a.sneak else 1.45)+d*slope-m.pos.y
				if height<-.1 or height>2.14 or not open(r,a.pos,m.pos): continue
				r.fx("shard",m.pos+Vector3.UP*.94)
				r.hit(id,m,roundi(power*1.19),false)
			if contact.kind!="air": r.fx("stone",end)
		"hook":
			var foe=r.mobs[i]
			beam(r,muzzle,foe.pos+Vector3.UP,key)
			if not foe.boss:
				foe.wind=0.0
				foe.stun=maxf(foe.stun,.92)
				var gap=maxf(0,r.flat(foe.pos,a.pos)-1.45)
				foe.push=foe.pos.direction_to(a.pos).slide(Vector3.UP)*minf(10.0,sqrt(17.0*gap))
			r.hit(id,foe,roundi(power*.69),false)
		"gale":
			a.wind=9.0
			a.dodge_cd=minf(a.dodge_cd,.15)
			r.fx(key,centre)
		"tithe":
			a.hp-=18
			a.rest=6.0
			a.mp=minf(R.mp(a),a.mp+(24 if R.perk(a,"toll") else 16))
			r.fx(key,centre)
		"brand":
			var foe=r.mobs[i]
			foe.brand=8.0
			foe.echo_power=(1.05 if twin else .72)+(.3 if R.perk(a,"bond") else .0)
			beam(r,muzzle,foe.pos+Vector3.UP,key)
			r.fx(key,foe.pos+Vector3.UP)
		"thread":
			a.sight=18.0
			r.fx(key,centre)
	r.grow(id,10 if s in [14,22] else (9 if s in [11,20] else 8),.85)

static func process_fields(r,dt):
	# A spring can extinguish fire, which removes entries from hazards. Iterate
	# a snapshot of references and leave the elemental loop to the simulation.
	for f in r.hazards.duplicate():
		if not FIELDS.has(f.kind): continue
		var id=f.id
		if not r.actors.has(id):
			r.hazards.erase(f)
			continue
		f.life-=dt
		f.tick-=dt
		if f.life<=0:
			if f.kind in ["starfall","eclipse"]:
				var star=f.kind=="starfall"
				r.fx("meteor" if star else "implode",f.pos+Vector3.UP*.28,"impact" if star else "eclipse")
				for m in nearby(r,f.pos,f.radius):
					var falloff=clampf(1.0-.34*r.flat(f.pos,m.pos)/f.radius,.62,1)
					if not m.boss:
						m.stun=maxf(m.stun,.58)
						m.push=f.pos.direction_to(m.pos).slide(Vector3.UP)*(4.75 if star else .85)
					r.hit(id,m,roundi(f.power*(2.32 if star else 1.85)*falloff),false)
			r.hazards.erase(f)
			continue
		if f.tick>0: continue
		f.tick+=FIELDS[f.kind][2]
		match f.kind:
			"well":
				r.extinguish(f.pos)
				for ally in r.actors.values():
					if ally.hp<=0 or r.flat(f.pos,ally.pos)>f.radius or not open(r,f.pos,ally.pos): continue
					ally.hp=minf(R.hp(ally),ally.hp+2+f.power*.12+(2 if R.perk(r.actors[id],"waterfall") else 0))
			"watch":
				var prey=closest(r,f.pos,f.radius)
				if prey.is_empty():
					f.tick=.22
					continue
				var target=prey[0]
				beam(r,f.pos+Vector3.UP*1.62,target.pos+Vector3.UP*.86,"sentry")
				r.fx("sentry",target.pos+Vector3.UP*.86,"ignite")
				r.hit(id,target,roundi(f.power*.52),false)
			"clock":
				for m in nearby(r,f.pos,f.radius): m.dilation=.22
			"briar":
				var caught=nearby(r,f.pos,f.radius)
				if not caught.is_empty():
					r.fx("thorns",f.pos+Vector3.UP*.2,"briar")
					for m in caught:
						m.slow=maxf(m.slow,3.8)
						if not m.boss:
							m.push=Vector3.ZERO
							m.stun=maxf(m.stun,2.0)
						r.hit(id,m,roundi(f.power*.81),false)
					r.hazards.erase(f)
			"blight":
				var spores=nearby(r,f.pos,f.radius)
				if not f.get("bloom",false):
					if spores.is_empty(): continue
					f.bloom=true
					f.life=4.7
					r.fx("spores",f.pos+Vector3.UP*.3,"blight")
				f.tick=.66
				f.radius=minf(3.6,f.radius+.42)
				for m in spores:
					m.slow=maxf(m.slow,.8)
					r.hit(id,m,maxi(1,roundi(f.power*.31)),false)
			"eclipse":
				for m in nearby(r,f.pos,f.radius):
					if m.boss: continue
					m.slow=maxf(m.slow,.35)
					var strength=minf(4.6,r.flat(m.pos,f.pos)*4.0)
					m.push=m.pos.direction_to(f.pos).slide(Vector3.UP)*strength
