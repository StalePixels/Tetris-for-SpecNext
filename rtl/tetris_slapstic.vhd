-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- Atari's bank chip, the slapstic 137412-101. It watches the CPU's addresses
-- and changes the bank after certain rows of them. All but one of the steps
-- are in its own 8 KB, 6000 to 7FFF; the offsets below are in there. The chip
-- has four banks. The board has two and leaves the upper bit of the number
-- unused, so this part keeps only the lower one.
--
-- Every row starts with offset 0000. Then, in any of these ways:
--   direct   0080, 0090, 00A0 or 00B0 for bank 0 to 3, with any addresses
--            between the two
--   alternate  1Exx, then FFFF of the CPU (outside the 8 KB), then 1B5C to
--            1B5F for bank 0 to 3, the three with nothing between them, then
--            0080, 0090, 00A0 or 00B0
--   bit by bit  1540 to 154F, then one of the four direct offsets to start
--            from the bank there is, then 1540 to 154F (bits 3 and 2 any
--            value) for each change of a bit, then 1550 to 1557. Each change
--            turns the meaning of the four offsets round for the next one.
--
-- The facts are from MAME's slapstic device, by Aaron Giles and others.

library ieee;
use ieee.std_logic_1164.all;

entity tetris_slapstic is
   port (
      i_clk   : in  std_logic;
      i_reset : in  std_logic;
      i_ce    : in  std_logic;                        -- one clock a CPU cycle
      i_addr  : in  std_logic_vector(15 downto 0);    -- the cycle's address
      o_bank  : out std_logic                         -- from the next cycle on
   );
end entity;

architecture rtl of tetris_slapstic is

   type state_t is (IDLE, ACTIVE, ALT_VALID, ALT_SELECT, ALT_COMMIT,
                    BIT_LOAD, BIT_ODD, BIT_EVEN);

   signal state  : state_t := IDLE;
   signal bank   : std_logic := '1';
   signal loaded : std_logic := '1';

begin

   o_bank <= bank;

   process (i_clk)
      variable a      : std_logic_vector(12 downto 0);
      variable inside : boolean;
      variable direct : boolean;
      variable bits   : boolean;
   begin
      if rising_edge(i_clk) then
         a      := i_addr(12 downto 0);
         inside := i_addr(15 downto 13) = "011";
         -- the offsets 0080, 0090, 00A0 and 00B0
         direct := inside and a(12 downto 6) = "0000010" and a(3 downto 0) = "0000";
         bits   := inside and a(12 downto 4) = '1' & x"54";

         if i_reset = '1' then
            state <= IDLE;
            bank  <= '1';
         elsif i_ce = '1' then
            if inside and a = '0' & x"000" then
               state <= ACTIVE;
            else
               case state is
                  when IDLE =>
                     null;

                  when ACTIVE =>
                     if direct then
                        bank  <= a(4);
                        state <= IDLE;
                     elsif inside and a(12 downto 8) = "11110" then
                        state <= ALT_VALID;
                     elsif bits then
                        state <= BIT_LOAD;
                     end if;

                  when ALT_VALID =>
                     if not inside and a = '1' & x"FFF" then
                        state <= ALT_SELECT;
                     else
                        state <= ACTIVE;
                     end if;

                  when ALT_SELECT =>
                     if inside and a(12 downto 2) = '1' & x"B5" & "11" then
                        loaded <= a(0);
                        state  <= ALT_COMMIT;
                     else
                        state <= ACTIVE;
                     end if;

                  when ALT_COMMIT =>
                     if direct then
                        bank  <= loaded;
                        state <= IDLE;
                     end if;

                  when BIT_LOAD =>
                     if direct then
                        loaded <= bank;
                        state  <= BIT_ODD;
                     end if;

                  when BIT_ODD | BIT_EVEN =>
                     if bits then
                        -- the offset's bit 1 picks the bit of the bank, and
                        -- bit 0 is its new value, both upside down in BIT_EVEN
                        if state = BIT_ODD then
                           state <= BIT_EVEN;
                           if a(1) = '0' then
                              loaded <= a(0);
                           end if;
                        else
                           state <= BIT_ODD;
                           if a(1) = '1' then
                              loaded <= not a(0);
                           end if;
                        end if;
                     elsif inside and a(12 downto 3) = '1' & x"55" & '0' then
                        bank  <= loaded;
                        state <= IDLE;
                     end if;
               end case;
            end if;
         end if;
      end if;
   end process;

end architecture;
