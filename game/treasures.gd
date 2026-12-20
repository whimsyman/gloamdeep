extends RefCounted
## The vault stock follows the original 300 save IDs. Four weapons, four
## pieces of armour and four keepsakes per chapter. Never sort these rows.
const Book=preload("res://game/grimoire.gd")
const START=300
const COUNT=100
const TOME=360
const SUPPLY=376
const ARMS=[
	["Pilgrim’s Nail","sword","sword","bad5ce",3,"opening","+35% to unwounded foes"],
	["Vigil Knell","mace","mace","c78d51",4,"interrupt","Interrupts attacks in progress"],
	["Jackdaw","bow","bow","bec7dc",3,"ricochet","Bounce to a second foe for 40%"],
	["Choir Reed","staff","staff","e2b079",2,"renew","Recover 4 MP below half mana"],
	["Dredger’s Hook","axe","axe","64afa9",5,"dredge","Reel in small foes"],
	["Lamprey","kukri","dagger","ae5359",4,"leech","Steal 5 health from wet foes"],
	["Rain Singer","wand","staff","60bdd0",5,"soak","Soak foes for 6 seconds"],
	["Skatebone","longbow","bow","9cdae4",5,"skate","Lay ice beneath the target"],
	["Blue Fault","greatsword","sword","76b0d9",8,"fault","+60% damage to slowed foes"],
	["Mason’s Refrain","hammer","mace","dd9262",7,"tremor","Stagger nearby foes for 0.4s"],
	["Throughstone","crossbow","bow","e0d798",8,"bore","Pierce a second foe for 70%"],
	["Shard of Noon","scepter","staff","aaa2ee",6,"shell","Gain 3 glass per hit up to 18"],
	["Duel at Sundown","saber","sword","ebab64",10,"sidestep","+50% during dodge recovery"],
	["Ember Censer","flail","mace","eb7041",10,"embers","Scorch the ground on impact"],
	["Widow’s Needle","dagger","dagger","c66c95",8,"whisper","Ambushes restore 15 health"],
	["Two-headed God","greataxe","axe","9bb09a",11,"crowd","Gain 6 mana in a crowd"],
	["Names of the Dead","sword","sword","e39282",13,"carve","Brand every third strike"],
	["Orphan Star","wand","staff","d2a1e6",12,"orbit","Spend 3 MP to pull foes together"],
	["End of Kings","longbow","bow","dab381",13,"regicide","+40% to wardens and elites"],
	["The Red Door","hatchet","axe","d34941",12,"last","+70% below 30% health"]
]
# name, shape, trait, pigment, magnitude, ability, field guide text
const GEAR=[
	["Winter Watch","vest","con","887b6d",3,"rest","+4 stamina recovery"],
	["Gleaner’s Mitts","gloves","per","b59a60",1,"gilt","+2 gold on kills"],
	["Lamplighter’s Sallet","helmet","per","dbc392",2,"lamp","Chest loot reveals secrets"],
	["St Brann’s Board","shield","str","9c4944",3,"answer","Parries restore 4 mana"],
	["Ferry Nails","boots","dex","5a9285",3,"grip","No slipping on ice or water"],
	["Eel Skin","vest","dex","60888f",4,"swim","Swim 45% faster"],
	["Bell Diver’s Cowl","hood","con","89acab",3,"gills","Double breath underwater"],
	["River Mirror","buckler","int","84c6be",4,"reflect","Parry shocks nearby foes"],
	["Old Iron Heart","cuirass","con","a17c61",7,"heart","+18 maximum health"],
	["Flint Fingers","gloves","dex","a78573",4,"fast","Attack 9% faster"],
	["Halo of Salt","crown","int","c9dbed",4,"reserve","+14 maximum mana"],
	["Switchback Spurs","boots","dex","8199ae",4,"reset","Dodge recovers 20% sooner"],
	["Astronomer’s Coat","robe","int","9b83ad",6,"clarity","+1.2 mana recovery"],
	["The Old Mosaic","shield","con","578e91",7,"mirror","Glass aegis holds +16 damage"],
	["Dune Skippers","boots","dex","bf824d",5,"sand","Dodging costs 6 less stamina"],
	["Sandveil","hood","per","bd9b7c",5,"silent","Sneak 30% faster"],
	["Kilnkeeper’s Skin","cuirass","str","763e3c",9,"lava","Halve lava damage"],
	["Iron Vow","gloves","str","b79970",7,"guard","Guard spends half stamina"],
	["Saint of Seconds","helmet","per","b7a985",7,"parry","Parry window lasts +0.1s"],
	["Lock of the Crypt","buckler","con","a5583f",8,"counter","Parries restore 14 stamina"],
	["Apple Blossom","amulet","con","b99276",1,"bloom","Rest heals twice as fast"],
	["Apprentice Knot","ring","int","9b9fc7",1,"study","+10% experience"],
	["Bell without a Tongue","bell","str","d3ac62",1,"endure","+16 maximum stamina"],
	["Feather of the Gate","feather","dex","a8b2af",1,"runner","Sprint costs 25% less"],
	["Ferryman’s Fare","skull","con","95b498",2,"mend","Kills restore 2 health"],
	["A Tear for Edda","crystal","int","a7dde2",2,"waterfall","Mercy spring heals +2 per pulse"],
	["Reedwalker’s Pearl","orb","dex","70c6bc",2,"wade","Ignore shallow water slowdown"],
	["Moth Face","mask","per","a99dab",2,"veil","Shadow veil lasts +5s"],
	["Thaw in a Bottle","hourglass","int","c9c1bd",3,"winter","Borrowed hour lasts +3s"],
	["Snowbound Loop","ring","dex","bee3ef",3,"chill","Frost hits deal 30% more"],
	["Cave Choir","bell","str","ac8e7e",3,"chord","Last peal reaches 2m farther"],
	["Forked Lode","crystal","int","bbb2dc",3,"storm","Lightning deals 25% more"],
	["White Kite","feather","dex","efe9dd",4,"flight","Jump without tiring"],
	["Sun in a Well","amulet","int","d9b379",4,"grace","Healing light restores +14"],
	["Thief of Faces","mask","per","b97a65",4,"ambush","Ambushes deal 25% more"],
	["The All-seeing Eye","orb","int","e6a05e",4,"beacon","Watchfire lasts +4s"],
	["Twin’s Keepsake","skull","per","ca9476",5,"bond","Kinbrand echoes +30% damage"],
	["Iron Thorn","amulet","con","bf4c50",5,"toll","Blood tithe yields +8 mana"],
	["Vesper’s Wake","bell","str","c0a28d",5,"pyre","Double star impact radius"],
	["An Empty Circle","ring","int","ad80c8",5,"discount","Spells cost 1 less mana"]
]
const TOMES=["A Hedge in Winter","The Sexton’s Due","Powdered Wings","The Mirror Rite",
	"Burial Practice","The Far Bank","A Bird Unbound","Mercy for the Lost",
	"An Unblinking Flame","The Sky Falls","Minutes on Loan","Sickness in Spring",
	"Red Accounting","Of Kith and Kin","A Seamstress’s Eye","An Unlit Heaven"]
const PROVISIONS=[
	["Gravedigger’s Pie","food","pie","c59758","Restore 14 health and 22 stamina"],
	["Honeyed Pear","food","pear","d6b743","Restore 12 health and 10 mana"],
	["Small Hour Balm","potion","vial","c0cf9c","Gain 22 glass for 12s"],
	["Crooked Dowsing Rod","tool","key","cab66a","Reveal hidden objects for 25s"],
	["Votive Chalk","tool","scroll","f2dbc5","Plant a briar trap at your feet"],
	["Minted Trout","food","fish","92bbad","Restore 30 health and catch your breath"],
	["Widow Cap","food","mushroom","b581ae","Hide for 9s and gain 16 mana"],
	["Rain in Glass","potion","bottle","5fb7ed","Douse flames and soak nearby foes"],
	["Moorland Cordial","potion","flask","77ba83","Free sprint for 18s and full stamina"],
	["Sunken Locket","tool","whetstone","7fafa5","Plant a healing spring"],
	["Charcoal Loaf","food","bread","83614f","Gain 28 glass and 15 health"],
	["Miner’s Supper","food","stew","c9893c","Recover 38 health and full stamina"],
	["Bellows Oil","potion","potion","e6ab6d","Move faster for 18s and refill mana"],
	["Saltpetre Bomb","tool","flask","c69587","Interrupt nearby foes and break plates"],
	["Pocket Watchtower","tool","key","9e81c2","Plant a watchfire at your feet"],
	["Date and Fig Tart","food","pie","b87c53","Recover 24 health and 27 mana"],
	["Pickled Sun","food","apple","db9b3d","Gain sight for 20s and full mana"],
	["Eastern Mirage","potion","elixir","bd84df","Hide and sprint freely for 13s"],
	["Ivory Timepiece","tool","hourglass","d9b883","Slow nearby foes for 7s"],
	["Wrath of Summer","tool","scroll","ed793f","Call down a star on your position"],
	["Cinder Ribs","food","meat","b2523b","Restore 50 health and gain haste for 10s"],
	["Blood Orange Wine","potion","bottle","b93852","Restore 44 health and 44 mana"],
	["The Alchemist’s Debt","potion","elixir","9ca8d7","Fully restore every living ally"],
	["Black Wake","tool","skull","aa69af","Plant a hollow sun at your feet"]
]

static func has(a,tag):
	for k in a.worn.values():
		if k>=320 and k<TOME and GEAR[k-320][5]==tag: return true
	return false

static func stock(tier,index):
	var chapter=clampi(tier,1,5)-1
	if index<12:
		return START+(index/4)*20+chapter*4+(index%4)
	var low=ceili(chapter*16.0/5)
	var high=ceili((chapter+1)*16.0/5)
	if index<16: return TOME+low+posmod(index-12,high-low)
	return SUPPLY+chapter*5+posmod(index-16,4 if chapter==4 else 5)

static func item(id):
	var tier=1
	var kind="weapon"
	var perk=""
	var row=[]
	var power=1
	var trait_key=""
	var name=""
	var shape=""
	var tint=""
	var info=""
	var base=""
	if id<320:
		row=ARMS[id-START]
		name=row[0]
		shape=row[1]
		base=row[2]
		tint=row[3]
		power=row[4]
		perk=row[5]
		trait_key=perk
		info="+%d damage  •  %s"%[power,row[6]]
		tier=1+(id-START)/4
	elif id<TOME:
		kind="armor" if id<340 else "relic"
		row=GEAR[id-320]
		name=row[0]
		shape=row[1]
		base=shape
		trait_key=row[2]
		tint=row[3]
		power=row[4]
		perk=row[5]
		tier=1+((id-320)%20)/4
		var stat=trait_key.to_upper()
		info=("+%d armor  +%d %s"%[power,tier,stat] if id<340 else "+%d %s"%[power,stat])+"  •  "+row[6]
	elif id<SUPPLY:
		kind="tool"
		var spell=id-TOME+8
		name=TOMES[id-TOME]
		shape="tome"
		base="book"
		perk=Book.KEYS[spell]
		trait_key="teach"
		tint=Book.COLORS[perk]
		tier=1+((id-TOME)*5)/16
		power=spell
		info="Learn %s  •  Known spells grant +1 skill point"%Book.NAMES[spell]
	else:
		row=PROVISIONS[id-SUPPLY]
		name=row[0]
		kind=row[1]
		shape=row[2]
		base=shape
		tint=row[3]
		trait_key="provision"
		perk=str(id)
		tier=1+(id-SUPPLY)/5
		info=row[4]
	var price=tier*10+{"weapon":22,"armor":19,"relic":24,"food":3,"potion":9,"tool":13}[kind]
	if trait_key=="teach": price+=18
	return {"id":id,"name":name,"kind":kind,"shape":shape,"base":base,"tier":tier,
		"power":power,"effect":trait_key,"price":price,"color":tint,"info":info,"perk":perk}
