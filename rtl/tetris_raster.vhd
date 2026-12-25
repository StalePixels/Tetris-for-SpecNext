-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The timing of the picture and of the CPU, and nothing of the game.
--
-- A frame is 262 lines of 455 pixels, with a pixel every 8 clocks. The visible
-- part is 336 x 240, all of it the game's. core/core.ini has the same numbers
-- for the shell.
--
-- The CPU has 114 of its clocks in each line, as on the board, so a line and
-- the program keep in step whatever the clock rate is.
--
-- A tile is read while the 8 pixels before it show. o_col counts the tiles
-- that way: tile 0 is read in the last 8 pixels of the line before.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_raster is
   port (
      i_clk        : in  std_logic;
      o_ce_pix     : out std_logic := '0';   -- the last clock of a pixel
      o_ce_cpu     : out std_logic := '0';

      -- one clock at the start of a line, with its number
      o_line_start : out std_logic := '0';
      o_line       : out unsigned(8 downto 0);

      -- the tile that is read, the pixel of the 8 before it, and its line.
      -- o_last is 1 for the pixel before the next tile's turn.
      o_col        : out unsigned(5 downto 0);
      o_sub        : out unsigned(2 downto 0);
      o_last       : out std_logic;
      o_row        : out unsigned(7 downto 0);

      o_hsync      : out std_logic;
      o_vsync      : out std_logic;
      o_hblank     : out std_logic;
      o_vblank     : out std_logic
   );
end entity;

architecture rtl of tetris_raster is

   constant H_TOTAL   : natural := 455;
   constant H_VISIBLE : natural := 336;
   constant H_SYNC    : natural := 359;
   constant H_SYNC_TO : natural := 399;
   constant V_TOTAL   : natural := 262;
   constant V_VISIBLE : natural := 240;
   constant V_SYNC    : natural := 245;
   constant V_SYNC_TO : natural := 248;

   -- 114 clocks of the CPU in 455 x 8 of i_clk
   constant CPU_NUM   : natural := 57;
   constant CPU_DEN   : natural := 1820;

   signal phase   : unsigned(2 downto 0) := (others => '0');
   signal h       : unsigned(8 downto 0) := (others => '0');
   signal v       : unsigned(8 downto 0) := (others => '0');
   signal t       : unsigned(8 downto 0) := to_unsigned(8, 9);
   signal row     : unsigned(7 downto 0) := (others => '0');
   signal cpu_acc : unsigned(10 downto 0) := (others => '0');

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         phase        <= phase + 1;
         o_line_start <= '0';
         if phase = 6 then
            o_ce_pix <= '1';
         else
            o_ce_pix <= '0';
         end if;

         if phase = 7 then
            t <= t + 1;
            if h = H_TOTAL - 9 then
               t <= (others => '0');
               -- the line after the last one is line 0
               if v = V_TOTAL - 1 then
                  row <= (others => '0');
               else
                  row <= v(7 downto 0) + 1;
               end if;
            end if;
            if h = H_TOTAL - 1 then
               h            <= (others => '0');
               o_line_start <= '1';
               if v = V_TOTAL - 1 then
                  v <= (others => '0');
               else
                  v <= v + 1;
               end if;
            else
               h <= h + 1;
            end if;
         end if;

         if cpu_acc >= CPU_DEN - CPU_NUM then
            cpu_acc  <= cpu_acc - (CPU_DEN - CPU_NUM);
            o_ce_cpu <= '1';
         else
            cpu_acc  <= cpu_acc + CPU_NUM;
            o_ce_cpu <= '0';
         end if;
      end if;
   end process;

   o_line   <= v;
   o_col    <= t(8 downto 3);
   o_sub    <= t(2 downto 0);
   o_last   <= '1' when t(2 downto 0) = 7 or h = H_TOTAL - 9 else '0';
   o_row    <= row;

   o_hsync  <= '1' when h >= H_SYNC and h < H_SYNC_TO else '0';
   o_vsync  <= '1' when v >= V_SYNC and v < V_SYNC_TO else '0';
   o_hblank <= '1' when h >= H_VISIBLE else '0';
   o_vblank <= '1' when v >= V_VISIBLE else '0';

end architecture;
