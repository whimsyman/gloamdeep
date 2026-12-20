extends Control
## One overlay keeps the outline clear of thumbnails, labels and slider tracks.
## It lives in menu-local coordinates, including on taller handheld screens.

const BODY=preload("res://assets/alegreyasans.ttf")
const GOLD=Color("f0c783")
const WHITE=Color("fff0cc")
const INK=Color("120e0a")
const BUTTONS={"A":"a9cf9b","B":"ee9074","X":"8cbfe3","Y":"f5d276"}
var pad
var area=Rect2()
var legend=[]
var carried
var title=false
var alert=false

func _init():
	mouse_filter=MOUSE_FILTER_IGNORE
	z_index=14
	size=Vector2(1280,720)

func update(target,hints,carrying=null,danger=false):
	area=target.get_rect() if target else Rect2()
	title=target!=null and target.get_meta("pad_role","")=="title"
	legend=hints
	carried=carrying
	alert=danger
	queue_redraw()

func _draw():
	if area.has_area() and not title:
		var frame=area.grow(1)
		var color=Color("fb9271") if alert else GOLD
		draw_rect(frame.grow(1),INK,false,3)
		draw_rect(frame,Color(color,.072))
		draw_rect(frame,color,false,2)
		for s in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			var point=frame.get_center()+s*frame.size*.5
			draw_line(point,point-Vector2(s.x*9,0),WHITE,3)
			draw_line(point,point-Vector2(0,s.y*8),WHITE,3)
		if carried:
			draw_rect(area,Color("1a140ec4"))
			draw_texture_rect(carried,Rect2(area.get_center()-Vector2(30,30),Vector2(60,60)),false)
	if legend.is_empty(): return
	var shown=pad.Family.legend(pad,legend) if pad else legend
	var widths=[]
	var span=0.0
	for pair in shown:
		var key=pair[0]
		var cap=24.0 if key in BUTTONS or key in ["Cross","Circle","Triangle","Square"] else maxf(32,BODY.get_string_size(key,0,-1,17).x+14)
		var row=cap+8+BODY.get_string_size(pair[1],0,-1,20).x
		widths.append(Vector2(cap,row))
		span+=row
	var gap=clampf((1230-span)/maxi(1,legend.size()-1),8,26)
	span+=(legend.size()-1)*gap
	var x=roundf((1280-span)*.5)
	draw_rect(Rect2(x-23,685,span+46,35),Color("100d09"))
	draw_line(Vector2(x-23,685),Vector2(1303-x,685),Color("8f6945"))
	for i in legend.size():
		var key=shown[i][0]
		var cap=widths[i].x
		if pad and pad.Family.draw_mark(self,Vector2(x+12,703),key,8.0,true):
			pass
		elif key in BUTTONS:
			draw_circle(Vector2(x+12,703),11,Color(BUTTONS[key]),true,-1,true)
		else:
			draw_rect(Rect2(x,693,cap,20),Color("d5bd9c"))
		if key not in ["Cross","Circle","Triangle","Square"]:
			draw_string(BODY,Vector2(x,709),key,HORIZONTAL_ALIGNMENT_CENTER,cap,17,INK)
		draw_string(BODY,Vector2(x+cap+8,709),legend[i][1],HORIZONTAL_ALIGNMENT_LEFT,-1,20,WHITE)
		x+=widths[i].y+gap
