extends SceneTree
## Optional live multiplayer integration test. Synthetic data only.
## godot --headless --path . --script res://net/party_test.gd
const Room = preload("res://net/room.gd")
const Rules = preload("res://game/rules.gd")
var server := Room.new()
var guests: Array[Room] = []
var responses := {}
var visits := 0
var deadline := 0
var finished := false


func _initialize() -> void:
	deadline = Time.get_ticks_msec() + 60000
	root.add_child(server)
	server.opened.connect(_opened)
	server.received.connect(_host_received)
	server.failed.connect(_abort)
	server.lost_peer.connect(_lost)
	server.host()


func _opened(_code: String) -> void:
	for n in 4:
		var peer := Room.new()
		guests.append(peer)
		root.add_child(peer)
		peer.joined.connect(_joined.bind(peer))
		peer.received.connect(_guest_received.bind(peer))
		peer.failed.connect(_failed.bind(peer))
	guests[0].join_code(server.code)


func _joined(peer: Room) -> void:
	visits += 1
	if guests[visits - 1] != peer or peer.host_id != server.my_id:
		_abort("Unexpected guest in party")
		return
	if visits < 3:
		guests[visits].join_code(server.code)
		return
	var snapshot := {"kind":"snapshot", "actors":{}}
	for id in server.peers.keys() + [server.my_id]:
		snapshot.actors[id] = Rules.create({"job":1,"race":2,"name":"Test"})
	server.send(snapshot)
	for id in server.peers:
		server.send({"kind":"target", "expect":id}, id)


func _guest_received(sender: String, data: Dictionary, peer: Room) -> void:
	if sender != server.my_id:
		_abort("Unexpected guest-to-guest message")
	elif data.kind == "snapshot":
		if data.actors.size() != 4 or data.actors[peer.my_id].pos != Vector3.ZERO:
			_abort("Four-actor snapshot mismatch")
	elif data.kind == "target":
		if peer.my_id != data.expect:
			_abort("Target mismatch")
	else:
		_abort("Unexpected message")
	peer.send({"ack":data.kind})


func _host_received(sender: String, data: Dictionary) -> void:
	var key: String = sender + data.ack
	if responses.has(key) or not server.peers.has(sender):
		_abort("Duplicate or invalid reply")
		return
	responses[key] = true
	if responses.size() == 6:
		responses.clear()
		if visits == 3:
			print("Broadcast, targeted messages and replies on four peers passed.")
			guests[3].join_code(server.code)
		else:
			print("New guest admitted after a departure. PASS")
			finished = true
			quit()


func _failed(reason: String, peer: Room) -> void:
	if peer == guests[3] and visits == 3 and reason.contains("four players"):
		print("Room full rejection passed.")
		guests[1].leave()
	else:
		_abort(reason)


func _lost(_id: String) -> void:
	if server.peers.size() != 2 or visits != 3:
		_abort("Unexpected disconnect")
		return
	guests[3].join_code(server.code)


func _process(_delta: float) -> bool:
	if not finished and Time.get_ticks_msec() >= deadline:
		_abort("Timed out")
	return false


func _abort(reason: String) -> void:
	if not finished:
		print("FAIL: ", reason)
		finished = true
		quit(1)
