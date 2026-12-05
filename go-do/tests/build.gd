extends SceneTree

func _initialize() -> void:
	var config := ConfigFile.new()
	if config.load("res://node_modules/@papercraftgames/estragon/addons/estragon/editor/plugin.cfg") != OK or config.get_value("plugin", "version", "") != "0.1.0-beta.61":
		push_error("Install the pinned Estragon package with Yarn first.")
		quit(1)
		return
	var report := preload("res://node_modules/@papercraftgames/estragon/addons/estragon/editor/build_service.gd").run_build()
	if not report.ok:
		push_error(str(report.diagnostics))
		quit(1)
		return
	print("GO_DO_BUILD_OK")
	quit()
