TETRIS FOR THE ZX SPECTRUM NEXT

Atari's Tetris arcade board of 1988, for KS1, KS2 and KS3. Two can play at the same time. There is no game in it. You make a game file from your own ROMs.

1. MAKE THE GAME FILE

On a computer, open www.stalepixels.com/fpga/ncrmaker and choose Tetris. Open your ROMs, which are MAME's "atetris" set, and save TETRIS.NCR. Copy it to /machines/tetris on the SD card.

2. START THE CORE

SPUN puts the core in /machines/tetris. Hold C during a hard reset. Choose a free slot, press SPACE, choose Tetris and press ENTER. Then press ENTER on the slot to start it.

The game loads by itself.

If the menu shows CRC error, run .defrag on TETRIS.NCR.

3. CONTROLS

Player 1: left pad, or the arrow keys, to move and drop
B, C or Start, or SPACE or 1: turn, and start

Player 2: right pad, or D, G and F, to move and drop
B, C or Start, or A or 2: turn, and start

A on either pad, or 5: coin

DRIVE opens the menu, and DRIVE again closes it. Games loads a game file. DIP switches has Service, which shows the board's test screens. The game's difficulty, music and coins are there.
RESET: a short press restarts the game. Hold it for a second and release it to go back to the Next.

High scores and settings are gone when you leave the core.

MORE

www.stalepixels.com/fpga/tetris

SOURCE AND LICENCES

https://github.com/StalePixels/Tetris-for-SpecNext

The core is MPL version 2.0. NOTICES.TXT in /machines/tetris names everyone.
