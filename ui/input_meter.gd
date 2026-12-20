extends Control
## The tester consumes controller events in Pad.feed before menu actions.
const BODY=preload("res://assets/alegreyasans.ttf")
const GOLD=Color("e8bd79")
const MINT=Color("8fdbc7")
const INK=Color("110f0c")
var pad

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE

func _process(_dt):
	if pad.measuring: queue_redraw()

func caption(value,x,y,w,color=GOLD):
	draw_string(BODY,Vector2(x,y),str(value),HORIZONTAL_ALIGNMENT_CENTER,w,18,color)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("1c1814"))
	draw_rect(Rect2(Vector2.ZERO,size),Color("634728"),false,1)
	for i in 2:
		var x=117+i*240
		var c=Vector2(x,92)
		var raw=pad.raw(i).limit_length(1.0) if pad.measuring else Vector2.ZERO
		var delta=pad.radial(raw,pad.dead(i))
		var rim=MINT if delta.length()>.01 else GOLD
		draw_circle(c,61,INK,true,-1,true)
		draw_arc(c,61,0,TAU,56,rim,1.4,true)
		draw_arc(c,61*pad.dead(i),0,TAU,32,Color("ae8363"),1.4,true)
		for dir in [Vector2.UP,Vector2.RIGHT]:
			draw_line(c-dir*60,c+dir*60,Color("544635"))
		draw_circle(c+raw*60,5,rim,true,-1,true)
		caption(("LS" if i==0 else "RS")+"    %d%%"%roundi(delta.length()*100),x-94,24,188)
		var z=pad.trigger_values[i] if pad.measuring else 0.0
		var axis=Rect2(x-78,165,156,11)
		var btn="lt" if i==0 else "rt"
		draw_rect(axis,INK)
		draw_rect(Rect2(axis.position,Vector2(z*156,11)),MINT if pad.pressed.has(btn) else Color("8f7046"))
		draw_rect(Rect2(x-78+pad.p.o.trigger*1.56,162,2,17),GOLD)
		caption(pad.cap(btn)+"    %d%%"%roundi(z*100),x-95,199,190)
	for i in 4:
		var btn=["accept","back","x","y"][i]
		var x=61+116*i
		var down=pad.measuring and pad.pressed.has(btn)
		var point=Vector2(x,228)
		draw_circle(point,16,MINT if down else Color("3b3022"),true,-1,true)
		var name=pad.cap(btn)
		if not pad.Family.draw_mark(self,point,name,10.1,false): caption(name,x-25,234,50,INK if down else GOLD)
		caption(["South","East","West","North"][i],x-56,265,112,Color("d3bf9f"))
