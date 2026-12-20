extends RefCounted
## Physical positions are the stable layer. Changing the labels never changes a
## saved binding. Steam Input can present a virtual Xbox pad, so allow override.
enum Kind { AUTO, XBOX, SONY, NINTENDO, DECK, HANDHELD }
const NAMES=["Auto","Xbox","PlayStation","Nintendo","Steam Deck","Handheld"]
const ICONS={"A":"accept","B":"back","X":"x","Y":"y","LB":"prev","RB":"next","LT":"lt","RT":"rt","START":"start","VIEW":"select"}
const BASE={"accept":"A","back":"B","x":"X","y":"Y","select":"View","start":"Menu",
	"ls":"L3","rs":"R3","prev":"LB","next":"RB","lt":"LT","rt":"RT",
	"up":"↑","down":"↓","left":"←","right":"→"}
const SPEC={
	Kind.SONY:{"accept":"Cross","back":"Circle","x":"Square","y":"Triangle","select":"Create","start":"Options","prev":"L1","next":"R1","lt":"L2","rt":"R2"},
	Kind.NINTENDO:{"accept":"B","back":"A","x":"Y","y":"X","select":"−","start":"+","prev":"L","next":"R","lt":"ZL","rt":"ZR"},
	Kind.DECK:{"prev":"L1","next":"R1","lt":"L2","rt":"R2"},
	Kind.HANDHELD:{"select":"Select","start":"Start"}
}
const PS=["Cross","Circle","Square","Triangle"]

static func identify(model:String,info:Dictionary,deck:bool=false)->int:
	var name=(model+" "+str(info.get("raw_name",""))).to_lower()
	var vendor=info.get("vendor_id",0)
	if vendor==0x054c or has_part(name,["dualsense","dualshock","dual shock","playstation","ps4 controller","ps5 controller","ps3 controller"]): return Kind.SONY
	if vendor==0x057e or has_part(name,["nintendo","joy-con","switch pro","switch 2 pro"]): return Kind.NINTENDO
	if has_part(name,["steam deck","steamdeck"]) or deck: return Kind.DECK
	if has_part(name,["legion go","rog ally","ayaneo","aya neo","gpd win","msi claw","onexplayer","win max"]): return Kind.HANDHELD
	return Kind.XBOX

static func has_part(name,keys):
	for key in keys:
		if key in name: return true
	return false

static func read(id):
	var connected=id in Input.get_connected_joypads()
	var info=Input.get_joy_info(id) if connected else {}
	var model=Input.get_joy_name(id) if connected else ""
	var deck=OS.get_environment("SteamDeck").to_lower() in ["1","true"]
	var family=identify(model,info,deck)
	if "dualshock" in model.to_lower() or "ps4" in model.to_lower() or info.get("product_id",0) in [0x05c4,0x09cc]:
		info["share"]=true
	return {"name":model,"kind":family,"share":info.get("share",false)}

static func cap(kind,button,share=false):
	if kind==Kind.SONY and button=="select" and share: return "Share"
	return SPEC.get(kind,{}).get(button,BASE.get(button,button))

static func legend(pad,labels):
	var result=[]
	for entry in labels:
		var pieces=entry[0].split(" / ")
		for k in pieces.size():
			var btn=ICONS.get(pieces[k],"")
			if btn!="": pieces[k]=pad.cap(pad.menu_key(btn))
		result.append([" / ".join(pieces),entry[1]])
	return result

static func draw_mark(canvas,center,key,size,fill=false):
	if key not in PS: return false
	var c=Color(["94c5ff","ff9b87","f3a6cc","7de0cd"][PS.find(key)])
	var d=Vector2.ONE*size
	var w=maxf(1.6,size*.26)
	if fill:
		canvas.draw_circle(center,size*1.48,Color("322923"),true,-1,true)
		canvas.draw_arc(center,size*1.41,0,TAU,24,Color("94806e"),1,true)
	match key:
		"Cross":
			d*=.83
			canvas.draw_line(center-d,center+d,c,w,true)
			d.x*=-1
			canvas.draw_line(center-d,center+d,c,w,true)
		"Triangle":
			var tip=center-Vector2(0,size)
			canvas.draw_polyline(PackedVector2Array([tip,center+Vector2(size,size*.75),center+Vector2(-size,size*.75),tip]),c,w,true)
		"Circle": canvas.draw_arc(center,size*.91,0,TAU,28,c,w,true)
		"Square": canvas.draw_rect(Rect2(center-d*.77,d*1.54),c,false,w,true)
	return true
