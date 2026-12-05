# Go Do

Go Do is a desktop task manager built with Godot and Estragon. It shows a
project list beside a searchable task list and a detail pane. Native controls
edit each task's title and notes and move it between **To do**, **In progress**,
and **Done**.

![Go Do showing a fictional library workspace with the volunteer rota task selected](../media/go-do-workspace.png)

## Run from source

Install Git, [Godot 4.7.0](https://github.com/godotengine/godot/releases/tag/4.7-stable)
with Compatibility rendering, and Node.js with Corepack available on your PATH.
Corepack runs the project's pinned Yarn 1.22.22.

- **macOS:** The block uses `/Applications/Godot.app/Contents/MacOS/Godot`.
- **Linux:** The block looks for `godot` or `godot4` on your PATH.
- **Other install locations:** Set `godot` in the block to the quoted absolute
  path of your Godot 4.7 executable.
- **Windows:** The commands below are for a POSIX shell. Windows setup has
  not been verified for this demo.

Paste the whole block into a terminal in any directory where you want the new
`estragon-demos` folder. It checks out the reviewed application revision.
**Existing checkout:** Set `existing_checkout` in the block to the quoted
absolute path of your `estragon-demos` folder. This uses its current source and
skips cloning and checkout changes.

```sh
(
  set -e
  godot=""
  existing_checkout=""

  fail() { printf '%s\n' "$1" >&2; exit 1; }
  command -v git >/dev/null || fail "Install Git first."
  command -v node >/dev/null || fail "Install Node.js first."
  command -v corepack >/dev/null || fail "Install Corepack first."

  if [ -z "$godot" ]; then
    case "$(uname -s)" in
      Darwin) godot="/Applications/Godot.app/Contents/MacOS/Godot" ;;
      Linux) godot="$(command -v godot || command -v godot4 || true)" ;;
      *) fail "Set godot above to an absolute executable path." ;;
    esac
  fi
  case "$godot" in /*) ;; *) fail "Set godot above to an absolute executable path." ;; esac
  [ -x "$godot" ] || fail "Set godot above to your Godot 4.7 executable."
  case "$("$godot" --version)" in
    4.7.stable.*|4.7.0.stable.*) ;;
    *) fail "Go Do uses Godot 4.7 stable. Check the godot path above." ;;
  esac

  checkout="${existing_checkout:-$PWD/estragon-demos}"
  case "$checkout" in /*) ;; *) fail "Use an absolute checkout path." ;; esac
  if [ -z "$existing_checkout" ]; then
    if [ -e "$checkout" ] || [ -L "$checkout" ]; then
      fail "estragon-demos already exists. Set existing_checkout above or use another directory."
    fi
    git clone https://github.com/papercraftgames/estragon-demos.git "$checkout"
    git -C "$checkout" switch --detach 640ed698ab14b1c2ca6c2f023dfc9c3407db8445
  fi

  cd "$checkout/go-do" || fail "Go Do project directory is missing."
  [ -f project.godot ] && [ -f tests/build.gd ] &&
    [ -f package.json ] && [ -f yarn.lock ] ||
    fail "Select the estragon-demos checkout containing the complete Go Do project."
  corepack yarn@1.22.22 install --frozen-lockfile --ignore-scripts
  "$godot" --headless --path . --script res://tests/build.gd
  "$godot" --editor --path .
)
```

In the editor, choose **Run Project** to open the main scene `app/GoDo.tscn`.
Use a wide game window so the project list, task list and detail pane fit.
Create a project and a task, edit its status or notes, choose **Save changes**,
then reopen the same folder to check that the change persists.

The app starts with a local workspace in Godot's user data directory, or
reopens the last selected workspace. **New workspace** can create a workspace
in a folder you choose. **Open workspace** uses that folder's `workspace.json`.
Use a disposable folder when experimenting. The app keeps the previous version
as `workspace.json.bak`, checks for external changes before saving, and rejects
malformed or unsupported files. Use one writer at a time.

## Contributor verification

Run these contributor checks from `go-do/` after installing the addon.
Use Linux with Xvfb and software graphics. Set `godot` in the block to the
absolute path of the official Linux 4.7.0 executable.

```sh
(
  set -e
  godot=""
  [ -x "$godot" ] || { printf '%s\n' "Set godot above to the Linux executable." >&2; exit 1; }
  [ -f project.godot ] && [ -f tests/smoke.gd ] ||
    { printf '%s\n' "Run from the go-do project directory." >&2; exit 1; }
  command -v xvfb-run >/dev/null
  run_dir="$(mktemp -d)"
  export XDG_DATA_HOME="$run_dir/data"
  export XDG_CONFIG_HOME="$run_dir/config"
  export XDG_CACHE_HOME="$run_dir/cache"
  export LIBGL_ALWAYS_SOFTWARE=1
  "$godot" --headless --path . --script res://tests/build.gd
  xvfb-run -a --server-args="-screen 0 2800x1800x24" \
    "$godot" --audio-driver Dummy --path . --script res://tests/smoke.gd
)
```

The build prints `GO_DO_BUILD_OK`. The smoke prints `GO_DO_SMOKE_OK` after
exercising native typing, project and task creation, editing, saving and
reopening the JSON, backup creation, and rejection of stale and malformed data.
It uses disposable workspace data. The reviewed native setup uses Linux Godot
4.7.0 with GL Compatibility and Estragon `0.1.0-beta.61`.

### Reproduce the screenshot

After compiling, use the same Linux setup and configure `godot` below. The
capture uses fresh XDG directories and saves the actual scene's 2400 × 1560
frame. The fictional fixture writes to `user://Showcase` inside those directories.

```sh
(
  set -e
  godot=""
  [ -x "$godot" ] || { printf '%s\n' "Set godot above to the Linux executable." >&2; exit 1; }
  [ -f project.godot ] && [ -f app/generated/GoDo.gd ] ||
    { printf '%s\n' "Compile Go Do and run from its project directory." >&2; exit 1; }
  command -v xvfb-run >/dev/null
  run_dir="$(mktemp -d)"
  export XDG_DATA_HOME="$run_dir/data"
  export XDG_CONFIG_HOME="$run_dir/config"
  export XDG_CACHE_HOME="$run_dir/cache"
  export LIBGL_ALWAYS_SOFTWARE=1
  GO_DO_CAPTURE_PNG="$run_dir/go-do-workspace.png" \
    xvfb-run -a --server-args="-screen 0 2800x1800x24" \
    "$godot" --audio-driver Dummy --path . --script res://tests/capture.gd
  printf 'Capture saved to %s\n' "$run_dir/go-do-workspace.png"
)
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
