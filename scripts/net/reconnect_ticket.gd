class_name CoolReconnectTicket
extends RefCounted

const PATH := "user://last-coop-match.cfg"
const TOKEN_BYTES := 24

static func issue() -> String:
	return Crypto.new().generate_random_bytes(TOKEN_BYTES).hex_encode()

static func valid_token(token: String) -> bool:
	return token.length() == TOKEN_BYTES * 2 and token.is_valid_hex_number()

static func read() -> Dictionary:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return {}
	var address: Variant = file.get_value("resume", "address", "")
	var port: Variant = file.get_value("resume", "port", 0)
	var key: Variant = file.get_value("resume", "key", "")
	var token: Variant = file.get_value("resume", "token", "")
	if address is not String or not address.is_valid_ip_address() or ":" in address:
		return {}
	if port is not int or port < 1024 or port > 65535:
		return {}
	if key is not String or key.is_empty() or token is not String or not valid_token(token):
		return {}
	return {"address": address, "port": port, "key": key, "token": token}

static func write(ticket: Dictionary) -> void:
	var file := ConfigFile.new()
	for key: String in ticket:
		file.set_value("resume", key, ticket[key])
	file.save(PATH)

static func clear() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
