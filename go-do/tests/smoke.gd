extends SceneTree
const Store = preload("res://app/workspace_store.gd")
var failed := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		failed += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func frames() -> void:
	for i in range(4):
		await process_frame

func click(node: CanvasItem, offset: Vector2) -> void:
	var point := node.get_global_transform_with_canvas() * offset
	# Input.parse_input_event takes window coordinates; layout positions are logical.
	point = root.get_final_transform() * point
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	Input.parse_input_event(motion)
	await frames()
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await frames()

func key(code: int, unicode: int = 0) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.unicode = unicode
		event.pressed = down
		Input.parse_input_event(event)
		await frames()

func enter_text(app: Node, field_name: String, value: String, replace_text: bool = false) -> bool:
	var field = app.find_child(field_name, true, false)
	if field == null:
		check(false, field_name + " mounted")
		return false
	var editor: LineEdit = field.get_focus_control()
	if editor == null:
		check(false, field_name + " has a native editor")
		return false
	print("INPUT_GEOMETRY ", field_name, " layout=", field.layout_size, " content=", field.get_content_rect().size, " font=", field.font.get_height(field.font_size), " disabled=", field.disabled, " editor_focus_mode=", editor.focus_mode, " editable=", editor.editable, " rect=", editor.get_global_rect(), " viewport=", root.get_visible_rect(), " selected_project=", app.project_id)
	if field.disabled or not editor.editable:
		check(false, field_name + " enabled for selected project")
		return false
	if not editor.is_visible_in_tree():
		check(false, field_name + " native editor is visible")
		return false
	await click(editor, editor.size * 0.5)
	if not editor.has_focus():
		print("FOCUS_FAILURE owner=", root.gui_get_focus_owner(), " hovered=", root.gui_get_hovered_control(), " point=", editor.get_global_transform_with_canvas() * (editor.size * 0.5))
		var ancestor: Node = editor
		while ancestor != null:
			if ancestor is CanvasItem:
				print("INPUT_ANCESTOR ", ancestor.get_path(), " transform=", ancestor.get_global_transform_with_canvas(), " clip=", ancestor.clip_contents if ancestor is Control else "n/a")
			ancestor = ancestor.get_parent()
		check(false, field_name + " native pointer focus")
		return false
	if replace_text:
		await key(KEY_HOME)
		for i in range(editor.text.length()):
			await key(KEY_DELETE)
	for i in range(value.length()):
		var character := value.unicode_at(i)
		await key(character if character == KEY_SPACE else value[i].to_upper().unicode_at(0), character)
	check(editor.text == value and field.value == value, field_name + " native typing")
	return editor.text == value and field.value == value

func press_button(app: Node, button_name: String) -> bool:
	var button = app.find_child(button_name, true, false)
	if button == null or button.disabled:
		check(false, button_name + " mounted and enabled")
		return false
	await click(button, button.layout_size * 0.5)
	return true

func run() -> void:
	# Use a uniquely named disposable folder; initialize the app with it before
	# entering the tree and disable last-workspace preference writes.
	var directory := ProjectSettings.globalize_path("user://smoke-" + Store.new_id())
	check(DirAccess.make_dir_recursive_absolute(directory) == OK, "create disposable folder")
	var created := Store.write_workspace(directory, Store.empty_workspace("Smoke"), "")
	check(created.ok, "create empty workspace")
	var scene := load("res://app/GoDo.tscn") as PackedScene
	if scene == null or not created.ok:
		quit(1)
		return
	var app = scene.instantiate()
	app.remember_workspace = false
	app.open_workspace(directory)
	root.size = Vector2i(Vector2(1200, 780) * root.content_scale_factor)
	root.add_child(app)
	await frames()
	check(root.get_visible_rect().size.x >= 1200 and root.get_visible_rect().size.y >= 780, "desktop logical viewport fits the app")
	print("SMOKE_VIEWPORT physical=", root.size, " logical=", root.get_visible_rect().size, " scale=", root.content_scale_factor)
	check(app.workspace.name == "Smoke", "open workspace")
	if not await enter_text(app, "ProjectDraft", "Personal project") or not await press_button(app, "AddProject"):
		quit(1)
		return
	check(app.workspace.projects.size() == 1, "native Add project")
	if not await enter_text(app, "TaskDraft", "First task") or not await press_button(app, "AddTask"):
		quit(1)
		return
	check(not app.current_task().is_empty(), "native add and select task")
	if not await enter_text(app, "EditTitle", "Edited task", true) or not await enter_text(app, "EditNotes", "Stored note") or not await press_button(app, "Status_done"):
		quit(1)
		return
	check(app.has_draft_changes(), "native edits reach draft state")
	if not await press_button(app, "SaveTask"):
		quit(1)
		return
	check(not app.has_draft_changes(), "native save clears dirty state")
	for frame in range(5):
		await process_frame
	check(app.get_node_or_null("UI") != null, "GGX root mounted")
	var saved := Store.read_workspace(directory)
	check(saved.ok, "read saved JSON")
	if saved.ok and not saved.data.projects.is_empty() and not saved.data.projects[0].tasks.is_empty():
		var task: Dictionary = saved.data.projects[0].tasks[0]
		check(task.title == "Edited task" and task.notes == "Stored note" and task.status == "done", "task survives disk round trip")
		check(FileAccess.file_exists(directory.path_join("workspace.json.bak")), "previous version exists")
		app.open_workspace(directory)
		check(app.workspace.projects[0].tasks[0].status == "done", "reopen persisted state")
		var stale := Store.write_workspace(directory, saved.data, created.stamp)
		check(not stale.ok, "reject stale writer")
	else:
		check(false, "saved task exists")
	var path := directory.path_join(Store.FILE_NAME)
	var malformed := FileAccess.open(path, FileAccess.WRITE)
	malformed.store_string("{")
	malformed.close()
	check(not Store.read_workspace(directory).ok, "reject malformed JSON")
	check(not Store.write_workspace(directory, Store.empty_workspace("No overwrite"), "").ok, "creation cannot overwrite")
	check(FileAccess.get_file_as_string(path) == "{", "invalid original preserved")
	app.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	DirAccess.remove_absolute(directory.path_join("workspace.json.bak"))
	DirAccess.remove_absolute(directory)
	print("GO_DO_SMOKE_", "OK" if failed == 0 else "FAILED")
	quit(0 if failed == 0 else 1)
