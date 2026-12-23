#!/usr/bin/env python3
"""Build the .teaa archive (ZIP with init.lua at its root)."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
root = Path(__file__).resolve().parent
source = root / "tome-coach-log"
dest = root / "tome-coach-log.teaa"
with ZipFile(dest, "w", ZIP_DEFLATED) as archive:
    for path in sorted(source.rglob("*.lua")):
        archive.write(path, path.relative_to(source).as_posix())
print(dest)
