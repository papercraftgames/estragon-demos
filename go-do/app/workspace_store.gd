extends RefCounted
## A small single-writer workspace store. No UI or application-global state.
const VERSION := 1
const FILE_NAME := "workspace.json"
const STATUSES := ["todo", "doing", "done"]

static func new_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()

static func empty_workspace(title: String) -> Dictionary:
	return {"schema_version": VERSION, "name": title, "projects": []}

static func _failure(message: String) -> Dictionary:
	return {"ok": false, "error": message}

static func _text(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty()

static func validate(data: Variant) -> String:
	if not data is Dictionary:
		return "Workspace must be a JSON object."
	if data.get("schema_version") != VERSION:
		return "Unsupported workspace format. The original file was not changed."
	if not _text(data.get("name")) or not data.get("projects") is Array:
		return "Workspace requires a name and projects array."
	var ids := {}
	for project in data.projects:
		if not project is Dictionary:
			return "Invalid project record."
		if not _text(project.get("id")) or not _text(project.get("title")) or not project.get("tasks") is Array:
			return "Invalid project fields."
		if ids.has(project.id):
			return "Duplicate workspace identifier."
		ids[project.id] = true
		for task in project.tasks:
			if not task is Dictionary:
				return "Invalid task record."
			if not _text(task.get("id")) or not _text(task.get("title")) or not task.get("notes") is String or task.get("status") not in STATUSES:
				return "Invalid task fields."
			if ids.has(task.id):
				return "Duplicate workspace identifier."
			ids[task.id] = true
	return ""

static func read_workspace(directory: String) -> Dictionary:
	var path := directory.path_join(FILE_NAME)
	if not FileAccess.file_exists(path):
		return _failure("No workspace.json in this folder.")
	var stamp := FileAccess.get_sha256(path)
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or stamp.is_empty():
		return _failure("Could not read workspace.json.")
	var parser := JSON.new()
	var error := parser.parse(file.get_as_text())
	file.close()
	if error != OK:
		return _failure("Invalid JSON at line %d: %s" % [parser.get_error_line(), parser.get_error_message()])
	var reason := validate(parser.data)
	if not reason.is_empty():
		return _failure(reason)
	if stamp != FileAccess.get_sha256(path):
		return _failure("Workspace changed while opening. Please reopen it.")
	return {"ok": true, "data": parser.data, "stamp": stamp}

static func _write_text(path: String, text: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.flush()
	var result := file.get_error()
	file.close()
	return result

static func write_workspace(directory: String, data: Dictionary, expected_stamp: String) -> Dictionary:
	var reason := validate(data)
	if not reason.is_empty():
		return _failure(reason)
	if not DirAccess.dir_exists_absolute(directory):
		return _failure("Workspace folder is unavailable.")
	var target := directory.path_join(FILE_NAME)
	var exists := FileAccess.file_exists(target)
	# Empty expected stamp authorizes creation only. A loaded stamp authorizes
	# replacing only that exact version. Multiple simultaneous writers are unsupported.
	if exists != (not expected_stamp.is_empty()) or (exists and FileAccess.get_sha256(target) != expected_stamp):
		return _failure("Workspace changed on disk. Reopen before saving.")
	var suffix := "." + new_id() + ".tmp"
	var staged := target + suffix
	var backup := target + ".bak"
	var staged_backup := backup + suffix
	if _write_text(staged, JSON.stringify(data, "\t", true) + "\n") != OK:
		DirAccess.remove_absolute(staged)
		return _failure("Could not write workspace. Check folder permissions and space.")
	if exists:
		if DirAccess.copy_absolute(target, staged_backup) != OK or FileAccess.get_sha256(staged_backup) != expected_stamp:
			DirAccess.remove_absolute(staged)
			DirAccess.remove_absolute(staged_backup)
			return _failure("Could not preserve the previous workspace version.")
		if DirAccess.rename_absolute(staged_backup, backup) != OK:
			DirAccess.remove_absolute(staged)
			DirAccess.remove_absolute(staged_backup)
			return _failure("Could not replace workspace backup. Nothing was saved.")
	# Recheck just before replacement. The original remains if staging fails.
	if FileAccess.file_exists(target) != exists or (exists and FileAccess.get_sha256(target) != expected_stamp):
		DirAccess.remove_absolute(staged)
		return _failure("Workspace changed during save. Reopen before editing.")
	var stamp := FileAccess.get_sha256(staged)
	if stamp.is_empty() or DirAccess.rename_absolute(staged, target) != OK:
		DirAccess.remove_absolute(staged)
		return _failure("Could not publish the staged workspace. Nothing was saved.")
	return {"ok": true, "data": data, "stamp": stamp}
