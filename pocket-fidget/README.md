# Pocket Fidget

A little space to play. A portrait-first, offline native 3D touch toy built
with Estragon. The restrained square-edged interface uses the actual IDE dark
palette: paper `#191919`, rail `#242424`, ink `#ededed`, line `#3c3c3c`,
and the sage, ice and sand syntax accents. System fonts are used; there are
no bundled fonts, external art assets, analytics, accounts or network calls
in the app.

## Run in Estragon IDE

Use Estragon IDE beta.9 (or a later version that retains the reviewed
beta.67 toolchain) and the official Godot 4.7 engine. The app is a separate
project and does not change Go Do's existing dependency.

From the repository root:

```sh
cd pocket-fidget
python3 prepare.py
```

The setup uses Python 3.10+ standard-library modules only. It downloads the
official beta.67 standalone ZIP, validates the exact reviewed SHA-256,
installs its addon files, and generates the IDE's schema-2 project lock
for the current reviewed host. No global install or package manager.
Use `python3 prepare.py --zip /absolute/path/to/estragon-0.1.0-beta.67.zip`
if you already have the official archive. It refuses a modified addon or
different existing lock. Do not commit generated locks, SDKs or generated
GDScript. The IDE can also require the exact beta.67 ZIP in its toolchain
cache; if missing, acquire/restore the reviewed beta.67 toolchain in the IDE
using its normal toolchain controls before building. No cache paths are
guessed or written by setup.

In the IDE, **Open** the `pocket-fidget/` folder, then **Build** and **Run**.
The ordinary IDE build worker creates `src/generated/launch.tscn`, which
is the configured main scene. A project freshly cloned without running
setup does not yet have the required IDE lock.

## Play

- Drag across the stage with one finger (or a mouse) to rotate the piece.
- Release after a flick to see decaying angular motion; tap to nudge and pulse.
- Choose Cube, Orb or Ring; select Sage, Ice or Sand.
- Pause stops idle rotation; direct manipulation still works. Reset restores
  the initial shape, finish, pose, spin and interaction count.
- Nudge is also a normal native button, useful for keyboard access and testing.

The app is intentionally portrait-first (390 × 780 logical canvas), with
native expandable layout and a stretched, isolated 3D SubViewport. It uses
GL Compatibility rather than a required Vulkan device. The stage has an
independent mouse/touch surface. Screen input and physical mouse input are
handled separately so emulated mouse events do not double-trigger touch
gestures.

## Native mobile export

IDE beta.9 does not provide an Android exporter; use the IDE for source,
Build and desktop Run, then open this already-built project's
`project.godot` in the matching stock Godot editor. Install the official
4.7 export templates and configure Android SDK/JDK according to
[Godot's Android export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html).
Add a native Android export preset, use a unique package ID such as
`games.papercraft.pocketfidget`, keep ARM64 enabled, export a debug APK,
and install it on the phone (USB debugging or the ordinary APK install flow).
No signing credentials or Android permissions are included in this repo.
For iOS, use Godot's normal Xcode export flow on macOS.

## What this demonstrates

All application scripts are authored Gogo/GGX. Native Control containers
arrange the interface; native Node3D, mesh resources and lighting render
the stage. Shape and finish selections are bindable values. The motion
component is a separate ordinary native Node accepting the actual
MeshInstance3D reference:

```gogo
<MeshInstance3D id="piece" ... />
<MotionFX target={self.piece} auto_spin={self.spinning} />
```

That target is initially null, then Estragon beta.67 supplies the mounted
node automatically. There is no parent render-complete synchronization
or wrapper around the mesh. Touch and mouse events use the native motion
component; ordinary state changes retain the target and motion state.
Only the motion component owns rotation/scale after initial mount.

## Verification status

The release asset's published SHA-256 and IDE catalog revision 8 agree:
`a305dc69188cb511cda75a25bff4075418f9545941c17e7f4b30dda6bf97e956`.
SDK release merge: `6cfa7ea749e6975dfc2d4fcaed34b62b6911756e`.
This source was reviewed against the shipped beta.67 ID lifecycle,
native GGX property/signal and IDE lock/build contracts. The authoring
environment has no Godot executable or direct release-download access;
no native compile, render, physical touchscreen, device safe-area,
APK export or performance result is claimed. The owner can test these
through the normal IDE workflow. Recommended first check: Build and Run,
then try all shapes/colors, desktop drag/tap, pause/reset, resize; finally
check single-touch gestures, safe-area spacing and native Android export.
