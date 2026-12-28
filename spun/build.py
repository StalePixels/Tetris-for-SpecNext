#!/usr/bin/env python3
# Tetris for SpecNext
# SPDX-License-Identifier: MPL-2.0
"""Makes the SPUN package, build/spun/tetris-<version>.zip.

spun/build.py <version> [<core folder>]

<version> is the one that SPUN shows. <core folder> has the files for
/machines/tetris, and is core/build/out unless another is given.

SPUN puts tetris.core/ in /machines/tetris/. README.TXT stays in the install
directory.
"""
import pathlib
import sys
import zipfile

HERE = pathlib.Path(__file__).resolve().parent
TOP = HERE.parent
CORE_FILES = ("core.bit", "core2.bit", "core3.bit", "core.cfg", "shell.cfg", "NOTICES.TXT",
              "core.nxi")
LIMIT = 4 * 1024 * 1024         # of a package on SPUN

if len(sys.argv) < 2:
    sys.exit(__doc__)
core = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else TOP / "core" / "build" / "out"
files = {f"tetris.core/{name}": core / name for name in CORE_FILES}
files["README.TXT"] = HERE / "README.TXT"
missing = [str(path) for path in files.values() if not path.is_file()]
if missing:
    sys.exit("spun/build.py: missing " + ", ".join(missing))
if not files["README.TXT"].read_text().isascii():
    sys.exit("spun/build.py: README.TXT must be plain ASCII")

out = TOP / "build" / "spun" / f"tetris-{sys.argv[1]}.zip"
out.parent.mkdir(parents=True, exist_ok=True)
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as package:
    for name, path in files.items():
        info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
        info.compress_type = zipfile.ZIP_DEFLATED
        info.external_attr = 0o644 << 16
        package.writestr(info, path.read_bytes())
if out.stat().st_size > LIMIT:
    sys.exit(f"spun/build.py: {out.name} is larger than 4 MB")
print(out)
