"""Prepare this checkout for Estragon IDE beta.9 using its reviewed SDK pin.

No package manager or third-party Python modules. The exact SHA-256 is from
the beta.67 GitHub release asset and IDE catalog revision 8. Never edit or
overwrite a mismatched existing SDK or project lock.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import platform
import re
import secrets
import stat
import tempfile
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parent
TAG = "v0.1.0-beta.67"
SDK_SHA = "a305dc69188cb511cda75a25bff4075418f9545941c17e7f4b30dda6bf97e956"
URL = f"https://github.com/papercraftgames/Estragon/releases/download/{TAG}/estragon-{TAG[1:]}.zip"
ENGINE_VERSION = "4.7.stable.official.5b4e0cb0f"
ENGINES = {
    "macos.universal": "445c6f95030e2ca767dd921be1e91bd99e50c3703f91d22a22cd31216c93a80f",
    "linux.x86_64": "f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75",
    "windows.x86_64": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
}
PREFIX = "addons/estragon/"
MAX_ZIP = 16 * 1024 * 1024
REQUIRED = {
    "LICENSE", "README.md", "editor/plugin.cfg", "editor/plugin.gd",
    "editor/build_service.gd", "compiler/compiler.gd", "runtime/composition/element.gd",
}


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def host_key() -> str:
    system = platform.system()
    machine = platform.machine().lower()
    if system == "Darwin" and machine in {"x86_64", "arm64", "aarch64"}:
        return "macos.universal"
    if system in {"Linux", "Windows"} and machine in {"x86_64", "amd64"}:
        return system.lower() + ".x86_64"
    raise ValueError(f"Unsupported reviewed IDE host: {system}/{machine}")


def read_archive(local: Path | None) -> dict[str, bytes]:
    if local is not None:
        with local.open("rb") as stream:
            raw = stream.read(MAX_ZIP + 1)
    else:
        request = urllib.request.Request(URL, headers={"User-Agent": "PocketFidget-setup/1"})
        with urllib.request.urlopen(request, timeout=45) as stream:
            raw = stream.read(MAX_ZIP + 1)
    if len(raw) > MAX_ZIP or sha(raw) != SDK_SHA:
        raise ValueError("SDK ZIP does not match the reviewed beta.67 SHA-256.")
    data: dict[str, bytes] = {}
    names: set[str] = set()
    with zipfile.ZipFile(io.BytesIO(raw)) as archive:
        members = archive.infolist()
        if not 0 < len(members) <= 1024:
            raise ValueError("Unexpected SDK inventory size.")
        for item in members:
            if not item.filename.startswith(PREFIX):
                raise ValueError("Unexpected SDK archive root.")
            name = item.filename[len(PREFIX):]
            family = name.startswith(("compiler/", "editor/", "runtime/"))
            allowed = (name in {"LICENSE", "README.md", "editor/plugin.cfg",
                                "development/live_workspace.gd", "development/live_workspace.gd.uid"}
                       or (family and name.endswith((".gd", ".gd.uid", ".gd.txt", ".tres"))))
            if (not allowed or not re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.-]*(?:/[A-Za-z0-9_][A-Za-z0-9_.-]*)*", name)
                    or name.casefold() in names or item.is_dir()
                    or stat.S_IFMT(item.external_attr >> 16) not in (0, stat.S_IFREG)
                    or item.compress_type != zipfile.ZIP_STORED
                    or item.file_size > 2 * 1024 * 1024):
                raise ValueError(f"Unexpected SDK member: {name}")
            names.add(name.casefold())
            data[name] = archive.read(item)
    if not REQUIRED <= data.keys() or any(not data[name] for name in REQUIRED):
        raise ValueError("SDK required files are missing.")
    if "MIT License" not in data["LICENSE"].decode("utf-8"):
        raise ValueError("SDK license is missing.")
    if not re.search(r'^version\s*=\s*"0\.1\.0-beta\.67"\s*$', data["editor/plugin.cfg"].decode("utf-8"), re.M):
        raise ValueError("SDK plugin version does not match beta.67.")
    uids: set[str] = set()
    for name in data:
        if name.endswith(".gd") and name + ".uid" not in data:
            raise ValueError(f"Missing SDK script UID: {name}")
        if name.endswith(".gd.uid"):
            uid = data[name].decode("utf-8").strip()
            if not re.fullmatch(r"uid://[a-z0-9]+", uid) or uid in uids or name[:-4] not in data:
                raise ValueError(f"Invalid SDK script UID: {name}")
            uids.add(uid)
    return data


def audit(folder: Path, expected: dict[str, str]) -> None:
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError("Existing addon is not a regular directory.")
    found = {}
    for parent, directories, files in os.walk(folder, followlinks=False):
        for name in directories + files:
            if (Path(parent) / name).is_symlink():
                raise ValueError("Existing addon contains a symlink.")
        for name in files:
            path = Path(parent) / name
            if not path.is_file():
                raise ValueError("Existing addon contains a special file.")
            found[path.relative_to(folder).as_posix()] = sha(path.read_bytes())
    if found != expected:
        raise ValueError("Existing addon differs from beta.67; refusing to overwrite it.")


def prepare(local: Path | None) -> None:
    host = host_key()
    data = read_archive(local)
    hashes = {name: sha(content) for name, content in sorted(data.items())}
    record = {
        "schema": 2,
        "name": "Pocket Fidget",
        "entry": "src/PocketFidget.gogo",
        "engine": {"platform": host, "version": ENGINE_VERSION, "sha256": ENGINES[host]},
        "sdk": {"tag": TAG, "sha256": SDK_SHA, "layout": "addons/estragon",
                "source": "github", "url": URL, "files": hashes},
    }
    lock = ROOT / "estragon.ide.json"
    addon = ROOT / "addons" / "estragon"
    if lock.is_symlink() or addon.parent.is_symlink() or addon.is_symlink():
        raise ValueError("Refusing to use symlinked SDK or lock paths.")
    if lock.exists():
        existing = json.loads(lock.read_text(encoding="utf-8"))
        project_id = existing.get("project_id", "")
        if not re.fullmatch(r"[0-9a-f]{24}", project_id):
            raise ValueError("Existing project ID is invalid.")
        # The IDE may have added project settings after setup. Do not reset them.
        if any(existing.get(key) != value for key, value in record.items()):
            raise ValueError("Existing project lock differs; use the IDE's Change versions flow.")
    else:
        record["project_id"] = secrets.token_hex(12)
    if addon.parent.exists() and set(addon.parent.iterdir()) - {addon}:
        raise ValueError("Another addon or file is present; refusing to modify it.")
    if addon.exists():
        audit(addon, hashes)
    else:
        addon.parent.mkdir(exist_ok=True)
        with tempfile.TemporaryDirectory(prefix=".estragon-setup-", dir=ROOT) as temp:
            stage = Path(temp) / "estragon"
            stage.mkdir()
            for name, content in data.items():
                path = stage / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(content)
            audit(stage, hashes)
            stage.rename(addon)
    if not lock.exists():
        with tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=ROOT,
                                         prefix=".estragon-setup-", delete=False) as stream:
            temporary = Path(stream.name)
            json.dump(record, stream, indent=2)
            stream.write("\n")
        try:
            # Publish without replacing another process's lock.
            os.link(temporary, lock)
        finally:
            temporary.unlink(missing_ok=True)
    print(f"Pocket Fidget ready: {TAG}, {ENGINE_VERSION}, {host}.")
    print("Open this folder in Estragon IDE, then Build and Run.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zip", type=Path, help="Use a locally downloaded official beta.67 ZIP.")
    args = parser.parse_args()
    try:
        prepare(args.zip)
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        parser.exit(1, f"Setup failed: {error}\n")
