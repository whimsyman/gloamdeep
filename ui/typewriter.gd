extends "res://ui/panel.gd"
## Modal gamepad keyboard. Only Done publishes the draft. Room keys use the
## relay alphabet, so it's impossible to confuse an O with a zero.

signal finished(commit, value)
const ALPHABET=preload("res://net/room.gd").ALPHABET
const LETTERS="1234567890QWERTYUIOPASDFGHJKL-ZXCVBNM.,'"
const GUIDE=preload("res://ui/pad_guide.gd")
var source
var draft=""
var caret=0
var replace=false
var upper=true
var is_code=false
var max_length=16
var cols=10
var cells=[]
var row=1
var column=0
var guide=GUIDE.new()
var caption
var counter
var done
var marker

func _draw():
	draw_rect(Rect2(-global_position,get_viewport_rect().size),Color("060403d9"))

func open(target):
	source=target
	var key=target.get_meta("pad_id")
	is_code=key=="code"
	cols=8 if is_code else 10
	max_length=12 if is_code else target.max_length
	draft=target.text
	if is_code:
		draft=""
		for c in target.text.to_upper():
			if ALPHABET.contains(c) and draft.length()<12: draft+=c
		row=0
	elif key=="seed": row=0
	caret=draft.length()
	replace=caret>0
	set_process(false)
	get_viewport().size_changed.connect(queue_redraw)
	mouse_filter=MOUSE_FILTER_STOP
	frame(202,69,876,572)
	text({"name":"Adventurer’s name","code":"Join with a code","seed":"World seed"}[key],247,91,586,57,42,IVORY,HEAD)
	counter=text("",835,103,191,42,19,GOLD,SERIF,2)
	box(251,163,778,61,INK,BRASS,1)
	caption=text("",272,163,728,61,32,IVORY)
	marker=box(272,178,2,31,GOLD)
	text("Use the twelve characters on the host’s screen." if is_code else "Use the shoulder buttons to move the cursor.",253,226,768,38,19,PALE)
	var step=780/cols
	for y in 4:
		var keys=[]
		for x in cols:
			var n=y*cols+x
			var button=btn((ALPHABET if is_code else LETTERS)[n],251+x*step,274+55*y,step-6,48,type_key.bind(n),false,26)
			keys.append(button)
		cells.append(keys)
	var bottom_row=[]
	for i in 4:
		var key_name=(["Clear","Erase","Cancel","Done"] if is_code else ["Case","Space","Cancel","Done"])[i]
		var button=btn(key_name,251+195*i,508,189,50,special.bind(key_name),key_name=="Done",22)
		bottom_row.append(button)
	cells.append(bottom_row)
	done=bottom_row[3]
	text("Codes omit I, O, 1 and 0. Dashes are added automatically." if is_code else "Start typing to replace the selection. Erase removes one character.",250,566,780,46,20,TEAL,BODY,1)
	guide.pad=p.pad
	add_child(guide)
	refresh_draft()
	sync()

func sync():
	guide.visible=pad_on()
	if not pad_on(): return
	var hints=[["A","Select"],["X","Erase"],["LT","Clear"]]
	if not is_code: hints.append_array([["Y","Space"],["RT","Case"]])
	hints.append_array([["LB / RB","Cursor"],["START","Done"],["B","Cancel"]])
	var target=cells[row][column]
	target.grab_focus()
	guide.update(target,hints)

func formatted(value):
	if not is_code or value.length()<=4: return value
	return value.left(4)+"-"+value.substr(4,4)+("-"+value.substr(8) if value.length()>8 else "")

func refresh_draft():
	caption.text=formatted(draft)
	caption.add_theme_color_override("font_color",GOLD if replace else IVORY)
	marker.position.x=273+BODY.get_string_size(formatted(draft.left(caret)),0,-1,32).x
	marker.visible=not replace
	counter.text="%02d / %02d"%[draft.length(),max_length]
	done.disabled=is_code and draft.length()!=12

func set_case(caps):
	if upper==caps or is_code: return
	upper=caps
	for i in LETTERS.length():
		cells[i/cols][i%cols].text=LETTERS[i] if caps else LETTERS[i].to_lower()

func type_key(n):
	insert(cells[n/cols][n%cols].text)

func insert(value):
	if is_code:
		value=value.to_upper()
		if not ALPHABET.contains(value): return
	if replace: special("Clear")
	if draft.length()>=max_length: return
	draft=draft.insert(caret,value)
	caret+=1
	if caret==1: set_case(false)
	refresh_draft()

func special(action):
	match action:
		"Done":
			if not done.disabled: finished.emit(true,formatted(draft))
			return
		"Cancel":
			finished.emit(false,source.text)
			return
		"Case": set_case(not upper)
		"Space":
			if not is_code: insert(" ")
		"Clear":
			draft=""
			caret=0
			replace=false
			set_case(true)
		"Erase":
			if caret>0:
				draft=draft.erase(caret-1,1)
				caret-=1
			replace=false
		"prev","next":
			caret=clampi(caret+(-1 if action=="prev" else 1),0,draft.length())
			replace=false
	refresh_draft()

func pad_action(action):
	match action:
		"left","right": column=posmod(column+(-1 if action=="left" else 1),cells[row].size())
		"up","down":
			var anchor=(column+.5)/cells[row].size()
			row=posmod(row+(-1 if action=="up" else 1),cells.size())
			column=floori(cells[row].size()*anchor)
		"accept":
			var target=cells[row][column]
			if not target.disabled: target.pressed.emit()
			return
		"back","start","prev","next","lt","rt","x","y":
			special({"back":"Cancel","start":"Done","prev":"prev","next":"next","lt":"Clear","rt":"Case","x":"Erase","y":"Space"}[action])
			return
		_: return
	if cells[row][column].disabled: column=0 if action=="right" else 2
	sync()

func _input(e):
	if e is InputEventKey and e.pressed:
		get_viewport().set_input_as_handled()
		match e.keycode:
			KEY_ESCAPE: special("Cancel")
			KEY_ENTER,KEY_KP_ENTER: special("Done")
			KEY_BACKSPACE: special("Erase")
			KEY_LEFT: special("prev")
			KEY_RIGHT: special("next")
			_:
				if e.unicode>=32: insert(String.chr(e.unicode))
