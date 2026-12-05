# Go Do

Go Do is a desktop task manager built with Godot and Estragon. It shows a
project list beside a searchable task list and a detail pane. Native controls
edit each task's title and notes and move it between **To do**, **In progress**,
and **Done**.

![Go Do showing a fictional library workspace with the volunteer rota task selected](../media/go-do-workspace.png)

## Run from source

1. Install [Godot 4.7.0](https://github.com/godotengine/godot/releases/tag/4.7-stable)
   with Compatibility rendering available, and Node.js with Corepack.
2. From this `go-do/` directory, install the pinned addon. Keep the dependency
   where Yarn installs it.

   ```sh
   corepack yarn@1.22.22 install --frozen-lockfile --ignore-scripts
   ```

3. Compile the authored `app/GoDo.gogo` into `app/generated/GoDo.gd` before
   the first import. Set `GODOT_BIN` to your Godot executable.

   ```sh
   "$GODOT_BIN" --headless --path . --script res://tests/build.gd
   ```

4. Import this directory's `project.godot` in Godot. The project declares the
   full Estragon plugin path in `node_modules`.
5. Open the main scene `app/GoDo.tscn` and choose **Run Project**. Give the
   game a wide window so the project list, task list and detail pane fit.
6. Create a project and add a task. Update its status or notes, choose **Save
   changes**, and reopen the same folder to check that the change persists.

The app starts with a local workspace in Godot's user data directory, or
reopens the last selected workspace. **New workspace** can create a workspace
in a folder you choose. **Open workspace** uses that folder's `workspace.json`.
Use a disposable folder when experimenting. The app keeps the previous version
as `workspace.json.bak`, checks for external changes before saving, and rejects
malformed or unsupported files. Use one writer at a time.

## Native verification

From `go-do/`, set `GODOT_BIN` to the official Linux 4.7.0 executable, then run
the following in a Linux environment with Xvfb and software graphics available.

```sh
run_dir="$(mktemp -d)"
export XDG_DATA_HOME="$run_dir/data"
export XDG_CONFIG_HOME="$run_dir/config"
export XDG_CACHE_HOME="$run_dir/cache"
export LIBGL_ALWAYS_SOFTWARE=1
"$GODOT_BIN" --headless --path . --script res://tests/build.gd
xvfb-run -a --server-args="-screen 0 2800x1800x24" \
  "$GODOT_BIN" --audio-driver Dummy --path . --script res://tests/smoke.gd
```

The build prints `GO_DO_BUILD_OK`. The smoke prints `GO_DO_SMOKE_OK` after
exercising native typing, project and task creation, editing, saving and
reopening the JSON, backup creation, and rejection of stale and malformed data.
It uses disposable workspace data. The reviewed native setup uses Linux Godot
4.7.0 with GL Compatibility and Estragon `0.1.0-beta.61`.

### Reproduce the screenshot

After compiling, use the same Linux setup and a fresh `XDG_DATA_HOME`.
The capture runs the actual main scene, opens a fictional workspace and saves
its rendered 2400 × 1560 frame. The capture fixture writes to `user://Showcase`.

```sh
GO_DO_CAPTURE_PNG="$run_dir/go-do-workspace.png" \
  xvfb-run -a --server-args="-screen 0 2800x1800x24" \
  "$GODOT_BIN" --audio-driver Dummy --path . --script res://tests/capture.gd
```

## Workspace access

Go Do uses Godot's desktop folder picker and writes into the selected workspace
folder. Its desktop workflow requires host filesystem access. The Godot Web
file dialog cannot reach those directories. A browser version would need a
different storage and permission workflow. [Godot FileDialog documentation](https://docs.godotengine.org/en/4.7/classes/class_filedialog.html)

## Source rights

PaperCraft Games authorized this public source showcase for review and local
execution. Go Do's source retains its existing rights. Contact the rights
holders for other reuse and redistribution. The installed Estragon addon
carries its separate [MIT license](https://github.com/papercraftgames/Estragon/blob/main/LICENSE).
