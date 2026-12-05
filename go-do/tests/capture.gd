extends SceneTree

const Store = preload("res://app/workspace_store.gd")
const FIXTURE := {
	"schema_version": 1,
	"name": "Sample workspace",
	"projects": [
		{"id": "library", "title": "Library open day", "tasks": [
			{"id": "room", "title": "Confirm the reading room", "notes": "Reserve the room for Saturday morning.", "status": "done"},
			{"id": "rota", "title": "Draft the volunteer rota", "notes": "Leave one spare slot.", "status": "doing"},
			{"id": "signs", "title": "Print the welcome signs", "notes": "", "status": "todo"},
			{"id": "notes", "title": "Write the event checklist", "notes": "", "status": "todo"},
		]},
		{"id": "garden", "title": "Community plot", "tasks": []},
		{"id": "print", "title": "Print workshop", "tasks": []},
	],
}

func _initialize() -> void:
	capture.call_deferred()

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func capture() -> void:
	var destination := OS.get_environment("GO_DO_CAPTURE_PNG")
	OS.low_processor_usage_mode = false
	if not destination.is_absolute_path() or destination.contains("://") or not destination.ends_with(".png") or FileAccess.file_exists(destination):
		fail("Provide an unused absolute PNG path in GO_DO_CAPTURE_PNG.")
		return

	# The caller supplies isolated XDG data. Never consult the last workspace.
	var directory := "user://Showcase"
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		fail("Could not create the disposable showcase directory.")
		return
	var seeded := Store.write_workspace(directory, FIXTURE, "")
	if not seeded.ok:
		fail("Could not seed the disposable showcase workspace: " + seeded.error)
		return
	var scene := load("res://app/GoDo.tscn") as PackedScene
	if scene == null:
		fail("Compile the authored Gogo before running the capture.")
		return

	var app = scene.instantiate()
	app.remember_workspace = false
	app.open_workspace(directory)
	app.select_task("rota")
	root.size = Vector2i(Vector2(1200, 780) * root.content_scale_factor)
	root.add_child(app)
	for frame in range(4):
		await process_frame
	if app.workspace.name != "Sample workspace" or app.current_task().get("id") != "rota" or app.get_node_or_null("UI") == null:
		fail("The fictional workspace and selected task did not mount.")
		return

	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(destination) != OK:
		fail("Could not save the native Go Do frame.")
		return
	print("GO_DO_CAPTURE_OK ", image.get_size())
	quit()
