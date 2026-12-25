-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The two ROMs in the board's SRAM, for the picture, the CPU and the loader.
--
--   words 0x0000 to 0x7FFF  program ROM, 64 KB
--   words 0x8000 to 0xFFFF  tile ROM, 64 KB
--
-- An even byte is in bits 7 to 0 of its word. Each user asks with a pulse of
-- one clock and its address, and asks again only after its answer. The picture
-- goes first. One access runs at a time, so an answer belongs to the last
-- request that started. The CPU waits for one access of the picture at most,
-- which leaves it more than half of its cycle to spare.

library ieee;
use ieee.std_logic_1164.all;

entity tetris_memory is
   port (
      i_clk       : in  std_logic;

      i_tile_req  : in  std_logic;
      i_tile_addr : in  std_logic_vector(14 downto 0);
      o_tile_done : out std_logic := '0';

      i_prog_req  : in  std_logic;
      i_prog_addr : in  std_logic_vector(15 downto 0);
      o_prog_data : out std_logic_vector(7 downto 0) := (others => '0');

      i_load_we   : in  std_logic;
      i_load_addr : in  std_logic_vector(16 downto 0);
      i_load_data : in  std_logic_vector(7 downto 0);
      o_load_busy : out std_logic;

      -- the word of the last read, for the picture
      o_data      : out std_logic_vector(15 downto 0) := (others => '0');

      sram_ready  : in  std_logic;
      sram_req    : out std_logic;
      sram_we     : out std_logic;
      sram_addr   : out std_logic_vector(20 downto 0);
      sram_be     : out std_logic_vector(1 downto 0);
      sram_din    : out std_logic_vector(15 downto 0);
      sram_done   : in  std_logic;
      sram_dout   : in  std_logic_vector(15 downto 0)
   );
end entity;

architecture rtl of tetris_memory is

   type owner_t is (TILE, PROG, LOAD);

   signal tile_wait : std_logic := '0';
   signal prog_wait : std_logic := '0';
   signal load_wait : std_logic := '0';

   signal owner     : owner_t := TILE;
   signal busy      : std_logic := '0';
   signal req       : std_logic := '0';
   signal we        : std_logic := '0';
   signal addr      : std_logic_vector(15 downto 0) := (others => '0');
   signal be        : std_logic_vector(1 downto 0) := "00";
   signal odd       : std_logic := '0';

begin

   sram_req    <= req;
   sram_we     <= we;
   sram_addr   <= "00000" & addr;
   sram_be     <= be;
   sram_din    <= i_load_data & i_load_data;
   o_load_busy <= load_wait or i_load_we;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         o_tile_done <= '0';

         if req = '1' and sram_ready = '1' then
            req <= '0';
         end if;

         if busy = '0' then
            if tile_wait = '1' then
               tile_wait <= '0';
               owner     <= TILE;
               addr      <= '1' & i_tile_addr;
               we        <= '0';
               req       <= '1';
               busy      <= '1';
            elsif prog_wait = '1' then
               prog_wait <= '0';
               owner     <= PROG;
               addr      <= '0' & i_prog_addr(15 downto 1);
               odd       <= i_prog_addr(0);
               we        <= '0';
               req       <= '1';
               busy      <= '1';
            elsif load_wait = '1' then
               owner     <= LOAD;
               addr      <= i_load_addr(16 downto 1);
               be        <= i_load_addr(0) & not i_load_addr(0);
               we        <= '1';
               req       <= '1';
               busy      <= '1';
            end if;
         elsif sram_done = '1' then
            busy <= '0';
            case owner is
               when TILE =>
                  o_data      <= sram_dout;
                  o_tile_done <= '1';
               when PROG =>
                  if odd = '1' then
                     o_prog_data <= sram_dout(15 downto 8);
                  else
                     o_prog_data <= sram_dout(7 downto 0);
                  end if;
               when LOAD =>
                  load_wait <= '0';
            end case;
         end if;

         if i_tile_req = '1' then
            tile_wait <= '1';
         end if;
         if i_prog_req = '1' then
            prog_wait <= '1';
         end if;
         if i_load_we = '1' then
            load_wait <= '1';
         end if;
      end if;
   end process;

end architecture;
