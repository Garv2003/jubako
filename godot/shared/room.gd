extends Node
## A room that phones on one Wi-Fi share. Everybody plays the same game from the
## same start, each on their own screen, and the best of them wins the round.
##
## One phone hosts and decides. The others find it by asking around, or with its
## code. Only plain data is sent, never objects, and everything that comes in is
## checked first: on a shared Wi-Fi it may come from anyone.

signal changed  ## people, game or points
signal go(id: String, start: Dictionary)  ## open this game now
signal found  ## `rooms` changed
signal closed(why: String)

const Resume := preload("res://shared/resume.gd")
const Save := preload("res://shared/save.gd")
const Registry := preload("res://games/registry.gd")

const PORT := 24545
const ASK_PORT := 24546
const MOST := 10  # as many as there are marks
const ASK := "JUBAKO?"
const ANSWER := "JUBAKO!"
const LARGEST := 4_000_000  # bytes of a start, unpacked
const AGAIN := 2.0  # seconds between tries to come back
const GIVE_UP := 60.0
const LIVE := 0.5  # seconds between two scores sent while playing

enum { LOST, SCORE, CLEARED }  # how a go ended, worst first

static var now: Node  # the room this phone is in
static var racing := false  # the game that is open belongs to it
static var only_here := false  # tests stay inside this computer

var hosting := false
var me := 0  # key of this phone in `people`
var people := {}  # key -> {mark, wins, state, points, live}; state: room, play, done, gone
var game := ""
var rounds := 0
var winners: Array[int] = []  # keys, of the last round
var playing := false
var rooms := {}  # address -> {mark, people, playing, fits}
var port := PORT

var _peer: ENetMultiplayerPeer
var _ask: PacketPeerUDP
var _tokens := {}  # only the host knows: token -> key
var _old: ENetMultiplayerPeer  # still saying goodbye
var _cut := false  # the host hung up; read what it said before
var _token := ""
var _address := ""
var _next := 2
var _keys := {}  # connection -> key
var _began := 0
var _asked := 0.0
var _sweep := 0
var _lost_for := -1.0  # seconds without the host
var _try_in := 0.0
var _sent_live := 0
var _live_in := 0.0
var _mine: Array[String] = []  # own addresses, asked for now and then


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_token = Crypto.new().generate_random_bytes(12).hex_encode()


func _exit_tree() -> void:
	leave()


static func version() -> String:
	return ProjectSettings.get_setting("application/config/version", "")


# ---- Addresses ----

## The addresses of this phone that others on its Wi-Fi can reach, the most
## likely one first.
static func addresses() -> Array[String]:
	if only_here:
		return ["127.0.0.1"]
	var good := []
	for face: Dictionary in IP.get_local_interfaces():
		var name := (String(face.friendly) + " " + String(face.name)).to_lower()
		for address: String in face.addresses:
			if not near(address):
				continue
			var rank := 1
			for word in ["ap", "swlan", "wlan", "wi-fi", "wifi", "en", "bridge"]:
				if name.begins_with(word) or name.contains(" " + word):
					rank = 0
			for word in ["virtual", "vethernet", "vmware", "vpn", "tun", "rmnet", "docker", "wsl", "ccmni"]:
				if name.contains(word):
					rank = 2
			good.append([rank, good.size(), address])
	good.sort()
	var found: Array[String] = []
	for one: Array in good:
		if not one[2] in found:
			found.append(one[2])
	return found


## Whether this is an address of a home network or a hotspot.
static func near(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4 or not address.is_valid_ip_address():
		return false
	var a := int(parts[0])
	var b := int(parts[1])
	return a == 10 or a == 192 and b == 168 or a == 172 and b >= 16 and b < 32


## The last number of the address. Phones on one Wi-Fi share the rest.
func code() -> String:
	var mine := addresses()
	return "" if mine.is_empty() else mine[0].get_slice(".", 3)


## Where a typed code may lead: a whole address, or only its last number.
static func places(text: String) -> Array[String]:
	var found: Array[String] = []
	if text.contains("."):
		if text.is_valid_ip_address() and (near(text) or only_here):
			found.append(text)
		return found
	var number := int(text)
	if text == "" or number < 1 or number > 254:
		return found
	for address in addresses():
		found.append("%s.%d" % [address.rsplit(".", true, 1)[0], number])
	return found


# ---- Hosting ----

## Opens a room. Gives back whether that worked.
func host() -> bool:
	leave()
	if _old != null:
		_old.close()
		_old = null
	_peer = ENetMultiplayerPeer.new()
	if only_here:
		_peer.set_bind_ip("127.0.0.1")
	if _peer.create_server(port, MOST + 2) != OK:
		_peer = null
		return false
	_peer.peer_connected.connect(_patient)
	_peer.peer_disconnected.connect(_gone)
	hosting = true
	me = 1
	people = {1: _person(0)}
	_ask = PacketPeerUDP.new()
	# Without this some Android phones never hear the others ask.
	_ask.set_broadcast_enabled(true)
	if _ask.bind(ASK_PORT + port - PORT, "127.0.0.1" if only_here else "*") != OK:
		_ask = null  # the code still works
	changed.emit()
	return true


static func _person(mark: int) -> Dictionary:
	return {"mark": mark, "wins": 0, "state": "room", "points": [LOST, 0], "live": 0}


## Sends everybody this game as it is now, and begins the round.
func start(opened: Node) -> Dictionary:
	var kept := Resume.take(opened)
	if kept.why != "":
		return {}
	kept.best = Save.best(kept.id)  # which decides the level in many games
	game = kept.id
	rounds += 1
	winners.clear()
	playing = true
	_begin_clock()
	for key: int in people:
		if people[key].state != "gone":
			people[key].merge({"state": "play", "points": [LOST, 0], "live": 0}, true)
	var bytes := var_to_bytes(kept).compress(FileAccess.COMPRESSION_GZIP)
	for id: int in _keys:
		_send(id, ["go", game, rounds, bytes])
	_tell()
	return kept


## Ends the round for those who still play.
func stop_waiting() -> void:
	for key: int in people:
		if people[key].state == "play":
			people[key].state = "done"
	_judge()
	_tell()


func _judge() -> void:
	if not playing or people.values().any(func(one: Dictionary) -> bool: return one.state == "play"):
		return
	playing = false
	winners.clear()
	var best := [LOST, 0]
	for key: int in people:
		if people[key].points > best:
			best = people[key].points
	if best[0] == LOST:
		return
	for key: int in people:
		if people[key].points == best and people[key].state == "done":
			winners.append(key)
			people[key].wins += 1


func _tell() -> void:
	for id: int in _keys:
		_send(id, ["room", people, game, rounds, playing, winners, _keys[id]])
	changed.emit()


func _welcome(id: int, token: String) -> void:
	var key: int = _tokens.get(token, 0)
	if key != 0 and _keys.values().has(key):
		for other: int in _keys.keys():  # the same phone, before its old line was given up
			if _keys[other] == key:
				_keys.erase(other)
				_peer.disconnect_peer(other, true)
	if key == 0:
		var used := people.values().map(func(one: Dictionary) -> int: return one.mark)
		var free := range(MOST).filter(func(mark: int) -> bool: return not mark in used)
		if free.is_empty():
			# A seat of somebody who left long ago, before turning anyone away.
			for other: int in people:
				if people[other].state == "gone":
					free.append(people[other].mark)
					people.erase(other)
					_tokens.erase(_tokens.find_key(other))
					break
		if free.is_empty():
			_refuse(id, "full")
			return
		key = _next
		_next += 1
		people[key] = _person(free[0])
		_tokens[token] = key
	elif people[key].state == "gone":
		people[key].state = people[key].get("before", "room") if playing else "room"
	_keys[id] = key
	_tell()


func _refuse(id: int, why: String) -> void:
	_send(id, ["no", why, version()])
	get_tree().create_timer(1.0).timeout.connect(func() -> void:
		if _peer != null and not _keys.has(id):
			_peer.disconnect_peer(id))


func _gone(id: int) -> void:
	if not hosting or not _keys.has(id):
		return
	var key: int = _keys[id]
	_keys.erase(id)
	people[key].before = people[key].state
	people[key].state = "gone"
	_judge()
	_tell()


# ---- Joining ----

## Starts looking for rooms. They appear in `rooms`.
func look() -> void:
	leave()
	rooms.clear()
	_ask = PacketPeerUDP.new()
	_ask.set_broadcast_enabled(true)
	_ask.bind(0, "127.0.0.1" if only_here else "*")
	_asked = 0.0
	_sweep = 0


func join(address: String, with_port := 0) -> void:
	_close_ask()
	_address = address
	if with_port > 0:
		port = with_port
	_lost_for = 0.0
	_call_host()


func _call_host() -> void:
	_cut = false
	_peer = ENetMultiplayerPeer.new()
	_try_in = AGAIN + 2.0
	if _peer.create_client(_address, port) != OK:
		_peer = null
		return
	_peer.peer_connected.connect(func(id: int) -> void:
		_patient(id)
		_send(1, ["hi", version(), _token]))
	_peer.peer_disconnected.connect(func(_id: int) -> void: _cut = true)


## A phone that is busy for a moment is not gone yet.
func _patient(id: int) -> void:
	var line := _peer.get_peer(id)
	if line != null:
		line.set_timeout(32, 12000, 30000)


func leave() -> void:
	_close_ask()
	if _peer != null:
		if hosting:
			for id: int in _keys:
				_send(id, ["bye"])
		_part(_peer)
	_peer = null
	hosting = false
	playing = false
	me = 0
	people = {}
	_keys.clear()
	_tokens.clear()
	_lost_for = -1.0


## Hangs up once the last words have arrived: closing at once throws them away.
func _part(line: ENetMultiplayerPeer) -> void:
	if not is_inside_tree() or not hosting or line.host == null:
		line.close()
		return
	_old = line
	for id: int in _keys:
		if line.get_peer(id) != null:
			line.get_peer(id).peer_disconnect_later()
	for i in 20:
		if line.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED:
			return
		line.poll()
		await Engine.get_main_loop().create_timer(0.03).timeout
	line.close()


func _close_ask() -> void:
	if _ask != null:
		_ask.close()
	_ask = null


func connected() -> bool:
	return me != 0


# ---- Playing ----

## The go on this phone is over. CLEARED counts how fast, SCORE how much.
func ended(how: int, value := 0) -> void:
	if not racing:
		return
	if how == CLEARED:
		value = _began - Time.get_ticks_msec()  # quicker is more
	if hosting:
		_end(me, [how, value])
	else:
		_send(1, ["end", rounds, how, value])


func _end(key: int, points: Array) -> void:
	if not people.has(key) or people[key].state != "play" and not (people[key].state == "done" and playing):
		return
	if points > people[key].points:
		people[key].points = points
	people[key].state = "done"
	_judge()
	_tell()


## Shown to those who are done and wait.
func live(value: int) -> void:
	_sent_live = value


func _send(id: int, what: Array) -> void:
	if _peer == null or _peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_peer.set_target_peer(id)
	_peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_peer.put_packet(var_to_bytes(what))


func _process(delta: float) -> void:
	if _ask != null:
		if hosting:
			_answer()
		else:
			_look_round(delta)
	if _peer != null:
		_peer.poll()
		while _peer != null and _peer.get_available_packet_count() > 0:
			var from := _peer.get_packet_peer()
			var what: Variant = bytes_to_var(_peer.get_packet())  # never makes objects
			if what is Array and not what.is_empty() and what[0] is String:
				if hosting:
					_heard(from, what)
				else:
					_told(what)
	if _cut:
		_cut = false
		_peer = null
	if racing and me != 0:
		_live_in -= delta
		if _live_in <= 0.0 and people.has(me) and people[me].live != _sent_live:
			_live_in = LIVE
			people[me].live = _sent_live
			if hosting:
				_tell()
			else:
				_send(1, ["live", _sent_live])
	if not hosting and _lost_for >= 0.0:
		_keep_up(delta)


## Calls the host again when the line is lost.
func _keep_up(delta: float) -> void:
	var fine := _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and me != 0
	if fine and _lost_for == 0.0:
		return
	if _peer != null and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_lost_for += delta
		if _lost_for > GIVE_UP:
			_stop("lost")
		return
	_lost_for += delta
	_try_in -= delta
	if _lost_for > (GIVE_UP if me != 0 else 8.0):
		_stop("lost" if me != 0 else "nobody")
	elif _try_in <= 0.0:
		if _peer != null:
			_peer.close()
		_call_host()


func lost() -> bool:
	return not hosting and me != 0 and _lost_for > 1.0


func _stop(why: String) -> void:
	leave()
	closed.emit(why)


## What a guest says to the host.
func _heard(from: int, what: Array) -> void:
	match what[0]:
		"hi":
			if what.size() != 3 or not what[1] is String or not what[2] is String or what[2].length() != 24 or _keys.has(from):
				return
			if what[1] != version():
				_refuse(from, "version")
			else:
				_welcome(from, what[2])
		"end":
			if _keys.has(from) and what.size() == 4 and what[1] is int and what[1] == rounds and what[2] is int and what[2] in [LOST, SCORE, CLEARED] and what[3] is int:
				var value: int = what[3]
				if what[2] == CLEARED:
					value = maxi(value, _began - Time.get_ticks_msec())
				_end(_keys[from], [what[2], value])
		"live":
			if _keys.has(from) and what.size() == 2 and what[1] is int:
				people[_keys[from]].live = what[1]
				_tell()


## What the host says to a guest.
func _told(what: Array) -> void:
	match what[0]:
		"room":
			if what.size() != 7 or not _is_people(what[1]) or not what[2] is String or not what[3] is int or not what[4] is bool or not what[5] is Array or not what[6] is int:
				return
			people = what[1]
			game = what[2]
			rounds = what[3]
			playing = what[4]
			winners.assign(what[5].filter(func(one: Variant) -> bool: return one is int))
			me = what[6] if people.has(what[6]) else 0
			_lost_for = 0.0
			changed.emit()
		"go":
			if what.size() != 4 or not what[1] is String or not what[1] in Registry.RACE or not what[2] is int or not what[3] is PackedByteArray:
				return
			var start: Variant = bytes_to_var(what[3].decompress_dynamic(LARGEST, FileAccess.COMPRESSION_GZIP))
			if not start is Dictionary or start.get("id") != what[1] or start.get("format") != Resume.FORMAT or not start.get("best") is int:
				return
			rounds = what[2]
			_begin_clock()
			go.emit(what[1], start)
		"no":
			if what.size() == 3 and what[1] in ["full", "version"] and what[2] is String:
				_stop(what[1])
		"bye":
			_stop("bye")


func _begin_clock() -> void:
	_began = Time.get_ticks_msec()
	_sent_live = 0


static func _is_people(what: Variant) -> bool:
	if not what is Dictionary or what.size() > MOST:
		return false
	for key: Variant in what:
		var one: Variant = what[key]
		if not key is int or not one is Dictionary:
			return false
		if not one.get("mark") is int or one.mark < 0 or one.mark >= MOST or not one.get("wins") is int or not one.get("state") is String or not one.get("live") is int:
			return false
		if not one.get("points") is Array or one.points.size() != 2 or not one.points[0] is int or not one.points[1] is int:
			return false
	return true


# ---- Finding each other ----

func _answer() -> void:
	while _ask.get_available_packet_count() > 0:
		var words := _ask.get_packet().get_string_from_ascii()
		if words != ASK:
			continue
		_ask.set_dest_address(_ask.get_packet_ip(), _ask.get_packet_port())
		var here := people.values().filter(func(one: Dictionary) -> bool: return one.state != "gone").size()
		_ask.put_packet(("%s %s %d %d %d" % [ANSWER, version(), port, here, int(playing)]).to_ascii_buffer())


## Asks everybody at once, and then one after another: a hotspot often keeps the
## first kind of question to itself.
func _look_round(delta: float) -> void:
	_asked -= delta
	if _asked <= 0.0:
		_asked = 1.5
		for address in ["127.0.0.1"] if only_here else ["255.255.255.255"] + addresses().map(func(one: String) -> String: return one.rsplit(".", true, 1)[0] + ".255"):
			_question(address)
	if not only_here:
		var mine := addresses() if _sweep % 254 == 0 else _mine
		_mine = mine
		for i in 3:
			if _sweep < 254 * 4:
				_sweep += 1
				for address in mine.slice(0, 2):
					_question("%s.%d" % [address.rsplit(".", true, 1)[0], (_sweep - 1) % 254 + 1])
	while _ask.get_available_packet_count() > 0:
		var words := _ask.get_packet().get_string_from_ascii().split(" ")
		var address := _ask.get_packet_ip()
		if words.size() != 5 or words[0] != ANSWER or not (near(address) or only_here):
			continue
		var room := {"fits": words[1] == version(), "port": clampi(int(words[2]), 1024, 65535), "people": clampi(int(words[3]), 1, MOST), "playing": words[4] == "1"}
		if rooms.get(address) != room and rooms.size() < 20:
			rooms[address] = room
			found.emit()


func _question(address: String) -> void:
	_ask.set_dest_address(address, ASK_PORT + port - PORT)
	_ask.put_packet(ASK.to_ascii_buffer())
