extends RefCounted
# All character progression is serializable by value and lives with the hero.
const Catalog = preload("res://game/catalog.gd")
const JOBS = ["warrior","barbarian","rogue","wizard","cleric","ranger","duelist","occultist","warden","alchemist"]
const RACES = ["human","elf","dwarf","goblin","skeleton","revenant","orc","shade","ratkin","ashen"]
const START = [0,3,6,9,12,16,1,11,13,8]
const JOB_TEXT = [
	"Shield training. Stop 85% of a frontal blow.",
	"Rage. Strike 35% harder below half health.",
	"Backstab. Triple damage on unaware foes.",
	"Focus. Cheaper spells and faster staff attacks.",
	"Mercy. Healing costs half and reaches allies.",
	"Longshot. Bows hit 30% harder from six paces.",
	"Riposte. Your first hit after a parry deals double.",
	"Blood rite. Drain twice as much life from a foe.",
	"Iron oath. A shield bash knocks attackers back.",
	"Distiller. Stronger potions and lasting fire fields."
]
const RACE_TEXT = [
	"Adaptable. Earn 10% more experience.",
	"Night sight. Light reaches farther into the dark.",
	"Stout. Recover health twice as fast.",
	"Kinship. Goblins ignore you until you fight.",
	"Undead. Skeletons ignore you. Food has no effect.",
	"Restless. Recover 5 health with each kill.",
	"Heavy hand. Melee impacts shove enemies farther.",
	"Shrouded. Harder to spot while crouching.",
	"Scavenger. Find extra gold on every fallen foe.",
	"Cinderborn. Take 70% less damage from flames."
]
const BASE = [[5,3,5,2,2],[7,3,5,1,1],[3,6,2,2,5],[1,3,2,8,3],[3,2,5,5,2],[3,5,2,2,6],[4,6,3,1,3],[2,3,2,7,3],[5,1,7,2,2],[2,3,3,5,5]]
const MODS = [[1,0,1,1,0],[0,2,-1,2,0],[2,-1,3,0,0],[0,2,0,-1,2],[1,0,2,0,0],[1,0,1,2,-1],[3,-1,2,-1,0],[-1,2,0,2,0],[0,2,-1,0,3],[0,0,1,1,1]]
const DYES = ["8a3929","456a65","766049","504d6e","4b5d38","858786"]
const WORN = ["weapon","shield","head","body","gloves","boots","amulet","ring","relic","light"]
const SLOT_NAMES = ["Main hand","Shield","Head","Torso","Gloves","Boots","Amulet","Ring","Relic","Light"]
const VILLAGERS = ["merchant","smith","healer","scholar","pedlar","herbalist"]
const STATS = ["Strength","Dexterity","Constitution","Intelligence","Perception"]
const STATS_INFO = ["Melee power","Attack & move speed","Health & stamina","Mana & spell power","Critical hits & bows"]
const WEAPONS = ["sword","axe","dagger","staff","mace","bow"]
const POWER = [9,14,6,5,11,8]
const SPEED = [.49,.72,.31,.5,.56,.67]
const SCHOOLS = [0,1,0,2,2,3]
const SKILLS = ["Blades","Axes","Blunt","Archery","Blocking","Fortitude","Athletics","Stealth","Sorcery","Restoration","Illusion","Alchemy"]
const TRAITS = ["Sword and dagger damage","Axe damage","Mace and staff damage","Bow damage","Guard strength","Maximum health","Stamina recovery","Sneak speed","Offensive magic","Healing spells","Shadow duration","Potion strength"]
const MASTERY = ["+10% critical","Opening blow +30%","Longer staggers","Long shots +25%","Lower guard cost","+12 health","Cheaper sprint","Ambush refills stamina","+12% spell damage","+10 healing","+4s shadow veil","18% to save a dose"]
const Book=preload("res://game/grimoire.gd")
const SPELLS=Book.KEYS
const SPELL_NAMES=Book.NAMES
const COST=Book.COST
const INFO=Book.INFO
const ITEMS = ["potion","mana","bread","map"]
const TOWN = {
	"smith":["Harl of Karn","My people cast the king’s clock. I still have the dies. Let me put the metal to better use.","Reforge held weapon   /   18 gold"],
	"healer":["Iva the apothecary","These bottles used to hold lamp oil. Wash them well. When you see Sallow’s reeds, tell her that her garden still grows.","Buy 3 draughts   /   15 gold"],
	"scholar":["Orin the archivist","Each time the bell rings, a line vanishes from my ledger. I need the pages you find on the other side.","Transcribe notes   /   +12 XP each"]
}
const WARDEN_TALE=[
	"Corvane was the only knight to follow Vael into the crypts. His oath outlived his flesh. His last order was to hold the gate against anyone who spoke his king’s name.",
	"They buried Sallow under a willow. Its bark split in the shape of a mouth. Every root in the Mire is hers now, and every wound in the mud feeds her.",
	"Muldrak told the miners to go home before the last blast. No one did. Their picks still strike the walls whenever he lifts his hammer.",
	"Asterion promised to guard the door for a single night. The king stopped the clock. Even now, the beast waits for a square of dawn on the floor.",
	"At the foot of the throne, you find the marks from all your earlier attempts. Vael has been turning back the day. He can take your morning, but he cannot take your memory."
]
const ITEM_NAMES = ["Healing draught","Mana tonic","Bread","Survey scroll"]
const WARDENS = ["Sir Corvane","Mother Sallow","Muldrak","Asterion the Lost","Vael Orrin"]
const BOSS = ["boneking","bogqueen","foreman","minotaur","king"]
const NAMES = {"harrow":"The Harrow","flesh":"The Borrowed Body","husk":"Hollow pilgrim","plague":"Plague bearer","crawler":"The Unburied","rat":"Giant rat","goblin":"Goblin scout","skeleton":"Risen guard","spider":"Crypt spider","slime":"Bog ooze","troll":"Cave troll","imp":"Cinder imp","mimic":"Mimic"}
const ENEMIES = [["rat","skeleton","goblin","spider"],["slime","spider","goblin","skeleton"],["goblin","troll","imp","spider"],["troll","imp","skeleton","slime"],["imp","troll","skeleton","spider"]]
# Vitality, attack, speed
const FOES = {"harrow":[800,34,3.8],"flesh":[56,13,1.78],"husk":[32,9,1.9],"plague":[29,10,2.1],"crawler":[22,7,3.0],"rat":[14,5,2.5],"skeleton":[25,8,1.65],"goblin":[21,7,2.1],"spider":[17,6,2.6],"slime":[28,7,1.3],"troll":[45,13,1.35],"imp":[19,8,1.85],"mimic":[32,11,2.1]}
const PRICES = [10,8,4,17,28,32,35,50]
const OFFERS = ["Healing draught","Mana tonic","Bread","Survey scroll","Temper held weapon","Reinforce armour","Learn a new spell","Train a skill  +1 point"]
const DIFFICULTIES = ["Pilgrim","Adventurer","Nightmare"]
const OBJECTS = {"pedlar":"Trade with Berrin","herbalist":"Trade with Ysra","rest":"Rest at the Copper Bell","smith":"Visit Harl","healer":"Speak with Iva","scholar":"Consult Orin","stash":"Open storehouse","chest":"Open chest","barrel":"Break barrel","lore":"Read field note","shrine":"Pray at shrine","echo":"Listen at the bell","portal":"Descend together","merchant":"Trade with Edda","coin":"Collect gold","potion":"Take draught","trap":"Disarm spikes","revive":"Revive ally"}
const CHAPTERS = ["The Royal Crypts","The Drowned Mire","The Hollow Mines","The Sand Labyrinth","The Burning Deep"]
const OPENING = "King Vael Orrin asked the dark beneath Caerholt to spare him death. The Gloam took his name as payment. Now the crypt bell rings each night, and the dead come home.\n\nTonight the bell rings twice. The second note is your voice."
const STORY = [
	"A bell rope hangs from the ceiling, frayed at the height of a child’s hand. Someone has sewn five knots into it. Below the first knot, a silver thread leads into the tomb of Corvane, the king’s last knight.",
	"Sallow tried to save her patients from the flood. When the water closed over her mouth, a thousand reeds began to breathe. The little lights drifting between them are still looking for the way home.",
	"In Karn Ostrum the dead mine silver for the king’s clock. Between the blows of their picks, you hear a second rhythm. Foreman Muldrak is tapping out a warning to the surface.",
	"The first kings sealed Asterion inside a maze. Vael offered him the key if he would guard the gate. The beast is wearing it around his neck. There are no teeth on it.",
	"Beneath the throne, the roots of Caerholt burn without turning to ash. Vael is winding the hands of his clock backwards. With every turn, one of your old scars opens."
]
const NOTES = [
	"I took the oath today. The king made me promise to guard him even from the man he might become.  — Corvane",
	"The gravedigger asked for twenty empty stones. I have cut your name into one already. Forgive me.  — Edda",
	"At sunrise we counted the same funeral twice. Only the bell child seemed to notice.",
	"The knight buried his own crown here. He thought it would make him harder to find.",
	"Sallow said to follow the moths. They remember the road from before the flood.",
	"The reeds whisper the names of the sick. I heard mine today, in my mother’s voice.",
	"Never put your ear to the water. Something below is trying to learn your face.",
	"She made me promise to take a little mud home. Plant an apple seed in it, she said.",
	"Silver wire by the mile. Where is it going? None of us has seen a single coin.",
	"The foreman counts our shift by the tolls. The last shift has lasted eighty years.",
	"Found a list of tomorrow’s dead pinned to the lift. My name has been crossed out nine times.",
	"We built a clock with no hour hand. His Majesty only wants to know when it is yesterday.",
	"Asterion keeps a garden of pebbles in the shape of the stars. He has never seen them.",
	"We have mapped this room before. Each time we turn the page, another door appears.",
	"I left a thread on the stair. The other end was tied around my finger when I woke.",
	"The key is hollow. Blow into it and you can hear the wind on the hill above Caerholt.",
	"Nothing down here casts a shadow except the crown. It casts one for each of us.",
	"Vael has forgotten the name of his daughter. It is the last word left on the bell.",
	"If you hear the bell twice, strike between the notes. That is where the day begins again.",
	"There is a little girl asleep under the clock. Please let her sleep through the morning.  — Vael"
]
const ENDING = "The crown strikes the stones between two notes. The bell child opens her eyes. She asks what day it is, and for the first time in a hundred years, no one knows.\n\nUp on the hill, Edda is planting an apple tree."
static func create(cfg,loop=0):
	var job = cfg.job
	var weapon=START[job]
	var w=weapon/3
	var race = cfg.race
	var stats = BASE[job].duplicate()
	for i in 5: stats[i] += MODS[race][i]
	var h = {
		"tag":cfg.name,"race":race,"job":job,"stats":stats,"level":1,"xp":0,"points":0,"talents":0,"loop":loop,
		"items":[weapon,28+job,38+race%8],"worn":{"weapon":weapon},"haste":0.0,"ward":0,"stash":[],"pages":0,"trade":0,
		"rank":[0,0,0,0,0,0,0,0,0,0,0,0],"use":[0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.],
		"wpn":w,"gear":[0,0,0,0,0,0],"armor":int(job==0),"gold":12,"bag":[3,2,2,0],
		"spell":4 if job==4 else 0,"spell_l":-1,"spells":[0,4],"kills":0,"notes":[],"opened":0,
		"hp":1.0,"mp":1.0,"st":1.0,"stealth":0.0,"rest":0.0,"guard":false,"sneak":false,
		"pos":Vector3.ZERO,"yaw":0.0,"attack":0.0,"cast":0.0,"hurt":0.0,"cd":0.0,"quest":0,"mapped":false
	}
	h.gear[w]=1
	if job==2:
		h.gear[5]=1
		h.items.append(15)
	if job==3: h.spells.append_array([1,2])
	if job==7: h.spells.append_array([5,6]); h.spell=5
	if job==9: h.spells.append_array([1,2]); h.spell=1; h.bag[1]+=2
	if job in [3,7,9]:
		h.spells.append(7)
		h.spell_l=7
	if job in [0,4,6,8]:
		var shield=26 if job in [0,8] else 27
		h.items.append(shield)
		h.worn.shield=shield
		var data=Catalog.item(shield)
		h.ward=data.power
		h.stats[Catalog.TRAITS.find(data.effect)]+=data.tier
	h.rank[SCHOOLS[w]]=2
	h.face=cfg.get("face",0)
	h.palette=cfg.get("palette",0)
	upgrade(h)
	fill(h)
	return h

static func upgrade(a):
	var before_dual=not a.has("spell_l")
	var defaults={"quick":[-1,-1,-1,-1,-1,-1],"cells":[],"swimming":false,"draw":0.0,"breath":18.0,"mana_wait":0.0,"memories":[],"face":0,"palette":0,"light":true,"parry":0.0,"riposte":0.0,"stagger":0.0,"brace":false,"shop":-1,"noise":0.0,"wet":false,"chest":-1,"pitch":0.0,"sprint":false,"coat":"","coat_n":0,"coat_t":0.0,"spell_l":-1}
	a.merge(defaults)
	a.merge({"dodge":0.0,"dodge_cd":0.0,"cd_l":0.0,"last_hand":"","hose_t":0.0,"slip_t":0.0,"slick":false})
	if before_dual and a.job in [3,7,9]:
		if 7 not in a.spells: a.spells.append(7)
		a.spell_l=7
	if not a.has("rites"):
		var signature=Book.SIGNATURE[a.job]
		if signature not in a.spells: a.spells.append(signature)
		a.rites=1
	a.merge({"glass":0,"glass_time":0.0,"wind":0.0,"sight":0.0})
	if a.spell_l not in a.spells: a.spell_l=-1
	if a.spell not in a.spells: a.spell=a.spells[0]
	if a.coat not in ["fire","venom","frost"] or a.coat_n<=0 or a.coat_t<=0:
		clear_coat(a)
	a.erase("other_spell")
	if "weapon" not in a.worn: a.wpn=0
	else:
		a.wpn=WEAPONS.find(Catalog.item(a.worn.weapon).base)
		a.quick[a.wpn]=a.worn.weapon
	if two_handed(a):
		if a.wpn!=5: a.worn.erase("light")
		if "shield" in a.worn:
			var shield=Catalog.item(a.worn.shield)
			a.ward-=shield.power
			a.stats[Catalog.TRAITS.find(shield.effect)]-=shield.tier
			a.worn.erase("shield")
			a.hp=minf(a.hp,hp(a))
			a.mp=minf(a.mp,mp(a))
			a.st=minf(a.st,stamina(a))
	if a.worn.has("relic"):
		var key=a.worn.relic
		var slot=slot_for(Catalog.item(key))
		if slot!="relic":
			a.worn.erase("relic")
			a.worn[slot]=key

static func slot_for(item):
	if item.kind=="weapon": return "weapon"
	if item.kind=="armor":
		return {"helmet":"head","crown":"head","hood":"head","cuirass":"body","vest":"body","robe":"body","buckler":"shield"}.get(item.shape,item.shape)
	if item.kind=="relic": return item.shape if item.shape in ["amulet","ring"] else "relic"
	if item.shape in ["torch","lantern"]: return "light"
	return ""

# The compact pack remains compatible with early saves. Empty squares are
# encoded separately so moving something to slot 24 cannot create fake loot.
static func grid(a):
	var slots=[]
	slots.resize(24)
	slots.fill(-1)
	var cells=a.get("cells",[])
	for i in mini(a.items.size(),24):
		var dest=cells[i] if i<cells.size() else -1
		if dest<0 or dest>23 or slots[dest]!=-1: dest=slots.find(-1)
		slots[dest]=i
	return slots

static func sync_cells(a):
	var slots=grid(a)
	a.cells=[]
	for i in a.items.size(): a.cells.append(slots.find(i))
	return slots

static func remove_item(a,i):
	if a.get("cells",[]).size()>i: a.cells.remove_at(i)
	return a.items.pop_at(i)

static func hands_needed(item):
	return 2 if item.kind=="weapon" and (item.base=="bow" or item.shape in ["greatsword","greataxe"]) else 1

static func two_handed(a):
	return Catalog.weapon_shape(a.worn.get("weapon",-1)) in ["greatsword","greataxe","bow","longbow","crossbow"]

static func weapon_in_pack(a,family):
	var saved=a.quick[family] if "quick" in a else -1
	if saved>=0 and Catalog.weapon_group(saved)==family and saved in a.items: return saved
	var best=-1
	for key in a.items:
		if Catalog.weapon_group(key)==family and family<6:
			if best<0 or Catalog.item(key).power>Catalog.item(best).power: best=key
	return best

static func burning(a):
	return a.light and (a.wpn==5 or not two_handed(a)) and not a.swimming

static func clear_coat(a):
	a.coat=""
	a.coat_n=0
	a.coat_t=0.0

static func shielding(a):
	return "shield" in a.worn and not two_handed(a) and a.wpn!=5

static func appearance(a):
	var offhand="torch"
	if a.worn.has("light"): offhand=Catalog.item(a.worn.light).shape
	if not burning(a):
		offhand=Catalog.item(a.worn.shield).shape if "shield" in a.worn else "none"
	var outfit=a.worn.duplicate()
	if two_handed(a) or a.wpn==5:
		outfit.erase("shield")
		outfit.erase("light")
		offhand="none"
	return {"palette":a.palette,"face":a.face,"worn":outfit,"guard":shielding(a),"two_handed":two_handed(a),"unarmed":"weapon" not in a.worn,
		"offhand":offhand,"spell":shape(a.spell),"race":RACES[a.race]}

static func perk(h,key): return Catalog.Treasures.has(h,key)
static func evade_cost(h): return (17 if h.rank[6]>=5 else 22)-(6 if perk(h,"sand") else 0)
static func jump_cost(h): return 0 if perk(h,"flight") else 5
static func evade_wait(h): return (1.05-minf(.22,h.stats[1]*.012))*(.56 if h.get("wind",0)>0 else 1.0)*(.8 if perk(h,"reset") else 1.0)
static func hp(h): return 48 + 6*h.stats[2] + 5*(h.level-1) + h.rank[5]*2 + mini(h.loop,5)*4 + (12 if h.rank[5]>=5 else 0) + (18 if perk(h,"heart") else 0)
static func mp(h): return 16 + h.stats[3]*5 + h.level*2 + (14 if perk(h,"reserve") else 0)
static func stamina(h): return 60 + h.stats[2]*5 + h.level*2 + (16 if perk(h,"endure") else 0)
static func need(h): return 36 + h.level*14
static func skill_need(h,i): return (5+h.rank[i]*2)*[1,1,1,1,.8,2.5,3,1,.7,.5,.4,.45][i]
static func twin(h,s=-1):
	var k=h.spell if s<0 else s
	return k not in Book.SUPPORT and k==h.spell and k==h.get("spell_l",-1)

static func cast_gap(h,s=-1):
	var k=h.spell if s<0 else s
	if k in [9,11,15,16,17,18,20,23]: return .74 if twin(h,k) else 1.12
	return .22 if k==7 else (.3 if twin(h,k) else .65)

static func cost(h,s=-1):
	var k=h.spell if s<0 else s
	if k==20: return 0
	var base=maxi(2,(COST[k] - (2 if h.job==3 else 0)) / (2 if h.job==4 and k==4 else 1))
	if perk(h,"discount"): base=maxi(1,base-1)
	return ceili(base*1.5) if twin(h,k) else base

static func cast_error(h,s,visible):
	if s in Book.TARGETED and not visible: return "Aim at a living foe"
	if s==20:
		if h.hp<=18: return "Blood tithe requires more than 18 health"
		if h.mp>=mp(h): return "Mana already full"
	return ""

static func shape(i): return SPELLS[i]

static func sound(i): return "splash" if SPELLS[i]=="water" else SPELLS[i]
static func crit(h): return mini(55,5+2*h.stats[4])
static func atk(h):
	var w = h.wpn
	var base = POWER[w] + (h.stats[3] if w==3 else (h.stats[4] if w==5 else h.stats[0]))*.9 + (h.gear[w]-1)*2
	if "weapon" in h.worn: base+=Catalog.item(h.worn.weapon).power
	if h.wpn!=5 and two_handed(h): base*=1.6
	if not h.worn.has("weapon"): return maxi(2,2+h.stats[0]/2)
	return roundi((base + h.level*.8) * (1+.045*h.rank[SCHOOLS[w]]) * (1.35 if h.job==1 and h.hp<hp(h)*.5 else 1.0))
static func speed(h):
	var weight=1.39 if h.wpn!=5 and two_handed(h) else (.91 if Catalog.weapon_shape(h.worn.get("weapon",-1))=="sword" else 1.0)
	return SPEED[h.wpn]*weight*(.91 if perk(h,"fast") else 1.0)/(1+minf(.68,.028*h.stats[1])+(.22 if h.job==3 and h.wpn==3 else 0.0))
static func fill(h):
	h.hp = float(hp(h))
	h.mp = float(mp(h))
	h.st = float(stamina(h))
static func learn(h,i,n):
	if h.rank[i]>=20: return false
	h.use[i] += n
	if h.use[i] < skill_need(h,i): return false
	h.use[i] -= skill_need(h,i)
	h.rank[i] += 1
	return true

static func award(h,n):
	var old = h.level
	h.xp += roundi(n*(1.1 if h.race==0 else 1.0)*(1.1 if perk(h,"study") else 1.0))
	while h.xp >= need(h):
		h.xp -= need(h)
		h.level += 1
		h.points += 2
		h.talents += 1
		h.stats[[0,0,1,3,3,4,1,3,2,3][h.job]] += 1
		h.hp = minf(hp(h),h.hp+18)
		h.mp = minf(mp(h),h.mp+10)
	return old!=h.level
const MEMORY_TITLES=["The first knot","Mud on the windowsill","The missing hour","A garden of stones","A name inside the bell"]
const MEMORIES=[
	"Corvane ties a knot in the rope. A girl too small to reach the bell climbs up and laughs. He has to put a hand over the clapper so she won’t wake her father. On his gauntlet, someone has painted a little white sun.",
	"A woman in a wet apron puts a seed in your palm. ‘It won’t grow under glass,’ she says. You press it into a crack in the windowsill. When she turns away, there is already a leaf.",
	"Muldrak carries a broken gear into the nursery. The child rolls it down the hall and it comes back to her. ‘Again!’ she cries. For a moment the old miner is proud of what he made.",
	"The beast lowers his horns. A small hand moves two pebbles closer together. ‘There,’ she tells him. ‘That’s the North Star. Now you can always find your way to my window.’",
	"You are inside the bell. Someone is scratching letters into the bronze with a silver pin. You feel the last stroke in your teeth. A voice above you says, ‘If he forgets my name, tell him it was Linn.’"
]
const MEMORY_END="You call her Linn. The bell cracks along the letters she carved inside it. For a breath, the king knows his daughter. The clock strikes an hour no one has ever heard.\n\nOutside, an apple tree is shedding its flowers into the snow. This time you take the long way home."
