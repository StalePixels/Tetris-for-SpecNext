-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The game file, from the shell's download port.
--
-- A game file has its ROMs in one block, ioctl_index 0, in this order:
--   0x00000 to 0x0FFFF  program: 45f
--   0x10000 to 0x1FFFF  tiles: 35a
-- games/ has the template. The shell then sends the DIP switches, one byte
-- with ioctl_index 254: bit 0 is the cabinet's test switch.
--
-- o_ready says that a whole game is there: every byte once and in order, no
-- more and no fewer, and then the DIP switches. The shell sends those only
-- when the file is good, so a load that stops half way, or is for another
-- core, leaves o_ready at 0, also after a reset of the core.
--
-- o_restart asks for a reset when a new setting differs from the old one.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tetris_loader is
   port (
      i_clk          : in  std_logic;

      ioctl_download : in  std_logic;
      ioctl_index    : in  std_logic_vector(7 downto 0);
      ioctl_addr     : in  std_logic_vector(26 downto 0);
      ioctl_dout     : in  std_logic_vector(7 downto 0);
      ioctl_wr       : in  std_logic;

      o_we           : out std_logic := '0';
      o_addr         : out std_logic_vector(16 downto 0) := (others => '0');
      o_data         : out std_logic_vector(7 downto 0) := (others => '0');

      o_test         : out std_logic;
      o_ready        : out std_logic;
      o_restart      : out std_logic
   );
end entity;

architecture rtl of tetris_loader is

   constant LAST      : natural := 16#1FFFF#;
   constant INDEX_ROM : std_logic_vector(7 downto 0) := x"00";
   constant INDEX_DIP : std_logic_vector(7 downto 0) := x"FE";

   signal addr     : unsigned(26 downto 0);
   signal expected : unsigned(17 downto 0) := (others => '0');
   signal whole    : std_logic := '0';
   signal ready    : std_logic := '0';
   signal restart  : std_logic := '0';
   signal test     : std_logic := '0';

begin

   addr      <= unsigned(ioctl_addr);
   o_test    <= test;
   o_ready   <= ready;
   o_restart <= restart;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         o_we <= '0';

         if ioctl_download = '0' then
            restart <= '0';
         end if;

         if ioctl_wr = '1' and ioctl_index = INDEX_ROM then
            ready  <= '0';
            whole  <= '0';
            -- the address and the data stay until the SRAM has the byte
            o_addr <= ioctl_addr(16 downto 0);
            o_data <= ioctl_dout;
            if addr <= LAST and (addr = 0 or (addr = expected and expected /= 0)) then
               expected <= addr(17 downto 0) + 1;
               o_we     <= '1';
               if addr = LAST then
                  whole <= '1';
               end if;
            else
               -- not this core's file: nothing counts until address 0 again
               expected <= (others => '0');
            end if;
         end if;

         if ioctl_wr = '1' and ioctl_index = INDEX_DIP and addr = 0 then
            test  <= ioctl_dout(0);
            ready <= whole;
            if ioctl_dout(0) /= test then
               restart <= '1';
            end if;
         end if;
      end if;
   end process;

end architecture;
