extends SceneTree
## Run with the editor executable after importing assets:
## godot --headless --audio-driver Dummy --path . --script res://tests/co_op.gd -- --verify
## Two isolated 3D worlds, independent saves, and an offline test broker.
## Only the broker is substituted. The actual authenticated room protocol runs.

const Game = preload("res://main.tscn")
const Checkpoint = preload("res://net/checkpoint.gd")
const Rules = preload("res://game/rules.gd")
var leader
var friend
var deadline := 0
var complete := false
var stage := "boot"
var profile_root := "res://.godot/co_op_qa_" + Crypto.new().generate_random_bytes(8).hex_encode() + "/"
var live := "--live-relay" in OS.get_cmdline_user_args()

class Broker extends "res://net/mqtt.gd":
	static var links := []
	var incoming: String
	var outgoing: String
	var buffered: Array[PackedByteArray] = []
	var discard_next := false

	func start(_url:String, _client:String, sub:String, pub:String, _will:PackedByteArray, _private:bool) -> void:
		incoming = sub
		outgoing = pub
		links.append(self)
		ready = true

	func poll() -> void:
		inbox = buffered
		buffered = []

	func publish(bytes:PackedByteArray) -> void:
		if discard_next:
			discard_next = false
			return
		for other in links:
			if other.incoming == outgoing:
				other.buffered.append(bytes)

	func close() -> void:
		ready = false
		links.erase(self)


func _initialize() -> void:
	if not OS.has_feature("editor") or "--verify" not in OS.get_cmdline_user_args() or DisplayServer.get_name() != "headless" or AudioServer.get_driver_name() != "Dummy":
		print("Use the editor with --headless --audio-driver Dummy --script res://tests/co_op.gd -- --verify")
		quit(2)
		return
	deadline = Time.get_ticks_msec() + 90000
	_test.call_deferred()


func _process(_delta: float) -> bool:
	if not complete and Time.get_ticks_msec() > deadline:
		_fail("Test timed out during " + stage)
	return false


func _instance(slot):
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.size = Vector2i(1280, 720)
	root.add_child(viewport)
	var game = Game.instantiate()
	game.pref.folder = profile_root + slot + "/"
	if not live: game.room.test_relay = func(): return Broker.new()
	viewport.add_child(game)
	return game


func _finalize() -> void:
	for slot in ["host","guest"]:
		var path := ProjectSettings.globalize_path(profile_root + slot + "/")
		for n in range(1,Checkpoint.COUNT+1):
			for kind in ["party_host","party_guest"]: Checkpoint.clear(Checkpoint.path(path,kind,n))
		for file in ["traveller.key"]:
			if FileAccess.file_exists(path + file):
				DirAccess.remove_absolute(path + file)
		DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_root))


func _fail(reason: String) -> void:
	complete = true
	print("CO-OP FAIL  ", reason)
	quit(1)


func _until(label: String, condition: Callable, ms := 6500) -> bool:
	stage = label
	var limit := Time.get_ticks_msec() + ms
	while not condition.call():
		for game in [leader, friend]:
			if game.screen == "error":
				_fail(label + "  " + game.error_message)
				return false
		if Time.get_ticks_msec() > limit:
			_fail(label + " timed out on " + leader.screen + " / " + friend.screen)
			return false
		await process_frame
	print("PASS  ", label)
	return true


func _forward(pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func _mouse(button:int,pressed:bool):
	var event=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _pack_click(pos:Vector2,pressed:bool):
	var event=InputEventMouseButton.new()
	event.position=pos
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=pressed
	friend.get_viewport().push_input(event,true)


func _test() -> void:
	leader = _instance("host")
	friend = _instance("guest")
	if not leader.pref.testing or not friend.pref.testing:
		_fail("Profile isolation unavailable")
		return
	leader.pref.o.name = "TestHost"
	friend.pref.o.name = "TestGuest"
	leader.pref.o.job = 1
	leader.pref.o.friendly = true
	friend.pref.o.job = 0
	friend.pref.o.race = 2
	# Godot's Input singleton is shared by both worlds in this process.
	leader.pref.keys.Forward = KEY_P
	leader.show_page("online")
	leader.new_game(true)
	if leader.screen!="slots":
		_fail("No co-op slot chooser")
		return
	leader.choose_slot(3)
	leader.seed_text = "740152"
	leader.confirm_hero()
	if not await _until("room opened", func(): return leader.screen == "lobby", 22000):
		return
	friend.show_page("online")
	friend.menu.code = leader.room.code.to_lower()
	friend.join_game()
	friend.confirm_hero()
	if not await _until("guest joined and roster synchronized", func():
		return leader.party.size() == 2 and friend.party == leader.party and friend.screen == "lobby"
	, 23000):
		return
	var id: String = friend.room.my_id
	var owner: String = leader.room.my_id
	leader.launch()
	if not await _until("both games started", func():
		return friend.screen == "play" and leader.screen == "play" and id in leader.run.view_players and owner in friend.run.view_players
	, 15000):
		return
	var host = leader.run
	var guest = friend.run
	if not await _until("profiles, seed and layout", func():
		return host.actors[id].tag == "TestGuest" and guest.actors[owner].tag == "TestHost" and guest.run_seed == 740152 and guest.world.cells == host.world.cells and guest.friendly
	):
		return
	var old_invite = friend._hello.duplicate(true)
	var old_code = leader.room.code
	leader.show_page("pause")
	leader.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if not await _until("unfocused host preserves network update rate",func(): return leader.background_online and Engine.max_fps==60): return
	var start: Vector3 = guest.body.position
	_forward(true)
	var moved := await _until("guest movement", func(): return guest.body.position.distance_to(start) > 1.35)
	_forward(false)
	if not moved:
		return
	if not await _until("movement reached host", func():
		return host.actors[id].pos.distance_to(start) > 1.3 and host.actors[id].pos.distance_to(guest.body.position) < 0.15
	):
		return
	var count: int = guest.h.items.size()
	if not live: leader.room._relay.discard_next=true
	guest.press("Use")
	if not await _until("chest opened remotely",func():return friend.screen == "chest" and guest.objects[0].get("contents",[]).size()==3): return
	await process_frame
	var chest_button=friend.menu.get_child(-1)
	var ticks=guest.trap_clock
	var hp=guest.h.hp
	var plate=host.objects.size()
	host.prop("trap",host.actors[id].pos)
	host.add_prop(host.objects[plate])
	if not await _until("chest stays focused as a pressure plate injures the guest",func():
		return guest.trap_clock>ticks+.45 and guest.objects.size()>plate and guest.objects[plate].get("fired",false) and guest.h.hp<hp and is_instance_valid(chest_button) and chest_button==friend.menu.get_child(-1)
	): return
	host.objects[plate].used=true
	guest.action("take_slot",1)
	if not await _until("guest takes just one slot",func():return guest.objects[0].contents[1]==-1 and guest.h.items.size()==count+1 and friend.screen=="chest"): return
	guest.action("chest",9)
	if not await _until("guest opened chest, loot replicated", func():
		return guest.h.items.size() == count + 3 and guest.h.items == host.actors[id].items and guest.objects[0].used
	):
		return
	friend.show_page("play")
	friend.show_page("pack")
	await process_frame
	_pack_click(Vector2(247,246),true)
	if not await _until("pointer grabs a guest inventory item",func():return friend.menu.grab_index==1):return
	var grab_time=guest.trap_clock
	if not await _until("incoming snapshots preserve a held item",func():return guest.trap_clock>grab_time+.4 and friend.menu.grab_index==1):return
	_pack_click(Vector2(607,461),false)
	if not await _until("a guest can move an item to an empty grid cell",func():return guest.h.cells.size()>1 and guest.h.cells[1]==23 and host.actors[id].cells==guest.h.cells): return
	friend.back()
	if not live:
		leader.room._relay.discard_next=true
		host.event(id,"","",{"page":"skills"})
		if not await _until("guest receives a lost menu event on the next snapshot",func():return friend.screen=="skills" and not host._waiting_events.has(id)):return
		friend.back()
	_mouse(MOUSE_BUTTON_RIGHT,true)
	if not await _until("guard reaches unfocused host",func():return host.actors[id].guard):return
	_mouse(MOUSE_BUTTON_RIGHT,false)
	if not await _until("release guard reaches host",func():return not host.actors[id].guard):return
	leader.show_page("play")
	var flip := InputEventKey.new()
	flip.keycode=KEY_X
	flip.pressed=true
	friend._input(flip)
	if not await _until("guest toggled offhand using X", func():return not guest.h.light and not host.actors[id].light):return
	# Stage a stunned target within reach. The guest must perform the hit.
	var enemy: Dictionary = host.mobs[0]
	enemy.pos = host.actors[id].pos + Vector3.FORWARD * 1.6
	enemy.stun = 18.0
	enemy.hp = 180
	enemy.max = 180
	if not await _until("target placement replicated", func(): return guest.mobs[0].hp == 180):
		return
	guest.press("Attack")
	if not await _until("guest hit confirmed by host", func():
		return enemy.hp < 180 and enemy.hp == guest.mobs[0].hp
	):
		return
	if not await _until("ready to cast",func():return guest.next_shot<=guest.t and host.actors[id].cd<=.001): return
	var mana=guest.h.mp
	guest.press("Cast")
	if guest.h.mp>=mana:
		_fail("Guest cast did not immediately predict its mana cost")
		return
	if not await _until("mana prediction confirmed by host",func():return guest._outbox.is_empty() and guest.h.mp<mana and absf(host.actors[id].mp-guest.h.mp)<1):return
	host.actors[id].spells.append(7)
	if not await _until("learned water spell reaches the guest",func():return 7 in guest.h.spells):return
	guest.action("spell_l",7)
	if not await _until("left hand selects a learned spell",func():return guest.h.spell_l==7 and guest.h.spell==0):return
	mana=guest.h.mp
	if not live: friend.room._relay.discard_next=true
	guest.press("Cast left")
	guest.press("Cast left")
	if not is_equal_approx(mana-guest.h.mp,Rules.cost(guest.h,7)):
		_fail("Left cast must predict exactly one mana charge")
		return
	if not await _until("one water pulse, right spell unchanged, host and guest agree on mana",func():
		return guest._outbox.is_empty() and guest.h.last_hand=="L" and guest.h.spell==0 and host.actors[id].spell==0 and guest.h.mp<mana and absf(guest.h.mp-host.actors[id].mp)<1 and enemy.get("wet",0)>0
	):return
	host.earn(id, 65)
	if not await _until("level and talent point", func(): return guest.h.level == 2 and guest.h.talents == 1):
		return
	var rank: int = guest.h.rank[0]
	if not live: friend.room._relay.discard_next = true
	guest.action("skill", 0)
	if not await _until("guest allocated a skill point" + ("" if live else " after a dropped packet"), func():
		return guest.h.talents == 0 and guest.h.rank[0] == rank + 1 and host.actors[id].rank == guest.h.rank
	):
		return
	var carried=guest.h.items.duplicate()
	var supplies=guest.h.bag.duplicate()
	var coins=guest.h.gold
	host.hurt(id, 10000)
	if not await _until("guest fell", func(): return guest.h.hp <= 0 and host.actors[id].hp <= 0):
		return
	host.press("Use")
	if not await _until("host revived guest", func(): return guest.h.hp > 0 and host.actors[id].hp > 0):
		return
	var cache=guest.objects.size()-1
	if not await _until("guest death cache with items and supplies",func():return guest.h.items.is_empty() and guest.objects[cache].get("contents",[])==carried and guest.objects[cache].supplies==supplies):return
	guest.action("Use")
	if not await _until("guest opens own death cache",func():return friend.screen=="chest" and friend.menu.chest_idx==cache):return
	guest.action("chest",cache*10+9)
	if not await _until("guest recovers gear, coins and supplies once",func():return guest.h.items==carried and guest.h.bag==supplies and guest.h.gold==coins and guest.objects[cache].used and friend.screen=="play"):return
	# Stage an opening on the authoritative world and check both collision
	# systems on the guest, including the physical body behind the mesh.
	var door: int = host.world.features.find_custom(func(f):return f.kind == "door")
	if door < 0:
		_fail("Seed did not generate a test door")
		return
	var gate: Dictionary = guest.world.features[door]
	var a: Vector3 = guest.world.center(gate.block)
	var b: Vector3 = guest.world.center(gate.other)
	if guest.world.clear(a,b):
		_fail("Test door was already open")
		return
	if host.feature_states.is_empty():
		host.feature_states = host.world.features.map(func(f): return f.hp)
	host.feature_states[door] = 0
	host.world.update_features(host.feature_states, 0.0)
	if not await _until("opened door stops blocking guest traversal",func():
		return guest.world.clear(a,b) and guest.world._fittings._parts[door].body.collision_layer == 0
	):return
	leader.notification(MainLoop.NOTIFICATION_APPLICATION_FOCUS_IN)
	if not await _until("focus restores host display settings",func(): return not leader.background_online): return
	# Stand the host on the portal, then use the normal interaction path.
	host.body.position = host.world.exit
	host.h.pos = host.world.exit
	host.press("Use")
	await process_frame
	await process_frame
	if host.depth != 1 or host.transition:
		_fail("Solo portal bypass")
		return
	print("PASS  host cannot leave guest behind")
	host.actors[id].pos = host.world.exit + Vector3.RIGHT
	guest.body.position = host.actors[id].pos
	guest.h.pos = guest.body.position
	host.body.position = host.world.exit
	host.h.pos = host.world.exit
	for enemy_actor in host.mobs:
		enemy_actor.stun = 10
	if not leader.party_ready():
		print("Portal locations ", host.h.pos, " / ", host.actors[id].pos, " exit ", host.world.exit)
		_fail("Portal blocked despite proximity")
		return
	host.press("Use")
	if not await _until("floor transition and regenerated layout", func():
		return host.depth == 2 and guest.depth == 2 and guest.world.cells == host.world.cells and guest.h.rank[0] == rank + 1
	, 15000):
		return
	var bag = guest.h.items.duplicate()
	var level = guest.h.level
	var guest_profile = friend.progress.identity
	var original_campaign = leader.progress.campaign
	friend.show_page("pause")
	friend.exit_run()
	friend.really_leave()
	if not await _until("guest left, host still playing", func():
		return friend.screen == "title" and leader.screen == "play" and host.actors.size() == 1 and leader.party.size() == 1 and not id in host.view_players
	, 14000):
		return
	friend.show_page("online")
	friend.menu.code = leader.room.code
	friend.join_game()
	friend.confirm_hero()
	if not await _until("disconnected guest recovered their hero on the second floor", func():
		return friend.screen == "play" and friend.run.depth == 2 and friend.run.world.cells == host.world.cells and friend.room.my_id in host.actors and friend.room.my_id != id and friend.run.h.level == level and friend.run.h.items == bag and friend.run.h.rank[0] == rank + 1
	, 23000):
		return
	leader.show_page("pause")
	leader.exit_run()
	leader.really_leave()
	if not await _until("guest notified of host departure", func():
		return friend.screen == "error" and friend.error_message == "The host left the expedition."
	, 15000):
		return
	friend.back()
	await process_frame
	if leader.run != null or friend.run != null or leader.room.code or friend.room.code:
		_fail("Run or room still active")
		return
	leader.get_parent().queue_free()
	friend.get_parent().queue_free()
	await process_frame
	await process_frame
	leader = _instance("host")
	friend = _instance("guest")
	if not leader.can_host_save() or friend.guest_summary().is_empty():
		_fail("Host or guest checkpoint missing after restart")
		return
	leader.load_game(true)
	if not leader.slot_info(3).ok or leader.slot_info(1).exists:
		_fail("Hosted save went into the wrong slot")
		return
	leader.choose_slot(3)
	if not await _until("host resumed under a new room code",func():return leader.screen == "lobby" and leader.room.code != old_code): return
	friend.pref.o.name = "Renamed"
	friend.pref.o.job = 2
	friend.join_game()
	friend.menu.code = leader.room.code
	friend.confirm_hero()
	if not await _until("returning guest identified",func():return leader.party.size() == 2 and friend.party == leader.party):return
	if leader.progress.verify(old_invite,leader.room.my_id,friend.room.my_id) != "":
		_fail("A signature from the previous session was accepted")
		return
	leader.launch()
	if not await _until("saved campaign and hero restored independently of name",func():
		return friend.screen == "play" and friend.progress.identity == guest_profile and friend.run.depth == 2 and friend.run.h.tag == "Renamed" and friend.run.h.job == 0 and friend.run.h.items == bag and friend.run.h.rank[0] == rank + 1 and friend.progress.campaign == original_campaign
	):return
	if not await _late_test(): return
	friend.show_page("title")
	leader.show_page("title")
	# Let Godot's audio mixer retire both worlds' in-flight playback resources.
	leader.get_parent().queue_free()
	friend.get_parent().queue_free()
	await create_timer(0.35).timeout
	complete = true
	print("CO-OP PASS")
	quit(0)

func _late_test():
	var host=leader.run
	var guest=friend.run
	var id=friend.room.my_id
	leader.show_page("pause")
	for m in host.mobs: m.stun=30.0
	guest.action("equip",5)
	if not await _until("guest re-equips recovered bow",func():return guest.h.wpn==5 and host.actors[id].wpn==5):return false
	if not await _until("left hand survives save, reconnect and room change",func():return guest.h.spell_l==7 and host.actors[id].spell_l==7):return false
	if not guest.h.light: guest.action("Offhand")
	guest.action("Coat")
	if not await _until("torch lights guest arrows and keeps both hands on bow",func():
		return guest.h.coat=="fire" and guest.h.coat_n==3 and host.actors[id].coat_n==3 and Rules.appearance(guest.h).offhand=="none"
	):return false
	_mouse(MOUSE_BUTTON_LEFT,true)
	if not await _until("bow draw reaches host",func():return host.actors[id].draw>.6):return false
	_mouse(MOUSE_BUTTON_LEFT,false)
	if not await _until("bow releases once",func():return host.actors[id].attack>.0 and host.actors[id].draw==0):return false
	if not await _until("guest and host both consume one coated arrow",func():return guest.h.coat_n==2 and host.actors[id].coat_n==2):return false
	var merchant=host.objects[2]
	var old_position=merchant.pos
	host.impact(id,{"kind":"object","key":2,"point":merchant.pos},1,false)
	if not await _until("a hostile trader moves on both maps",func():
		return guest.objects[2].get("hostile",false) and guest.objects[2].pos.distance_to(old_position)>.18
	):return false
	merchant.used=true
	var victim=host.mobs.find_custom(func(m):return m.kind in ["flesh","goblin","husk","plague","ogre","troll"] and m.hp==m.max)
	if victim<0:
		_fail("No test monster on this floor")
		return false
	var monster=host.mobs[victim]
	host.hit(id,monster,ceili(monster.max*.2),false,"left_arm")
	if not await _until("guest receives limb and bleeding state",func():
		return "left_arm" in guest.mobs[victim].lost and guest.mobs[victim].get("bleed",0)>0
	):return false
	# A spell learned after rejoining must be usable and consume mana once,
	# even while the player is still holding a two-handed weapon.
	var hero=host.actors[id]
	if 11 not in hero.spells: hero.spells.append(11)
	hero.mp=float(Rules.mp(hero))
	if not await _until("guest learned Glass aegis",func():return 11 in guest.h.spells and guest.h.mp>=12 and hero.cd<=0 and guest.t>=guest.next_shot):return false
	guest.action("spell",11)
	if not await _until("guest selects the new rite",func():return guest.h.spell==11):return false
	var before=guest.h.mp
	guest.press("Cast")
	if not await _until("glass barrier and mana agree on both machines",func():
		return guest.h.glass>0 and hero.glass==guest.h.glass and guest.h.mp<before and absf(guest.h.mp-hero.mp)<1
	):return false
	var bells=preload("res://world/belfry.gd")
	var vault=host.world.belfry
	if vault.is_empty() or guest.world.belfry.order!=vault.order:
		_fail("Shared bell arrangement missing")
		return false
	var voices=host.objects.filter(func(o):return o.kind=="chime")
	for note in vault.order:
		host.loot(host.me,voices[note])
	if not await _until("shared vault melody unlocks the same three items",func():
		var chest=bells.chest(guest)
		return chest.get("contents",[]).size()==3 and chest.contents==bells.chest(host).contents and chest.score==vault.order.size()
	):return false
	var origin=guest.body.position
	guest.press("Dodge")
	if not await _until("dodge moves the guest and consumes stamina on the host",func():
		return guest.body.position.distance_to(origin)>.65 and hero.dodge_cd>0 and guest.h.dodge_cd>0 and guest._outbox.is_empty() and hero.st<Rules.stamina(hero)
	):return false
	if not await _until("dodge finished before diving",func():return guest.footwork.dodge_left<=0 and hero.dodge<=0):return false
	if host.world.dive_loot.is_empty():
		_fail("No diving pool on this floor")
		return false
	var pool=host.world.dive_loot[0]
	var height=host.world.water_depth(pool)
	guest.body.position=pool+Vector3.UP*(height-1.45)
	guest.h.pos=guest.body.position
	host.actors[id].pos=guest.h.pos
	guest.send_input()
	if not await _until("deep-water swimming stays above the old movement height limit",func():
		return guest.h.swimming and host.actors[id].swimming and host.actors[id].pos.y>pool.y+1.75 and guest.body.position.distance_to(host.actors[id].pos)<.2
	):return false
	if not await _until("immersion extinguishes the guest's fire arrows and light",func():
		return guest.h.coat=="" and host.actors[id].coat=="" and not Rules.burning(guest.h)
	):return false
	var dive=InputEventKey.new()
	dive.keycode=KEY_CTRL
	dive.physical_keycode=KEY_CTRL
	dive.pressed=true
	Input.parse_input_event(dive)
	Input.flush_buffered_events()
	var submerged=await _until("diving consumes breath and suppresses sneaking on the host",func():
		return guest.h.breath<17.8 and host.actors[id].breath<17.8 and not host.actors[id].sneak
	)
	dive.pressed=false
	Input.parse_input_event(dive)
	Input.flush_buffered_events()
	return submerged
