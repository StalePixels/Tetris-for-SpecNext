#!/usr/bin/env python3
# Tetris for SpecNext
# SPDX-License-Identifier: MPL-2.0
"""Runs the core in simulation with a game file.

usage: run.py <game.ncr> <out folder> <frames> [option ...]

tb.cpp lists the options. The frames asked for with shot:<frame> become PNG
files in the out folder, 720 x 480 as HDMI shows them, those with raw:<frame>
336 x 240, and the sound sound.wav. It needs GHDL with its synthesis, and
Verilator, on the PATH: the
OSS CAD Suite has both. GHDL turns the core into Verilog, and Verilator makes
a program of it. sim/build/ keeps that until a source file changes.
Several runs at once work when the program is there already: do a run of 0
frames first.
"""

import hashlib
import pathlib
import shutil
import struct
import subprocess
import sys
import wave
import zlib

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parent
CORE = REPO / "core"
BUILD = HERE / "build"
VHDL = ["--std=93c", "-fexplicit", "-fsynopsys"]


def build():
    subprocess.run([sys.executable, REPO / "framework/tools/shelltool.py", "prepare", CORE],
                   check=True, stdout=subprocess.DEVNULL)
    files = [CORE / "build/gen/core_build_pkg.vhd"]
    files += [(CORE / line).resolve()
              for line in (CORE / "build/gen/sources.txt").read_text().splitlines()]
    program = BUILD / "tb"
    stamp = BUILD / "sources.sha256"
    now = hashlib.sha256(b"".join(f.read_bytes() for f in [*files, HERE / "tb.cpp"])).hexdigest()
    if program.is_file() and stamp.is_file() and stamp.read_text() == now:
        return program
    if BUILD.is_dir():
        shutil.rmtree(BUILD)
    BUILD.mkdir()
    subprocess.run(["ghdl", "-a", *VHDL, *files], cwd=BUILD, check=True)
    verilog = subprocess.run(["ghdl", "synth", *VHDL, "--latches", "--out=verilog", "core_top"],
                             cwd=BUILD, check=True, stdout=subprocess.PIPE).stdout
    (BUILD / "core_top.v").write_bytes(verilog)
    subprocess.run(["verilator", "--cc", "--exe", "--build", "-O3", "-CFLAGS", "-O2", "-Wno-fatal",
                    "-Wno-lint", "--default-language", "1364-2005", "--x-initial", "0", "--top-module", "core_top", "--Mdir", "obj",
                    "-o", program, "core_top.v", HERE / "tb.cpp"],
                   cwd=BUILD, check=True, stdout=subprocess.DEVNULL)
    stamp.write_text(now)
    return program


def png(ppm):
    head, size, _, pixels = ppm.read_bytes().split(b"\n", 3)
    width, height = map(int, size.split())
    rows = b"".join(b"\0" + pixels[y * width * 3:(y + 1) * width * 3] for y in range(height))

    def chunk(kind, data):
        return (struct.pack(">I", len(data)) + kind + data
                + struct.pack(">I", zlib.crc32(kind + data)))

    ppm.with_suffix(".png").write_bytes(
        b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
        + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b""))
    ppm.unlink()


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    out = pathlib.Path(sys.argv[2])
    out.mkdir(parents=True, exist_ok=True)
    subprocess.run([build(), sys.argv[1], out, *sys.argv[3:]], check=True)
    for ppm in sorted(out.glob("*.ppm")):
        png(ppm)
    raw = out / "sound.raw"
    with wave.open(str(out / "sound.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(50435)
        f.writeframes(raw.read_bytes())
    raw.unlink()


if __name__ == "__main__":
    main()
