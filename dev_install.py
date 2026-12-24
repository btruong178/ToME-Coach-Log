#!/usr/bin/env python3
"""Package Coach Log and install it into a marked, isolated ToME 1.7.6 copy."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import NamedTemporaryFile
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parent
MARKER = "ToME Coach Log development installation 1.7.6"
ARCHIVE = "tome-coach-log.teaa"


def install(game_dir: Path) -> Path:
    game_dir = game_dir.resolve(strict=True)
    marker = game_dir / ".coach-log-dev-install"
    if not marker.is_file() or marker.read_text(encoding="utf-8").strip() != MARKER:
        raise ValueError("Refusing to install: choose a dedicated, marked development copy.")
    if not (game_dir / "game" / "engines" / "te4-1.7.6.teae").is_file():
        raise ValueError("The development installation must contain T-Engine 1.7.6.")
    if not (game_dir / "t-engine.exe").is_file():
        raise ValueError("The development installation is missing t-engine.exe.")
    addons = game_dir / "game" / "addons"
    if not addons.is_dir() or addons.resolve() != addons:
        raise ValueError("Expected a separate, non-linked game/addons directory.")
    target = addons / ARCHIVE
    if target.is_symlink():
        raise ValueError("Refusing to replace a linked addon file.")

    subprocess.run([sys.executable, str(ROOT / "package_addon.py")], cwd=ROOT, check=True)
    package = ROOT / ARCHIVE
    with ZipFile(package) as archive:
        if "init.lua" not in archive.namelist() or archive.testzip() is not None:
            raise ValueError("The generated addon archive is invalid.")

    # Replace only Coach Log after packaging and copying complete successfully.
    with NamedTemporaryFile(dir=addons, suffix=".tmp", delete=False) as temporary:
        temp = Path(temporary.name)
    try:
        shutil.copyfile(package, temp)
        os.replace(temp, target)
    finally:
        temp.unlink(missing_ok=True)
    return target


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game-dir", type=Path, default=os.environ.get("TOME_DEV_INSTALL"),
                        help="Dedicated game directory (defaults to TOME_DEV_INSTALL).")
    args = parser.parse_args()
    if not args.game_dir:
        parser.error("Set TOME_DEV_INSTALL or supply --game-dir.")
    try:
        destination = install(Path(args.game_dir))
    except (OSError, ValueError, subprocess.CalledProcessError) as exc:
        parser.exit(1, f"Install failed: {exc}\n")
    print(f"Installed: {destination}")
    print("Restart the isolated development game to load the new package.")


if __name__ == "__main__":
    main()
