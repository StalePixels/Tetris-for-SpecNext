# Tetris for SpecNext

An Atari Tetris arcade core for the ZX Spectrum Next. One source tree builds it for all three boards.

| Board | FPGA | Toolchain | Bitstream |
|---|---|---|---|
| KS1 (Issue 2) | `xc6slx16` | Xilinx ISE 14.7 | `core.bit` |
| KS2 (Issue 4) | `xc7a15tcsg324-1` | Vivado 2022.2 | `core2.bit` |
| KS3 (Issue 5) | `xc7a35tcsg324-2` | Vivado 2022.2 | `core3.bit` |

The core is Atari's Tetris board of 1988: a 6502 at 1.79 MHz, the tile map, the slapstic bank chip, two POKEYs for the sound and the controls, and the memory for the settings. It runs at the game's own 59.9 Hz. Two players can play at the same time.

**[The core's page](https://www.stalepixels.com/fpga/tetris/)** has the controls and how to set it up. On a Next with [SPUN](https://spun.nextbestnetwork.com/catalogue/vuuhi8):

```
.spun get vuuhi8
```

There is no game in the core. You make a game file from your own ROMs, with the [NCR Maker](https://www.stalepixels.com/fpga/ncrmaker/) in your browser, and the core loads it when it starts. The template is for MAME's `atetris` set.

The core runs on the shell of the StalePixels FPGA Framework, which gives it VGA, HDMI with sound, the pads, the keyboards and the menu.

## Picture

The game is 336 pixels wide and 240 high, for a normal landscape monitor.

On HDMI it fills a 720 x 480 picture at 59.9 Hz. Each line of the game is two lines there, and each pixel two or three pixels wide.

On VGA the Next's `scandoubler` setting picks the line rate:

| `scandoubler` | Line rate | For |
|---|---|---|
| on | 31.4 kHz | a VGA monitor |
| off | 15.7 kHz | a 15 kHz RGB monitor or television |

## Install

1. Make the folder `/machines/tetris/` on the Next's SD card.
2. Copy the contents of `core/build/out/` into it: `core.bit`, `core2.bit` and `core3.bit`, `core.cfg`, `shell.cfg` and `NOTICES.TXT`.
3. Make the game file and copy it into the same folder.
4. Start the core from the Next's core menu. It loads `TETRIS.NCR`, which the line `game=` in `core.cfg` names. Edit that line to start with another file. The game loads in less than a second.
5. To load a game file by hand, press DRIVE for the menu, and choose Games.

If the menu shows `CRC error` for the game file, run `.defrag` on that file.

## Make the game file

Use the [NCR Maker](https://www.stalepixels.com/fpga/ncrmaker/): choose Tetris, open your ROM files or a zip of them, and save `TETRIS.NCR`. It runs in your browser, uploads nothing, and checks each ROM. The [file format](https://www.stalepixels.com/fpga/ncr/) is documented too.

The framework's own tool makes the same file. `games/tetris.ini` lists the ROM files with their sizes and CRC-32s.

1. Copy it into a folder with your ROM files.
2. From the top of the repository, run the framework's tool on it:

```
python3 framework/tools/shelltool.py ncr <folder>/tetris.ini TETRIS.NCR
```

The tool does not check the CRC-32s.

## Controls

| | Player 1 | Player 2 |
|---|---|---|
| Pad | left | right |
| Move and drop, on the pad | left, right, down | left, right, down |
| Turn and start, on the pad | B, C or Start | B, C or Start |
| Move and drop, on the keyboard | arrow keys | `D`, `G`, `F` |
| Turn and start, on the keyboard | Space or `1` | `A` or `2` |

A on either pad, or `5`, puts in a coin. With a one-button joystick use the keyboard for the coin.

The cabinet has one input for turn and start, so every turn button also starts a game. The second player can join while the first one plays. Both keyboards work, the Next's own and PS/2.

- DRIVE opens and closes the menu, with Games, DIP switches, Reset core and Exit to Next.
- A short press of RESET restarts the game. Hold RESET for a second and release it to go back to the Next.

## High scores and settings

The board keeps its high scores, its settings and its coin and game counts in an EEPROM. The core has that memory, but nothing saves it to the SD card. It lasts through RESET, Reset core and loading the game again. It is empty when the core starts, so after you switch off or go back to the Next these are gone:

- the high scores
- the settings you made on the test screens
- the counts

The game sees an empty EEPROM and fills it with its own defaults, with no message and no key to press: medium difficulty, music in the attract mode, and one coin a game.

To change the settings, set the DIP switch Service to On. The game restarts on its test screens. Player 1's button goes to the next screen, and the options for the game and the coins are two of them. There, player 1's left and right pick an option, player 2's left and right change it, and player 1's button saves. Set Service back to Off to play.

## DIP switches

| Switch | Choices |
|---|---|
| Service | Off, On. The board's test screens |

The board's other switches are not in the menu. Freeze and Freeze step stop the picture for a repair. The last two are spares.

## Sound

Both POKEYs have their four channels with all of their modes. The core adds up the volumes of the eight channels in a straight line, as MAME does for this game. In a real POKEY loud channels squeeze each other a little. A high-pass filter at 8 Hz takes the place of the capacitor before the board's amplifier.

The POKEYs have no keyboard, serial port, paddle timing, two-tone mode or interrupt here, because the board does not use them.

## Build

Get the source with its submodules:

```
git clone --recurse-submodules https://github.com/StalePixels/Tetris-for-SpecNext.git
```

Run these from the top of the repository, the ones for a board with its vendor tool's environment loaded:

```
python3 framework/tools/shelltool.py prepare core
python3 tools/notices.py
xtclsh framework/shell/boards/issue2/build.tcl core
vivado -mode batch -source framework/shell/boards/issue4/build.tcl -tclargs core
vivado -mode batch -source framework/shell/boards/issue5/build.tcl -tclargs core
```

`core/build/out/` then has everything for the SD card but the game file. A build that misses timing ends with an error.

The tools give warnings for these and they stay:

- inputs of `core_top` that the shell gives every core and this one does not read: `keyb_col`, `nmi_press`, `settings`, and the up and upper bits of the joysticks
- in the T65: the parts for the 65C816 and its spare outputs, and registers for signals that this core holds still
- in the shell's SRAM port: the top address bits, because the two ROMs are in the first 128 KB

The framework's README has the shell's own.

### Simulation

`sim/run.py` runs `core_top` with a game file and writes frames as PNG and the sound as WAV. It needs GHDL and Verilator. The OSS CAD Suite has both.

```
sim/run.py TETRIS.NCR out 1100 200:a=1 208:a=0 270:start=1 278:start=0 420:start=1 428:start=0 shot:150 shot:1099
```

That puts in a coin at frame 200, presses the button for the difficulty screen and again to choose, and writes two frames. `sim/tb.cpp` lists the options.

## Source

| Folder | Contents |
|---|---|
| `core/` | `core.ini`, the build description with the video timing and the source list |
| `rtl/` | The core. `core_top.vhd` is its top, and `tetris_board.vhd` the arcade board with its memory map |
| `games/` | The template for the game file |
| `sim/` | The simulation |
| `third_party/t65/` | Submodule with the T65, the 6502, never edited here |
| `art/` | The core's picture in the Next's core menu, and the script that draws it (it needs Pillow) |
| `spun/` | The script that makes the package for SPUN, the Next's package manager, and its README |
| `tools/` | The script that adds the 6502's notice to `NOTICES.TXT` |
| `framework/` | Submodule with the shell, never edited here |

`tetris_raster.vhd` has the timing of the picture and of the CPU. `tetris_memory.vhd` shares the board's SRAM, which holds both ROMs, between the picture, the CPU and the loader. The RAM, the palette and the EEPROM are in block RAM. `tetris_slapstic.vhd` is the bank chip and `tetris_pokey.vhd` a POKEY.

`tetris_loader.vhd` says how a game file is laid out. It starts the game only when the whole file came in order, so the core stays black after a file that is broken or for another core.

## Licence

MPL-2.0, as the shell. See `LICENSE`.

The T65, the 6502 of this core, is by Daniel Wallner, Mike Johnson, Wolfgang Scherr and Morten Leikvoll. It comes from [mist-devel/T65](https://github.com/mist-devel/T65), a submodule in `third_party/t65/`. Each T65 file has the licence at its top: BSD 3-clause. A release of a bitstream carries the notice too, and `tools/notices.py` adds it to `NOTICES.TXT`.

The hardware facts come from MAME's `atetris` driver, by Zsolt Vasvari and Aaron Giles, and its `slapstic` and `pokey` devices. No code from it is here.
