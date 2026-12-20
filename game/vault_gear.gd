extends RefCounted
## Secondary weapon and consumable effects reuse the simulation's combat,
## visibility and field rules. Equipping a second copy never stacks a perk.
const R=preload("res://game/rules.gd")
const Arcana=preload("res://game/arcana.gd")

static func weapon(r,id,m,base,key):
	var a=r.actors[id]
	var at=m.pos+Vector3.UP*.86
	match key:
		"opening":
			if m.hp>=m.max: base=roundi(base*1.35)
		"interrupt":
			if m.wind>0 and not m.boss:
				m.wind=0.0
				m.stun=maxf(m.stun,.61)
				r.fx("metal",at,"parry")
		"ricochet","bore":
			var front=Vector3.FORWARD.rotated(Vector3.UP,a.yaw)
			for other in Arcana.closest(r,m.pos,5.8):
				if other==m: continue
				var offset=(other.pos-m.pos).slide(Vector3.UP)
				if key=="bore" and (offset.dot(front)<0 or absf(offset.cross(front).y)>.84): continue
				Arcana.beam(r,at,other.pos+Vector3.UP*.86,"bow" if key=="ricochet" else "shard")
				r.hit(id,other,roundi(base*(.4 if key=="ricochet" else .7)),false)
				break
		"renew":
			if a.mp<R.mp(a)*.5: a.mp=minf(R.mp(a),a.mp+4)
		"dredge":
			if not m.boss:
				m.push=m.pos.direction_to(a.pos).slide(Vector3.UP)*minf(4.5,maxf(0,r.flat(a.pos,m.pos)-.7)*2.2)
				m.slow=maxf(.63,m.slow)
		"leech":
			if r.soaked(m):
				a.hp=minf(R.hp(a),a.hp+5)
				Arcana.beam(r,at,a.pos+Vector3.UP,"drain")
		"soak":
			m.wet=maxf(m.get("wet",0),6.0)
			r.extinguish(m.pos)
			r.fx("splash",at)
		"skate": r.field_at(id,m.pos,"ice",4,.64)
		"fault":
			if m.slow>0: base=roundi(base*1.6)
		"tremor":
			for other in Arcana.nearby(r,m.pos,2.1):
				if not other.boss: other.stun=maxf(.4,other.stun)
			r.fx("metal",m.pos+Vector3.UP*.17,"stone")
		"shell":
			a.glass=maxi(a.glass,mini(18,a.glass+3))
			a.glass_time=maxf(a.glass_time,5.5)
		"sidestep":
			if a.dodge_cd>0: base=roundi(base*1.5)
		"embers": r.field_at(id,m.pos,"fire",3+r.depth*.29,.58)
		"whisper":
			if a.stealth>0 or (a.sneak and not m.angry): a.hp=minf(R.hp(a),a.hp+15)
		"crowd":
			if Arcana.nearby(r,a.pos,4.4).size()>=2: a.mp=minf(R.mp(a),a.mp+6)
		"carve":
			a.notches=(a.get("notches",0)+1)%3
			if a.notches==0:
				m.brand=8.0
				m.echo_power=.72
				r.fx("brand",at)
		"orbit":
			if a.mp>=3:
				a.mp-=3
				for other in Arcana.nearby(r,m.pos,4.7):
					if other==m or other.boss: continue
					other.push=other.pos.direction_to(m.pos).slide(Vector3.UP)*minf(7,sqrt(r.flat(other.pos,m.pos)*16))
					Arcana.beam(r,at,other.pos+Vector3.UP,"eclipse")
		"regicide":
			if m.boss or m.get("elite",false): base=roundi(base*1.4)
		"last":
			if a.hp<R.hp(a)*.3: base=roundi(base*1.7)
	return base

static func use(r,id,item):
	var a=r.actors[id]
	if item.effect=="teach":
		var spell=item.power
		if spell in a.spells:
			a.talents+=1
			r.event(id,"Studied "+R.SPELL_NAMES[spell]+"   •   +1 skill point","level")
		else:
			a.spells.append(spell)
			a.spell=spell
			r.event(id,"Learned "+R.SPELL_NAMES[spell]+"   •   Right hand","page")
		return
	var heal=0
	var mana=0
	var stamina=0
	var sound="drink"
	var kind="heal"
	var power=12+2*a.stats[3]+a.level
	match item.id:
		376:
			heal=14
			stamina=22
		377:
			heal=12
			mana=10
		378,386:
			a.glass=maxi(a.glass,22 if item.id==378 else 28)
			a.glass_time=maxf(a.glass_time,12)
			if item.id==386: heal=15
			kind="glass"
		379,392:
			a.sight=maxf(a.sight,25 if item.id==379 else 20)
			if item.id==392: mana=R.mp(a)
			kind="thread"
		380,385,390,394,395,399:
			kind={380:"briar",385:"well",390:"watch",394:"clock",395:"starfall",399:"eclipse"}[item.id]
			Arcana.plant(r,id,kind,a.pos,power)
			sound=kind
			kind=""
		381:
			heal=30
			a.breath=18
		382,393:
			var n=9 if item.id==382 else 13
			a.stealth=maxf(n,a.stealth)
			if item.id==382: mana=16
			else: a.wind=maxf(a.wind,13)
			kind="shadow"
		383:
			r.extinguish(a.pos)
			for m in Arcana.nearby(r,a.pos,5.2):
				m.wet=7.0
				r.extinguish(m.pos)
				r.fx("splash",m.pos+Vector3.UP*.83)
			sound="splash"
			kind="water"
		384:
			stamina=R.stamina(a)
			a.wind=maxf(a.wind,18)
			kind="gale"
		387:
			heal=38
			stamina=R.stamina(a)
		388:
			a.haste=maxf(a.haste,18)
			mana=R.mp(a)
			kind="gale"
		389:
			Arcana.cast(r,id,9,-1,{},"R")
			kind=""
			sound="peal"
		391:
			heal=24
			mana=27
		396:
			heal=50
			a.haste=maxf(a.haste,10)
		397:
			heal=44
			mana=44
		398:
			for ally in r.actors.values():
				if ally.hp>0: R.fill(ally)
			sound="tuned"
	var ratio=1.35 if item.kind=="potion" and a.job==9 else 1.0
	a.hp=minf(R.hp(a),a.hp+heal*ratio)
	a.mp=minf(R.mp(a),a.mp+mana*ratio)
	a.st=minf(R.stamina(a),a.st+stamina*ratio)
	if kind!="": r.fx(kind,a.pos+Vector3.UP*.69)
	r.event(id,item.name+" used",sound)
