class_name IrcPeer
extends RefCounted
## A connection to an IRC server over TLS, read and written a line at a time; it is made of the core TCP and TLS classes, which the trimmed engine keeps.

const STATE_CONNECTING := 0
const STATE_OPEN := 1
const STATE_CLOSED := 2
## The most bytes read in one poll, so a flood cannot stall a frame.
const READ_LIMIT := 1 << 18

var host := ""
var port := 0

var _state := STATE_CLOSED
var _lookup := IP.RESOLVER_INVALID_ID
var _tcp: StreamPeerTCP = null
var _tls: StreamPeerTLS = null
## Bytes after the last line ending, kept until the rest of their line arrives.
var _pending := PackedByteArray()
var _lines: Array[String] = []


## Starts connecting to `address` on port `at`; the name is looked up in the background so the frame does not wait on it.
func open(address: String, at: int) -> int:
	close()
	host = address
	port = at
	_lookup = IP.resolve_hostname_queue_item(host, IP.TYPE_IPV4)
	if _lookup == IP.RESOLVER_INVALID_ID:
		return FAILED
	_state = STATE_CONNECTING
	return OK


func poll() -> void:
	if _state == STATE_CLOSED:
		return
	if _lookup != IP.RESOLVER_INVALID_ID:
		var found := IP.get_resolve_item_status(_lookup)
		if found == IP.RESOLVER_STATUS_WAITING:
			return
		var address := IP.get_resolve_item_address(_lookup) if found == IP.RESOLVER_STATUS_DONE else ""
		_forget_lookup()
		_tcp = StreamPeerTCP.new()
		if address == "" or _tcp.connect_to_host(address, port) != OK:
			_drop()
			return
	_tcp.poll()
	if _tls == null:
		match _tcp.get_status():
			StreamPeerTCP.STATUS_CONNECTING:
				return
			StreamPeerTCP.STATUS_CONNECTED:
				_tls = StreamPeerTLS.new()
				if _tls.connect_to_stream(_tcp, host, TLSOptions.client()) != OK:
					_drop()
					return
			_:
				_drop()
				return
	_tls.poll()
	match _tls.get_status():
		StreamPeerTLS.STATUS_HANDSHAKING:
			return
		StreamPeerTLS.STATUS_CONNECTED:
			_state = STATE_OPEN
			_read()
		_:
			_drop()


func get_state() -> int:
	return _state


## Sends one line, ended with CRLF as IRC wants.
func send_line(text: String) -> int:
	if _state != STATE_OPEN:
		return ERR_UNCONFIGURED
	return _tls.put_data((text + "\r\n").to_utf8_buffer())


func get_available_line_count() -> int:
	return _lines.size()


## The oldest whole line not yet read, without its line ending.
func get_line() -> String:
	return _lines.pop_front() if not _lines.is_empty() else ""


func close() -> void:
	_drop()
	_pending.clear()
	_lines.clear()


## Adds bytes as they came off the connection, which can end partway through a line or a letter, and keeps every whole line.
func receive(bytes: PackedByteArray) -> void:
	_pending.append_array(bytes)
	var start := 0
	var end := _pending.find(10)
	while end >= 0:
		var line := _pending.slice(start, end).get_string_from_utf8().trim_suffix("\r")
		if line != "":
			_lines.append(line)
		start = end + 1
		end = _pending.find(10, start)
	if start > 0:
		_pending = _pending.slice(start)


func _read() -> void:
	var total := 0
	while total < READ_LIMIT:
		var got: Array = _tls.get_partial_data(4096)
		if got[0] != OK:
			_drop()
			return
		var bytes: PackedByteArray = got[1]
		if bytes.is_empty():
			return
		total += bytes.size()
		receive(bytes)


func _drop() -> void:
	_forget_lookup()
	if _tls != null:
		_tls.disconnect_from_stream()
	if _tcp != null:
		_tcp.disconnect_from_host()
	_tls = null
	_tcp = null
	_state = STATE_CLOSED


func _forget_lookup() -> void:
	if _lookup != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_lookup)
	_lookup = IP.RESOLVER_INVALID_ID
