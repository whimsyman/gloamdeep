extends "res://ui/journal.gd"
## The choice between opening and replacing a slot is made before character
## creation. Returning from the creator never writes to the selected file.

func save_slots():
	var hosted=app.mode=="host"
	var loading=app.loading_slot
	if app.screen=="replace_slot":
		var record=app.slot_info(app.slot)
		frame(290,117,700,486)
		text("HOSTED PARTY" if hosted else "SOLO EXPEDITION",319,153,642,33,18,GOLD,SERIF,1)
		text("Replace slot %02d?"%app.slot,321,195,638,68,52,IVORY,HEAD,1)
		line(370,278,540)
		var formerly="%s    /    %s    /    Level %d"%[record.name,record.where,record.level] if record.ok else "Unreadable checkpoint"
		text(formerly,313,295,654,48,26,GOLD,BODY,1)
		var warning="Starting the expedition will replace this party’s progress for everyone." if hosted else "Beginning this descent will replace the saved expedition in this slot."
		text(warning,377,352,526,98,24,PALE,BODY,1,true)
		btn("Go back",356,483,262,55,app.back,true,20,"",SERIF)
		btn("Replace save",640,483,285,55,app.commit_hero,false,20,"",SERIF)
		return
	frame(135,36,1010,648)
	var title="Resume a party" if hosted else "Load an expedition"
	if not loading: title="Choose a save slot"
	text(title,191,64,650,63,47,IVORY,HEAD)
	text("HOSTED PARTIES" if hosted else "SOLO EXPEDITIONS",771,81,320,35,18,GOLD,SERIF,2)
	line(188,143,904)
	var selected=0
	var latest=0.0
	var rows=[]
	for n in range(1,6):
		var row=app.slot_info(n)
		rows.append(row)
		if loading and row.ok and row.time>latest:
			latest=row.time
			selected=n
		if not loading and not selected and not row.exists: selected=n
	for n in range(1,6):
		var row=rows[n-1]
		var button=btn("",186,162+(n-1)*82,908,74,app.choose_slot.bind(n),n==selected)
		tag(button,"slot:%d"%n,"slot",n,n==selected)
		button.disabled=loading and not row.ok
		text("%02d"%n,9,6,63,60,25,GOLD,SERIF,1,false,button)
		box(77,15,1,43,BRASS,Color.TRANSPARENT,0,button)
		if row.ok:
			icon(row.icon,101,15,44,button)
			text(row.name,164,4,310,39,29,IVORY,HEAD,0,false,button)
			text("%s    •    Level %d"%[row.role,row.level],165,40,323,27,19,PALE,BODY,0,false,button)
			text(row.where,495,8,203,30,22,GOLD,BODY,0,false,button)
			text("Backup available" if row.recovered else row.stamp,495,38,221,26,18,TEAL if row.recovered else PALE,BODY,0,false,button)
			button.tooltip_text="World seed   %s"%str(row.seed)
		else:
			icon("door" if row.exists else "star",105,19,36,button).modulate=Color("a58a65")
			var label="Unreadable save" if row.exists else "Empty slot"
			text(label,164,8,500,56,25,RED if row.exists else PALE,BODY,0,false,button)
		if not button.disabled:
			var action="Resume" if loading else ("Replace" if row.exists else "New")
			text(action+"   ›",695,13,182,49,19,RED if row.exists and not loading else GOLD,SERIF,2,false,button)
	line(188,581,904)
	btn("Back",187,605,175,47,app.back,false,20,"",SERIF)
	var hint="Progress is saved automatically in the chosen slot."
	if loading: hint="Choose a save to continue where you left off."
	if hosted and loading: hint="Start a new room and share its code with returning players."
	text(hint,388,606,702,45,20,PALE,BODY,2)
