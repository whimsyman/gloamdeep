extends "res://ui/saves.gd"
## Controller input has one owner. No simulated keyboard or mouse events:
## shortcuts use the exact same buttons and simulation actions as the pointer.

const GUIDE=preload("res://ui/pad_guide.gd")
const KEYBOARD=preload("res://ui/typewriter.gd")
const DIRECTIONS={"up":Vector2.UP,"down":Vector2.DOWN,"left":Vector2.LEFT,"right":Vector2.RIGHT}
var keyboard
var guide
var pad_focus
var moving=-1
var moving_id=-1
var _memory={}
var _page=""
var _context=""
var _targets=[]
var _showing=false
var _destination=-1

func before_render():
	if moving>=0 and _valid(pad_focus): _destination=_index(pad_focus)
	_showing=false
	pad_focus=null
	guide=null
	keyboard=null
	_targets.clear()
	if app.screen!="pack" or (moving>=0 and (moving>=app.run.h.items.size() or app.run.h.items[moving]!=moving_id)):
		moving=-1
	if app.screen=="title" and _page!="title":
		for screen in PAGES+["pause","vault","chest"]: _memory.erase(screen)
		selection=0
		book_page=0
	if app.screen=="chest" and _page!="chest": _memory.erase("chest")
	_page=app.screen
	_context=_page
	match _page:
		"settings": _context+=str(tab)
		"slots","create": _context+=app.mode+str(app.loading_slot)
		"replace_slot","abandon","overwrite": _memory.erase(_context)

func after_render():
	for v in get_children():
		if not (v is Button or v is LineEdit or v is HSlider or v.has_meta("pad_id")): continue
		if _page=="settings" and v is Button and v.text in TABS:
			tag(v,v.text,"tab",TABS.find(v.text))
		if not v.has_meta("pad_id"): v.set_meta("pad_id",str(v.position))
		_targets.append(v)
	if _page=="pack" and pack_preselect:
		_memory.erase("pack")
		pack_preselect=false
	pad_sync()

func _role(v):
	return v.get_meta("pad_role","") if is_instance_valid(v) else ""

func _index(v):
	return v.get_meta("pad_index",-1)

func _valid(v):
	if not is_instance_valid(v) or not v.visible: return false
	if v is Button and v.disabled: return false
	if moving>=0: return _role(v) in ["item","empty"]
	return _role(v)!="empty"

func _find(id):
	for v in _targets:
		if v.get_meta("pad_id")==id and _valid(v): return v
	return null

func _restore():
	if moving>=0 and _destination>=0:
		for v in _targets:
			if _index(v)==_destination and _valid(v): return v
	var old=_memory.get(_context,{})
	if not old.is_empty():
		var saved=_find(old.id)
		if saved: return saved
		# Lost the final item in a stack, or spent the last skill point.
		# Prefer another valid entry in this section, never a stale button.
		var closest=null
		var best=INF
		for v in _targets:
			if not _valid(v) or _role(v)!=old.role: continue
			var distance=old.center.distance_squared_to(v.get_rect().get_center())
			if distance<best:
				closest=v
				best=distance
		if closest: return closest
	var first=null
	var content=null
	var current_tab=null
	for v in _targets:
		if not _valid(v): continue
		if v.get_meta("pad_default",false): return v
		if not first: first=v
		if _role(v)=="tab":
			if _index(v)==(tab if _page=="settings" else PAGES.find(_page)): current_tab=v
		elif not content and _role(v) not in ["resume","packed"] and (_page!="settings" or v.position.y>177): content=v
	return content if content else (current_tab if current_tab else first)

func _switch_device(enabled):
	_showing=enabled
	if enabled:
		cancel_grab()
		if not guide:
			guide=GUIDE.new()
			guide.pad=p.pad
			add_child(guide)
	else:
		if pad_focus and pad_focus.has_focus(): pad_focus.release_focus()
		pad_focus=null
		moving=-1
	if guide: guide.visible=enabled and not keyboard
	for v in get_children():
		if v.has_meta("pad_text"): v.text=v.get_meta("pad_text" if enabled else "mouse_text")
		if v.has_meta("hint_keys"): refresh_hint(v)
	for v in _targets:
		if v is Button:
			if not v.has_meta("normal_hover"): v.set_meta("normal_hover",v.get_theme_stylebox("hover"))
			v.add_theme_stylebox_override("hover",v.get_theme_stylebox("normal") if enabled else v.get_meta("normal_hover"))
		elif v is Panel:
			v.focus_mode=FOCUS_ALL if enabled and (_role(v)=="packed" or moving>=0) else FOCUS_NONE
		elif v is LineEdit:
			v.virtual_keyboard_enabled=not enabled

func pad_sync():
	if not visible or _page=="play" or not is_inside_tree(): return
	var enabled=pad_on()
	if _showing!=enabled: _switch_device(enabled)
	if keyboard:
		keyboard.sync()
		return
	if not enabled: return
	if _valid(pad_focus) and pad_focus.has_focus(): return
	_focus(_restore())

func _focus(v,sound=false):
	if not _valid(v): return
	if sound and v!=pad_focus and Time.get_ticks_msec()-last_hover>=70:
		last_hover=Time.get_ticks_msec()
		app.audio.play("hover",.26)
	pad_focus=v
	if moving<0:
		_memory[_context]={"id":v.get_meta("pad_id"),"center":v.get_rect().get_center(),"role":_role(v)}
	v.grab_focus()
	if moving>=0: select_item(moving)
	guide.update(v,_legend(v),pop_item.texture if moving>=0 else null,v==drop_button)

# Skip holes in a sparse pack, vault, or chest in reading order. This gives
# every item a neighbour even when a distant slot is alone on its row.
func _grid_step(from,dx):
	var group=["item"] if _page=="pack" else (["vault"] if _page=="vault" else ["loot","packed"])
	if moving>=0 or _role(from) not in group: return null
	var next=null
	var best=INF
	for v in _targets:
		if _role(v) not in group or not _valid(v): continue
		var delta=v.position-from.position
		var score=(delta.y*1280+delta.x)*dx
		if score>0 and score<best:
			best=score
			next=v
	return next

# Compare edges rather than just centres. A wide field and five short
# buttons under it should navigate like two rows, even near their ends.
func _neighbor(from,dir):
	var area=from.get_rect()
	var lateral=dir.orthogonal()
	var winner=null
	var best=INF
	for v in _targets:
		if v==from or not _valid(v): continue
		if dir.x!=0 and (_role(v)=="tab")!=(_role(from)=="tab"): continue
		var rect=v.get_rect()
		var delta=rect.get_center()-area.get_center()
		var half=(rect.size+area.size)*.5
		var along=delta.dot(dir)
		var ahead=along-absf(half.dot(dir))
		if along<=0 or ahead< -3: continue
		var across=absf(delta.dot(lateral))
		var gap=maxf(0,across-absf(half.dot(lateral)))
		var score=ahead+gap*(5.0 if dir.x!=0 else 2.2)+across*.17
		if _page=="settings" and dir.y!=0 and _role(v)!="tab" and _role(from)!="tab":
			score=ahead+across*.07 if tab!=4 else score
		if score<best:
			best=score
			winner=v
	if not winner and _page=="title" and dir.y!=0:
		return _targets[0] if dir.y>0 else _targets[-1]
	return winner

func _step(action):
	var v=pad_focus
	var dir=DIRECTIONS[action]
	if _page=="create" and v.get_meta("pad_id")=="name" and action=="down":
		_focus(_find("race:%d"%p.o.race),true)
		return
	if dir.x!=0 and _page in ["pack","vault","chest"]:
		var cell=_grid_step(v,dir.x)
		if cell:
			_focus(cell,true)
			return
	if v is HSlider and dir.x!=0:
		_slide(v,dir.x)
		return
	if _page=="settings" and v is Button and v.text in ["‹","›"] and dir.x!=0:
		for option in _targets:
			if option is Button and option.position.y==v.position.y and option.text==("‹" if dir.x<0 else "›"):
				_focus(option)
				_press(option)
				return
	if _role(v)=="tab" and dir.y>0:
		for target in _targets:
			if _valid(target) and _role(target)!="tab" and target.position.y>v.position.y:
				_focus(target,true)
				return
	_focus(_neighbor(v,dir),true)

func _slide(slider,amount):
	slider.value+=amount*maxf(slider.step,1)
	p.save()

func _press(v):
	if not _valid(v): return
	if v is LineEdit:
		keyboard=KEYBOARD.new()
		keyboard.app=app
		keyboard.p=p
		place(keyboard,0,0,1280,720)
		keyboard.finished.connect(_typed)
		guide.hide()
		keyboard.open(v)
	elif v is Button:
		v.pressed.emit()

func _typed(commit,value):
	var field_node=keyboard.source
	if commit:
		field_node.text=value
		field_node.caret_column=value.length()
		field_node.text_changed.emit(value)
	remove_child(keyboard)
	keyboard.queue_free()
	keyboard=null
	if guide: guide.visible=pad_on()
	pad_sync()

func _turn(direction):
	if _page in PAGES:
		var dest=PAGES.find(_page)
		for i in PAGES.size():
			dest=posmod(dest+direction,PAGES.size())
			var button=_find(PAGES[dest])
			if button:
				_press(button)
				break
	elif _page=="settings":
		var tabs=_targets.filter(func(v): return _role(v)=="tab")
		var active=tabs.find(_find(TABS[tab]))
		_press(tabs[posmod(active+direction,tabs.size())])
	elif _page=="codex": app.menu.story_change(direction)

func _move_item(place_here):
	if moving<0:
		moving=selection
		moving_id=app.run.h.items[moving]
		_destination=_index(pad_focus)
		for v in _targets:
			if _role(v)=="empty": v.focus_mode=FOCUS_ALL
		_focus(pad_focus)
		return
	var slot=_index(pad_focus)
	var source=moving
	moving=-1
	for v in _targets:
		if _role(v)=="empty": v.focus_mode=FOCUS_NONE
	_focus(_find("item:%d"%source))
	var a=app.run.h
	if place_here and source<a.items.size() and a.items[source]==moving_id and R.grid(a)[slot]!=source:
		app.run.action("move_item",source*100+slot)

func pad_action(action:String)->bool:
	if not visible or not pad_on() or _page=="play": return false
	pad_sync()
	if keyboard:
		keyboard.pad_action(action)
		return true
	if wait_key!="":
		if action in ["back","start"]:
			wait_key=""
			refresh_later()
		return true
	if moving>=0:
		if action in DIRECTIONS: _step(action)
		elif action in ["accept","x","back","start"]: _move_item(action in ["accept","x"])
		return true
	if action=="back":
		if _page=="recall": app.show_page("journal")
		else: app.back()
		return true
	if action in ["prev","next"]:
		_turn(-1 if action=="prev" else 1)
		return true
	var v=pad_focus
	if not _valid(v): return true
	if action in DIRECTIONS: _step(action)
	elif action=="accept": _press(v)
	elif action=="start":
		match _page:
			"create": _press(_find("begin"))
			"lobby": _press(_find("launch"))
			"title","online","slots": _press(v)
			_: app.back()
	elif action=="select" and _page in PAGES: app.show_page("play")
	elif v is HSlider and action in ["lt","rt"]: _slide(v,-5 if action=="lt" else 5)
	elif _page=="create":
		if action=="x": app.menu.roll_name()
		elif action=="y": change("face",(p.o.face+1)%5)
	elif _page=="chest" and action=="x": _press(_find("take_all"))
	elif _page=="pack" and _role(v) in ["item","pack_action"]:
		match action:
			"x":
				_focus(_find("item:%d"%selection))
				_move_item(false)
			"y": _press(drop_button)
			"rt": _press(sell_button)
			"lt": _press(spend_button)
	elif _page=="relics":
		if action=="y": turn_book(1)
		elif action=="x" and app.run.h.spell_l>=0: app.run.action("spell_l",R.SPELLS.size())
		elif _role(v)=="spell" and action in ["lt","rt"]: app.run.action("spell_l" if action=="lt" else "spell",_index(v))
	elif _page=="outfit" and action=="y" and not R.two_handed(app.run.h): app.run.action("Offhand")
	elif _page=="journal" and action in ["lt","rt"] and not app.run.h.notes.is_empty():
		turn_note(-1 if action=="lt" else 1)
	return true

func _legend(v):
	var role=_role(v)
	if _page=="handheld" and p.pad.measuring: return [["START","End test"]]
	if _page=="pad_bindings" and p.pad.learning!="": return [["START","Cancel assignment"]]
	if wait_key!="": return [["B","Cancel key binding"]]
	if moving>=0: return [["A","Place or swap"],["X","Place"],["B","Cancel move"]]
	var hints=[]
	if _page=="title": hints.append(["D-PAD","Navigate"])
	if role=="item" or role=="pack_action":
		hints.append_array([["A",use_button.text if role=="item" else "Select"],["X","Move"],["Y","Drop"]])
		if not sell_button.disabled: hints.append(["RT",sell_button.text])
		if spend_button.visible: hints.append(["LT","Spend light"])
	elif role=="spell": hints.append_array([["A","Select"],["LT","Left hand"],["RT","Right hand"]])
	elif role=="vault": hints.append(["A","Store" if _index(v)==0 else "Take"])
	elif v is HSlider: hints.append_array([["D-PAD","Adjust"],["LT / RT","Step by 5"]])
	elif role!="packed": hints.append(["A","Edit" if v is LineEdit else ("Take" if role=="loot" else "Select")])
	match _page:
		"settings": hints.append(["LB / RB","Category"])
		"create": hints.append_array([["X","Roll name"],["Y","Visage"],["START","Continue"]])
		"chest": hints.append(["X","Take all"])
		"outfit":
			if not R.two_handed(app.run.h): hints.append(["Y","Toggle light"])
		"relics":
			if app.run.h.spells.size()>LEAF: hints.append(["Y","Page"])
			if app.run.h.spell_l>=0: hints.append(["X","Clear left"])
		"codex": hints.append(["LB / RB","Page"])
		"lobby":
			if _find("launch"): hints.append(["START","Begin"])
		"journal":
			if not app.run.h.notes.is_empty(): hints.append(["LT / RT","Field notes"])
	if _page in PAGES: hints.append(["LB / RB","Tabs"])
	if _page!="title": hints.append(["B","Resume" if _page in PAGES or _page=="pause" else "Back"])
	return hints
