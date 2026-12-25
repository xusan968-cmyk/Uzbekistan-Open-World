extends RefCounted

signal rooms_changed

const Session = preload("res://game_session.gd")
const PORT := 29582
const CITIES := {"fergana": "Фергана", "moscow": "Москва", "shanghai":"Шанхай", "arena_football":"Футбол", "arena_tank":"Танковый бой", "arena_air":"Воздушный бой", "arena_shooter":"Перестрелка 3×3"}
const CAPACITY := 4
const QUERY := "FFC-DISCOVER-7 "
const REPLY := "FFC-ROOM-7"
const SEARCH_INTERVAL := 1550
const ROOM_TIMEOUT := 5300
const TOKEN_LENGTH := 16
const MAX_PACKET := 320
const MAX_READS := 24

var _host: PacketPeerUDP
var _browser: PacketPeerUDP
var _room_id := ""
var _token := ""
var _next_search := 0
var _rooms: Dictionary = {}

func host() -> Error:
	stop_hosting()
	_host = PacketPeerUDP.new()
	var result := _host.bind(PORT, "0.0.0.0")
	if result != OK:
		_host = null
		return result
	_host.set_broadcast_enabled(true)
	_room_id = new_token()
	return OK

func stop_hosting() -> void:
	if _host != null:
		_host.close()
		_host = null

func browse() -> Error:
	if is_browsing():
		refresh()
		return OK
	_browser = PacketPeerUDP.new()
	var result := _browser.bind(0, "0.0.0.0")
	if result != OK:
		_browser = null
		return result
	_browser.set_broadcast_enabled(true)
	_token = new_token()
	refresh()
	return OK

func is_browsing() -> bool:
	return _browser != null

func refresh() -> void:
	_next_search = 0

func stop_browsing() -> void:
	if _browser != null:
		_browser.close()
		_browser = null
	if not _rooms.is_empty():
		_rooms.clear()
		rooms_changed.emit()

func rooms() -> Array:
	var list := _rooms.values()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var comparison: int = a["name"].nocasecmp_to(b["name"])
		return a["id"] < b["id"] if comparison == 0 else comparison < 0)
	return list

func room(id: String) -> Dictionary:
	return _rooms.get(id, {})

func poll(now: int, city: String, nickname: String, players: int,capacity: int = CAPACITY) -> void:
	if _host != null and CITIES.has(city):
		_answer_queries(city, nickname, clampi(players, 1, capacity),capacity)
	if _browser == null:
		return
	if now >= _next_search:
		var packet := (QUERY + _token).to_ascii_buffer()
		_send(_browser, "255.255.255.255", PORT, packet)
		_send(_browser, "127.0.0.1", PORT, packet)
		_next_search = now + SEARCH_INTERVAL
	var changed := _read_rooms(now)
	for id in _rooms.keys():
		if now - _rooms[id]["seen"] > ROOM_TIMEOUT:
			_rooms.erase(id)
			changed = true
	if changed:
		rooms_changed.emit()

func _answer_queries(city: String, nickname: String, players: int,capacity: int) -> void:
	for _index in mini(MAX_READS, _host.get_available_packet_count()):
		var packet := _host.get_packet()
		var sender := _host.get_packet_ip()
		if packet.size() != QUERY.length() + TOKEN_LENGTH or not private_ipv4(sender):
			continue
		var text := packet.get_string_from_ascii()
		if not text.begins_with(QUERY):
			continue
		var token := text.substr(QUERY.length())
		if not valid_token(token):
			continue
		var reply := JSON.stringify([REPLY, token, _room_id, city, nickname, players,capacity]).to_utf8_buffer()
		_send(_host, sender, _host.get_packet_port(), reply)

func _read_rooms(now: int) -> bool:
	var changed := false
	for _index in mini(MAX_READS, _browser.get_available_packet_count()):
		var packet := _browser.get_packet()
		var address := _browser.get_packet_ip()
		if packet.size() > MAX_PACKET or _browser.get_packet_port() != PORT or not private_ipv4(address):
			continue
		var json := JSON.new()
		if json.parse(packet.get_string_from_utf8()) != OK:
			continue
		var data: Variant = json.data
		if not data is Array or data.size() != 7 or data[0] != REPLY or data[1] != _token:
			continue
		if not data[2] is String or not valid_token(data[2]) or not data[3] is String or not CITIES.has(data[3]):
			continue
		if not data[4] is String or not (data[5] is float or data[5] is int):
			continue
		var count := int(data[5])
		if not (data[6] is float or data[6] is int): continue
		var capacity := int(data[6])
		if capacity<2 or capacity>CAPACITY or capacity!=data[6] or count < 1 or count > capacity or count != data[5]:
			continue
		var id: String = data[2]
		if not _rooms.has(id) and _rooms.size() >= 64:
			continue
		var nickname := Session.clean_nickname(data[4])
		if nickname.is_empty():
			nickname = Session.DEFAULT_NICKNAME
		var previous: Dictionary = _rooms.get(id, {})
		if address.begins_with("127.") and previous.has("address"):
			address = previous["address"]
		var record := {"id": id, "name": nickname, "city": data[3], "players": count,"capacity":capacity, "address": address, "seen": now}
		if (previous.is_empty() or previous["name"] != nickname or previous["city"] != data[3]
				or previous["players"] != count or previous.get("capacity")!=capacity or previous["address"] != address):
			changed = true
		_rooms[id] = record
	return changed

static func _send(socket: PacketPeerUDP, address: String, port: int, packet: PackedByteArray) -> void:
	if socket.set_dest_address(address, port) == OK:
		socket.put_packet(packet)

static func new_token() -> String:
	return Crypto.new().generate_random_bytes(8).hex_encode()

static func valid_token(value: String) -> bool:
	return value.length() == TOKEN_LENGTH and value.is_valid_hex_number()

static func private_ipv4(address: String) -> bool:
	if not address.is_valid_ip_address() or ":" in address:
		return false
	var octets := address.split(".")
	if octets.size() != 4:
		return false
	var first := int(octets[0])
	var second := int(octets[1])
	return (first in [10, 127] or (first == 192 and second == 168)
			or (first == 172 and second >= 16 and second <= 31) or (first == 169 and second == 254))
