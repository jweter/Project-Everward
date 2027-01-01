#!/usr/bin/env python3
"""Stage the pinned Voxel Tools GDExtension in a Godot project, without modifying the engine."""
import argparse
import hashlib
from pathlib import Path, PurePosixPath
import shutil
import tempfile
import urllib.request
import zipfile

URL = "https://github.com/Zylann/godot_voxel/releases/download/v1.7x/GodotVoxelExtension.zip"
SHA256 = "600737572a5e25541ba6f503e842a3717ba19afafa5474510a6ceff995a1d2d8"
PREFIX = ("addons", "zylann.voxel")


def install(project, archive):
    project = Path(project).resolve()
    if not (project / "project.godot").is_file():
        raise ValueError("Expected a Godot project")
    target = project.joinpath(*PREFIX)
    if target.exists():
        raise FileExistsError(f"Refusing to overwrite {target}; use a clean project")
    with Path(archive).open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != SHA256:
            raise ValueError("Voxel archive SHA256 mismatch")
    with tempfile.TemporaryDirectory(dir=project) as tmp, zipfile.ZipFile(archive) as source:
        stage = Path(tmp)
        for item in source.infolist():
            name = PurePosixPath(item.filename)
            if name.parts[:2] != PREFIX or ".." in name.parts or "\\" in item.filename or ":" in item.filename:
                raise ValueError(f"Unexpected archive path: {item.filename}")
            dest = stage.joinpath(*name.parts)
            if item.is_dir():
                dest.mkdir(parents=True, exist_ok=True)
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                with source.open(item) as src, dest.open("xb") as out:
                    shutil.copyfileobj(src, out)
        staged = stage.joinpath(*PREFIX)
        if not (staged / "voxel.gdextension").is_file():
            raise ValueError("Missing voxel extension descriptor")
        target.parent.mkdir(exist_ok=True)
        staged.rename(target)
    return target


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--archive", type=Path, help="Use an existing verified release archive")
    args = parser.parse_args()
    if args.archive:
        print(install(args.project, args.archive))
    else:
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / "voxel.zip"
            with urllib.request.urlopen(URL, timeout=60) as response, archive.open("wb") as out:
                shutil.copyfileobj(response, out)
            print(install(args.project, archive))


if __name__ == "__main__":
    main()
