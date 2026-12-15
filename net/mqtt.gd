extends RefCounted
## Small MQTT 3.1.1 client. One incoming and one outgoing topic per connection.
## QoS 0, clean sessions, no retained messages or wildcard subscriptions.

const MAX_PACKET := 24 * 1024
enum Phase { SOCKET, CONNECT, SUBSCRIBE, LIVE }

var socket := WebSocketPeer.new()
var inbox: Array[PackedByteArray] = []
var ready := false
var error := ""
var _phase := Phase.SOCKET
var _input := PackedByteArray()
var _subscription := PackedByteArray()
var _outgoing := PackedByteArray()
var _connect := PackedByteArray()
var _deadline := 0
var _ping := 0
var _last_packet := 0


func start(url: String, client: String, sub: String, pub: String, will: PackedByteArray, private_broker: bool) -> void:
	_subscription = _field(sub.to_utf8_buffer())
	_outgoing = _field(pub.to_utf8_buffer())
	# Leave enough keep-alive grace for a Windows task switch or mode change.
	_connect = _field("MQTT".to_utf8_buffer()) + PackedByteArray([4, 6, 0, 36])
	_connect += _field(client.to_utf8_buffer()) + _outgoing + _field(will)
	if private_broker and OS.has_environment("GLOAMDEEP_BROKER_USER"):
		_connect[7] |= 0xc0
		_connect += _field(OS.get_environment("GLOAMDEEP_BROKER_USER").to_utf8_buffer())
		_connect += _field(OS.get_environment("GLOAMDEEP_BROKER_PASSWORD").to_utf8_buffer())
	_deadline = Time.get_ticks_msec() + 9000
	socket.supported_protocols = ["mqtt"]
	socket.inbound_buffer_size = 512 * 1024
	socket.outbound_buffer_size = 256 * 1024
	if not url.begins_with("wss://") or socket.connect_to_url(url) != OK:
		error = "Unable to open a secure relay connection."


func poll() -> void:
	inbox.clear()
	if error:
		return
	socket.poll()
	var now := Time.get_ticks_msec()
	if not ready and now > _deadline:
		error = "The relay did not respond. Check your connection and try again."
		return
	match socket.get_ready_state():
		WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED:
			error = "Relay disconnected. Check your connection and try again."
			return
		WebSocketPeer.STATE_OPEN:
			if _phase == Phase.SOCKET:
				_write(0x10, _connect)
				_phase = Phase.CONNECT
		_:
			return
	while socket.get_available_packet_count() > 0 and not error:
		_input.append_array(socket.get_packet())
		# MQTT packets can straddle WebSocket frames or arrive batched.
		while not error and _read_packet():
			_last_packet = now
	if ready and not error:
		if now - _last_packet > 31000:
			error = "Relay timed out. Please reconnect."
		elif now >= _ping:
			_write(0xC0, PackedByteArray()) # PINGREQ
			_ping = now + 8000


func publish(body: PackedByteArray) -> void:
	if ready and not error:
		_write(0x30, _outgoing + body)


func close() -> void:
	# Closing the socket without MQTT DISCONNECT deliberately lets the
	# broker publish our authenticated last will, even during game exit.
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		socket.close()
		socket.poll()
	ready = false


func _field(data: PackedByteArray) -> PackedByteArray:
	return PackedByteArray([data.size() >> 8, data.size() & 255]) + data


func _write(header: int, body: PackedByteArray) -> void:
	var packet := PackedByteArray([header])
	var remain := body.size()
	while remain >= 128:
		packet.append(128 | (remain & 127))
		remain >>= 7
	packet.append(remain)
	if socket.put_packet(packet + body) != OK:
		error = "Relay connection stalled. Please reconnect."


func _read_packet() -> bool:
	var size := 0
	var cursor := 1
	while true:
		if cursor >= _input.size():
			return false
		var digit := _input[cursor]
		size |= (digit & 127) << (7 * (cursor - 1))
		cursor += 1
		if size > MAX_PACKET or cursor > 4:
			error = "Relay sent an oversized packet."
			return false
		if digit < 128:
			break
	if _input.size() < cursor + size:
		return false
	var header := _input[0]
	var payload := _input.slice(cursor, cursor + size)
	_input = _input.slice(cursor + size)
	match header:
		0x20: # CONNACK
			if _phase != Phase.CONNECT or size != 2 or payload[1] != 0:
				error = "Relay refused the connection."
				return false
			_write(0x82, PackedByteArray([0, 1]) + _subscription + PackedByteArray([0]))
			_phase = Phase.SUBSCRIBE
		0x90: # SUBACK
			if _phase != Phase.SUBSCRIBE or payload != PackedByteArray([0, 1, 0]):
				error = "Relay refused access to this room."
				return false
			_phase = Phase.LIVE
			ready = true
			_ping = Time.get_ticks_msec() + 8000
		0x30: # Only accept exact-topic, non-retained QoS 0 messages.
			if ready and payload.slice(0, _subscription.size()) == _subscription:
				inbox.append(payload.slice(_subscription.size()))
	return true
