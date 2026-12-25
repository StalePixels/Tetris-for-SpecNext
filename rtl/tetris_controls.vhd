-- Tetris for SpecNext
-- SPDX-License-Identifier: MPL-2.0
--
-- The coin and the players' input port, from the pads and the keyboard. A bit
-- is 1 for what is pressed.
--
-- The board has a joystick and a button for each player. A player's start
-- button and turn button are one input on the board, so any of a pad's
-- buttons but A does both.
--
-- The cabinet's joystick cannot go two ways at once and a pad can, so left and
-- right go before down.

library ieee;
use ieee.std_logic_1164.all;

entity tetris_controls is
   port (
      i_clk      : in  std_logic;

      -- the shell's pads without up, bit 3, which the game does not have, and
      -- its key events. The arrow keys and Space are in the left pad.
      i_pad_0    : in  std_logic_vector(6 downto 0);
      i_pad_1    : in  std_logic_vector(6 downto 0);
      ps2_key    : in  std_logic_vector(10 downto 0);

      o_coin     : out std_logic := '0';
      o_players  : out std_logic_vector(7 downto 0) := (others => '0')
   );
end entity;

architecture rtl of tetris_controls is

   -- bits of i_pad_0 and i_pad_1
   constant RIGHT  : natural := 0;
   constant LEFT   : natural := 1;
   constant DOWN   : natural := 2;
   constant FIRE_B : natural := 3;
   constant FIRE_C : natural := 4;
   constant PAD_A  : natural := 5;
   constant START  : natural := 6;

   signal event_d : std_logic := '0';
   signal key_1   : std_logic := '0';   -- player 1's start
   signal key_2   : std_logic := '0';   -- player 2's start
   signal key_5   : std_logic := '0';   -- coin
   signal key_a   : std_logic := '0';   -- player 2's button,
   signal key_f   : std_logic := '0';   -- down,
   signal key_d   : std_logic := '0';   -- left
   signal key_g   : std_logic := '0';   -- and right

   -- a player's four bits of the port: left, right, down, button
   function player (l, r, d, button : std_logic) return std_logic_vector is
   begin
      return (l and not r) & (r and not l) & (d and not l and not r) & button;
   end function;

begin

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         event_d <= ps2_key(10);
         if ps2_key(10) /= event_d then
            case ps2_key(8 downto 0) is
               when '0' & x"16" => key_1 <= ps2_key(9);
               when '0' & x"1E" => key_2 <= ps2_key(9);
               when '0' & x"2E" => key_5 <= ps2_key(9);
               when '0' & x"1C" => key_a <= ps2_key(9);
               when '0' & x"2B" => key_f <= ps2_key(9);
               when '0' & x"23" => key_d <= ps2_key(9);
               when '0' & x"34" => key_g <= ps2_key(9);
               when others      => null;
            end case;
         end if;
      end if;
   end process;

   process (i_clk)
   begin
      if rising_edge(i_clk) then
         o_coin <= key_5 or i_pad_0(PAD_A) or i_pad_1(PAD_A);
         o_players(3 downto 0) <= player(i_pad_0(LEFT), i_pad_0(RIGHT), i_pad_0(DOWN),
                                   i_pad_0(FIRE_B) or i_pad_0(FIRE_C) or
                                   i_pad_0(START) or key_1);
         o_players(7 downto 4) <= player(i_pad_1(LEFT) or key_d, i_pad_1(RIGHT) or key_g,
                                   i_pad_1(DOWN) or key_f,
                                   i_pad_1(FIRE_B) or i_pad_1(FIRE_C) or
                                   i_pad_1(START) or key_2 or key_a);
      end if;
   end process;

end architecture;
