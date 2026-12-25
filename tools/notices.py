#!/usr/bin/env python3
# Tetris for SpecNext
# SPDX-License-Identifier: MPL-2.0
"""Adds the notice of the 6502 to the NOTICES.TXT that shelltool.py prepare
wrote. The T65's licence asks for it in what goes with a bitstream.

usage: notices.py [core folder]    (core/ of this repository without it)
"""

import pathlib
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
RULE = "\n" + "-" * 72 + "\n"
TITLE = "T65, the 6502 of this core"


def main():
    core = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else REPO / "core"
    out = core / "build/out/NOTICES.TXT"
    text = out.read_text()
    if TITLE in text:
        return
    lines = (REPO / "third_party/t65/T65.vhd").read_text().splitlines()
    first = next(i for i, line in enumerate(lines) if "Copyright" in line)
    last = next(i for i, line in enumerate(lines) if "POSSIBILITY OF SUCH DAMAGE" in line)
    notice = "\n".join(line[2:].strip() for line in lines[first:last + 1])
    out.write_text(text.rstrip("\n") + "\n" + RULE + TITLE + "\n\n" + notice + "\n")


if __name__ == "__main__":
    main()
