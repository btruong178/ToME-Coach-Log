#!/usr/bin/env python3
"""Discover and run standalone Lua tests from the tests directory."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
TESTS = ROOT / "tests"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lua", default="luajit",
                        help="Lua executable to use (default: luajit).")
    args = parser.parse_args()

    interpreter = shutil.which(args.lua)
    if not interpreter:
        parser.error(f"Lua executable not found: {args.lua}")

    # Discover tests recursively so adding a new test needs no script edits.
    tests = sorted(path for path in TESTS.rglob("test_*.lua") if path.is_file())
    if not tests:
        print("No test_*.lua files found in tests/.", file=sys.stderr)
        return 1

    failed = []
    for test in tests:
        name = test.relative_to(ROOT).as_posix()
        print(f"Running {name}", flush=True)
        # Each test starts a fresh Lua process and uses repository-root paths.
        result = subprocess.run([interpreter, str(test)], cwd=ROOT)
        if result.returncode != 0:
            failed.append(name)
            print(f"FAIL: {name} (exit {result.returncode})", flush=True)
        else:
            print(f"PASS: {name}", flush=True)

    print(f"\n{len(tests) - len(failed)}/{len(tests)} test files passed.")
    if failed:
        print("Failed tests:", *failed, sep="\n  ")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
