extends RefCounted
## Spell indices are part of the save and wire formats. Append, never reorder.
const KEYS=["bolt","fire","frost","thunder","heal","drain","shadow","water",
	"briar","peal","moths","glass","lance","hook","gale","well",
	"watch","starfall","clock","blight","tithe","brand","thread","eclipse"]
const NAMES=["Force bolt","Cinder burst","Frost shard","Chain lightning","Healing light","Life drain","Shadow veil","Tidal hose",
	"Briar snare","Last peal","Lantern moths","Glass aegis","Grave lance","Ferryman’s hook","Tailwind","Mercy spring",
	"Watchfire","Falling star","Borrowed hour","Bitter bloom","Blood tithe","Kinbrand","Gold thread","Hollow sun"]
const COST=[6,12,9,15,12,10,14,2, 9,10,12,12,11,8,9,17, 16,17,16,11,0,12,7,19]
const INFO=[
	"Strike at once. Staggers small foes at close range.",
	"Scorch the ground. Wet targets erupt in scalding steam.",
	"Make a slick patch. Freeze wet foes or raise a wall on fresh water.",
	"Arc to two more foes. Wet targets conduct farther.",
	"Restore health. Clerics also heal nearby allies.",
	"Steal vitality from a living target. Occultists siphon double.",
	"Hide until you attack. Lower your torch to slip away unseen.",
	"Hold to soak foes or put out fires. Follow with frost or lightning.",
	"Plant thorns for 12s. The first foe to enter snares the whole group.",
	"Repel nearby foes, interrupt attacks and break spike plates.",
	"Three moths hunt visible foes. They swarm a lone target.",
	"Catch incoming damage for 12s. Breaking the shield sends out shards.",
	"Skewer every foe in a narrow line. Stops at solid cover.",
	"Drag one foe toward you and interrupt its attack. Bosses resist the pull.",
	"Sprint for 9s without tiring. Your next dodge recovers faster.",
	"Raise a spring for 8s. Heal nearby allies and put out flames.",
	"Summon a watchful flame for 9s. It fires at the nearest visible foe.",
	"Mark the floor. A meteor strikes after one second and splashes outward.",
	"Slow foes and their attacks in a ring for 7s. Bosses resist time magic.",
	"Grow a poison pod. Approaching foes trigger a spreading cloud.",
	"Trade 18 HP for 16 MP. Requires more than 18 health and missing mana.",
	"Brand a foe for 8s. Its next wound echoes into nearby enemies.",
	"Reveal nearby treasure, traps and secret mechanisms for 18s.",
	"Drag foes together for 3s, then crush them in a single implosion."
]
const COLORS={"bolt":"699fff","fire":"ff6121","frost":"52f4ff","thunder":"c1a2ff","heal":"ffe06e","drain":"ff2951","shadow":"a854fa","water":"19e6b6",
	"briar":"8fca62","peal":"f6b675","moths":"fff59c","glass":"92caff","lance":"d7e2eb","hook":"56c3bb","gale":"84fcd6","well":"96e4fa",
	"watch":"fa9135","starfall":"ff6545","clock":"e7c28d","blight":"bed447","tithe":"dc344f","brand":"ff907e","thread":"fbd04d","eclipse":"b488ef"}
const TARGETED=[5,13,21]
const SUPPORT=[4,6,11,14,15,18,20,22]
const PERSIST=["briar","well","watch","starfall","clock","blight","eclipse"]
const SIGNATURE=[9,12,14,10,15,8,11,21,13,19]
# Shared stroke patterns are read by the carved tome covers, cast meshes and
# HUD. Coordinates run from 0 to 14 in the same order as the page artwork.
const STROKES={
	"bolt":[[1,0,5,3,7,1,8,5,13,7,9,8,7,13,5,9,0,7,4,6,1,0],[5,5,9,9],[10,1,13,4],[1,10,4,13]],
	"fire":[[8,0,9,5,12,4,12,10,10,13,5,14,2,11,1,6,4,8,4,5,8,0],[5,13,6,10,8,8,10,12]],
	"frost":[[7,0,7,14],[1,3,13,11],[1,11,13,3],[4,1,7,4,10,1],[4,13,7,10,10,13],[0,6,4,5,3,2],[11,2,10,5,14,6],[0,8,4,9,3,12],[11,12,10,9,14,8]],
	"thunder":[[8,0,13,0,8,6,12,6,2,14,5,8,1,8,8,0],[2,1,0,4],[14,9,10,13]],
	"heal":[[5,1,9,1,9,5,13,5,13,9,9,9,9,13,5,13,5,9,1,9,1,5,5,5,5,1],[7,4,7,10],[4,7,10,7]],
	"drain":[[0,1,2,7,3,11,5,14,5,6,3,3,0,1],[14,1,12,7,11,11,9,14,9,6,11,3,14,1],[7,0,7,5],[6,7,7,10,8,7]],
	"shadow":[[0,7,4,3,10,3,14,7,10,11,4,11,0,7],[7,3,5,7,7,11,9,7,7,3],[0,0,14,14]],
	"water":[[0,6,2,3,6,3,8,5,7,7,5,6],[0,10,4,8,8,10,12,8,14,5],[0,13,4,11,9,13,14,11],[8,1,11,3,11,5]],

	"briar":[[7,14,7,9,6,6,7,0],[7,11,2,10,0,7,4,7,7,11],[6,7,10,3,14,2,12,6,6,7],[6,5,2,3,2,0,6,5],[7,13,11,10]],
	"peal":[[2,10,4,8,4,4,7,2,10,4,10,8,12,10,2,10],[6,11,7,13,8,11],[0,3,1,7],[14,3,13,7],[7,2,7,0]],
	"moths":[[7,7,2,2,0,3,1,8,5,8,7,7,9,8,13,8,14,3,12,2,7,7],[5,8,2,11,4,14,7,9,10,14,12,11,9,8],[4,0,7,4,10,0],[7,4,7,12]],
	"glass":[[1,2,7,0,13,2,12,9,7,14,2,9,1,2],[7,0,7,14],[1,2,7,6,13,2],[2,9,7,6,12,9]],
	"lance":[[7,0,10,6,7,9,4,6,7,0],[7,3,7,14],[2,5,2,8,5,11],[12,5,12,8,9,11]],
	"hook":[[2,2,4,0,6,2,4,4,2,2],[4,4,4,10,6,13,10,13,13,10,13,5,9,9],[1,6,7,6]],
	"gale":[[0,5,9,5,11,3,10,1,8,1,7,2],[2,8,12,8,14,6],[0,11,8,11,9,13,7,14,6,13],[1,2,4,2]],
	"well":[[7,9,7,1,5,4],[7,1,9,4],[7,9,2,6,0,8],[7,9,12,6,14,8],[0,10,4,13,10,13,14,10,0,10],[5,14,9,14]],
	"watch":[[7,0,6,4,3,3,2,7,7,11,12,7,11,4,10,6,7,0],[4,7,7,5,10,7,7,9,4,7],[2,12,12,12],[5,14,9,14]],
	"starfall":[[5,6,6,9,10,10,6,11,5,14,4,11,0,10,4,9,5,6],[1,7,7,1],[7,7,14,0],[10,7,14,3]],
	"clock":[[2,0,12,0],[3,1,4,5,10,9,11,13,3,13,4,9,10,5,11,1],[2,14,12,14],[5,3,9,3],[5,11,7,10,9,11],[0,6,0,8],[14,6,14,8]],
	"blight":[[2,8,1,6,3,3,7,1,11,3,13,6,12,8,2,8],[5,8,4,12,7,14,10,12,9,8],[6,4,5,5],[9,5,10,6],[0,10,0,11],[14,9,14,10]],
	"tithe":[[7,0,3,8,3,11,5,13,9,13,11,11,11,8,7,0],[7,6,7,14],[0,4,3,5,1,7],[14,4,11,5,13,7]],
	"brand":[[1,0,6,4,8,10,13,14],[13,0,8,4,6,10,1,14],[0,7,4,3,10,3,14,7,10,11,4,11,0,7],[2,7,12,7]],
	"thread":[[5,11,11,0,8,8,2,13,5,11],[3,8,2,6,4,4,6,6,3,8,1,11,3,14,10,12,14,9,13,6]],
	"eclipse":[[7,0,10,2,12,5,12,9,9,12,5,12,2,9,2,5,5,2,7,0],[8,3,5,5,5,8,8,10,10,8,9,6],[0,1,2,3],[14,1,12,3],[4,12,2,14],[10,12,12,14]]
}

static func learned_order(a):
	var list=[]
	for k in KEYS.size():
		if k not in a.spells: list.append(k)
	return list

static func colors(key):
	return Color(COLORS.get(key,"e4c48d"))
