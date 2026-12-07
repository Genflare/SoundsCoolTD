"""Package the Sounds CoolTD source and an existing Windows release into one ZIP."""
from __future__ import annotations

import argparse
import shutil
import tempfile
from pathlib import Path, PurePosixPath
from zipfile import ZIP_DEFLATED, ZipFile


PROJECT = Path(__file__).resolve().parents[1]
FOLDER = "Sounds CoolTD"
SOURCE_DIRS = ("assets", "data", "docs", "scenes", "scripts", "tests", "tools")
SOURCE_FILES = (".gitattributes", ".gitignore", "README.md", "RUNBOOK.md", "export_presets.cfg", "project.godot")
SKIP_DIRS = {".git", ".godot", ".agents", ".codex", ".aws", "__pycache__", "build"}
SKIP_SUFFIXES = {".log", ".tmp", ".pyc", ".w3x", ".w3m", ".w3g"}
EXE_NAME = "Sounds CoolTD.exe"

START_HERE = """Sounds CoolTD
Inspired by wintermaulTD
Special thanks to Gorly

PLAY
Extract this whole archive, then run Windows/Sounds CoolTD.exe.

EDIT
In Godot 4.7.1, import Source/project.godot and press F5.
The project includes the maps, balance data, audio, per-tower model
scenes and animations, editable blueprints, tests, and export preset.

VERSION CONTROL
Use Source as your Git repository root.
See Source/docs/handoff.md for GitHub setup and repeatable packaging.
See Source/RUNBOOK.md for mechanics, economy, reconnect, and decisions.
"""


def source_files(project: Path):
    for name in SOURCE_FILES:
        path = project / name
        if not path.is_file():
            raise FileNotFoundError(path)
        yield path
    for name in SOURCE_DIRS:
        folder = project / name
        if not folder.is_dir():
            raise FileNotFoundError(folder)
        for path in sorted(folder.rglob("*")):
            if not path.is_file():
                continue
            relative = path.relative_to(project)
            if SKIP_DIRS.intersection(relative.parts) or path.suffix.lower() in SKIP_SUFFIXES:
                continue
            resolved = path.resolve()
            if not resolved.is_relative_to(project) or path.is_symlink():
                raise ValueError(f"Source link needs a regular project file: {relative}")
            yield path


def windows_files(release: ZipFile):
    seen = set()
    for entry in release.infolist():
        if entry.is_dir():
            continue
        path = PurePosixPath(entry.filename)
        if "\\" in entry.filename or path.is_absolute() or ".." in path.parts or ":" in entry.filename:
            raise ValueError(f"Unexpected path in the Windows ZIP: {entry.filename}")
        if SKIP_DIRS.intersection(path.parts) or path.suffix.lower() in SKIP_SUFFIXES:
            continue
        normalized = path.as_posix().casefold()
        if normalized in seen:
            raise ValueError(f"Duplicate Windows path: {entry.filename}")
        seen.add(normalized)
        yield entry, path
    if EXE_NAME.casefold() not in seen:
        raise ValueError(f"The Windows release must contain {EXE_NAME} at its root.")


def pack(project: Path, release_path: Path, output: Path) -> tuple[int, int]:
    if release_path.resolve() == output.resolve():
        raise ValueError("Choose a handoff output separate from the Windows ZIP.")
    output.parent.mkdir(parents=True, exist_ok=True)
    with ZipFile(release_path) as release:
        runtime = list(windows_files(release))
        source = list(source_files(project))
        with tempfile.NamedTemporaryFile(dir=output.parent, prefix="handoff-", suffix=".tmp", delete=False) as handle:
            temporary = Path(handle.name)
        try:
            with ZipFile(temporary, "w", compression=ZIP_DEFLATED, compresslevel=6) as archive:
                archive.writestr(f"{FOLDER}/START HERE.txt", START_HERE)
                for path in source:
                    name = path.relative_to(project).as_posix()
                    archive.write(path, f"{FOLDER}/Source/{name}")
                for entry, path in runtime:
                    with (
                        release.open(entry) as data,
                        archive.open(f"{FOLDER}/Windows/{path.as_posix()}", "w") as destination,
                    ):
                        shutil.copyfileobj(data, destination, length=1 << 20)
            temporary.replace(output)
        finally:
            temporary.unlink(missing_ok=True)
    return len(source), len(runtime)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--windows-zip", type=Path, default=PROJECT / "build/Sounds CoolTD Windows.zip")
    parser.add_argument("--output", type=Path, default=PROJECT / "build/Sounds CoolTD Full Handoff.zip")
    args = parser.parse_args()
    source_count, runtime_count = pack(PROJECT, args.windows_zip, args.output)
    print(f"{args.output.resolve()}: {source_count} source files and {runtime_count} Windows files.")


if __name__ == "__main__":
    main()
