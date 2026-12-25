-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The picture: one tile map of 64 x 32 tiles, of which the top left 42 x 30
-- show. There are no sprites and no scrolling.
--
-- A tile has two bytes in the playfield RAM: the low 8 bits of its number,
-- then its colour in bits 7 to 4 and the top 3 bits of the number. Its picture
-- is 8 x 8 pixels of 4 bits, 32 bytes in the tile ROM, the left pixel of each
-- byte in the high half. Colour and pixel together are the palette's address.
-- A palette entry is 3 bits of red, 3 of green and 2 of blue.
--
-- Both words of a tile's line come from the SRAM within the first pixel or two
-- of the eight that there are, so nothing waits for them.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_video is
   port (
      i_clk       : in  std_logic;
      i_ce_pix    : in  std_logic;
      i_show      : in  std_logic;           -- 0: black

      i_col       : in  unsigned(5 downto 0);
      i_sub       : in  unsigned(2 downto 0);
      i_last      : in  std_logic;
      i_row       : in  unsigned(7 downto 0);
      i_hsync     : in  std_logic;
      i_vsync     : in  std_logic;
      i_hblank    : in  std_logic;
      i_vblank    : in  std_logic;

      -- playfield RAM and palette, each with its data a clock later
      o_map_addr  : out std_logic_vector(11 downto 0);
      i_map_data  : in  std_logic_vector(7 downto 0);
      o_pal_addr  : out std_logic_vector(7 downto 0);
      i_pal_data  : in  std_logic_vector(7 downto 0);

      -- the tile ROM, as 16-bit words with the even byte in bits 7 to 0
      o_tile_req  : out std_logic := '0';    -- one clock
      o_tile_addr : out std_logic_vector(14 downto 0) := (others => '0');
      i_tile_done : in  std_logic;
      i_tile_data : in  std_logic_vector(15 downto 0);

      o_r         : out std_logic_vector(7 downto 0) := (others => '0');
      o_g         : out std_logic_vector(7 downto 0) := (others => '0');
      o_b         : out std_logic_vector(7 downto 0) := (others => '0');
      o_hsync     : out std_logic := '0';
      o_vsync     : out std_logic := '0';
      o_hblank    : out std_logic := '1';
      o_vblank    : out std_logic := '1'
   );
end entity;

architecture rtl of tetris_video is

   signal step      : unsigned(2 downto 0) := (others => '0');
   signal code_low  : std_logic_vector(7 downto 0) := (others => '0');
   signal colour    : std_logic_vector(3 downto 0) := (others => '0');
   signal second    : std_logic := '0';
   signal pixels    : std_logic_vector(31 downto 0) := (others => '0');

   signal shift     : std_logic_vector(31 downto 0) := (others => '0');
   signal colour_q  : std_logic_vector(3 downto 0) := (others => '0');

begin

   o_map_addr <= std_logic_vector(i_row(7 downto 3)) & std_logic_vector(i_col) & step(0);

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         o_tile_req <= '0';

         -- the clocks of the first pixel, then 7 until the next tile
         if i_ce_pix = '1' then
            if i_last = '1' then
               step <= (others => '0');
            end if;
         elsif step /= 7 then
            step <= step + 1;
         end if;

         if i_sub = 0 then
            if step = 1 then
               code_low <= i_map_data;
            elsif step = 2 then
               colour      <= i_map_data(7 downto 4);
               second      <= '0';
               o_tile_req  <= '1';
               o_tile_addr <= i_map_data(2 downto 0) & code_low &
                              std_logic_vector(i_row(2 downto 0)) & '0';
            end if;
         end if;

         if i_tile_done = '1' then
            pixels <= pixels(15 downto 0) & i_tile_data(7 downto 0) & i_tile_data(15 downto 8);
            if second = '0' then
               second         <= '1';
               o_tile_req     <= '1';
               o_tile_addr(0) <= '1';
            end if;
         end if;
      end if;
   end process;

   o_pal_addr <= colour_q & shift(31 downto 28);

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         if i_ce_pix = '1' then
            if i_last = '1' then
               shift    <= pixels;
               colour_q <= colour;
            else
               shift <= shift(27 downto 0) & "0000";
            end if;

            o_hsync  <= i_hsync;
            o_vsync  <= i_vsync;
            o_hblank <= i_hblank;
            o_vblank <= i_vblank;
            if i_show = '1' and i_hblank = '0' and i_vblank = '0' then
               o_r <= i_pal_data(7 downto 5) & i_pal_data(7 downto 5) & i_pal_data(7 downto 6);
               o_g <= i_pal_data(4 downto 2) & i_pal_data(4 downto 2) & i_pal_data(4 downto 3);
               o_b <= i_pal_data(1 downto 0) & i_pal_data(1 downto 0) &
                      i_pal_data(1 downto 0) & i_pal_data(1 downto 0);
            else
               o_r <= (others => '0');
               o_g <= (others => '0');
               o_b <= (others => '0');
            end if;
         end if;
      end if;
   end process;

end architecture;
